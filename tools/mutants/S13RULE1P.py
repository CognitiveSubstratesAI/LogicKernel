# ORIGINAL: S13RULE1P's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes looked at beside the C (test/core_lang/test_s13rule1p_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1p_wb.jl"
VS = "test/core_lang/test_gc_vmi_state.jl"
AL = "test/core_lang/test_arith_limits_swipl.jl"
TARGETS = [TW, VS, AL]
GD = "src/pl-gcdriver.jl"
GW = "src/pl-gcwalk.jl"
GM = "src/pl-gmp.jl"
MUTANTS = [
    dict(id="S13RULE1P-A1 B_UNIFY_VAR inside a compound passes (KILL the row of B_UNIFY_VAR)", file=GD, targets=[TW, VS],
         old="            @assert vm.adepth == 0\n        elseif op == H_FUNCTOR", new="        elseif op == H_FUNCTOR"),
    dict(id="S13RULE1P-A2 B_UNIFY_EXIT inside a compound passes (KILL the rows of B_UNIFY_EXIT, start)", file=GD, targets=[TW, VS],
         old="        elseif op == B_UNIFY_EXIT\n            @assert vm.adepth == 0\n", new=""),
    dict(id="S13RULE1P-A3 I_ENTER inside a compound passes (KILL the row of I_ENTER, start)", file=GD, targets=[TW, VS],
         old="            @assert vm.adepth == 0 || vm.adepth == GC_NO_ADEPTH\n", new=""),
    dict(id="S13RULE1P-A4 the mark walk takes B_UNIFY_EXIT inside a compound (KILL `walk(1, LK.B_UNIFY_EXIT)`)", file=GW, targets=[TW, VS],
         old="        elseif op == B_UNIFY_EXIT\n            @assert ws.adepth == 0 || ws.adepth == GC_NO_ADEPTH\n", new=""),
    dict(id="S13RULE1P-A5 the mark walk takes I_ENTER inside a compound (KILL `walk(1, LK.I_ENTER)`)", file=GW, targets=[TW, VS],
         old="            @assert ws.adepth == 0 || ws.adepth == GC_NO_ADEPTH\n            ws.adepth = 0\n", new="            ws.adepth = 0\n"),
    dict(id="S13RULE1P-G1 the size of a result is not checked (KILL the tripwire at 1007)", file=GM, targets=[TW, AL],
         old="        return gmp_check_size(ld, _mpz_limbs(r.mpz) * 8)\n", new="        return true\n"),
]
