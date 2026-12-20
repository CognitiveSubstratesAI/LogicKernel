# KILL2 handoff (worktree ~/code/lk-lane-kill2, branch wip/kill-s04e, base 5c510e521)

Edit-only: nothing was run (no daemon, no julia, no warm.sh). Every expected value is derived from the C control flow and the Julia source read
in this step; each row is UNRUN. No src/ edit, no TARGETS edit: all three files are already in the targets of their mutant lists
(THR-T8 lists test_thr_t8_class_a_swipl.jl, QLF2A lists test_qlf2_classa.jl, QLFB9 lists test_qlfb9_load.jl).

## Commits

| SHA | File | Rows |
|---|---|---|
| cfb584b89 | test/core_lang/test_thr_t8_class_a_swipl.jl | r09 (T8-M6) |
| ffbf0a208 | test/core_lang/test_qlf2_classa.jl | two rows in the hashStreamContent testset (QLF2A-H5) |
| 8ca2edd7c | test/core_lang/test_qlfb9_load.jl | four testsets (QLFB9-L10, L11, Q6, Q7), helpers `_kill2_save`, `_kill2_put_include`, `_kill2_included`, the comment at the old line 81 |

Not written (as briefed): T10-M2 and QLFB9-C6 (the audit rules them).

## Per row: why it fails on the mutant and passes on the original

### T8-M6 (r09, `if info.detached` -> `if false`)
Direct `set_thread_completion(gd, ld, info, false, ex)` with `info.detached = true` for the balls `oops` and `unwind(thread_exit(done(1)))`.
Original: the `detached` branch sets `return_value = nothing`, `status = EXCEPTION` for both (pl-thread.c:2147-2174; src/pl-thread.jl:5594). Mutant: the
else branch records the ball, so the first iteration has `return_value !== nothing` (fails `=== nothing`); for the second, `classify_exception`
(src/pl-fli.jl:601, the `unwind(thread_exit(_))` branch) gives EXITED, or at least a recorded value: both fail. A last block on a NON-detached record with
`oops` expects `return_value !== nothing`, so the row cannot pass for both sides of the `if`.
Source checks: `PL_thread_info` is a mutable struct (src/pl-incl.jl:4088); `alloc_thread` makes `detached = false`; `_put!` of an `_R` ball is the file's own helper.

### QLF2A-H5 (read size 4096 -> 4095), two rows with `SIO_FEOF2ERR` set by hand
Traced against `Sfread` (src/os/pl-stream.jl:1438) and `S__fillbuf` (508-560) on a `Sopen_string` stream (`Sread_string` answers 0 at the end):
- 4095 bytes, original 4096 per read: the first read copies 4095, then `S__fillbuf` sets SIO_FEOF and returns -1 (a short read); the next `Sfread` calls
  `S__fillbuf` with SIO_FEOF and SIO_FEOF2ERR set: `Sseterr(SIO_FEOF2|SIO_FERR)`, `Sferror != 0`: answer 0. Mutant (4095 per read): the first read is exact
  (returns at `chars <= avail`, no `S__fillbuf`), the next read reaches the end for the first time: SIO_FEOF only, `Sferror == 0`: the hash. The row expects 0 and
  SIO_FERR set: fails on the mutant.
- 4096 bytes, original: the first read is exact, the next reaches the end once: the hash, no SIO_FERR. Mutant: reads of 4095, then 1 (reaches the end), then one past it:
  SIO_FERR, answer 0. The row expects the hash (`h4096`, taken from the same bytes on a stream without the flag) and no SIO_FERR: fails on the mutant.
- `h4095 != 0 && h4096 != 0 && h4095 != h4096` keeps both sides non-empty and different.

### QLFB9-L10 (`absloadname === nothing && return false` -> `return true`)
CORRECTION to evidence/EQUIV1/arguments.md: its row used 5000 bytes and asserted a pending exception. `AbsoluteFile` (src/os/pl-os.jl:757) first calls
`PrologPath(spec)` (pl-os.jl:196), which answers `nothing` SILENTLY for a name of PATH_MAX (4096) bytes or more, so no exception is pending for 5000. The
`representation_error(max_path_length)` is raised only for a name that passes `PrologPath` and does not fit after the working directory
(`ncodeunits(cwd) + len + 1 >= PATH_MAX`); the cwd ends with `/`, so 4095 bytes always takes that branch. The testset therefore runs both: 4095 (false, exception
pending) and 5000 (false, the exception not asserted, cleared anyway). Original: `qlfLoad` answers false before `qlfIsCompatible`; mutant: true, so `=== false` fails.
Further checks on the original: `ref[] === nothing`, `st.XR` and `st.load_state` still `nothing`, `ld.modules_source` as it was (nothing was read).

