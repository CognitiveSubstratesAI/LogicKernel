# ORIGINAL: FRAMEWATCH's mutant list — no swipl-devel counterpart (the code mutated is the port of pl-vmi.c I_DEPART :2074, I_EXITQUERY :2373,
# I_LCALL :2574, I_TCALL/tcall_watched :2604-2631 and pl-trace.c prolog_frame_attribute :2706 at swipl-devel 18168e62).
# tools/mutants/FRAMEWATCH2.py (was FRAMEWATCH.py: `mutants/FRAMEWATCH` on the remote is at an older SHA; MREF-S02) — the mutation battery of step FRAMEWATCH: the `FR_WATCHED` blocks of the four call instructions that report a frame's exit
# (src/pl-wam.jl), their THROW tests, the `lTop`/`next_environment` bracket of I_DEPART, the `HIDE_CHILDS` lines, the exit_watched assert of 0c5db819, the
# `FR_NOTIFY` that `prolog_frame_attribute/3` sets (src/pl-trace.jl) and some of that predicate's keys. Run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as EV1d.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# NOTHING was run when this list was drafted: the kills named below are read off the rows fw01-fw40 of test/core_lang/test_framewatch_swipl.jl (FW); the
# CI battery's verdicts are authoritative. Every `old` was counted exactly once in its file with a throwaway `python3 -I` script (a text count, no
# Julia); RE-FIT any `old` that `tools/warm.sh fmt` rewrapped.
# The rows by watched path: I_LCALL = fw01-fw03, fw13 (p1, p3, p16: the watched frame ends in a call), I_DEPART = fw04-fw05 (p2, s_depart: the call has
# arguments built in the clause), I_TCALL = fw07-fw08 (p4, the recursion), exit_watched = fw19-fw25, the top frame = fw32-fw33, `hide_childs` = fw35-fw36.
# DEFERRED KILL (audit D-0374 item 2): FW-H4 has no killing row yet (a WATCHED frame whose last call goes to a hide_childs predicate through I_TCALL:
# fw35/fw36 run with no listener); it carries `equivalent="DEFERRED KILL: ..."` and must SURVIVE until the row is added, then the declaration goes.
# NOT LISTED: the kernel's own `get_vmi_state` use of next_environment (G1GC2B.py P6/P7 and test_gc_vmi_state.jl d2/d3 own it).
# TARGETS (audit D-0238): the engine mutants list every test file that runs the mutated instructions and can see a missed or a misplaced frame event:
# the new file, test_cleanup_swipl.jl (cleanup frames end in exit_watched / FR_CLEANUP), test_event_swipl.jl (frameFinished and the hook),
# test_catch_swipl.jl, test_exception.jl, test_softcut.jl, test_metacall_control.jl (frames left by catch/3, a throw, a cut), test_local_stack.jl (the
# frame records the lTop bracket must leave), and the GC files that read `next_environment` and the frames (test_gc_vmi_state.jl, test_gc_frames.jl,
# test_gc_driver.jl, test_g1gc_safe_points.jl). The prolog_frame_attribute/3 mutants list the new file alone: no other test file reads a frame
# with it (test_wrap_swipl.jl and test_autoload_trap.jl only mention it in comments).
FW = "test/core_lang/test_framewatch_swipl.jl"
CLEAN = "test/core_lang/test_cleanup_swipl.jl"
EVT = "test/core_lang/test_event_swipl.jl"
TARGETS_ENGINE = [
    FW, CLEAN, EVT,
    "test/core_lang/test_catch_swipl.jl",
    "test/core_lang/test_exception.jl",
    "test/core_lang/test_softcut.jl",
    "test/core_lang/test_metacall_control.jl",
    "test/core_lang/test_local_stack.jl",
    "test/core_lang/test_gc_vmi_state.jl",
    "test/core_lang/test_gc_frames.jl",
    "test/core_lang/test_gc_driver.jl",
    "test/core_lang/test_g1gc_safe_points.jl",
]
TARGETS_ATTR = [FW]
TARGETS = TARGETS_ENGINE
W = "src/pl-wam.jl"
T = "src/pl-trace.jl"

