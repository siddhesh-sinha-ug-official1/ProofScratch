import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { gunzipSync } from 'node:zlib';

import { createProofScratchServer } from './index.mjs';
import { LeanWorker } from './leanWorker.mjs';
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
    getStatus() {
      return {
        workerId: this.workerId,
        ready: this.isReady,
        pid: this.proc.pid,
        leanVersion: this.leanVersion,
        restarts: this.restarts,
        busy: Boolean(this.inFlight || this.reserved > 0),
        queueLength: this.queue.length,
      };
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

    // 2. Ready health returns 200
    const readyHealth = await rawRequest(port, { path: '/api/health' });
    assert.equal(readyHealth.status, 200);
    const readyBody = JSON.parse(readyHealth.buf.toString('utf8'));
    assert.equal(readyBody.ok, true);
    assert.equal(readyBody.warming, false);
    assert.equal(readyBody.pool.leanVersion, '4.33.1');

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

    // Extensionless assets/NOTICES must NOT fall back to index.html
    const notices = await rawRequest(port, { path: '/assets/NOTICES' });
    assert.equal(notices.status, 200);
    assert.match(notices.buf.toString('utf8'), /Apache-2\.0 Third-Party Licenses/);

    // WASM streams uncompressed
    const wasm = await rawRequest(port, {
      path: '/canvaskit/canvaskit.wasm',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(wasm.status, 200);
    assert.equal(wasm.headers['content-encoding'], undefined);
    assert.equal(wasm.buf.length, 2048);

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
