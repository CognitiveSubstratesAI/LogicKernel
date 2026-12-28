# ORIGINAL: V9f's mutant list — no swipl-devel counterpart.
# tools/mutants/V9f.py — the mutation battery of step V9f (exceptions: catch/3, then `$/1`), run ONCE,
# at the step's close, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). The
# format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` (a mutant that must SURVIVE, with the code reason) and `targets`.
#
# V9f-a, catch/3 (MK1–MK18, MK21; MK22 dropped, see below): the new path only. V9f-b, `$/1` and `$/0` (MD1–MD22).
# Carried from V9e-1 (the meta-call): MC17 and MC19.
# THE BATTERY OF 2026-10-13 (run 38441762084, 44 mutants): 37 caught; MK6 and MK11 survived for want
# of a test (now killed: test_query.jl among the targets; t30); MK2, MK13, MD22 and MC19 survived and
# are recorded equivalent, each with its code reason; MC17's old equivalence was refuted (caught).
#
# The targets, smallest first (a run started by a push to `mutants/V9f` reads them from here).
TARGETS = [
    "test/foreign/test_query.jl",
    "test/core_lang/test_catch_swipl.jl",
    "test/core_lang/test_det_swipl.jl",
    "test/compile/test_body_code_swipl.jl",
]
W = "src/pl-wam.jl"
C = "src/pl-comp.jl"
F = "src/pl-fli.jl"
P = "src/pl-prims.jl"
A = "src/pl-attvar.jl"
E = "src/pl-ext.jl"
R = "src/pl-error.jl"
MUTANTS = [
    # ── findCatcher ──
    dict(id="MK1 findCatcher ignores FR_CAUGHT (a ball from the recovery is caught by the same catch/3)", file=W,
         old='''            (f.flags & FR_CAUGHT) == 0 &&               # not thrown from recover''',
         new='''            true &&'''),                    # kill: t22 (rg/2's clause choice keeps `fr <= ch` true)
    dict(id="MK2 findCatcher ignores `fr <= ch` (the call port of catch/3)", file=W,
         old='''            f.base <= chpos                              # not call-port of catch/3''',
         new='''            true'''),   # kill: test_catch_swipl.jl `mk2` (prolog_cut_to/1 cuts the inner CHP_CATCH while its frame is an ancestor; the outer catch/3 answers outer(x), the mutant caught(x)) and the named testset (MK2). SURVIVED the battery of 2026-10-13: its equivalence text predated '$cut' (LB4 b2).
    dict(id="MK3 findCatcher does not set FR_CAUGHT on a match", file=W,
         old='''                PL_put_term(ld, ld.exception_term, ex)
                f.flags |= FR_CAUGHT
                return fr''',
         new='''                PL_put_term(ld, ld.exception_term, ex)
                return fr'''),                      # kill: t22
    dict(id="MK4 findCatcher runs with the exception pending (no saveWakeup)", file=A,
         old='''            _slot_copy!(ld, s + 1, ld.exception_term + 1)   # *valTermRef(s) = *valTermRef(exception_term)
            ld.exception_term = 0
''',
         new='''            _slot_copy!(ld, s + 1, ld.exception_term + 1)   # *valTermRef(s) = *valTermRef(exception_term)
'''),   # kill: the occurs_check testset (t24)
    dict(id="MK5 an exception from the catcher's unification does not become the ball", file=W,
         old='''            elseif ld.exception_term != 0               # Exception from PL_unify()
                PL_put_term(ld, ex, ld.exception_term)
            end''',
         new='''            end'''),                        # kill: the occurs_check testset (t24, t25)
    dict(id="MK6 restoreWakeup does not make the saved exception pending again", file=A,
         old='''                elseif (state.flags & WAKEUP_STATE_SKIP_EXCEPTION) == 0
                    restore_exception(ld, p)''',
         new='''                elseif false
                    restore_exception(ld, p)'''),   # kill: test/foreign/test_query.jl (a ball passed on,
    # PL_Q_PASS_EXCEPTION, is pending after the query). SURVIVED the first battery (2026-10-13):
    # that file was not among the targets, and with `exception_term` 0 the ball is written to and
    # read from term reference 0 — every catch still "works".
    # ── b_throw_unwind / b_throw_resume ──
    dict(id="MK7 b_throw_unwind does not stop at the catcher", file=W,
         old='''    while FR != 0 && (bt_catchfr == 0 || ld.frames[FR].base > ld.frames[bt_catchfr].base)\n        ld.environment_frame = FR''',
         new='''    while FR != 0 && (true || ld.frames[FR].base > ld.frames[bt_catchfr].base)\n        ld.environment_frame = FR'''),
    dict(id="MK8 b_throw_resume does not unify the catcher again", file=W,
         old='''        PL_unify(ld, argFrameP(br_base, 1), ld.exception_term)      # re-unify''',
         new='''        nothing'''),                        # kill: t1 (E unbound)
    dict(id="MK9 the recover goal runs above lTop = argFrameP(FR, 5)", file=W,
         old='''        setLTop!(ld, argFrameP(br_base, 3))                         # above the catch/3''',
         new='''        setLTop!(ld, argFrameP(br_base, 5))'''),   # kill: cp4 (the recover goal's frame position)
    dict(id="MK10 findCatchExit answers catch/3's first code (the goal is called again after the recovery)", file=W,
         old='''    return Code{T}(cl.codes, cl.literals, n)''',
         new='''    return Code{T}(cl.codes, cl.literals, 1)'''),
    dict(id="MK11 the catcher branch does not clear the exception", file=W,
         old='''        resumeAfterException(ld, true, bt_outofstack)
        @LOAD_REGISTERS(QID)
        br_cq.next_environment = 0''',
         new='''        resumeAfterException(ld, false, bt_outofstack)
        @LOAD_REGISTERS(QID)
        br_cq.next_environment = 0'''),                      # kill: t30 (added after the first battery, where it
    # SURVIVED: every recover goal was a FOREIGN predicate, whose success clears a pending exception)
    # ── I_EXITCATCH, deep_backtrack ──
    dict(id="MK12 I_EXITCATCH leaves its CHP_CATCH on the chain (the last answer not deterministic)", file=W,
         old='''            ld.BFR = ld.choices[iec_b].parent       # BFR = bfr->parent
            ld.choices[iec_b].unlinked = true''',
         new='''            ld.choices[iec_b].unlinked = true'''),
    dict(id="MK13 I_EXITCATCH does not mark the record unlinked (the pool check)", file=W,
         old='''            ld.BFR = ld.choices[iec_b].parent       # BFR = bfr->parent
            ld.choices[iec_b].unlinked = true''',
         new='''            ld.BFR = ld.choices[iec_b].parent       # BFR = bfr->parent''',
         # SURVIVED the battery of 2026-10-13; recorded equivalent:
         equivalent="src/pl-wam.jl:5206 (I_EXITCATCH): the record is taken out of the chain only when it is the newest choice point, and catch/3's one clause is `I_ENTER I_CATCH I_EXITCATCH I_EXIT`: the next instruction is the frame's deterministic exit, whose lowerLTop!(frame base) drops the record (it lies at argFrameP(FR, 3)). No instruction and no answer comes between, so nothing can read the mark; it is kept for the pools' invariant (a record off the chain is marked)."),
    dict(id="MK14 deep_backtrack has no CHP_CATCH case", file=W,
         old='''    elseif db_c.type == CHP_CATCH                   # catch/3 & setup_call_cleanup/3''',
         new='''    elseif false'''),
    # ── the compiler, the predicates, the ball ──
    dict(id="MK15 `$catch` compiles to I_CATCH alone", file=C,
         old='''            Output_0!(ci, I_CATCH)
            Output_0!(ci, I_EXITCATCH)''',
         new='''            Output_0!(ci, I_CATCH)'''),
    dict(id="MK16 I_CATCH decompiles to `true`", file=C,
         old='''            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\\$catch"))))
''',
         new='''            push!(di.argp, _atom_word!(ld, mk_sym(T, :true)))
'''),
    dict(id="MK17 true/0 the predicate fails", file=P,
         old='''pl_true(ld::PL_local_data{T}) where {T} = FTRUE''',
         new='''pl_true(ld::PL_local_data{T}) where {T} = FFALSE'''),
    dict(id="MK18 fail/0 the predicate succeeds", file=P,
         old='''pl_fail(ld::PL_local_data{T}) where {T} = FFALSE''',
         new='''pl_fail(ld::PL_local_data{T}) where {T} = FTRUE'''),
    # (MK19, MK20 — the ball's variable renaming — went with V9f-a's own copy routine: since the
    # copy_term merge the ball copy IS `copy_term` without sharing, whose mutants are V9g's)
    # (MK22 — copy_exception keeps the copy's trail entries — is dropped at the landing-B re-stack: the
    # copy lost its trail copy in L1e e5, `resize!(ld.trail, tt)` is gone, there is no line to mutate)
    # MK21 removed with the code it mutated (6dbe7952); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # ── V9f-b: `$/1`, `$/0` (kill tests: test_det_swipl.jl unless said) ──
    dict(id="MD1 I_DET does not mark the frame as the one that ran `$` (FR_DETGUARD_SET)", file=W,
         old='''    ld.frames[FR].flags |= FR_DETGUARD | FR_DETGUARD_SET       # set(FR, FR_DETGUARD|FR_DETGUARD_SET)''',
         new='''    ld.frames[FR].flags |= FR_DETGUARD'''),      # kill: d19, d23 (`guard`)
    dict(id="MD2 I_DET sets no guard", file=W,
         old='''    ld.frames[FR].flags |= FR_DETGUARD | FR_DETGUARD_SET       # set(FR, FR_DETGUARD|FR_DETGUARD_SET)''',
         new='''    nothing'''),
    dict(id="MD3 C_DETTRUE leaves the block's choice-point record linked in the pool", file=W,
         old='''        ld.choices[cdt_ch].unlinked = true
''',
         new=''''''),                                # kill: the pools at d13's answers
    dict(id="MD4 C_DETTRUE takes every goal for deterministic", file=W,
         old='''    if cdt_parent != 0 && ld.choices[cdt_parent].base == cdt_och    # ch->parent == och''',
         new='''    if cdt_parent != 0'''),
    dict(id="MD5 C_DETTRUE reports a failure where the goal left a choice point", file=W,
         old='''    det_goal_error(ld, FR, PC - 1, :nondet)''',
         new='''    det_goal_error(ld, FR, PC - 1, :fail)'''),
    dict(id="MD6 C_DETFALSE reports a choice point where the goal failed", file=W,
         old='''    det_goal_error(ld, FR, PC - 1, :fail)''',
         new='''    det_goal_error(ld, FR, PC - 1, :nondet)'''),
    dict(id="MD7 a nondeterministic exit of a guarded frame is not checked", file=W,
         old='''    determinism_error(ld, FR, ld.BFR, :nondet)
''',
         new='''    nothing
'''),
    dict(id="MD8 a guarded frame left by failure is not reported", file=W,
         old='''     # NULL is below every choice
        leaveFrame(ld, FR)                          # LEAVE_FAILED_FRAME(FR)
        if (ld.frames[FR].flags & (FR_WATCHED | FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            @SAVE_REGISTERS(QID)
            frameFailed(ld, FR)''',
         new='''     # NULL is below every choice
        leaveFrame(ld, FR)                          # LEAVE_FAILED_FRAME(FR)
        if (ld.frames[FR].flags & (FR_WATCHED | FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            @SAVE_REGISTERS(QID)
            nothing'''),
    dict(id="MD9 S_STATIC pushes no CHP_DEBUG for a guarded frame no clause matches", file=W,
         old='''            (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            newChoice(ld, CHP_DEBUG, FR)''',
         new='''            (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            nothing'''),             # kill: `warning` — t21(c) reports twice
    dict(id="MD10 backtracking into a guarded frame's CHP_DEBUG reports nothing", file=W,
         old='''        db_rc = ssu_or_det_failed(ld, FR)''',
         new='''        db_rc = true'''),         # kill: `warning` — t21(c) reports twice
    dict(id="MD11 determinism_error: the frame a last call reused reports `guard`", file=W,
         old='''                decl = :guard_in_caller''',
         new='''                decl = :guard'''),
    dict(id="MD12 determinism_error ignores `silent`", file=W,
         old='''    a = determinism_error_flag(ld)                  # PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)
    a === :silent && return true

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        f = ld.frames[fr]''',
         new='''    a = determinism_error_flag(ld)                  # PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        f = ld.frames[fr]'''),
    dict(id="MD13 determinism_error raises under `warning`", file=W,
         old='''        if a === :warning
            gd = _query_gd(ld)''',
         new='''        if false
            gd = _query_gd(ld)'''),
    dict(id="MD14 det_goal_error ignores `silent`", file=C,
         old='''    pc_det = start_of_cdet(_query_gd(ld), cl, pc_error)
    a = determinism_error_flag(ld)                  # PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)
    a === :silent && return true''',
         new='''    pc_det = start_of_cdet(_query_gd(ld), cl, pc_error)
    a = determinism_error_flag(ld)                  # PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)'''),
    dict(id="MD15 det_goal_error decompiles a failed goal over stale frame cells", file=C,
         old='''        clearUninitialisedVarsFrame(ld, fr, cl.codes, pc_det)''',
         new='''        nothing'''),                  # kill: d38 (`q3(A,g2,g3)`)
    dict(id="MD16 start_of_cdet takes the outer block for an inner C_DETTRUE", file=C,
         old='''                        found = false                           # goto continue_outer''',
         new='''                        found = true'''),   # kill: d7, and the white-box test
    dict(id="MD17 the goal atom `$` compiles to a plain cut", file=C,
         old='''            Output_0!(ci, I_DET)''',
         new='''            Output_0!(ci, I_CUT)'''),
    dict(id="MD18 `$(Goal)` is compiled without the fresh variables of its failure exit", file=C,
         old='''        else                                                   # $(Goal)
            balanceVars((frame.vars::NTuple{3, BitVector})[1], ci.used_var, ci)''',
         new='''        else                                                   # $(Goal)
            nothing'''),                           # kill: test_body_code_swipl.jl (`$ sets a variable`)
    dict(id="MD19 the decompiler rebuilds `$(Goal)` as `\\+ Goal`", file=C,
         old='''        build_term!(di, mk_sym(T, Symbol("\\$")), 1)''',
         new='''        build_term!(di, mk_sym(T, Symbol("\\\\+")), 1)'''),
    dict(id="MD20 the goal clauses' predicate is `$call`, not upstream's `<meta-call>`", file=E,
         old='''Symbol("<meta-call>")''',
         new='''Symbol("\\$call")'''),               # kill: d32's context
    dict(id="MD21 ERR_DET_GOAL declares `guard`", file=R,
         old='''_err_atom(ld, found), _err_atom(ld, mk_sym(T, :goal))
''',
         new='''_err_atom(ld, found), _err_atom(ld, mk_sym(T, :guard))
'''),
    dict(id="MD22 frameFailed does not move lTop over the failed frame's arguments", file=W,
         old='''    setLTop!(ld, argFrameP(f.base, (f.predicate::Definition{T}).arity))

    if (f.flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0''',
         new='''    if (f.flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0''',
         # SURVIVED the battery of 2026-10-13; the row t39/t40 (V9f-kill, case B reached) does not kill it either; recorded equivalent:
         equivalent="src/pl-wam.jl:1368 (frameFailed): upstream sets lTop over the failed frame's arguments before ssu_or_det_failed/determinism_error opens its foreign frame. Case A (the frame's arguments are above lTop already: a normal call whose supervisor sets lTop, S_STATIC :6068, S_VIRGIN :5984 on a predicate's FIRST call, I_LCALL :5488-5497, depart_alerted :4628): the raise is a no-op, lTop == argFrameP(base, arity) (measured with a probe 2026-12-02 for d40 and for d39 as the first call of q6/6). Case B (REACHED, measured: an I_DEPART-reused guarded frame whose callee, q6/6, has more arguments than the clause frame holds and already has its supervisor installed, S_LIST :6156 failing without setting lTop; test_det_swipl.jl t39 after t40, mutant frameFailed saw lTop 95 = base 86 + 8 header + 1 < argend 100): the foreign frame determinism_error opens (open_foreign_frame :551, SIZEOF_FLIFRAME 6, PL_close_foreign_frame :547-559) takes POSITIONS 95..100 over the failed frame's argument slots 2..6, but a foreign frame is a record in ld.fliframes, not a slot: its term references begin above it (fli_base+6 = 101 > argend), so no argument slot is written; a probe over the whole ssu_or_det_failed (determinism_error, PL_error, the close) found ld.slots and ld.slot_values at argFrameP(base,0)+1..6 UNCHANGED, and the close restores lTop (lowerLTop!(f.base)); the unwind sets lTop per frame (b_throw_unwind :6895). Nothing observable differs: the mutant passes test_det_swipl.jl (t39/t40) 272/272. The old text's 'lTop is never below its arguments' was false for Case B (I_DEPART copies the arguments and does not set lTop). Re-open when: a term or frame reference position is pinned from inside determinism_error/PL_error after a failed S_LIST frame, or a local-stack boundary row covers the foreign frame of a determinism error (the position caveat shared with MC19)."),
    # ── carried from V9e-1 ──
    dict(id="MC17 mcall_cont does not set the next frame's flags", file=W,
         old='''    @label mcall_cont
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])''',
         new='''    @label mcall_cont
    nothing'''),
    # MC17 was declared equivalent from V9e-1 ("nothing reads the frame flags"). REFUTED by the
    # battery of 2026-10-13, as it should be: since V9f-b the guard flags ARE read
    # (determinism_error), and a meta-call frame left with a reused record's flags reports a
    # determinism error it does not have. The claim is withdrawn; the mutant is caught.
    dict(id="MC19 the stripModule failure raises lTop over the frame before THROW_EXCEPTION", file=W,
         old='''    mc_ok || @goto b_throw                          # THROW_EXCEPTION''',
         new='''    if !mc_ok
        setLTop!(ld, argFrameP(mc_nb, 1))
        @goto b_throw
    end''',
         # SURVIVED the battery of 2026-10-13 — `cp5` (test_catch_swipl.jl) does not kill it, as
         # was claimed at V9f-a; recorded equivalent:
         equivalent="src/pl-wam.jl:4833 (i_metacall_common), then b_throw: the raise moves only where b_throw opens the foreign frame of the catcher search, closed before the unwind (PL_close_foreign_frame after findCatcher). Every way out then sets lTop itself: b_throw_unwind per frame left (argFrameP(FR, arity)), b_throw_resume to argFrameP(catch/3's frame, 3) for a caught ball, or to the query's top frame's arguments. No frame position after the exception depends on lTop at the raise."),
]
