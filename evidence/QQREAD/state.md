# QQREAD state (wip/qqread, from main a442a9c61)

EDIT-ONLY: no Julia was run, nothing pushed. Everything below is UNTESTED.

## Commits (in order)
- 19565be88 ADDED: reader core (read_qq_start/resume, get_quasi_quotation, is_quasi_quotation_syntax, parse_quasi_quotations, handle table).
- f587032f7 ADDED: `$qq_open/2` (`pl_qq_open2_va`, registered last in `PL_predicates_from_read`), `rd.quasi_quotations = qq` in
  `read_term_from_stream` (the NotPortedError is gone), stale "refuses quasi-quotations" comments fixed, JET manifest rows
  (test/static_analysis_manifest.jl, block "QQREAD"), fix: the quotation's result variable is a GLOBAL CELL (`makeRefG(c)`)
  shared by the term-stack entry and `result`'s slot (a variable in a local slot copied into the term stack would be a different variable).
- 8deda2bad TEST: `_BI_KERNEL_MISSING_FOREIGN` 150 -> 149, DERIVED (the .out has `t1 system $qq_open 2 01100000 none`), dated comment added.
- (uncommitted at this write, committed with this note) test/core_text/test_read_term_swipl.jl: the testset "dict syntax is read (RDDICT);
  a quasi-quotation is read (QQREAD)" now compares ten quasi-quotation error texts with swipl's (`_tr_compare`), no NOTPORTED.
  Expected balls were read from swipl 10.1.20 with term_to_atom/2 (comment in the test lists them). The text positions in the balls
  (string("{|x||y|} . ",2) etc.) are compared too: if the kernel's differ, the gate says which.

## Risks resolved by reading
- `variable.times`: `mutable struct variable` -> `var.times += 1` is fine.
- `_unify_position!` tuples: `token.start/end_` are Int64, `qqend` Int64, `()` matches NTuple{0,term_t}: types fit.
- `callProlog` lTop assert: `PL_new_term_refs` keeps `fliframes[ctx].size`/`lTop` in step (pl-fli.jl:48,64); the same call shape as pl_sig_atomic1_va.
- `export_cells(ld, cell_export{T}(), -(t + 1))`: the same call form as the removed refusal code used.
- bare-variable Syntax term (`{|X||y|}`): `_ts_put_term!` links an unbound/variable entry through `_ts_link_word!` (as `read_term` does for a single variable); swipl's answer is invalid_quasi_quotation_syntax(_).
- module-level globals: test_type_discipline.jl forbids the identifier `Any` in src (ANY_ALLOWED is empty), so `_QQ_LIVE` is `Dict{Int, read_data}` (abstract value type, no `Any`), guarded by `_QQ_LOCK`; `_qq_lookup(::Type{T}, h)` asserts the type with `isa` so `$qq_open` has no dynamic dispatch. No rule forbids a const global.
- NOT resolved (check at the gate): `{|S||}` gives length -1 in the handle (upstream passes -1 too: `$qq_open` then raises domain_error not_less_than_zero); the comment on `get_quasi_quotation` says "negative length is the empty text" but only the option branch clamps: check swipl's behaviour (`{|x||}` is an unknown-syntax error before `$qq_open`, so only a defined syntax reaches it) and fix the comment.

