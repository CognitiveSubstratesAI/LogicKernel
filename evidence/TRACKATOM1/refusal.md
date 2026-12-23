# TRACKATOM1: pl-atom.c `track_atom` (:1108) -- decision (b), refused: compiled out of the pinned default build

Edit-only, NOTHING RUN. Pin 18168e629eab (swipl 10.1.20). Read from `git show 18168e629eab:<file>` of ~/dev-zone/swipl-devel.

## The upstream #ifdef (quoted)
- src/pl-atom.c:1058-1061 `#ifdef O_ATOMGC` / `#ifdef O_DEBUG_ATOMGC` / `static char *t_tracking;` -- the guard opens here and
  closes at src/pl-atom.c:1132 `#endif /*O_DEBUG_ATOMGC*/`. Inside it: `tracking()` (:1064), `_PL_debug_register_atom` (:1071),
  `_PL_debug_unregister_atom` (:1090) and `PRED_IMPL("track_atom", 2, track_atom, 0)` (:1108-1131).
- src/pl-atom.c:2939-2941 `#ifdef O_DEBUG_ATOMGC` / `PRED_DEF("$track_atom", 2, track_atom, 0)` / `#endif` -- the registration
  in `BeginPredDefs(atom)` is under the same guard.
- Where the macro is defined: only cmake/BuildType.cmake:135 (`set(CMAKE_C_FLAGS_DEBUG "-DO_DEBUG -DO_DEBUG_ATOMGC -O0 ...")`)
  and :195/:198 (MSVC `/DO_DEBUG_ATOMGC` for `_DEBUG` builds). No definition in src/pl-incl.h, src/config.h.cmake,
  CMakeLists.txt or src/CMakeLists.txt (all searched at the pin; src/pl-incl.h:1454 and src/SWI-Prolog.h:531 only TEST it).
- Default build type: cmake/BuildType.cmake:2-6 (`if(NOT default_build_type)` block) `default_build_type` is "Release", "RelWithDebInfo" when a `.git` exists;
  neither carries `-DO_DEBUG_ATOMGC` (:137-140 `CMAKE_C_FLAGS_RELWITHDEBINFO`, `_RELEASE` are `CC_OPTFLAGS`/`CC_DBGFLAGS`).
  The oracle build is `-DCMAKE_BUILD_TYPE=Release` (tools/build_oracle.sh:50).
  So O_DEBUG_ATOMGC is defined only by an explicit `-DCMAKE_BUILD_TYPE=Debug`.

## Observable effect when compiled in, and why it cannot be ported as a checked effect
`$track_atom(+Text, +Stream)` stores `t_tracking` (a C string) and `atomLogFd` (the IOSTREAM), then every PL_register_atom /
PL_unregister_atom (macros to `_PL_debug_*`, src/pl-incl.h:1454-1460, src/SWI-Prolog.h:531-538), lookupBlob (:956, :1026),
the atom-GC mark (:1165), invalidate (:1245), delete (:1310) and the unregistering paths (:1694, :1702) `Sfprintf` a line to
that stream when `tracking(a)` holds. The output is observable only through those hooks, which means:
1. the feature needs a hook at every one of those 9 call sites in the atom table; the kernel's atom table has no
   per-reference registration trace points (PL_register_atom / PL_unregister_atom are plain functions here, no `__FILE__`,
   `__LINE__`, `__PRETTY_FUNCTION__` caller data: the C macro passes the CALLER's file, line and function, which a Julia call cannot supply);
2. the line text names `file:line: func()` of the C caller (:1083, :1101), which has no Julia value;
3. the pinned reference swipl (Release) has neither the predicate nor the output, so no differential test can be written:
   probe evidence/SMALLGAP5/probe_track_atom.out (swipl 10.1.20: current=no, defined=no,
   call -> existence_error(procedure,'$track_atom'/2)) is the only oracle, and it is "the predicate does not exist".
Porting it would add a predicate the pinned default build does not have, i.e. a divergence from the reference.

## Refusal (name, guard)
`track_atom` (src/pl-atom.c:1108, `$track_atom/2`, with `tracking` :1064, `_PL_debug_register_atom` :1071,
`_PL_debug_unregister_atom` :1090, `t_tracking` :1061, `atomLogFd` :213): REFUSED -- compiled out of the default Release and
RelWithDebInfo builds (guard src/pl-atom.c:1060 ... :1132 and :2939-2941; defined only at cmake/BuildType.cmake:135/:195/:198 for Debug).
The kernel registers no `$track_atom/2` (src/pl-fli.jl:2283-2285 DIVERGES comment, table `PL_predicates_from_atom`); this is the
same state as the pinned release swipl, and test/core_lang/test_smallgap5.jl:113-134 pins exactly that answer. No new code.

## Rows touched (evidence only)
- evidence/SMALLGAP5/handoff.md:28 (row text now cites the #ifdef lines and this file).
- evidence/SMALLGAP5/probe_track_atom.pl header comment.
- Not touched (channel / dispatcher's): GAPS14/real_gaps14.tsv:3, REALGAP1/handoff.md:22, :28, REALGAP1/check_handoff.md:38 -- the
  dispatcher may set the class to "refused, O_DEBUG_ATOMGC" with this file as the row.
- The src/pl-fli.jl:2283-2285 comment and test_smallgap5.jl are NOT touched: both already say "debug build only"; editing
  them needs the full per-file gate for a comment.
