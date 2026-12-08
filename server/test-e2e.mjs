import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { buildLeanEnv, CACHE_TMP, resolveLeanPaths } from './leanWorker.mjs';
import { WorkerPool } from './workerPool.mjs';

const rfl = () => ({ kind: 'rfl' });
const rw = (rule, opts = {}) => ({ kind: 'rw', rule, ...opts });
const rwRev = (rule, opts = {}) => ({ kind: 'rw', rule, rev: true, ...opts });
const rwAt = (rule, target, opts = {}) => ({ kind: 'rw', rule, target, ...opts });
const rwRevAt = (rule, target, opts = {}) => ({ kind: 'rw', rule, rev: true, target, ...opts });
const ind = (target, zeroBranch, succBranch) => ({ kind: 'induction', target, branches: [zeroBranch, succBranch] });
const cas = (target, branches = []) => ({ kind: 'cases', target, branches });
const ctor = (leftBranch, rightBranch) => ({ kind: 'constructor', branches: [leftBranch, rightBranch] });
const exact = (expr) => ({ kind: 'exact', expr });
const apply = (expr) => ({ kind: 'apply', expr });
const use = (expr) => ({ kind: 'use', expr });
const intro = (name = '') => ({ kind: 'intro', name });
const have = (name, expr) => ({ kind: 'have', name, expr });
const symm = (target = '') => ({ kind: 'symm', target });
const simpAdd = (target = '') => ({ kind: 'simp_add', target });
const contrapose = (target = '') => ({ kind: 'contrapose', target });
const left = () => ({ kind: 'left' });
const right = () => ({ kind: 'right' });
const trivial = () => ({ kind: 'trivial' });
const contradiction = () => ({ kind: 'contradiction' });
const decide = () => ({ kind: 'decide' });
const app = (head, ...args) => ({ head, args });
const bin = (op, a, b) => ({ op, args: [a, b] });
const un = (op, a) => ({ op, args: [a] });