def e(id, old, new, file=W, targets=None, eq=None):
    d = dict(id=id, file=file, old=old, new=new, targets=targets or TARGETS_ENGINE)
    if eq:
        d["equivalent"] = eq
    return d

MUTANTS = [
    # ---- I_DEPART (pl-vmi.c:2074-2084)
    e("FW-D1 I_DEPART: the FR_WATCHED block is dropped, a frame watched by prolog_frame_attribute/3 reports no exit at a last call through I_DEPART (KILL fw04, fw05, fw20)",
      "        if (id_f.flags & FR_WATCHED) != 0 ",
      "        if false && (id_f.flags & FR_WATCHED) != 0 "),
    e("FW-D2 I_DEPART: an exception left by the hook is not thrown (KILL fw27 and the throw rows of an I_DEPART frame)",
      "ld.exception_term != 0 && @goto b_throw # if ( exception_term ) THROW_EXCEPTION;",
      "ld.exception_term != 0 && false # if ( exception_term ) THROW_EXCEPTION;"),
    e("FW-D3 I_DEPART: lTop is not raised over the just-pushed arguments, the hook's frames overwrite them (KILL fw04, fw05)",
      "            setLTop!(ld, ARGP.pos)                  # lTop = (LocalFrame)ARGP;",
      "            nothing                                 # lTop = (LocalFrame)ARGP;"),
    e("FW-D4 I_DEPART: lTop is not restored after the hook (KILL fw04, fw05)",
      "            setLTop!(ld, idw_q.next_environment)    # lTop = LD->query->next_environment;",
      "            nothing                                 # lTop = LD->query->next_environment;"),
    e("FW-D5 I_DEPART: next_environment is not reset to NULL (KILL by a GC after the hook: fw05; test_gc_vmi_state.jl)",
      "            idw_q.next_environment = 0              # LD->query->next_environment = NULL;",
      "            nothing                                 # LD->query->next_environment = NULL;"),
    e("FW-D6 I_DEPART: the HIDE_CHILDS line is dropped (KILL fw36: x17c is last-called, its parent's hidden is read)",
      "            id_f.flags |= FR_HIDE_CHILDS ",
      "            nothing ",),
    # ---- I_EXITQUERY (pl-vmi.c:2373-2377)
    e("FW-E1 I_EXITQUERY: the FR_WATCHED block is dropped, the TOP frame of a query reports no exit (KILL fw32, fw33)",
      "        if (ld.frames[FR].flags & FR_WATCHED) != 0  # if ( ison(FR, FR_WATCHED) )",
      "        if false && (ld.frames[FR].flags & FR_WATCHED) != 0  # if ( ison(FR, FR_WATCHED) )"),
    # ---- I_LCALL (pl-vmi.c:2574-2597)
    e("FW-L1 I_LCALL: the FR_WATCHED block is dropped (KILL fw01, fw02, fw06, fw13, fw34)",
      "    if (il_f.flags & FR_WATCHED) != 0 ",
      "    if false && (il_f.flags & FR_WATCHED) != 0 "),
    e("FW-L2 I_LCALL: an exception left by the hook is not thrown (KILL fw26, fw28)",
      "        ld.exception_term != 0 && @goto b_throw     # if ( exception_term ) THROW_EXCEPTION;\n        il_f = ld.frames[FR]\n",
      "        il_f = ld.frames[FR]\n"),
    e("FW-L3 I_LCALL: the first setFramePredicate is dropped, the hook sees the OLD predicate of the frame (KILL fw01: the pinned event is for q/0, the callee)",
      "    DEF = il_proc.definition\n    setFramePredicate(il_f, DEF)\n",
      "    DEF = il_proc.definition\n"),
    e("FW-L4 I_LCALL: the HIDE_CHILDS line is dropped (KILL fw36: x17 is last-called, the parent's hidden is read)",
      "        il_f.flags |= FR_HIDE_CHILDS ",
      "        nothing "),
    # ---- I_TCALL and tcall_watched (pl-vmi.c:2604-2631)
    e("FW-T1 I_TCALL: a watched frame does not go to tcall_watched (KILL fw07, fw08)",
      "(ld.frames[FR].flags & FR_WATCHED) != 0 && @goto tcall_watched",
      "false && @goto tcall_watched"),
    e("FW-T2 tcall_watched: an exception left by the hook is not thrown (KILL fw28: the throwing hook of a p4 iteration)",
      "    ld.exception_term != 0 && @goto b_throw         # if ( exception_term ) THROW_EXCEPTION;\n    tcallSetNextFrameFlags(ld.frames[FR])\n",
      "    tcallSetNextFrameFlags(ld.frames[FR])\n"),
    e("FW-T3 tcall_watched: the hook runs AFTER the flags are reset, the FR_NOTIFY of the frame is gone and no event is reported (KILL fw07, fw08)",
      "    @label tcall_watched\n    @SAVE_REGISTERS(QID)\n    frameFinished(ld, FR, FINISH_EXIT)              # frameFinished(FR, FINISH_EXIT);\n    @LOAD_REGISTERS(QID)\n    ld.exception_term != 0 && @goto b_throw         # if ( exception_term ) THROW_EXCEPTION;\n    tcallSetNextFrameFlags(ld.frames[FR])\n    ld.frames[FR].clause = nothing\n",
      "    @label tcall_watched\n    tcallSetNextFrameFlags(ld.frames[FR])\n    ld.frames[FR].clause = nothing\n    @SAVE_REGISTERS(QID)\n    frameFinished(ld, FR, FINISH_EXIT)              # frameFinished(FR, FINISH_EXIT);\n    @LOAD_REGISTERS(QID)\n    ld.exception_term != 0 && @goto b_throw         # if ( exception_term ) THROW_EXCEPTION;\n"),
    e("FW-T4 I_TCALL: the HIDE_CHILDS line is dropped (KILL fw36: s_tcall's recursion through I_TCALL, y17 reads its parent's hidden)",
      "        ld.frames[FR].flags |= FR_HIDE_CHILDS       #   setLocal(FR, FR_HIDE_CHILDS);\n    end\n    @goto depart_or_retry_continue\n\n    # PORT: pl-vmi.c tcall_watched",
      "        nothing                                     #   setLocal(FR, FR_HIDE_CHILDS);\n    end\n    @goto depart_or_retry_continue\n\n    # PORT: pl-vmi.c tcall_watched"),
    e("FW-H4 tcall_watched: the HIDE_CHILDS line is dropped (DEFERRED KILL: no row watches a frame that makes a last call into a hide_childs predicate)",
      "        ld.frames[FR].flags |= FR_HIDE_CHILDS       #   setLocal(FR, FR_HIDE_CHILDS);\n    end\n    @goto depart_or_retry_continue\n\n    # PORT: pl-vmi.c I_DET",
      "        nothing                                     #   setLocal(FR, FR_HIDE_CHILDS);\n    end\n    @goto depart_or_retry_continue\n\n    # PORT: pl-vmi.c I_DET",
      eq="DEFERRED KILL: owner FRAMEWATCH-test (a row `fw_run(read, ...)` over a clause that ends in a call to a predicate carrying hide_childs, reading the hidden key of the parent from inside a watched I_TCALL frame; fw35/fw36 run with no listener, so the frame is never watched)"),
    # ---- exit_watched (pl-vmi.c:3023) and the assert of 0c5db819
    e("FW-X1 exit_watched: the assert is again `FR_CAUGHT` for every frame, a watched catch/3 frame (no FR_CLEANUP) trips it (KILL fw19, fw20, fw21)",
      "@assert (ew_f.flags & FR_CLEANUP) == 0 ||\n        (ew_f.flags & FR_CAUGHT) != 0 \"exit_watched:",
      "@assert (ew_f.flags & FR_CAUGHT) != 0 \"exit_watched:"),
    # ---- prolog_frame_attribute/3 (pl-trace.c:2706): FR_NOTIFY and some keys
    e("FW-A1 prolog_frame_attribute: FR_NOTIFY is not set on the frame it reads, nothing is watched (KILL every row that logs an event: fw01, fw02, fw04-fw25)",
      "ld.frames[fr].flags |= FR_NOTIFY ",
      "nothing ",
      file=T, targets=TARGETS_ENGINE),
    e("FW-A2 prolog_frame_attribute: the `top` key is inverted (KILL fw32, fw33, fw37)",
      'f.parent != 0 ? Symbol("false") : Symbol("true")', 'f.parent != 0 ? Symbol("true") : Symbol("false")', file=T, targets=TARGETS_ATTR),
    e("FW-A3 prolog_frame_attribute: the `skipped` key is inverted (KILL fw37)",
      '(f.flags & FR_SKIPPED) != 0 ? Symbol("true") : Symbol("false")', '(f.flags & FR_SKIPPED) != 0 ? Symbol("false") : Symbol("true")', file=T, targets=TARGETS_ATTR),
    e("FW-A4 prolog_frame_attribute: the `hidden` key is inverted (KILL fw35, fw36, fw37)",
      'isDebugFrame(ld, fr, 0) ? Symbol("false") : Symbol("true")', 'isDebugFrame(ld, fr, 0) ? Symbol("true") : Symbol("false")', file=T, targets=TARGETS_ATTR),
    e("FW-A5 prolog_frame_attribute: the `has_alternatives` key is inverted (KILL fw37)",
      'hasAlternativesFrame(ld, fr) ? Symbol("true") : Symbol("false")', 'hasAlternativesFrame(ld, fr) ? Symbol("false") : Symbol("true")', file=T, targets=TARGETS_ATTR),
    e("FW-A6 prolog_frame_attribute: argument(0) is no domain error (KILL fw37: the keys argument(0) and argument(-1))",
      "argn < 1 && return PL_error", "argn < 0 && return PL_error", file=T, targets=TARGETS_ATTR),
    e("FW-A7 prolog_frame_attribute: parent_goal accepts a frame whose arguments did not all unify (KILL fw37: k18(other, _) against the frame k18(arg_one, g(x)))",
      "if i == garity ", "if true ", file=T, targets=TARGETS_ATTR),
    e("FW-A8 prolog_frame_attribute: the parent key does not clear the frame's variables (KILL by fw37 or SURVIVES: the writer expects a survivor only if no row reads a parent's void variables)",
      "        clear_frame_vars(ld, parent)\n        PL_put_frame(ld, result, parent)\n",
      "        PL_put_frame(ld, result, parent)\n", file=T, targets=TARGETS_ATTR),    e("FW-A9 prolog_frame_attribute: the `clause` key also hands out the clause of a goal-clause frame (KILL fw40: the frame of a meta-called control goal answers `noclause` in swipl; here instance/2 on that reference answers `inst_failed`)",
      "def !== gd.procedures_dc_call_prolog0.definition &&\n            def !== gd.procedures_dcall1.definition\n",
      "def !== gd.procedures_dc_call_prolog0.definition\n", file=T, targets=TARGETS_ATTR),
    e("FW-A10 prolog_frame_attribute: the `clause` key always fails (KILL fw39: the frame of a user clause hands out a reference, instance/2 answers its clause)",
      "if (def.flags & P_FOREIGN) == 0 && cl !== nothing &&\n",
      "if false && cl !== nothing &&\n", file=T, targets=TARGETS_ATTR),
]
