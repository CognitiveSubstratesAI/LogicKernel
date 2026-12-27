# ORIGINAL: WAM3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/WAM3.py - the mutation battery of pl-wam.c's do_undo, PL_open_signal_foreign_frame, findStartChoice,
# dbg_except_unwind_ltop and PL_query_arguments (src/pl-wam.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once),
# `new`, `targets`, optional `equivalent`. KILL names the rows EXPECTED to fail: nothing was compiled or run, the verdicts are the
# battery's.
# TARGETS (audit D-0238): the five functions have NO caller in src/ and none in another test file (`git grep -n 'do_undo\|findStartChoice
# \|dbg_except_unwind_ltop\|PL_open_signal_foreign_frame\|PL_query_arguments' -- src test` = the definitions, the manifest rows and
# test_wam3_swipl.jl), so every mutant reached [W3] only when this was written. The many files that call `Undo!` exercise `Undo!`, whose body no mutant here
# changes: `do_undo`'s one statement is the mutated code. Their callers (the debugger's arms, dispatch_signal) come with later steps:
# TARGETS grows then.
# NO MUTANT CAN LOOP FOREVER: findStartChoice's `ch = c.parent` (the step of its walk) and dbg_except_unwind_ltop's `fli_context` step are
# mutated only to forms that END a walk early (`ch = 0`, `while` -> `if`), never to a form that stops advancing.
# S13MUT21: true of the mutated walk, not of what follows it: a fli_context left on a dropped record is that record's own parent when the next
# frame opens, and [W3] opens one (TIMEOUT in CI). Those two rows have a check of their own with nothing after it, [M21].
# NOT MUTATED (the test does not reach them, a gap and not an equivalent): the synchronous arm of PL_open_signal_foreign_frame that
# grows the local stack and its refusal (`growLocalSpace` with a forged `lTop`); dbg_except_unwind_ltop's strict `>` (a foreign frame
# at exactly `lTop`) and its `fli_context != 0` end test (the walk ends on a frame below `lTop` first); the `QID_MAGIC` test.
W3 = "test/core_lang/test_wam3_swipl.jl"
T = [W3]
M19 = ["test/core_lang/test_s13mut19.jl"]   # PL_open_signal_foreign_frame alone, the frame not closed: closing it ends the process under the fault
M21 = ["test/core_lang/test_s13mut21.jl"]   # one unwind, no frame opened after it: a stale fli_context becomes its own parent, an endless walk
TARGETS = sorted(set(T + M19 + M21))   # the baseline's (mutate_ci.py plan reads TARGETS): the union
F = "src/pl-wam.jl"


def m(i, old, new, targets=T, file=F, **kw):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    d.update(kw)
    return d


UNDO = "    Undo!(ld, m)                                    # __do_undo(m)\n"
QARGS = "        return argFrameP(ld.frames[ld.queries[qf].frame].base, 0)  # consTermRef(argFrameP(&qf->frame, 0))\n"
QCHECK = "    if qf != 0 && ld.queries[qf].magic == QID_MAGIC\n"
FSC_WHILE = "    while ch != 0 && ld.choices[ch].base > frbase   # for( ; (void *)ch > (void *)fr; ch = ch->parent )\n"
FSC_SKIP = "                    ch = c.parent                   #   continue;\n                    continue\n"
FSC_STEP = "        ch = c.parent\n    end\n\n    return 0\nend\n"
DBG_ETOP = "    e_top = argFrameP(f.base, (f.predicate::Definition{T}).arity)  # argFrameP(fr, fr->predicate->functor->arity)\n"
DBG_CTOP = "    c_top = ld.choices[ld.BFR].base + SIZEOF_CHOICE # LD->choicepoints+1\n"
DBG_CLAUSE = "    f.clause = nothing                              # fr->clause = NULL;\n"
DBG_SET = "    setLTop!(ld, e_top)                             # lTop = e_top;\n"
DBG_WALK = "    while ld.fli_context != 0 && ld.fliframes[ld.fli_context].base > ld.lTop  # while(fli_context > (FliFrame)lTop)\n"
SIG_MIN = "    minspace = SIZEOF_LOCALFRAME + MINFOREIGNSIZE  # sizeof(struct localFrame) + MINFOREIGNSIZE*sizeof(word)\n"
SIG_MARGIN = "    margin = sync ? 0 : MAXARITY                    # sync ? 0 : MAXARITY*sizeof(word)\n"
SIG_SPACE = "    if !hasLocalSpace(ld, minspace + margin)\n"
SIG_ASYNC = "        else\n            return 0\n        end\n    end\n\n    fr = pushFliFrame!(ld, ld.lTop + margin)"
SIG_MARK = "    f.mark = Mark(ld)                               # Mark(fr->mark);\n    f.parent = ld.fli_context\n"
SIG_SIZE = "    f = ld.fliframes[fr]\n    f.size = 0\n    f.mark = Mark(ld)                               # Mark(fr->mark);\n"
SIG_LTOP = "    ld.lTop = f.base + SIZEOF_FLIFRAME              # lTop = (LocalFrame)(fr+1);\n    ld.fli_context = fr\n\n    return f.base"

