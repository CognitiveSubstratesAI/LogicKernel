# ORIGINAL: S13COVK's mutant list (call-site offsets outside 0..2^32-2 in pl-coverage.c's keys) — no swipl-devel counterpart.
# tools/mutants/S13COVK.py. NOT RUN YET (edit-only). The lookup path's `_cov_pc_offset` has no row: equivalent by reading, since a
# site found under the wrapped offset then fails `unify_cov` against the offset as given (src/pl-coverage.jl).
TC = "test/core_lang/test_coverage_swipl.jl"
TARGETS_C = [TC]
TA = "test/core_lang/test_compv1_swipl.jl"
TF = "test/compile/test_foratoms.jl"
TARGETS_T = [TA, TF]
M19 = "test/core_lang/test_s13mut19.jl"     # COVK-6: ta1 asks with a free argument, and under the fault the program ends before a check
TARGETS = [TC, TA, TF, M19]
C = "src/pl-coverage.jl"
MUTANTS = [
    dict(id='S13COVK-1 the offsets outside the low half all take one synthetic key (KILL t48)',
         file=C, targets=TARGETS_C,
         old='    n = length(cov.far_keys) + 1\n',
         new='    n = 1\n'),
    dict(id='S13COVK-2 the offset is read back as given, not as the address arithmetic wraps it (KILL t45, t46, t47)',
         file=C, targets=TARGETS_C,
         old='_cov_pc_offset(offset::Int)::Int = (offset << 3) >> 3\n',
         new='_cov_pc_offset(offset::Int)::Int = offset\n'),
    dict(id='S13COVK-3 the wrapped offset loses its sign (KILL t41, t44)',
         file=C, targets=TARGETS_C,
         old='_cov_pc_offset(offset::Int)::Int = (offset << 3) >> 3\n',
         new='_cov_pc_offset(offset::Int)::Int = (offset << 3) >>> 3\n'),
    dict(id="S13COVK-4 '$cov_add' keys a site by the offset as given: 2^61 and 0 are two sites (KILL t52)",
         file=C, targets=TARGETS_C,
         old='    key = _cov_new_site_key(cov, serial, pc)\n',
         new='    key = _cov_new_site_key(cov, serial, offset)\n'),
    dict(id='S13COVK-5 the object keeps the offset as given (KILL t45, t46, t47)',
         file=C, targets=TARGETS_C,
         old='cov_obj{T}(COV_PC, cref, serial, pc, 0, 0)',
         new='cov_obj{T}(COV_PC, cref, serial, offset, 0, 0)'),
    dict(id='S13COVK-6 T_ATOM reads its operand as a raw word again (KILL test_s13mut19.jl: a bound argument)',
         file='src/pl-wam.jl', targets=[M19],
         old='    tk_c = _trie_const_word(ld, PCc[PC], PCl)       # atom_t c = code2atom(*PC++)\n',
         new='    tk_c = word(PCc[PC])                            # atom_t c = code2atom(*PC++)\n'),
    dict(id='S13COVK-7 a small integer operand of T_ATOM has no word (KILL ta2)',
         file='src/pl-comp.jl', targets=TARGETS_T,
         old='    return w != 0 ? w : _word_of!(ld, lits[atom_literal(op)])\n',
         new='    return w\n'),
]
