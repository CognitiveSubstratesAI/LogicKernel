# ORIGINAL: FLIAPI's fourth mutant list — no swipl-devel counterpart.
# tools/mutants/FLIAPID.py — rows for the pl-fli.c functions FLI-S06E wrote: PL_cvt_set_encoding, PL_cvt_o_address, linkValG, bindConsVal,
# bArgVar, globalizeTermRef (all in src/pl-fli.jl, each `old` counted once there: a text count, no Julia). Aimed by test_fli_api1_cells.jl.
# The three link wrappers' callers (PL_cons_list and its siblings, PL_strip_module_ex, the A_ADD_FC cell) are also covered by the files below.
TS = [
    "test/core_lang/test_fli_api1_cells.jl",
    "test/core_lang/test_fli7_wb.jl",
    "test/core_lang/test_fli8_wb.jl",
    "test/core_lang/test_fli9_wb.jl",
    "test/core_lang/test_fli10_wb.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_fli_left8_wb.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/foreign/test_put_dict_leftrows15.jl",
    "test/core_lang/test_fli_unify_cells.jl",
]
TARGETS = list(dict.fromkeys(TS))
F = "src/pl-fli.jl"
MUTANTS = [
    dict(id='FLIAPID-E1 PL_cvt_set_encoding refuses REP_MB (aimed by PL_cvt_set_encoding: REP_MB is set and read back)', file=F, targets=TS,
         old='enc == REP_UTF8 || enc == REP_MB',
         new='enc == REP_UTF8 || false'),
    dict(id='FLIAPID-E2 PL_cvt_set_encoding stores REP_UTF8 whatever it was given (aimed by PL_cvt_set_encoding: REP_ISO_LATIN_1 read back)', file=F, targets=TS,
         old='_sp_encoding[] = UInt32(enc)',
         new='_sp_encoding[] = REP_UTF8'),
    dict(id='FLIAPID-E3 PL_cvt_set_encoding accepts any value (aimed by PL_cvt_set_encoding: 7 and REP_UTF8|REP_MB refused)', file=F, targets=TS,
         old='enc == REP_UTF8 ||',
         new='true ||'),
    dict(id='FLIAPID-A1 PL_cvt_o_address unifies the address plus one (aimed by PL_cvt_o_address: 4096 against 4096)', file=F, targets=TS,
         old='PL_unify_pointer(ld, p, address)',
         new='PL_unify_pointer(ld, p, address + 1)'),
    dict(id='FLIAPID-L1 linkValG stores nothing (aimed by linkValG: term reference t + 2 reads the atom a)', file=F, targets=TS,
         old='_slot_link_loc!(ld, i, loc)',
         new='nothing'),
    dict(id='FLIAPID-L2 bindConsVal lays in the next slot (aimed by bindConsVal: the atom a, then a reference)', file=F, targets=TS,
         old='_cell_link!(ld, to, p)',
         new='_cell_link!(ld, to, p + 1)'),
    dict(id='FLIAPID-L3 bArgVar lays in the next slot (aimed by bArgVar: the atom word, then a reference)', file=F, targets=TS,
         old='_cell_link_lower!(ld, ap, vp)',
         new='_cell_link_lower!(ld, ap, vp + 1)'),
    dict(id='FLIAPID-G1 globalizeTermRef fails (aimed by globalizeTermRef: answers true)', file=F, targets=TS,
         old='return true                                         # isVar(*p): never',
         new='return false                                        # isVar(*p): never'),
]
