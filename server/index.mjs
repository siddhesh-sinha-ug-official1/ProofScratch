import http from 'node:http';
import { createReadStream, existsSync } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { gzip } from 'node:zlib';
import { promisify } from 'node:util';
import { PROJECT_ROOT } from './leanWorker.mjs';
import { WorkerPool } from './workerPool.mjs';

const gzipAsync = promisify(gzip);

const MAX_BODY_BYTES = 64 * 1024;
const MAX_AST_NODES = 64;
const MAX_AST_DEPTH = 6;
const MAX_TERM_DEPTH = 5;
const MAX_TERM_NODES = 24;
const MAX_BRANCHES_PER_STEP = 8;
const MAX_OCC_INDEX = 64;
const MAX_NUMERIC_LIT = 50;
const MAX_IDENT_LEN = 64;
const ID_PATTERN = /^[a-z0-9_]{1,40}$/;

const MAX_TEXT_CACHE_FILE_BYTES = 4 * 1024 * 1024;
const MAX_TEXT_CACHE_TOTAL_BYTES = 8 * 1024 * 1024;

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.wasm': 'application/wasm',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.json': 'application/json; charset=utf-8',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.frag': 'application/octet-stream',
};

const TEXT_COMPRESSIBLE_EXTS = new Set(['.html', '.js', '.mjs', '.css', '.json', '.svg']);
const BLOCKED_STATIC_EXTS = new Set(['.map', '.symbols']);

const CSP_HEADER =
  "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; " +
  "img-src 'self' data: blob:; font-src 'self' data:; worker-src 'self' blob:; " +
  "connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

function normalizeIp(ip) {
  const s = String(ip || '').trim();
  return s.startsWith('::ffff:') ? s.slice(7) : s;
}

function isLoopbackIp(ip) {
  const norm = normalizeIp(ip);
  return norm === '127.0.0.1' || norm === '::1';
}

function isRfc1918Ip(ip) {
  const norm = normalizeIp(ip);
  if (norm.startsWith('192.168.') || norm.startsWith('10.')) return true;
  const m = /^172\.(\d+)\./.exec(norm);
  return Boolean(m && Number(m[1]) >= 16 && Number(m[1]) <= 31);
}

function isFlyBridgeOr6pnPeer(ip) {
  const norm = normalizeIp(ip).toLowerCase();
  if (isLoopbackIp(norm)) return true;
  if (norm.startsWith('fdaa:')) return true;
  const m = /^172\.(\d+)\./.exec(norm);
  return Boolean(m && Number(m[1]) >= 16 && Number(m[1]) <= 31);
}

export function validateSafeTerm(term, depth = 0, counter = { nodes: 0 }) {
  if (depth > MAX_TERM_DEPTH) return 'Expression exceeds maximum nesting depth.';
  counter.nodes += 1;
  if (counter.nodes > MAX_TERM_NODES) return 'Expression has too many nodes.';

  if (typeof term === 'string') {
    const t = term.trim();
    if (!t) return 'Empty term token.';
    if (t.length > MAX_IDENT_LEN) return 'Term token is too long.';
    return null;
  }
  if (typeof term === 'number') {
    if (!Number.isInteger(term) || term < 0 || term > MAX_NUMERIC_LIT) {
      return `Numeric literal must be an integer between 0 and ${MAX_NUMERIC_LIT}.`;
    }
    return null;
  }
  if (term && typeof term === 'object' && !Array.isArray(term)) {
    if (term.atom !== undefined) {
      if (typeof term.atom === 'string') {
        const t = term.atom.trim();
        if (!t) return 'Empty atom token.';
        return t.length > MAX_IDENT_LEN ? 'Atom token is too long.' : null;
      }
      if (typeof term.atom === 'number') {
        if (!Number.isInteger(term.atom) || term.atom < 0 || term.atom > MAX_NUMERIC_LIT) {
          return `Numeric atom must be an integer between 0 and ${MAX_NUMERIC_LIT}.`;
        }
        return null;
      }
      return 'Invalid atom type.';
    }
    const rawHead =
      typeof term.head === 'string'
        ? term.head
        : typeof term.op === 'string'
          ? term.op
          : '';
    const head = rawHead.trim();
    if (!head || head.length > MAX_IDENT_LEN) return 'Invalid term head.';
    if (term.args !== undefined && term.args !== null) {
      if (!Array.isArray(term.args) || term.args.length > MAX_TERM_NODES) {
        return 'Invalid or oversized term args array.';
      }
      for (const a of term.args) {
        const err = validateSafeTerm(a, depth + 1, counter);
        if (err) return err;
      }
    }
    return null;
  }
  return 'Invalid SafeTerm structure.';
}

