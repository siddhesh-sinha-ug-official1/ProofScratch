# Security Policy

## Proof Evaluation Isolation & Controls

ProofScratch evaluates untrusted proof block trees submitted over local IPC or HTTP against a live Lean 4.33.1 kernel. The following application-layer controls are enforced across the Flutter client, Node HTTP bridge, and Lean worker:

1. **Closed AST (No Raw Lean Source Input):** Clients never submit raw Lean tactic scripts. Requests are bounded `StepNode` (tactic tree) and `SafeTerm` (expression) JSON ASTs. Structural payload/depth/node limits are pre-validated in `server/validation.mjs` and parsed with budgets in `lean/ProofScratch/Engine/Ast.lean`; the 18 allowlisted tactics and per-level allowlisted theorems/operators are enforced in `lean/ProofScratch/Engine/Evaluator.lean`.
2. **`Init`-Only Runtime Proof Environment:** The runtime `Lean.Environment` loaded by `proofscratch-engine` imports only `ProofScratch` (6 local math/tactic modules, `GameSchema`, and 5 packs) and Lean's `Init` library—never `Lean.*` compiler/metaprogramming modules or `Std.*`.
3. **Kernel Verification & Axiom Allowlist:** Every completed proof is type-checked by Lean's kernel via `Lean.addDecl` on an isolated per-request environment copy, verified free of `sorry`, unassigned metavariables, and locked theorem constants, and audited with `Lean.collectAxioms` (restricted to `{propext, Classical.choice, Quot.sound}`).
4. **Resource, Concurrency & DoS Bounds:**
   - **Framing caps:** `64 KiB` stdin request limit (`128 KiB` bounded drain-or-exit, exit code `2`), `1 MiB` response-size cap in `Engine/Ast.lean`, and `2 MiB` hard stdout line guard in `server/leanWorker.mjs`.
   - **AST limits:** max `64` proof nodes, max tree depth `6`, max term depth `5`, max `24` term nodes, max `64`-char identifiers (rejecting Lean parser keywords and non-letter Greek punctuation), numeric literals `0..50`, occurrence index `0..64`.
   - **Kernel execution caps:** `maxRecDepth = 512`, `maxHeartbeats = 5,000,000` (Lean's computation-step budget), and a `4 s` server-side worker timeout with immediate worker recycling (separated from crash-loop exponential backoff).
   - **Rate limiting & abort-safe concurrency:** Per-bucket LRU token buckets and pool-scaled concurrency caps (`min(8, max(2, poolSize * 2))` public / `16` LAN) normalize non-loopback IPv6 addresses to `/64` prefixes (`bucketKeyForIp`) to prevent single-`/64` rotation bypasses (note: `/64` bucketing does not prevent rotation across larger `/56` or `/48` allocations). Client-triggered `504` timeouts and `502` stdout overflows deduct a 15-token penalty. Concurrency leases are held until the worker settles (in a `finally` block), while aborted queued requests are cancelled immediately via `AbortSignal` (`ABORT_ERR`) before dispatch to a worker.
   - **Static & catalog resilience:** `/api/packs` is pre-serialized, pre-gzipped, `ETag`-validated, and rate-limited. Cold-path static text gzip compression deduplicates concurrent requests per path (`inFlightGzip`) inside an `8 MiB` LRU cache, and `.map`/`.symbols`/dotfile paths return `404`.
5. **Network, Proxy, Telemetry & Process Isolation:**
   - `RemoteHttpBackend` enforces `https://` for public hosts (`http://` is permitted only for loopback, RFC-1918 private LAN IPv4 addresses, and `.local` mDNS hostnames).
   - `server/rateLimit.mjs` fails closed if `req.socket.remoteAddress` is absent. Proxy header resolution requires explicit configuration: `TRUST_PROXY=fly` trusts `Fly-Client-IP` only from loopback, Fly 6PN (`fdaa::/16`), or `172.16.0.0/12` peers; `TRUST_PROXY=1` trusts the rightmost `X-Forwarded-For` IP only from loopback peers. Never enable `TRUST_PROXY=fly` behind non-Fly `172.16.0.0/12` Docker/LAN bridges.
   - `GET/HEAD /api/metrics` allows direct loopback TCP peers with no `Fly-Client-IP` or `X-Forwarded-For` headers by default (`403` otherwise unless `METRICS_PUBLIC=1`), or enforces constant-time Bearer token verification when `METRICS_TOKEN` is configured (`401` with `WWW-Authenticate: Bearer`). `GET /api/health` omits raw worker OS PIDs.
   - `server/leanWorker.mjs` launches Lean child processes with an explicit allowlisted environment (no full `process.env` inheritance).
   - The production [`Dockerfile`](Dockerfile) runs as non-root user `node` with `/app` and `/opt/lean-sysroot` owned by `root:root` (read-only to the runtime process) and only `/tmp/proofscratch` writable.
   - Production web bundles compile with `--no-web-resources-cdn` and locally bundled DejaVu Unicode math fonts under a `Content-Security-Policy` header (`connect-src 'self'`).

### Scope Boundary

ProofScratch's closed-AST and `Init`-only isolation is **application-layer isolation** inside the `proofscratch-engine` process rather than per-request OS container sandboxing. Self-hosted and public deployments should run under a non-root user with OS memory/CPU cgroup limits (as configured in [`Dockerfile`](Dockerfile) and [`fly.toml`](fly.toml)).

## Reporting a Vulnerability

Please **do not** report security vulnerabilities (such as kernel soundness bypasses, arbitrary code execution, or rate-limit / DoS-bound bypasses) in public GitHub issues.

Instead, report privately via **GitHub Security Advisories** ("Report a vulnerability" under the repository's **Security** tab), including:

- Affected component (`lean/`, `server/`, or `app/`)
- Minimal JSON `eval` payload or reproduction steps
- Observed vs. expected behavior

We aim to acknowledge security reports within 72 hours and ship a verified regression test alongside any fix.
