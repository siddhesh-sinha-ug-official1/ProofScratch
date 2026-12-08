import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { gunzipSync } from 'node:zlib';

import { createProofScratchServer, validateStepsPayload } from './index.mjs';
import { LeanWorker } from './leanWorker.mjs';
import { bucketKeyForIp } from './rateLimit.mjs';
import { WorkerPool } from './workerPool.mjs';

function makeMockWorker(id, { delayMs = 20, handler = null } = {}) {
  const w = {
    workerId: id,
    proc: { pid: 1000 + id },
    readyPromise: null,
    restartTimer: null,
    isReady: true,
    leanVersion: '4.33.1',
    restarts: 0,
    reserved: 0,
    inFlight: null,
    queue: [],
    calls: 0,
    maxSeenConcurrent: 0,
    currentActive: 0,
    isIdle() {
      return this.isReady && this.reserved === 0 && !this.inFlight && this.queue.length === 0;
    },
    getLoad() {
      return this.reserved + (this.inFlight ? 1 : 0) + this.queue.length;
    },
    async start() {
      this.isReady = true;
    },
    async ensureStarted() {
      this.isReady = true;
    },
    send(payload, options = {}) {
      this.reserved += 1;
      this.calls += 1;
      return (async () => {
        // Yield a microtask just like LeanWorker.ensureStarted() to verify sync reservation
        await Promise.resolve();
        this.reserved -= 1;
        this.inFlight = payload;
        this.currentActive += 1;
        this.maxSeenConcurrent = Math.max(this.maxSeenConcurrent, this.currentActive);
        try {
          if (handler) {
            return await handler(payload, options, w);
          }
          await new Promise((r) => setTimeout(r, delayMs));
          if (payload.cmd === 'packs') {
            return { ok: true, leanVersion: '4.33.1', packs: [{ id: 'nng4', worlds: [] }] };
          }
          return { ok: true, solved: true, kernelVerified: true, sorryCount: 0, errors: [], goals: [] };
        } finally {
          this.currentActive -= 1;
          this.inFlight = null;
        }
      })();
    },
    getStatus({ includePid = false } = {}) {
      const s = {
        workerId: this.workerId,
        ready: this.isReady,
        leanVersion: this.leanVersion,
        restarts: this.restarts,
        busy: Boolean(this.inFlight || this.reserved > 0),
        queueLength: this.queue.length,
      };
      if (includePid) s.pid = this.proc.pid;
      return s;
    },
    shutdown() {
      this.isReady = false;
    },
  };
  return w;
}

function makeTempDist() {
  const dir = mkdtempSync(path.join(os.tmpdir(), 'proofscratch-static-'));
  writeFileSync(path.join(dir, 'index.html'), '<!doctype html><html><body>ProofScratch</body></html>');
  writeFileSync(path.join(dir, 'main.dart.js'), 'console.log("ps");\n'.repeat(200));
  writeFileSync(path.join(dir, 'flutter.js.map'), '{"version":3}');
  writeFileSync(path.join(dir, '.last_build_id'), 'secret-build-id');
  mkdirSync(path.join(dir, 'assets'), { recursive: true });
  writeFileSync(path.join(dir, 'assets', 'NOTICES'), 'Apache-2.0 Third-Party Licenses');
  writeFileSync(path.join(dir, 'assets', 'font.ttf'), Buffer.alloc(128, 0x01));
  mkdirSync(path.join(dir, 'canvaskit'), { recursive: true });
  writeFileSync(path.join(dir, 'canvaskit', 'canvaskit.wasm'), Buffer.alloc(2048, 0x00));
  writeFileSync(path.join(dir, 'canvaskit', 'canvaskit.wasm.symbols'), 'debug-symbols');
  mkdirSync(path.join(dir, '.hidden'), { recursive: true });
  writeFileSync(path.join(dir, '.hidden', 'secret.txt'), 'nope');
  return dir;
}

