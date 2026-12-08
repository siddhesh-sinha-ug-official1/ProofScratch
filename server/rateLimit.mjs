import net from 'node:net';

function parseIpv6Groups(bare) {
  if (!bare || net.isIP(bare) !== 6) return null;
  const halves = bare.split('::');
  if (halves.length > 2) return null;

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
        out.push((octets[0] << 8) | octets[1]);
        out.push((octets[2] << 8) | octets[3]);
      } else {
        if (!/^[0-9a-f]{1,4}$/.test(tok)) return null;
        out.push(Number.parseInt(tok, 16));
      }
    }
    return out;
  };

  const left = parseSide(halves[0]);
  if (!left) return null;
  let groups;
  if (halves.length === 2) {
    const right = parseSide(halves[1]);
    if (!right) return null;
    const missing = 8 - (left.length + right.length);
    if (missing < 0) return null;
    groups = [...left, ...Array(missing).fill(0), ...right];
  } else {
    groups = left;
  }
  return groups.length === 8 ? groups : null;
}

export function normalizeIp(ip) {
  const s = String(ip || '').trim().toLowerCase();
  if (!s) return '';
  const zoneIdx = s.indexOf('%');
  const bare = zoneIdx >= 0 ? s.slice(0, zoneIdx) : s;
  const kind = net.isIP(bare);
  if (kind === 4) return bare;
  if (kind === 6) {
    const groups = parseIpv6Groups(bare);
    if (groups) {
      if (
        groups[0] === 0 &&
        groups[1] === 0 &&
        groups[2] === 0 &&
        groups[3] === 0 &&
        groups[4] === 0 &&
        groups[5] === 0xffff
      ) {
        return `${groups[6] >> 8}.${groups[6] & 0xff}.${groups[7] >> 8}.${groups[7] & 0xff}`;
      }
      if (
        groups[0] === 0 &&
        groups[1] === 0 &&
        groups[2] === 0 &&
        groups[3] === 0 &&
        groups[4] === 0 &&
        groups[5] === 0 &&
        groups[6] === 0 &&
        groups[7] === 1
      ) {
        return '::1';
      }
    }
    return bare;
  }
  return bare.startsWith('::ffff:') ? bare.slice(7) : bare;
}

export function bucketKeyForIp(ip) {
  const norm = normalizeIp(ip);
  if (!norm || norm === '::1' || net.isIP(norm) !== 6) {
    return norm;
  }
  const groups = parseIpv6Groups(norm);
  if (!groups) return norm;
  return `${groups.slice(0, 4).map((g) => g.toString(16)).join(':')}::/64`;
}

export function isLoopbackIp(ip) {
  const norm = normalizeIp(ip);
  if (norm === '::1') return true;
  return net.isIP(norm) === 4 && norm.startsWith('127.');
}

export function isRfc1918Ip(ip) {
  const norm = normalizeIp(ip);
  if (net.isIP(norm) !== 4) return false;
  if (norm.startsWith('10.') || norm.startsWith('192.168.')) return true;
  if (!norm.startsWith('172.')) return false;
  const second = Number(norm.split('.')[1]);
  return second >= 16 && second <= 31;
}

export function isFlyBridgeOr6pnPeer(ip) {
  const norm = normalizeIp(ip);
  if (isLoopbackIp(norm)) return true;
  const kind = net.isIP(norm);
  if (kind === 6) {
    const groups = parseIpv6Groups(norm);
    return Boolean(groups && groups[0] === 0xfdaa);
  }
  if (kind === 4 && norm.startsWith('172.')) {
    const second = Number(norm.split('.')[1]);
    return second >= 16 && second <= 31;
  }
  return false;
}

export class RateLimiter {
  constructor({ host = '127.0.0.1', trustProxy = '', poolSize = 1, maxRateEntries = 10000 } = {}) {
    this.host = host;
    this.trustProxy = String(trustProxy ?? '').trim().toLowerCase();
    this.ipBuckets = new Map();
    this.ipInFlight = new Map();
    this.maxRateEntries = Math.max(1, Number(maxRateEntries) || 10000);
    this.rateRefillPublic = 3.0;
    this.rateBurstPublic = 60;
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
    } else if (this.trustProxy === '1' && (isLoopbackIp(peer) || isRfc1918Ip(peer))) {
      const xff = String(req.headers['x-forwarded-for'] || '');
      const parts = xff
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);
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

  ensureBucketCapacity(now) {
    if (this.ipBuckets.size < this.maxRateEntries) return;
    const cutoff = now - 5 * 60 * 1000;
    for (const [k, b] of this.ipBuckets.entries()) {
      if (b.last < cutoff) {
        this.ipBuckets.delete(k);
        return;
      }
    }
    const oldestKey = this.ipBuckets.keys().next().value;
    if (oldestKey !== undefined) {
      this.ipBuckets.delete(oldestKey);
    }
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
      this.ensureBucketCapacity(now);
      bucket = { tokens: burst, last: now };
      this.ipBuckets.set(key, bucket);
    } else {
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

  penalize(ip, cost = 15, { exempt = false } = {}) {
    if (exempt || cost <= 0) return;
    const key = bucketKeyForIp(ip);
    const isLan = this.isLanDirectClient(ip);
    const burst = isLan ? this.rateBurstLan : this.rateBurstPublic;
    const refill = isLan ? this.rateRefillLan : this.rateRefillPublic;
    const now = Date.now();
    let bucket = this.ipBuckets.get(key);
    if (!bucket) {
      this.ensureBucketCapacity(now);
      bucket = { tokens: burst, last: now };
      this.ipBuckets.set(key, bucket);
    } else {
      this.ipBuckets.delete(key);
      this.ipBuckets.set(key, bucket);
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