// Canonical block proofs for all 158 levels across 5 packs (25 worlds).
const ALL_SOLUTIONS = {
  // Pack 1: Natural Number Game 4 (9 worlds, 78 levels)
  'nng4/tutorial/1': [rfl()],
  'nng4/tutorial/2': [rw('h'), rfl()],
  'nng4/tutorial/3': [rw('two_eq_succ_one'), rw('one_eq_succ_zero'), rfl()],
  'nng4/tutorial/4': [rwRev('one_eq_succ_zero'), rwRev('two_eq_succ_one'), rfl()],
  'nng4/tutorial/5': [rw('add_zero'), rw('add_zero'), rfl()],
  'nng4/tutorial/6': [rw('add_zero', { args: ['c'] }), rw('add_zero', { args: ['b'] }), rfl()],
  'nng4/tutorial/7': [rw('one_eq_succ_zero'), rw('add_succ'), rw('add_zero'), rfl()],
  'nng4/tutorial/8': [
    rw('four_eq_succ_three'), rw('three_eq_succ_two'), rw('two_eq_succ_one'),
    rw('add_succ'), rw('one_eq_succ_zero'), rw('add_succ'), rw('add_zero'), rfl(),
  ],

  'nng4/addition/1': [ind('n', [rw('add_zero'), rfl()], [rw('add_succ'), rw('hd'), rfl()])],
  'nng4/addition/2': [ind('b', [rw('add_zero'), rw('add_zero'), rfl()], [rw('add_succ'), rw('add_succ'), rw('hd'), rfl()])],
  'nng4/addition/3': [ind('b', [rw('add_zero'), rw('zero_add'), rfl()], [rw('add_succ'), rw('succ_add'), rw('hd'), rfl()])],
  'nng4/addition/4': [ind('c', [rw('add_zero'), rw('add_zero'), rfl()], [rw('add_succ'), rw('add_succ'), rw('add_succ'), rw('hd'), rfl()])],
  'nng4/addition/5': [rw('add_assoc'), rw('add_comm', { args: ['b', 'c'] }), rwRev('add_assoc'), rfl()],

  'nng4/multiplication/1': [rw('one_eq_succ_zero'), rw('mul_succ'), rw('mul_zero'), rw('zero_add'), rfl()],
  'nng4/multiplication/2': [ind('m', [rw('mul_zero'), rfl()], [rw('mul_succ'), rw('hd'), rw('add_zero'), rfl()])],
  'nng4/multiplication/3': [
    ind('b', [rw('mul_zero'), rw('mul_zero'), rw('add_zero'), rfl()],
      [rw('mul_succ'), rw('mul_succ'), rw('hd'), rw('add_succ'), rw('add_succ'), rw('add_right_comm'), rfl()]),
  ],
  'nng4/multiplication/4': [ind('b', [rw('mul_zero'), rw('zero_mul'), rfl()], [rw('mul_succ'), rw('succ_mul'), rw('hd'), rfl()])],
  'nng4/multiplication/5': [rw('mul_comm'), rw('mul_one'), rfl()],
  'nng4/multiplication/6': [rw('two_eq_succ_one'), rw('succ_mul'), rw('one_mul'), rfl()],
  'nng4/multiplication/7': [
    ind('c', [rw('add_zero'), rw('mul_zero'), rw('add_zero'), rfl()],
      [rw('add_succ'), rw('mul_succ'), rw('mul_succ'), rw('hd'), rw('add_assoc'), rfl()]),
  ],
  'nng4/multiplication/8': [rw('mul_comm'), rw('mul_add'), rw('mul_comm', { args: ['c', 'a'] }), rw('mul_comm', { args: ['c', 'b'] }), rfl()],
  'nng4/multiplication/9': [
    ind('c', [rw('mul_zero'), rw('mul_zero'), rw('mul_zero'), rfl()],
      [rw('mul_succ'), rw('mul_succ'), rw('mul_add'), rw('hd'), rfl()]),
  ],

  'nng4/power/1': [rw('pow_zero'), rfl()],
  'nng4/power/2': [rw('pow_succ'), rw('mul_zero'), rfl()],
  'nng4/power/3': [rw('one_eq_succ_zero'), rw('pow_succ'), rw('pow_zero'), rw('one_mul'), rfl()],
  'nng4/power/4': [ind('m', [rw('pow_zero'), rfl()], [rw('pow_succ'), rw('hd'), rw('mul_one'), rfl()])],
  'nng4/power/5': [rw('two_eq_succ_one'), rw('pow_succ'), rw('pow_one'), rfl()],
  'nng4/power/6': [
    ind('n', [rw('add_zero'), rw('pow_zero'), rw('mul_one'), rfl()],
      [rw('add_succ'), rw('pow_succ'), rw('pow_succ'), rw('hd'), rw('mul_assoc'), rfl()]),
  ],
  'nng4/power/7': [
    ind('n', [rw('pow_zero'), rw('pow_zero'), rw('pow_zero'), rw('mul_one'), rfl()],
      [rw('pow_succ'), rw('pow_succ'), rw('pow_succ'), rw('hd'), rw('mul_assoc'),
       rwRev('mul_assoc', { args: [bin('^', 'b', 'd'), 'a', 'b'] }),
       rw('mul_comm', { args: [bin('^', 'b', 'd'), 'a'] }), rw('mul_assoc'), rwRev('mul_assoc'), rfl()]),
  ],
  'nng4/power/8': [
    ind('n', [rw('pow_zero'), rw('mul_zero'), rw('pow_zero'), rfl()],
      [rw('pow_succ'), rw('mul_succ'), rw('pow_add'), rw('hd'), rfl()]),
  ],
  'nng4/power/9': [
    rw('pow_two'), rw('pow_two'), rw('pow_two'), rw('add_mul'), rw('mul_add'), rw('mul_add'),
    rw('mul_comm', { args: ['b', 'a'] }),
    rw('add_assoc', { args: [bin('*', 'a', 'a'), bin('*', 'a', 'b')] }),
    rwRev('add_assoc', { args: [bin('*', 'a', 'b'), bin('*', 'a', 'b')] }),
    rw('add_comm', { args: [bin('+', bin('*', 'a', 'b'), bin('*', 'a', 'b'))] }),
    rwRev('add_assoc'), rwRev('two_mul'), rwRev('mul_assoc'), rfl(),
  ],

  'nng4/implication/1': [exact('h1')],
  'nng4/implication/2': [rwAt('zero_add', 'h'), rwAt('zero_add', 'h'), exact('h')],
  'nng4/implication/3': [apply('h2'), exact('h1')],
  'nng4/implication/4': [apply('succ_inj'), rw('succ_eq_add_one'), rwRev('four_eq_succ_three'), exact('h')],
  'nng4/implication/5': [rwRevAt('succ_eq_add_one', 'h'), rwAt('four_eq_succ_three', 'h'), apply('succ_inj'), exact('h')],
  'nng4/implication/6': [intro('h'), exact('h')],
  'nng4/implication/7': [intro('h'), rwRevAt('succ_eq_add_one', 'h'), rwRevAt('succ_eq_add_one', 'h'), apply('succ_inj'), exact('h')],
  'nng4/implication/8': [apply('h2'), exact('h1')],
  'nng4/implication/9': [intro('h'), rwAt('one_eq_succ_zero', 'h'), apply(app('zero_ne_succ', '0')), exact('h')],
  'nng4/implication/10': [symm(), exact('zero_ne_one')],
  'nng4/implication/11': [
    intro('h'), rwAt('five_eq_succ_four', 'h'), rwAt('four_eq_succ_three', 'h'),
    rwAt('three_eq_succ_two', 'h'), rwAt('two_eq_succ_one', 'h'), rwAt('add_succ', 'h'),
    rwAt('one_eq_succ_zero', 'h'), rwAt('add_succ', 'h'), rwAt('add_zero', 'h'),
    have('h1', app('succ_inj', 'h')), have('h2', app('succ_inj', 'h1')),
    have('h3', app('succ_inj', 'h2')), have('h4', app('succ_inj', 'h3')),
    apply(app('zero_ne_succ', '0')), exact('h4'),
  ],

  'nng4/algorithm/1': [rwRev('add_assoc'), rw('add_comm', { args: ['a', 'b'] }), rw('add_assoc'), rfl()],
  'nng4/algorithm/2': [simpAdd()],
  'nng4/algorithm/3': [simpAdd()],
  'nng4/algorithm/4': [rwRev('pred_succ', { args: ['a'] }), rw('h'), rw('pred_succ'), rfl()],
  'nng4/algorithm/5': [rwRev('is_zero_succ', { args: ['a'] }), rw('h'), rw('is_zero_zero'), trivial()],
  'nng4/algorithm/6': [contrapose('h'), apply('succ_inj'), exact('h')],
  'nng4/algorithm/7': [simpAdd(), exact('h')],
  'nng4/algorithm/8': [decide()],
  'nng4/algorithm/9': [decide()],

  'nng4/adv_addition/1': [
    ind('n',
      [intro('h'), rwAt('add_zero', 'h'), rwAt('add_zero', 'h'), exact('h')],
      [intro('h'), rwAt('add_succ', 'h'), rwAt('add_succ', 'h'), apply('hd'), apply('succ_inj'), exact('h')]),
  ],
  'nng4/adv_addition/2': [intro('h'), rwAt('add_comm', 'h', { args: ['n', 'a'] }), rwAt('add_comm', 'h', { args: ['n', 'b'] }), apply(app('add_right_cancel', 'a', 'b', 'n')), exact('h')],
  'nng4/adv_addition/3': [intro('h'), apply(app('add_right_cancel', 'x', '0', 'y')), rw('zero_add'), exact('h')],
  'nng4/adv_addition/4': [intro('h'), rwAt('add_comm', 'h'), apply(app('add_left_eq_self', 'y', 'x')), exact('h')],
  'nng4/adv_addition/5': [intro('h'), cas('b', [[rwAt('add_zero', 'h'), exact('h')], [rwAt('add_succ', 'h'), cas('h')]])],
  'nng4/adv_addition/6': [intro('h'), rwAt('add_comm', 'h'), apply(app('add_right_eq_zero', 'b', 'a')), exact('h')],

  'nng4/less_or_equal/1': [use('0'), rw('add_zero'), rfl()],
  'nng4/less_or_equal/2': [use('x'), rw('zero_add'), rfl()],
  'nng4/less_or_equal/3': [use('1'), rw('succ_eq_add_one'), rfl()],
  'nng4/less_or_equal/4': [cas('hxy'), cas('hyz'), use(bin('+', 'c', 'c1')), rw('hc1'), rw('hc'), rw('add_assoc'), rfl()],
  'nng4/less_or_equal/5': [cas('hx'), symm('hc'), apply(app('add_right_eq_zero', 'x', 'c')), exact('hc')],
  'nng4/less_or_equal/6': [
    cas('hxy'), cas('hyx'), rwAt('hc', 'hc1'), rwAt('add_assoc', 'hc1'), symm('hc1'),
    have('h0', app('add_right_eq_self', 'x', bin('+', 'c', 'c1'), 'hc1')),
    have('hc0', app('add_right_eq_zero', 'c', 'c1', 'h0')),
    rw('hc'), rw('hc0'), rw('add_zero'), rfl(),
  ],
  'nng4/less_or_equal/7': [cas('h', [[right(), exact('h1')], [left(), exact('h2')]])],
  'nng4/less_or_equal/8': [
    ind('y', [right(), exact(app('zero_le', 'x'))], [
      cas('hd', [
        [left(), exact(app('le_trans', 'x', 'd', un('succ', 'd'), 'h1', app('le_succ_self', 'd')))],
        [cas('h2'), cas('c', [
          [left(), rwAt('add_zero', 'hc'), rw('hc'), exact(app('le_succ_self', 'd'))],
          [right(), use('d1'), rw('hc'), rw('add_succ'), rw('succ_add'), rfl()],
        ])],
      ]),
    ]),
  ],
  'nng4/less_or_equal/9': [cas('hx'), use('c'), rwAt('succ_add', 'hc'), apply('succ_inj'), exact('hc')],
  'nng4/less_or_equal/10': [
    cas('x', [[left(), rfl()], [
      right(), rwAt('one_eq_succ_zero', 'hx'),
      have('hd', app('succ_le_succ', 'd', '0', 'hx')),
      have('hd0', app('le_zero', 'd', 'hd')),
      rw('hd0'), rw('one_eq_succ_zero'), rfl(),
    ]]),
  ],
  'nng4/less_or_equal/11': [
    cas('x', [[left(), rfl()], [
      right(), rwAt('two_eq_succ_one', 'hx'),
      have('hd', app('succ_le_succ', 'd', '1', 'hx')),
      have('ho', app('le_one', 'd', 'hd')),
      cas('ho', [[left(), rw('h1'), rw('one_eq_succ_zero'), rfl()], [right(), rw('h2'), rw('two_eq_succ_one'), rfl()]]),
    ]]),
  ],

  'nng4/adv_multiplication/1': [cas('h'), use(bin('*', 'c', 't')), rw('hc'), rw('add_mul'), rfl()],
  'nng4/adv_multiplication/2': [intro('hb'), rwAt('hb', 'h'), rwAt('mul_zero', 'h'), apply('h'), rfl()],
  'nng4/adv_multiplication/3': [cas('a', [[contradiction()], [use('d'), rfl()]])],
  'nng4/adv_multiplication/4': [have('hs', app('eq_succ_of_ne_zero', 'a', 'ha')), cas('hs'), use('c'), rw('hc'), rw('succ_eq_add_one'), rw('add_comm'), rfl()],
  'nng4/adv_multiplication/5': [
    have('hb', app('mul_left_ne_zero', 'a', 'b', 'h')),
    have('h1', app('one_le_of_ne_zero', 'b', 'hb')),
    have('hm', app('mul_le_mul_right', '1', 'b', 'a', 'h1')),
    rwAt('one_mul', 'hm'), rwAt('mul_comm', 'hm', { args: ['b', 'a'] }), exact('hm'),
  ],
  'nng4/adv_multiplication/6': [
    have('hne', 'one_ne_zero'), rwRevAt('h', 'hne'),
    have('hle', app('le_mul_right', 'x', 'y', 'hne')), rwAt('h', 'hle'),
    have('ho', app('le_one', 'x', 'hle')),
    cas('ho', [
      [rwAt('h1', 'h'), rwAt('zero_mul', 'h'), have('hf', app('zero_ne_one', 'h')), cas('hf')],
      [exact('h2')],
    ]),
  ],
  'nng4/adv_multiplication/7': [
    have('hsa', app('eq_succ_of_ne_zero', 'a', 'ha')), cas('hsa'),
    have('hsb', app('eq_succ_of_ne_zero', 'b', 'hb')), cas('hsb'),
    rw('hc'), rw('hc1'), rw('mul_succ'), rw('add_succ'),
    exact(app('succ_ne_zero', bin('+', bin('*', un('succ', 'c'), 'c1'), 'c'))),
  ],
  'nng4/adv_multiplication/8': [
    cas('a', [[left(), rfl()], [cas('b', [[right(), rfl()], [rwAt('mul_succ', 'h'), rwAt('add_succ', 'h'), cas('h')]])]]),
  ],
  'nng4/adv_multiplication/9': [
    ind('b', [
      intro('c'), intro('h'), rwAt('mul_zero', 'h'), symm('h'),
      have('ho', app('mul_eq_zero', 'a', 'c', 'h')),
      cas('ho', [[have('hf', app('ha', 'h1')), cas('hf')], [rw('h2'), rfl()]]),
    ], [
      intro('c'), intro('h'),
      cas('c', [
        [rwAt('mul_zero', 'h'), have('ho', app('mul_eq_zero', 'a', un('succ', 'd'), 'h')),
         cas('ho', [[have('hf', app('ha', 'h1')), cas('hf')], [cas('h2')]])],
        [rwAt('mul_succ', 'h'), rwAt('mul_succ', 'h'),
         have('hde', app('add_right_cancel', bin('*', 'a', 'd'), bin('*', 'a', 'd1'), 'a', 'h')),
         have('heq', app('hd', 'd1', 'hde')), rw('heq'), rfl()],
      ]),
    ]),
  ],
  'nng4/adv_multiplication/10': [apply(app('mul_left_cancel', 'a', 'b', 'ha', '1')), rw('mul_one'), exact('h')],

  // Pack 2: Set Theory Game (5 worlds, 24 levels)
  'set_theory/subset/1': [exact('h')],
  'set_theory/subset/2': [intro('x'), intro('h'), exact('h')],
  'set_theory/subset/3': [intro('x'), intro('hx'), apply('h2'), apply('h1'), exact('hx')],
  'set_theory/subset/4': [exact(app('subset_antisymm', 'h1', 'h2'))],
  'set_theory/subset/5': [intro('x'), intro('h'), cas('h')],

  'set_theory/complement/1': [exact('h')],
  'set_theory/complement/2': [intro('x'), intro('hnb'), intro('ha'), apply('hnb'), apply('h'), exact('ha')],
  'set_theory/complement/3': [intro('x'), intro('ha'), intro('hna'), apply('hna'), exact('ha')],
  'set_theory/complement/4': [intro('x'), intro('h'), apply('by_contra_mem'), exact('h')],
  'set_theory/complement/5': [exact(app('subset_antisymm', app('compl_compl_subset', 'A'), app('subset_compl_compl', 'A')))],

  'set_theory/intersection/1': [intro('x'), intro('h'), cas('h'), exact('h1')],
  'set_theory/intersection/2': [intro('x'), intro('h'), cas('h'), exact('h2')],
  'set_theory/intersection/3': [intro('x'), intro('hx'), ctor([apply('h1'), exact('hx')], [apply('h2'), exact('hx')])],
  'set_theory/intersection/4': [
    exact(app('subset_antisymm',
      app('subset_inter', app('inter_subset_right', 'A', 'B'), app('inter_subset_left', 'A', 'B')),
      app('subset_inter', app('inter_subset_right', 'B', 'A'), app('inter_subset_left', 'B', 'A')))),
  ],
  'set_theory/intersection/5': [
    apply('subset_antisymm'),
    intro('x'), intro('h'), cas('h'), cas('h1'), ctor([exact('h1')], [ctor([exact('h3')], [exact('h2')])]),
    intro('x'), intro('h'), cas('h'), cas('h2'), ctor([ctor([exact('h1')], [exact('h2')])], [exact('h3')]),
  ],

  'set_theory/union/1': [intro('x'), intro('h'), left(), exact('h')],
  'set_theory/union/2': [intro('x'), intro('h'), right(), exact('h')],
  'set_theory/union/3': [intro('x'), intro('h'), cas('h', [[apply('h1'), exact('h3')], [apply('h2'), exact('h3')]])],
  'set_theory/union/4': [
    exact(app('subset_antisymm',
      app('union_subset', app('subset_union_right', 'B', 'A'), app('subset_union_left', 'B', 'A')),
      app('union_subset', app('subset_union_right', 'A', 'B'), app('subset_union_left', 'A', 'B')))),
  ],
  'set_theory/union/5': [
    apply('subset_antisymm'),
    intro('x'), intro('h'),
    cas('h', [
      [cas('h1', [[left(), exact('h1')], [right(), left(), exact('h2')]])],
      [right(), right(), exact('h2')],
    ]),
    intro('x'), intro('h'),
    cas('h', [
      [left(), left(), exact('h1')],
      [cas('h2', [[left(), right(), exact('h1')], [right(), exact('h2')]])],
    ]),
  ],

  'set_theory/demorgan/1': [
    apply('subset_antisymm'),
    intro('x'), intro('h'), ctor([intro('ha'), apply('h'), left(), exact('ha')], [intro('hb'), apply('h'), right(), exact('hb')]),
    intro('x'), intro('h'), intro('hab'), cas('h'), cas('hab', [[apply('h1'), exact('h3')], [apply('h2'), exact('h3')]]),
  ],
  'set_theory/demorgan/2': [
    apply('subset_antisymm'),
    intro('x'), intro('h'), have('hem', app('mem_or_not_mem', 'x', 'A')),
    cas('hem', [
      [right(), intro('hb'), apply('h'), ctor([exact('h1')], [exact('hb')])],
      [left(), exact('h2')],
    ]),
    intro('x'), intro('h'), intro('hab'), cas('hab'), cas('h', [[apply('h3'), exact('h1')], [apply('h3'), exact('h2')]]),
  ],
  'set_theory/demorgan/3': [
    apply('subset_antisymm'),
    intro('x'), intro('h'), cas('h'),
    cas('h2', [[left(), ctor([exact('h1')], [exact('h2')])], [right(), ctor([exact('h1')], [exact('h2')])]]),
    intro('x'), intro('h'),
    cas('h', [
      [cas('h1'), ctor([exact('h1')], [left(), exact('h2')])],
      [cas('h2'), ctor([exact('h1')], [right(), exact('h2')])],
    ]),
  ],
  'set_theory/demorgan/4': [
    apply('subset_antisymm'),
    intro('x'), intro('h'),
    cas('h', [
      [ctor([left(), exact('h1')], [left(), exact('h1')])],
      [cas('h2'), ctor([right(), exact('h1')], [right(), exact('h2')])],
    ]),
    intro('x'), intro('h'), cas('h'),
    cas('h1', [
      [left(), exact('h1')],
      [cas('h2', [[left(), exact('h2')], [right(), ctor([exact('h1')], [exact('h2')])]])],
    ]),
  ],

  // Pack 3: A Lean Intro to Logic (4 worlds, 20 levels)
  'logic/logic_imp/1': [intro('h'), exact('h')],
  'logic/logic_imp/2': [intro('hp'), intro('hq'), exact('hp')],
  'logic/logic_imp/3': [intro('hp'), intro('hpq'), apply('hpq'), exact('hp')],
  'logic/logic_imp/4': [intro('hpq'), intro('hqr'), intro('hp'), apply('hqr'), apply('hpq'), exact('hp')],
  'logic/logic_imp/5': [intro('h1'), intro('h2'), intro('hp'), exact(app('h1', 'hp', app('h2', 'hp')))],

  'logic/logic_and/1': [intro('hp'), intro('hq'), ctor([exact('hp')], [exact('hq')])],
  'logic/logic_and/2': [intro('h'), cas('h'), exact('h1')],
  'logic/logic_and/3': [intro('h'), cas('h'), exact('h2')],
  'logic/logic_and/4': [intro('h'), cas('h'), ctor([exact('h2')], [exact('h1')])],
  'logic/logic_and/5': [intro('h'), cas('h'), cas('h1'), ctor([exact('h1')], [ctor([exact('h3')], [exact('h2')])])],

  'logic/logic_or/1': [intro('h'), left(), exact('h')],
  'logic/logic_or/2': [intro('h'), right(), exact('h')],
  'logic/logic_or/3': [intro('h'), cas('h', [[right(), exact('h1')], [left(), exact('h2')]])],
  'logic/logic_or/4': [intro('hpq'), intro('hpr'), intro('hqr'), cas('hpq', [[apply('hpr'), exact('h1')], [apply('hqr'), exact('h2')]])],
  'logic/logic_or/5': [
    intro('h'), cas('h'),
    cas('h2', [[left(), ctor([exact('h1')], [exact('h2')])], [right(), ctor([exact('h1')], [exact('h2')])]]),
  ],

  'logic/logic_neg/1': [intro('h'), cas('h')],
  'logic/logic_neg/2': [intro('hp'), intro('hnp'), apply('hnp'), exact('hp')],
  'logic/logic_neg/3': [intro('hpq'), intro('hnq'), intro('hp'), apply('hnq'), apply('hpq'), exact('hp')],
  'logic/logic_neg/4': [intro('h'), ctor([intro('hp'), apply('h'), left(), exact('hp')], [intro('hq'), apply('h'), right(), exact('hq')])],
  'logic/logic_neg/5': [intro('h'), apply('prop_by_contra'), exact('h')],

  // Pack 4: Linear Algebra Game (4 worlds, 22 levels)
  'linalg/vector_spaces/1': [rfl()],
  'linalg/vector_spaces/2': [rw('vadd_zero'), rfl()],
  'linalg/vector_spaces/3': [rw('vadd_comm'), rw('vadd_zero'), rfl()],
  'linalg/vector_spaces/4': [
    have('h2', app('vadd_left_congr', un('-', 'u'), 'h')),
    rwRevAt('vadd_assoc', 'h2'), rwRevAt('vadd_assoc', 'h2'),
    rwAt('neg_vadd', 'h2'), rwAt('vec_zero_add', 'h2'), rwAt('vec_zero_add', 'h2'), exact('h2'),
  ],
  'linalg/vector_spaces/5': [apply(app('vec_add_left_cancel', 'v', 'z', '0')), rw('vadd_zero'), exact('h')],
  'linalg/vector_spaces/6': [apply(app('vec_zero_unique', bin('•', '0', 'v'), bin('•', '0', 'v'))), rwRev('add_smul'), rw('zero_sadd'), rfl()],
  'linalg/vector_spaces/7': [apply(app('vec_zero_unique', bin('•', 'c', '0'), bin('•', 'c', '0'))), rwRev('smul_add'), rw('vadd_zero'), rfl()],
  'linalg/vector_spaces/8': [apply(app('vec_add_left_cancel', 'u', 'v', un('-', 'u'))), rw('vadd_neg'), exact('h')],

  'linalg/subspaces/1': [exact(app('sub_zero_mem', 'W'))],
  'linalg/subspaces/2': [exact(app('sub_add_mem', 'W', 'hu', 'hv'))],
  'linalg/subspaces/3': [exact(app('sub_smul_mem', 'W', 'c', 'hv'))],
  'linalg/subspaces/4': [ctor([exact(app('sub_zero_mem', 'W1'))], [exact(app('sub_zero_mem', 'W2'))])],
  'linalg/subspaces/5': [cas('hu'), cas('hv'), ctor([exact(app('sub_add_mem', 'W1', 'h1', 'h3'))], [exact(app('sub_add_mem', 'W2', 'h2', 'h4'))])],

  'linalg/linear_maps/1': [apply(app('vec_zero_unique', app('applyMap', 'f', '0'), app('applyMap', 'f', '0'))), rwRev('map_add'), rw('vadd_zero'), rfl()],
  'linalg/linear_maps/2': [apply(app('vec_neg_unique', app('applyMap', 'f', 'v'), app('applyMap', 'f', un('-', 'v')))), rwRev('map_add'), rw('vadd_neg'), rw('linmap_zero'), rfl()],
  'linalg/linear_maps/3': [
    rw('inKer_iff'),
    rwAt('inKer_iff', 'hv'),
    rw('linmap_neg'),
    rw('hv'),
    apply(app('vec_zero_unique', '0', un('-', '0'))),
    rw('vadd_neg'),
    rfl(),
  ],
  'linalg/linear_maps/4': [rw('map_add'), rw('hu'), rw('hv'), rw('vadd_zero'), rfl()],
  'linalg/linear_maps/5': [rw('map_smul'), rw('hv'), rw('smul_zero_vec'), rfl()],

  'linalg/inner_products/1': [rw('inner_symm'), rw('inner_zero_left'), rfl()],
  'linalg/inner_products/2': [rw('inner_symm'), exact('h')],
  'linalg/inner_products/3': [rw('inner_add_left'), rw('inner_add_right'), rw('inner_add_right'), rfl()],
  'linalg/inner_products/4': [
    rw('normSq_def'), rw('normSq_def'), rw('normSq_def'),
    rw('inner_add_left'), rw('inner_add_right'), rw('inner_add_right'),
    rw('h'), rw('ortho_symm', { args: ['u', 'v', 'h'] }), rw('sadd_zero'), rw('zero_sadd'), rfl(),
  ],

  // Pack 5: Real Analysis Game (3 worlds, 14 levels)
  'real_analysis/inequalities/1': [exact(app('rle_refl', 'x'))],
  'real_analysis/inequalities/2': [exact(app('rle_trans', 'h1', 'h2'))],
  'real_analysis/inequalities/3': [exact(app('rle_antisymm', 'h1', 'h2'))],
  'real_analysis/inequalities/4': [rw('rsub_self'), rw('rabs_zero'), rfl()],
  'real_analysis/inequalities/5': [exact(app('radd_le_add', 'h', app('rle_refl', 'c')))],

  'real_analysis/sequences/1': [intro('ε'), intro('hε'), use('0'), intro('n'), intro('hn'), rw('rsub_self'), rw('rabs_zero'), exact('hε')],
  'real_analysis/sequences/2': [
    intro('ε'), intro('hε'), have('h1', app('h', 'ε', 'hε')), cas('h1'),
    use('c'), intro('n'), intro('hn'), exact(app('hc', bin('+', 'n', '1'), app('nat_le_succ_of_le', 'hn'))),
  ],
  'real_analysis/sequences/3': [
    intro('ε'), intro('hε'), have('h1', app('h', 'ε', 'hε')), cas('h1'),
    use('c1'), intro('n'), intro('hn'), rw('rsub_add_cancel_eq'), exact(app('hc', 'n', 'hn')),
  ],
  'real_analysis/sequences/4': [
    intro('ε'), intro('hε'), have('h1', app('h', 'ε', 'hε')), cas('h1'),
    use('c'), intro('n'), intro('hn'), rw('rneg_sub_neg'), rw('rabs_neg'), exact(app('hc', 'n', 'hn')),
  ],
  'real_analysis/sequences/5': [
    intro('ε'), intro('hε'), have('h1', app('h', 'ε', 'hε')), cas('h1'),
    use('c'), intro('n'), intro('hn'), rw('rsub_zero'), exact(app('hc', 'n', 'hn')),
  ],

  'real_analysis/limit_laws/1': [exact(app('rhalf_pos', 'hε'))],
  'real_analysis/limit_laws/2': [
    intro('ε'), intro('hε'), have('h2', app('rhalf_pos', 'hε')),
    have('ha1', app('ha', app('rhalf', 'ε'), 'h2')), cas('ha1'),
    have('hb1', app('hb', app('rhalf', 'ε'), 'h2')), cas('hb1'),
    use(app('max', 'c', 'c1')), intro('n'), intro('hn'),
    rw('rsub_add_sub'), rwRev('rhalf_add_half', { args: ['ε'] }),
    have('h1', app('hc', 'n', app('nat_le_trans', app('nat_le_max_left', 'c', 'c1'), 'hn'))),
    have('h3', app('hc1', 'n', app('nat_le_trans', app('nat_le_max_right', 'c', 'c1'), 'hn'))),
    exact(app('rlt_of_le_of_lt', app('rabs_add_le', bin('-', app('a', 'n'), 'L'), bin('-', app('b', 'n'), 'M')), app('radd_lt_add', 'h1', 'h3'))),
  ],
  'real_analysis/limit_laws/3': [
    intro('ε'), intro('hε'),
    have('ha1', app('ha', 'ε', 'hε')), cas('ha1'),
    have('hc0', app('hc', 'ε', 'hε')), cas('hc0'),
    use(app('max', 'c1', 'c2')), intro('n'), intro('hn'),
    have('h1', app('hc1', 'n', app('nat_le_trans', app('nat_le_max_left', 'c1', 'c2'), 'hn'))),
    have('h2', app('hc2', 'n', app('nat_le_trans', app('nat_le_max_right', 'c1', 'c2'), 'hn'))),
    exact(app('rabs_le_of_squeeze', app('hab', 'n'), app('hbc', 'n'), 'h1', 'h2')),
  ],
  'real_analysis/limit_laws/4': [
    apply('req_of_forall_abs_sub_lt'), intro('ε'), intro('hε'),
    have('h2', app('rhalf_pos', 'hε')),
    have('hL1', app('hL', app('rhalf', 'ε'), 'h2')), cas('hL1'),
    have('hM1', app('hM', app('rhalf', 'ε'), 'h2')), cas('hM1'),
    have('h1', app('hc', app('max', 'c', 'c1'), app('nat_le_max_left', 'c', 'c1'))),
    have('h3', app('hc1', app('max', 'c', 'c1'), app('nat_le_max_right', 'c', 'c1'))),
    rwAt('rabs_sub_comm', 'h1'),
    rw('rsub_tri_eq', { args: ['L', app('a', app('max', 'c', 'c1')), 'M'] }),
    rwRev('rhalf_add_half', { args: ['ε'] }),
    exact(app('rlt_of_le_of_lt', app('rabs_add_le', bin('-', 'L', app('a', app('max', 'c', 'c1'))), bin('-', app('a', app('max', 'c', 'c1')), 'M')), app('radd_lt_add', 'h1', 'h3'))),
  ],
};