function rawRequest(port, { method = 'GET', path: reqPath = '/', headers = {}, body = null } = {}) {
  return new Promise((resolve, reject) => {
    const req = http.request({ host: '127.0.0.1', port, method, path: reqPath, headers }, (res) => {
      const chunks = [];
      res.on('data', (c) => chunks.push(c));
      res.on('end', () => {
        resolve({
          status: res.statusCode,
          headers: res.headers,
          buf: Buffer.concat(chunks),
        });
      });
    });
    req.on('error', reject);
    if (body !== null) req.write(body);
    req.end();
  });
}

test('WorkerPool synchronous reservation distributes bursts across 2 workers & enforces maxPending', async () => {
  const created = [];
  const pool = new WorkerPool({
    size: 2,
    maxPending: 4,
    workerFactory: (idx) => {
      const w = makeMockWorker(idx, { delayMs: 40 });
      created.push(w);
      return w;
    },
  });
  await pool.start();

  // Fire 6 simultaneous requests in the same event-loop tick
  const results = await Promise.allSettled(
    Array.from({ length: 6 }, (_, i) => pool.send({ cmd: 'eval', seq: i }))
  );
  const fulfilled = results.filter((r) => r.status === 'fulfilled');
  const rejected = results.filter((r) => r.status === 'rejected');

  assert.equal(fulfilled.length, 4, 'maxPending=4 must accept exactly 4 concurrent requests');
  assert.equal(rejected.length, 2, 'remaining 2 burst requests must fail fast with 503');
  assert.equal(rejected[0].reason.statusCode, 503);
  assert.ok(created[0].calls >= 1 && created[1].calls >= 1, 'both workers must receive work');
  assert.equal(created[0].maxSeenConcurrent, 1, 'worker 0 must never exceed 1 active task');
  assert.equal(created[1].maxSeenConcurrent, 1, 'worker 1 must never exceed 1 active task');
  pool.shutdown();
});

test('WorkerPool validates invalid POOL_SIZE strings safely', () => {
  const pool = new WorkerPool({
    size: 'not-a-number',
    workerFactory: (idx) => makeMockWorker(idx),
  });
  assert.equal(pool.size, 1);
  assert.equal(pool.workers.length, 1);
  pool.shutdown();
});

