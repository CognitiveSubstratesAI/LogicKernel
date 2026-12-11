# THR-A14: review of THR-A11 finished (edit-only, nothing run); next pl-thread.c piece designed, not coded

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched.

## Commits (over c5c1c8434)
- 640945b88 FIXED: THR-A11 review. (The commit hook refuses a commit while any tracked change is unstaged, so the src, test
  and mutant groups are ONE commit.)
  - src/pl-read.jl: `tryparse(...; base=base)`; PL_put_term_from_chars chooses the encoding with
    `enc = (flags & (REP_UTF8 | REP_MB)) != 0 ? ENC_UTF8 : ENC_ISO_LATIN_1` then `stream.encoding = enc`; checkASCII's
    trailing comment moved above its `PL_put_atom` line. Same behaviour.
  - test/core_lang/test_thr_a11_swipl.jl: every code line was brought to <= 92 characters (counted in characters, not
    bytes, with python): long `@test a && b && c` split into two `@test`s with the same assertions, trailing comments
    moved or shortened, 3 testset titles and 2 docstrings shortened, a 16-group binary literal built as
    `"0b1" * "_1111" ^ 16`, `scan_decimal_mpz`'s helper kwarg `zero` renamed `zero_code` (it shadowed Base.zero).
  - tools/mutants/THR-A11.py: M16 and M48-M50 re-fitted to the new text.
- cd9473a2a FIXED: THR-A11 mutants: M47 and M56 dropped as equivalent (THR-A12's TO DO b); header NOT LISTED names them.
  Count with python3 -I (scratchpad count.py: exec the file, str.count per old in its file): 60 mutants, 0 not exactly once.

## THR-A13's items 1-7: results
1. base=base: done. 2. 96-column ternary: done; no other code line of the A11 hunks of src/pl-read.jl is over 92
   (remaining long lines are one-line docstrings and comments, which fmt does not wrap; also src/SWI-Prolog.jl).
3. Grepped: REP_ISO_LATIN_1, REP_MB, REP_UTF8, CVT_EXCEPTION (UInt32 0x00001000), NUM_IOVERFLOW/NUM_ERROR/NUM_OK
   (strnumstat enum, pl-incl.jl), digit_chars, ENC_UTF8/ENC_ISO_LATIN_1 (pl-stream.jl), ld.read_source
   (pl-global.jl:944, a field) each exist once. `set_standard_stream!(ld, which::Int, io)`, `SNO_USER_ERROR`,
   `number()`, `PL_chars_t(text, length, encoding, canonical)` and Sopen_text (which opens the byte vector, length by bytes)
   match their uses. Nothing for the dispatcher to change: wip/next1 and wip/port-q5 define REP_ISO_LATIN_1 / REP_MB with
   the same values (a same-value constant on merge).
4. Test helpers: arities and expected values read against the code and re-derived: all hex/binary/octal/decimal literals
   (2^72-1, 36^16-1, 2^67-1, 8^25-1, 2^65-1, the 16-group binary), every `nx` (next index) by counting the groups, the
   scan_decimal / scan_number / mpz_from_digits rows. swipl (~/.local/bin/swipl) re-queried for the error ids: foo(X, ->
   end_of_clause; foo bar, 12abc, 1x2 -> operator_expected; `- 12` reads as -(12). Term-type line present (ALL), `_P` from
   lk_term_type, term builders through lk_sym/lk_gnd, the A9 file has the same global-`_P` shape.
5. Manifest: all 15 rows match a method (checkASCII (ld, AbstractVector{UInt8}, String), PL_put_term_from_chars
   (ld, term_t=Int, UInt32, Int, AbstractVector{UInt8}), PL_chars_to_term, PL_wchars_to_term, PL_is_*/PL_to* (Int), mpz_from_digits
   (Vector{UInt8}, Int, Bool, number), scan_decimal_mpz (b, s, zero, negative, n, grouped), scan_number_mpz (bf, q, negative,
   base, n)); each once in the file.
6. Mutants: done (above).
7. Multi-line / one-line `)::R where {T} =` forms: a regex over ALL of src/ finds none (the only hit is a comment in
   pl-prims.jl:1469).

## Not run (all still to do at the gate)
tools/warm.sh fmt (may rewrap; recount olds), check, `warm.sh file` of the A11 test on all three term types, of
test/core_lang/test_read_swipl.jl and test/core_text/test_read.jl, test/test_type_discipline.jl,
tools/pkgtest_way.sh test/core_lang/test_thr_a11_swipl.jl, then mutants/THR-A11 push. Test risks are in THR-A12's handoff.

## Next pl-thread.c piece (create / join / signals): DESIGN NOTE ONLY, no code
Searched: src/pl-thread.jl on wip/thra3 has no `# PORT:` for thread_create, thread_join, thread_detach, thread_signal,
executeThreadSignals, PL_thread_raise, start_thread, pthread_join_interruptible. wip/next1 has none either (git grep of
pl_thread_create|thread_join|executeThreadSignals|pl_thread_signal in src/ finds only pl-setup.jl's name table); only
backup/thr-t15-pre-squash (27 hits in pl-thread.jl) and the measure/thr-k1 lines (the engines/threads replay) carry them, so
the dispatcher must compare before merging. wip/stack-lanes does not exist as a ref.
Upstream (swipl-devel 18168e629eab, src/pl-thread.c): thread_join 2914-2988, thread_detach 2990-3028, thread_exit after,
thread_signal 3645, executeThreadSignals 3945, PL_thread_raise 1908, start_thread 2178.
Why it was not coded: thread_join and thread_detach read and write fields wip/thra3's PL_thread_info{T} (pl-incl.jl:3915) lacks:
`joining_by`, `joined_by_creator`, `statistics` (cputime, inferences), `symbol`; the `tid` there is an Int ("OS thread id", THR-A4), not
a task, so `pthread_join_interruptible` / `pthread_detach` have nothing to act on. A struct change restarts the daemon and
needs the DIVERGES decision for the join primitive (Julia `Task` stored beside `tid`, `wait(task)` in 250 ms slices with
PL_handle_signals as upstream's loop). Smallest faithful order for a coder:
  1. add the four fields to PL_thread_info (+ every constructor: alloc_thread, the copy sites) and `thread_state` accessors;
  2. thread_detach/1 (no Task needed if `has_tid` is false: release path `free_thread_info`);
  3. thread_join/2 over a Task field, PL_error ERR_PERMISSION texts exactly as 2940-2948 ("Already being joined", "Cannot join
     detached thread", "Cannot join self"), `unify_thread_status` and `free_thread_info` already exist (pl-thread.jl:186, 2480);
  4. thread_signal/2 with `thread_sig{T}` (pl-global.jl:704 exists) and `PL_thread_raise`, executeThreadSignals;
  5. thread_create/3 and start_thread last (they need the engine/Task integration of the replay lines).
One piece per agent; the first coder starts at 1+2 with its test (two-field struct, term-type rows) and THR-A7-style mutants.

## Daemon state
No daemon free/used by me; lanes.conf not touched (dispatcher only).
