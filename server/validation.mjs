export const MAX_BODY_BYTES = 64 * 1024 - 1024;
export const MAX_AST_NODES = 64;
export const MAX_AST_DEPTH = 6;
export const MAX_TERM_DEPTH = 5;
export const MAX_TERM_NODES = 24;
export const MAX_BRANCHES_PER_STEP = 8;
export const MAX_OCC_INDEX = 64;
export const MAX_NUMERIC_LIT = 50;
export const MAX_IDENT_LEN = 64;
export const ID_PATTERN = /^[a-z0-9_]{1,40}$/;

const ALLOWED_ATOM_TERM_KEYS = new Set(['atom']);
const ALLOWED_APP_TERM_KEYS = new Set(['head', 'op', 'args']);
const ALLOWED_STEP_KEYS = new Set([
  'uid',
  'kind',
  'op',
  'rule',
  'rev',
  'args',
  'occ',
  'target',
  'expr',
  'witness',
  'name',
  'branches',
]);

export function validateSafeTerm(term, depth = 0, counter = { nodes: 0 }) {
  if (depth > MAX_TERM_DEPTH) return 'Expression exceeds maximum nesting depth.';
  counter.nodes += 1;
  if (counter.nodes > MAX_TERM_NODES) return 'Expression has too many nodes.';

  if (typeof term === 'string') {
    const t = term.trim();
    if (!t) return 'Empty term token.';
    if (t.length > MAX_IDENT_LEN) return 'Term token is too long.';
    return null;
  }
  if (typeof term === 'number') {
    if (!Number.isInteger(term) || term < 0 || term > MAX_NUMERIC_LIT) {
      return `Numeric literal must be an integer between 0 and ${MAX_NUMERIC_LIT}.`;
    }
    return null;
  }
  if (term && typeof term === 'object' && !Array.isArray(term)) {
    const keys = Object.keys(term);
    if (Object.hasOwn(term, 'atom') && term.atom !== undefined) {
      for (const k of keys) {
        if (!ALLOWED_ATOM_TERM_KEYS.has(k)) return `Unknown field '${k}' on term.`;
      }
      if (typeof term.atom === 'string') {
        const t = term.atom.trim();
        if (!t) return 'Empty atom token.';
        return t.length > MAX_IDENT_LEN ? 'Atom token is too long.' : null;
      }
      if (typeof term.atom === 'number') {
        if (!Number.isInteger(term.atom) || term.atom < 0 || term.atom > MAX_NUMERIC_LIT) {
          return `Numeric atom must be an integer between 0 and ${MAX_NUMERIC_LIT}.`;
        }
        return null;
      }
      return 'Invalid atom type.';
    }

    for (const k of keys) {
      if (!ALLOWED_APP_TERM_KEYS.has(k)) return `Unknown field '${k}' on term.`;
    }
    if (depth + 1 > MAX_TERM_DEPTH) {
      return 'Expression exceeds maximum nesting depth.';
    }

    let rawHead = '';
    if (term.head !== undefined && term.head !== null) {
      if (typeof term.head !== 'string') return "Term 'head' must be a string.";
      rawHead = term.head;
      if (term.op !== undefined && term.op !== null && typeof term.op !== 'string') {
        return "Term 'op' must be a string.";
      }
    } else if (term.op !== undefined && term.op !== null) {
      if (typeof term.op !== 'string') return "Term 'op' must be a string.";
      rawHead = term.op;
    }

    const head = rawHead.trim();
    if (!head || head.length > MAX_IDENT_LEN) return 'Invalid term head.';
    if (term.args !== undefined && term.args !== null) {
      if (!Array.isArray(term.args) || term.args.length > MAX_TERM_NODES) {
        return 'Invalid or oversized term args array.';
      }
      for (const a of term.args) {
        const err = validateSafeTerm(a, depth + 1, counter);
        if (err) return err;
      }
    }
    return null;
  }
  return 'Invalid SafeTerm structure.';
}

export function sanitizeSafeTerm(term) {
  if (typeof term === 'string' || typeof term === 'number') {
    return term;
  }
  if (Object.hasOwn(term, 'atom') && term.atom !== undefined) {
    return { atom: term.atom };
  }
  const out = {};
  if (typeof term.head === 'string') {
    out.head = term.head;
  } else if (typeof term.op === 'string') {
    out.op = term.op;
  }
  if (Array.isArray(term.args)) {
    out.args = term.args.map((a) => sanitizeSafeTerm(a));
  }
  return out;
}