test('HTTP API: status codes, validation, 504 timeout, 415/413/405/404, and warming health', async () => {
  const distDir = makeTempDist();
  let releasePacks;
  const packsGate = new Promise((r) => {
    releasePacks = r;
  });

  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) =>
      makeMockWorker(idx, {
        handler: async (payload) => {
          if (payload.cmd === 'packs') {
            await packsGate;
            return { ok: true, leanVersion: '4.33.1', packs: [{ id: 'nng4', worlds: [] }] };
          }
          if (payload.worldId === 'slow_timeout') {
            const err = new Error('Lean evaluation timed out');
            err.code = 'LEAN_TIMEOUT';
            err.statusCode = 504;
            throw err;
          }
          return { ok: true, solved: true, kernelVerified: true, sorryCount: 0, errors: [], goals: [] };
        },
      }),
  });
  await pool.start();

  const app = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    distDir,
    quiet: true,
  });

  const { port } = await app.start({ waitForWarm: false });
  try {
    // 1. While warming, /api/health returns 503 with ok:false & warming:true
    const warmHealth = await rawRequest(port, { path: '/api/health' });
    assert.equal(warmHealth.status, 503);
    const warmBody = JSON.parse(warmHealth.buf.toString('utf8'));
    assert.equal(warmBody.ok, false);
    assert.equal(warmBody.warming, true);

    // Finish warming
    releasePacks();
    await app.getWarmPromise();

    // 2. Ready health returns 200 and omits raw OS PIDs
    const readyHealth = await rawRequest(port, { path: '/api/health' });
    assert.equal(readyHealth.status, 200);
    const readyBody = JSON.parse(readyHealth.buf.toString('utf8'));
    assert.equal(readyBody.ok, true);
    assert.equal(readyBody.warming, false);
    assert.equal(readyBody.pool.leanVersion, '4.33.1');
    assert.equal(readyBody.pool.workers[0].pid, undefined, '/api/health must not expose OS worker PIDs');

    // 3. Method not allowed (405) & unknown /api/* (404 JSON)
    const m405 = await rawRequest(port, { method: 'POST', path: '/api/health' });
    assert.equal(m405.status, 405);
    const api404 = await rawRequest(port, { path: '/api/does_not_exist' });
    assert.equal(api404.status, 404);
    assert.match(String(api404.headers['content-type']), /application\/json/);

    // 4. Non-JSON Content-Type -> 415
    const c415 = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'text/plain' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(c415.status, 415);

    // 5. Missing packId / boolean levelId / float literal / oversized rule -> 400
    const badCases = [
      { worldId: 'tutorial', levelId: 1, steps: [] },
      { packId: 'nng4', worldId: 'tutorial', levelId: true, steps: [] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: 'not-an-array' },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'rw', rule: 'x'.repeat(65) }] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'use', expr: 51 }] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'use', expr: 1.5 }] },
    ];
    for (const payload of badCases) {
      const r = await rawRequest(port, {
        method: 'POST',
        path: '/api/eval',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(payload),
      });
      assert.equal(r.status, 400, `Expected 400 for ${JSON.stringify(payload)}, got ${r.status}`);
    }

    // 6. Valid POST with charset suffix succeeds (200)
    const okEval = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(okEval.status, 200);

    // 7. Timeout maps to 504
    const timeoutRes = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'slow_timeout', levelId: 1, steps: [] }),
    });
    assert.equal(timeoutRes.status, 504);

    // 8. Oversized body (> 64 KiB) -> 413 + Connection: close
    const big = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ pad: 'a'.repeat(70000) }),
    });
    assert.equal(big.status, 413);
    assert.equal(big.headers.connection, 'close');

    // 9. Static serving: text gzip cache, ETag 304 + Vary, HEAD zero-body, assets/NOTICES, blocked artifacts
    const jsRes = await rawRequest(port, {
      path: '/main.dart.js',
      headers: { 'Accept-Encoding': 'gzip', Origin: 'http://localhost:4317' },
    });
    assert.equal(jsRes.status, 200);
    assert.equal(jsRes.headers['content-encoding'], 'gzip');
    assert.equal(jsRes.headers['cache-control'], 'no-cache');
    assert.match(String(jsRes.headers.vary), /Origin/);
    assert.match(String(jsRes.headers.vary), /Accept-Encoding/);
    assert.match(gunzipSync(jsRes.buf).toString('utf8'), /console\.log\("ps"\)/);

    const r304 = await rawRequest(port, {
      path: '/main.dart.js',
      headers: { 'If-None-Match': jsRes.headers.etag },
    });
    assert.equal(r304.status, 304);
    assert.equal(r304.headers['cache-control'], 'no-cache');
    assert.match(String(r304.headers.vary), /Accept-Encoding/);

    const headRes = await rawRequest(port, { method: 'HEAD', path: '/main.dart.js' });
    assert.equal(headRes.status, 200);
    assert.equal(headRes.buf.length, 0);

    // HEAD with Accept-Encoding: gzip must match GET gzip Content-Length & Content-Encoding
    const headGzipRes = await rawRequest(port, {
      method: 'HEAD',
      path: '/main.dart.js',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(headGzipRes.status, 200);
    assert.equal(headGzipRes.headers['content-encoding'], 'gzip');
    assert.equal(Number(headGzipRes.headers['content-length']), jsRes.buf.length);
    assert.equal(headGzipRes.buf.length, 0);

    // Extensionless assets/NOTICES must NOT fall back to index.html
    const notices = await rawRequest(port, { path: '/assets/NOTICES' });
    assert.equal(notices.status, 200);
    assert.match(notices.buf.toString('utf8'), /Apache-2\.0 Third-Party Licenses/);

    // WASM streams uncompressed with ETag/no-cache (avoiding JS vs CanvasKit ABI mismatch across upgrades)
    const wasm = await rawRequest(port, {
      path: '/canvaskit/canvaskit.wasm',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(wasm.status, 200);
    assert.equal(wasm.headers['content-encoding'], undefined);
    assert.equal(wasm.headers['cache-control'], 'no-cache');
    assert.equal(wasm.buf.length, 2048);

    // Static font assets stream uncompressed with 24h Cache-Control
    const font = await rawRequest(port, {
      path: '/assets/font.ttf',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(font.status, 200);
    assert.equal(font.headers['content-encoding'], undefined);
    assert.equal(font.headers['cache-control'], 'public, max-age=86400');

    // /api/packs supports pre-gzipped payload & weak ETag 304 revalidation
    const packsGzip = await rawRequest(port, {
      path: '/api/packs',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(packsGzip.status, 200);
    assert.equal(packsGzip.headers['content-encoding'], 'gzip');
    assert.ok(packsGzip.headers.etag);
    assert.equal(JSON.parse(gunzipSync(packsGzip.buf).toString('utf8')).ok, true);
    const packs304 = await rawRequest(port, {
      path: '/api/packs',
      headers: { 'If-None-Match': packsGzip.headers.etag },
    });
    assert.equal(packs304.status, 304);

    // Blocked dev artifacts, dotfile segments & Windows backslash (%5c) bypasses -> 404
    for (const blocked of [
      '/flutter.js.map',
      '/.last_build_id',
      '/canvaskit/canvaskit.wasm.symbols',
      '/.hidden/secret.txt',
      '/assets%5c..%5c.last_build_id',
      '/assets%5c..%5c.hidden%5csecret.txt',
    ]) {
      const br = await rawRequest(port, { path: blocked });
      assert.equal(br.status, 404, `Expected 404 for blocked path ${blocked}, got ${br.status}`);
    }
  } finally {
    await app.close();
    pool.shutdown();
    rmSync(distDir, { recursive: true, force: true });
  }
});

test('HTTP Security: Fly-Client-IP validation & aborted POST cleans ipInFlight', async () => {
  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) => makeMockWorker(idx, { delayMs: 5 }),
  });
  await pool.start();

  // TRUST_PROXY unset -> Fly-Client-IP must be ignored
  const appNoProxy = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    trustProxy: '',
    quiet: true,
  });
  const { port: p1 } = await appNoProxy.start({ waitForWarm: true });
  try {
    // Aborted mid-body POST from remote header should clean up ipInFlight to 0
    await new Promise((resolve) => {
      const req = http.request({
        host: '127.0.0.1',
        port: p1,
        method: 'POST',
        path: '/api/eval',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': '500',
        },
      });
      req.on('error', () => resolve());
      req.write('{"packId":"nng4"');
      setTimeout(() => {
        req.destroy();
        resolve();
      }, 25);
    });
    await new Promise((r) => setTimeout(r, 40));
    assert.equal(appNoProxy.getInFlightCount('127.0.0.1'), 0, 'aborted POST must release ipInFlight');
  } finally {
    await appNoProxy.close();
  }

  // TRUST_PROXY=fly from loopback bridge -> invalid Fly-Client-IP ignored; valid public IP rate-limited
  const appFly = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    trustProxy: 'fly',
    quiet: true,
  });
  const { port: p2 } = await appFly.start({ waitForWarm: true });
  try {
    // 60 burst tokens for a public Fly-Client-IP; 61st immediate call hits 429 with Retry-After
    let got429 = false;
    let retryAfter = null;
    for (let i = 0; i < 65; i++) {
      const r = await rawRequest(p2, {
        method: 'POST',
        path: '/api/eval',
        headers: {
          'Content-Type': 'application/json',
          'Fly-Client-IP': '203.0.113.42',
        },
        body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
      });
      if (r.status === 429) {
        got429 = true;
        retryAfter = r.headers['retry-after'];
        break;
      }
    }
    assert.equal(got429, true, 'public IP via Fly-Client-IP must enforce 60-request burst limit');
    assert.equal(retryAfter, '1');
  } finally {
    await appFly.close();
    pool.shutdown();
  }
});

