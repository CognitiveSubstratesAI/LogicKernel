# VMIPLAN1 — what is open in src/pl-vmi.c, as pieces

Step: VMIPLAN1 (Sonnet, plan and draft test only; no src edit, no Julia run, no push). Base 3a0e5fee6 (wip/compplan1).
Upstream: swipl-devel 18168e629eab, `src/pl-vmi.c` (7256 lines; 233 `VMI(` entries and 56 `VMH(` helpers = 289). swipl was queried
(release build, `swipl --version` prints 10.1.20). Per D-1396 engine-core code waits for Shivaji's Opus word: this file is the
PLAN; the rows are in `evidence/VMIPLAN1/test_vmiplan1_swipl.jl.draft` (not run, not registered).

## 0. Verdict in one table

| class | entries | state |
|---|---|---|
| VMI executed by the run loop (`VMI_RUN`, src/pl-wam.jl ~2668) | 223 | ported; 38 inner "no code yet" sites in 28 labels (section 2) |
| VMI not executed | 10 | `D_BREAK`, `I_NOP`, `B_THROW`, `S_THREAD_LOCAL`, six `*W` |
| VMH with a label in `PL_next_solution_guarded` | 40 | ported (a few with inner no code yet sites) |
| VMH without a label | 16 | `retry`, `bvar_globalise`, `debug_eq_vv`, `debug_neq_vv`, `debug_pred1`, `i_exit_alerted`, `exit_profile`, `foreign_resume`, `b_throw_unwind_debug`, `debug_call_continue`, `debug_exit_continue`, `debug_unify_continue`, `debug_redo_continue`, `debug_cut_call_continue`, `debug_cut_exit_continue`, `debug_resume` |

26 whole entries are open, plus the inner sites. The open ones split into: the `vmi_builtin=false` family (observable through
`set_prolog_flag`, swipl-probable: piece A, B, C), the profiler/coverage/debugger hooks (D, E, F), a threads/yield group (G), and
entries that are not emitted or are replaced by the Julia representation (H).

## 1. The gap list and its method

**Gapscan finds nothing here.** `SCRATCH=~/backups/lk-reports/gapscan python3 -I ~/code/lk-lane-next1/evidence/NEXT9/gapscan.py gaps src/pl-vmi.c`
returns 0 gaps: the tool matches C function names (a line `^\w+\(` after a type line) and column-0 `# PORT:` lines, and `pl-vmi.c` is
macro-based (`VMI(NAME, flags, argc, (types))` / `VMH(name, argc, (types), (args))`), and the kernel's markers are indented
(`    # PORT: pl-vmi.c NAME` inside the run loop). A 0 here is the vocabulary missing, not "done".

So the list was built by hand and mechanically (the table is `evidence/VMIPLAN1/vmi_table.tsv`, 289 rows: name, kind, C line, C length,
Julia twin, declaration, status, inner no code yet sites):

1. the 289 `^(VMI|VMH)\(` entries of the pin's `pl-vmi.c` (copy kept in `~/backups/lk-reports/gapscan/pl-vmi.c`; the `~/dev-zone/swipl-devel`
   checkout is NEWER than the pin (cf6960c2, 7405 lines), so its line numbers differ: all C lines in this file are the pin's);
2. a VMI is RUN when its name is in the `VMI_RUN` tuple (223 names); the dispatcher raises `NotPortedError` for everything else;
   a VMH is a LABEL when `@label name` exists in `src/pl-wam.jl` 3265-7609, OPEN otherwise;
3. the inner sites are the `no code yet` words in comments of the labels (38 lines, listed in section 2).