export function validateStepsPayload(steps, depth = 1, counter = { nodes: 0 }) {
  if (!Array.isArray(steps)) return 'Steps must be an array.';
  if (depth > MAX_AST_DEPTH) return `Proof stack exceeds max depth (${MAX_AST_DEPTH}).`;
  for (const s of steps) {
    if (!s || typeof s !== 'object' || Array.isArray(s)) return 'Each step must be an object.';
    counter.nodes += 1;
    if (counter.nodes > MAX_AST_NODES) {
      return `Proof stack exceeds max blocks (${MAX_AST_NODES}).`;
    }
    if (typeof s.kind !== 'string' || s.kind.length === 0 || s.kind.length > 40) {
      return 'Invalid step kind.';
    }
    for (const [field, maxLen] of [
      ['uid', MAX_IDENT_LEN],
      ['op', 40],
      ['rule', MAX_IDENT_LEN],
      ['target', MAX_IDENT_LEN],
      ['name', MAX_IDENT_LEN],
    ]) {
      if (s[field] !== undefined && s[field] !== null) {
        if (typeof s[field] !== 'string' || s[field].length > maxLen) {
          return `Invalid field '${field}'.`;
        }
      }
    }
    if (s.rev !== undefined && s.rev !== null && typeof s.rev !== 'boolean') {
      return "Field 'rev' must be a boolean.";
    }
    if (s.occ !== undefined && s.occ !== null) {
      if (!Number.isInteger(s.occ) || s.occ < 0 || s.occ > MAX_OCC_INDEX) {
        return `Occurrence index must be between 0 and ${MAX_OCC_INDEX}.`;
      }
    }
    if (s.args !== undefined && s.args !== null) {
      if (!Array.isArray(s.args) || s.args.length > 16) return 'Too many arguments on step.';
      for (const a of s.args) {
        const err = validateSafeTerm(a);
        if (err) return err;
      }
    }
    if (s.expr !== undefined && s.expr !== null) {
      const err = validateSafeTerm(s.expr);
      if (err) return err;
    }
    if (s.witness !== undefined && s.witness !== null) {
      const err = validateSafeTerm(s.witness);
      if (err) return err;
    }
    if (s.branches !== undefined && s.branches !== null) {
      if (!Array.isArray(s.branches) || s.branches.length > MAX_BRANCHES_PER_STEP) {
        return `Too many branches on step (max ${MAX_BRANCHES_PER_STEP}).`;
      }
      if (s.branches.length > 0 && depth + 1 > MAX_AST_DEPTH) {
        return `Proof stack exceeds max depth (${MAX_AST_DEPTH}).`;
      }
      for (const br of s.branches) {
        const err = validateStepsPayload(br, depth + 1, counter);
        if (err) return err;
      }
    }
  }
  return null;
}

function listLanIpv4Addresses() {
  const ips = [];
  const nets = os.networkInterfaces();
  for (const entries of Object.values(nets)) {
    for (const info of entries || []) {
      if (info.family === 'IPv4' && !info.internal) {
        ips.push(info.address);
      }
    }
  }
  return ips;
}

