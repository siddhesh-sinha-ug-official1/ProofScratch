import { createReadStream, existsSync } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { gzip } from 'node:zlib';
import { promisify } from 'node:util';

const gzipAsync = promisify(gzip);

const MAX_TEXT_CACHE_FILE_BYTES = 8 * 1024 * 1024;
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
// Keep unhashed .wasm on ETag/no-cache so Flutter upgrades never mismatch JS vs CanvasKit WASM.
const LONG_CACHE_EXTS = new Set(['.ttf', '.otf', '.woff2', '.png', '.ico']);
const BLOCKED_STATIC_EXTS = new Set(['.map', '.symbols']);

export const CSP_HEADER =
  "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; " +
  "img-src 'self' data: blob:; font-src 'self' data:; worker-src 'self' blob:; " +
  "connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

export function createStaticAssetServer({ distDir, sendJson }) {
  const distRoot = path.resolve(distDir) + path.sep;
  const serveStatic = existsSync(path.join(distDir, 'index.html'));
  const textGzipCache = new Map();
  const inFlightGzip = new Map();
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

  /** Coalesces concurrent cold gzip requests for the same asset version to prevent thundering herds. */
  async function getOrCompressText(cacheKey, targetFile) {
    const cached = textGzipCache.get(cacheKey);
    if (cached) {
      // Refresh insertion order for LRU
      textGzipCache.delete(cacheKey);
      textGzipCache.set(cacheKey, cached);
      return cached;
    }
    let inflight = inFlightGzip.get(cacheKey);
    if (!inflight) {
      inflight = (async () => {
        const rawBuf = await readFile(targetFile);
        const gzipBuf = await gzipAsync(rawBuf);
        const entry = { gzipBuf };
        putTextCache(cacheKey, entry);
        return entry;
      })().finally(() => {
        inFlightGzip.delete(cacheKey);
      });
      inFlightGzip.set(cacheKey, inflight);
    }
    return inflight;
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

    const ext = path.extname(targetFile).toLowerCase();
    const cacheControl = LONG_CACHE_EXTS.has(ext) ? 'public, max-age=86400' : 'no-cache';
    const etag = `W/"${fileStat.size}-${Math.trunc(fileStat.mtimeMs)}"`;
    const varyHeader = 'Origin, Accept-Encoding';
    if (req.headers['if-none-match'] === etag) {
      res.writeHead(304, {
        ETag: etag,
        'Cache-Control': cacheControl,
        Vary: varyHeader,
      });
      res.end();
      return true;
    }

    const contentType = MIME_TYPES[ext] || 'text/plain; charset=utf-8';
    const acceptsGzip = /\bgzip\b/i.test(String(req.headers['accept-encoding'] || ''));
    const canTextGzip =
      acceptsGzip &&
      TEXT_COMPRESSIBLE_EXTS.has(ext) &&
      fileStat.size > 1024 &&
      fileStat.size <= MAX_TEXT_CACHE_FILE_BYTES;

    if (canTextGzip) {
      const cacheKey = `${targetFile}:${Math.trunc(fileStat.mtimeMs)}`;
      const entry = await getOrCompressText(cacheKey, targetFile);
      res.writeHead(200, {
        'Content-Type': contentType,
        'Content-Length': entry.gzipBuf.length,
        'Content-Encoding': 'gzip',
        ETag: etag,
        'Cache-Control': cacheControl,
        Vary: varyHeader,
      });
      res.end(req.method === 'HEAD' ? undefined : entry.gzipBuf);
      return true;
    }

    if (req.method === 'HEAD') {
      res.writeHead(200, {
        'Content-Type': contentType,
        'Content-Length': fileStat.size,
        ETag: etag,
        'Cache-Control': cacheControl,
        Vary: varyHeader,
      });
      res.end();
      return true;
    }

    res.writeHead(200, {
      'Content-Type': contentType,
      'Content-Length': fileStat.size,
      ETag: etag,
      'Cache-Control': cacheControl,
      Vary: varyHeader,
    });
    const stream = createReadStream(targetFile);
    stream.on('error', () => {
      if (!res.destroyed) res.destroy();
    });
    stream.pipe(res);
    return true;
  }

  return {
    serveStatic,
    serveStaticFile,
    getCacheStats: () => ({ entries: textGzipCache.size, bytes: textGzipCacheBytes }),
  };
}