function appendPeekSection(sections, pack, res, theoremName) {
  const openNs = Array.isArray(pack.openNamespaces) && pack.openNamespaces.length > 0
    ? `open ${pack.openNamespaces.join(' ')}`
    : '';
  const uniqueHeader = res.leanTheoremHeader.replace(/^theorem\s+\S+/, `theorem ${theoremName}`);
  sections.push(`section ${theoremName}_sec`);
  if (openNs) sections.push(openNs);
  sections.push(uniqueHeader);
  for (const line of res.leanProofLines) {
    sections.push(line);
  }
  sections.push(`end ${theoremName}_sec`);
  sections.push('');
}

function compilePeekSections(sections, filename) {
  const peekDir = mkdtempSync(path.join(CACHE_TMP, 'peek-'));
  const peekFile = path.join(peekDir, filename);
  try {
    writeFileSync(peekFile, sections.join('\n'), 'utf8');
    const { leanExe } = resolveLeanPaths();
    const p0 = Date.now();
    execFileSync(leanExe, [peekFile], {
      env: buildLeanEnv(),
      stdio: 'pipe',
      timeout: 60000,
    });
    return Date.now() - p0;
  } catch (err) {
    const out = err.stdout?.toString('utf8') || '';
    const errOut = err.stderr?.toString('utf8') || '';
    throw new Error(`Peek Lean compilation failed (${filename}):\n${out.slice(0, 4000)}\n${errOut.slice(0, 4000)}`);
  } finally {
    rmSync(peekDir, { recursive: true, force: true });
  }
}