export function validateStepsPayload(steps, depth = 1, counter = { nodes: 0 }) {
  if (!Array.isArray(steps)) return 'Steps must be an array.';
  if (steps.length > 0 && depth > MAX_AST_DEPTH) {
    return `Proof stack exceeds max depth (${MAX_AST_DEPTH}).`;
  }
  for (const s of steps) {
    if (!s || typeof s !== 'object' || Array.isArray(s)) return 'Each step must be an object.';
    for (const k of Object.keys(s)) {
      if (!ALLOWED_STEP_KEYS.has(k)) {
        return `Unknown field '${k}' on step.`;
      }
    }
    counter.nodes += 1;
    if (counter.nodes > MAX_AST_NODES) {
      return `Proof stack exceeds max blocks (${MAX_AST_NODES}).`;
    }
    if (typeof s.kind !== 'string' || s.kind.length === 0 || s.kind.length > 40) {
      return 'Invalid step kind.';
    }
    for (const [field, maxLen] of [
      ['uid', MAX_IDENT_LEN],
      ['op', 40],
      ['rule', MAX_IDENT_LEN],
      ['target', MAX_IDENT_LEN],
      ['name', MAX_IDENT_LEN],
    ]) {
      if (s[field] !== undefined && s[field] !== null) {
        if (typeof s[field] !== 'string' || s[field].length > maxLen) {
          return `Invalid field '${field}'.`;
        }
      }
    }
    if (s.rev !== undefined && s.rev !== null && typeof s.rev !== 'boolean') {
      return "Field 'rev' must be a boolean.";
    }
    if (s.occ !== undefined && s.occ !== null) {
      if (!Number.isInteger(s.occ) || s.occ < 0 || s.occ > MAX_OCC_INDEX) {
        return `Occurrence index must be between 0 and ${MAX_OCC_INDEX}.`;
      }
    }
    if (s.args !== undefined && s.args !== null) {
      if (!Array.isArray(s.args) || s.args.length > 16) return 'Too many arguments on step.';
      for (const a of s.args) {
        const err = validateSafeTerm(a);
        if (err) return err;
      }
    }
    if (s.expr !== undefined && s.expr !== null) {
      const err = validateSafeTerm(s.expr);
      if (err) return err;
    }
    if (s.witness !== undefined && s.witness !== null) {
      const err = validateSafeTerm(s.witness);
      if (err) return err;
    }
    if (s.branches !== undefined && s.branches !== null) {
      if (!Array.isArray(s.branches) || s.branches.length > MAX_BRANCHES_PER_STEP) {
        return `Too many branches on step (max ${MAX_BRANCHES_PER_STEP}).`;
      }
      for (const br of s.branches) {
        const err = validateStepsPayload(br, depth + 1, counter);
        if (err) return err;
      }
    }
  }
  return null;
}

export function sanitizeStepsPayload(steps) {
  return steps.map((s) => {
    const out = { kind: s.kind };
    for (const field of ['uid', 'op', 'rule', 'target', 'name']) {
      if (typeof s[field] === 'string') out[field] = s[field];
    }
    if (typeof s.rev === 'boolean') out.rev = s.rev;
    if (Number.isInteger(s.occ)) out.occ = s.occ;
    if (Array.isArray(s.args)) out.args = s.args.map((a) => sanitizeSafeTerm(a));
    if (s.expr !== undefined && s.expr !== null) out.expr = sanitizeSafeTerm(s.expr);
    if (s.witness !== undefined && s.witness !== null) out.witness = sanitizeSafeTerm(s.witness);
    if (Array.isArray(s.branches)) {
      out.branches = s.branches.map((br) => sanitizeStepsPayload(br));
    }
    return out;
  });
}

export function validateEvalRequestBody(body) {
  if (typeof body.packId !== 'string' || !ID_PATTERN.test(body.packId)) {
    return 'Missing or invalid packId.';
  }
  if (typeof body.worldId !== 'string' || !ID_PATTERN.test(body.worldId)) {
    return 'Missing or invalid worldId.';
  }
  if (
    typeof body.levelId !== 'number' ||
    !Number.isInteger(body.levelId) ||
    body.levelId < 1 ||
    body.levelId > 200
  ) {
    return 'Invalid levelId.';
  }
  if (!Array.isArray(body.steps)) {
    return 'Steps must be an array.';
  }
  return validateStepsPayload(body.steps);
}
