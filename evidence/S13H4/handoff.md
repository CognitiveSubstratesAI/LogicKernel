# S13H4 handoff (wip/s13j in /home/shivaji1012/code/lk-lane-kill3, base gate/s13i; tip after this file)

NO RUN HAPPENED (edit-only: no Julia, no daemon, nothing pushed). Everything below is read from the C (pin 18168e629eab) and the sources, UNRUN.

## Item 1 test_comp4_break c01 (and ~55 later rows): cf25f0b6e, a TEST edit, the engine matches the C
- pl-comp.c:2022-2027 at the pin: `ci->head_unify = (flags&SSU_CHOICE_CLAUSE) || (!(flags&SSU_COMMIT_CLAUSE) && isoff(def, P_DYNAMIC) && truePrologFlag(PLFLAG_OPTIMISE_UNIFY))`.
  `optimise_unify` defaults true (pl-prologflag.c:2566; ours src/os/pl-prologflag.jl:2234). Our src/pl-comp.jl:3635 is the same condition line by line,
  and analyseVariables2 / compileBodyUnify (`isUnifiedArg`, the move to the head) match pl-comp.c:1080-1084, 4224-4300.
- The swipl layout in evidence/COMP4/probe_layout.out (I_ENTER, B_UNIFY_VAR, H_FUNCTOR .. B_UNIFY_EXIT) comes from evidence/COMP4/program.pl, which declares
  `:- dynamic ca/1, cu/1, cf/1`. For a P_DYNAMIC definition head_unify is false: the unification stays in the body. The test's `_clause` compiled for a FRESH
  static predicate, where the C moves `X = f(Y)` into the head (ours: H_FUNCTOR, H_FIRSTVAR, H_POP, I_ENTER): the same as upstream would do. So the test's
  set-up did not match the probe; `_clause` now sets `proc.definition.flags |= LK.P_DYNAMIC` before compileClause. Not a different reading of a result.
- To check in the run: c01 `_cu` layout, `length(_cu.codes) == 20`, and the later rows (c02..c07) that take offsets from `_cu`.

## Item 2 test_lint_globals: 5b7731158
CI (run 50718304969, job 156504458487, grep `lint: `) reported eight bindings: four real ones plus the four `#N#val` temporaries their docstrings leave (a documented MUTABLE
constant leaves one that the lint flags and no allowlist entry can name: tools/lint_globals.jl:77-83).
- `_ZIPPER_REFS` (src/pl-zip.jl): OURS, not upstream. Now `gd.zip_serial::Int` (new LAST field of PL_global_data, src/pl-global.jl; positional arg `0` last in
  src/pl-setup.jl); the 3-argument `unify_zipper` numbers an unnumbered zipper from it and passes an empty registry to the 5-argument form (which then finds a number set).
  Caveat: serials now count per database, from 1.
- `close_hooks`, `Slinesize` (src/os/pl-stream.jl): pl-stream.c's own process-globals (`static close_hook *close_hooks`, `int Slinesize`, pl-stream.c:133, 4596); `Sclosehook` and `Sgets` take no
  database or local data, so allowlisted in LINT_ALLOWLIST with that reason. The two tests that touch them restore them (test_stream2d_functions.jl, test_stream2_functions.jl).
- `_ld_encoding` (src/os/pl-ctype-pred.jl): allowlisted, the weakest entry: the cell holds `init_locale()`'s answer from the PROCESS locale (setlocale). The faithful fix is a
  `PL_local_data` field and `initEncoding(ld)`; that needs test_ctype1_swipl.jl c03 and the static-analysis manifest rows of initEncoding/initCharTypes edited with it; the entry's text says so.
- The three docstrings on these constants became line comments (else their `#N#val` temporaries are still reported).
- The next run must show: `lint_globals(LogicKernel)` empty, no stale-allowlist entry; test_gd_template and test_zipb_blob still green (a new gd field).

## Item 3 test_zero_exports bagof 11034 vs pin 11031: NOT FOUND
Read: the pin comment (test_zero_exports.jl:409-415: C_FASTCOND's three writes per bagof call are tagged words, no box). Current C_IFTHENELSE/C_IFTHEN/C_FASTCOND (src/pl-wam.jl:7203-7228)
still write `ld.slots[...] = consInt(...)` with `slots::Vector{word}` (pl-global.jl:1063), so those writes do not box. 40d2ac736 added to C_FASTCOND only
`!truePrologFlag(ld, PLFLAG_VMI_BUILTIN) && @goto C_IFTHENELSE` (truePrologFlag, src/os/pl-prologflag.jl:219, one mask test, no allocation by reading). 305c26bae's test diff is one line
(`updateAlerted(ld)`). findall is unchanged at 8887, so the 3 extra are in a path bagof runs and findall does not: the same code is run three times per call as the pin comment counts.
Next step needs a measurement on the daemon (Profile.Allocs on `botop` by innermost src frame, as MOD4's evidence/MOD4/alloc_prof*.txt), compared with the pin's top-N. Candidates left unread:
the other hunks of 40d2ac736 (B_EQ_VV/B_NEQ_VV/B_EQ_VC: `ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)` in the new branches could make `ARGP` or `ph` a boxed local), and
VMIPLAN1 pieces after MOD4 (git log 4314083e6..HEAD -- src/pl-wam.jl).

## Item 4 test_file2_class_a `$cgc_params/6`: NOT STARTED (context). The daemon probe in S13H3's handoff stands.

Check list before any push: `tools/warm.sh fmt`, `check`, `warm.sh file` on test_comp4_break_swipl, test_lint_globals (all three term types), test_zipb_blob, test_gd_template,
test_ctype1_swipl, test_stream2d_functions, test/test_type_discipline.jl, then `tools/pkgtest_way.sh <file>` per edited file.