test('HTTP Recovery & Observability: /api/health recovers after transient warm-up failure, exposes 504 in prod & /api/metrics', async () => {
  let failPacksOnce = true;
  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) =>
      makeMockWorker(idx, {
        delayMs: 5,
        handler: async (payload) => {
          if (payload.cmd === 'packs') {
            if (failPacksOnce) {
              failPacksOnce = false;
              throw new Error('transient packs error');
            }
            return { ok: true, leanVersion: '4.33.1', packs: [{ id: 'nng4', worlds: [] }] };
          }
          if (payload.worldId === 'slow_timeout') {
            const err = new Error('Lean evaluation timed out after 4000ms');
            err.code = 'LEAN_TIMEOUT';
            err.statusCode = 504;
            throw err;
          }
          if (payload.worldId === 'internal_lean_err') {
            return { ok: false, error: 'Internal Lean evaluation error: boom' };
          }
          return { ok: true, solved: true, kernelVerified: true, sorryCount: 0, errors: [], goals: [] };
        },
      }),
  });
  await pool.start();

  const app = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    isProd: true,
    quiet: true,
  });
  const { port } = await app.start({ waitForWarm: true });
  try {
    // 1. After warm-up pack failure, /api/health must return 503 (never 500 ReferenceError) and trigger background pack reload
    const h1 = await rawRequest(port, { path: '/api/health' });
    assert.equal(h1.status, 503);
    const b1 = JSON.parse(h1.buf.toString('utf8'));
    assert.equal(b1.ok, false);

    // Wait briefly for triggered background reload to populate cachedPacks
    await new Promise((r) => setTimeout(r, 40));
    const h2 = await rawRequest(port, { path: '/api/health' });
    assert.equal(h2.status, 200);
    assert.equal(JSON.parse(h2.buf.toString('utf8')).ok, true);

    // 2. Production 504 preserves user-safe timeout message; internal Lean error maps to masked 500
    const t504 = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'slow_timeout', levelId: 1, steps: [] }),
    });
    assert.equal(t504.status, 504);
    assert.match(JSON.parse(t504.buf.toString('utf8')).error, /timed out/i);

    const lean500 = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'internal_lean_err', levelId: 1, steps: [] }),
    });
    assert.equal(lean500.status, 500);
    assert.equal(JSON.parse(lean500.buf.toString('utf8')).error, 'Internal server error');

    // 3. Successful eval updates /api/metrics counters & latency stats
    const ok = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(ok.status, 200);

    const mRes = await rawRequest(port, { path: '/api/metrics' });
    assert.equal(mRes.status, 200);
    const mBody = JSON.parse(mRes.buf.toString('utf8'));
    assert.equal(mBody.ok, true);
    assert.equal(mBody.eval.total, 3);
    assert.equal(mBody.eval.solved, 1);
    assert.equal(mBody.eval.timeouts, 1);
    assert.equal(mBody.eval.errors, 2);
    assert.ok(mBody.eval.latencyMs.samples >= 3);
  } finally {
    await app.close();
    pool.shutdown();
  }
});

