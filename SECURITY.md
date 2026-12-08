# Security Policy

## Proof Evaluation Sandbox Guarantees

ProofScratch evaluates untrusted proof block trees submitted by users over local IPC or HTTP against a real Lean 4.33.1 kernel. The following defense-in-depth invariants are enforced across the Flutter client, Node HTTP proxy, and Lean worker:

1. **Zero Arbitrary Lean Code Execution (Closed AST):** Clients never submit raw Lean tactic scripts. Requests are strictly validated `StepNode` and `SafeTerm` JSON ASTs restricted to 18 allowlisted tactics and per-level allowlisted theorems/operators.
2. **Zero `sorry` / Custom Axiom Guarantee:** Every solved proof is kernel-checked via `Lean.addDecl` and audited with `Lean.collectAxioms`; any proof referencing `sorryAx` or undeclared constants fails verification.
3. **Strict Resource & DoS Bounds:**
   - NDJSON framing cap: `64 KiB` stdin request limit (`128 KiB` bounded drain-or-exit) and `2 MiB` stdout line cap.
   - AST limits: max `64` proof nodes, max tree depth `6`, max term depth `5`, max `24` term nodes, max `64`-char identifiers, numeric literals `0..50`, occurrence index `0..64`.
   - Lean kernel execution caps: `maxRecDepth = 512`, `maxHeartbeats = 5,000,000`, and a `4 s` server-side worker timeout with automatic worker recycling.
4. **Network & Proxy Isolation:**
   - `RemoteHttpBackend` enforces `https://` for all public non-LAN domains (`http://` is permitted only for loopback and RFC-1918 local networks).
   - `server/index.mjs` trusts `Fly-Client-IP` / `X-Forwarded-For` headers strictly when `TRUST_PROXY` is explicitly set AND the TCP peer socket is an authorized loopback / Fly internal address.
   - The Node bridge (`server/leanWorker.mjs`) launches child Lean processes with an explicit allowlisted environment (no full `process.env` inheritance).
   - Production web bundles compile with `--no-web-resources-cdn` and bundle offline DejaVu Unicode math fonts locally (zero runtime external CDN requests) under strict `Content-Security-Policy` headers (`connect-src 'self'`).

## Reporting a Vulnerability

Please **do not** report security vulnerabilities (such as kernel soundness bypasses, arbitrary code execution, or DoS bypasses) in public GitHub issues.

Instead, report privately via **GitHub Security Advisories** ("Report a vulnerability" under the repository's **Security** tab), including:
- Affected component (`lean/`, `server/`, or `app/`)
- Minimal JSON `eval` payload or reproduction steps
- Observed vs. expected behavior

We aim to acknowledge security reports within 72 hours and ship a verified regression test alongside any fix.
