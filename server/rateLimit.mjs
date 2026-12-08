import net from 'node:net';

/**
 * Peer-scoped client IP resolution, LRU per-IP token-bucket rate limiter,
 * and concurrent in-flight evaluation guard.
 */

export function normalizeIp(ip) {
  const s = String(ip || '').trim();
  return s.startsWith('::ffff:') ? s.slice(7) : s;
}

export function isLoopbackIp(ip) {
  const norm = normalizeIp(ip);
  return norm === '127.0.0.1' || norm === '::1';
}

export function isRfc1918Ip(ip) {
  const norm = normalizeIp(ip);
  if (norm.startsWith('192.168.') || norm.startsWith('10.')) return true;
  const m = /^172\.(\d+)\./.exec(norm);
  return Boolean(m && Number(m[1]) >= 16 && Number(m[1]) <= 31);
}

export function isFlyBridgeOr6pnPeer(ip) {
  const norm = normalizeIp(ip).toLowerCase();
  if (isLoopbackIp(norm)) return true;
  if (norm.startsWith('fdaa:')) return true;
  const m = /^172\.(\d+)\./.exec(norm);
  return Boolean(m && Number(m[1]) >= 16 && Number(m[1]) <= 31);
}

export class RateLimiter {
  constructor({ host = '127.0.0.1', trustProxy = '' } = {}) {
    this.host = host;
    this.trustProxy = trustProxy;
    this.ipBuckets = new Map();
    this.ipInFlight = new Map();
    this.maxRateEntries = 10000;
    this.rateRefillPublic = 3.0;
    this.rateBurstPublic = 60;
    this.maxConcurrentPublic = 8;
    this.rateRefillLan = 6.0;
    this.rateBurstLan = 120;
    this.maxConcurrentLan = 16;

    this.pruneTimer = setInterval(() => {
      const cutoff = Date.now() - 5 * 60 * 1000;
      for (const [ip, bucket] of this.ipBuckets.entries()) {
        if (bucket.last < cutoff) this.ipBuckets.delete(ip);
      }
    }, 60 * 1000);
    this.pruneTimer.unref?.();
  }

  getClientIp(req) {
    const peer = req.socket?.remoteAddress || '127.0.0.1';
    if (this.trustProxy === 'fly' && isFlyBridgeOr6pnPeer(peer)) {
      const flyIp = String(req.headers['fly-client-ip'] || '').trim();
      if (flyIp && net.isIP(flyIp) !== 0) return normalizeIp(flyIp);
    } else if (this.trustProxy === '1' && isLoopbackIp(peer)) {
      const xff = String(req.headers['x-forwarded-for'] || '');
      const parts = xff.split(',').map((s) => s.trim()).filter(Boolean);
      const cand = parts.length > 0 ? parts[parts.length - 1] : '';
      if (cand && net.isIP(cand) !== 0) return normalizeIp(cand);
    }
    return normalizeIp(peer);
  }

  isDirectLoopbackPeer(req) {
    const peer = req.socket?.remoteAddress || '';
    return !this.trustProxy && isLoopbackIp(peer);
  }

  isLanDirectClient(ip) {
    return this.host === '0.0.0.0' && !this.trustProxy && isRfc1918Ip(ip);
  }

  consumeToken(ip, cost = 1, { exempt = false } = {}) {
    if (exempt) return true;
    const isLan = this.isLanDirectClient(ip);
    const burst = isLan ? this.rateBurstLan : this.rateBurstPublic;
    const refill = isLan ? this.rateRefillLan : this.rateRefillPublic;
    const now = Date.now();
    let bucket = this.ipBuckets.get(ip);
    if (!bucket) {
      if (this.ipBuckets.size >= this.maxRateEntries) {
        const cutoff = now - 5 * 60 * 1000;
        let evicted = false;
        for (const [k, b] of this.ipBuckets.entries()) {
          if (b.last < cutoff) {
            this.ipBuckets.delete(k);
            evicted = true;
            break;
          }
        }
        if (!evicted) {
          const oldestKey = this.ipBuckets.keys().next().value;
          if (oldestKey) this.ipBuckets.delete(oldestKey);
        }
      }
      bucket = { tokens: burst, last: now };
      this.ipBuckets.set(ip, bucket);
    } else {
      // Refresh insertion order for true LRU eviction
      this.ipBuckets.delete(ip);
      this.ipBuckets.set(ip, bucket);
    }
    const elapsedSec = Math.max(0, (now - bucket.last) / 1000);
    bucket.tokens = Math.min(burst, bucket.tokens + elapsedSec * refill);
    bucket.last = now;
    if (bucket.tokens < cost) return false;
    bucket.tokens -= cost;
    return true;
  }

  tryAcquireConcurrency(ip, { exempt = false } = {}) {
    const maxConc = exempt
      ? Number.POSITIVE_INFINITY
      : this.isLanDirectClient(ip)
        ? this.maxConcurrentLan
        : this.maxConcurrentPublic;
    const current = this.ipInFlight.get(ip) || 0;
    if (current >= maxConc) return null;

    this.ipInFlight.set(ip, current + 1);
    let released = false;
    return () => {
      if (released) return;
      released = true;
      const next = (this.ipInFlight.get(ip) || 1) - 1;
      if (next <= 0) this.ipInFlight.delete(ip);
      else this.ipInFlight.set(ip, next);
    };
  }

  getInFlightCount(ip) {
    return this.ipInFlight.get(ip) || 0;
  }

  close() {
    clearInterval(this.pruneTimer);
  }
}
