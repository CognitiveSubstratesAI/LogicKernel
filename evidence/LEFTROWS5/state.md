# LEFTROWS5 state (lane leftrows5, branch wip/lane-leftrows5, edit-only; nothing compiled, nothing run)
Ported (src/pl-wam.jl, one commit each, tests hand-written from the C text, NOT RUN): pendingSignal, PL_query_engine, uncachableException,
resourceException, is_qualified, dbg_except_discard_frame (+ manifest rows).
Mutants: tools/mutants/LEFTROWS5.py, 20 mutants (2026-12-08), checker = text counts only; header carries TARGETS reasoning (no src caller of any
of the six: each is run only by its own lane test file).
NO TEST / OPEN for the gate step:
- dbg_except_discard_frame: the FR_WATCHED arm (frameFinished) has NO TEST; the unwatched row cannot tell the two arms apart (frameFinished is a no-op on an
  unflagged frame; only FINISH_EXTERNAL_EXCEPT vs _UNDO differs). Needs a frame with FR_NOTIFY plus a hook, or a binding made after the choice's mark.
- pendingSignal `sig < SIG_PROLOG_OFFSET && return 0` dropped: EQUIVALENT (negative shift = left shift, low bit 0), reason in the script header.