export function createProofScratchServer(options = {}) {
  const host = options.host ?? process.env.HOST ?? '127.0.0.1';
  const port = Number(options.port ?? process.env.PORT ?? process.env.PROOFSCRATCH_PORT ?? 4317);
  const trustProxy = options.trustProxy ?? process.env.TRUST_PROXY ?? '';
  const isProd = options.isProd ?? process.env.NODE_ENV === 'production';
  const distDir = options.distDir ?? path.join(PROJECT_ROOT, 'app', 'build', 'web');
  const distRoot = path.resolve(distDir) + path.sep;
  const serveStatic = existsSync(path.join(distDir, 'index.html'));
  const ownsPool = !options.pool;
  const pool =
    options.pool ||
    new WorkerPool({
      size: options.poolSize ?? process.env.POOL_SIZE ?? 1,
      requestTimeoutMs: options.requestTimeoutMs ?? 4000,
      maxPending: options.maxPending ?? 64,
    });

  const startedAt = Date.now();
  let cachedPacks = null;
  let packsPromise = null;
  let warming = true;

  // Bounded 8 MiB text-only gzip cache
  const textGzipCache = new Map();
  let textGzipCacheBytes = 0;

  function putTextCache(key, entry) {
    if (entry.gzipBuf.length > MAX_TEXT_CACHE_FILE_BYTES) return;
    const prev = textGzipCache.get(key);
    if (prev) {
      textGzipCacheBytes -= prev.gzipBuf.length;
      textGzipCache.delete(key);
    }
    while (textGzipCacheBytes + entry.gzipBuf.length > MAX_TEXT_CACHE_TOTAL_BYTES && textGzipCache.size > 0) {
      const oldestKey = textGzipCache.keys().next().value;
      const oldest = textGzipCache.get(oldestKey);
      textGzipCacheBytes -= oldest.gzipBuf.length;
      textGzipCache.delete(oldestKey);
    }
    textGzipCache.set(key, entry);
    textGzipCacheBytes += entry.gzipBuf.length;
  }

  // Per-IP token bucket & concurrency guard
  const ipBuckets = new Map();
  const ipInFlight = new Map();
  const MAX_RATE_ENTRIES = 10000;
  const RATE_REFILL_PUBLIC = 3.0;
  const RATE_BURST_PUBLIC = 60;
  const MAX_CONCURRENT_PUBLIC = 8;
  const RATE_REFILL_LAN = 6.0;
  const RATE_BURST_LAN = 120;
  const MAX_CONCURRENT_LAN = 16;

  const pruneTimer = setInterval(() => {
    const cutoff = Date.now() - 5 * 60 * 1000;
    for (const [ip, bucket] of ipBuckets.entries()) {
      if (bucket.last < cutoff) ipBuckets.delete(ip);
    }
  }, 60 * 1000);
  pruneTimer.unref?.();

  function getClientIp(req) {
    const peer = req.socket?.remoteAddress || '127.0.0.1';
    if (trustProxy === 'fly' && isFlyBridgeOr6pnPeer(peer)) {
      const flyIp = String(req.headers['fly-client-ip'] || '').trim();
      if (flyIp && net.isIP(flyIp) !== 0) return normalizeIp(flyIp);
    } else if (trustProxy === '1' && isLoopbackIp(peer)) {
      const xff = String(req.headers['x-forwarded-for'] || '');
      const parts = xff.split(',').map((s) => s.trim()).filter(Boolean);
      const cand = parts.length > 0 ? parts[parts.length - 1] : '';
      if (cand && net.isIP(cand) !== 0) return normalizeIp(cand);
    }
    return normalizeIp(peer);
  }

  function isDirectLoopbackPeer(req) {
    const peer = req.socket?.remoteAddress || '';
    return !trustProxy && isLoopbackIp(peer);
  }

  function isLanDirectClient(ip) {
    return host === '0.0.0.0' && !trustProxy && isRfc1918Ip(ip);
  }

  function consumeRateToken(ip, cost = 1, { exempt = false } = {}) {
    if (exempt) return true;
    const isLan = isLanDirectClient(ip);
    const burst = isLan ? RATE_BURST_LAN : RATE_BURST_PUBLIC;
    const refill = isLan ? RATE_REFILL_LAN : RATE_REFILL_PUBLIC;
    const now = Date.now();
    let bucket = ipBuckets.get(ip);
    if (!bucket) {
      if (ipBuckets.size >= MAX_RATE_ENTRIES) {
        const cutoff = now - 5 * 60 * 1000;
        let evicted = false;
        for (const [k, b] of ipBuckets.entries()) {
          if (b.last < cutoff) {
            ipBuckets.delete(k);
            evicted = true;
            break;
          }
        }
        if (!evicted) {
          const oldestKey = ipBuckets.keys().next().value;
          if (oldestKey) ipBuckets.delete(oldestKey);
        }
      }
      bucket = { tokens: burst, last: now };
      ipBuckets.set(ip, bucket);
    } else {
      // Refresh insertion order for true LRU eviction
      ipBuckets.delete(ip);
      ipBuckets.set(ip, bucket);
    }
    const elapsedSec = Math.max(0, (now - bucket.last) / 1000);
    bucket.tokens = Math.min(burst, bucket.tokens + elapsedSec * refill);
    bucket.last = now;
    if (bucket.tokens < cost) return false;
    bucket.tokens -= cost;
    return true;
  }

  function setSecurityAndCors(req, res) {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Referrer-Policy', 'no-referrer');
    res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
    res.setHeader('Content-Security-Policy', CSP_HEADER);
    const origin = req.headers.origin;
    if (process.env.CORS_ALLOW_ALL === '1' && origin) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
    } else if (
      origin &&
      (/^http:\/\/127\.0\.0\.1(:\d+)?$/.test(origin) ||
        /^http:\/\/localhost(:\d+)?$/.test(origin) ||
        /^http:\/\/\[::1\](:\d+)?$/.test(origin))
    ) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
    }
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, HEAD, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  }

  function sendJson(res, statusCode, body, extraHeaders = {}, isHead = false) {
    if (res.writableEnded || res.destroyed) return;
    const json = JSON.stringify(body);
    res.writeHead(statusCode, {
      'Content-Type': 'application/json; charset=utf-8',
      'Content-Length': Buffer.byteLength(json),
      'Cache-Control': 'no-store',
      ...extraHeaders,
    });
    res.end(isHead ? undefined : json);
  }

  function readJsonBody(req) {
    return new Promise((resolve, reject) => {
      let total = 0;
      let settled = false;
      const chunks = [];

      const fail = (err) => {
        if (settled) return;
        settled = true;
        chunks.length = 0;
        reject(err);
      };

      req.on('data', (chunk) => {
        if (settled) return;
        total += chunk.length;
        if (total > MAX_BODY_BYTES) {
          const err = new Error('Request body too large');
          err.statusCode = 413;
          err.closeConnection = true;
          req.pause();
          fail(err);
          return;
        }
        chunks.push(chunk);
      });

      req.on('end', () => {
        if (settled) return;
        settled = true;
        try {
          const raw = Buffer.concat(chunks).toString('utf8').trim();
          if (!raw) {
            const err = new Error('Empty JSON request body');
            err.statusCode = 400;
            reject(err);
            return;
          }
          const parsed = JSON.parse(raw);
          if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
            const err = new Error('JSON body must be an object');
            err.statusCode = 400;
            reject(err);
            return;
          }
          resolve(parsed);
        } catch {
          const err = new Error('Invalid JSON request body');
          err.statusCode = 400;
          reject(err);
        }
      });

      req.on('aborted', () => {
        const err = new Error('Client aborted request');
        err.statusCode = 400;
        fail(err);
      });

      req.on('close', () => {
        if (!settled && !req.complete) {
          const err = new Error('Client closed connection before body completed');
          err.statusCode = 400;
          fail(err);
        }
      });

      req.on('error', fail);
    });
  }

  async function getPacksCached() {
    if (cachedPacks) return cachedPacks;
    if (!packsPromise) {
      packsPromise = pool
        .send({ cmd: 'packs' }, { retries: 1, timeoutMs: 20000 })
        .then((res) => {
          if (res && res.ok === true && Array.isArray(res.packs)) {
            cachedPacks = res;
          }
          return res;
        })
        .finally(() => {
          packsPromise = null;
        });
    }
    return packsPromise;
  }

  async function serveStaticFile(req, res, pathname) {
    if (req.method !== 'GET' && req.method !== 'HEAD') return false;

    if (!serveStatic) {
      if (pathname === '/' || pathname === '/index.html') {
        const html = `<!doctype html><html><head><meta charset="utf-8"><title>ProofScratch Setup</title>
<style>body{font-family:system-ui,sans-serif;max-width:640px;margin:48px auto;padding:0 20px;line-height:1.5;color:#1e293b}
code,pre{background:#f1f5f9;padding:2px 6px;border-radius:6px}pre{padding:12px;overflow:auto}</style></head>
<body><h1>ProofScratch Lean 4 API Is Running</h1>
<p>The Lean 4.33.1 backend is reachable at <code>/api/health</code>, but the Flutter Web UI bundle hasn't been compiled yet.</p>
<pre>cd app &amp;&amp; flutter build web --release --no-web-resources-cdn</pre>
<p>Then restart this server (or run <code>.\\start.ps1 -Desktop</code> / <code>./start.sh --desktop</code> for the native desktop app).</p></body></html>`;
        res.writeHead(200, {
          'Content-Type': 'text/html; charset=utf-8',
          'Content-Length': Buffer.byteLength(html),
          'Cache-Control': 'no-store',
        });
        res.end(req.method === 'HEAD' ? undefined : html);
        return true;
      }
      return false;
    }

    let decoded;
    try {
      decoded = decodeURIComponent(pathname);
    } catch {
      sendJson(res, 400, { ok: false, error: 'Malformed URL path encoding.' }, {}, req.method === 'HEAD');
      return true;
    }
    if (decoded.includes('\0') || decoded.includes('\\')) {
      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, req.method === 'HEAD');
      return true;
    }

    const rel = decoded === '/' ? 'index.html' : decoded.replace(/^\/+/, '');
    const segments = rel.split('/').filter(Boolean);
    if (segments.some((seg) => seg.startsWith('.'))) {
      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, req.method === 'HEAD');
      return true;
    }

    const reqExt = path.extname(rel).toLowerCase();
    if (BLOCKED_STATIC_EXTS.has(reqExt)) {
      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, req.method === 'HEAD');
      return true;
    }

    const resolved = path.resolve(distDir, rel);
    if (!resolved.startsWith(distRoot) && resolved !== path.resolve(distDir)) {
      sendJson(res, 403, { ok: false, error: 'Forbidden' }, {}, req.method === 'HEAD');
      return true;
    }

    let targetFile = resolved;
    let fileStat = null;
    try {
      const st = await stat(targetFile);
      if (st.isFile()) fileStat = st;
    } catch {
      fileStat = null;
    }

    if (!fileStat) {
      // Missing asset with an explicit extension returns 404 (not SPA index.html)
      if (reqExt) {
        sendJson(res, 404, { ok: false, error: 'Asset not found' }, {}, req.method === 'HEAD');
        return true;
      }
      targetFile = path.join(distDir, 'index.html');
      try {
        fileStat = await stat(targetFile);
      } catch {
        sendJson(res, 404, { ok: false, error: 'Not found' }, {}, req.method === 'HEAD');
        return true;
      }
    }

    const etag = `W/"${fileStat.size}-${Math.trunc(fileStat.mtimeMs)}"`;
    const varyHeader = 'Origin, Accept-Encoding';
    if (req.headers['if-none-match'] === etag) {
      res.writeHead(304, {
        ETag: etag,
        'Cache-Control': 'no-cache',
        Vary: varyHeader,
      });
      res.end();
      return true;
    }

    const ext = path.extname(targetFile).toLowerCase();
    const contentType = MIME_TYPES[ext] || 'text/plain; charset=utf-8';
    const acceptsGzip = /\bgzip\b/i.test(String(req.headers['accept-encoding'] || ''));
    const canTextGzip =
      acceptsGzip &&
      TEXT_COMPRESSIBLE_EXTS.has(ext) &&
      fileStat.size > 1024 &&
      fileStat.size <= MAX_TEXT_CACHE_FILE_BYTES;

    if (req.method === 'HEAD') {
      res.writeHead(200, {
        'Content-Type': contentType,
        'Content-Length': fileStat.size,
        ETag: etag,
        'Cache-Control': 'no-cache',
        Vary: varyHeader,
      });
      res.end();
      return true;
    }

    if (canTextGzip) {
      const cacheKey = `${targetFile}:${Math.trunc(fileStat.mtimeMs)}`;
      let entry = textGzipCache.get(cacheKey);
      if (!entry) {
        const rawBuf = await readFile(targetFile);
        const gzipBuf = await gzipAsync(rawBuf);
        entry = { gzipBuf };
        putTextCache(cacheKey, entry);
      }
      res.writeHead(200, {
        'Content-Type': contentType,
        'Content-Length': entry.gzipBuf.length,
        'Content-Encoding': 'gzip',
        ETag: etag,
        'Cache-Control': 'no-cache',
        Vary: varyHeader,
      });
      res.end(entry.gzipBuf);
      return true;
    }

    // Stream binary / .wasm / uncached files directly without loading into Node heap
    res.writeHead(200, {
      'Content-Type': contentType,
      'Content-Length': fileStat.size,
      ETag: etag,
      'Cache-Control': 'no-cache',
      Vary: varyHeader,
    });
    const stream = createReadStream(targetFile);
    stream.on('error', () => {
      if (!res.destroyed) res.destroy();
    });
    stream.pipe(res);
    return true;
  }

  const server = http.createServer(async (req, res) => {
    setSecurityAndCors(req, res);

    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }

    try {
      let url;
      try {
        url = new URL(req.url || '/', 'http://localhost');
      } catch {
        sendJson(res, 400, { ok: false, error: 'Malformed request URL.' });
        return;
      }

      if (url.pathname === '/api/health') {
        if (req.method !== 'GET' && req.method !== 'HEAD') {
          sendJson(res, 405, { ok: false, error: 'Method not allowed' }, { Allow: 'GET, HEAD, OPTIONS' });
          return;
        }
        const status = pool.getStatus();
        if (status.ok && cachedPacks === null && !warming && !packsInFlight) {
          getPacksCached().catch(() => {});
        }
        const ready = Boolean(status.ok && cachedPacks !== null);
        sendJson(
          res,
          ready ? 200 : 503,
          {
            ok: ready,
            warming: warming && !ready,
            uptimeMs: Date.now() - startedAt,
            serveStatic,
            pool: status,
          },
          {},
          req.method === 'HEAD'
        );
        return;
      }

      if (url.pathname === '/api/packs') {
        if (req.method !== 'GET' && req.method !== 'HEAD') {
          sendJson(res, 405, { ok: false, error: 'Method not allowed' }, { Allow: 'GET, HEAD, OPTIONS' });
          return;
        }
        const packs = await getPacksCached();
        sendJson(res, packs?.ok === true ? 200 : 503, packs, {}, req.method === 'HEAD');
        return;
      }

      if (url.pathname === '/api/eval') {
        if (req.method !== 'POST') {
          sendJson(res, 405, { ok: false, error: 'Method not allowed' }, { Allow: 'POST, OPTIONS' });
          return;
        }
        const mediaType = String(req.headers['content-type'] || '')
          .split(';')[0]
          .trim()
          .toLowerCase();
        if (mediaType !== 'application/json') {
          sendJson(res, 415, { ok: false, error: 'Content-Type must be application/json.' });
          return;
        }

        const ip = getClientIp(req);
        const directLoopback = isDirectLoopbackPeer(req);
        if (!consumeRateToken(ip, 1, { exempt: directLoopback })) {
          sendJson(
            res,
            429,
            { ok: false, error: 'Too many requests — slow down for a moment!' },
            { 'Retry-After': '1' }
          );
          return;
        }

        const maxConc = directLoopback
          ? Number.POSITIVE_INFINITY
          : isLanDirectClient(ip)
            ? MAX_CONCURRENT_LAN
            : MAX_CONCURRENT_PUBLIC;
        const currentInFlight = ipInFlight.get(ip) || 0;
        if (currentInFlight >= maxConc) {
          sendJson(
            res,
            429,
            { ok: false, error: 'Too many concurrent evaluations from your IP.' },
            { 'Retry-After': '1' }
          );
          return;
        }

        ipInFlight.set(ip, currentInFlight + 1);
        let inFlightReleased = false;
        const releaseInFlight = () => {
          if (inFlightReleased) return;
          inFlightReleased = true;
          const nextCount = (ipInFlight.get(ip) || 1) - 1;
          if (nextCount <= 0) ipInFlight.delete(ip);
          else ipInFlight.set(ip, nextCount);
        };
        res.once('close', releaseInFlight);
        try {
          const body = await readJsonBody(req);
          if (typeof body.packId !== 'string' || !ID_PATTERN.test(body.packId)) {
            sendJson(res, 400, { ok: false, error: 'Missing or invalid packId.' });
            return;
          }
          if (typeof body.worldId !== 'string' || !ID_PATTERN.test(body.worldId)) {
            sendJson(res, 400, { ok: false, error: 'Missing or invalid worldId.' });
            return;
          }
          if (
            typeof body.levelId !== 'number' ||
            !Number.isInteger(body.levelId) ||
            body.levelId < 1 ||
            body.levelId > 200
          ) {
            sendJson(res, 400, { ok: false, error: 'Invalid levelId.' });
            return;
          }
          if (!Array.isArray(body.steps)) {
            sendJson(res, 400, { ok: false, error: 'Steps must be an array.' });
            return;
          }

          const validationErr = validateStepsPayload(body.steps);
          if (validationErr) {
            sendJson(res, 400, { ok: false, error: validationErr });
            return;
          }

          const result = await pool.send(
            {
              cmd: 'eval',
              packId: body.packId,
              worldId: body.worldId,
              levelId: body.levelId,
              steps: body.steps,
            },
            { retries: 0 }
          );
          if (result && result.ok === false) {
            sendJson(res, 400, result);
            return;
          }
          sendJson(res, 200, result);
        } catch (err) {
          if (err?.code === 'LEAN_TIMEOUT') {
            err.statusCode = 504;
          }
          throw err;
        } finally {
          res.off('close', releaseInFlight);
          releaseInFlight();
        }
        return;
      }

      if (url.pathname.startsWith('/api/')) {
        sendJson(res, 404, { ok: false, error: 'Not found' });
        return;
      }

      if (await serveStaticFile(req, res, url.pathname)) {
        return;
      }

      sendJson(res, 404, { ok: false, error: 'Not found' });
    } catch (err) {
      const status = err?.statusCode || 500;
      const msg =
        isProd && status >= 500
          ? 'Internal server error'
          : err instanceof Error
            ? err.message
            : String(err);
      const extraHeaders = err?.closeConnection ? { Connection: 'close' } : {};
      sendJson(res, status, { ok: false, error: msg }, extraHeaders);
    }
  });

  server.requestTimeout = 25000;
  server.headersTimeout = 5000;

  let warmPromise = null;

  async function start({ waitForWarm = false } = {}) {
    await new Promise((resolve, reject) => {
      const onErr = (err) => reject(err);
      server.once('error', onErr);
      server.listen(port, host, () => {
        server.off('error', onErr);
        resolve();
      });
    });

    warmPromise = (async () => {
      try {
        if (ownsPool) {
          await pool.start();
        }
        await getPacksCached();
      } catch (err) {
        if (!options.quiet) {
          console.error('[ProofScratch Server] Warm-up warning:', err);
        }
      } finally {
        warming = false;
      }
    })();

    if (waitForWarm) {
      await warmPromise;
    }

    const addr = server.address();
    return {
      host,
      port: typeof addr === 'object' && addr ? addr.port : port,
      warmPromise,
    };
  }

  async function close() {
    clearInterval(pruneTimer);
    if (ownsPool) {
      pool.shutdown();
    }
    server.closeIdleConnections?.();
    await new Promise((resolve) => {
      const forceTimer = setTimeout(() => {
        server.closeAllConnections?.();
        resolve();
      }, 5000);
      forceTimer.unref?.();
      server.close(() => {
        clearTimeout(forceTimer);
        resolve();
      });
    });
  }

  return {
    server,
    pool,
    start,
    close,
    getWarmPromise: () => warmPromise,
    getInFlightCount: (ip) => ipInFlight.get(ip) || 0,
  };
}

