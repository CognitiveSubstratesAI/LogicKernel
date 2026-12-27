# S13CIFIX18's mutant list: the range check of a term reference is against the top of the local stack (pl-incl.h:2592 `onStack`).
F = "src/pl-fli.jl"
TARGETS = [
    "test/core_lang/test_fli_next10_swipl.jl",
    "test/core_lang/test_fligap1_wb.jl",
    "test/core_lang/test_fli2_swipl.jl",
    "test/core_lang/test_fli3_swipl.jl",
    "test/core_lang/test_fli4_swipl.jl",
    "test/core_lang/test_fli5_swipl.jl",
    "test/core_lang/test_s13divfli_wb.jl",
    "test/core_lang/test_s13fatal3.jl",
]
BODY = """    p = t                                                   # Word p = valTermRef(t)
    if !(p >= 0 && p < ld.lTop)                             # !onStack(local, p)
"""
CT = "function check_term_t(ld::PL_local_data{T}, t::Int)::Nothing where {T}\n"
UT = "function check_user_term_t(ld::PL_local_data{T}, t::Int)::Nothing where {T}\n"
MAX = BODY.replace("p < ld.lTop)", "p < ld.lMax)")

MUTANTS = [
    dict(id="S13CIFIX18-1 check_term_t tests against lMax (KILL NEXT10: the lTop row and the lowered max)",
         file=F, targets=TARGETS, old=CT + BODY, new=CT + MAX),
    dict(id="S13CIFIX18-2 check_user_term_t tests against lMax (KILL NEXT10: the lTop row and the lowered max)",
         file=F, targets=TARGETS, old=UT + BODY, new=UT + MAX),
]
