# ORIGINAL: the TH1A mutant list (the twelve-row event table of the kernel's engine build, src/pl-event.jl) — no swipl-devel counterpart.
# tools/mutants/TH1A.py — the mutation battery of the event table (TH1a wrote it for the nine rows of ENGINES=OFF, audit D-0716 item 7;
# THR-K1b re-fitted it to the TWELVE rows of pl-event.c:81-94 after audit Q1 (a): O_ENGINES ON, the three thread events inside
# `#ifdef O_ENGINES` (:90-94) are rows again). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's (as EV1d.py and BOOTPREDSUB.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and
# `targets`. Killed by test/core_lang/test_event_threads_off_swipl.jl (rows th01-th21 and its white-box testset "the table has twelve
# rows"); the KILL lists are what the rows are EXPECTED to do (read, not run): the battery's verdict is the evidence. Verdicts: written by
# the battery, not yet run. Every `old` was checked to occur exactly once in src/pl-event.jl (a text count of the file, no Julia). M1 is the
# inverse of the ENGINES=OFF M1 (a row removed, where it was added); M5 is new (the LEVENT flag of the local row). BP3-L8
# (tools/mutants/BOOTPREDSUB.py), retired in the ENGINES=OFF era, is back.
# NOT LISTED: the dead `onthreadstart`/`onthreadexit` list fields beyond the rows (the delivery rows ev01-ev13 of test_engines_swipl.jl
# observe them, their mutants are TH1E's) and the `PLEV_THREAD_*` enum ids (pl-event.h:52-54).
# TARGETS (audit D-0238): every test file that reaches the table: the table's own file, test_event_swipl.jl, test_bootpred3_swipl.jl
# (prolog_listen/2,3 rows bp3l24-bp3l26) and test_engines_swipl.jl (the thread events raised by an engine's destroy, ev01-ev13).
TARGETS = [
    "test/core_lang/test_event_threads_off_swipl.jl",
    "test/core_lang/test_event_swipl.jl",
    "test/core_lang/test_bootpred3_swipl.jl",
    "test/core_lang/test_engines_swipl.jl",
]
V = "src/pl-event.jl"
MUTANTS = [
    dict(id="TH1A-M1 the event `thread_start` is no row of the table: the listen raises domain_error (KILL th01, th04, th06, th09, th16, bp3l24, the twelve-row testset)",
         file=V, targets=TARGETS,
         old="    event_type(PLEV_THREAD_START, :thread_start, 1, false, :onthreadstart),\n",
         new=""),
    dict(id="TH1A-M2 the second `erase` row (the record's) is dropped from the table (KILL the twelve-row testset: its length, names and ids)",
         file=V, targets=TARGETS,
         old="    event_type(PLEV_ERASED_RECORD, :erase, 1, false, :onerase),\n",
         new=""),
    dict(id="TH1A-M3 the `untable` row carries the id of `frame_finished` (KILL the twelve-row testset's `all(i -> id == i)`)",
         file=V, targets=TARGETS,
         old="    event_type(PLEV_UNTABLE, :untable, 1, false, :onuntable)",
         new="    event_type(PLEV_FRAMEFINISHED, :untable, 1, false, :onuntable)"),
    dict(id="TH1A-M4 a name without a row raises nothing: the listen fails silently (KILL th14, th15, bp3l13 and the nosuchevent rows)",
         file=V, targets=TARGETS,
         old="        PL_domain_error(ld, \"event\", type)\n        return nothing\n",
         new="        return nothing\n"),
    dict(id="TH1A-M5 the row of `this_thread_exit` is a global event (its list in GD, not LD) (KILL the twelve-row testset's `local_` vector, th03, th07)",
         file=V, targets=TARGETS,
         old="event_type(PLEV_THIS_THREAD_EXIT, :this_thread_exit, 0, true, :event_hook_onthreadexit)",
         new="event_type(PLEV_THIS_THREAD_EXIT, :this_thread_exit, 0, false, :event_hook_onthreadexit)"),
]