const isMainEntry =
  Boolean(process.argv[1]) &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isMainEntry) {
  const t0 = Date.now();
  const app = createProofScratchServer();

  const handleExit = () => {
    app.close().finally(() => process.exit(0));
  };
  process.on('SIGINT', handleExit);
  process.on('SIGTERM', handleExit);
  process.on('unhandledRejection', (err) => {
    console.error('[ProofScratch Server] Unhandled rejection:', err);
  });

  app
    .start({ waitForWarm: false })
    .then(async ({ host, port, warmPromise }) => {
      console.log(`[ProofScratch Server] Listening on http://${host}:${port} (warming Lean worker...)`);
      if (host === '0.0.0.0') {
        for (const ip of listLanIpv4Addresses()) {
          console.log(`[ProofScratch LAN URL] http://${ip}:${port}`);
        }
      }
      await warmPromise;
      const status = app.pool.getStatus();
      if (!status.ok) {
        console.error('[ProofScratch Server] Lean worker pool failed to become ready.');
        process.exit(1);
      }
      console.log(
        `[ProofScratch Server] Ready | Lean ${status.leanVersion} | pool=${status.poolSize} | warmed in ${Date.now() - t0}ms`
      );
    })
    .catch((err) => {
      console.error('[ProofScratch Server] Failed to start:', err);
      process.exit(1);
    });
}