**Julia twin.** The VM is a dispatcher: `src/pl-vmi.jl` declares each opcode (`code(n)`, `_CODE_TABLE` row, operand kinds) and the
run loop `PL_next_solution_guarded` (src/pl-wam.jl 3265-7609) has one `@label` per VMI/VMH with a `# PORT: pl-vmi.c NAME` marker;
`@vmi_dispatch(thiscode, VMI_RUN)` jumps to it. The twin column of `vmi_table.tsv` is that label's line (e.g. `B_EQ_VV` pl-wam.jl:4139,
`I_FAIL` :6240, `I_TRUE` :6246, `I_VAR` :6252, `C_FASTCOND` :5973, `A_ADD_FC` :6307, `B_ARG_CF` :4192, `arg3_fast` :4203, `arg3_slow`
:4220). The families `I_FCALLDET1..10` and `I_FCALLNDET1..10` share the label of `I_FCALLDET0`/`I_FCALLNDET0` (macro-expanded upstream,
one label here; their twin cell is "-" but status RUN).

### 1.1 The open entries, one line each (C line = pin; size = C lines)

| entry | C line | what upstream does | Julia today |
|---|---|---|---|
| `D_BREAK` | 280 (88) | executes the original instruction under a breakpoint (`replacedBreak`, `break_at`) | no label; `$break_at` exists only on wip/dbg1-break (DBG1) |
| `I_NOP` | 443 (4) | `NEXT_INSTRUCTION` | `I_NOP` declared (pl-vmi.jl:144) but not in `VMI_RUN`; no compile emits it |
| `retry` (VMH) | 386 (51) | re-enters a frame from the debugger's `retry` (`FR_...`, `CHP_DEBUG`) | none; needs `retryFrame` (absent in pl-trace.jl) |
| `bvar_globalise` (VMH) | 1125 (10) | `isVar(*p)` -> globalise a first-var slot into the global stack | none; replaced: the kernel's slots are cells, `B_VAR*` moves words (pl-wam.jl:3835 comment) |
| `debug_eq_vv`, `debug_neq_vv` (VMH) | 1417, 1493 (7 each) | `NFR=lTop; DEF=GD->procedures.strict_equal2 / not_strict_equal2; normal_call` | none (the flag is never false in kernel) |
| `debug_pred1` (VMH) | 3210 (15) | globalise the var, `DEF=lookupDefinition(fpred, system)`, `*ARGP++=*p`, normal_call | none |
| `i_exit_alerted` (VMH) | 2185 (22) | at `I_EXIT` with `LD->alerted`: debugger exit port, coverage, profiler | none; I_EXIT label tests nothing (pl-wam.jl:5609 comment) |
| `exit_profile` (VMH) | 2276 (5) | `profExit(FR->prof_node)` | none; no `prof_node` field in the frame |
| `foreign_resume` (VMH) | 4582 (21) | re-enter a foreign nondeterministic predicate after a yield | none; owner TH1 |
| `b_throw_unwind_debug` (VMH) | 5113 (100) | the debugger's view of an exception unwinding (`dbg_except_start_tracer`, `exception_hook`) | none; the debugger-off arm `b_throw_unwind` is ported (pl-wam.jl:7503) |
| `debug_call_continue` .. `debug_resume` (7 VMH) | 7057-7216 (16-41 each) | the call/exit/unify/redo/cut ports of the tracer (`tracePort`) and the debugger's resume | none; pl-trace.jl has no `tracePort`, no `CHP_DEBUG` |
| `B_THROW` | 4955 (5) | `throw/1` compiled inline | not run: the compiler compiles throw/1 as a call; reachable only via `'$vm_assert'/3` (COMPPLAN1-P3) |
| `S_THREAD_LOCAL` | 3499 (10) | per-thread clause list supervisor | none; THR-TL1 (11 refs in the dedup) |
| `H_SMALLINTW`, `B_SMALLINTW`, `L_SMALLINTW`, `A_INTEGERW`, `T_TRY_SMALLINTW`, `T_SMALLINTW` | 487, 962, 2537, 3818, 6622, 6628 | the `CODES_PER_WORD==2` forms | `assert(0)` upstream on 64-bit; never emitted: marker only |

### 1.2 The inner no code yet sites (pl-wam.jl line: what is missing)

