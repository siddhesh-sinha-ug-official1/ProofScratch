import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const PROJECT_ROOT = path.resolve(__dirname, '..');
export const LEAN_DIR = path.join(PROJECT_ROOT, 'lean');
export const CACHE_TMP =
  process.env.PROOFSCRATCH_TMP_DIR || path.join(PROJECT_ROOT, '.cache', 'tmp');

const IS_WIN = process.platform === 'win32';
const IS_MAC = process.platform === 'darwin';
export const MAX_STDIN_LINE_BYTES = 65536;
const MAX_STDOUT_LINE_BYTES = 2 * 1024 * 1024;

function joinUniquePaths(parts, sep) {
  const seen = new Set();
  const out = [];
  for (const part of parts) {
    if (!part) continue;
    for (const seg of String(part).split(sep)) {
      if (!seg) continue;
      const key = IS_WIN ? seg.toLowerCase() : seg;
      if (!seen.has(key)) {
        seen.add(key);
        out.push(seg);
      }
    }
  }
  return out.join(sep);
}

function makeShutdownError() {
  const err = new Error('Worker shutting down');
  err.statusCode = 503;
  return err;
}

export function normalizeToolchainDirName(raw) {
  const trimmed = String(raw || '').trim();
  if (!trimmed) return 'leanprover--lean4---v4.33.1';
  if (trimmed.includes('---')) return trimmed;
  return trimmed.replace(/\//g, '--').replace(/:/g, '---');
}

export function readConfiguredToolchainDirName() {
  const tcFile = path.join(LEAN_DIR, 'lean-toolchain');
  if (existsSync(tcFile)) {
    try {
      const content = readFileSync(tcFile, 'utf8').trim();
      if (content) return normalizeToolchainDirName(content);
    } catch {
      // Fall through to default
    }
  }
  return 'leanprover--lean4---v4.33.1';
}

export function resolveDefaultElanHome() {
  if (process.env.ELAN_HOME) return process.env.ELAN_HOME;
  if (IS_WIN) {
    const userProfile = process.env.USERPROFILE || process.env.HOME || '';
    return userProfile ? path.join(userProfile, '.elan') : path.join(PROJECT_ROOT, '.elan');
  }
  return path.join(process.env.HOME || '/root', '.elan');
}

export function resolveLeanPaths() {
  const elanHome = resolveDefaultElanHome();
  const toolchainName = readConfiguredToolchainDirName();
  const toolchainDir =
    process.env.LEAN_SYSROOT ||
    process.env.PROOFSCRATCH_LEAN_TOOLCHAIN ||
    path.join(elanHome, 'toolchains', toolchainName);
  const toolchainBin = path.join(toolchainDir, 'bin');
  const toolchainLibLean = path.join(toolchainDir, 'lib', 'lean');
  const toolchainLibBase = path.join(toolchainDir, 'lib');
  const elanBin = path.join(elanHome, 'bin');
  const workerExe =
    process.env.PROOFSCRATCH_ENGINE_BIN ||
    path.join(
      LEAN_DIR,
      '.lake',
      'build',
      'bin',
      IS_WIN ? 'proofscratch-engine.exe' : 'proofscratch-engine'
    );
  const leanExe = path.join(toolchainBin, IS_WIN ? 'lean.exe' : 'lean');
  return {
    elanHome,
    toolchainDir,
    toolchainBin,
    toolchainLibLean,
    toolchainLibBase,
    elanBin,
    workerExe,
    leanExe,
  };
}

export function buildLeanEnv() {
  mkdirSync(CACHE_TMP, { recursive: true });
  const paths = resolveLeanPaths();
  const leanLib = path.join(LEAN_DIR, '.lake', 'build', 'lib', 'lean');
  const sep = path.delimiter;
  const existingPath = process.env.PATH || (IS_WIN ? process.env.Path || '' : '');
  const newPath = joinUniquePaths([paths.toolchainBin, paths.elanBin, existingPath], sep);
  const leanPath = joinUniquePaths([leanLib, paths.toolchainLibLean, process.env.LEAN_PATH], sep);

  const env = {
    ELAN_HOME: paths.elanHome,
    LEAN_SYSROOT: paths.toolchainDir,
    LEAN_PATH: leanPath,
    PATH: newPath,
    TEMP: CACHE_TMP,
    TMP: CACHE_TMP,
  };

  if (IS_WIN) {
    for (const k of ['SystemRoot', 'ComSpec', 'WINDIR', 'OS', 'USERPROFILE']) {
      const val = process.env[k] || process.env[k.toUpperCase()];
      if (val) env[k] = val;
    }
  } else {
    env.TMPDIR = CACHE_TMP;
    if (process.env.HOME) env.HOME = process.env.HOME;
    if (process.env.LANG) env.LANG = process.env.LANG;
    if (IS_MAC) {
      env.DYLD_LIBRARY_PATH = joinUniquePaths(
        [paths.toolchainLibLean, paths.toolchainLibBase, process.env.DYLD_LIBRARY_PATH],
        ':'
      );
    } else {
      env.LD_LIBRARY_PATH = joinUniquePaths(
        [paths.toolchainLibLean, paths.toolchainLibBase, process.env.LD_LIBRARY_PATH],
        ':'
      );
    }
  }

  return env;
}

export class LeanWorker {
  constructor(options = {}) {
    this.workerId = options.workerId ?? 0;
    this.requestTimeoutMs = options.requestTimeoutMs ?? 4000;
    this.startupTimeoutMs = options.startupTimeoutMs ?? 20000;
    this.baseRestartDelayMs = options.baseRestartDelayMs ?? 250;
    this.maxRestartDelayMs = options.maxRestartDelayMs ?? 5000;
    this.workerExe = options.workerExe ?? null;
    this.workerArgs = Array.isArray(options.workerArgs) ? options.workerArgs : [];
    this.cwd = options.cwd ?? LEAN_DIR;
    this.spawnFn = typeof options.spawnFn === 'function' ? options.spawnFn : spawn;
    this.onIdle = typeof options.onIdle === 'function' ? options.onIdle : null;
    this.proc = null;
    this.readyPromise = null;
    this.rejectReady = null;
    this.startupTimer = null;
    this.isReady = false;
    this.leanVersion = null;
    this.restarts = 0;
    this.consecutiveFailures = 0;
    this.reqCounter = 0;
    this.reserved = 0;
    this.queue = [];
    this.inFlight = null;
    this.shuttingDown = false;
    this.lastStderr = [];
    this.restartTimer = null;
    this.stdoutChunks = [];
    this.stdoutBytes = 0;
  }

  buildEnv() {
    return buildLeanEnv();
  }

  getRestartDelayMs({ immediate = false } = {}) {
    if (immediate) return 0;
    return Math.min(
      this.maxRestartDelayMs,
      this.baseRestartDelayMs * Math.pow(2, Math.min(this.consecutiveFailures, 5))
    );
  }

  isIdle() {
    return Boolean(
      this.proc &&
        this.isReady &&
        !this.shuttingDown &&
        this.reserved === 0 &&
        !this.inFlight &&
        this.queue.length === 0
    );
  }

  async ensureStarted() {
    if (this.shuttingDown) {
      throw makeShutdownError();
    }
    if (this.proc && this.isReady) return;
    if (this.readyPromise) return this.readyPromise;
    return this.start();
  }

  start() {
    if (this.shuttingDown) {
      return Promise.reject(makeShutdownError());
    }
    if (this.restartTimer) {
      clearTimeout(this.restartTimer);
      this.restartTimer = null;
    }
    const workerExe = this.workerExe || resolveLeanPaths().workerExe;
    if (this.spawnFn === spawn && !existsSync(workerExe)) {
      this.consecutiveFailures += 1;
      return Promise.reject(
        new Error(`Compiled Lean worker not found at ${workerExe}. Run 'lake build' in lean/ first.`)
      );
    }

    this.killCurrent();
    this.lastStderr = [];
    this.stdoutChunks = [];
    this.stdoutBytes = 0;

    let child;
    try {
      child = this.spawnFn(workerExe, this.workerArgs, {
        cwd: this.cwd,
        env: this.buildEnv(),
        stdio: ['pipe', 'pipe', 'pipe'],
        windowsHide: true,
      });
    } catch (err) {
      this.consecutiveFailures += 1;
      return Promise.reject(err);
    }
    this.proc = child;
    this.isReady = false;

    child.stdin.on('error', (err) => {
      if (this.proc === child && !this.shuttingDown) {
        this.handleUnexpectedExit(`stdin error: ${err.code || err.message}`);
      }
    });

    let resolveReady;
    let rejectReadyPromise;
    const pendingPromise = new Promise((resolve, reject) => {
      resolveReady = resolve;
      rejectReadyPromise = reject;
    });
    this.readyPromise = pendingPromise;

    let settled = false;
    let timer = null;
    const finishReady = (err) => {
      if (settled) return;
      settled = true;
      if (timer && this.startupTimer === timer) {
        clearTimeout(timer);
        this.startupTimer = null;
      } else if (timer) {
        clearTimeout(timer);
      }
      if (this.rejectReady === finishReady) {
        this.rejectReady = null;
      }
      if (this.readyPromise === pendingPromise) {
        this.readyPromise = null;
      }
      if (err) rejectReadyPromise(err);
      else resolveReady();
    };
    this.rejectReady = finishReady;

    timer = setTimeout(() => {
      if (this.startupTimer === timer) {
        this.startupTimer = null;
      }
      const timeoutErr = new Error(
        `Lean worker #${this.workerId} startup timed out after ${this.startupTimeoutMs}ms`
      );
      if (this.proc === child) {
        this.killCurrent(timeoutErr);
      } else {
        finishReady(timeoutErr);
      }
      this.rejectAllQueued(timeoutErr);
      if (!this.shuttingDown) {
        this.restarts += 1;
        this.consecutiveFailures += 1;
        this.scheduleRestart();
      }
      this.onIdle?.();
    }, this.startupTimeoutMs);
    timer.unref?.();
    this.startupTimer = timer;

    const processLine = (lineStr) => {
      const trimmed = lineStr.trim();
      if (!trimmed) return;
      let msg;
      try {
        msg = JSON.parse(trimmed);
      } catch {
        return;
      }

      if (msg.type === 'ready') {
        if (this.shuttingDown) {
          finishReady(makeShutdownError());
          return;
        }
        this.isReady = true;
        this.leanVersion = msg.leanVersion || '4.33.1';
        this.consecutiveFailures = 0;
        finishReady(null);
        this.drainQueue();
        this.notifyIdleIfFree();
        return;
      }

      if (this.inFlight) {
        const item = this.inFlight;
        if (!msg.id || msg.id === item.id) {
          this.inFlight = null;
          clearTimeout(item.timer);
          item.resolve(msg);
          this.drainQueue();
          this.notifyIdleIfFree();
        }
      }
    };

    child.stdout.on('data', (chunk) => {
      if (this.proc !== child) return;
      let start = 0;
      for (let i = 0; i < chunk.length; i++) {
        if (chunk[i] === 0x0a) {
          const slice = chunk.subarray(start, i);
          const totalLen = this.stdoutBytes + slice.length;
          this.stdoutChunks.push(slice);
          const fullBuf = Buffer.concat(this.stdoutChunks, totalLen);
          this.stdoutChunks = [];
          this.stdoutBytes = 0;
          start = i + 1;
          if (totalLen > MAX_STDOUT_LINE_BYTES) {
            const err = new Error('Lean worker stdout exceeded 2 MiB limit');
            err.statusCode = 502;
            this.handleStdoutOverflow(err, finishReady);
            return;
          }
          processLine(fullBuf.toString('utf8'));
        }
      }
      if (start < chunk.length) {
        const rem = chunk.subarray(start);
        this.stdoutBytes += rem.length;
        if (this.stdoutBytes > MAX_STDOUT_LINE_BYTES) {
          this.stdoutChunks = [];
          this.stdoutBytes = 0;
          const err = new Error('Lean worker stdout exceeded 2 MiB limit');
          err.statusCode = 502;
          this.handleStdoutOverflow(err, finishReady);
          return;
        }
        this.stdoutChunks.push(rem);
      }
    });

    child.stderr.on('data', (chunk) => {
      const text = chunk.toString('utf8').trim();
      if (text) {
        this.lastStderr.push(text);
        if (this.lastStderr.length > 20) this.lastStderr.shift();
      }
    });

    child.on('error', (err) => {
      if (this.proc === child) {
        finishReady(err);
        this.handleUnexpectedExit(`spawn error: ${err.message}`);
      }
    });

    child.on('exit', (code, signal) => {
      if (this.proc !== child) return;
      const stderrTail = this.lastStderr.join(' | ');
      const reason = `exit code=${code} signal=${signal}${stderrTail ? ` stderr=${stderrTail}` : ''}`;
      if (!settled) {
        finishReady(new Error(`Lean worker #${this.workerId} exited before ready (${reason})`));
      }
      this.handleUnexpectedExit(reason);
    });

    return pendingPromise;
  }

  handleStdoutOverflow(err, finishReady) {
    this.killCurrent(err);
    if (this.inFlight) {
      const failed = this.inFlight;
      this.inFlight = null;
      clearTimeout(failed.timer);
      failed.reject(err);
    }
    finishReady?.(err);
    if (!this.shuttingDown) {
      this.restarts += 1;
      this.scheduleRestart({ immediate: true });
    }
  }

  notifyIdleIfFree() {
    if (this.isIdle() && this.onIdle) {
      queueMicrotask(() => {
        if (this.isIdle() && this.onIdle) this.onIdle();
      });
    }
  }

  killCurrent(reason = null) {
    this.isReady = false;
    if (this.startupTimer) {
      clearTimeout(this.startupTimer);
      this.startupTimer = null;
    }
    const rejectPendingReady = this.rejectReady;
    this.rejectReady = null;
    this.readyPromise = null;
    this.stdoutChunks = [];
    this.stdoutBytes = 0;
    if (this.proc) {
      const p = this.proc;
      this.proc = null;
      try {
        p.kill('SIGKILL');
      } catch {
        // Ignore already-exited process
      }
    }
    if (rejectPendingReady) {
      rejectPendingReady(reason || new Error(`Lean worker #${this.workerId} stopped before ready`));
    }
  }

  rejectAllQueued(err) {
    while (this.queue.length > 0) {
      this.queue.shift().reject(err);
    }
  }

  scheduleRestart({ immediate = false } = {}) {
    if (this.shuttingDown || this.proc || this.restartTimer) return;
    const delayMs = this.getRestartDelayMs({ immediate });
    this.restartTimer = setTimeout(() => {
      this.restartTimer = null;
      if (!this.shuttingDown && !this.proc) {
        this.start().catch((err) => {
          this.rejectAllQueued(err);
          this.scheduleRestart();
          this.onIdle?.();
        });
      }
    }, delayMs);
    this.restartTimer.unref?.();
  }

  handleUnexpectedExit(reason) {
    const exitErr = new Error(`Lean worker #${this.workerId} crashed (${reason})`);
    exitErr.statusCode = 503;
    this.killCurrent(exitErr);

    if (this.inFlight) {
      const failed = this.inFlight;
      this.inFlight = null;
      clearTimeout(failed.timer);
      if (failed.retriesLeft > 0 && !this.shuttingDown) {
        failed.retriesLeft -= 1;
        this.queue.unshift(failed);
      } else {
        failed.reject(exitErr);
      }
    }

    if (!this.shuttingDown) {
      this.restarts += 1;
      this.consecutiveFailures += 1;
      this.scheduleRestart();
    } else {
      this.rejectAllQueued(makeShutdownError());
    }
  }

  async send(payload, options = {}) {
    if (this.shuttingDown) {
      throw makeShutdownError();
    }
    const retriesLeft = options.retries ?? 0;
    const timeoutMs = options.timeoutMs ?? this.requestTimeoutMs;
    const id = `w${this.workerId}_req_${++this.reqCounter}`;
    const wire = JSON.stringify({ ...payload, id });
    if (Buffer.byteLength(wire, 'utf8') + 1 > MAX_STDIN_LINE_BYTES) {
      const err = new Error('Request exceeds 64 KiB limit');
      err.statusCode = 413;
      throw err;
    }

    this.reserved += 1;
    let movedToQueue = false;
    try {
      await this.ensureStarted();
      if (this.shuttingDown) {
        throw makeShutdownError();
      }
      return await new Promise((resolve, reject) => {
        this.reserved -= 1;
        movedToQueue = true;
        this.queue.push({ id, wire, resolve, reject, retriesLeft, timeoutMs });
        this.drainQueue();
      });
    } finally {
      if (!movedToQueue) {
        this.reserved = Math.max(0, this.reserved - 1);
      }
    }
  }

  drainQueue() {
    if (this.shuttingDown) {
      this.rejectAllQueued(makeShutdownError());
      return;
    }
    if (this.inFlight || this.queue.length === 0) return;
    if (!this.proc || !this.isReady || !this.proc.stdin.writable) {
      if (!this.readyPromise && !this.restartTimer) {
        this.start().catch((err) => {
          this.rejectAllQueued(err);
          this.scheduleRestart();
          this.onIdle?.();
        });
      }
      return;
    }

    const item = this.queue.shift();
    this.inFlight = item;

    item.timer = setTimeout(() => {
      if (this.inFlight === item) {
        this.inFlight = null;
        this.killCurrent();
        this.restarts += 1;
        const timeoutErr = new Error(
          `Lean evaluation timed out after ${item.timeoutMs}ms (worker restarted)`
        );
        timeoutErr.code = 'LEAN_TIMEOUT';
        timeoutErr.statusCode = 504;
        item.reject(timeoutErr);
        this.scheduleRestart({ immediate: true });
      }
    }, item.timeoutMs);

    try {
      this.proc.stdin.write(item.wire + '\n');
    } catch (err) {
      clearTimeout(item.timer);
      this.inFlight = null;
      this.handleUnexpectedExit(`stdin write failed: ${err.message}`);
      item.reject(err);
    }
  }

  getLoad() {
    return this.reserved + (this.inFlight ? 1 : 0) + this.queue.length;
  }

  getStatus({ includePid = false } = {}) {
    const status = {
      workerId: this.workerId,
      ready: this.isReady,
      leanVersion: this.leanVersion,
      restarts: this.restarts,
      busy: Boolean(this.inFlight || this.reserved > 0),
      queueLength: this.queue.length,
    };
    if (includePid) {
      status.pid = this.proc?.pid ?? null;
    }
    return status;
  }

  shutdown() {
    this.shuttingDown = true;
    const shutdownErr = makeShutdownError();
    if (this.restartTimer) {
      clearTimeout(this.restartTimer);
      this.restartTimer = null;
    }
    if (this.inFlight) {
      clearTimeout(this.inFlight.timer);
      const item = this.inFlight;
      this.inFlight = null;
      item.reject(shutdownErr);
    }
    this.rejectAllQueued(shutdownErr);
    this.killCurrent(shutdownErr);
  }
}
