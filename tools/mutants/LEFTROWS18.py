# ORIGINAL: LEFTROWS18's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS18.py — the mutation battery of the functions LEFTROWS18 added: src/pl-wam.jl (PL_open_signal_foreign_frame,
# PL_query_arguments, loffset, chp_chars, findStartChoice, isCaughtInOuterQuery, dbgRedoFrame, dbg_except_unwind_ltop) and src/pl-trace.jl
# (none now: PL_put_choice, valid_choice, clear_skip, put_frame_port, put_frame_message are the thread stack's, S02: the S03 rebase onto S02 keeps ONE copy, S02's, and its lists THR-A7, THR-A9, HF1 carry their rows; test_leftrows18.jl still runs them). Run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). Format: tools/mutate_drive.py's (as LEFTROWS11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Each id names the testset of test/core_lang/test_leftrows18.jl that kills it (KILL). Verdicts: written by the
# battery, not yet run. The `old` strings are code-only substrings (a comment only where it makes the string unique; fmt re-aligns the space
# BEFORE a trailing comment, never the text after it), each counted once in its file by tools run at write time (no Julia was run).
# TARGETS (audit D-0238): every test file that exercises the mutated code. None of these functions has a caller in src/ but its own siblings
# (put_frame_message calls put_frame_port and PL_put_choice; dbgRedoFrame calls isDebugFrame), and a grep of test/ and every test/* directory
# (non-recursive) for the twelve names finds the new test file only, so it is the only one.
# NOT LISTED (with its reason):
#   * `>` -> `>=` in findStartChoice's `choices[ch].base > frb` and `<` -> `<=` in valid_choice's `base < lTop`: no row has a choice point at
#     the frame's own position (EQUIVALENT: a choice point is placed at lTop, a frame's header is below it); dbg_except_unwind_ltop's
#     `e_top <= lTop` -> `<`: at equality both branches assign the same value (EQUIVALENT).
#   * the `default:` branch of put_frame_port (a mask that is no port): row `0x020` reaches it; its value (false) is upstream's `assert(0)`.
L18 = "test/core_lang/test_leftrows18.jl"
M12 = "test/files/test_s13mut12.jl"      # Q1 ends the process in L18 before a check fails
M19 = "test/core_lang/test_s13mut19.jl"     # S7: no boot; in M12, which boots, CI's process ended before a check failed (run 52024512712)
TARGETS = [L18, M12, M19]
W = "src/pl-wam.jl"
TR = "src/pl-trace.jl"
_ROWS = [
    # (id, file, kill testset, old, new)
    ("S1 PL_open_signal_foreign_frame: sync and async margins swapped", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop",
     "margin = sync ? 0 : MAXARITY", "margin = sync ? MAXARITY : 0"),
    ("S2 PL_open_signal_foreign_frame: the frame ignores the margin", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop",
     "pushFliFrame!(ld, ld.lTop + margin)", "pushFliFrame!(ld, ld.lTop)"),
    ("S3 PL_open_signal_foreign_frame: size 1", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop",
     "    f.size = 0\n    f.mark = Mark(ld)", "    f.size = 1\n    f.mark = Mark(ld)"),
    ("S5 PL_open_signal_foreign_frame: the parent is not the old context", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop",
     "    f.parent = ld.fli_context\n    ld.lTop = f.base + SIZEOF_FLIFRAME", "    f.parent = 0\n    ld.lTop = f.base + SIZEOF_FLIFRAME"),
    ("S6 PL_open_signal_foreign_frame: lTop stays at the frame's base", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop",
     "    f.parent = ld.fli_context\n    ld.lTop = f.base + SIZEOF_FLIFRAME", "    f.parent = ld.fli_context\n    ld.lTop = f.base"),
    ("S7 PL_open_signal_foreign_frame: fli_context is not set", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop",
     "# lTop = (LocalFrame)(fr+1);\n    ld.fli_context = fr", "# lTop = (LocalFrame)(fr+1);\n    ld.fli_context = ld.fli_context"),
    ("S8 PL_open_signal_foreign_frame: the async refusal is dropped", W, "PL_open_signal_foreign_frame (pl-wam.c): an asynchronous signal without room",
     "        else\n            return 0\n        end\n    end\n\n    fr = pushFliFrame!", "        else\n            margin = 0\n        end\n    end\n\n    fr = pushFliFrame!"),
    ("S9 PL_open_signal_foreign_frame: a sync signal does not grow", W, "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal without room grows the local stack",
     "growLocalSpace(ld, minspace, ALLOW_SHIFT) != BOOLEX_TRUE", "growLocalSpace(ld, minspace, ALLOW_SHIFT) == BOOLEX_TRUE"),
    # PL_query_arguments
    ("Q1 PL_query_arguments: a valid query is refused", W, "PL_query_arguments (pl-wam.c)",
     "ld.queries[qf].magic == QID_MAGIC", "ld.queries[qf].magic != QID_MAGIC"),
    ("Q2 PL_query_arguments: the second argument", W, "PL_query_arguments (pl-wam.c)",
     "argFrameP(ld.frames[ld.queries[qf].frame].base, 0)", "argFrameP(ld.frames[ld.queries[qf].frame].base, 1)"),
    ("Q3 PL_query_arguments: the top frame's argument", W, "PL_query_arguments (pl-wam.c)",
     "argFrameP(ld.frames[ld.queries[qf].frame].base, 0)", "argFrameP(ld.frames[ld.queries[qf].top_frame].base, 0)"),
    # loffset
    ("L1 loffset: the offset is the position plus one", W, "loffset (pl-wam.c, pl-trace.c)",
     "loffset(p::Int)::Int = p\n", "loffset(p::Int)::Int = p + 1\n"),
    # chp_chars
    ("C1 chp_chars: JUMP and CLAUSE swapped", W, "chp_chars (pl-wam.c:2624)",
     "        \"JUMP\"\n    elseif c.type == CHP_CLAUSE\n        \"CLAUSE\"", "        \"CLAUSE\"\n    elseif c.type == CHP_CLAUSE\n        \"JUMP\""),
    ("C2 chp_chars: TOP and DEBUG swapped", W, "chp_chars (pl-wam.c:2624)",
     "        \"TOP\"\n    elseif c.type == CHP_DEBUG\n        \"DEBUG\"", "        \"DEBUG\"\n    elseif c.type == CHP_DEBUG\n        \"TOP\""),
    ("C3 chp_chars: CATCH is not recognised", W, "chp_chars (pl-wam.c:2624)",
     "    elseif c.type == CHP_CATCH\n", "    elseif c.type == CHP_TOP\n"),
    ("C4 chp_chars: the choice and frame offsets swapped", W, "chp_chars (pl-wam.c:2624)",
     "loffset(c.base), \" for frame #\", loffset(f.base)", "loffset(f.base), \" for frame #\", loffset(c.base)"),
    ("C5 chp_chars: the text does not begin as upstream's", W, "chp_chars (pl-wam.c:2624)",
     "\"Choice at #\"", "\"Choice at \""),
    ("C6 chp_chars: the predicate is its arity only", W, "chp_chars (pl-wam.c:2624)",
     "_autoload_predicate_name(gd, f.predicate::Definition{T}), \"), type \"", "(f.predicate::Definition{T}).arity, \"), type \""),
    # findStartChoice
    ("F1 findStartChoice: the walk goes to the choice points older than the frame", W, "findStartChoice (pl-wam.c)",
     "ld.choices[ch].base > frbase ", "ld.choices[ch].base < frbase "),
    ("F2 findStartChoice: every JUMP of a non-foreign frame counts, every other type is skipped", W, "findStartChoice (pl-wam.c)",
     "if c.type == CHP_JUMP                   # case CHP_JUMP:", "if c.type != CHP_JUMP                   # case CHP_JUMP:"),
    ("F3 findStartChoice: a foreign frame's JUMP does not count", W, "findStartChoice (pl-wam.c)",
     "flags & P_FOREIGN) == 0  # if ( isoff(fr->predicate, P_FOREIGN) )", "flags & P_FOREIGN) != 0  # if ( isoff(fr->predicate, P_FOREIGN) )"),
    ("F4 findStartChoice: the choice point of another frame is taken", W, "findStartChoice (pl-wam.c)",
     "        if c.frame == fr\n            if c.type == CHP_JUMP", "        if c.frame != fr\n            if c.type == CHP_JUMP"),
    ("F5 findStartChoice: the walk stops at the first choice point of another frame", W, "findStartChoice (pl-wam.c)",
     "        ch = c.parent\n    end\n\n    return 0\nend", "        break\n    end\n\n    return 0\nend"),
    ("F6 findStartChoice: no test for the end of the chain", W, "findStartChoice (pl-wam.c)",
     "while ch != 0 && ld.choices[ch].base > frbase ", "while ld.choices[ch].base > frbase "),
    # isCaughtInOuterQuery
    ("I1 isCaughtInOuterQuery: the catching frame's handle is 0", W, "isCaughtInOuterQuery (pl-wam.c): a catch/3 frame of an outer query",
     "                    return fr\n", "                    return 0\n"),
    ("I2 isCaughtInOuterQuery: the catcher test is negated", W, "isCaughtInOuterQuery (pl-wam.c): a catch/3 frame of an outer query",
     "can_unify_cells(ld, -(catcher + 1), -(ball + 1), 0)", "!can_unify_cells(ld, -(catcher + 1), -(ball + 1), 0)"),
    ("I3 isCaughtInOuterQuery: every frame but catch/3 is tried", W, "isCaughtInOuterQuery (pl-wam.c): a catch/3 frame of an outer query",
     "if f.predicate === catch3\n", "if f.predicate !== catch3\n"),
    ("I4 isCaughtInOuterQuery: the walk is for the queries that do not pass", W, "isCaughtInOuterQuery (pl-wam.c): a catch/3 frame of an outer query",
     "while qf != 0 && (ld.queries[qf].flags & PL_Q_PASS_EXCEPTION) != 0", "while qf != 0 && (ld.queries[qf].flags & PL_Q_PASS_EXCEPTION) == 0"),
    ("I5 isCaughtInOuterQuery: a query with no environment answers 0", W, "isCaughtInOuterQuery (pl-wam.c): a single query answers by its flags",
     "fr == 0 && break", "fr == 0 && return 0"),
    ("I6 isCaughtInOuterQuery: a query that passes is not an answer", W, "isCaughtInOuterQuery (pl-wam.c): a single query answers by its flags",
     "(PL_Q_CATCH_EXCEPTION | PL_Q_PASS_EXCEPTION)) != 0\n        return -1", "(PL_Q_CATCH_EXCEPTION)) != 0\n        return -1"),
    ("I7 isCaughtInOuterQuery: a query that catches is not an answer", W, "isCaughtInOuterQuery (pl-wam.c): a single query answers by its flags",
     "(PL_Q_CATCH_EXCEPTION | PL_Q_PASS_EXCEPTION)) != 0\n        return -1", "(PL_Q_PASS_EXCEPTION)) != 0\n        return -1"),
    ("I8 isCaughtInOuterQuery: the answer for a catching query is 0", W, "isCaughtInOuterQuery (pl-wam.c): a single query answers by its flags",
     "        return -1\n    end\n    return 0\nend", "        return 0\n    end\n    return 0\nend"),
    ("I9 isCaughtInOuterQuery: the walk does not go on to the outer query", W, "isCaughtInOuterQuery (pl-wam.c): a catch/3 frame of an outer query",
     "qf = queryOfFrame(ld, fr)               # else qf = queryOfFrame(fr); break;", "qf = 0                                  # else qf = queryOfFrame(fr); break;"),
    # dbgRedoFrame
    ("D1 dbgRedoFrame: system mode is the normal mode", W, "dbgRedoFrame (pl-wam.c)",
     "if SYSTEM_MODE(ld)\n        return fr", "if !SYSTEM_MODE(ld)\n        return fr"),
    ("D2 dbgRedoFrame: a user frame that hides its children is the frame itself", W, "dbgRedoFrame (pl-wam.c)",
     "& HIDE_CHILDS) == 0\n        return fr", "& HIDE_CHILDS) != 0\n        return fr"),
    ("D3 dbgRedoFrame: the top of the hidden children is the frame itself", W, "dbgRedoFrame (pl-wam.c)",
     "& HIDE_CHILDS\n          ) != 0\n        fr = ld.frames[fr].parent", "& HIDE_CHILDS\n          ) == 0\n        fr = ld.frames[fr].parent"),
    ("D4 dbgRedoFrame: a frame already in its box is retried", W, "dbgRedoFrame (pl-wam.c)",
     "(ld.frames[fr].flags & FR_INBOX) == 0", "(ld.frames[fr].flags & FR_INBOX) != 0"),
    ("D5 dbgRedoFrame: FR_INBOX is cleared, not set", W, "dbgRedoFrame (pl-wam.c)",
     "ld.frames[fr].flags |= FR_INBOX", "ld.frames[fr].flags &= ~FR_INBOX"),
    # dbg_except_unwind_ltop
    ("U1 dbg_except_unwind_ltop: the choice point's end is its base", W, "dbg_except_unwind_ltop (pl-wam.c)",
     "c_top = ld.choices[ld.BFR].base + SIZEOF_CHOICE", "c_top = ld.choices[ld.BFR].base"),
    ("U2 dbg_except_unwind_ltop: the choice point is not above the arguments", W, "dbg_except_unwind_ltop (pl-wam.c)",
     "if e_top < c_top", "if e_top > c_top"),
    ("U3 dbg_except_unwind_ltop: lTop below the choice point's end is not raised to it", W, "dbg_except_unwind_ltop (pl-wam.c)",
     "        e_top = c_top\n", "        e_top = e_top\n"),
    ("U4 dbg_except_unwind_ltop: the foreign frames above lTop are kept", W, "dbg_except_unwind_ltop (pl-wam.c)",
     "ld.fliframes[ld.fli_context].base > ld.lTop", "ld.fliframes[ld.fli_context].base < ld.lTop"),
    ("U5 dbg_except_unwind_ltop: the frame's arguments are not counted", W, "dbg_except_unwind_ltop (pl-wam.c)",
     "e_top = argFrameP(f.base, (f.predicate::Definition{T}).arity)", "e_top = argFrameP(f.base, 0)"),
    # PL_put_choice
    # valid_choice
    # clear_skip
    # put_frame_port
    # put_frame_message
]
MUTANTS = [
    dict(id=f"LEFTROWS18-{i} (KILL `{kill}`)", file=f, targets={"Q1": [M12], "S7": [M19]}.get(i.split()[0], [L18]), old=old, new=new)
    for (i, f, kill, old, new) in ((r[0], r[1], r[2], r[3], r[4]) for r in _ROWS)
]
