import net from 'node:net';

/**
 * Peer-scoped client IP resolution, LRU per-IP token-bucket rate limiter,
 * and concurrent in-flight evaluation guard.
 */

export function normalizeIp(ip) {
  const s = String(ip || '').trim();
  return s.startsWith('::ffff:') ? s.slice(7) : s;
}

/**
 * Expands a valid IPv6 literal into 8 16-bit hex groups and returns its `/64`
 * prefix (`h0:h1:h2:h3::/64`) so rotating interface IDs within a single `/64`
 * allocation cannot bypass per-IP rate/concurrency caps or thrash the LRU map.
 * Loopback (`::1`) and IPv4 addresses are returned normalized as-is.
 */
export function bucketKeyForIp(ip) {
  const norm = normalizeIp(ip).toLowerCase();
  if (!norm || norm === '::1' || net.isIP(norm) !== 6) {
    return norm;
  }
  const zoneIdx = norm.indexOf('%');
  const bare = zoneIdx >= 0 ? norm.slice(0, zoneIdx) : norm;
  const halves = bare.split('::');
  if (halves.length > 2) return norm;

  const parseSide = (part) => {
    if (!part) return [];
    const tokens = part.split(':');
    const out = [];
    for (const tok of tokens) {
      if (tok.includes('.')) {
        const octets = tok.split('.').map(Number);
        if (octets.length !== 4 || octets.some((o) => !Number.isInteger(o) || o < 0 || o > 255)) {
          return null;
        }
        out.push(((octets[0] << 8) | octets[1]).toString(16));
        out.push(((octets[2] << 8) | octets[3]).toString(16));
      } else {
        const v = Number.parseInt(tok, 16);
        if (!Number.isInteger(v) || v < 0 || v > 0xffff) return null;
        out.push(v.toString(16));
      }
    }
    return out;
  };

  const left = parseSide(halves[0]);
  if (!left) return norm;
  let groups;
  if (halves.length === 2) {
    const right = parseSide(halves[1]);
    if (!right) return norm;
    const missing = 8 - (left.length + right.length);
    if (missing < 0) return norm;
    groups = [...left, ...Array(missing).fill('0'), ...right];
  } else {
    groups = left;
  }
  if (groups.length !== 8) return norm;
  return `${groups.slice(0, 4).join(':')}::/64`;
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
  constructor({ host = '127.0.0.1', trustProxy = '', poolSize = 1 } = {}) {
    this.host = host;
    this.trustProxy = trustProxy;
    this.ipBuckets = new Map();
    this.ipInFlight = new Map();
    this.maxRateEntries = 10000;
    this.rateRefillPublic = 3.0;
    this.rateBurstPublic = 60;
    // Scale public per-IP concurrency with pool size (2 on POOL_SIZE=1, up to 8)
    // so a single client cannot monopolize the worker queue.
    this.maxConcurrentPublic = Math.min(8, Math.max(2, Number(poolSize || 1) * 2));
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
    const peer = req.socket?.remoteAddress || '';
    if (!peer) return '';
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
    const key = bucketKeyForIp(ip);
    const isLan = this.isLanDirectClient(ip);
    const burst = isLan ? this.rateBurstLan : this.rateBurstPublic;
    const refill = isLan ? this.rateRefillLan : this.rateRefillPublic;
    const now = Date.now();
    let bucket = this.ipBuckets.get(key);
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
      this.ipBuckets.set(key, bucket);
    } else {
      // Refresh insertion order for true LRU eviction
      this.ipBuckets.delete(key);
      this.ipBuckets.set(key, bucket);
    }
    const elapsedSec = Math.max(0, (now - bucket.last) / 1000);
    bucket.tokens = Math.min(burst, bucket.tokens + elapsedSec * refill);
    bucket.last = now;
    if (bucket.tokens < cost) return false;
    bucket.tokens -= cost;
    return true;
  }

  /**
   * Deduct extra rate-limit tokens after expensive worker-recycling faults
   * (e.g., 504 LEAN_TIMEOUT or 502 stdout overflow) so abusive clients hit 429 quickly.
   */
  penalize(ip, cost = 15, { exempt = false } = {}) {
    if (exempt || cost <= 0) return;
    const key = bucketKeyForIp(ip);
    const isLan = this.isLanDirectClient(ip);
    const burst = isLan ? this.rateBurstLan : this.rateBurstPublic;
    const refill = isLan ? this.rateRefillLan : this.rateRefillPublic;
    const now = Date.now();
    let bucket = this.ipBuckets.get(key);
    if (!bucket) {
      bucket = { tokens: burst, last: now };
      this.ipBuckets.set(key, bucket);
    } else {
      const elapsedSec = Math.max(0, (now - bucket.last) / 1000);
      bucket.tokens = Math.min(burst, bucket.tokens + elapsedSec * refill);
      bucket.last = now;
    }
    bucket.tokens = Math.max(-cost, bucket.tokens - cost);
  }

  tryAcquireConcurrency(ip, { exempt = false } = {}) {
    const key = bucketKeyForIp(ip);
    const maxConc = exempt
      ? Number.POSITIVE_INFINITY
      : this.isLanDirectClient(ip)
        ? this.maxConcurrentLan
        : this.maxConcurrentPublic;
    const current = this.ipInFlight.get(key) || 0;
    if (current >= maxConc) return null;

    this.ipInFlight.set(key, current + 1);
    let released = false;
    return () => {
      if (released) return;
      released = true;
      const next = (this.ipInFlight.get(key) || 1) - 1;
      if (next <= 0) this.ipInFlight.delete(key);
      else this.ipInFlight.set(key, next);
    };
  }

  getInFlightCount(ip) {
    return this.ipInFlight.get(bucketKeyForIp(ip)) || 0;
  }

  close() {
    clearInterval(this.pruneTimer);
  }
}