3835 `isVar`/`bvar_globalise` (B_VAR cont) . 4030 B_UNIFY_VV `CHECK_WAKEUP` (the comment is STALE: line 4047 does it). 4141 B_EQ_VV and
4154 B_EQ_VC `vmi_builtin=false` . 4269/4278 I_YIELD (TH1: raises NotPortedError) . 4798 I_SSU_COMMIT debugger port . 4823
i_enter_alerted coverage and unify port . 4887 depart_or_retry_continue profiler node . 4936 depart_alerted (`getProcDefinedDefinition`
other users: profiler, coverage, debugger) . 5122 I_CALL1 debug output . 5501 I_CATCH retyping . 5521 I_EXITCATCH . 5609 I_EXIT alerted . 5616
exit_continue profiler . 5645 exit_det_error `exit_profile` . 5674 exit_watched `profResumeParent` . 5701 I_EXITFACT alerted block (unify port,
coverage) . 5707 exit_checking_wakeup heartbeat (`LD->yield.frequency`) . 5899 I_CUT . 5975 C_FASTCOND `vmi_builtin=false` . 6241 I_FAIL, 6247
I_TRUE, 6253 I_VAR (TYPE_TEST family) `vmi_builtin=false` . 6312, 6358 A_ADD_FC (`vmi_builtin=false`; `A_INTEGERW`) . 6382 A_ENTER (a comment
about NotPortedError mid-sequence, not a gap) . 6605 S_VIRGIN profiler and thread-local . 6689 S_STATIC debugger `CHP_DEBUG` . 7097 I_FEXITDET/NDET
`CHP_DEBUG` . 7181 shallow_backtrack `CHP_DEBUG` . 7277, 7378, 7454 deep_backtrack (debugger `trace_action`, the block's other arms,
`NotPortedError`) . 7496 b_throw_debug (debugger, `print_unhandled_exception`).

Two of the kernel's comments are WRONG and are fixed by piece A: "only the debugger clears the flag" (4141, 4154, 5975, 6241, and
src/pl-wam.jl:1916-1920 "vmi_builtin is always true (no debugger)") — `vmi_builtin` is an ordinary Prolog flag that the user sets with
`set_prolog_flag/2` (src/os/pl-prologflag.jl:2132) and `debug/0` clears (src/pl-pro.jl:300-302, RUN_MODE_NORMAL). swipl's probe below proves
the user route changes the instruction count.

## 2. What the flag does (the one observable family)

Twelve C sites read `truePrologFlag(PLFLAG_VMI_BUILTIN)` (pin lines): B_EQ_VV 1393, B_EQ_VC 1434, B_NEQ_VV 1466, B_NEQ_VC 1510, `arg3_fast` 1554,
C_FASTCOND 2821, I_FAIL 3157, I_TRUE 3177, I_VAR 3198, I_NONVAR 3233, the TYPE_TEST macro 3258 (the other nine type tests), A_ADD_FC 4098.
When the flag is false each instruction builds an argument frame and CALLS the predicate (`==/2`, `\==/2`, `var/1` .. `callable/1`, `fail/0`,
`true/0`, `is/2`, `arg/3`), so a frame, a call port and one more inference exist. C_FASTCOND becomes C_IFTHENELSE.
Seven more sites read the cached `LD->slow_unify` (1174, 1197, 1224, 1264, 1284, 1332, 1355; B_UNIFY_* and `unify_var_cont`), which
`updateAlerted` (pl-wam.c:207) sets from `!PLFLAG_VMI_BUILTIN || occurs_check != false` and which `debugmode` (pl-pro.c:382) refreshes.

Kernel today: `arg3_fast` reads the flag (pl-wam.jl:4210) and `arg3_slow` calls `arg/3` (done in ARGINL; the test
test/core_lang/test_arg_body_swipl.jl:110 uses exactly this harness); every other site above ignores it; `_slow_unify` (pl-wam.jl:1920) reads
only `occurs_check` (so `debug/0` does not turn body unification into calls of `=/2`, unlike swipl).

**swipl measurement** (`probe_vmi_builtin.pl`, `.out`; code dumps `probe_vmi_builtin_dump.pl`, `.out`; `probe_slow_unify.pl`, `.out`).
Measure: inferences of `call(G)` with the flag false minus true (both by `set_prolog_flag`), minus the same for `call(true)` (baseline 1 at the pin).

