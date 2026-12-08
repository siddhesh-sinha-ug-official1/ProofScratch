import crypto from 'node:crypto';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { gzipSync } from 'node:zlib';
import { PROJECT_ROOT } from './leanWorker.mjs';
import { RateLimiter } from './rateLimit.mjs';
import {
  acceptsGzipEncoding,
  createStaticAssetServer,
  CSP_HEADER,
  matchesIfNoneMatch,
} from './staticAssets.mjs';
import {
  MAX_BODY_BYTES,
  sanitizeStepsPayload,
  validateEvalRequestBody,
  validateSafeTerm,
  validateStepsPayload,
} from './validation.mjs';
import { WorkerPool } from './workerPool.mjs';

export { validateSafeTerm, validateStepsPayload };

const RATE_LIMIT_ERROR = 'Too many requests. Please slow down.';

export function resolvePort(optionPort, env = process.env) {
  if (optionPort !== undefined && optionPort !== null && optionPort !== '') {
    const n = typeof optionPort === 'number' ? optionPort : Number(String(optionPort).trim());
    if (Number.isInteger(n) && n >= 0 && n <= 65535) return n;
    return 4317;
  }
  for (const raw of [env.PORT, env.PROOFSCRATCH_PORT]) {
    const s = String(raw ?? '').trim();
    if (!s) continue;
    if (/^\d+$/.test(s)) {
      const n = Number(s);
      if (Number.isInteger(n) && n >= 1 && n <= 65535) return n;
    }
    return 4317;
  }
  return 4317;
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

export function createProofScratchServer(options = {}) {
  const host = options.host ?? process.env.HOST ?? '127.0.0.1';
  const port = resolvePort(options.port, process.env);
  const trustProxy = options.trustProxy ?? process.env.TRUST_PROXY ?? '';
  const isProd = options.isProd ?? process.env.NODE_ENV === 'production';
  const distDir = options.distDir ?? path.join(PROJECT_ROOT, 'app', 'build', 'web');
  const ownsPool = !options.pool;
  const pool =
    options.pool ||
    new WorkerPool({
      size: options.poolSize ?? process.env.POOL_SIZE ?? 1,
      requestTimeoutMs: options.requestTimeoutMs ?? 4000,
      maxPending: options.maxPending ?? 64,
    });

  const startedAt = Date.now();
  const rateLimiter = new RateLimiter({ host, trustProxy, poolSize: pool.size });
  let cachedPacks = null;
  let cachedPacksWire = null;
  let packsPromise = null;
  let warming = true;

  function setSecurityAndCors(req, res) {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Referrer-Policy', 'no-referrer');
    res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
    res.setHeader('Content-Security-Policy', CSP_HEADER);
    const origin = req.headers.origin;
    let corsAllowed = false;
    if (process.env.CORS_ALLOW_ALL === '1' && origin) {
      res.setHeader('Access-Control-Allow-Origin', '*');
      corsAllowed = true;
    } else if (
      origin &&
      (/^http:\/\/127\.0\.0\.1(:\d+)?$/.test(origin) ||
        /^http:\/\/localhost(:\d+)?$/.test(origin) ||
        /^http:\/\/\[::1\](:\d+)?$/.test(origin))
    ) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      corsAllowed = true;
    }
    if (corsAllowed || req.method === 'OPTIONS') {
      res.setHeader('Access-Control-Allow-Methods', 'GET, POST, HEAD, OPTIONS');
      res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    }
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

  const staticServer = createStaticAssetServer({ distDir, sendJson });

  async function getPacksCached() {
    if (cachedPacks) return cachedPacks;
    if (!packsPromise) {
      packsPromise = pool
        .send({ cmd: 'packs' }, { retries: 1, timeoutMs: 20000 })
        .then((res) => {
          if (res && res.ok === true && Array.isArray(res.packs)) {
            cachedPacks = res;
            const rawBuf = Buffer.from(JSON.stringify(res), 'utf8');
            const gzipBuf = gzipSync(rawBuf, { level: 6 });
            const hash = crypto.createHash('sha256').update(rawBuf).digest('hex').slice(0, 16);
            cachedPacksWire = { rawBuf, gzipBuf, etag: `W/"${hash}"` };
          }
          return res;
        })
        .finally(() => {
          packsPromise = null;
        });
    }
    return packsPromise;
  }

  async function handleEval(req, res, isHead) {
    if (req.method !== 'POST') {
      sendJson(res, 405, { ok: false, error: 'Method not allowed' }, { Allow: 'POST, OPTIONS' }, isHead);
      return;
    }
    const mediaType = String(req.headers['content-type'] || '')
      .split(';')[0]
      .trim()
      .toLowerCase();
    if (mediaType !== 'application/json') {
      sendJson(res, 415, { ok: false, error: 'Content-Type must be application/json.' }, {}, isHead);
      return;
    }

    const ip = rateLimiter.getClientIp(req);
    const directLoopback = rateLimiter.isDirectLoopbackPeer(req);
    if (!rateLimiter.consumeToken(ip, 1, { exempt: directLoopback })) {
      sendJson(res, 429, { ok: false, error: RATE_LIMIT_ERROR }, { 'Retry-After': '1' }, isHead);
      return;
    }

    const releaseInFlight = rateLimiter.tryAcquireConcurrency(ip, { exempt: directLoopback });
    if (!releaseInFlight) {
      sendJson(
        res,
        429,
        { ok: false, error: 'Too many concurrent evaluations from your IP.' },
        { 'Retry-After': '1' },
        isHead
      );
      return;
    }

    const abortCtrl = new AbortController();
    const onClientAbort = () => {
      if (!res.writableEnded) abortCtrl.abort();
    };
    req.once('aborted', onClientAbort);
    res.once('close', onClientAbort);
    try {
      const body = await readJsonBody(req);
      const validationErr = validateEvalRequestBody(body);
      if (validationErr) {
        sendJson(res, 400, { ok: false, error: validationErr }, {}, isHead);
        return;
      }

      const result = await pool.send(
        {
          cmd: 'eval',
          packId: body.packId,
          worldId: body.worldId,
          levelId: body.levelId,
          steps: sanitizeStepsPayload(body.steps),
        },
        { retries: 0, signal: abortCtrl.signal }
      );
      if (result && result.ok === false) {
        const isInternal =
          typeof result.error === 'string' &&
          result.error.startsWith('Internal Lean evaluation error');
        sendJson(
          res,
          isInternal ? 500 : 400,
          isInternal && isProd ? { ok: false, error: 'Internal server error' } : result,
          {},
          isHead
        );
        return;
      }
      sendJson(res, 200, result, {}, isHead);
    } catch (err) {
      if (err?.code === 'ABORT_ERR') {
        return;
      }
      if (err?.code === 'LEAN_TIMEOUT') {
        err.statusCode = 504;
        err.expose = true;
        rateLimiter.penalize(ip, 15, { exempt: directLoopback });
      } else if (err?.statusCode === 502) {
        rateLimiter.penalize(ip, 15, { exempt: directLoopback });
      } else if (err?.statusCode === 503) {
        err.expose = true;
      }
      throw err;
    } finally {
      req.off('aborted', onClientAbort);
      res.off('close', onClientAbort);
      releaseInFlight();
    }
  }

  const server = http.createServer(async (req, res) => {
    const isHead = req.method === 'HEAD';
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
        sendJson(res, 400, { ok: false, error: 'Malformed request URL.' }, {}, isHead);
        return;
      }

      if (url.pathname === '/api/health') {
        if (req.method !== 'GET' && !isHead) {
          sendJson(
            res,
            405,
            { ok: false, error: 'Method not allowed' },
            { Allow: 'GET, HEAD, OPTIONS' },
            isHead
          );
          return;
        }
        const status = pool.getStatus();
        if (status.ok && cachedPacks === null && !warming && !packsPromise) {
          getPacksCached().catch(() => {});
        }
        const packsLoaded = cachedPacks !== null;
        const ready = Boolean(status.ok && packsLoaded);
        sendJson(
          res,
          ready ? 200 : 503,
          {
            ok: ready,
            ready,
            warming: warming && !ready,
            leanVersion: status.leanVersion,
            poolSize: status.poolSize,
            packsLoaded,
            uptimeSeconds: Math.floor((Date.now() - startedAt) / 1000),
            pool: {
              ok: status.ok,
              leanVersion: status.leanVersion,
              poolSize: status.poolSize,
              readyWorkers: status.readyWorkers,
            },
          },
          {},
          isHead
        );
        return;
      }

      if (url.pathname === '/api/packs') {
        if (req.method !== 'GET' && !isHead) {
          sendJson(
            res,
            405,
            { ok: false, error: 'Method not allowed' },
            { Allow: 'GET, HEAD, OPTIONS' },
            isHead
          );
          return;
        }
        const clientIp = rateLimiter.getClientIp(req);
        const exemptLoopback = rateLimiter.isDirectLoopbackPeer(req);
        if (!rateLimiter.consumeToken(clientIp, 1, { exempt: exemptLoopback })) {
          sendJson(res, 429, { ok: false, error: RATE_LIMIT_ERROR }, { 'Retry-After': '1' }, isHead);
          return;
        }
        const packs = await getPacksCached();
        if (packs?.ok === true && cachedPacksWire) {
          const varyHeader = 'Origin, Accept-Encoding';
          if (matchesIfNoneMatch(req.headers['if-none-match'], cachedPacksWire.etag)) {
            res.writeHead(304, {
              ETag: cachedPacksWire.etag,
              'Cache-Control': 'private, max-age=60',
              Vary: varyHeader,
            });
            res.end();
            return;
          }
          const acceptsGzip = acceptsGzipEncoding(req.headers['accept-encoding']);
          const payloadBuf = acceptsGzip ? cachedPacksWire.gzipBuf : cachedPacksWire.rawBuf;
          const headers = {
            'Content-Type': 'application/json; charset=utf-8',
            'Content-Length': payloadBuf.length,
            'Cache-Control': 'private, max-age=60',
            ETag: cachedPacksWire.etag,
            Vary: varyHeader,
          };
          if (acceptsGzip) headers['Content-Encoding'] = 'gzip';
          res.writeHead(200, headers);
          res.end(isHead ? undefined : payloadBuf);
          return;
        }
        const errBody = isProd
          ? { ok: false, error: 'Failed to load game packs.' }
          : packs && typeof packs === 'object'
            ? packs
            : { ok: false, error: 'Failed to load game packs.' };
        sendJson(res, 503, errBody, {}, isHead);
        return;
      }

      if (url.pathname === '/api/eval') {
        await handleEval(req, res, isHead);
        return;
      }

      if (url.pathname.startsWith('/api/')) {
        sendJson(res, 404, { ok: false, error: 'Not found' }, {}, isHead);
        return;
      }

      if (req.method !== 'GET' && !isHead) {
        sendJson(
          res,
          405,
          { ok: false, error: 'Method not allowed' },
          { Allow: 'GET, HEAD, OPTIONS' },
          isHead
        );
        return;
      }

      if (await staticServer.serveStaticFile(req, res, url.pathname)) {
        return;
      }

      sendJson(res, 404, { ok: false, error: 'Not found' }, {}, isHead);
    } catch (err) {
      const status = err?.statusCode || 500;
      const shouldMask = isProd && status >= 500 && !err?.expose;
      const msg = shouldMask
        ? 'Internal server error'
        : err instanceof Error
          ? err.message
          : String(err);
      const extraHeaders = err?.closeConnection ? { Connection: 'close' } : {};
      sendJson(res, status, { ok: false, error: msg }, extraHeaders, isHead);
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
    rateLimiter.close();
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
    isPacksLoaded: () => cachedPacks !== null,
    getInFlightCount: (ip) => rateLimiter.getInFlightCount(ip),
  };
}

const isMainEntry =
  Boolean(process.argv[1]) &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isMainEntry) {
  const t0 = Date.now();
  const app = createProofScratchServer();

  let shuttingDown = false;
  const handleExit = () => {
    if (shuttingDown) return;
    shuttingDown = true;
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
      if (shuttingDown) return;
      const status = app.pool.getStatus();
      if (!status.ok) {
        console.error('[ProofScratch Server] Lean worker pool failed to become ready.');
        await app.close().catch(() => {});
        process.exit(shuttingDown ? 0 : 1);
      }
      if (!app.isPacksLoaded()) {
        console.warn(
          `[ProofScratch Server] Warning: Lean ${status.leanVersion} pool is running, but initial packs load failed; will retry on request.`
        );
        return;
      }
      console.log(
        `[ProofScratch Server] Ready | Lean ${status.leanVersion} | pool=${status.poolSize} | warmed in ${Date.now() - t0}ms`
      );
    })
    .catch((err) => {
      if (shuttingDown) return;
      console.error('[ProofScratch Server] Failed to start:', err);
      process.exit(1);
    });
}
