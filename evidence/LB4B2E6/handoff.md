# LB4B2-E6 handoff (audit D-1588 item 4; edit-only, nothing run)

State: the row is written in test/foreign/test_exceptions_swipl.jl (new testset after the E5 row, "LB4 b2: an exception raised in
print_message/2 stays pending and printMessage returns false (LB4B2-E6)"). Not run: no Julia was started, per the brief.
The mutant row (tools/mutants/LB4B2.py, LB4B2-E6) is untouched; its targets are already that one file.

## What the row does
1. Fresh `PL_global_data{_E}` / `PL_local_data{_E}`; a temp file with the clause
   `message_hook(io_warning(user_error, lk_e6_probe), warning, _Lines) :- throw(lk_e6_ball).` is loaded with `load_file!`
   (same road as `lk_install_message_collector!`, test/term_under_test.jl:179-205), expected `:ok`.
2. user_error is an IOBuffer (as the E5 row), a foreign frame is open, `msg` holds `io_warning(user_error, lk_e6_probe)`.
3. `printMessage(ld, :warning, msg)` must return FALSE, `PL_exception(ld, 0) != 0`, the pending ball is `lk_e6_ball`,
   `ld.fli_context` is back to its value before, `ld.in_print_message == 0`. The ball check is also the non-vacuity check: only the
   hook throws that atom, so print_message/2 was reached and called the hook.

## Expected values (swipl 10.1.20 queried 2026-12-21)
`message_hook(io_warning(user_error, lk_e6_probe), warning, _) :- throw(lk_e6_ball).` then
`catch(print_message(warning, io_warning(user_error, lk_e6_probe)), B, ...)` prints `caught lk_e6_ball`: the ball leaves
print_message/2. Nothing in print_message/2 catches it (vendor/swipl-devel/boot/messages.pl:2540-2543 setup_call_cleanup rethrows;
:2566-2579 print_message_guarded calls `user:message_hook/3` with no catch; the vendored file is the same text as the pin's: `diff` of the two printed nothing).
The return value comes from the C, pl-error.c at 18168e629eab, printMessagev:
`rc = PL_call_predicate(NULL, PL_Q_NODEBUG|PL_Q_PASS_EXCEPTION, pred, av)` then
`if ( !rc && PL_exception(0) ) set(&wstate, WAKEUP_KEEP_URGENT_EXCEPTION); else rc = true;`:
exception pending => rc stays false, the ball is kept; no exception pending => rc = true.
No ball was pending before the call, so saveWakeup (src/pl-attvar.jl:44-65) made a forced frame with flags 0 and
restoreWakeup (src/pl-attvar.jl:103-129) only discards that frame, leaving the new ball (an atom: held in the permanent
exception_bin cell, PL_raise_exception src/pl-fli.jl:1617-1634, no global-stack cell for the discard's Undo! to free).

## Why it passes on the unmodified code (argument; not run)
- src/pl-error.jl:1241 calls PL_call_predicate with `PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION`.
- PL_call_predicate (src/pl-fli.jl:2641-2656) = PL_open_query, PL_next_solution, PL_cut_query; rval false when r1 == 0.
- The goal raises in the hook: the exception end of PL_next_solution (src/pl-wam.jl:7796-7828) runs
  `resumeAfterException(ld, (br_q.flags & PL_Q_PASS_EXCEPTION) == 0, ...)`: with PASS set, `clear` is false, so
  `ld.exception_term` stays set (src/pl-wam.jl:2946-2954 clears only when `clear`). Without PL_Q_EXT_STATUS the return is 0.
- PL_cut_query (src/pl-wam.jl:3254-3282 `_end_query`) keeps `ld.exception_term` (rc 0 only when an exception appears
  during discard_query that was not there before; it does not clear).
- printMessagev, src/pl-error.jl:1268: `!rc && PL_exception(ld, 0) != 0` is true => rc stays false, the KEEP_URGENT flag is
  set; restoreWakeup with flags 0 only discards the frame. printMessage (src/pl-error.jl:1286) returns false; the ball is
  pending: `@test !printMessage`, `PL_exception(ld,0) != 0`, ball `lk_e6_ball` all hold.

## Why it fails with E6 applied (`PL_Q_PASS_EXCEPTION` -> `PL_Q_CATCH_EXCEPTION`)
- The flags no longer contain PASS, so src/pl-wam.jl:7811 gets `clear = true`: resumeAfterException sets
  `ld.exception_term = 0` and resets the exception cells (src/pl-wam.jl:2946-2951). The ball is gone when the query ends.
- PL_call_predicate still returns false (r1 == 0), so `rc` is false, but `PL_exception(ld, 0)` is 0 => src/pl-error.jl:1268 is false
  => the else branch `rc = true` (src/pl-error.jl:1271). printMessage returns TRUE.
- Observables that differ: the return value (false on the real tree, true under E6) and `PL_exception(ld, 0)` (nonzero vs 0),
  and so the ball read from `ld.exception_term` (lk_e6_ball vs nothing pending). `@test !LKE.printMessage(...)` fails first;
  the next two assertions fail too (a `lk_answer(ld, 0)` on a cleared exception_term may itself throw: it still fails the row).

## Open risks for the dispatcher's cheap check / CI
- The hook is loaded as a plain file into `user` (no module header), as the collector is; if the kernel's boot leaves
  message_hook/3 undeclared the file's clause still defines it, as the collector's does.
- The pass of the new row on the real tree rests on the argument above (nothing was run). The file builds its terms on its own
  `_E` type only, as its sibling rows do.
- Pkg.test-way run of this file (tools/pkgtest_way.sh test/foreign/test_exceptions_swipl.jl) is owed before the gate push.
