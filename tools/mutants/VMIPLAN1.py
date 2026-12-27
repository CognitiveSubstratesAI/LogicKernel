# ORIGINAL: VMIPLAN1 piece A's mutant list (VMIA1/VMIA2) — no swipl-devel counterpart.
# tools/mutants/VMIPLAN1.py — the mutation battery of piece A of lk-channel evidence/VMIPLAN1/plan.md: the `vmi_builtin=false`
# branches of pl-vmi.c (swipl-devel 18168e629eab) B_EQ_VV, B_EQ_VC, B_NEQ_VV, B_NEQ_VC, debug_eq_vv, debug_neq_vv, I_FAIL, I_TRUE,
# C_FASTCOND, A_ADD_FC, and arg3_fast's flag test (B_ARG_CF/VF); since VMIB1 piece B's I_VAR, I_NONVAR, TYPE_TEST (I_INTEGER ..
# I_CALLABLE) and debug_pred1 (m13-m25). Run ONCE, in CI (.github/workflows/mutation.yml). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`, and `targets`.
# Killed by test/core_lang/test_vmiplan1_swipl.jl (rows named in each id's KILL: inf_* count the inferences the flag-off call adds,
# g_*/o_* run one goal with the flag true/false, g_d*/o_d* read the depth a called predicate's frame reaches).
# The `old` strings were written before `tools/warm.sh fmt` ran (the coding agent had no daemon): RE-FIT any that fmt rewraps.
# Plan section 4 adapted (each with its reason): m02 copies argument 1 into argument 2 instead of skipping the store (a skipped store
# leaves a stale slot word for ==/2 to read: an internal error, not a verdict); m04 calls ==/2 in B_NEQ_VC (swapping \==/2's
# arguments gives the same answer: equivalent); m08 negates the constant; m09 passes B to is/2 instead of A's fresh variable (a
# dropped `globaliseFirstVar` leaves a stale slot word, as m02); m11 replaces I_TRUE's flag test (one site per mutant).
# LOOP WATCH (read, not run): m01 and m06 change every call of their instruction while the flag is TRUE (m01) or false (m06); each
# called predicate is a foreign one (==/2, fail/0), so the run ends with a verdict. Piece B: m13/m18 call var/1 / nonvar/1 for every
# I_VAR / I_NONVAR while the flag is TRUE, m22 integer/1 for every TYPE_TEST while it is false; all foreign, each call ends.
# Piece B leaves out I_RATIONAL's name swapped for integer (no rational that is not an integer among the rows: the reader's
# rational syntax is not exercised here) and a wrong source slot in debug_pred1 (a frame header word read as an argument: an
# internal error, not a verdict, as m02's reason).
# Piece C (VMIC2, m26-m37): `LD->slow_unify`, the cached field updateAlerted sets (pl-wam.c:216-220), its refresh points
# (debugmode, setOccursCheck) and the seven body unification sites that read it; killed by the inf_su*/so*/sv*/sd* rows. Every
# slow path calls =/2 (a foreign predicate) and every fast path is the inline unify: each mutant ends with a verdict. TARGETS
# add the ten test files that store `occurs_check` directly and then run `updateAlerted` (TOCC).
# Piece D (VMID3, m38-m51): the profiler hooks of the VM (VMID1; pl-wam.c updateAlerted newChoice, pl-vmi.c depart_or_retry_continue
# depart_alerted exit_continue exit_det_error exit_watched exit_profile I_EXITQUERY S_VIRGIN i_metacall_common b_failed, swipl-devel
# 18168e629eab). Killed by the p_m*/p_after rows of test_vmiplan1_swipl.jl's `_VP_*` testset (evidence/VMID2: program, driver,
# swipl 10.1.20 output). TARGETS (D-0238): only a test that sets `ld.profile.active` runs the mutated branches with an effect: the
# test file itself and test_prof_swipl.jl (it sets `ld.profile.active` by hand); every other file runs these labels with the profiler
# inactive, where each mutant is the identity (the mutated line is under `Profile()` or ALERT_PROFILE). The KILL names are the
# EXPECTED killing cases (a prediction from reading the program, not a run). Left out: call_internal_det_foreign's `!LD->profile.active`
# test (no profiled case calls a `$`-named foreign predicate), PL_open_query's top-frame profCall (it shows only as the
# `$c_call_prolog` caller entries; a candidate for the first battery read).
# TARGETS (audit D-0238): every test file that runs the mutated code with the flag false (it sets `vmi_builtin`, calls debug/0,
# sets the `debug` flag or calls `debugmode`) or, for m01/m12, with it true over clauses holding ==/arg/3 goals.
TS = ["test/core_lang/test_vmiplan1_swipl.jl"]
TFLAG = [
    "test/core_lang/test_arg_body_swipl.jl",
    "test/core_lang/test_debug_flag_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_det_ssu_swipl.jl",
    "test/core_lang/test_notrace_swipl.jl",
    "test/core_lang/test_top1b_swipl.jl",
    "test/core_lang/test_q10_swipl.jl",
]
TBODY = ["test/core_lang/test_head_unify_swipl.jl", "test/core_lang/test_rules_swipl.jl"]
TOCC = [
    "test/core_lang/test_builtins_cells.jl",
    "test/core_lang/test_catch_swipl.jl",
    "test/core_lang/test_occurs_cells.jl",
    "test/core_lang/test_unifiable_cells.jl",
    "test/core_lang/test_zero_exports.jl",
    "test/db/test_clause_swipl.jl",
    "test/db/test_retract_swipl.jl",
    "test/foreign/test_builtins_swipl.jl",
    "test/foreign/test_query.jl",
]   # with test_head_unify_swipl.jl (in TBODY): the ten files of VMIC1 item 4
OFF = TS + TFLAG
ON = TS + TFLAG + TBODY
SU = TS + TFLAG + TBODY + TOCC
PT = TS + ["test/core_lang/test_prof_swipl.jl"]   # piece D: the files that start the profiler
M21 = ["test/core_lang/test_s13mut21.jl"]   # no boot; m13, and the three profiler sites whose rows in TS see no difference
TARGETS = TS + TFLAG + TBODY + TOCC + PT[1:] + M21   # the baseline's (mutate_ci.py plan reads TARGETS)
W = "src/pl-wam.jl"
SUF = "if _slow_unify(ld)                              # if ( LD->slow_unify ): the cached field\n"
ARGPS = "        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)\n"
FLAG = "if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))\n"
ARGP0 = "        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)\n"
TTP = "tt_p = varFrameP(ld.frames[FR].base, Int(PCc[PC]))   # Word p = varFrameP(FR, (int)*PC++)\n"
IVAR = "    @label I_VAR\n    " + TTP + "    PC += 1\n    "
INONVAR = "    @label I_NONVAR\n    " + TTP + "    PC += 1\n    "
TTEST = "            " + TTP + "            PC += 1\n            "
MUTANTS = [
    dict(id="VMIPLAN1-m01 B_EQ_VV: the flag test inverted, ==/2 called with the flag true (KILL inf_vb01, o_xeqvv, every == row)",
         file=W, targets=ON,
         old=FLAG + "        if isVar(ld.slots[beq_1 + 1])",
         new=FLAG.replace("if !truePrologFlag", "if truePrologFlag") + "        if isVar(ld.slots[beq_1 + 1])"),
    dict(id="VMIPLAN1-m02 B_EQ_VC: argument 2 gets argument 1's word, not the constant (KILL o_vr07, o_xeqvc)",
         file=W, targets=OFF,
         old="        _argp_store!(ld, ARGP, beqc_c)              # *ARGP++ = c",
         new="        _slot_copy!(ld, ARGP.pos + 1, -beqc_v)"),
    dict(id="VMIPLAN1-m03 B_NEQ_VV: calls strict_equal2, not not_strict_equal2 (KILL o_vr06, o_xneqvv, inf_vb03)",
         file=W, targets=OFF,
         old="        _slot_copy!(ld, ARGP.pos + 1, bneq_2 + 1)   # *ARGP++ = linkValI(v2)\n        ARGP = _argp_add(ARGP, 1)\n        @goto debug_neq_vv",
         new="        _slot_copy!(ld, ARGP.pos + 1, bneq_2 + 1)   # *ARGP++ = linkValI(v2)\n        ARGP = _argp_add(ARGP, 1)\n        @goto debug_eq_vv"),
    dict(id="VMIPLAN1-m04 B_NEQ_VC: calls strict_equal2, not not_strict_equal2 (KILL o_xneqvc, inf_vb04, o_dneqvc10)",
         file=W, targets=OFF,
         old="        _argp_store!(ld, ARGP, bneqc_c)             # *ARGP++ = c\n        ARGP = _argp_add(ARGP, 1)\n        @goto debug_neq_vv",
         new="        _argp_store!(ld, ARGP, bneqc_c)             # *ARGP++ = c\n        ARGP = _argp_add(ARGP, 1)\n        @goto debug_eq_vv"),
    dict(id="VMIPLAN1-m05 I_FAIL: the flag-off branch never taken, no fail/0 call (KILL inf_vb17, o_dfail10, o_dfail1)",
         file=W, targets=OFF,
         old="    @label I_FAIL\n    " + FLAG,
         new="    @label I_FAIL\n    if false\n"),
    dict(id="VMIPLAN1-m06 I_TRUE: the flag-off branch calls fail/0 (KILL o_xcond, o_xeqf, inf_vb18)",
         file=W, targets=OFF,
         old='DEF = lookupProcedure(mk_sym(T, Symbol("true")), 0, MODULE_system(gd)).definition',
         new="DEF = lookupProcedure(mk_sym(T, :fail), 0, MODULE_system(gd)).definition"),
    dict(id="VMIPLAN1-m07 C_FASTCOND: the flag-off jump to C_IFTHENELSE dropped, no choice point for a called condition (KILL o_xcond, inf_vb19)",
         file=W, targets=OFF,
         old="    !truePrologFlag(ld, PLFLAG_VMI_BUILTIN) && @goto C_IFTHENELSE",
         new="    false && @goto C_IFTHENELSE"),
    dict(id="VMIPLAN1-m08 A_ADD_FC: the expression's constant negated, B + (-add) (KILL o_xadd, o_xaddf, o_xaddb)",
         file=W, targets=OFF,
         old="        ld.gstack[af_e + 2] = consInt(af_add)",
         new="        ld.gstack[af_e + 2] = consInt(-af_add)"),
    dict(id="VMIPLAN1-m09 A_ADD_FC: is/2's first argument is B, not A's fresh variable (KILL o_xadd, o_xaddf, o_xaddb)",
         file=W, targets=OFF,
         old="        _slot_copy!(ld, ARGP.pos + 1, af_rp + 1)",
         new="        _slot_copy!(ld, ARGP.pos + 1, af_vi)"),
    dict(id="VMIPLAN1-m10 debug_eq_vv: setNextFrameFlags omitted, the called ==/2 frame keeps a stale level (KILL o_deqvv10, o_deqvv1)",
         file=W, targets=OFF,
         old="    DEF = gd.procedures_strict_equal2.definition    # DEF = GD->procedures.strict_equal2->definition\n    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])\n",
         new="    DEF = gd.procedures_strict_equal2.definition    # DEF = GD->procedures.strict_equal2->definition\n"),
    dict(id="VMIPLAN1-m11 I_TRUE: the branch reads occurs_check, not vmi_builtin (KILL inf_vb18, inf_vb19, o_dtrue10)",
         file=W, targets=ON,
         old="    @label I_TRUE\n    " + FLAG,
         new="    @label I_TRUE\n    if ld.prolog_flag_occurs_check != OCCURS_CHECK_FALSE\n"),
    dict(id="VMIPLAN1-m12 arg3_fast: the flag test removed, always the inline route (KILL inf_vb26, inf_vb27; test_arg_body inf_cf)",
         file=W, targets=ON,
         old="if a3_k == DU_WORD && _is_gcompound(a3_w) && truePrologFlag(ld, PLFLAG_VMI_BUILTIN)",
         new="if a3_k == DU_WORD && _is_gcompound(a3_w)"),
    # ---- piece B (VMIB1): I_VAR, I_NONVAR, TYPE_TEST, debug_pred1
    dict(id="VMIPLAN1-m13 I_VAR: the flag test inverted, var/1 called with the flag true (KILL test_s13mut21.jl: the inferences)",
         file=W, targets=M21,
         old=IVAR + FLAG,
         new=IVAR + FLAG.replace("if !truePrologFlag", "if truePrologFlag")),
    dict(id="VMIPLAN1-m14 I_VAR: the flag-off branch never taken, no var/1 call (KILL inf_vb05, inf_vf05, o_dvar10, o_dvar1)",
         file=W, targets=OFF,
         old=IVAR + FLAG,
         new=IVAR + "if false\n"),
    dict(id="VMIPLAN1-m15 I_VAR: the flag-off branch calls nonvar/1 (KILL o_tvar, o_xvcond, o_xfv, o_xattv)",
         file=W, targets=OFF,
         old="        dp1_f = :var                                # VMH_GOTO(debug_pred1, FUNCTOR_var1, p)",
         new="        dp1_f = :nonvar"),
    dict(id="VMIPLAN1-m16 I_NONVAR: the flag-off branch calls var/1 (KILL o_tnonvar, o_vr04)",
         file=W, targets=OFF,
         old="        dp1_f = :nonvar                             # VMH_GOTO(debug_pred1, FUNCTOR_nonvar1, p)",
         new="        dp1_f = :var"),
    dict(id="VMIPLAN1-m17 I_NONVAR: the flag-off branch never taken, no nonvar/1 call (KILL inf_vb06, inf_vf06)",
         file=W, targets=OFF,
         old=INONVAR + FLAG,
         new=INONVAR + "if false\n"),
    dict(id="VMIPLAN1-m18 I_NONVAR: the flag test inverted, nonvar/1 called with the flag true (KILL inf_vb06, inf_vf06)",
         file=W, targets=ON,
         old=INONVAR + FLAG,
         new=INONVAR + FLAG.replace("if !truePrologFlag", "if truePrologFlag")),
    dict(id="VMIPLAN1-m19 debug_pred1: setNextFrameFlags omitted, the called type test's frame keeps a stale level (KILL o_dint10, o_dvar10, o_dcall1)",
         file=W, targets=OFF,
         old="    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])\n    DEF = lookupProcedure(mk_sym(T, dp1_f), 1, MODULE_system(gd)).definition",
         new="    DEF = lookupProcedure(mk_sym(T, dp1_f), 1, MODULE_system(gd)).definition"),
    dict(id="VMIPLAN1-m20 debug_pred1: the predicate looked up with arity 0 (KILL every o_t* row, inf_vb05-vb15)",
         file=W, targets=OFF,
         old="lookupProcedure(mk_sym(T, dp1_f), 1, MODULE_system(gd))",
         new="lookupProcedure(mk_sym(T, dp1_f), 0, MODULE_system(gd))"),
    dict(id="VMIPLAN1-m21 TYPE_TEST: the flag-off branch never taken, the nine tests inline (KILL inf_vb07-vb15, inf_vf07, o_dint10, o_dint1)",
         file=W, targets=OFF,
         old=TTEST + FLAG,
         new=TTEST + "if false\n"),
    dict(id="VMIPLAN1-m22 TYPE_TEST: the functor argument ignored, integer/1 called for every test (KILL o_tfloat, o_tatom, o_tstring, o_tcallable)",
         file=W, targets=OFF,
         old="                dp1_f = $functor                            # VMH_GOTO(debug_pred1, functor, p)",
         new="                dp1_f = :integer"),
    dict(id="VMIPLAN1-m23 I_CALLABLE: the flag-off branch calls compound/1 (KILL o_tcallable)",
         file=W, targets=OFF,
         old="@TYPE_TEST(:callable, _isCallable_p)",
         new="@TYPE_TEST(:compound, _isCallable_p)"),
    dict(id="VMIPLAN1-m24 I_FLOAT: the flag-off branch calls number/1 (KILL o_tfloat)",
         file=W, targets=OFF,
         old="@TYPE_TEST(:float, _isFloat_p)",
         new="@TYPE_TEST(:number, _isFloat_p)"),
    dict(id="VMIPLAN1-m25 I_STRING: the flag-off branch calls atom/1 (KILL o_tstring, inf_vb13 stays 1: the answer row decides)",
         file=W, targets=OFF,
         old="@TYPE_TEST(:string, _isString_p)",
         new="@TYPE_TEST(:atom, _isString_p)"),
    dict(id="VMIPLAN1-m26 updateAlerted: the vmi_builtin disjunct dropped, debug/0 leaves slow_unify false (KILL inf_su01, inf_su02, inf_su05-su08)",
         file=W, targets=SU,
         old="if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN) ||   # if ( !truePrologFlag(PLFLAG_VMI_BUILTIN) ||",
         new="if false ||   # if ( !truePrologFlag(PLFLAG_VMI_BUILTIN) ||"),
    dict(id="VMIPLAN1-m27 updateAlerted: the occurs_check disjunct dropped (KILL inf_so01, inf_so02)",
         file=W, targets=SU,
         old="ld.prolog_flag_occurs_check != OCCURS_CHECK_FALSE  #      ld->prolog_flag.occurs_check != OCCURS_CHECK_FALSE )",
         new="false  #      ld->prolog_flag.occurs_check != OCCURS_CHECK_FALSE )"),
    dict(id="VMIPLAN1-m28 _slow_unify reads the two flags live, not the cached field (KILL inf_vb20, inf_sd01)",
         file=W, targets=SU,
         old="_slow_unify(ld::PL_local_data)::Bool = ld.slow_unify",
         new="_slow_unify(ld::PL_local_data)::Bool = !truePrologFlag(ld, PLFLAG_VMI_BUILTIN) || ld.prolog_flag_occurs_check != OCCURS_CHECK_FALSE"),
    dict(id="VMIPLAN1-m29 _slow_unify reads occurs_check alone, the pre-VMIC1 test (KILL inf_su01, inf_su02, inf_sv01, inf_sd01)",
         file=W, targets=SU,
         old="_slow_unify(ld::PL_local_data)::Bool = ld.slow_unify",
         new="_slow_unify(ld::PL_local_data)::Bool = ld.prolog_flag_occurs_check != OCCURS_CHECK_FALSE"),
    dict(id="VMIPLAN1-m30 setOccursCheck: no updateAlerted after the store (KILL inf_so01, inf_so02, inf_sv01)",
         file="src/os/pl-prologflag.jl", targets=SU,
         old="        updateAlerted(ld)                           # { updateAlerted(LD);\n",
         new=""),
    dict(id="VMIPLAN1-m31 B_UNIFY_FF: the slow branch never taken (KILL inf_su08)",
         file=W, targets=SU,
         old=SUF + "        buff_w = _slot_new_var!(ld, buff_2 + 1)",
         new="if false\n        buff_w = _slot_new_var!(ld, buff_2 + 1)"),
    dict(id="VMIPLAN1-m32 B_UNIFY_FV: the slow branch never taken (KILL inf_su02, inf_su05, inf_su07)",
         file=W, targets=SU,
         old=SUF + "        _slot_new_var!(ld, bufv_f + 1)",
         new="if false\n        _slot_new_var!(ld, bufv_f + 1)"),
    dict(id="VMIPLAN1-m33 B_UNIFY_VV: the slow branch never taken (KILL inf_su01, inf_su02, inf_su06, inf_so01, inf_sv01, inf_sd01)",
         file=W, targets=SU,
         old=SUF + "        if isVar(ld.slots[buvv_1 + 1])",
         new="if false\n        if isVar(ld.slots[buvv_1 + 1])"),
    dict(id="VMIPLAN1-m34 B_UNIFY_FC: the slow branch never taken (KILL inf_su06)",
         file=W, targets=SU,
         old=SUF + "        @ENSURE_GLOBAL_SPACE(1, :B_UNIFY_FC)",
         new="if false\n        @ENSURE_GLOBAL_SPACE(1, :B_UNIFY_FC)"),
    dict(id="VMIPLAN1-m35 B_UNIFY_VC: the slow branch never taken (KILL inf_su07)",
         file=W, targets=SU,
         old=SUF + "        if isVar(ld.slots[buvc_k + 1])",
         new="if false\n        if isVar(ld.slots[buvc_k + 1])"),
    dict(id="VMIPLAN1-m36 unify_var_cont: SLOW_UNIFY always false, B_UNIFY_VAR/FIRSTVAR .. B_UNIFY_EXIT inline (KILL inf_su05, inf_su08)",
         file=W, targets=SU,
         old="    SLOW_UNIFY = _slow_unify(ld)                    # if ( (SLOW_UNIFY=LD->slow_unify) )",
         new="    SLOW_UNIFY = false"),
    dict(id="VMIPLAN1-m37 debugmode: no updateAlerted after the mode change, debug/0 leaves slow_unify false (KILL inf_su01, inf_su02, inf_su05-su08)",
         file="src/pl-trace.jl", targets=SU,
         old="        ld.debugstatus_debugging = doit                     # debugstatus.debugging = doit\n        updateAlerted(ld)\n",
         new="        ld.debugstatus_debugging = doit                     # debugstatus.debugging = doit\n"),
    dict(id='VMIPLAN1-m38 updateAlerted: ALERT_PROFILE never set, no depart_alerted for a profiled run (KILL every profiled p_m* row)', file=W, targets=PT,
             old='    ld.profile.active != PROF_INACTIVE && (mask |= ALERT_PROFILE)   # if ( ld->profile.active ) mask |= ALERT_PROFILE;\n',
             new=''),
    dict(id='VMIPLAN1-m39 depart_or_retry_continue: the alert mask lacks ALERT_PROFILE (KILL every profiled p_m* row)', file=W, targets=PT,
             old='ALERT_SIGNAL | ALERT_PROFILE | ALERT_DEPTHLIMIT | ALERT_INFERENCELIMIT |\n            ALERT_UNDO',
             new='ALERT_SIGNAL | ALERT_DEPTHLIMIT | ALERT_INFERENCELIMIT |\n            ALERT_UNDO'),
    dict(id='VMIPLAN1-m40 depart_alerted: no profCall, the frame gets no node (KILL every profiled p_m* row)', file=W, targets=PT,
             old='    if ld.profile.active != PROF_INACTIVE           # Profile(FR->prof_node = profCall(DEF));\n        ld.frames[FR].prof_node = profCall(ld, DEF)\n    end\n',
             new=''),
    dict(id='VMIPLAN1-m41 exit_continue: never goes to exit_profile, exits are not counted (KILL p_m2 classic/true, p_m1, p_m3, p_m4)', file=W, targets=PT,
             old='        @goto exit_profile                          # VMH_GOTO(exit_profile);\n',
             new='        @goto next_instruction\n'),
    dict(id="VMIPLAN1-m42 exit_det_error: goes to next_instruction, not exit_profile (KILL p_m6 classic/true: p_dd's exits)", file=W, targets=PT,
             old='    @goto exit_profile                              # VMH_GOTO(exit_profile)\n',
             new='    @goto next_instruction\n'),
    dict(id='VMIPLAN1-m43 exit_profile: no profResumeParent, only the jump (KILL p_m2, p_m6 and every exit row)', file=W, targets=PT,
             old='    @label exit_profile\n    if ld.profile.active != PROF_INACTIVE           # Profile(profResumeParent(FR->prof_node));\n        profResumeParent(ld, ld.frames[FR].prof_node)\n    end\n',
             new='    @label exit_profile\n'),
    dict(id="VMIPLAN1-m44 exit_watched: no profResumeParent before frameFinished (KILL test_s13mut21.jl: the goal after a watched frame)", file=W, targets=M21,
             old='    if ld.profile.active != PROF_INACTIVE           # Profile(profResumeParent(FR->prof_node));\n        profResumeParent(ld, ld.frames[FR].prof_node)\n    end\n    @SAVE_REGISTERS(QID)\n    frameFinished(ld, ew_leave, FINISH_EXIT)',
             new='    @SAVE_REGISTERS(QID)\n    frameFinished(ld, ew_leave, FINISH_EXIT)'),
    dict(id="VMIPLAN1-m45 I_EXITQUERY: the parent's node is ignored, always resumes NULL (KILL p_m8 classic/true: the nested query's resume of with_output_to's node)", file=W, targets=PT,
             old='            profResumeParent(ld, ld.frames[eq_parent].prof_node)   # profResumeParent(parent->prof_node);',
             new='            profResumeParent(ld, 0)   # profResumeParent(parent->prof_node);'),
    dict(id='VMIPLAN1-m46 I_EXITQUERY: no profiler block at all (KILL test_s13mut21.jl: two queries of one format/2)', file=W, targets=M21,
             old='    if ld.profile.active != PROF_INACTIVE           # #ifdef O_PROFILE  if ( LD->profile.active )\n        eq_parent',
             new='    if false\n        eq_parent'),
    dict(id="VMIPLAN1-m47 newChoice: the choice point stores node 0, not LD->profile.current (KILL p_m1 classic/true: profFail's Redos)", file=W, targets=PT,
             old='    c.prof_node = ld.profile.current            # ch->prof_node = LD->profile.current (O_PROFILE)',
             new='    c.prof_node = 0'),
    dict(id='VMIPLAN1-m48 deep_backtrack: profFail dropped, a redo is not counted (KILL p_m1, p_m4, p_m6 classic/true: Redos)', file=W, targets=PT,
             old='    if ld.profile.active != PROF_INACTIVE       # Profile(profFail(BFR->prof_node));\n        profFail(ld, db_c.prof_node)\n    end\n',
             new='        nothing\n'),
    dict(id="VMIPLAN1-m49 i_metacall_clause: the clause frame stores node 0, not the caller's (KILL p_m4 classic/true: call/1 of a conjunction)", file=W, targets=PT,
             old='    mc_f2.prof_node = ld.frames[FR].prof_node       # NFR->prof_node = FR->prof_node (O_PROFILE; VMID1, swipl-devel 18168e629eab)',
             new='    mc_f2.prof_node = 0'),
    dict(id='VMIPLAN1-m50 depart_or_retry_continue: FR->prof_node not cleared, a reused frame keeps a stale node (KILL p_after: an unprofiled first-time import over the data of the run before; possibly p_m5)', file=W, targets=PT,
             old='    ld.frames[FR].prof_node = 0                     # FR->prof_node = NULL (O_PROFILE; VMID1)\n',
             new=''),
    dict(id="VMIPLAN1-m51 S_VIRGIN: profSetHandle dropped, the import's node keeps the unresolved handle (KILL test_s13mut21.jl: S_VIRGIN alone on a frame with a node)", file=W, targets=M21,
             old='        if ld.frames[FR].prof_node != 0             # #ifdef O_PROFILE  if ( FR->prof_node )\n            profSetHandle(prof_node_at(ld, ld.frames[FR].prof_node)::call_node{T}, DEF)   # profSetHandle(FR->prof_node, DEF);\n        end\n',
             new=''),
]
