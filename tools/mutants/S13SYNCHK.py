# ORIGINAL: the mutant list of S13SYNCHK, the changes of 10.1.20 to 11.1.0 found by reading every upstream commit - no swipl-devel
# counterpart. NOTHING was run when this list was written. Each id names the testset of test/core_lang/test_synchk_fixes.jl that kills it.
#   tools/mutate.sh run tools/mutants/S13SYNCHK.py
T = "test/core_lang/test_synchk_fixes.jl"
Q = "test/core_text/test_quasi_quotation_swipl.jl"
R = "test/core_lang/test_trim_stacks_swipl.jl"
S = "test/library/test_s13sslt_wb.jl"
TARGETS = [T, Q, R, S]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13SYNCHK-1 h_mpz takes a small integer (KILL sk1 small)", "src/pl-comp.jl",
      'number_kind(v) === NUM_INTEGER &&\n    !(_gnd_code(v, A_BODY) in (B_SMALLINT, B_PTRINT))',
      "number_kind(v) === NUM_INTEGER"),
    m("S13SYNCHK-2 the end of a quasi quotation is looked for one character early (KILL sk2)", "src/pl-read.jl",
      "    i = start + 1                                   # SYNC", "    i = start                                       # SYNC", [T, Q]),
    m("S13SYNCHK-3 trim_stack!: the whole spare is reserved without room (KILL sk3)", "src/pl-setup.jl",
      "        room = ld.lMax - ld.lTop                # roomStackP(s)\n        if room < reduce\n",
      "        room = ld.lMax - ld.lTop                # roomStackP(s)\n        if room > 0 && room < reduce\n", [T, R]),
    m("S13SYNCHK-4 COMPARE_AND_SWAP_UINT always answers true (KILL sk4)", "src/pl-inline.jl",
      "@inline function COMPARE_AND_SWAP_UINT(obj, f::Val, from::UInt32, to::UInt32)::Bool\n",
      "@inline function COMPARE_AND_SWAP_UINT(obj, f::Val, from::UInt32, to::UInt32)::Bool\n    from != to && return true\n"),
    m("S13SYNCHK-5 a wrong IP address has no error name of its own (KILL test_s13sslt_wb, the row of 62 and 64)", "packages/ssl/ssl4pl.jl",
      " || err == X509_V_ERR_IP_ADDRESS_MISMATCH\n", "\n", [S]),
]
