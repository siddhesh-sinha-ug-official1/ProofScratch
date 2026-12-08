import { LeanWorker } from './leanWorker.mjs';

function parsePoolSize(raw) {
  const n = Number(raw);
  if (!Number.isInteger(n) || n < 1) return 1;
  return Math.min(n, 16);
}

/**
 * Shared pull-queue WorkerPool with synchronous load reservation so concurrent bursts
 * distribute evenly across idle workers and strictly enforce `maxPending`.
 */
export class WorkerPool {
  constructor(options = {}) {
    this.size = parsePoolSize(options.size ?? process.env.POOL_SIZE ?? 1);
    this.maxPending = options.maxPending ?? 64;
    this.requestTimeoutMs = options.requestTimeoutMs ?? 4000;
    this.queueWaitTimeoutMs = options.queueWaitTimeoutMs ?? 8000;
    this.pendingQueue = [];
    this.shuttingDown = false;
    const workerFactory =
      typeof options.workerFactory === 'function'
        ? options.workerFactory
        : (idx) =>
            new LeanWorker({
              workerId: idx,
              requestTimeoutMs: this.requestTimeoutMs,
              startupTimeoutMs: options.startupTimeoutMs ?? 20000,
              onIdle: () => this.dispatchNext(),
            });
    this.workers = Array.from({ length: this.size }, (_, idx) => workerFactory(idx, () => this.dispatchNext()));
  }

  async start() {
    const results = await Promise.allSettled(this.workers.map((w) => w.start()));
    const succeeded = results.filter((r) => r.status === 'fulfilled').length;
    if (succeeded === 0) {
      const firstErr = results.find((r) => r.status === 'rejected')?.reason;
      throw firstErr || new Error('Failed to start any Lean worker');
    }
    this.dispatchNext();
  }

  totalPending() {
    const active = this.workers.reduce((sum, w) => sum + w.getLoad(), 0);
    return active + this.pendingQueue.length;
  }

  findIdleWorker() {
    for (const w of this.workers) {
      if (w.isIdle()) return w;
    }
    return null;
  }

  dispatchNext() {
    if (this.shuttingDown) return;
    while (this.pendingQueue.length > 0) {
      const now = Date.now();
      while (this.pendingQueue.length > 0 && this.pendingQueue[0].deadline <= now) {
        const stale = this.pendingQueue.shift();
        clearTimeout(stale.timer);
        stale.cleanupAbort?.();
        const err = new Error('Lean evaluation timed out waiting in queue.');
        err.statusCode = 503;
        stale.reject(err);
      }
      if (this.pendingQueue.length === 0) break;

      const worker = this.findIdleWorker();
      if (!worker) {
        // Trigger recovery on any dead worker without an active start/restart timer
        for (const w of this.workers) {
          if (!w.proc && !w.readyPromise && !w.restartTimer) {
            w.ensureStarted()
              .then(() => this.dispatchNext())
              .catch(() => this.dispatchNext());
          }
        }
        break;
      }

      const task = this.pendingQueue.shift();
      clearTimeout(task.timer);
      task.cleanupAbort?.();
      if (task.options?.signal?.aborted) {
        const abortErr = new Error('Client aborted request while queued.');
        abortErr.code = 'ABORT_ERR';
        abortErr.statusCode = 499;
        task.reject(abortErr);
        continue;
      }
      // worker.send() increments worker.reserved synchronously before returning its Promise
      worker
        .send(task.payload, task.options)
        .then(task.resolve, task.reject)
        .finally(() => this.dispatchNext());
    }
  }

  send(payload, options = {}) {
    if (this.shuttingDown) {
      const err = new Error('WorkerPool is shutting down.');
      err.statusCode = 503;
      return Promise.reject(err);
    }
    if (options.signal?.aborted) {
      const err = new Error('Client aborted request.');
      err.code = 'ABORT_ERR';
      err.statusCode = 499;
      return Promise.reject(err);
    }
    if (this.totalPending() >= this.maxPending) {
      const err = new Error('Lean evaluation queue is busy — please try again in a moment.');
      err.statusCode = 503;
      return Promise.reject(err);
    }
    const idle = this.findIdleWorker();
    if (idle && this.pendingQueue.length === 0) {
      return idle.send(payload, options).finally(() => this.dispatchNext());
    }

    const waitMs = options.queueWaitTimeoutMs ?? this.queueWaitTimeoutMs;
    return new Promise((resolve, reject) => {
      const entry = {
        payload,
        options,
        resolve,
        reject,
        deadline: Date.now() + waitMs,
        timer: null,
        cleanupAbort: null,
      };
      const onAbort = () => {
        const idx = this.pendingQueue.indexOf(entry);
        if (idx >= 0) {
          this.pendingQueue.splice(idx, 1);
          clearTimeout(entry.timer);
          entry.cleanupAbort?.();
          const err = new Error('Client aborted request while queued.');
          err.code = 'ABORT_ERR';
          err.statusCode = 499;
          entry.reject(err);
        }
      };
      if (options.signal) {
        options.signal.addEventListener('abort', onAbort, { once: true });
        entry.cleanupAbort = () => options.signal.removeEventListener('abort', onAbort);
      }
      entry.timer = setTimeout(() => {
        const idx = this.pendingQueue.indexOf(entry);
        if (idx >= 0) {
          this.pendingQueue.splice(idx, 1);
          entry.cleanupAbort?.();
          const err = new Error('Lean evaluation timed out waiting in queue.');
          err.statusCode = 503;
          entry.reject(err);
        }
      }, waitMs);
      entry.timer.unref?.();
      this.pendingQueue.push(entry);
      this.dispatchNext();
    });
  }

  getStatus({ includePid = false } = {}) {
    const workers = this.workers.map((w) => w.getStatus({ includePid }));
    const readyCount = workers.filter((w) => w.ready).length;
    return {
      ok: readyCount > 0,
      poolSize: this.size,
      readyWorkers: readyCount,
      totalPending: this.totalPending(),
      queued: this.pendingQueue.length,
      leanVersion: workers.find((w) => w.leanVersion)?.leanVersion || 'unknown',
      workers,
    };
  }

  shutdown() {
    this.shuttingDown = true;
    while (this.pendingQueue.length > 0) {
      const entry = this.pendingQueue.shift();
      clearTimeout(entry.timer);
      entry.cleanupAbort?.();
      const err = new Error('WorkerPool shutting down');
      err.statusCode = 503;
      entry.reject(err);
    }
    for (const w of this.workers) {
      w.shutdown();
    }
  }
}