* +1: `==`, `\==` (var and constant forms), all eleven type tests the probe exercised (var, nonvar, integer, rational, float, number, atomic, atom,
  string, compound, callable), the A_ADD_FC clauses (`Z is X+1`, `Z is X+2`), the B_ARG_CF clause (`arg(1,T,X)`; the second `arg/3`
  of `to_arg2` is a normal call in both modes, so also +1 total).
* +3 for `( fail ; true )`, +2 and +3 for `( X == a -> true ; true )` with X == a true and false: C_FASTCOND becomes C_IFTHENELSE (no extra
  inference), the called predicate is one inference when it succeeds and TWO when it fails (a hypothesis from these agreeing rows, not read from the C).
* 0 (controls): `X = Y` (b_unify_vv: `slow_unify` is NOT refreshed by `set_prolog_flag`), `( X = 1, ! ; true )`, a user predicate call, the
  arithmetic compare `a_lt`, and `t_true :- true` (compiled to `i_exitfact`: `true` as the whole body leaves no I_TRUE: not a row for I_TRUE).
* `debug/0` (`probe_slow_unify.out`): each body `=` becomes one call (+1 per unification: `t_unify` 1, `t_unify2` 2), `b_eq_vv` +1.
* Results are identical with the flag on and off, except ONE error context: `to_isadd(a,_)` raises `type_error(evaluable,a/0)` with context
  `to_isadd/2` on (A_ADD_FC raises itself) and `system:(is)/2` off.
* `debug/0` sets the flag false, `nodebug/0` true again (last two lines of `probe_vmi_builtin.out`).

The dump shows which instruction each row reaches: `to_isadd` = `a_add_fc(2,0,1)`, `to_arg` = `b_arg_cf(1,0,2)`, `t_cond` = `c_fastcond` + `b_eq_vc`,
`t_fail` = `c_or` + `i_fail` + `i_true`. Without `optimise=true` the same clauses compile to `a_add` and plain `arg/3` calls: the program of
the draft sets the flag first.

## 3. Pieces

Numbers are entries (VMI + VMH) per piece; "struct" = needs a new struct or field; "engine" = the rows need the dispatcher running
(all of them do; only piece H can be tested without one). Dependencies point to callees (functions the piece must call).