test('LeanWorker enforces 64 KiB stdin request limit before spawning', async () => {
  const worker = new LeanWorker({ workerId: 99 });
  await assert.rejects(
    () => worker.send({ cmd: 'eval', pad: 'x'.repeat(70000) }),
    (err) => err?.statusCode === 413 && /64 KiB/i.test(err.message)
  );
  worker.shutdown();
});

test('Security Hardening: IPv6 /64 rate-limit bucketing, client-abort concurrency retention & /api/metrics auth', async () => {
  assert.equal(bucketKeyForIp('2001:db8:abcd:1::42'), '2001:db8:abcd:1::/64');
  assert.equal(bucketKeyForIp('2001:0db8:abcd:0001:ffff:1234:5678:9abc'), '2001:db8:abcd:1::/64');
  assert.equal(bucketKeyForIp('::1'), '::1');
  assert.equal(bucketKeyForIp('::ffff:203.0.113.5'), '203.0.113.5');

  let releaseSlowEval;
  const slowEvalGate = new Promise((r) => {
    releaseSlowEval = r;
  });
  let workerEvalCalls = 0;

  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) =>
      makeMockWorker(idx, {
        delayMs: 1,
        handler: async (payload) => {
          if (payload.cmd === 'packs') {
            return { ok: true, leanVersion: '4.33.1', packs: [{ id: 'nng4', worlds: [] }] };
          }
          workerEvalCalls += 1;
          if (payload.worldId === 'hold_in_lean') {
            await slowEvalGate;
          }
          return { ok: true, solved: true, kernelVerified: true, sorryCount: 0, errors: [], goals: [] };
        },
      }),
  });
  await pool.start();

  const app = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    trustProxy: 'fly',
    quiet: true,
  });
  const { port } = await app.start({ waitForWarm: true });
  try {
    // 1. /api/metrics denies non-loopback public Fly clients (403) AND refuses spoofed
    //    Fly-Client-IP: 127.0.0.1 headers unless METRICS_TOKEN/METRICS_PUBLIC is configured
    const forbiddenMetrics = await rawRequest(port, {
      path: '/api/metrics',
      headers: { 'Fly-Client-IP': '198.51.100.9' },
    });
    assert.equal(forbiddenMetrics.status, 403);
    const spoofedLoopbackMetrics = await rawRequest(port, {
      path: '/api/metrics',
      headers: { 'Fly-Client-IP': '127.0.0.1' },
    });
    assert.equal(spoofedLoopbackMetrics.status, 403);

    // 2. Client aborting while Lean is busy MUST keep ipInFlight charged until worker settles,
    //    AND a second request aborted while queued MUST be cancelled before reaching the worker.
    const slowIp = '198.51.100.77';
    const req1 = http.request({
      host: '127.0.0.1',
      port,
      method: 'POST',
      path: '/api/eval',
      headers: {
        'Content-Type': 'application/json',
        'Fly-Client-IP': slowIp,
      },
    });
    req1.on('error', () => {});
    req1.end(JSON.stringify({ packId: 'nng4', worldId: 'hold_in_lean', levelId: 1, steps: [] }));

    await new Promise((r) => setTimeout(r, 30));
    assert.equal(workerEvalCalls, 1);
    assert.equal(app.getInFlightCount(slowIp), 1);

    // Queue a second request behind the busy worker, then abort it immediately while queued
    const req2 = http.request({
      host: '127.0.0.1',
      port,
      method: 'POST',
      path: '/api/eval',
      headers: {
        'Content-Type': 'application/json',
        'Fly-Client-IP': slowIp,
      },
    });
    req2.on('error', () => {});
    req2.end(JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }));
    await new Promise((r) => setTimeout(r, 25));
    assert.equal(app.getInFlightCount(slowIp), 2);
    req2.destroy();
    await new Promise((r) => setTimeout(r, 30));
    assert.equal(app.getInFlightCount(slowIp), 1, 'aborted queued request must be cancelled and release its slot');

    // Now abort req1 while Lean is still executing: concurrency slot must stay at 1 until Lean finishes!
    req1.destroy();
    await new Promise((r) => setTimeout(r, 30));
    assert.equal(app.getInFlightCount(slowIp), 1, 'aborted in-worker eval must retain ipInFlight until worker completes');

    releaseSlowEval();
    await new Promise((r) => setTimeout(r, 40));
    assert.equal(app.getInFlightCount(slowIp), 0, 'ipInFlight must return to 0 once worker settles');
    assert.equal(workerEvalCalls, 1, 'aborted queued request must never be dispatched to Lean worker');

    // 3. Rotating IPv6 interface IDs within the same /64 shares one 60-burst bucket
    let hit429 = false;
    for (let i = 1; i <= 65; i++) {
      const r = await rawRequest(port, {
        method: 'POST',
        path: '/api/eval',
        headers: {
          'Content-Type': 'application/json',
          'Fly-Client-IP': `2001:db8:cafe:1::${i.toString(16)}`,
        },
        body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
      });
      if (r.status === 429) {
        hit429 = true;
        break;
      }
    }
    assert.equal(hit429, true, 'rotating IPv6 addresses in the same /64 must trigger 429');
  } finally {
    await app.close();
  }

  // 4. Bearer METRICS_TOKEN enforcement
  const appToken = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    metricsToken: 'super-secret-metrics-token',
    quiet: true,
  });
  const { port: pTok } = await appToken.start({ waitForWarm: true });
  try {
    const noAuth = await rawRequest(pTok, { path: '/api/metrics' });
    assert.equal(noAuth.status, 401);
    assert.equal(noAuth.headers['www-authenticate'], 'Bearer');
    const badAuth = await rawRequest(pTok, {
      path: '/api/metrics',
      headers: { Authorization: 'Bearer wrong' },
    });
    assert.equal(badAuth.status, 401);
    const okAuth = await rawRequest(pTok, {
      path: '/api/metrics',
      headers: { Authorization: 'Bearer super-secret-metrics-token' },
    });
    assert.equal(okAuth.status, 200);
  } finally {
    await appToken.close();
    pool.shutdown();
  }
});

