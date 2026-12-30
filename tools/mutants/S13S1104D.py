# ORIGINAL: the mutant list of S13S1104D (procedures, clauses, indexing and the run loop of swipl-devel 11.0.4) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13S1104D.py
R = "test/core_lang/test_s13s1104d_swipl.jl"
RL = "test/files/test_reload_swipl.jl"
RB = "test/db/test_reload_blocks_swipl.jl"
CR = "test/db/test_clause_ref_swipl.jl"
P1 = "test/core_lang/test_proc1_swipl.jl"
CP = "test/db/test_copy_predicate_clauses_swipl.jl"
VA = "test/core_lang/test_comp4_vmassert_swipl.jl"
VT = "test/core_lang/test_compv1_swipl.jl"
KS = "test/core_lang/test_s13keys_swipl.jl"
MG = "test/core_lang/test_s13modgc_swipl.jl"
EV = "test/core_lang/test_event_swipl.jl"
QS = "test/core_lang/test_qlfb_save2.jl"
LS = "test/core_lang/test_local_stack.jl"
AT = "test/core_lang/test_autoload_trap.jl"
DT = "test/core_lang/test_det_swipl.jl"
IX = "test/db/test_sync1110_index.jl"
JT = "test/db/test_jit.jl"
G2 = "test/core_lang/test_s13up_gc2.jl"         # upstream's tests/GC/test_module_gc.pl
UD = "test/db/test_s13up_db.jl"                  # upstream's tests/db/test_db.pl, test_jit.pl and tests/save/test_qlf.pl
UF = "test/files/test_s13up_files.jl"            # upstream's tests/unprotected/test_reload.pl
TB = "test/library/test_s13tab_swipl.jl"         # library(table), a warning with an exception pending
TC = "test/library/test_s13tab2_swipl.jl"
HO = "test/core_lang/test_s13hold_wb.jl"
TARGETS = [R, RL, RB, CR, P1, CP, VA, VT, KS, MG, EV, QS, LS, AT, DT, IX, JT, G2, UD, UF, TB, TC, HO]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m('S13S1104D-1 startReconsultFile: the supervisors stay (a12a08301; KILL reconsult:hidden_during_reload)', 'src/pl-srcfile.jl',
      '            if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0\n                freeCodesDefinition!(gd, def, true)\n            end\n',
      '', [RL, RB, UF]),
    m('S13S1104D-2 reconsultFinalizePredicate: an unchanged predicate stays marked (62bb4a49b; KILL the unchanged testset)', 'src/pl-proc.jl',
      '    clear(def, P_RELOADING)                                 # also if nothing changed\n',
      '    (r.flags & P_MODIFIED) != 0 && clear(def, P_RELOADING)\n', TARGETS),
    m('S13S1104D-3 dynamic to static does not register the erased clauses (7f5d4082f; KILL the dirty testset)', 'src/pl-proc.jl',
      '        if gd !== nothing && def.impl_clauses.erased_clauses != 0\n',
      '        if false\n', [R]),
    m('S13S1104D-4 a copied clause keeps the marks of the original (1c573f218; KILL the copy testset)', 'src/pl-proc.jl',
      '            copy_cl.flags &= ~(CL_DEF_REF | CL_ERASED | DBREF_CLAUSE | DBREF_ERASED_CLAUSE)\n',
      '            copy_cl.flags &= ~CL_DEF_REF\n', [R, CP]),
    m('S13S1104D-5 a copied clause is not counted (1c573f218; KILL copy_predicate_clauses:free_copies)', 'src/pl-proc.jl',
      '            countNewClause(gd, copy_cl)\n',
      '', [CP, UD]),
    m('S13S1104D-6 a copied clause is not in the program size (1c573f218; KILL copy_predicate_clauses:program_size)', 'src/pl-proc.jl',
      '                8 * (sizeofClause(length(copy_cl.codes)) + SIZEOF_CREF_CLAUSE)\n',
      '                0\n', [CP, UD]),
    m('S13S1104D-7 dupClause keeps the break instructions (389c44ade; KILL t_copy_breakpoint, the copy testset)', 'src/pl-comp.jl',
      '                bp.clause === clause && (dup.codes[bp.offset + 1] = bp.saved_instruction)\n',
      '', [R, UD]),
    m('S13S1104D-8 dupClause keeps HAS_BREAKPOINTS (389c44ade; KILL the copy testset)', 'src/pl-comp.jl',
      '            dup.flags &= ~HAS_BREAKPOINTS\n',
      '', [R]),
    m("S13S1104D-9 '$vm_assert'/3 tries a predicate indicator as a clause reference (b6869c094; KILL COMP4 c02, c06)", 'src/pl-comp.jl',
      '    if PL_is_dbref(gd, ld, A1)\n        rc, clref = PL_get_clref(gd, ld, A1)\n        rc == 1 || return FFALSE                                # not a clause or erased\n',
      '    rc, clref = PL_get_clref(gd, ld, A1)\n    if rc == 1\n', [R, VA, VT]),
    m("S13S1104D-10 '$vm_assert'/3 counts the codes twice (49e6c7c03; KILL vm_assert:codes)", 'src/pl-comp.jl',
      '    countNewClause(gd, cl)\n    cref = assertDefinition!',
      '    countNewClause(gd, cl)\n    ATOMIC_ADD(gd, Val(:statistics_codes), length(cl.codes))\n    cref = assertDefinition!', [KS, UD]),
    m('S13S1104D-11 a clause taken out by clause GC does not keep its definition (4695c0cc6; KILL the pinned testset)', 'src/pl-proc.jl',
      '                        LOAD_SEQ_CST(def, Val(:clause_refs)) > 0\n                        ATOMIC_ADD(def, Val(:clause_refs), 1)\n',
      '                        false\n                        ATOMIC_ADD(def, Val(:clause_refs), 1)\n', [R, MG]),
    m('S13S1104D-12 abolish leaves the modes of the arguments (31c3195e9; KILL t_abolish_modes)', 'src/pl-proc.jl',
      '                arg.meta = 0x00\n',
      '                nothing\n', [R]),
    m('S13S1104D-13 a module is collected while a clause uses one of its lingering definitions (d6b2849fc; KILL module_gc:replaced_clause_ref)', 'src/pl-modul.jl',
      '    if (@atomic m.gc_references) > 0 || hasReferencedLingeringDefinition(m)\n',
      '    if (@atomic m.gc_references) > 0\n', [R, MG, G2]),
    m('S13S1104D-14 freeLingeringDefinitions frees a definition that a clause uses (d6b2849fc; KILL the lingering testset)', 'src/pl-modul.jl',
      '        if LOAD_SEQ_CST(def, Val(:clause_refs)) > 1\n',
      '        if false\n', [R]),
    m('S13S1104D-15 retractall/1 does not tell that it ended when no clause may match (62c659eb8; KILL t_retractall_end)', 'src/pl-proc.jl',
      '                chp.cref === nothing && break           # this was the last candidate\n',
      '                chp.cref === nothing && return true\n', [R, EV]),
    m('S13S1104D-16 the module of the part is not looked at (5a0e251b8; KILL qlf:expansion_aux, the part testset of QS)', 'src/pl-qlf.jl',
      '           (pm === nothing || pm.module_ == ld.modules_source)\n',
      '           true\n', [QS, UD]),
    m('S13S1104D-17 the end of a part does not give the part around it back (5a0e251b8; KILL the part testset of QS)', 'src/pl-qlf.jl',
      '    pm === nothing || (state.part_module = pm.parent)\n',
      '', [QS]),
    m('S13S1104D-18 there is local space when lTop is above lMax (18437a273; KILL the last rows of the primitives of LS)', 'src/pl-inline.jl',
      'hasLocalSpace(ld::PL_local_data, n::Int)::Bool = ld.lMax - ld.lTop >= n\n',
      'hasLocalSpace(ld::PL_local_data, n::Int)::Bool = f_hasSpace(ld.lTop, ld.lMax, n, 1)\n', [LS]),
    # The checks at depart_alerted, I_LCALL and mcall_cont have no mutant: without one the call goes on to S_VIRGIN, which traps again with the same ball
    # pending and throws it.
    m('S13S1104D-19 an exception of the autoloader makes the predicate undefined for good (888c722f7; KILL t_retry_*, the raising hook of AT)', 'src/pl-proc.jl',
      '                ld.exception_term != 0 && return def    # the autoloader raised\n',
      '                nothing\n', [R, AT]),
    m('S13S1104D-20 S_VIRGIN goes on with the exception pending (888c722f7; KILL the conjunction with the raising hook of AT)', 'src/pl-wam.jl',
      '        ld.exception_term != 0 && @goto b_throw     # autoloader raised (SYNC 11.0.4: 888c722f7)\n        setFramePredicate(ld.frames[FR], DEF)\n',
      '        setFramePredicate(ld.frames[FR], DEF)\n', [R, AT]),
    m('S13S1104D-21 PL_open_query opens a query with the exception of the autoloader pending (888c722f7; KILL the raising hook of AT, t37 of TB, t33 of TC)', 'src/pl-wam.jl',
      '    ld.exception_term != 0 && return 0          # the autoloader raised (SYNC 11.0.4: 888c722f7)\n',
      '', [R, AT, TB, TC]),
    m('S13S1104D-22 the debug choice point reports the failure too (3a1317686; KILL t_fail_idx_warning, the reported once testset of DT)', 'src/pl-wam.jl',
      '    @SAVE_REGISTERS(QID)                        # goto next_choice\n    return _CS_BACKTRACK\nend\n',
      '    @SAVE_REGISTERS(QID)                        # goto next_choice\n'
      '    (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0 && ssu_or_det_failed(ld, FR)\n    return _CS_BACKTRACK\nend\n', [R, DT]),
    m('S13S1104D-23 a mode declared after the clauses leaves the supervisor (f633c8335; KILL jit_static:mode_change_list)', 'src/pl-proc.jl',
      '    if unbound_changed\n        reconsiderIndexes!(def)\n        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN\n',
      '    if unbound_changed\n        reconsiderIndexes!(def)\n', [RB, UD]),
    m('S13S1104D-24 no change of a mode is seen (f633c8335; KILL jit_static:mode_change)', 'src/pl-proc.jl',
      '            if (dargs[i + 1].meta == MA_VAR) != (args[i + 1].meta == MA_VAR)\n',
      '            if false\n', [RB, UD]),
    m('S13S1104D-25 retract leaves the deep indexes alone (d952e0d40; KILL jit:deep_retract, h11 and h13 of s13hold)', 'src/pl-index.jl',
      '                cl.number_of_clauses -= 0x00000001\n                cl.clause_indexes === nothing || push!(agenda, cl)\n                return nothing\n',
      '                cl.number_of_clauses -= 0x00000001\n                return nothing\n', [IX, JT, UD, HO]),
    m('S13S1104D-26 clause GC leaves the deep indexes alone (d952e0d40; KILL jit:deep_retract, h11 and h13 of s13hold)', 'src/pl-index.jl',
      '                elseif cl.clause_indexes !== nothing    # deep indexes\n                    push!(agenda, cl)\n',
      '', [IX, JT, UD, HO]),
]
