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
