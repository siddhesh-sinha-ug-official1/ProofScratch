#!/usr/bin/env node
/**
 * Deterministic repository hygiene & leak scanner for ProofScratch.
 * Scans all tracked and untracked non-ignored files reported by git.
 */

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..');

const BINARY_EXTS = new Set([
  '.png', '.jpg', '.jpeg', '.gif', '.webp', '.ico', '.icns',
  '.woff', '.woff2', '.ttf', '.otf', '.eot',
  '.pdf', '.zip', '.tar', '.gz', '.xz', '.7z',
  '.exe', '.dll', '.so', '.dylib', '.lib', '.a', '.o', '.olean', '.wasm',
  '.jar', '.keystore', '.jks',
]);

// Build patterns dynamically where helpful so this file stays self-clean
const DRIVE_PATH_RE = /\b[A-Za-z]:[/\\]/;
const USER_DIR_RE = /[/\\](?:Users|home)[/\\][^/\\\s"'`]+[/\\]/i;
// Optional comma-separated extra substrings to block locally (e.g. HYGIENE_BLOCKLIST=myhandle)
const EXTRA_BLOCKLIST = (process.env.HYGIENE_BLOCKLIST || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
const SECRET_PATTERNS = [
  { name: 'private-key', re: /-----BEGIN (?:RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----/ },
  { name: 'github-token', re: /\bgh[pousr]_[A-Za-z0-9]{20,}\b/ },
  { name: 'aws-access-key', re: /\bAKIA[0-9A-Z]{16}\b/ },
  { name: 'api-key', re: /\b(?:sk-[A-Za-z0-9]{24,}|AIza[0-9A-Za-z_-]{30,})\b/ },
];
const ELAN_MASTER_RE = /raw\.githubusercontent\.com\/leanprover\/elan\/master/i;
const RIGHTS_RESERVED_RE = /all rights reserved/i;

/**
 * Strips Lean 4 line comments (`-- ...`), nested block comments (`/- ... -/`),
 * and double-quoted string literals while preserving line numbers (`\n`) so
 * `\bsorry\b` matches only live Lean tactic/term code.
 */
function stripLeanCommentsAndStrings(src) {
  let out = '';
  let i = 0;
  const n = src.length;
  let blockDepth = 0;

  while (i < n) {
    const ch = src[i];
    const next = i + 1 < n ? src[i + 1] : '';

    if (blockDepth > 0) {
      if (ch === '/' && next === '-') {
        blockDepth++;
        out += '  ';
        i += 2;
      } else if (ch === '-' && next === '/') {
        blockDepth--;
        out += '  ';
        i += 2;
      } else {
        out += ch === '\n' ? '\n' : ' ';
        i++;
      }
      continue;
    }

    if (ch === '/' && next === '-') {
      blockDepth = 1;
      out += '  ';
      i += 2;
      continue;
    }

    if (ch === '-' && next === '-') {
      while (i < n && src[i] !== '\n') {
        out += ' ';
        i++;
      }
      continue;
    }

    if (ch === '"') {
      out += ' ';
      i++;
      while (i < n) {
        const c = src[i];
        if (c === '\\' && i + 1 < n) {
          out += src[i + 1] === '\n' ? '\n' : '  ';
          i += 2;
          continue;
        }
        if (c === '"') {
          out += ' ';
          i++;
          break;
        }
        out += c === '\n' ? '\n' : ' ';
        i++;
      }
      continue;
    }

    out += ch;
    i++;
  }
  return out;
}

function listCandidateFiles() {
  const stdout = execFileSync(
    'git',
    ['ls-files', '--cached', '--others', '--exclude-standard'],
    { cwd: REPO_ROOT, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 },
  );
  return stdout
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => line.length > 0);
}

function isRightsReservedCheckedFile(rel) {
  if (rel === 'LICENSE') return true;
  if (rel.startsWith('lean/') || rel.startsWith('server/')) return true;
  if (rel.startsWith('app/lib/') || rel.startsWith('app/test/')) return true;
  return [
    'app/windows/runner/Runner.rc',
    'app/macos/Runner/Configs/AppInfo.xcconfig',
    'app/web/manifest.json',
    'app/ios/Runner/Info.plist',
    'app/macos/Runner/Info.plist',
  ].includes(rel);
}

function main() {
  const files = listCandidateFiles();
  const violations = [];
  let scanned = 0;

  for (const relRaw of files) {
    const rel = relRaw.replace(/\\/g, '/');
    const abs = path.join(REPO_ROOT, rel);
    if (!fs.existsSync(abs)) continue;
    const stat = fs.statSync(abs);
    if (!stat.isFile()) continue;

    const ext = path.extname(rel).toLowerCase();
    if (BINARY_EXTS.has(ext)) continue;

    scanned++;
    const content = fs.readFileSync(abs, 'utf8');
    const lines = content.split(/\r?\n/);

    // Optional local blocklist via HYGIENE_BLOCKLIST env var (never hardcoded in repo)
    if (EXTRA_BLOCKLIST.length > 0) {
      for (let i = 0; i < lines.length; i++) {
        const lower = lines[i].toLowerCase();
        for (const token of EXTRA_BLOCKLIST) {
          if (lower.includes(token.toLowerCase())) {
            violations.push(`${rel}:${i + 1}: blocklist — matched local HYGIENE_BLOCKLIST entry`);
          }
        }
      }
    }

    // Skip only this scanner's own regex definitions & third-party font license text
    if (rel === 'scripts/check_hygiene.mjs' || rel === 'app/assets/fonts/DEJAVU_LICENSE.txt') {
      continue;
    }

    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      if (DRIVE_PATH_RE.test(line)) {
        violations.push(`${rel}:${i + 1}: drive-path — hardcoded Windows drive path (${line.trim().slice(0, 80)})`);
      }
      if (USER_DIR_RE.test(line)) {
        violations.push(`${rel}:${i + 1}: user-path — personal Users directory path (${line.trim().slice(0, 80)})`);
      }
      for (const sec of SECRET_PATTERNS) {
        if (sec.re.test(line)) {
          violations.push(`${rel}:${i + 1}: secret(${sec.name}) — credential pattern detected`);
        }
      }
      if ((rel === 'Dockerfile' || rel.startsWith('.github/')) && ELAN_MASTER_RE.test(line)) {
        violations.push(`${rel}:${i + 1}: unpinned-elan — elan/master script URL forbidden in Dockerfile/.github`);
      }
      if (isRightsReservedCheckedFile(rel) && RIGHTS_RESERVED_RE.test(line)) {
        violations.push(`${rel}:${i + 1}: proprietary-copyright — "All rights reserved" conflicts with Apache-2.0`);
      }
    }

    // Strip Lean comments & string literals before checking for `sorry` tactics
    if (rel.startsWith('lean/ProofScratch/') && rel.endsWith('.lean')) {
      const stripped = stripLeanCommentsAndStrings(content);
      const strippedLines = stripped.split(/\r?\n/);
      for (let i = 0; i < strippedLines.length; i++) {
        if (/\bsorry\b/.test(strippedLines[i])) {
          violations.push(`${rel}:${i + 1}: lean-sorry — live 'sorry' token found in Lean source`);
        }
      }
    }
  }

  if (violations.length > 0) {
    console.error(`[check_hygiene] FAIL (${violations.length} violation${violations.length === 1 ? '' : 's'}):`);
    for (const v of violations) {
      console.error(`  - ${v}`);
    }
    process.exit(1);
  }

  console.log(`[check_hygiene] PASS (${scanned} files scanned, 0 violations)`);
}

main();
