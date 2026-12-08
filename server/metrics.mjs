/**
 * Zero-dependency rolling telemetry and structured JSON logger for ProofScratch.
 */

const MAX_LATENCY_SAMPLES = 512;

export class ServerMetrics {
  constructor({ startedAt = Date.now(), logRequests = false } = {}) {
    this.startedAt = startedAt;
    this.logRequests = logRequests;
    this.requestsTotal = 0;
    this.evalTotal = 0;
    this.evalSolved = 0;
    this.evalTimeouts = 0;
    this.evalErrors = 0;
    this.rateLimited = 0;
    this.evalLatenciesMs = [];
  }

  recordRequest(entry) {
    this.requestsTotal += 1;
    if (this.logRequests) {
      console.log(
        JSON.stringify({
          ts: new Date().toISOString(),
          event: 'http_request',
          ...entry,
        })
      );
    }
  }

  recordRateLimit() {
    this.rateLimited += 1;
  }

  recordEval({ durationMs, solved = false, timedOut = false, failed = false }) {
    this.evalTotal += 1;
    if (solved) this.evalSolved += 1;
    if (timedOut) this.evalTimeouts += 1;
    if (failed) this.evalErrors += 1;
    if (Number.isFinite(durationMs) && durationMs >= 0) {
      this.evalLatenciesMs.push(durationMs);
      if (this.evalLatenciesMs.length > MAX_LATENCY_SAMPLES) {
        this.evalLatenciesMs.shift();
      }
    }
  }

  percentile(p) {
    if (this.evalLatenciesMs.length === 0) return 0;
    const sorted = [...this.evalLatenciesMs].sort((a, b) => a - b);
    const idx = Math.min(sorted.length - 1, Math.max(0, Math.ceil((p / 100) * sorted.length) - 1));
    return Math.round(sorted[idx] * 10) / 10;
  }

  snapshot({ poolStatus, staticCache }) {
    const workerRestarts = (poolStatus?.workers || []).reduce(
      (sum, w) => sum + (w.restarts || 0),
      0
    );
    return {
      ok: true,
      uptimeMs: Date.now() - this.startedAt,
      requestsTotal: this.requestsTotal,
      eval: {
        total: this.evalTotal,
        solved: this.evalSolved,
        timeouts: this.evalTimeouts,
        errors: this.evalErrors,
        latencyMs: {
          p50: this.percentile(50),
          p95: this.percentile(95),
          p99: this.percentile(99),
          samples: this.evalLatenciesMs.length,
        },
      },
      rateLimited: this.rateLimited,
      pool: {
        readyWorkers: poolStatus?.readyWorkers ?? 0,
        poolSize: poolStatus?.poolSize ?? 0,
        totalPending: poolStatus?.totalPending ?? 0,
        workerRestarts,
      },
      staticCache: staticCache || { entries: 0, bytes: 0 },
    };
  }
}
