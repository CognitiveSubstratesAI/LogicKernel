# GAPA handoff (lane clone ~/code/lk-lane-gapa, branch wip/gap-a, base main 0e318890)

Step: port pl-alloc.c `globalBlob`, `malloc_property`, `set_malloc` (pin 18168e629eab). Edit-only; NOTHING was run (no suite, no warm.sh, no plan).

## Done
- Commit cbcd3f6c1: src/pl-alloc.jl. `globalBlob(ld, len, tag)` (real work: header, lw data words, zeroed pad word, header; `ensureGlobalSpace` with
  flags 0 then `allocGlobalCells!`; returns the first cell's position or 0). `pl_malloc_property1_va` and `pl_set_malloc1_va` take the tcmalloc weak
  symbols as a last positional argument (`getnum`, `setnum`, defaults `MallocExtension_GetNumericProperty` -> nothing and
  `MallocExtension_SetNumericProperty` -> false: the unresolved weak symbol). `tcmalloc_properties` tuple. Not in `PL_predicates_from_alloc` (upstream
  registers them in initTCMalloc only when tcmalloc answers; DIVERGES note added to the table's comment).
- Uncommitted in the tree (the cap hook stopped the agent before it could commit; stage and commit them first):
  test/test_gapa.jl (new; testsets globalBlob x2, malloc_property x4, set_malloc), test/static_analysis_manifest.jl (3 rows after the READ1 rows),
  test/pkgtest_costs.tsv and test/unit_costs.tsv (rows `test_gapa.jl`).
- evidence/GAPA/GAPA.py.draft: the full mutant list (25 rows, one equivalent: GAPA-G9). NOT yet at tools/mutants/GAPA.py.

## Left (next agent)
1. `git add` + `git commit` the uncommitted files above (TEST: prefix), then copy evidence/GAPA/GAPA.py.draft to tools/mutants/GAPA.py (drop the DRAFT
   header lines), commit, run `python3 -I tools/mutate_ci.py plan tools/mutants/GAPA.py`.
2. Parse check: `Meta.parseall` (NOT `Meta.parse`, which parses one expression) per changed file; done and ok for src/pl-alloc.jl and test/test_gapa.jl.
3. Gate order (dispatcher): fmt, check, test/test_gapa.jl on all three term types (it includes term_under_test.jl), test_type_discipline.jl, Pkg.test-way run
   `tools/pkgtest_way.sh test/test_gapa.jl`, push mutants/GAPA then gate/gapa at the same SHA.
4. Unknowns to watch in CI (nothing was run): the overflow row of "globalBlob: no room..." runs `outOfStack!` on a bare `PL_local_data` (no query: `push_overflow_context`
   with environment_frame 0); `_ga_formal` reads `error(Formal, _)` through `PL_exception(ld, 0)`; enumeration rows rewind a foreign frame opened after the prop's
   term ref; Blue formatting of src/pl-alloc.jl and the test file was done by hand (margin 92), `tools/warm.sh fmt` may still reformat.
5. Not covered by a row: `PL_exception(ld, 0) != 0 && return FFALSE` and the `PL_rewind_foreign_frame` in the enumeration loop (no fake source can make the
   unify fail after a binding or raise): record as unreached when the battery reports.

## Report items
- One malloc_property case (a first call with an argument that is neither name/1 nor a variable) is entered in the private upstream register; the port fails there.
- globalBlob has no Julia-side caller (ruling D1: strings, floats and big numbers are value cells, no inline indirects), so the port is complete but unused;
  malloc_property/set_malloc have no swipl differential without tcmalloc (expected values are the C text's, with a fake property source).
- Daemon status: this agent started none and holds none; lanes.conf untouched.