async function waitForWorkerRestart(worker, oldPid, timeoutMs = 15000) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (worker.isReady && worker.proc && worker.proc.pid !== oldPid) {
      const pong = await worker.send({ cmd: 'ping' }, { timeoutMs: 3000 });
      if (pong?.ok === true && pong?.pong === true) {
        return worker.proc.pid;
      }
    }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error(`Worker #${worker.workerId} did not recover within ${timeoutMs}ms after SIGKILL (oldPid=${oldPid})`);
}

async function main() {
  const pool = new WorkerPool({ size: 2, requestTimeoutMs: 6000 });
  try {
    const t0 = Date.now();
    await pool.start();
    const status = pool.getStatus();
    console.log(`WorkerPool ready in ${Date.now() - t0}ms (size=${status.poolSize}, Lean ${status.leanVersion})`);

    const packsResp = await pool.send({ cmd: 'packs' }, { timeoutMs: 25000 });
    assert.equal(packsResp.ok, true);
    assert.equal(packsResp.packs.length, 5);

    const allLevels = [];
    for (const p of packsResp.packs) {
      let pCount = 0;
      for (const w of p.worlds) {
        for (const lvl of w.levels) {
          allLevels.push({ pack: p, world: w, lvl });
          pCount++;
        }
      }
      console.log(`  Pack "${p.id}": ${p.worlds.length} worlds, ${pCount} levels`);
    }
    assert.equal(allLevels.length, 158, `Expected 158 levels across 5 packs, got ${allLevels.length}`);

    console.log('\nVerifying 158 levels through Lean 4.33.1 kernel...');
    let totalMs = 0;
    let maxMs = 0;
    const failures = [];
    const peekSections = ['import ProofScratch', ''];
    let peekIdx = 0;
    for (const { pack, world, lvl } of allLevels) {
      const key = `${pack.id}/${world.id}/${lvl.id}`;
      const steps = ALL_SOLUTIONS[key];
      assert.ok(steps, `Missing test solution for ${key}`);

      const s0 = Date.now();
      const res = await pool.send({
        cmd: 'eval',
        packId: pack.id,
        worldId: world.id,
        levelId: lvl.id,
        steps,
      });
      const dt = Date.now() - s0;
      totalMs += dt;
      if (dt > maxMs) maxMs = dt;

      if (!res.ok || res.errors.length > 0 || res.goals.length > 0 || res.sorryCount !== 0 || !res.kernelVerified || !res.solved) {
        failures.push({
          key,
          errors: res.errors,
          goals: res.goals,
          assumps: res.assumptions,
          branches: Object.fromEntries(
            Object.entries(res.branches || {}).map(([k, v]) => [
              k,
              { label: v.label, solved: v.solved, err: v.error?.friendly, assumps: v.initial?.assumptions?.map((a) => a.name) },
            ])
          ),
        });
      } else {
        peekIdx += 1;
        appendPeekSection(peekSections, pack, res, `peek_${peekIdx}`);
      }
    }
    if (failures.length > 0) {
      for (const f of failures) console.error(JSON.stringify(f));
      throw new Error(`Failed ${failures.length}/158 levels`);
    }
    console.log(`PASS 158/158 levels (avg ${(totalMs / 158).toFixed(1)}ms/level, max ${maxMs}ms, total ${totalMs}ms)`);

    // Compile all 158 exported Peek Lean proofs against `import ProofScratch`.
    const peekMs = compilePeekSections(peekSections, 'PeekAll158.lean');
    console.log(`PASS 158/158 Peek Lean proofs compiled (${peekMs}ms)`);

    // Mastery gates, anti-cheat, progressive unlock, binder shadowing, and DoS bounds.
    const l4NoRev = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'tutorial', levelId: 4, steps: ALL_SOLUTIONS['nng4/tutorial/3'] });
    assert.equal(l4NoRev.kernelVerified, true);
    assert.equal(l4NoRev.solved, false);
    assert.ok(l4NoRev.masteryNudge?.includes('←'));

    const l6NoArg = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'tutorial', levelId: 6, steps: ALL_SOLUTIONS['nng4/tutorial/5'] });
    assert.equal(l6NoArg.kernelVerified, true);
    assert.equal(l6NoArg.solved, false);

    const selfLeak = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'addition', levelId: 1, steps: [exact(app('zero_add', 'n'))] });
    assert.ok(selfLeak.errors.length > 0 && selfLeak.solved === false);

    // nng4/algorithm/4 and algorithm/5 must block succ_inj, succ_ne_zero, and zero_ne_succ bypasses.
    const alg4Cheat = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'algorithm', levelId: 4, steps: [exact(app('succ_inj', 'h'))] });
    assert.equal(alg4Cheat.solved, false);
    assert.ok(alg4Cheat.errors.length > 0, 'algorithm/4 must reject succ_inj cheat');

    const alg5Cheat = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'algorithm', levelId: 5, steps: [exact(app('succ_ne_zero', 'a', 'h'))] });
    assert.equal(alg5Cheat.solved, false);
    assert.ok(alg5Cheat.errors.length > 0, 'algorithm/5 must reject succ_ne_zero cheat');

    const alg5ZeroNeSuccBypass = await pool.send({
      cmd: 'eval',
      packId: 'nng4',
      worldId: 'algorithm',
      levelId: 5,
      steps: [have('h0', app('zero_ne_succ', 'a')), rwAt('h', 'h0'), exact(app('h0', 'rfl'))],
    });
    assert.equal(alg5ZeroNeSuccBypass.solved, false);
    assert.ok(alg5ZeroNeSuccBypass.errors.length > 0, 'algorithm/5 must reject zero_ne_succ bypass');

    // Old duplicate linalg/linear_maps/3 proof (linmap_zero) must fail against Kernel Closed Under Negation.
    const linMap3OldProof = await pool.send({
      cmd: 'eval',
      packId: 'linalg',
      worldId: 'linear_maps',
      levelId: 3,
      steps: [exact(app('linmap_zero', 'f'))],
    });
    assert.equal(linMap3OldProof.solved, false);
    assert.ok(linMap3OldProof.errors.length > 0, 'linalg/linear_maps/3 must reject old linmap_zero proof');

    // Local binder shadowing (`intro rhalf` on real_analysis/limit_laws/2) must solve and compile in Peek Lean.
    const raPack = packsResp.packs.find((p) => p.id === 'real_analysis');
    const shadowedLimitLaw2 = await pool.send({
      cmd: 'eval',
      packId: 'real_analysis',
      worldId: 'limit_laws',
      levelId: 2,
      steps: [
        intro('rhalf'), intro('hε'), have('h2', app('rhalf_pos', 'hε')),
        have('ha1', app('ha', app('rhalf', 'rhalf'), 'h2')), cas('ha1'),
        have('hb1', app('hb', app('rhalf', 'rhalf'), 'h2')), cas('hb1'),
        use(app('max', 'c', 'c1')), intro('n'), intro('hn'),
        rw('rsub_add_sub'), rwRev('rhalf_add_half', { args: ['rhalf'] }),
        have('h1', app('hc', 'n', app('nat_le_trans', app('nat_le_max_left', 'c', 'c1'), 'hn'))),
        have('h3', app('hc1', 'n', app('nat_le_trans', app('nat_le_max_right', 'c', 'c1'), 'hn'))),
        exact(app('rlt_of_le_of_lt', app('rabs_add_le', bin('-', app('a', 'n'), 'L'), bin('-', app('b', 'n'), 'M')), app('radd_lt_add', 'h1', 'h3'))),
      ],
    });
    assert.equal(shadowedLimitLaw2.ok, true);
    assert.equal(shadowedLimitLaw2.solved, true, 'intro rhalf on limit_laws/2 must solve');
    assert.equal(shadowedLimitLaw2.kernelVerified, true);
    const shadowSections = ['import ProofScratch', ''];
    appendPeekSection(shadowSections, raPack, shadowedLimitLaw2, 'peek_shadow_rhalf');
    const shadowPeekMs = compilePeekSections(shadowSections, 'PeekShadowRhalf.lean');
    console.log(`PASS Binder shadowing (intro rhalf) Peek Lean compiled (${shadowPeekMs}ms)`);

    // Reserved Lean keywords must be rejected as intro binders.
    const introRfl = await pool.send({ cmd: 'eval', packId: 'logic', worldId: 'logic_imp', levelId: 1, steps: [intro('rfl')] });
    assert.equal(introRfl.solved, false);
    assert.ok(introRfl.errors.length > 0, 'intro rfl must be rejected');

    // Early real_analysis levels must reject rules unlocked in later levels.
    const raEarlyLeak = await pool.send({ cmd: 'eval', packId: 'real_analysis', worldId: 'sequences', levelId: 1, steps: [intro('ε'), intro('hε'), use('0'), intro('n'), intro('hn'), rw('rsub_add_cancel_eq')] });
    assert.equal(raEarlyLeak.solved, false);
    assert.ok(raEarlyLeak.errors.length > 0, 'real_analysis/sequences/1 must reject late rules');

    // SetTheory De Morgan rules must be registered in pack metadata.
    const setDemorgan2 = packsResp.packs.find((p) => p.id === 'set_theory');
    assert.ok(setDemorgan2.rules.some((r) => r.id === 'compl_union'), 'compl_union must be registered in setRules');
    assert.ok(setDemorgan2.rules.some((r) => r.id === 'compl_inter'), 'compl_inter must be registered in setRules');
    assert.ok(setDemorgan2.rules.some((r) => r.id === 'inter_union_distrib'), 'inter_union_distrib must be registered in setRules');

    // >64 blocks and missing packId must be rejected cleanly.
    const tooMany = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'tutorial', levelId: 1, steps: Array.from({ length: 65 }, () => rfl()) });
    assert.equal(tooMany.ok, false, '>64 step blocks must return ok:false');

    const missingPack = await pool.send({ cmd: 'eval', worldId: 'tutorial', levelId: 1, steps: [] });
    assert.equal(missingPack.ok, false, 'missing packId must return ok:false without silent fallback');

    const iso = await pool.send({ cmd: 'eval', packId: 'nng4', worldId: 'addition', levelId: 1, steps: [ind('n', [rfl()], [rw('add_succ'), rw('hd'), rfl()])] });
    assert.equal(iso.branches['0.b0'].solved, false);
    assert.equal(iso.branches['0.b1'].solved, true);
    console.log('PASS Mastery gates, anti-cheat, anti-leak, progressive unlocks, DoS caps, and branch isolation');

    // Worker crash recovery (poll for restart + ping instead of fixed sleep).
    const oldPid = pool.workers[0].proc.pid;
    pool.workers[0].proc.kill('SIGKILL');
    const newPid = await waitForWorkerRestart(pool.workers[0], oldPid);
    const afterCrash = await pool.workers[0].send({
      cmd: 'eval',
      packId: 'real_analysis',
      worldId: 'limit_laws',
      levelId: 4,
      steps: ALL_SOLUTIONS['real_analysis/limit_laws/4'],
    });
    assert.equal(afterCrash.solved, true);
    assert.equal(afterCrash.kernelVerified, true);
    assert.notEqual(newPid, oldPid);
    assert.equal(pool.workers[0].proc.pid, newPid);
    console.log(`PASS Crash recovery verified (${oldPid} -> ${newPid})`);

    console.log('\nPASS All E2E Lean 4 kernel tests passed (158/158 levels, 5 packs, 25 worlds).');
  } finally {
    await pool.shutdown();
  }
}

main().catch((err) => {
  console.error('\nE2E TEST FAILED:', err);
  process.exit(1);
});
