import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { PassThrough } from 'node:stream';
import test from 'node:test';
import { gunzipSync } from 'node:zlib';

import {
  DRIVE_PATH_RE,
  stripLeanCommentsAndStrings,
  USER_DIR_RE,
} from '../scripts/check_hygiene.mjs';
import {
  createProofScratchServer,
  resolvePort,
  validateSafeTerm,
  validateStepsPayload,
} from './index.mjs';
import { buildLeanEnv, LeanWorker, MAX_STDIN_LINE_BYTES } from './leanWorker.mjs';
import {
  bucketKeyForIp,
  isFlyBridgeOr6pnPeer,
  isLoopbackIp,
  isRfc1918Ip,
  normalizeIp,
  RateLimiter,
} from './rateLimit.mjs';
import { acceptsGzipEncoding, CSP_HEADER, matchesIfNoneMatch } from './staticAssets.mjs';
import { MAX_BODY_BYTES, sanitizeStepsPayload } from './validation.mjs';
import { WorkerPool } from './workerPool.mjs';

function makeMockWorker(id, { delayMs = 20, handler = null } = {}) {
  const w = {
    workerId: id,
    proc: { pid: 1000 + id },
    readyPromise: null,
    restartTimer: null,
    shuttingDown: false,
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
      return (
        this.isReady &&
        !this.shuttingDown &&
        this.reserved === 0 &&
        !this.inFlight &&
        this.queue.length === 0
      );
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
      this.shuttingDown = true;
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
  writeFileSync(path.join(dir, 'assets', 'icons.otf'), Buffer.alloc(128, 0x02));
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

test('WorkerPool distributes bursts across workers and enforces maxPending', async () => {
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
  try {
    await pool.start();
    const results = await Promise.allSettled(
      Array.from({ length: 6 }, (_, i) => pool.send({ cmd: 'eval', seq: i }))
    );
    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');

    assert.equal(fulfilled.length, 4);
    assert.equal(rejected.length, 2);
    assert.equal(rejected[0].reason.statusCode, 503);
    assert.ok(created[0].calls >= 1 && created[1].calls >= 1);
    assert.equal(created[0].maxSeenConcurrent, 1);
    assert.equal(created[1].maxSeenConcurrent, 1);
  } finally {
    pool.shutdown();
  }
});

test('WorkerPool defaults invalid POOL_SIZE strings to 1', () => {
  const pool = new WorkerPool({
    size: 'not-a-number',
    workerFactory: (idx) => makeMockWorker(idx),
  });
  try {
    assert.equal(pool.size, 1);
    assert.equal(pool.workers.length, 1);
  } finally {
    pool.shutdown();
  }
});

test('resolvePort validates options and environment values without binding port 0 unexpectedly', () => {
  assert.equal(resolvePort(0, {}), 0);
  assert.equal(resolvePort(undefined, {}), 4317);
  assert.equal(resolvePort(undefined, { PORT: '' }), 4317);
  assert.equal(resolvePort(undefined, { PORT: '   ' }), 4317);
  assert.equal(resolvePort(undefined, { PORT: '0' }), 4317);
  assert.equal(resolvePort(undefined, { PORT: 'abc' }), 4317);
  assert.equal(resolvePort(undefined, { PORT: '70000' }), 4317);
  assert.equal(resolvePort(undefined, { PORT: '8080' }), 8080);
  assert.equal(resolvePort(undefined, { PORT: '', PROOFSCRATCH_PORT: '4400' }), 4400);
  assert.equal(resolvePort('invalid', {}), 4317);
});

test('validation.mjs matches Lean SafeTerm & StepNode limits and rejects extra keys', () => {
  assert.ok(MAX_BODY_BYTES < MAX_STDIN_LINE_BYTES, 'HTTP body cap must leave wire envelope headroom');

  // Non-string head with valid op must be rejected
  assert.match(String(validateSafeTerm({ head: 123, op: '+' })), /head/i);
  assert.match(String(validateSafeTerm({ head: 'f', op: 42 })), /op/i);

  // Empty-args SafeTerm depth parity: depth 5 allowed, depth 6 rejected
  let termDepth5 = { head: 'f', args: [] };
  for (let i = 0; i < 4; i++) {
    termDepth5 = { head: 'f', args: [termDepth5] };
  }
  assert.equal(validateSafeTerm(termDepth5), null);
  const termDepth6 = { head: 'f', args: [termDepth5] };
  assert.match(String(validateSafeTerm(termDepth6)), /depth/i);

  // Depth-5 apps ending in an atom leaf remain valid
  let atomDepth5 = 'x';
  for (let i = 0; i < 5; i++) {
    atomDepth5 = { head: 'f', args: [atomDepth5] };
  }
  assert.equal(validateSafeTerm(atomDepth5), null);

  // Unknown extra keys on SafeTerm and Step objects must be rejected
  assert.match(String(validateSafeTerm({ head: 'f', args: [], extra: 1 })), /Unknown field 'extra'/);
  assert.match(String(validateSafeTerm({ atom: 'x', extra: true })), /Unknown field 'extra'/);
  assert.match(
    String(validateStepsPayload([{ kind: 'rfl', unknownProp: { deep: [1, 2, 3] } }])),
    /Unknown field 'unknownProp'/
  );

  // Depth-6 C-block with empty branches allowed; depth-7 step rejected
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

  // sanitizeStepsPayload strips unexpected fields and preserves canonical fields
  const sanitized = sanitizeStepsPayload([
    { kind: 'rw', rule: 'add_zero', rev: true, args: [{ head: 'f', args: ['a'], junk: 1 }], junk: 2 },
  ]);
  assert.deepEqual(sanitized, [
    { kind: 'rw', rule: 'add_zero', rev: true, args: [{ head: 'f', args: ['a'] }] },
  ]);
});

test('rateLimit.mjs normalizes uppercase/expanded IPv6, loopback, proxy peers, and LRU eviction', () => {
  // Case-insensitive ::FFFF: and expanded 0:0:0:0:0:ffff:
  assert.equal(normalizeIp('::FFFF:203.0.113.5'), '203.0.113.5');
  assert.equal(normalizeIp('0:0:0:0:0:FFFF:203.0.113.5'), '203.0.113.5');
  assert.equal(normalizeIp('0:0:0:0:0:ffff:cb00:7105'), '203.0.113.5');
  assert.equal(bucketKeyForIp('::FFFF:203.0.113.5'), '203.0.113.5');
  assert.equal(bucketKeyForIp('0:0:0:0:0:FFFF:203.0.113.5'), '203.0.113.5');
  assert.equal(bucketKeyForIp('2001:0DB8:ABCD:0001:ffff:1234:5678:9abc'), '2001:db8:abcd:1::/64');

  // Alternate IPv6 loopback notations
  for (const ip of ['127.0.0.1', '127.0.1.1', '::1', '0::1', '0:0:0:0:0:0:0:1', '::FFFF:127.0.0.1', '0:0:0:0:0:ffff:127.0.0.1']) {
    assert.equal(isLoopbackIp(ip), true, `Expected loopback for ${ip}`);
  }
  assert.equal(bucketKeyForIp('0::1'), '::1');
  assert.equal(bucketKeyForIp('0:0:0:0:0:0:0:1'), '::1');

  // RFC-1918 and Fly bridge/6PN peer checks
  assert.equal(isRfc1918Ip('10.0.0.5'), true);
  assert.equal(isRfc1918Ip('172.16.0.1'), true);
  assert.equal(isRfc1918Ip('172.31.255.254'), true);
  assert.equal(isRfc1918Ip('172.15.0.1'), false);
  assert.equal(isRfc1918Ip('172.32.0.1'), false);
  assert.equal(isRfc1918Ip('192.168.1.20'), true);
  assert.equal(isRfc1918Ip('::FFFF:192.168.1.20'), true);
  assert.equal(isRfc1918Ip('203.0.113.10'), false);

  assert.equal(isFlyBridgeOr6pnPeer('172.16.1.2'), true);
  assert.equal(isFlyBridgeOr6pnPeer('::FFFF:172.19.0.2'), true);
  assert.equal(isFlyBridgeOr6pnPeer('FDAA:0:1::2'), true);
  assert.equal(isFlyBridgeOr6pnPeer('0::1'), true);
  assert.equal(isFlyBridgeOr6pnPeer('10.0.0.5'), false);
  assert.equal(isFlyBridgeOr6pnPeer('203.0.113.10'), false);

  // TRUST_PROXY normalization & Docker/LAN reverse proxy peer (TRUST_PROXY=1)
  const rlProxy1 = new RateLimiter({ trustProxy: ' 1 ' });
  const rlFly = new RateLimiter({ trustProxy: ' FLY ' });
  const rlBounded = new RateLimiter({ maxRateEntries: 2 });
  try {
    assert.equal(
      rlProxy1.getClientIp({
        socket: { remoteAddress: '::FFFF:172.18.0.2' },
        headers: { 'x-forwarded-for': '198.51.100.1, 203.0.113.9' },
      }),
      '203.0.113.9'
    );
    assert.equal(
      rlProxy1.getClientIp({
        socket: { remoteAddress: '198.51.100.50' },
        headers: { 'x-forwarded-for': '203.0.113.9' },
      }),
      '198.51.100.50'
    );
    assert.equal(
      rlFly.getClientIp({
        socket: { remoteAddress: 'FDAA:0:1::5' },
        headers: { 'fly-client-ip': '::FFFF:203.0.113.7' },
      }),
      '203.0.113.7'
    );

    // LRU eviction must not stall when oldestKey === "" and penalize must enforce maxRateEntries
    rlBounded.consumeToken('', 1);
    rlBounded.consumeToken('203.0.113.1', 1);
    assert.equal(rlBounded.ipBuckets.size, 2);
    rlBounded.consumeToken('203.0.113.2', 1);
    assert.equal(rlBounded.ipBuckets.size, 2);
    assert.equal(rlBounded.ipBuckets.has(''), false);

    rlBounded.penalize('203.0.113.3', 15);
    assert.equal(rlBounded.ipBuckets.size, 2);
    assert.equal(rlBounded.ipBuckets.has('203.0.113.3'), true);
  } finally {
    rlProxy1.close();
    rlFly.close();
    rlBounded.close();
  }
});

test('staticAssets header helpers handle If-None-Match lists/weak equivalence and Accept-Encoding q-values', () => {
  assert.equal(matchesIfNoneMatch('*', 'W/"10-20"'), true);
  assert.equal(matchesIfNoneMatch('"10-20"', 'W/"10-20"'), true);
  assert.equal(matchesIfNoneMatch('"old", W/"10-20", "other"', 'W/"10-20"'), true);
  assert.equal(matchesIfNoneMatch('"other"', 'W/"10-20"'), false);

  assert.equal(acceptsGzipEncoding('gzip'), true);
  assert.equal(acceptsGzipEncoding('deflate, gzip;q=0.5'), true);
  assert.equal(acceptsGzipEncoding('gzip;q=0'), false);
  assert.equal(acceptsGzipEncoding('br, gzip; q=0.000, *;q=1'), false);
  assert.equal(acceptsGzipEncoding('*'), true);
  assert.equal(acceptsGzipEncoding('*;q=0'), false);
  assert.equal(acceptsGzipEncoding(''), false);

  assert.match(CSP_HEADER, /connect-src 'self' http: https:/);
  assert.match(CSP_HEADER, /object-src 'none'/);
  assert.match(CSP_HEADER, /frame-ancestors 'none'/);
});

test('HTTP API: status codes, validation, 504 timeout, 415/413/405/404, static streaming & warming health', async () => {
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
    // 1. While warming, /api/health returns 503 with ok:false, ready:false, packsLoaded:false
    const warmHealth = await rawRequest(port, { path: '/api/health' });
    assert.equal(warmHealth.status, 503);
    const warmBody = JSON.parse(warmHealth.buf.toString('utf8'));
    assert.equal(warmBody.ok, false);
    assert.equal(warmBody.ready, false);
    assert.equal(warmBody.warming, true);
    assert.equal(warmBody.packsLoaded, false);

    releasePacks();
    await app.getWarmPromise();

    // 2. Ready health returns 200 with crisp schema and no raw OS PIDs
    const readyHealth = await rawRequest(port, { path: '/api/health' });
    assert.equal(readyHealth.status, 200);
    const readyBody = JSON.parse(readyHealth.buf.toString('utf8'));
    assert.equal(readyBody.ok, true);
    assert.equal(readyBody.ready, true);
    assert.equal(readyBody.warming, false);
    assert.equal(readyBody.leanVersion, '4.33.1');
    assert.equal(readyBody.poolSize, 1);
    assert.equal(readyBody.packsLoaded, true);
    assert.equal(typeof readyBody.uptimeSeconds, 'number');
    assert.equal(readyBody.pool.workers, undefined);

    // 3. Removed /api/metrics returns 404; method not allowed -> 405; HEAD honors zero-body on errors
    const metrics404 = await rawRequest(port, { path: '/api/metrics' });
    assert.equal(metrics404.status, 404);
    const m405 = await rawRequest(port, { method: 'POST', path: '/api/health' });
    assert.equal(m405.status, 405);
    const evalHead405 = await rawRequest(port, { method: 'HEAD', path: '/api/eval' });
    assert.equal(evalHead405.status, 405);
    assert.equal(evalHead405.buf.length, 0);
    const staticPost405 = await rawRequest(port, { method: 'POST', path: '/main.dart.js' });
    assert.equal(staticPost405.status, 405);
    assert.equal(staticPost405.headers.allow, 'GET, HEAD, OPTIONS');
    const api404 = await rawRequest(port, { path: '/api/does_not_exist' });
    assert.equal(api404.status, 404);
    assert.match(String(api404.headers['content-type']), /application\/json/);
    const apiHead404 = await rawRequest(port, { method: 'HEAD', path: '/api/does_not_exist' });
    assert.equal(apiHead404.status, 404);
    assert.equal(apiHead404.buf.length, 0);

    // 4. Non-JSON Content-Type -> 415
    const c415 = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'text/plain' },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(c415.status, 415);

    // 5. Validation errors -> 400
    const badCases = [
      { worldId: 'tutorial', levelId: 1, steps: [] },
      { packId: 'nng4', worldId: 'tutorial', levelId: true, steps: [] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: 'not-an-array' },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'rw', rule: 'x'.repeat(65) }] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'use', expr: 51 }] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'use', expr: 1.5 }] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'use', expr: { head: 123, op: '+' } }] },
      { packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [{ kind: 'rfl', evil: { nested: true } }] },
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

    // 8. Oversized body -> 413 + Connection: close
    const big = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ pad: 'a'.repeat(70000) }),
    });
    assert.equal(big.status, 413);
    assert.equal(big.headers.connection, 'close');

    // 9. Static serving: on-the-fly gzip, q=0 opt-out, ETag 304 lists/strong equivalence, HEAD, blocked artifacts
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

    const jsNoGzip = await rawRequest(port, {
      path: '/main.dart.js',
      headers: { 'Accept-Encoding': 'gzip;q=0' },
    });
    assert.equal(jsNoGzip.status, 200);
    assert.equal(jsNoGzip.headers['content-encoding'], undefined);
    assert.match(jsNoGzip.buf.toString('utf8'), /console\.log\("ps"\)/);

    const strongTag = String(jsRes.headers.etag).replace(/^W\//, '');
    const r304List = await rawRequest(port, {
      path: '/main.dart.js',
      headers: { 'If-None-Match': `"stale", ${strongTag}` },
    });
    assert.equal(r304List.status, 304);
    assert.equal(r304List.headers['cache-control'], 'no-cache');
    assert.match(String(r304List.headers.vary), /Accept-Encoding/);

    const r304Star = await rawRequest(port, {
      path: '/main.dart.js',
      headers: { 'If-None-Match': '*' },
    });
    assert.equal(r304Star.status, 304);

    const headRes = await rawRequest(port, { method: 'HEAD', path: '/main.dart.js' });
    assert.equal(headRes.status, 200);
    assert.equal(headRes.buf.length, 0);

    const headGzipRes = await rawRequest(port, {
      method: 'HEAD',
      path: '/main.dart.js',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(headGzipRes.status, 200);
    assert.equal(headGzipRes.headers['content-encoding'], 'gzip');
    assert.equal(headGzipRes.buf.length, 0);

    const notices = await rawRequest(port, { path: '/assets/NOTICES' });
    assert.equal(notices.status, 200);
    assert.match(notices.buf.toString('utf8'), /Apache-2\.0 Third-Party Licenses/);

    const wasm = await rawRequest(port, {
      path: '/canvaskit/canvaskit.wasm',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(wasm.status, 200);
    assert.equal(wasm.headers['content-encoding'], undefined);
    assert.equal(wasm.headers['cache-control'], 'no-cache');
    assert.equal(wasm.buf.length, 2048);

    const font = await rawRequest(port, {
      path: '/assets/font.ttf',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(font.status, 200);
    assert.equal(font.headers['content-encoding'], undefined);
    assert.equal(font.headers['cache-control'], 'public, max-age=86400');

    const iconFont = await rawRequest(port, {
      path: '/assets/icons.otf',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(iconFont.status, 200);
    assert.equal(iconFont.headers['content-encoding'], undefined);
    assert.equal(iconFont.headers['cache-control'], 'no-cache');

    // /api/packs gzip, gzip;q=0 opt-out, and ETag 304 list matching
    const packsGzip = await rawRequest(port, {
      path: '/api/packs',
      headers: { 'Accept-Encoding': 'gzip' },
    });
    assert.equal(packsGzip.status, 200);
    assert.equal(packsGzip.headers['content-encoding'], 'gzip');
    assert.ok(packsGzip.headers.etag);
    assert.equal(JSON.parse(gunzipSync(packsGzip.buf).toString('utf8')).ok, true);

    const packsNoGzip = await rawRequest(port, {
      path: '/api/packs',
      headers: { 'Accept-Encoding': 'gzip;q=0' },
    });
    assert.equal(packsNoGzip.status, 200);
    assert.equal(packsNoGzip.headers['content-encoding'], undefined);
    assert.equal(JSON.parse(packsNoGzip.buf.toString('utf8')).ok, true);

    const packs304 = await rawRequest(port, {
      path: '/api/packs',
      headers: { 'If-None-Match': `"other", ${packsGzip.headers.etag}` },
    });
    assert.equal(packs304.status, 304);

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

test('Fallback setup HTML omits hardcoded Lean version and shell && chaining', async () => {
  const emptyDir = mkdtempSync(path.join(os.tmpdir(), 'proofscratch-empty-'));
  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) => makeMockWorker(idx, { delayMs: 1 }),
  });
  await pool.start();
  const app = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    distDir: emptyDir,
    quiet: true,
  });
  try {
    const { port } = await app.start({ waitForWarm: true });
    const res = await rawRequest(port, { path: '/' });
    assert.equal(res.status, 200);
    const html = res.buf.toString('utf8');
    assert.doesNotMatch(html, /4\.33\.1/);
    assert.doesNotMatch(html, /&amp;&amp;|&&/);
  } finally {
    await app.close();
    pool.shutdown();
    rmSync(emptyDir, { recursive: true, force: true });
  }
});

test('HTTP Proxy Security: Fly-Client-IP ignored without TRUST_PROXY, invalid header ignored, aborted POST cleans ipInFlight', async () => {
  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) => makeMockWorker(idx, { delayMs: 0 }),
  });
  await pool.start();

  const appNoProxy = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    trustProxy: '',
    quiet: true,
  });
  const appFly = createProofScratchServer({
    host: '127.0.0.1',
    port: 0,
    pool,
    trustProxy: 'fly',
    quiet: true,
  });

  try {
    // 1. Without TRUST_PROXY, Fly-Client-IP must be ignored (loopback peer remains exempt for >60 requests)
    const { port: p1 } = await appNoProxy.start({ waitForWarm: true });
    for (let i = 0; i < 65; i++) {
      const r = await rawRequest(p1, {
        method: 'POST',
        path: '/api/eval',
        headers: {
          'Content-Type': 'application/json',
          'Fly-Client-IP': '203.0.113.42',
        },
        body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
      });
      assert.equal(r.status, 200, `Request ${i + 1} should ignore Fly-Client-IP when TRUST_PROXY is unset`);
    }

    // 2. With TRUST_PROXY=fly, aborted mid-body POST carrying Fly-Client-IP must release ipInFlight for that IP
    const { port: p2 } = await appFly.start({ waitForWarm: true });
    const abortedIp = '203.0.113.88';
    await new Promise((resolve) => {
      const req = http.request({
        host: '127.0.0.1',
        port: p2,
        method: 'POST',
        path: '/api/eval',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': '500',
          'Fly-Client-IP': abortedIp,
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
    assert.equal(appFly.getInFlightCount(abortedIp), 0);

    // 3. With TRUST_PROXY=fly, invalid Fly-Client-IP falls back to peer IP (127.0.0.1) so burst hits 429 on peer bucket
    let invalidHit429 = false;
    for (let i = 0; i < 65; i++) {
      const r = await rawRequest(p2, {
        method: 'POST',
        path: '/api/eval',
        headers: {
          'Content-Type': 'application/json',
          'Fly-Client-IP': `not-a-valid-ip-${i}`,
        },
        body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
      });
      if (r.status === 429) {
        invalidHit429 = true;
        assert.equal(JSON.parse(r.buf.toString('utf8')).error, 'Too many requests. Please slow down.');
        break;
      }
    }
    assert.equal(invalidHit429, true, 'Invalid Fly-Client-IP values must fall back to the shared peer bucket');

    // 4. Valid Fly-Client-IP has its own 60-request burst bucket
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
        assert.equal(JSON.parse(r.buf.toString('utf8')).error, 'Too many requests. Please slow down.');
        break;
      }
    }
    assert.equal(got429, true);
    assert.equal(retryAfter, '1');
  } finally {
    await appNoProxy.close();
    await appFly.close();
    pool.shutdown();
  }
});

test('HTTP Recovery & Production Error Masking: /api/health recovers, /api/packs & /api/eval mask internal errors', async () => {
  let packsAttempt = 0;
  const pool = new WorkerPool({
    size: 1,
    workerFactory: (idx) =>
      makeMockWorker(idx, {
        delayMs: 5,
        handler: async (payload) => {
          if (payload.cmd === 'packs') {
            packsAttempt += 1;
            if (packsAttempt === 1) {
              throw new Error('transient packs error');
            }
            if (packsAttempt === 2) {
              return { ok: false, error: 'Internal Lean packs detail: /secret/path' };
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
  try {
    const { port } = await app.start({ waitForWarm: true });

    // Attempt 1 failed in warm-up; /api/packs attempt 2 returns internal error -> masked in prod
    const badPacks = await rawRequest(port, { path: '/api/packs' });
    assert.equal(badPacks.status, 503);
    const badPacksBody = JSON.parse(badPacks.buf.toString('utf8'));
    assert.equal(badPacksBody.ok, false);
    assert.equal(badPacksBody.error, 'Failed to load game packs.');

    // /api/health returns 503 and triggers background pack reload (attempt 3 succeeds)
    const h1 = await rawRequest(port, { path: '/api/health' });
    assert.equal(h1.status, 503);
    assert.equal(JSON.parse(h1.buf.toString('utf8')).packsLoaded, false);

    await new Promise((r) => setTimeout(r, 40));
    const h2 = await rawRequest(port, { path: '/api/health' });
    assert.equal(h2.status, 200);
    const h2Body = JSON.parse(h2.buf.toString('utf8'));
    assert.equal(h2Body.ok, true);
    assert.equal(h2Body.packsLoaded, true);

    // Production 504 preserves timeout message; internal Lean error maps to masked 500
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
  } finally {
    await app.close();
    pool.shutdown();
  }
});

test('IPv6 /64 bucketing, client-abort concurrency retention, pool concurrency cap & 504 penalty', async () => {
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
  try {
    const { port } = await app.start({ waitForWarm: true });

    // 1. Aborted in-worker eval retains slot until worker settles; aborted queued eval cancels before dispatch
    const slowIp = '198.51.100.77';
    const req1 = http.request({
      host: '127.0.0.1',
      port,
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': slowIp },
    });
    req1.on('error', () => {});
    req1.end(JSON.stringify({ packId: 'nng4', worldId: 'hold_in_lean', levelId: 1, steps: [] }));

    await new Promise((r) => setTimeout(r, 30));
    assert.equal(workerEvalCalls, 1);
    assert.equal(app.getInFlightCount(slowIp), 1);

    const req2 = http.request({
      host: '127.0.0.1',
      port,
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': slowIp },
    });
    req2.on('error', () => {});
    req2.end(JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }));
    await new Promise((r) => setTimeout(r, 25));
    assert.equal(app.getInFlightCount(slowIp), 2);

    // 3rd concurrent request on POOL_SIZE=1 hits 429
    const third = await rawRequest(port, {
      method: 'POST',
      path: '/api/eval',
      headers: { 'Content-Type': 'application/json', 'Fly-Client-IP': slowIp },
      body: JSON.stringify({ packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: [] }),
    });
    assert.equal(third.status, 429);

    req2.destroy();
    await new Promise((r) => setTimeout(r, 30));
    assert.equal(app.getInFlightCount(slowIp), 1);

    req1.destroy();
    await new Promise((r) => setTimeout(r, 30));
    assert.equal(app.getInFlightCount(slowIp), 1);

    releaseSlowEval();
    await new Promise((r) => setTimeout(r, 40));
    assert.equal(app.getInFlightCount(slowIp), 0);
    assert.equal(workerEvalCalls, 1);

    // 2. Rotating IPv6 interface IDs in the same /64 share one 60-burst bucket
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
    assert.equal(hit429, true);

    // 3. Repeated 504 timeouts incur 15-token penalties, exhausting burst in 4 calls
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
    assert.equal(penalized.status, 429);
  } finally {
    await app.close();
    pool.shutdown();
  }
});

test('LeanWorker enforces 64 KiB stdin limit and avoids duplicate Windows env keys', async () => {
  const worker = new LeanWorker({ workerId: 99 });
  try {
    await assert.rejects(
      () => worker.send({ cmd: 'eval', pad: 'x'.repeat(70000) }),
      (err) => err?.statusCode === 413 && /64 KiB/i.test(err.message)
    );
    const env = buildLeanEnv();
    const lowerKeys = Object.keys(env).map((k) => k.toLowerCase());
    assert.equal(new Set(lowerKeys).size, lowerKeys.length, 'buildLeanEnv must not emit case-duplicate env keys');
  } finally {
    worker.shutdown();
  }
});

test('LeanWorker shutdown during startup settles immediately without 20s hang', async () => {
  const worker = new LeanWorker({
    workerId: 1,
    startupTimeoutMs: 20000,
    workerExe: process.execPath,
    workerArgs: ['-e', 'setInterval(() => {}, 10000);'],
    cwd: os.tmpdir(),
  });
  try {
    const t0 = Date.now();
    const startP = worker.start();
    const sendP = worker.send({ cmd: 'ping' });
    await new Promise((r) => setTimeout(r, 40));
    worker.shutdown();
    await assert.rejects(() => startP, /shutting down/i);
    await assert.rejects(() => sendP, /shutting down/i);
    assert.ok(Date.now() - t0 < 2000, 'shutdown during startup must settle immediately');
    assert.equal(worker.startupTimer, null);
    assert.equal(worker.reserved, 0);
    assert.equal(worker.queue.length, 0);
  } finally {
    worker.shutdown();
  }
});

test('LeanWorker startup timeout rejects queued items cleanly', async () => {
  const worker = new LeanWorker({
    workerId: 2,
    startupTimeoutMs: 120,
    workerExe: process.execPath,
    workerArgs: ['-e', 'setInterval(() => {}, 10000);'],
    cwd: os.tmpdir(),
  });
  try {
    const startP = worker.start();
    const queuedP = new Promise((resolve, reject) => {
      worker.queue.push({ id: 'q1', wire: '{}', resolve, reject, retriesLeft: 0, timeoutMs: 1000 });
    });
    await assert.rejects(() => startP, /timed out/i);
    await assert.rejects(() => queuedP, /timed out/i);
    assert.equal(worker.startupTimer, null);
    assert.equal(worker.queue.length, 0);
  } finally {
    worker.shutdown();
  }
});

test('LeanWorker microtask shutdown race after ready does not leave hanging send()', async () => {
  const readyScript = `
    process.stdout.write(JSON.stringify({ type: 'ready', leanVersion: '4.33.1' }) + '\\n');
    process.stdin.resume();
  `;
  const worker = new LeanWorker({
    workerId: 3,
    startupTimeoutMs: 5000,
    workerExe: process.execPath,
    workerArgs: ['-e', readyScript],
    cwd: os.tmpdir(),
  });
  try {
    await worker.start();
    const sendP = worker.send({ cmd: 'ping' });
    // Invoke shutdown synchronously on the same tick before ensureStarted() microtask resumes
    worker.shutdown();
    await assert.rejects(() => sendP, /shutting down/i);
    assert.equal(worker.reserved, 0);
    assert.equal(worker.queue.length, 0);
  } finally {
    worker.shutdown();
  }
});

test('LeanWorker spawn-error increments consecutiveFailures and applies exponential backoff', async () => {
  let spawnCalls = 0;
  const fakeSpawn = () => {
    spawnCalls += 1;
    const child = new EventEmitter();
    child.stdin = new PassThrough();
    child.stdout = new PassThrough();
    child.stderr = new PassThrough();
    child.kill = () => {};
    queueMicrotask(() => {
      const err = new Error('spawn ENOENT');
      err.code = 'ENOENT';
      child.emit('error', err);
    });
    return child;
  };

  const worker = new LeanWorker({
    workerId: 4,
    baseRestartDelayMs: 20,
    maxRestartDelayMs: 100,
    workerExe: 'fake-missing-engine',
    spawnFn: fakeSpawn,
  });
  try {
    await assert.rejects(() => worker.start(), /ENOENT/);
    assert.equal(worker.consecutiveFailures, 1);
    assert.equal(worker.getRestartDelayMs(), 40);

    // Wait for backoff retries and confirm consecutiveFailures climbs and caps cleanly
    await new Promise((r) => setTimeout(r, 220));
    assert.ok(spawnCalls >= 2, `Expected scheduled retries, got ${spawnCalls}`);
    assert.ok(worker.consecutiveFailures >= 2, `Expected consecutiveFailures >= 2, got ${worker.consecutiveFailures}`);
    assert.ok(worker.getRestartDelayMs() <= 100);
    assert.ok(worker.getRestartDelayMs() > 40);
  } finally {
    worker.shutdown();
  }
});

test('check_hygiene.mjs strips Lean char literals & raw strings and avoids URL false positives', () => {
  const withCharQuote = `def q : Char := '"'\ntheorem bad : True := by sorry\n`;
  assert.match(stripLeanCommentsAndStrings(withCharQuote), /\bsorry\b/);

  const withRawStr = `def doc := r#"mentions "sorry" safely"#\n`;
  assert.doesNotMatch(stripLeanCommentsAndStrings(withRawStr), /\bsorry\b/);

  const withPrimeIdent = `def x' := sorry\n`;
  assert.match(stripLeanCommentsAndStrings(withPrimeIdent), /\bsorry\b/);

  assert.equal(USER_DIR_RE.test('https://example.com/users/alice/profile'), false);
  assert.equal(DRIVE_PATH_RE.test('https://example.com/users/alice/profile'), false);
  const unixHome = ['', 'Users', 'alice', 'project'].join('/');
  const winHome = ['C:', 'Users', 'alice', 'project'].join('\\');
  assert.equal(USER_DIR_RE.test(`"${unixHome}"`), true);
  assert.equal(USER_DIR_RE.test(winHome), true);
  assert.equal(DRIVE_PATH_RE.test(winHome), true);
});