MUTANTS = [
    # ---- do_undo
    m("WAM3-undo-no-undo (KILL the do_undo row: the binding after the mark stays, gTop stays)", UNDO, ""),
    m("WAM3-undo-fresh-mark (KILL the do_undo row: undoes to the current heights, nothing)", UNDO,
      "    Undo!(ld, Mark(ld))                             # __do_undo(m)\n"),
    # ---- PL_query_arguments
    m("WAM3-qargs-second-argument (KILL the query_arguments rows: argFrameP(fr, 1))", QARGS, QARGS.replace("base, 0)", "base, 1)")),
    m("WAM3-qargs-top-frame (KILL the query_arguments rows: the top frame's position)", QARGS, QARGS.replace(".frame].base", ".top_frame].base")),
    m("WAM3-qargs-no-open-check (KILL the closed-handle rows: ld.queries[0] is a BoundsError, not the error)", QCHECK,
      "    if ld.queries[qf].magic == QID_MAGIC\n"),
    m("WAM3-qargs-no-error (KILL the closed-handle rows: 0 is answered)",
      "    PL_api_error(ld, \"PL_query_arguments(): invalid qid\")", "    return 0"),
    m("WAM3-qargs-magic-test-dropped (EQUIVALENT)", QCHECK, "    if qf != 0\n",
      equivalent="src/pl-inline.jl QueryFromQid finds a record only on the chain of OPEN queries from `ld.query`, and `_end_query` (src/pl-wam.jl) unlinks a query (`restore_after_query`: `ld.query = q.parent`) before it sets `q.magic = QID_CMAGIC`, so every record `qf != 0` names holds QID_MAGIC."),
    # ---- findStartChoice
    m("WAM3-fsc-bound-reversed (KILL the findStartChoice rows: the walk stops at the first choice point above the frame)",
      FSC_WHILE, FSC_WHILE.replace("> frbase", "< frbase")),
    m("WAM3-fsc-bound-inclusive (EQUIVALENT)", FSC_WHILE, FSC_WHILE.replace("> frbase", ">= frbase"),
      equivalent="a frame record and a choice-point record never share a position: `pushFrame!` and `pushChoice!` take positions from `lTop` and each raises it past its record, so `choices[ch].base == frames[fr].base` cannot hold."),
    m("WAM3-fsc-no-frame-test (KILL the c3 rows: the choice point of another frame is returned)",
      "        if c.frame == fr\n", "        if true\n"),
    m("WAM3-fsc-frame-test-inverted (KILL the c2 rows)", "        if c.frame == fr\n", "        if c.frame != fr\n"),
    m("WAM3-fsc-no-jump-test (KILL the c2 rows: a CHP_CLAUSE of the frame is skipped)",
      "            if c.type == CHP_JUMP                   # case CHP_JUMP:\n", "            if true                                 # case CHP_JUMP:\n"),
    m("WAM3-fsc-foreign-test-inverted (KILL the c1 row and the foreign row)",
      "== 0  # if ( isoff(fr->predicate, P_FOREIGN) )", "!= 0  # if ( isoff(fr->predicate, P_FOREIGN) )"),
    m("WAM3-fsc-jump-never-skipped (KILL the c1 row: the CHP_JUMP of a Prolog predicate is returned)", FSC_SKIP, ""),
    m("WAM3-fsc-answers-parent (KILL the c2 rows)", "            return ch                               # default: return ch;\n",
      "            return c.parent                         # default: return ch;\n"),
    m("WAM3-fsc-walk-ends-at-once (KILL the c3 row: the walk stops at the first choice point of another frame)",
      FSC_STEP, FSC_STEP.replace("        ch = c.parent\n", "        ch = 0\n")),
    m("WAM3-fsc-answers-last-choice (KILL the ch0 row: the choice point at the frame's age is returned)",
      FSC_STEP, FSC_STEP.replace("return 0", "return ch")),
    # ---- dbg_except_unwind_ltop
    m("WAM3-dbg-arity-short (KILL the first row: lTop one position low)", DBG_ETOP, DBG_ETOP.replace(").arity)", ").arity - 1)")),
    m("WAM3-dbg-choice-top-below-record (KILL the second row: lTop at the choice point's base)", DBG_CTOP,
      DBG_CTOP.replace(" + SIZEOF_CHOICE", "")),
    m("WAM3-dbg-clause-kept (KILL the clause rows)", DBG_CLAUSE, ""),
    m("WAM3-dbg-smaller-top (KILL the first row: the lower of the two tops is taken)",
      "    if e_top < c_top\n", "    if e_top > c_top\n"),
    m("WAM3-dbg-ltop-assigned-without-drop (KILL the first row: the records above lTop stay counted)", DBG_SET,
      "    ld.lTop = e_top                                 # lTop = e_top;\n"),
    m("WAM3-dbg-one-frame-left (KILL the first row: only the newest foreign frame above lTop is left)", DBG_WALK,
      DBG_WALK.replace("    while ", "    if "), targets=M21),
    m("WAM3-dbg-no-fli-walk (KILL the first and second rows: fli_context stays on a dropped frame)", DBG_WALK,
      DBG_WALK.replace("ld.fli_context != 0 && ld.fliframes[ld.fli_context].base > ld.lTop", "false"), targets=M21),
    # ---- PL_open_signal_foreign_frame
    m("WAM3-sig-margin-swapped (KILL the signal rows: the synchronous frame is MAXARITY above)", SIG_MARGIN,
      SIG_MARGIN.replace("sync ? 0 : MAXARITY", "sync ? MAXARITY : 0")),
    m("WAM3-sig-no-margin (KILL the asynchronous rows)", SIG_MARGIN, SIG_MARGIN.replace("sync ? 0 : MAXARITY", "0")),
    m("WAM3-sig-minspace-without-foreign (KILL the room rows: one position short still opens)", SIG_MIN,
      SIG_MIN.replace("SIZEOF_LOCALFRAME + MINFOREIGNSIZE", "SIZEOF_LOCALFRAME")),
    m("WAM3-sig-minspace-without-frame (KILL the room rows)", SIG_MIN, SIG_MIN.replace("SIZEOF_LOCALFRAME + MINFOREIGNSIZE", "MINFOREIGNSIZE")),
    m("WAM3-sig-no-space-test (KILL the room rows: a frame opens past lMax)", SIG_SPACE, "    if false\n"),
    m("WAM3-sig-refusal-answers-one (KILL the room rows: 0 expected)", SIG_ASYNC, SIG_ASYNC.replace("return 0", "return 1")),
    m("WAM3-sig-frame-at-lTop (KILL the asynchronous rows: the margin is not applied)", "pushFliFrame!(ld, ld.lTop + margin)       # fr = addPointer(lTop, margin);",
      "pushFliFrame!(ld, ld.lTop)                     # fr = addPointer(lTop, margin);"),
    m("WAM3-sig-size-kept (KILL the synchronous row: the reused record keeps size 2)", SIG_SIZE, SIG_SIZE.replace("    f.size = 0\n", "")),
    m("WAM3-sig-no-mark (KILL the asynchronous rows: the binding is not undone, the mark is not the heights)", SIG_MARK,
      SIG_MARK.replace("f.mark = Mark(ld)    ", "f.mark = NoMark()    ")),
    m("WAM3-sig-parent-kept (KILL the asynchronous rows: the parent is the record's old word)", SIG_MARK,
      SIG_MARK.replace("    f.parent = ld.fli_context\n", "")),
    m("WAM3-sig-ltop-kept (KILL the asynchronous rows: lTop stays below the frame)", SIG_LTOP, SIG_LTOP.replace(
        "    ld.lTop = f.base + SIZEOF_FLIFRAME              # lTop = (LocalFrame)(fr+1);\n", "")),
    m("WAM3-sig-no-context (KILL the asynchronous rows: fli_context stays on the outer frame)", SIG_LTOP,
      SIG_LTOP.replace("    ld.fli_context = fr\n", ""), targets=M19),
    m("WAM3-sig-answers-index (KILL the asynchronous rows: the handle is the record's index)", SIG_LTOP,
      SIG_LTOP.replace("return f.base", "return fr"), targets=M19),
]
