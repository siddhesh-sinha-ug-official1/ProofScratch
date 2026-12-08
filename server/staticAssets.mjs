import { createReadStream, existsSync } from 'node:fs';
import { stat } from 'node:fs/promises';
import path from 'node:path';
import { pipeline } from 'node:stream';
import { createGzip } from 'node:zlib';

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
const LONG_CACHE_EXTS = new Set(['.ttf', '.woff2', '.png', '.ico']);
const BLOCKED_STATIC_EXTS = new Set(['.map', '.symbols']);

export const CSP_HEADER =
  "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; " +
  "img-src 'self' data: blob:; font-src 'self' data:; worker-src 'self' blob:; " +
  "connect-src 'self' http: https:; object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

export function matchesIfNoneMatch(headerValue, etag) {
  if (!headerValue || !etag) return false;
  const raw = String(headerValue).trim();
  if (!raw) return false;
  if (raw === '*') return true;
  const stripWeak = (tag) => (tag.startsWith('W/') ? tag.slice(2) : tag);
  const target = stripWeak(String(etag).trim());
  let inQuotes = false;
  let start = 0;
  for (let i = 0; i <= raw.length; i++) {
    const ch = i < raw.length ? raw[i] : ',';
    if (ch === '"') {
      inQuotes = !inQuotes;
    } else if (ch === ',' && !inQuotes) {
      const token = raw.slice(start, i).trim();
      start = i + 1;
      if (token === '*' || (token && stripWeak(token) === target)) {
        return true;
      }
    }
  }
  return false;
}

export function acceptsGzipEncoding(headerValue) {
  if (!headerValue) return false;
  let explicitQ = null;
  let wildcardQ = null;
  for (const item of String(headerValue).split(',')) {
    const parts = item
      .split(';')
      .map((s) => s.trim())
      .filter(Boolean);
    if (parts.length === 0) continue;
    const coding = parts[0].toLowerCase();
    let q = 1;
    for (const param of parts.slice(1)) {
      const m = /^q\s*=\s*([0-9]+(?:\.[0-9]+)?)$/i.exec(param);
      if (m) {
        q = Number(m[1]);
      }
    }
    if (!Number.isFinite(q) || q < 0) q = 0;
    if (coding === 'gzip' || coding === 'x-gzip') {
      explicitQ = explicitQ === null ? q : Math.max(explicitQ, q);
    } else if (coding === '*') {
      wildcardQ = wildcardQ === null ? q : Math.max(wildcardQ, q);
    }
  }
  if (explicitQ !== null) return explicitQ > 0;
  if (wildcardQ !== null) return wildcardQ > 0;
  return false;
}

export function createStaticAssetServer({ distDir, sendJson }) {
  const distRoot = path.resolve(distDir) + path.sep;
  const serveStatic = existsSync(path.join(distDir, 'index.html'));

  async function serveStaticFile(req, res, pathname) {
    if (req.method !== 'GET' && req.method !== 'HEAD') return false;
    const isHead = req.method === 'HEAD';

    if (!serveStatic) {
      if (pathname === '/' || pathname === '/index.html') {
        const html = `<!doctype html><html><head><meta charset="utf-8"><title>ProofScratch Setup</title>
<style>body{font-family:system-ui,sans-serif;max-width:640px;margin:48px auto;padding:0 20px;line-height:1.5;color:#1e293b}
code,pre{background:#f1f5f9;padding:2px 6px;border-radius:6px}pre{padding:12px;overflow:auto}</style></head>
<body><h1>ProofScratch Lean 4 API Is Running</h1>
<p>The Lean 4 backend is reachable at <code>/api/health</code>, but the Flutter Web UI bundle has not been compiled yet.</p>
<pre>cd app
flutter build web --release --no-web-resources-cdn</pre>
<p>Then restart this server (or run <code>.\\start.ps1 -Desktop</code> / <code>./start.sh --desktop</code> for the native desktop app).</p></body></html>`;
        res.writeHead(200, {
          'Content-Type': 'text/html; charset=utf-8',
          'Content-Length': Buffer.byteLength(html),
          'Cache-Control': 'no-store',
        });
        res.end(isHead ? undefined : html);
        return true;
      }
      return false;
    }

    let decoded;
    try {
      decoded = decodeURIComponent(pathname);
    } catch {
      sendJson(res, 400, { ok: false, error: 'Malformed URL path encoding.' }, {}, isHead);
      return true;
    }
    if (decoded.includes('\0') || decoded.includes('\\')) {
      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, isHead);
      return true;
    }

    const rel = decoded === '/' ? 'index.html' : decoded.replace(/^\/+/, '');
    const segments = rel.split('/').filter(Boolean);
    if (segments.some((seg) => seg.startsWith('.'))) {
      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, isHead);
      return true;
    }

    const reqExt = path.extname(rel).toLowerCase();
    if (BLOCKED_STATIC_EXTS.has(reqExt)) {
      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, isHead);
      return true;
    }

    const resolved = path.resolve(distDir, rel);
    if (!resolved.startsWith(distRoot) && resolved !== path.resolve(distDir)) {
      sendJson(res, 403, { ok: false, error: 'Forbidden' }, {}, isHead);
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
        sendJson(res, 404, { ok: false, error: 'Asset not found' }, {}, isHead);
        return true;
      }
      targetFile = path.join(distDir, 'index.html');
      try {
        fileStat = await stat(targetFile);
      } catch {
        sendJson(res, 404, { ok: false, error: 'Not found' }, {}, isHead);
        return true;
      }
    }

    const ext = path.extname(targetFile).toLowerCase();
    const cacheControl = LONG_CACHE_EXTS.has(ext) ? 'public, max-age=86400' : 'no-cache';
    const etag = `W/"${fileStat.size}-${Math.trunc(fileStat.mtimeMs)}"`;
    const varyHeader = 'Origin, Accept-Encoding';
    if (matchesIfNoneMatch(req.headers['if-none-match'], etag)) {
      res.writeHead(304, {
        ETag: etag,
        'Cache-Control': cacheControl,
        Vary: varyHeader,
      });
      res.end();
      return true;
    }

    const contentType = MIME_TYPES[ext] || 'text/plain; charset=utf-8';
    const useGzip =
      acceptsGzipEncoding(req.headers['accept-encoding']) &&
      TEXT_COMPRESSIBLE_EXTS.has(ext) &&
      fileStat.size > 1024;

    const headers = {
      'Content-Type': contentType,
      ETag: etag,
      'Cache-Control': cacheControl,
      Vary: varyHeader,
    };
    if (useGzip) {
      headers['Content-Encoding'] = 'gzip';
    } else {
      headers['Content-Length'] = fileStat.size;
    }

    if (isHead) {
      res.writeHead(200, headers);
      res.end();
      return true;
    }

    res.writeHead(200, headers);
    const fileStream = createReadStream(targetFile);
    res.on('close', () => {
      if (!res.writableEnded) fileStream.destroy();
    });
    const onDone = (err) => {
      if (err && !res.destroyed) res.destroy();
    };
    if (useGzip) {
      pipeline(fileStream, createGzip({ level: 6 }), res, onDone);
    } else {
      pipeline(fileStream, res, onDone);
    }
    return true;
  }

  return {
    serveStatic,
    serveStaticFile,
  };
}