## LEFT, in order
1. test/core_text/test_read_stream_swipl.jl: rt302 (`read_term(S,T,[quasi_quotations(Q)])` on `f(X).`) is in `_RT_KNOWN` (~l.616-624) with pinned
   "t_rt302 jlerr NotPortedError ..."; swipl answers `t_rt302 c[116,95,114,116,51,48,50]/1(c[45]/2(c[102]/1(V0),nil))` (line ~862 of `_RT_PINNED`).
   Move rt302 to `_RT_CASES` (next to rt300/rt301 ~l.538-545, `_RT_CASES` entry has (id, goal)), delete it from `_RT_KNOWN`, fix the comment above
   `_RT_KNOWN`, and REMOVE its row from `_RT_PINNED` at the right index (the pinned list is ordered cases then known rows, line ~862 is inside the case part:
   check the ordering rule at ~l.937-975: `length(_RT_PINNED) == length(_RT_CASES) + length(_RT_KNOWN) + 1`, the row stays in the case part at the
   case's position). If swipl-pinned rows are generated, regenerate from swipl (the file compares `_rt_swipl_lines` live, l.981). Add a case with a real quotation
   and the option, e.g. `read_term(S,T,[quasi_quotations(Q)])` on `{|x||ab|}.`: swipl gives Q = [quasi_quotation(x,[97,98],[],_)] (check with swipl).
2. test/core_text/test_read_positions_swipl.jl ~l.489-500 testset "the refusals that stay: unicode_atoms (read_clause/3), quasi_quotations (read_term_from_atom/3)":
   the second call (`read_term_from_atom` with option `quasi_quotations` with value `nothing`) must no longer be `:notported`; query swipl for the real answer
   (the option value is a variable: `read_term_from_atom(a, T, [quasi_quotations(Q)])` -> T = a, Q = []) and assert it (rc === :true, the answers); rename the testset.
3. New test file test/core_text/test_quasi_quotation_swipl.jl (model: test_read_term_swipl.jl driver + `_tr_call`; or test_read_stream_swipl.jl):
   read_term/2,3 with `quasi_quotations(Q)` (`{|x||text|}`, empty text, UTF-8 text, two quotations, in a compound, with `subterm_positions`
   -> `quasi_quotation_position(From,To,SyntaxTerm,SyntaxPos,ContentPos)`), the syntax errors listed in the term test, singleton handling
   (`{|x||y|}` result variable counts; `is_singleton` qq scan), `$qq_open` errors (`type_error(read_context, a)`, `existence_error(read_context, '$quasi_quotation'(999,0,0))`),
   and the positive no-option path through a user-defined `system:'$parse_quasi_quotations'/2` hook ONLY if the test db can assert it (the kernel loads no library(quasi_quotations)).
   Every leaf testset needs at least one real assertion (inert guard). Register it wherever siblings are listed (grep the test runner list / `test/runtests.jl` / the
   file lists for `test_read_term_swipl.jl`).
4. tools/mutants/QQREAD.py (model tools/mutants/LEFTROWS13.py): mutants for read_qq_start (stop "|" / maxpri / positions pv), read_qq_resume (TK_QQ_BAR check, qqend-2,
   the PL_unify of av+3 result, the list append), get_quasi_quotation (`}`/`|` scan, option vs handle branch, bar index), is_quasi_quotation_syntax (option -> true,
   P_QUASI_QUOTATION_SYNTAX test, the two error terms), parse_quasi_quotations (the option branch, unify_nil, callProlog module system), is_singleton qq scan
   (`var.times += 1`), `_qq_register!`/`_qq_unregister!`/`_qq_lookup`, pl_qq_open2_va (functor test, magic test, `s.encoding`, the position copy,
   existence vs type error), `rd.quasi_quotations = qq`. Each `old` once in its file; unique names; TARGETS = test_quasi_quotation_swipl.jl, test_read_term_swipl.jl,
   test_read_stream_swipl.jl, test_read_positions_swipl.jl (and test_boot_image_swipl.jl for the registration row). Check `python3 -I tools/mutate_ci.py plan tools/mutants/QQREAD.py`
   (rc 0) and `python3 -I tools/test_mutate_ci.py`.
5. docs: docs/architecture.md (~l.3906 still says "`parse_quasi_quotations` (none is ever collected) ... `$qq_open/2`" NOT PORTED) and docs/port_inventory.md are
   regenerated by `warm.sh inventory` at the gate (not run here); docs/r2_upstream.tsv already has the `$qq_open/2` row (class other, defined(O_QUASIQUOTATIONS)).
6. The two swipl-devel test files (core_text/test_qq, library/test_strings) need library(quasi_quotations)/library(strings) from Prolog: NOT checked.

## GATE LIST (in order, all on a daemon the dispatcher assigns; none run yet)
fmt; `tools/warm.sh check` (includes the Pkg.test-way run); every changed/new test file on all three term types (test_read_term_swipl, test_read_stream_swipl,
test_read_positions_swipl, test_quasi_quotation_swipl, db/test_boot_image_swipl: the PIN line must read 149 else fix the constant);
`tools/pkgtest_way.sh <file>` ONE at a time for each changed test file; test/test_type_discipline.jl; test/static_analysis_manifest rows via the static-analysis
test (JET: `_qq_*`, the new read functions); push mutants/QQREAD at the WIP SHA once the list exists; branch-gate; the scan
over diff and messages (the D-0164 term list); then gate/qqread and mutants/QQREAD at the same SHA.
Expected first-run trouble: `read_qq_start`/`read_qq_resume` untested; `pframe` positional constructor arity; the `{|S||}` negative length; error-ball positions in the term test.

Lane state: no daemon used. No pushes.

## QQREAD3 (this agent, edit-only, no Julia) — DONE and LEFT
DONE (commits on wip/qqread, after 88b7b2a0d): a798c1c11 (rt302 -> case, rt339 new case, pin rows moved: ordering checked by script),
b60923964 + 65a1d3f45 (positions test asserts T=a, Q=[]; headers), c26b0e98e (NEW test/core_text/test_quasi_quotation_swipl.jl:
two consulted programs A/B, 63 rows, pins from swipl 10.1.20 with the generator in the agent's scratchpad (not kept), kernel-only rows qk01/qk02
hand-written; test files are found by glob: nothing to register; pkgtest/unit cost tables are "never hand-edited").
swipl FACTS found (for the note / upstream register, by SHA only): (a) a clause whose HEAD holds a quotation (`r1({|pos||x|}).` in a consulted file)
makes swipl's debug build assert at record_clause (source_line_no != -1): not tested; (b) `{|x||}` WITH the quasi_quotations option gives a text
swipl's print/1 cannot write (assert in writePrimitive): not tested, the kernel gives the empty text (clamp); (c) `{|cs||}` through the hook gives
domain_error(not_less_than_zero,-1) from $qq_open (row qh18, so get_quasi_quotation's comment "negative length is the empty text" is WRONG for the
handle branch: fix the comment, only the option branch clamps); (d) `$qq_open('$quasi_quotation'(a,0,0),_)` is type_error(address,a), (1.5,0,0)
type_error(address,1.5), (1,a,0) type_error(integer,a), (1,2) type_error(read_context,..): rows qe01-qe07 compare the kernel with these.
Expected first-run trouble in the new file: program B consult (`system:'$parse_quasi_quotations'` clauses, `'$set_predicate_attribute'(user:up/4,
quasi_quotation_syntax,true)`, assertz of a quotation in a directive); rows qh20-qh22 (stream position of the text: swipl gives line-linepos of the
text start in the file: r1 22-21, r2 24-8, r3 got(..)); qk02 expects gone(8,2) (handle start 8, length 2), hand-written.
LEFT:
4. tools/mutants/QQREAD.py NOT WRITTEN. Model: tools/mutants/READOPTS.py (LEFTROWS13.py does not exist in this tree): `m(id, old, new, file=R, equivalent=None,
   targets=None)`, `MUTANTS = [...]`, TARGETS = test_quasi_quotation_swipl.jl, test_read_term_swipl.jl, test_read_stream_swipl.jl,
   test_read_positions_swipl.jl, test/db/test_boot_image_swipl.jl. Planned mutants (each `old` must be counted ONCE in src/pl-read.jl with a python3 -I
   checker; the ENC_ISO_LATIN_1 name and PL_STRING (src/SWI-Prolog.jl:133) must be checked before use): read_qq_start `req.stop = "|"` -> "",
   `req.positions = pv != 0 ? pv + 1 : 0` -> pv+2, `(token.start, _POS_VARIABLE)` -> start+1, `if rd.quasi_quotations != 0\n rd.qq = rd.quasi_quotations` -> false,
   `rd.qq_tail = PL_copy_term_ref(ld, rd.qq)` -> new ref, `if rd.varnames == 0` -> false, `f.qq_pv = pv` -> 0, the result cell (`ld.slots[result + 1] = makeRefG(c)` -> another cell);
   read_qq_resume `if token.type != TK_QQ_BAR` -> `if false`, `qqend - 2` -> -1, `ptr_to_pos(rd.here, rd)` +1, `Int64(qqend)` -1, `PL_put_term(ld, av + 2, rd.varnames)` -> av+1,
   `PL_unify(ld, av + 3, f.qq_result) || return 0` -> true, `&& PL_unify(ld, t, av)` -> `&& true`, `is_quasi_quotation_syntax(av, rd) || return 0` -> true;
   get_quasi_quotation `&& _byte(b, i - 1) == Int('|')` dropped, `rd.here = i + 1` -> i, `bar = i - 1` -> i, `if rd.quasi_quotations != 0   # option` -> ==, `bar > start ?` -> `bar > start + 1 ?`,
   PL_CODE_LIST -> PL_STRING, `start - rd.base` +1, `bar - start)` +1; is_quasi_quotation_syntax `if rd.quasi_quotations != 0\n return true` -> false, `!= 0 && return true` (P_QUASI_QUOTATION_SYNTAX) -> return false,
   `resolveProcedure(gd, name, 4, m)` -> 3, the unknown_ term without m.atom, the invalid_ term name swapped, `if na !== nothing` -> `=== nothing`;
   parse_quasi_quotations `PL_unify_nil(ld, rd.qq_tail) || return false` -> true, `if rd.quasi_quotations == 0\n av = ` -> `!=`, `PL_put_term(ld, rd.exception, ex[])` removed, the option-no-quotes arm `return PL_unify_nil(ld, rd.quasi_quotations)` -> true,
   read_term `rc = parse_quasi_quotations(rd)\n    rc || @goto out\n` -> `rc = true`, `@label out\n    _qq_unregister!(rd)` -> without the call, `_qq_unregister!`'s `lock(() -> delete!(...))` -> nothing,
   `_qq_lookup` `rd isa read_data{T} && return rd` -> `return nothing`; is_singleton `var.times += 1   # avoid a second scan` -> `+= 0`, `PL_var_occurs_in(ld, var.variable, result)` -> false, `if rd.qq != 0\n ld = rd.ld` -> false, `_PL_get_arg(ld, 4, head, result)` -> 3;
   pl_qq_open2_va `Symbol("\$quasi_quotation")), 3)` -> 2, `s.encoding = ENC_UTF8` -> latin-1, `(s_start + len - 1)` -> `s_start + len`, `s.posbuf.linepos = pos.position.linepos` -> 0, `s.posbuf.lineno = pos.position.lineno` -> 1,
   ERR_EXISTENCE <-> ERR_TYPE in the two PL_error calls, `_PL_get_arg(ld, 2, A1, arg)` -> 3; registration `PL_extension("\$qq_open", 2, ...)` -> 3 (kills test_boot_image + qe rows);
   `rd.quasi_quotations = qq` -> `= 0`. Declare EQUIVALENT (with the code reason): `rd.magic == RD_MAGIC` dropped (every live entry has the magic), `_qq_register!`'s `if rd.qq_id == 0` -> true (a second handle names the same read).
   Then `python3 -I tools/mutate_ci.py plan tools/mutants/QQREAD.py` (rc 0, read count=) and `python3 -I tools/test_mutate_ci.py`.
5. Fix the get_quasi_quotation comment (DIVERGES line ~4205: "a length that is negative ... is the empty text" -> only the option branch clamps; the handle branch passes -1 as upstream, `$qq_open` raises domain_error(not_less_than_zero,-1), row qh18);
   read-only note on whether library(quasi_quotations)/library(strings) load from the kernel boot (NOT checked: no reads left in this agent's budget); docs/architecture.md ~l.3906 regenerate at the gate.
Lane state: no daemon used, nothing pushed. Gate list above (item list at the top of this note) still applies; add test_quasi_quotation_swipl.jl and the
rt302/rt339 rows to the per-file runs on all three term types; the rt302/rt339 pins (swipl) are in test_read_stream_swipl.jl.

## QQREAD4 (edit-only agent, no Julia, nothing pushed) — DONE
- f4904fd4b: tools/mutants/QQREAD.py, 64 mutants (ids QQ-S1..S8 read_qq_start, QQ-R1..R10 read_qq_resume, QQ-G1..G12 get_quasi_quotation,
  QQ-Y1..Y6 is_quasi_quotation_syntax, QQ-P1..P6 parse_quasi_quotations, QQ-T1..T3 read_term/option, QQ-H1..H3 handle table, QQ-I1..I4
  is_singleton scan, QQ-O1..O9 `$qq_open/2`, QQ-X1 registration arity), 2 declared EQUIVALENT with file:line reasons (QQ-E1 `rd.magic == RD_MAGIC`
  dropped; QQ-E2 `_qq_register!`'s `qq_id == 0` guard forced true). Checked: every `old` counted exactly once in its file (python3 -I), unique ids, every
  target inside TARGETS; `python3 -I tools/mutate_ci.py plan tools/mutants/QQREAD.py` rc 0, `count=64`; `python3 -I tools/test_mutate_ci.py` 25 tests OK.
  ENC_ISO_LATIN_1 (src/os/pl-stream.jl:173) and PL_STRING (src/SWI-Prolog.jl:133), PL_CODE_LIST (:136) exist.
  The `old` strings are pre-fmt: re-fit any that `warm.sh fmt` rewraps (the fmt gate step changes only whitespace/wrapping).
- LIKELY SURVIVORS (found by reading the row goals; a row, not an equivalence claim, is the cure): QQ-G1 (a `}` inside the text without `|` before it:
  no row has one; add `{|x||a}b|}` with swipl's answer) and QQ-P1 (the option's list failing at its tail, e.g. `quasi_quotations([A|foo])` with a quotation;
  row 262 is `quasi_quotations([])`, which fails earlier in read_qq_resume). QQ-G5 needs a one-char text (qo rows have `a`: probably killed).
  Also expect QQ-H1/H2 to be killed only by the hook rows (program B) and QQ-T2/QQ-H3 only by qk02.
- f44ee4309: get_quasi_quotation's DIVERGES comment fixed (option branch clamps; the handle branch keeps -1, `$qq_open` raises
  domain_error(not_less_than_zero,-1), row qh18). Comment only.

## Do library(quasi_quotations) and library(strings) load from the kernel boot? (read-only, QQREAD4)
- NO. The boot is boot/*.pl of the vendored home (vendor/swipl-devel/boot: init, syspred, load, ... no library file); boot/load.pl names no library
  file, and the only quasi-quotation text in boot/ is syspred.pl:886-887, the `quasi_quotation_syntax` predicate property. So the hook
  `system:'$parse_quasi_quotations'/2` (library/quasi_quotations.pl:252-257, the `:- public` and the two clauses) does NOT exist after the boot:
  without the option every quotation is read, collected and then `$parse_quasi_quotations/2` is an unknown procedure unless a program defines it
  (test_quasi_quotation_swipl.jl's program B writes it by hand for that reason).
- The files EXIST in the tree the tests use: vendor/swipl-devel/library/quasi_quotations.pl and strings.pl (and INDEX.pl lines 731-734 and 890-893 index
  them, so the autoloader can find with_quasi_quotation_input/3, quasi_quotation_syntax/1, interpolate_string/4, dedent_lines/3, indent_lines/3).
  The kernel loads other library files at run time (36 test files `use_module(library(...))`: the tabling, load, qlf, filesex tests), so
  `use_module(library(quasi_quotations))` is the same mechanism; but NO test loads these two libraries yet, so whether they load is UNMEASURED
  (library/quasi_quotations.pl needs library(error) and library(pure_input) by autoload, `set_prolog_flag(quasi_quotations,true)`, `:- public` on a
  `system:` head, `'$qq_open'/2` and `functor(Content,'$quasi_quotation',3)` in with_quasi_quotation_input/3; strings.pl needs apply, error, lists,
  option, dcg/basics and quasi_quotations by autoload and declares `:- quasi_quotation_syntax(string)`).
- The swipl-devel test files (~/dev-zone/swipl-devel-cbf4e189/tests/): core_text/test_qq.pl (64 lines: plunit, `use_module(library(quasi_quotations))`,
  `:- quasi_quotation_syntax(prolog)`, two tests through `term_string/3` with `module(Me)` and `with_quasi_quotation_input/3`; the second expects
  `syntax_error(operator_expected)` raised from a read inside the quotation's stream) and library/test_strings.pl (366 lines: plunit, library(strings):
  interpolate_string, dedent_lines, indent_lines, the `{|string(X)||...|}` syntax). Neither is run by any test of the repo (no row in docs or tools names them).

## FINAL GATE LIST (unchanged from the top; what remains OPEN after it)
Gate, in order, on a daemon the dispatcher assigns (this agent used none; whether one is free is the dispatcher's lanes.conf): fmt (re-fit QQREAD.py's `old`
strings if fmt rewraps src/pl-read.jl) -> `tools/warm.sh check` (with the Pkg.test-way run) -> every changed/new test file on all three term types:
test_quasi_quotation_swipl.jl (NEW, untested: expect first-run trouble at program B's consult, rows qh20-qh22 stream positions, qk02 gone(8,2)),
test_read_term_swipl.jl, test_read_stream_swipl.jl (rt302, rt339), test_read_positions_swipl.jl, db/test_boot_image_swipl.jl (PIN line must read 149)
-> `tools/pkgtest_way.sh <file>` ONE at a time for each of those -> test/test_type_discipline.jl -> the static-analysis rows (block "QQREAD") -> push
mutants/QQREAD at the WIP SHA (the list now exists) -> branch-gate -> the scan over diff and messages -> push gate/qqread and mutants/QQREAD at
the SAME SHA. At the gate: `warm.sh inventory` regenerates docs/architecture.md (~l.3906 still says `parse_quasi_quotations` collects none) and
docs/port_inventory.md; docs/r2_owners.tsv line 97 (`refusal:... quasi_quotations option`, RD2) is now stale: its row must go with the regeneration.
STAYS OPEN: (1) core_text/test_qq and library/test_strings do not run: a step that loads library(plunit) + library(quasi_quotations) / library(strings)
through the kernel's own loader and runs them (the first measurement of whether those libraries load); (2) the two likely survivors need rows;
(3) swipl facts (a) and (b) of QQREAD3 (a quotation in a clause head asserts swipl's debug build; `{|x||}` with the option) go to the private register, by SHA only.

## QQREAD5 (edit-only, no Julia, nothing pushed) — the two likely survivors now have rows (audit D-1349 4a)
- 005ca9997 TEST: test/core_text/test_quasi_quotation_swipl.jl, 7 rows, every pin read from swipl 10.1.20 with the file's own driver
  (the program text and the new goals were run through it; the pins are in the file): qo21 `{|x||a}b|}` and qo22 `{|x||a}|b|}` with the option
  (text a}b / a}|b), qh23/qh24 the same two through the hook (`cs`: [97,125,98] / [97,125,124,98]) -> kill QQ-G1; qo23
  `quasi_quotations([A|foo])` and qo24 `([A,B])` with one quotation (swipl: the read FAILS: the list's tail is no []), qo25 `([A|Tl])` (Tl = []) -> kill QQ-P1
  (the mutant leaves the tail unchecked and the read succeeds). New rows sit after qo20 (A) and qh22 (B): pin lists keep case order,
  header and `length(PIN) == length(CASES) + 1` hold; two new testsets name them.
- tools/mutants/QQREAD.py: the two "LIKELY SURVIVOR" notes replaced by the killing rows; plan rc 0, count=64; tools/test_mutate_ci.py 25 OK.
- Re-read of the other 62 rows' goals: no further mutant without a killing row found by reading (QQ-G5 is killed by the one-char texts of qo03/qo04,
  QQ-H1/H2 by the hook rows, QQ-T2/H3 by qk02). UNMEASURED until the battery runs: the rows are untested in the kernel.

## QQREAD6 (edit-only, no Julia, nothing pushed, UNRUN)
- Item "docs/r2_owners.tsv line 97 is stale" done: the two RD2 owner lines of the quasi-quotation refusals
  (`refusal:src/pl-read.jl::start_pframe::read: a quasi-quotation ...`, `...::read_term_from_stream::read_term's quasi_quotations option`)
  are removed; neither refusal site exists in src/pl-read.jl any more (start_pframe's PF_QQ arm calls read_qq_start; the only
  NotPortedError left there are the blob arm, the NUL atom and unicode_atoms). A stale owner line is an R2-OWNER-STALE violation
  (test/test_r2_status.jl:475-504), so the gate would have failed on it.
- test/test_r2_status.jl: the owned-rows floor 116 -> 114, DERIVED (two owned rows closed), dated comment added. The gate's
  r2_collect measures the real count; if it reads another number, the floor sits AT the measured count (D-0736 (1)).
- docs/architecture.md (l.2665 RD2 table "3 | 0 | 3", l.3906) and docs/port_inventory.md stay generated by `warm.sh inventory` at the gate.
- STAYS OPEN: (1) core_text/test_qq and library/test_strings through the kernel's loader (needs a Julia run: first measurement of
  whether library(quasi_quotations)/library(strings) load); (3) swipl facts (a), (b) to the private register by SHA only (not in this repo).

## QQREAD7 (first Julia run; daemon 1 = the slot of ~/code/lk-lane-qqread, started by `warm.sh check`) — ALL GREEN, nothing pushed
- `warm.sh fmt`: "no changed .jl file" (it formats only files differing from HEAD; the tree was clean). The first `warm.sh check` (62 s) FAILED
  "NOT Blue-formatted: src/pl-read.jl, test_quasi_quotation_swipl.jl": formatted both through the daemon (JuliaFormatter `format`; pl-read.jl = two wrapped calls in
  `parse_quasi_quotations`, no logic). Second `check` (342 s) failed only on INVENTORY/COVERAGE/CODE-GRAPH/R2-STATUS drift of docs/port_inventory.md and
  docs/architecture.md: `warm.sh inventory` regenerated them (port_check clean, 454 files). Both are committed in f9eb28720. A THIRD `check` was not run after the
  commit (the drift was the last violation; the Pkg.test-way run is "over budget (360 s > 120 s)" and is left to `tools/pkgtest_way.sh <file>` ONE at a time: test_quasi_quotation_swipl.jl,
  test_read_positions_swipl.jl, test_read_stream_swipl.jl, test_read_term_swipl.jl, db/test_boot_image_swipl.jl, test_r2_status.jl: NOT RUN yet, still owed before any push).
  The mutants' `old` strings: every one still counts exactly once after the fmt (python3 -I check); `mutate_ci.py plan` rc 0, count=64.
- A fresh worktree has no `home/` (gitignored): the first file run errored 48/84 with "boot_global_data: .../home/boot/init.pl is missing"; built through the daemon
  (`tools/build_home.jl`'s `build_home`, included in the daemon, no third Julia process).
- PER-FILE RUNS (`warm.sh file`, three term types; raw logs evidence/QQREAD/file_*.log):
  test_quasi_quotation_swipl.jl 516/516 = 172 reference + 172 alt + 172 alt_interned, rc 0, FIRST RUN: qo21-qo25, qh20-qh24, qk02, program B's consult all pass (the pins
  and the engine agree; no fix to either was needed); test_read_term_swipl.jl 219/219 (73x3); test_read_stream_swipl.jl 717/717 (239x3; rt302, rt339 pass);
  test_read_positions_swipl.jl 141/141 (47x3); db/test_boot_image_swipl.jl 228/228 (76x3, PIN 149 holds); test_r2_status.jl 128/128 (floor 114 holds).
  Warnings in the logs: only the programs' own "Singleton variables" (swipl warns the same).
- OPEN ITEM (1) MEASURED: through the kernel's own loader, REFERENCE term type only (the upstream worker's type):
  (a) the measure's way (tools/swipl_tests_shim_harness.pl of wip/measure-34 + the plunit stand-in): core_text/test_qq.pl total=2 passed=2; library/test_strings.pl
      total=56 passed=56 (swipl 10.1.20 on the same harness: 2/2 and 56/56). evidence/QQREAD/upstream_shim_*.txt, snippet upstream_shim_snippet.jl.txt.
  (b) the REAL library(plunit) (home/library/ext/plunit), library(quasi_quotations) and library(strings), loaded by `load_file!` of the upstream test file, then `test_qq:test_qq` /
      `test_strings:test_strings`: LOAD ok; "All 2 tests passed", "All 56 tests passed", no warning, no error. evidence/QQREAD/upstream_realplunit_*.txt.
  So library(quasi_quotations)/strings DO load and work from the kernel's loader (the boot has no library file, they are loaded at run time, `quasi_quotation_syntax(string)`
  and the `$parse_quasi_quotations` hook included). NOT run: the alt and alt_interned term types for these two upstream files.
- Fixes to engine or pins in this step: NONE (formatting and generated docs only, f9eb28720).
- STAYS OPEN: the Pkg.test-way run per file (above); test/test_type_discipline.jl; `warm.sh check` once more on the final tree; mutants/QQREAD push at the WIP SHA, the 64 mutants
  in CI, branch-gate, the scan, gate/qqread push; swipl facts (a), (b) of QQREAD3 to the private register by SHA only.
