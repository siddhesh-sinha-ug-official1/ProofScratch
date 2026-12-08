# Security Policy

## Trust Model

ProofScratch evaluates untrusted proof block trees against a live Lean `4.33.1` kernel. Safety relies on layered application controls across the client, Node server, and Lean engine:

- **Closed JSON AST:** Clients submit bounded tactic trees (`StepNode`) and expressions (`SafeTerm`), never raw Lean source. Both `server/validation.mjs` and `lean/ProofScratch/Engine/Ast.lean` enforce payload, node, depth, and identifier limits, and `Engine/Evaluator.lean` restricts each level to allowlisted tactics, theorems, and operators.
- **Lean kernel and `Init`-only runtime environment:** Completed proofs are checked via `Lean.addDecl` on a per-request environment copy, rejected if they contain `sorry`, unassigned metavariables, or locked constants, and audited via `Lean.collectAxioms` (allowing only `propext`, `Classical.choice`, and `Quot.sound`). Runtime workers import only Lean's `Init` library and `ProofScratch`, excluding compiler and IO modules.
- **Server execution and traffic bounds:** Lean enforces `maxRecDepth` and `maxHeartbeats` limits, while the Node 22 server enforces a `63 KiB` body cap, `64 KiB` stdin framing, `2 MiB` stdout caps, `4 s` worker timeouts, per-IP rate limiting (with IPv6 `/64` bucketing), and per-bucket concurrency limits.
- **Network and proxy boundaries:** `RemoteHttpBackend` requires `https://` for public hosts (allowing cleartext `http://` only for loopback, RFC-1918 private LAN IPv4 addresses, and `.local` mDNS hostnames). Proxy forwarding headers are ignored unless `TRUST_PROXY` is explicitly set (`fly` or `1`), and Lean child processes start with an allowlisted environment.
- **Container and OS hardening:** Self-hosted and public deployments should run under a non-root user with OS memory and CPU limits (as configured in [`Dockerfile`](Dockerfile)).

## Scope

- **In scope:** Kernel soundness bypasses, arbitrary code execution, AST or framing limit bypasses, path traversal, proxy-header spoofing, and denial-of-service bypasses against server or worker bounds.
- **Out of scope:** Application-layer isolation inside `proofscratch-engine` is not a per-request OS container sandbox. Likewise, the single-worker `POOL_SIZE=1` container default (`fly.toml`) is intended for demos and classroom study groups rather than hostile multi-tenant CPU contention.

## Reporting a Vulnerability

Please do not open a public GitHub issue for security vulnerabilities.

Report privately via **GitHub Security Advisories** ("Report a vulnerability" under the repository's **Security** tab). Include:

- The affected component (`lean/`, `server/`, or `app/`).
- Minimal reproduction steps or a JSON `eval` payload.
- Observed vs. expected behavior.

Fixes include a regression test where applicable.