| piece | entries | new struct or field | needs the engine | needs the Opus word |
|---|---|---|---|---|
| A | 10 | 3 GD procedure fields | yes | yes |
| B | 12 | none (or 11 optional) | yes | yes |
| C | 7 | 1 LD field | yes | yes |
| D | 7 | 1 frame field | yes | yes |
| E | 6 | none beyond COV1's | yes | yes, with COV1 |
| F | 11 | `CHP_DEBUG`, tracer state | yes | yes, after DBG1 |
| G | 4 | none (TH1's) | yes | yes, after TH1 |
| H | 10 | none | no (markers) / `'$vm_assert'` for B_THROW | markers: no; labels: yes |

**A — the first piece: `vmi_builtin=false` in the comparison and control instructions** (10 entries: `B_EQ_VV`, `B_EQ_VC`, `B_NEQ_VV`, `B_NEQ_VC`,
VMH `debug_eq_vv`, VMH `debug_neq_vv`, `I_FAIL`, `I_TRUE`, `C_FASTCOND`, `A_ADD_FC`; the `arg3_fast` site is already ported). Each site
tests `truePrologFlag(ld, PLFLAG_VMI_BUILTIN)` (the helper exists, pl-wam.jl:4210), builds the argument frame (`globaliseVar` of a first-var
slot is a slot-to-cell link in the cell representation: reuse `_slot_link!`/the `B_ARGVAR` code, pl-wam.jl:3795) and jumps to `normal_call`
(:4855). Callees: `normal_call`, `lookupDefinition`/`lookupProcedure` for `fail/0`, `true/0`; `GD->procedures.strict_equal2`,
`not_strict_equal2`, `is2`. A_ADD_FC off: build `expr = +(np, add)` on the global stack (3 cells), `globaliseFirstVar(rp)`, argument 1 = the
slot, argument 2 = the compound, call `is/2`. C_FASTCOND off: `@goto C_IFTHENELSE`.
*Struct:* three GD procedure fields following `procedures_arg3` (src/pl-global.jl:199; set in pl-ext.jl:252): `procedures_strict_equal2`,
`procedures_not_strict_equal2`, `procedures_is2`; a GD change restarts the daemon. (`fail/0` and `true/0` need no field: upstream uses
`lookupDefinition(FUNCTOR_fail0, MODULE_system)`; the kernel does one lookup per call on this cold path.)
*Also in this piece (comment only):* the four stale "only the debugger clears the flag" comments and the `_slow_unify` comment.
*Opus:* it edits ten labels of the engine's run loop, adds GD fields (daemon restart) and puts a branch into hot labels (`B_EQ_VV`, `I_VAR`):
the bench (alloc bench, dispatcher's go) must show no allocation. D-1396.

**B — the type tests** (12 entries: VMH `debug_pred1` and the eleven `I_VAR`, `I_NONVAR`, `I_INTEGER`, `I_RATIONAL`, `I_FLOAT`, `I_NUMBER`, `I_ATOMIC`,
`I_ATOM`, `I_STRING`, `I_COMPOUND`, `I_CALLABLE`). One helper `debug_pred1` (pl-wam.jl label, one body, argument = functor of the predicate) and one line at
the top of each label. Callee: `lookupProcedure(functor, system)` per call. Depends on A only for the shared way of building the frame; can be done
alone. No struct. *Opus:* the same hot-label branch.

**C — `LD->slow_unify`** (7 entries, one per C site above: the `unify_var_cont` VMH and `B_UNIFY_EXIT`, `B_UNIFY_FF`, `B_UNIFY_FV`, `B_UNIFY_VV`,
`B_UNIFY_FC`, `B_UNIFY_VC`). A cached `PL_local_data` field refreshed where swipl's `updateAlerted` runs (the kernel has `debugmode`, pl-pro.jl:300, and the
occurs-check flag setter) — NOT read live from the flag, since swipl's own `set_prolog_flag(vmi_builtin,false)` leaves body unification inline
(row vb20, 0). `_slow_unify` (pl-wam.jl:1920) then returns the field. *Struct:* one LD field (restarts the daemon). *Opus:* an LD change, seven
labels, and the refresh points are in pl-pro.jl (engine core).

**D — the profiler hooks** (7 entries: `exit_profile`, `S_VIRGIN` profiler arm, `depart_or_retry_continue` node, `exit_watched` `profResumeParent`,
`exit_continue` profiler, `exit_det_error`'s `exit_profile`, `I_EXIT`'s alerted profiler arm). Callees: the `profCall` family in src/pl-prof.jl (present).
*Struct:* the frame has no `prof_node` field (the `FR->prof_node` of pl-incl.h). Not probe-able by a count; needs `profile/1` output shape (the row would
be the node tree). *Opus:* a frame field is a change to the engine's core layout.

**E — coverage and the unify port** (6 entries: `i_enter_alerted` coverage, `I_EXITFACT` alerted block, `i_exit_alerted`, `I_SSU_COMMIT` debugger arm,
VMH `debug_unify_continue` (shared with F), `depart_alerted`'s coverage user). Depends on COV1 (wip/ar1-pin carries 33 refs of `i_exit_alerted`;
pl-coverage.jl is the data layer only). Not a Sonnet-first piece: it duplicates COV1's work if started now. Wait for COV1's landing.

**F — the debugger** (11 entries: `D_BREAK`, `retry`, `debug_call_continue`, `debug_exit_continue`, `debug_unify_continue`, `debug_redo_continue`,
`debug_cut_call_continue`, `debug_cut_exit_continue`, `debug_resume`, `b_throw_unwind_debug`, and `b_throw_debug`'s debugger arm). Depends on
`tracePort`, `CHP_DEBUG`, `retryFrame` (all absent from pl-trace.jl) and on DBG1 (D_BREAK exists only on wip/dbg1-break). Opus, after DBG1 lands.
Not probe-able with the release build (see the draft's last block).

**G — yield, heartbeat, foreign resume** (4 entries: `I_YIELD` (the two NotPortedError raises, pl-wam.jl:4269, 4278), `foreign_resume`,
the heartbeat arm of `exit_checking_wakeup`, `S_THREAD_LOCAL`). Blocked on TH1 (threads) and THR-TL1; no work here.

**H — markers and the not-emitted entries** (10 entries: `H_SMALLINTW`, `B_SMALLINTW`, `L_SMALLINTW`, `A_INTEGERW`, `T_TRY_SMALLINTW`, `T_SMALLINTW`,
`I_NOP`, `B_THROW`, `bvar_globalise`, plus the wrong comment at pl-wam.jl:4030). Comment lines: `# PORT: pl-vmi.c NAME` + `# DIVERGES:` (the six W
forms: CODES_PER_WORD==1, upstream `assert(0)`; `bvar_globalise`: cell slots; `I_NOP`: declared but never emitted, the code is the one line
`@goto next_instruction`; `B_THROW`: compiled as a call). That clears the entries the marker-scanning tools count without a code change.
The only code is `I_NOP` and `B_THROW` labels, reachable by `'$vm_assert'/3` (COMPPLAN1-P3) — until that exists, no row. *Opus:* the
marker lines are comments in src/pl-wam.jl and src/pl-vmi.jl, so the Opus word is not needed for them (say "comment-only" in the commit);
the two labels need it.

### 3.1 Recommended order

1. **A** (the observable behaviour, swipl oracle rows, small and independent). 2. **B** (same mechanism, one helper). 3. **H** markers (no behaviour,
clears 8 names) any time, in parallel with A as a comment-only agent. 4. **C** after A and B (needs the daemon restart for the LD field; the
rows su01-su04 pin the refresh point). 5. **E** only after COV1 lands. 6. **D**, then **F** (after DBG1), then **G** (after TH1).

## 4. Draft test for piece A (`evidence/VMIPLAN1/test_vmiplan1_swipl.jl.draft`)

Not run, not registered. Four tables: `_VB` (27 inference-delta rows: 22 positive and 5 controls), `_VR` (10 result rows, exactly one differs: the
error context of A_ADD_FC), the flag/debug/0 row (already covered by test/core_lang/test_debug_flag_swipl.jl:400-454), `_SU` (4 rows for piece C).
Guards: the tables are non-empty with ids unique and the positive/control counts asserted (a guard that cannot pass, fail, or compares the wrong thing:
both sides non-empty through one extractor). The behaviour rows are `@test_skip` until A is coded.

**Cannot be probed with the release build:** `D_BREAK` and the whole `debug_*_continue` family, `debug_resume`, `retry`, `b_throw_unwind_debug` (tracer
and debug build: no count is observable), `exit_profile` (needs `profile/1` timing), `foreign_resume` (threads), `S_THREAD_LOCAL`, the six `*W`
forms (never emitted), `B_THROW` and `I_NOP` (only via `'$vm_assert'/3`). Rows `vb16`/`vb20`/`vb21`/`vb22`/`vb25` are controls (0 extra).
`debug_eq_vv` and `debug_neq_vv` have no separate row: they are the callee of vb01-vb04.

**Mutants piece A needs** (the TARGETS list is every test file that runs the mutated code, D-0238; none of them is the draft alone):

| id | mutation (in the label named) | killed by |
|---|---|---|
| m01 | `B_EQ_VV`: invert the flag test (`truePrologFlag` -> `!truePrologFlag`) | vb01, vb17.. every `==` row |
| m02 | `B_EQ_VC`: skip the argument 2 store (constant not put in the frame) | vb02 (result of the called `==/2`), vb18, vb19 |
| m03 | `B_NEQ_VV`: call `strict_equal2` instead of `not_strict_equal2` | vb03 + a result row with a true `\==` |
| m04 | `B_NEQ_VC`: argument order swapped | vb04, a `\==` result row |
| m05 | `I_FAIL`: off branch falls through (no `fail/0` call) | vb17 |
| m06 | `I_TRUE`: off branch calls `fail/0` | vb17, vb18 |
| m07 | `C_FASTCOND`: off branch not taken (still sets `fast_condition`) | vb18, vb19 (the extra inference of the condition's choice point) |
| m08 | `A_ADD_FC`: expression built `X-1` / constant dropped | vb23, vb24, a result row (the sum, not just the count) |
| m09 | `A_ADD_FC`: the called `is/2` receives the unlinked first-var slot | vb23 result row |
| m10 | `debug_*` helper: `setNextFrameFlags` omitted (cut barrier lost) | a row with a cut in the caller after the call (add `t_cut`-style row `vb21`) |
| m11 | the flag branch uses `ld.prolog_flag_occurs_check` instead of the flag | every positive row |
| m12 | `arg3_fast`: flag test removed (always the inline route) | vb26, vb27 (already killed by test_arg_body_swipl.jl: record it as TARGET there) |

TARGETS for all: `test/core_lang/test_vmiplan1_swipl.jl`, `test/core_lang/test_arg_body_swipl.jl` (the harness and the `arg3` rows),
`test/core_lang/test_debug_flag_swipl.jl` (the flag), `test/core_lang/test_head_unify_swipl.jl` (the unify family and `slow_unify`; m11 touches it),
and every test that compiles a clause with `==`, a type test, `fail`, `true` or `A_ADD_FC` and runs it — that is most of `test/core_lang`: the
mutant runner's coverage selection (not a hand list) decides the rest; state in the commit which files it picked.

## 5. Dedup against the other refs

`git grep -nwE` for the open names over HEAD, wip/dbg1-break, wip/ar1-pin, wip/measure-19 (`evidence/VMIPLAN1/dedup_gitgrep.txt`, 211 lines,
run 2026-12-11), and a ref-wide pass over 931 refs (scratchpad `dedup.py`, results summarised here): nothing in any ref ports a name of
pieces A-C. The only hits besides HEAD's comments:
* `D_BREAK`: wip/dbg1-break (src/pl-comp.jl `setBreak`, pl-global.jl `comp_breakpoints`) — piece F's prerequisite;
* `S_THREAD_LOCAL`: 11 THR-TL1 refs (thread-local supervisor) — piece G;
* `i_exit_alerted`: 33 refs, COV1 on wip/ar1-pin — piece E;
* `debug_eq_vv`, `debug_pred1`, `exit_profile`: only the same "no code yet" comments in every ref (their line numbers differ per ref).
`B_THROW`, `I_NOP`: pl-vmi.jl:142-144 (the declaration), pl-comp.jl (stepPC skips I_NOP), pl-gcdriver.jl:231 (a comment naming B_THROW's caller).

## 6. Notes

* For the private register (by SHA only, 18168e629eab): none new. (Upstream's `I_TRUE`/`I_FAIL` off-branch uses `FUNCTOR_true0` lookups per call; harmless.)
* Probe files: `probe_vmi_builtin.pl/.out`, `probe_vmi_builtin_dump.pl/.out`, `probe_slow_unify.pl/.out`, `probe_vm_dump.pl/.out` (the
  earlier code-dump probe of throw/1, `'$throw'/1`, `==`, nonvar, c_fastcond, arg/3 and the flag at compile time). Run each with
  `swipl -q -g "consult('FILE'),run" -t halt` (the dump files run on consult).
* The probes' dump pattern is `'$fetch_vm'(Ref, PC, Next, I)` from COMPPLAN1 (`dump(Ref, PC, L)`); any other call shape of that predicate takes the
  whole process down: copy the pattern, do not vary it.
* Sources read: `git show 18168e629eab:src/pl-vmi.c` (pin copy `~/backups/lk-reports/gapscan/pl-vmi.c`: 1170-1580, 2817-2840, 3150-3320, 4090-4125),
  src/pl-wam.jl (1916-1935, 2668, 4136-4260, 6236-6310 and the 38 inner lines), src/pl-vmi.jl, src/pl-global.jl:190-202, src/pl-pro.jl:300-302,
  src/os/pl-prologflag.jl:239-240, 2132, src/pl-trace.jl, pl-prof.jl, pl-coverage.jl (function lists), test/core_lang/test_arg_body_swipl.jl:100-150.
