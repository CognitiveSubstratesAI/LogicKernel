# ORIGINAL: THREAD-EXIT's mutant list — no swipl-devel counterpart.
# tools/mutants/THREAD-EXIT.py — the mutation battery of THREAD-EXIT (audit D-1135 (2b): thread_exit/1 and unify_thread_id in src/pl-thread.jl,
# PL_Q_EXCEPT_THREAD_EXIT in src/SWI-Prolog.jl), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as BOOTPREDSUB.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and
# `targets`. Killed by test/core_lang/test_thread_exit_swipl.jl; the rows each id names in KILL are its testsets.
# Verdicts: written by the battery, not yet run.
# The `old` strings are written against the source as it stands BEFORE `tools/warm.sh fmt` ran (an edit-only step): RE-FIT any that fmt
# rewraps (mutate_drive.py refuses a string that does not occur exactly once). Every `old` was checked to occur exactly once in its file
# (a text count, no Julia).
# NOT LISTED (with its reason):
#   * the `PL_FA_VARARGS` flag and the arity of the table entry, and PL_predicates_from_thread in only one of pl-ext.jl's two tables: a
#     broken call path or a broken build, not a verdict about the port.
#   * the return value of either arm of `pl_thread_exit1_va` (`rc ? FTRUE : FFALSE` with `rc` false and an exception pending): a foreign
#     predicate answering true over a pending exception is the run loop's subject, not this predicate's.
#   * `handles_unwind` (src/pl-wam.jl): HALT1's code, unchanged by this step.
# TARGETS (audit D-0238): thread_exit/1 and the flag are called by test_thread_exit_swipl.jl; `unify_thread_id` is also what
# thread_self/1 runs, which test_bootpred_swipl.jl calls (bp01-bp08). TARGETS holds both files, so the baseline runs
# both on the unmutated tree; each mutant names the files that judge it.
TARGETS_EXIT = ["test/core_lang/test_thread_exit_swipl.jl"]
TARGETS = TARGETS_EXIT + ["test/core_lang/test_bootpred_swipl.jl"]
T = "src/pl-thread.jl"
S = "src/SWI-Prolog.jl"
MUTANTS = [
    dict(id="TE-M1 the unwind is chosen by the halt flag instead of the thread-exit flag (KILL permission error, PL_Q_EXCEPT_THREAD_EXIT)",
         file=T, targets=TARGETS_EXIT,
         old="    if handles_unwind(ld, 0, PL_Q_EXCEPT_THREAD_EXIT)\n",
         new="    if handles_unwind(ld, 0, PL_Q_EXCEPT_HALT)\n"),
    dict(id="TE-M2 every query is taken to handle the unwind: the main thread gets it too (KILL permission error)",
         file=T, targets=TARGETS_EXIT,
         old="    if handles_unwind(ld, 0, PL_Q_EXCEPT_THREAD_EXIT)\n",
         new="    if true\n"),
    dict(id="TE-M3 no query is taken to handle the unwind (KILL PL_Q_EXCEPT_THREAD_EXIT, handles_unwind walks the parents, te01-te11)",
         file=T, targets=TARGETS_EXIT,
         old="    if handles_unwind(ld, 0, PL_Q_EXCEPT_THREAD_EXIT)\n",
         new="    if false\n"),
    dict(id="TE-M4 the ball's inner functor is halt, not thread_exit (KILL PL_Q_EXCEPT_THREAD_EXIT, te01-te11)",
         file=T, targets=TARGETS_EXIT,
         old="_message_term(ld, :thread_exit, A1))\n",
         new="_message_term(ld, :halt, A1))\n"),
    dict(id="TE-M5 the ball is not wrapped in unwind/1 (KILL PL_Q_EXCEPT_THREAD_EXIT, te01-te11)",
         file=T, targets=TARGETS_EXIT,
         old="        ex = _message_term(ld, :unwind, _message_term(ld, :thread_exit, A1))\n",
         new="        ex = _message_term(ld, :thread_exit, A1)\n"),
    dict(id="TE-M6 the permission error names another operation (KILL permission error)",
         file=T, targets=TARGETS_EXIT,
         old="ERR_PERMISSION, mk_sym(T, :exit), mk_sym(T, :thread), tid\n",
         new="ERR_PERMISSION, mk_sym(T, :access), mk_sym(T, :thread), tid\n"),
    dict(id="TE-M7 the permission error names another type (KILL permission error)",
         file=T, targets=TARGETS_EXIT,
         old="ERR_PERMISSION, mk_sym(T, :exit), mk_sym(T, :thread), tid\n",
         new="ERR_PERMISSION, mk_sym(T, :exit), mk_sym(T, :mutex), tid\n"),
    dict(id="TE-M8 the culprit stays unbound: the calling thread is not named (KILL permission error)",
         file=T, targets=TARGETS_EXIT,
         old="            tid != 0 && unify_thread_id(ld, tid) &&\n",
         new="            tid != 0 &&\n"),
    dict(id="TE-M9 the calling thread's identifier is another atom (KILL permission error; bp01, bp02)",
         file=T, targets=TARGETS,
         old='    info.alias !== nothing && return PL_unify_atom(ld, id, info.alias::T)\n',
         new='    info.alias !== nothing && return PL_unify_atom(ld, id, mk_sym(T, :other))\n'),
    dict(id="TE-M10 thread_self/1 succeeds whether or not its argument unifies (KILL bp03, bp05)",
         file=T, targets=TARGETS,
         old="    return unify_thread_id(ld, self) ? FTRUE : FFALSE\n",
         new="    return FTRUE\n"),
    dict(id="TE-M11 the flag takes the halt flag's bit (KILL PL_Q_EXCEPT_THREAD_EXIT, permission error)",
         file=S, targets=TARGETS_EXIT,
         old="const PL_Q_EXCEPT_THREAD_EXIT = UInt32(0x2000)\n",
         new="const PL_Q_EXCEPT_THREAD_EXIT = UInt32(0x0080)\n"),
]
