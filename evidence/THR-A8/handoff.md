# THR-A8 handoff (edit-only, NOTHING RUN)
Worktree ~/code/lk-lane-thra3, branch wip/thra3. Continues THR-A7 (tests and mutants owed there).

## Commits
- d62113f90 test/core_lang/test_thr_a7_class_a_swipl.jl (7 testsets: put/get/valid choice, in_clause_jump, choice_type_atom, errors, keys, space/trace_if_space/set_max_len, OS thread name).
- 26c84e536 tools/mutants/THR-A7.py (65 mutants, 4 declared equivalents M6 M7 M59 M60) + test/pkgtest_costs.tsv line (2.0, as THR-A3's).
- (this commit) the JET review fixes, if any, and this handoff.

## swipl answers used (swipl 10.1.20 queried, scripts in the agent scratchpad t8/q.pl, q2.pl)
Choice is checked BEFORE the key: (a,foo,_) / (a,1,_) = type_error(choice,a); (99999999,foo,_) = existence_error; (_,_,_) = instantiation_error;
on a real choice: foo -> domain_error(key,foo), 1 / f(x) / "type" -> type_error(atom,..), var -> instantiation_error; type of a repeat redo = foreign;
`clause` key on a non-clause choice = a C assert (swipl stops), pinned as AssertionError. pc on a catch choice fails.

## UNVERIFIED (nothing run)
- The hand-built stack: `_hand(T)` (test file) assumes a bare `PL_global_data{T}()` has between/3 in module system with codes of length 5 (as test_between_swipl.jl), `compileClause` 6-arg form, `ld.GD = gd`, pools preallocated for frames/choices.
- `_formal` yields "<other>" for GND children (integers, floats, compounds): rows assume that.
- trace_if_space: only the debug+trace-already-on form is tested (no printMessage on a bare gd); the from-off switch-on is NOT tested.
- `have_space_for_debugging` boundary rows: `ld.gTop += 7` makes the global stack non-empty so M51 is killable; the trail term has no row (GAP).
- `set_os_thread_name` rows read /proc/thread-self/comm on the main task's thread; restored in `finally`.
- Declared equivalents M59/M60 (the C library reads to the first NUL) and M6/M7 (_choice_at range guards: no choice at lTop or negative base).

## JET review by reading (item 4), result
- `(:jump, :clause, ...)[Int(c.type)+1]`: a homogeneous Tuple{Symbol x5} indexed by an Int infers Symbol; no JET report expected (a bounds error is not reported).
- `PL_get_atom_ex` returns Union{Nothing,T}; the `a === nothing && return false` narrows; `kk` is Union{Nothing,UInt64} and `==` against UInt64 is fine.
- Field names checked in src: ld.nframes, ld.stacks_limit, ld.debugstatus_tracing/_skiplevel, clause_ref.clause, choice.value_clause.cref, choice.value_pc, definition.codes/.flags.
- `control_t{T}` is `const control_t{T} = foreign_context{T}` (src/pl-incl.jl:2127): identical to the `foreign_context{T}` of the comprehension; the A5 rows use control_t, same type.
- `PL_error(ld, id, a, t)` has an inferred Bool return; `prolog_choice_attribute` is declared ::Bool.
- ccall count of pl-thread.jl is 5 by grep -c "ccall(".

## Gate commands (to run when the slot is free)
tools/warm.sh fmt; tools/warm.sh check; warm.sh file test/core_lang/test_thr_a7_class_a_swipl.jl on all three term types; test/test_type_discipline.jl; tools/pkgtest_way.sh test/core_lang/test_thr_a7_class_a_swipl.jl; push mutants/THR-A7 at the WIP SHA; branch-gate; term-scan grep (the test comment was reworded: it matched on "ab-ort"); push gate/ and mutants/ at the same SHA.
