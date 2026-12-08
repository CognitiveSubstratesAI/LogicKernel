# CLAFLI state (class-A rows of pl-fli.c, audit D-1304 (2)c, D-1305)

Worktree ~/code/lk-cla-fli, branch wip/cla-fli at origin/main 6ef67204. Agent 1 read only; NO CODE WRITTEN, nothing run.
Queue rows: 38 class A (PORT_QUEUE.md "### src/pl-fli.c"). C text: `git show 18168e62:src/pl-fli.c` (line numbers below are in that file).
Julia file for all of them: src/pl-fli.jl (96 `# PORT: pl-fli.c` markers there). Style: see PL_get_list (pl-fli.jl:743), PL_cvt_i_uint (:572).
Conventions found: FLI fns take `(ld::PL_local_data{T}, t::term_t)` and RETURN the value or `nothing` (no out pointers); an atom_t at FLI level is the symbol `T`
(`_atom_value(ld, w)` word->T, `_atom_word!(ld, a)` T->word); the atom table is `ld.atoms` (atoms_t), `fetchAtomArray(atoms, i)`, `lookupBlob/lookupAtom`;
the kernel keeps NO mutable module-level state (SWI-Prolog.jl:~428); valid_term_t/validateAPI is not ported (owner FLI1), so skip it as the neighbours do.
Test pattern: white-box file like test/core_lang/test_memberchk_wb.jl (`_MW = lk_term_type(Union{Int64,Float64,String})`, `LK.PL_local_data{_MW}(LK.setupProlog(_MW))`,
`LK.PL_open_foreign_frame(ld)`, `LK.PL_new_term_refs`, `LK.PL_unify_atom`, `LK.PL_cons_list`). No existing pl-fli test file is white-box (test_fli_words.jl / test_fli_unify_cells.jl
/ test_write_cells.jl are swipl differentials through built-ins), so a NEW file test/core_lang/test_fli_cla_wb.jl is needed; check test/pkgtest_costs.tsv (a row per file) and
tools/mutants/*.py TARGETS conventions when adding it. Manifest rows: test/static_analysis_manifest.jl ~line 923 (`(LK.PL_cvt_i_uint, Tuple{LD, Int}, false),`) and ~2128 for control_t ones.

## Design per row (all UNCODED)

CODE (port, in this order, one commit per group):
1. cvt group, place after PL_cvt_i_uint (pl-fli.jl:572+), C 1233-1410. Each is a one-line wrapper, same style as PL_get_intptr:
   - PL_cvt_i_bool = PL_get_bool_ex (pl-error.jl:752); PL_cvt_i_int, PL_cvt_i_int32 = PL_get_integer_ex (C int == int32; pl-error.jl:784); PL_cvt_i_long = PL_get_long_ex (:801);
     PL_cvt_i_uint32 = PL_cvt_i_uint (pl-fli.jl:572); PL_cvt_i_size_t = `PL_get_size_ex(ld, t, UInt64)` (the C size_t method, pl-error.jl:843);
     PL_cvt_i_float = PL_get_float_ex (pl-fli.jl:1427); PL_cvt_i_single = `f = PL_get_float_ex(..); f === nothing ? nothing : Float32(f)`;
     PL_cvt_i_atom = PL_get_atom_ex (pl-error.jl:771); PL_cvt_i_address = PL_get_pointer_ex (:825);
     PL_cvt_o_int64(ld, c::Int, p) = unify_int64_ex(ld, p, c, true) (note C arg order c, p); PL_cvt_o_float = PL_unify_float; PL_cvt_o_single = PL_unify_float(ld, p, Float64(c::Float32));
     PL_cvt_o_atom = PL_unify_atom (pl-fli.jl:1338).
2. PL_get_head / PL_get_tail (C 2703/2720): copy PL_get_list (pl-fli.jl:743) with one slot each: `_slot_from_cell!(ld, h + 1, valPtr(w) + 1)` (head) and `valPtr(w) + 2` (tail), guarded by `_is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2`.
3. PL_get_atom_nchars (C 2054): on the atom record, as upstream: `k,w,_ = _deref_loc(ld, -(t+1))`; `k == DU_WORD && isAtomW(w)`; `a = atomValue(ld.atoms, w)`; `a.type.flags & PL_BLOB_TEXT != 0` -> return `(a.length, a.name)` else nothing.
   (DIVERGES: returns the pair or nothing instead of writing *len, *s; a.name is the live name vector.) NOT PL_get_atom_chars (not in the rows).
4. PL_same_compound (C 1436): `k1,w1,_ = _deref_loc(ld,-(t1+1))`; `k1 == DU_WORD && _is_gcompound(w1) && w1 == w2` (w2 likewise, k2 == DU_WORD).
5. PL_module_name(m::module_t{T})::T = m.atom (pl-incl.jl:1028; pl-fli.jl:1551 uses `.atom` for `m->name`).
6. PL_call (C 4825): `PL_call(gd, ld, t::term_t, m::Int) = callProlog(gd, ld, m, t, PL_Q_PASS_EXCEPTION, nothing)` (pl-pro.jl:39; module is an index, 0 = NULL). Place after PL_call_predicate (pl-fli.jl:~1580).
7. PL_foreign_context_predicate (C 4873): `PL_foreign_context_predicate(gd, h::control_t{T})`: `def = h.predicate::definition{T}`; `isCurrentProcedure(def.functor_name, def.arity, gd.modules[def.module_])` (pl-proc.jl:70,121); returns `Union{Nothing, Procedure{T}}`. Place after PL_foreign_context_address (pl-fli.jl:1485).
8. PL_utf8_strlen (C 1017): `PL_utf8_strlen(s::AbstractVector{UInt8}, len::Int) = utf8_strlen(s, 1, len)` (src/os/pl-utf8.jl:217, 1-based index, e = s+len).
9. _PL_cons_small_int (C 791): `w = consInt(v); valInt(w) == v ? w : 0` (check consInt's range behaviour in pl-incl.jl first; returns a word, UInt64(0) on failure).
10. PL_atom_index(ld, a::T)::Int = indexAtom(_atom_word!(ld, a)); PL_atom_from_index(ld, i::Int)::T = _atom_value(ld, fetchAtomArray(ld.atoms, i).atom) (pl-inline.jl:45; pl-incl.jl:427).
11. PL_new_atom_nchars (C 692): `PL_new_atom_nchars(ld, len, s::AbstractVector{UInt8})::T`: len == -1 means length(s) (the `(size_t)-1`); text = Latin-1: `str = String(Char.(view(s,1:len)))`; `a = _atom_from_text(T, str)` (pl-read.jl:2061, refuses NUL, as the neighbours); `_atom_word!(ld, a)` (registers it in the table = lookupAtom); return a.
   DIVERGES: `if !GD->initialised initAtoms()` not tested (the table of an existing ld is initialised at database construction, pl-setup.jl:613); NUL byte refused.
12. PL_new_blob (C 726): `w, _ = lookupBlob(ld.atoms, blob, len, type)` then, for a non-text type, `_blob_term!(ld.atoms, ld.atom_symbols, T, w)` (pl-inline.jl:~335); a PL_BLOB_TEXT type: refuse with NotPortedError as `_atom_from_text` does (pl-read.jl:2061) or route text_atom through `_atom_from_text`. Decide when coding.
13. _PL_get_xpce_reference (C 2778), _PL_put_xpce_reference_i/_a (C 3371/3390): FUNCTOR_at_sign1 is NOT a constant on the Julia side: build it as `lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :@)), 1)`. put_*: `p = _alloc_compound!(ld, fd, 1)` (pl-inline.jl:472); `ld.gstack[p+1] = consInt(i)` (assert valInt == i) or the atom word of `name`; `ld.slots[t+1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)` (see PL_cons_functor, pl-fli.jl:338). get: `_deref_loc` the term, require `@/1` compound, follow the argument (isTaggedInt -> (PL_INTEGER, valInt), isTextAtom -> (PL_ATOM, atom), else follow refs; else upstream `return -1` (a `bool` function: -1 converts to true with *ref unset: pin this quirk, return a distinct value e.g. `:error`/documented) ). The xpceref_t struct and PL_INTEGER/PL_ATOM constants: check SWI-Prolog.jl (PL_INTEGER may exist); return `(type, value)` or `nothing`.
14. PL_warningX (C 5897) = `warning(gd, ld, message::String)` (pl-init.jl:103) then false: `PL_warningX(gd, ld, message) = (warning(gd, ld, message); false)`. DIVERGES: text arrives formatted (as `warning`). `warning` already returns false.
15. PL_print_message (C 5918): the varargs wrapper of printMessagev, whose Julia port `printMessage(ld, severity::Symbol, msg::term_t)` (pl-error.jl:1083) is "both"; `PL_print_message(ld, severity::T, msg::term_t) = printMessage(ld, Symbol(sym_text(severity)), msg)`.

SKIPPED (exist by logic):
- bindConsVal (C 1457) = `_cell_link!` (src/pl-inline.jl:962; its `to < p` direction case never occurs for a cell freshly allocated at gTop, the only way PL_cons_* use it; the B_ARGVAR/H_VAR direction rule is `_cell_link_lower!`). Optionally add `# PORT: pl-fli.c bindConsVal as _cell_link!` marker there (docs only).
- _PL_get_arg (both C definitions, :2615 wrapper and :2626) = `_PL_get_arg` `# PORT: pl-fli.c _PL_get_arg_sz as _PL_get_arg` (pl-fli.jl:694). The wrapper's negative-index fatalError has no twin (Julia Int index >= 1 asserted by callers).

BLOCKED (missing piece):
- PL_cvt_set_encoding (C 1137): needs the process-global `sp_encoding` (C `static int`, initial REP_UTF8) and the constants REP_MB (0x00200000), REP_ISO_LATIN_1 (0): the kernel keeps no mutable module-level state; a `PL_global_data` field (struct + constructor change) with no reader (PL_cvt_encoding, PL_cvt_i_string etc. are not ported).
- PL_dispatch_hook (C 5666): needs `GD->foreign.dispatch_events` (no such field; PL_dispatch's header says the hook form belongs to the embedding step) and PL_dispatch_hook_t.
- cleanupInitialiseHooks (C 5566): needs the `initialise_head/tail` list that PL_initialise_hook (queued B, not ported) builds; nothing to free.
- _PL_unregister_keys (C 4525): body is only `PL_unregister_atom`, which has no Julia twin (no atom GC; pl-dbref.jl:166, pl-locale.jl:161).

## Tests (to write, UNRUN): test/core_lang/test_fli_cla_wb.jl
Expected values: swipl cannot be asked for FLI C calls; hand-written with a comment per row, EXCEPT where a Prolog-visible equivalent exists (cvt_i_* error terms = the error of the built-in using the same PL_get_*_ex: e.g. `succ/2`, `between/3` give type_error(integer, a); ask `swipl -g`).
Run: `tools/warm.sh file test/core_lang/test_fli_cla_wb.jl` on three term types (LOGICKERNEL_TERM=reference|alt|alt_interned, each by the warm slot); also `test/test_type_discipline.jl`, `tools/warm.sh check`.

## Status
- nothing coded, nothing committed except this note; nothing run; no divergence declared yet (11/12 would declare DIVERGES: no initAtoms, NUL refused, no PL_BLOB_TEXT).
- Next agent: code groups 1-15 above in that order, commit after each group, then the test file, then manifest rows.

## Coded (agent 2)
- Commit hook REFUSED the state-note commit (asserts an absence: lines 'not ported', wants workflows/absence_verified/<subject> markers in the workspace root, outside this lane): note stays STAGED with group 1.
- G1 cvt: src/pl-fli.jl after PL_cvt_i_uint (14 fns: PL_cvt_i_bool/int/int32/uint32/long/size_t/float/single/atom/address, PL_cvt_o_int64/float/single/atom), manifest rows after the PL_cvt_i_uint row (test/static_analysis_manifest.jl). UNRUN.
- G2 PL_get_head/PL_get_tail (src/pl-fli.jl after PL_get_list). G3 PL_get_atom_nchars + G4 PL_same_compound (after PL_get_nil). G5 PL_module_name (before PL_qualify). G6 PL_call (after PL_call_predicate). G7 PL_foreign_context_predicate(gd, h) (after PL_foreign_context_address). G8 PL_utf8_strlen, G9 _PL_cons_small_int, G10 PL_atom_index/PL_atom_from_index, G11 PL_new_atom_nchars, G12 PL_new_blob (all before the "halting" section, after lookupUCSAtom). G13 _PL_get_xpce_reference/_PL_put_xpce_reference_i/_a (+ `_functor_at_sign1`, and `const PL_INTEGER = 3` in src/SWI-Prolog.jl after PL_ATOM). G14 PL_warningX, G15 PL_print_message (before `ucs_atom`). Manifest rows added next to the neighbours for each. ALL STAGED, none committed (hook refuses, see above); UNRUN.
- Decisions: PL_new_blob refuses a PL_BLOB_TEXT type other than text_atom (NotPortedError; text_atom routes to PL_new_atom_nchars). _PL_get_xpce_reference returns `nothing` (false), `(PL_INTEGER, Int)`/`(PL_ATOM, sym)`, or `:error` (upstream's `return -1`, a bool true with *ref unset). _PL_put_xpce_reference_i uses the value-table word on a term type tagging no integer (as unify_int64_ex).
- No DIVERGES is TYPE/THREAD/MEMORY (D-1303 (3) sentence not needed): all are representation (return value instead of out pointer, formatted text, symbol instead of word) or the declared NUL refusal / no initAtoms.
- TESTS (agent 2, end): test/core_lang/test_fli_cla_wb.jl WRITTEN (new, untracked until `git add`), covers G1-G13; PL_warningX and PL_print_message are NOT tested there (need a booted print_message/2). Expected values hand-written from pl-fli.c / pl-error.c (swipl cannot be asked for FLI C calls). Risky expectations to check on the first run: `PL_get_atom_nchars` of a wide atom "€" expects length 4 (bytes); PL_call rows use atom/1, integer/1 built before the frame opens (callProlog's lTop assertion); `$memberchk`/3 as the `PL_foreign_context_predicate` procedure; `lk_name` of `PL_module_name(MODULE_system)` == :system.
- NOT DONE: (a) one row `core_lang/test_fli_cla_wb.jl <seconds>` in test/pkgtest_costs.tsv (sorted among core_lang/test_f*; the cap hook stopped the agent before the edit); (b) the commits: hook refused (absence-claim check on this note's 'not ported' lines, wants workflows/absence_verified/<subject> in the workspace root: fli1, pl_cvt_encoding, pl_cvt_i_string, pl_cvt_set_encoding, pl_global_data, pl_initialise_hook); everything is STAGED (state.md, src/pl-fli.jl, src/SWI-Prolog.jl, test/static_analysis_manifest.jl) plus the test file (git add it). (c) nothing run: warm.sh file x3 term types, test_type_discipline.jl, warm.sh check.

## RUN (agent 3, CLAFLI-RUN, 2026-12-08)
- Daemon started by this agent (lane slot): the first start did not precompile: `PL_atom_index`/`PL_atom_from_index` used the short form
  `f(..)::Ret where {T} = ...`, which leaves `T` unbound at top level (`UndefVarError T`; the repo's known trap, pl-prims.jl:1441 note). FIXED: long form.
- `warm.sh send` of JuliaFormatter on the 4 changed .jl files: pl-fli.jl and the new test file reformatted (2 files).
- `warm.sh check` #1 (863 s): FAIL on (a) docs/architecture.md + docs/port_inventory.md drift -> `warm.sh inventory` rewrote both; (b) TERM SCOPES: the test file's
  `ALL THREE (...)` header line must be `ALL — <why>: src/...` -> FIXED header; (c) Pkg.test-way run of the test file: 300 pass, 2 errors, both
  `_cf_int(ld, typemax(Int32))`: the helper takes an Int64, `typemax(Int32)` is an Int32 -> FIXED the test call (`Int(typemax(Int32))`; same value, no weakening);
  (d) manifest: `_functor_at_sign1` had no row -> FIXED row added. The `Failed to format` warnings of evidence/F2/push_template.jl, evidence/F1B/sf_template.jl are old and not ours.
- `warm.sh file test/core_lang/test_fli_cla_wb.jl` (after the fixes): exit 0, 912 pass / 912 (reference 304 in 4.7 s, alt 304, alt_interned 304; the two later types
  included first-time compiles: 12m43s total); no SKIP/broken/Warning line in the log.
- swipl re-verification (swipl 10.1.20, local; the target is af9e2e7e): `set_stream(user_output, tty(foo))` -> type_error(bool,foo); `succ(a,_)`, `atom_length(abc,a)` -> type_error(integer,a);
  `halt(2147483648)`, `halt(-2147483649)`, `halt(4294967296)` -> representation_error(int); `length(L,-1)` -> domain_error(not_less_than_zero,-1); `sleep(a)` -> type_error(float,a);
  `current_op(P,T,1)`, `nb_setval(f(x),a)` -> type_error(atom, X). All agree with the rows. NOT askable from swipl (a C-level FLI call, no Prolog-visible twin): PL_get_head/tail,
  PL_get_atom_nchars, PL_same_compound(only `same_term/2` is near), PL_module_name, PL_call, PL_foreign_context_predicate, PL_utf8_strlen, _PL_cons_small_int, PL_atom_index/from_index,
  PL_new_atom_nchars, PL_new_blob, the xpce refs, PL_cvt_i_address, PL_cvt_o_*: hand-written from pl-fli.c (a comment per row).
- `home/` built (`build_home` through `warm.sh send`; the first runs of test_fli_words / test_fli_unify_cells / test_type_discipline died with `home/boot/init.pl is missing`: 15 min lost).
  Then, `warm.sh file`: test_fli_words.jl exit 0, 132/132 (3 term types); test_fli_unify_cells.jl exit 0, 69/69 (3 types); test/test_type_discipline.jl exit 0, 45/45. No SKIP/broken/Warning lines.
  Choice of these two existing files: the only existing pl-fli.jl tests (test_fli_words = the FLI getters/type tests, test_fli_unify_cells = the unify writers); the diff only ADDS functions (+ the `PL_INTEGER` const), so no existing code path changed.
- `warm.sh check` #2 (after the fixes + inventory): PASS in 368 s (Blue, port_check clean 438 files, manifest, term scopes valid 15 ALL, meta, inert, source greps). Its Pkg.test-way stage
  left the new test file "over budget (estimate 2292 s: the file has no test/pkgtest_costs.tsv row, which is never hand-edited)": run myself:
  `tools/pkgtest_way.sh test/core_lang/test_fli_cla_wb.jl` exit 0, peak 435 MiB, "passed the way Pkg.test runs it".
- NOT done: the pkgtest_costs.tsv row (written only by tools/pkgtest_costs.py from CI's unit-costs notices); PL_warningX and PL_print_message have manifest rows but no test row (need a booted print_message/2).

## Status at the end of CLAFLI-RUN (agent 3)
- Fix commit d8ad1c0eb on wip/cla-fli (parent 19e7b3f30, origin/main 6ef67204). This state note is the LAST commit; the gate-light marker (lk_gate_evidence.sh) covers the tree after it.
- Green: check, test_fli_cla_wb x3 types (912), test_fli_words x3 (132), test_fli_unify_cells x3 (69), test_type_discipline (45), Pkg.test-way of the new file.
- Not run (D-0220): static analysis (JET/Aqua/AllocCheck), bench, mutants (no TARGETS list written: new file test/core_lang/test_fli_cla_wb.jl is the one test of these functions). Not pushed.
- Rows that cannot pass: none failing. Untested rows: PL_warningX, PL_print_message (manifest rows only). Blocked rows (unchanged): PL_cvt_set_encoding, PL_dispatch_hook, cleanupInitialiseHooks, _PL_unregister_keys.