### QLFB9-L11 (`qlfLoadIncludes(ld, state, false)` -> `true`)
The `included` check of the three QLFB9 files is repeated: a plain `grep -c included` over test_qlfb9_load.jl (at the parent of 8ca2edd7c), test_qlfb_save2.jl and test_qlf_swipl.jl
gives 0 for each, so no existing row reads `$included`.
The row writes one `L` entry by hand (`_kill2_put_include`: `L`, name, hash, owner, pn, int32 line, double time: the order `loadInclude` reads for `saved_version >= 70`,
src/pl-qlf.jl:2320-2352) between `qlfOpen` and `qlfStartModule` (which writes the `Q` that ends `qlfLoadIncludes`, pl-qlf.jl:2360-2381). Original: skip = false, `loadInclude`
asserts `system:'$included'(pn, 11, fn, 2.5)` (`assert_term!` with a `sourceloc`); mutant: the entry is read and dropped. Expected: `length(after) == length(before) + 1`
and one answer holding `kl2inc.pl`, `/kl2/pn.pl`, `11`, `2.5`. The count is a delta because a booted database may already hold `$included/4` facts from its boot files
(not measured). The module part is the `F` form (a source file) on purpose: the `-` form is exercised only by Q7.

### QLFB9-Q6 (`ld.modules_source = oldsrc` removed from the `finally` of `pl_qlf_load2_va`)
`$qlf_load(other9:Stream, M)`, the term built with `PL_unify_functor` (`:`/2), `_PL_get_arg`, `PL_unify_atom`, `unify_stream_ref` (the idiom of `loadInclude`). `PL_strip_module`
gives `m = other9`; `ld.modules_source = m`; `loadPart` saves `om = ld.modules_source` (= other9) on entry and restores it at `X` (src/pl-qlf.jl:3204, 3263). So after a successful load
the only code that puts `user` back is the `finally` line. Original: `ld.modules_source == user.index`; mutant: `other9.index` (asserted `!=` first). The answer atom `qm9` is checked
too, so a load that did not run cannot pass.

### QLFB9-Q7 (`Ref(gd.modules[m])` -> `Ref(nothing)`)
A module with no source file (`m.file == 0`) is saved with `-` (qlfStartModule, src/pl-qlf.jl:4648-4654). In `loadPart` the `-` branch (3214-3215) never sets `module_ref` (only the
`F` branch, 3235); the C likewise (pl-qlf.c:2049-2053 against 2082). So `$qlf_load/2` answers the INITIAL value: the module the stream was resolved in. Original: the atom `user`;
mutant: `lm === nothing` gives the integer 0 and `PL_get_atom` answers `nothing`: the row fails. `kl2q7` (the module the part defines) is NOT the answer: upstream's own behaviour, pinned.
The old comment in `_q9_save_module` ("leaves *module NULL") now says what the C does.

## Commands for the dispatcher
1. `tools/warm.sh fmt`, then `tools/warm.sh check`.
2. Each touched file on all three term types (`warm.sh file <f>`, no impl): test/core_lang/test_thr_t8_class_a_swipl.jl, test/core_lang/test_qlf2_classa.jl, test/core_lang/test_qlfb9_load.jl.
3. `tools/pkgtest_way.sh <file>`, ONE at a time, for each of the three files (D-0222).
4. test/test_type_discipline.jl (new helpers `_kill2_save`, `_kill2_put_include`, `_kill2_included` take `_RDB` / `wic_state{_R}` like their neighbours, no `LD` argument without `::Type{T}`; no manifest row expected).
5. The mutants T8-M6, QLF2A-H5, QLFB9-L10, L11, Q6, Q7, one at a time, each against the file of its row. The ids in QLFB9.py still read "(equivalent)" for L10, L11, Q6, Q7 and C6's text
   names a kill that does not exist: the dispatcher edits those list texts, not this step.

## First-run risks (nothing ran)
- L11: whether the booted database holds `system:'$included'/4` (dynamic, boot/init.pl:2060-2062); if it is undefined the helper drops the `exception(...)` answer, so the delta still works.
  Whether `canonicalisePath` leaves `/kl2/pn.pl` and the temp path as written (only substrings are checked). Whether the content hash of the existing temp file reads (`fileContentHash`, "rbr").
- Q7: the `loadPart` tail with `state.currentSource === nothing` (the `-` form) runs `runInitialization(gd, ld, nothing)` (answers false, src/pl-qlf.jl:3671-3676) and skips `endConsult`: read, not run.
  If the `-` form fails on the ORIGINAL, that is a finding about `loadPart`, not about the mutant. The same applies to an empty part (no clause, no export).
- Q6: `PL_unify_functor` on a fresh reference with the `:` symbol (`_q9_atom(":")`), `LK._PL_get_arg(ld, 1, ...)` (1-based, as `loadInclude` calls it) and `unify_stream_ref` on an argument cell of a compound: read, not run.
- L10: the 4095-byte branch relies on `PL_cwd` answering a directory and on `PL_error(ld, ERR_REPRESENTATION, ...)` leaving an exception on this `ld`.
- T8 r09: `PL_new_term_refs(ld, 1)` followed by `_put!` of an `_R` ball, as the file's `_call` does; `holdsLock` after the call.
- QLF2A: the string stream has `position === nothing` (if it had one, `Sfread` reads byte by byte through `Sgetc`; the flag sequence at the end of the data is the same, so are the answers).
- Daemon: none held by this step. lanes.conf, agent.md and STATUS.md are untouched.