test('Pool-scaled public concurrency, 504 timeout token penalty & depth-6 AST parity', async () => {
  // 1. Depth-6 C-block with empty branches matches Lean stepTreeDepth (depth=6), depth-7 step rejected
  let nested = [{ kind: 'induction', target: 'n', branches: [[], []] }];
  for (let i = 0; i < 5; i++) {
    nested = [{ kind: 'induction', target: 'n', branches: [nested] }];
  }
  assert.equal(validateStepsPayload(nested), null);
  let depth7 = [{ kind: 'rfl' }];
  for (let i = 0; i < 6; i++) {
    depth7 = [{ kind: 'induction', target: 'n', branches: [depth7] }];
  }
  assert.match(String(validateStepsPayload(depth7)), /max depth/i);

  // 2. POOL_SIZE=1 caps a single public IP to maxConcurrentPublic=2 (3rd concurrent gets 429)
  let releaseGate;
  const gate = new Promise((r) => {
    releaseGate = r;
  });
  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) =>
      makeMockWorker(idx, {
        delayMs: 1,
        handler: async (payload) => {
          if (payload.cmd === 'packs') {
            return { ok: true, leanVersion: '4.33.1', packs: [{ id: 'nng4', worlds: [] }] };
          }
          if (payload.worldId === 'hold') {
            await gate;
            return { ok: true, solved: true, kernelVerified: true, sorryCount: 0, errors: [], goals: [] };
          }
          if (payload.worldId === 'timeout') {
            const err = new Error('Lean evaluation timed out');
            err.code = 'LEAN_TIMEOUT';
            err.statusCode = 504;
            throw err;
          }
          return { ok: true, solved: true, kernelVerified: true, sorryCount: 0, errors: [], goals: [] };
        },
      }),
  });
  await pool.start();

  const app = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    trustProxy: 'fly',
    quiet: true,
  });
  const { port } = await app.start({ waitForWarm: true });
  try {
    const ip = '203.0.113.50';
    const p1 = rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': ip },
      body: JSON.stringify({ packId: 'nng4', worldId: 'hold', levelId: 1, steps: [] }),
    });
    const p2 = rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': ip },
      body: JSON.stringify({ packId: 'nng4', worldId: 'hold', levelId: 1, steps: [] }),
    });
    await new Promise((r) => setTimeout(r, 30));
    const third = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': ip },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(third.status, 429, '3rd concurrent public request on POOL_SIZE=1 must hit 429');
    releaseGate();
    const [r1, r2] = await Promise.all([p1, p2]);
    assert.equal(r1.status, 200);
    assert.equal(r2.status, 200);

    // 3. Repeated 504 timeouts incur a 15-token penalty each, exhausting 60-token burst in 4 calls
    const abuserIp = '203.0.113.99';
    for (let i = 0; i < 4; i++) {
      const tRes = await rawRequest(port, {
        method: 'POST',
        path: '/api/eval',
        headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': abuserIp },
        body: JSON.stringify({ packId: 'nng4', worldId: 'timeout', levelId: 1, steps: [] }),
      });
      assert.equal(tRes.status, 504);
    }
    const penalized = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': abuserIp },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(penalized.status, 429, '4 consecutive 504 timeouts must exhaust burst via 15-token penalty');
  } finally {
    await app.close();
    pool.shutdown();
  }
});
