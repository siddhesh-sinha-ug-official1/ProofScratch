#!/usr/bin/env node
/**
 * Repository hygiene and leak scanner for ProofScratch.
 * Scans all tracked and untracked non-ignored files reported by git.
 */

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');

const BINARY_EXTS = new Set([
  '.png', '.jpg', '.jpeg', '.gif', '.webp', '.ico', '.icns',
  '.woff', '.woff2', '.ttf', '.otf', '.eot',
  '.pdf', '.zip', '.tar', '.gz', '.xz', '.7z',
  '.exe', '.dll', '.so', '.dylib', '.lib', '.a', '.o', '.olean', '.wasm',
  '.jar', '.keystore', '.jks',
]);

export const DRIVE_PATH_RE = /(?:^|[\s"'`(=,;[{])[A-Za-z]:(?:\\|\/(?!\/))/;
export const USER_DIR_RE = /(?:^|[\s"'`(=,;[{]|[A-Za-z]:|file:\/\/)[/\\](?:Users|home)[/\\][^/\\\s"'`]+[/\\]/i;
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

function isLeanIdentChar(ch) {
  return Boolean(ch && /[A-Za-z0-9_'\u0391-\u03C9]/.test(ch));
}

/**
 * Strips Lean 4 line comments (`-- ...`), nested block comments (`/- ... -/`),
 * character literals (`'a'`, `'"'`, `'\''`), raw strings (`r#"..."#`), and
 * double-quoted strings while preserving line numbers (`\n`).
 */
export function stripLeanCommentsAndStrings(src) {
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

    // Raw string literals: r"...", r#"..."#, r##"..."##
    if (ch === 'r' && (i === 0 || !isLeanIdentChar(src[i - 1]))) {
      let j = i + 1;
      while (j < n && src[j] === '#') j++;
      if (j < n && src[j] === '"') {
        const hashCount = j - (i + 1);
        out += ' '.repeat(j - i + 1);
        i = j + 1;
        while (i < n) {
          if (src[i] === '"') {
            let k = 0;
            while (k < hashCount && i + 1 + k < n && src[i + 1 + k] === '#') {
              k++;
            }
            if (k === hashCount) {
              out += ' '.repeat(1 + hashCount);
              i += 1 + hashCount;
              break;
            }
          }
          out += src[i] === '\n' ? '\n' : ' ';
          i++;
        }
        continue;
      }
    }

    // Character literals: 'a', '"', '\'', '\\', '\x22', '\u0022'
    if (ch === "'" && (i === 0 || !isLeanIdentChar(src[i - 1]))) {
      if (next === '\\') {
        const tail = src.slice(i);
        const escMatch = /^'\\(?:x[0-9a-fA-F]{2}|u[0-9a-fA-F]{4}|[^\n])'/.exec(tail);
        if (escMatch) {
          out += ' '.repeat(escMatch[0].length);
          i += escMatch[0].length;
          continue;
        }
      } else if (i + 2 < n && next !== "'" && next !== '\n' && src[i + 2] === "'") {
        out += '   ';
        i += 3;
        continue;
      }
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
    ['ls-files', '-z', '--cached', '--others', '--exclude-standard'],
    { cwd: REPO_ROOT, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 },
  );
  return stdout.split('\0').filter((entry) => entry.length > 0);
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

    if (rel.startsWith('lean/') && rel.endsWith('.lean')) {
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

const isMainEntry =
  Boolean(process.argv[1]) &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isMainEntry) {
  main();
}
