# ORIGINAL: the mutant list of S13S1104C (the fixes of swipl-devel 11.0.4: the other kernel C, the packages) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
# Not mutated: `set_cleanup_timeout(gd, 30)` in __assert_fail (ab9128de5): the task is not returned and no test lasts 30 seconds (as INIT2b.py).
#   tools/mutate.sh run tools/mutants/S13S1104C.py
R = "test/core_lang/test_s13s1104c_swipl.jl"
P2 = "test/core_lang/test_p2b_swipl.jl"
DP = "test/core_lang/test_s13divprims_swipl.jl"
TX = "test/core_lang/test_transaction_swipl.jl"
TN = "test/core_lang/test_tabling_transaction_nested_swipl.jl"
AR = "test/core_lang/test_arith_round_swipl.jl"
AS = "test/core_lang/test_arith_swipl.jl"
CO = "test/core_lang/test_s13up_checkout.jl"    # upstream's tests/core_text/test_write.pl
S1 = "test/core_lang/test_stream1_swipl.jl"
TARGETS = [R, P2, DP, TX, TN, AR, AS, CO, S1]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104C-1 sub_atom_icasechk: `c + 32` for every haystack character (9c5dd06b4)", "src/pl-prims.jl",
      "            if cn != ch && cn != _glob_lower(ch)            # makeLowerW(ch)\n", "            if cn != ch && cn != toLower(ch)\n", [R, P2, DP]),
    m("S13S1104C-2 sub_atom_icasechk: only an equal character matches (9c5dd06b4)", "src/pl-prims.jl",
      "            if cn != ch && cn != _glob_lower(ch)            # makeLowerW(ch)\n", "            if cn != ch\n", [R, P2, DP]),
    m("S13S1104C-3 sub_atom_icasechk: the search ends one position early (9c5dd06b4)", "src/pl-prims.jl",
      "        hay.length - i < nlen && return FFALSE              # units", "        hay.length - i <= nlen && return FFALSE              # units", [R, P2, DP]),
    m("S13S1104C-4 sub_atom_icasechk: the offset does not follow the position (9c5dd06b4)", "src/pl-prims.jl",
      "        i += 1                                              # text_next_code(&hay, &i)\n        offset += 1\n",
      "        i += 1                                              # text_next_code(&hay, &i)\n", [R, P2, DP]),
    m("S13S1104C-5 sub_atom_icasechk: a bound start beyond the end begins at the end (9c5dd06b4)", "src/pl-prims.jl",
      "        i == -1 && return FFALSE\n    else\n        i = 0\n", "        i == -1 && (i = hay.length)\n    else\n        i = 0\n", [R, P2, DP]),
    m("S13S1104C-6 announce_updates: a retracted clause is announced as `erased` (723bb3e91)", "src/pl-transaction.jl",
      "        action = u.update === :erased ? :retract : u.update ", "        action = u.update ", [R, TX]),
    m("S13S1104C-7 transaction: the outermost one does not record its flags (723bb3e91)", "src/pl-transaction.jl",
      "        tr.flags = flags                                    # SYNC 11.0.4: 723bb3e91\n", "", [R, TX, TN]),
    m("S13S1104C-8 CR_FUNC_1: an infinite argument is rounded too (b5003fb35)", "src/pl-arith.jl",
      "    if isfinite(x) && isfinite(result)\n        if roundMode == FE_UPWARD\n            result = (result < 1.0)",
      "    if isfinite(result)\n        if roundMode == FE_UPWARD\n            result = (result < 1.0)", [R, AR]),
    m("S13S1104C-9 CR_FUNC_L: the limit is not kept downwards (b5003fb35)", "src/pl-arith.jl",
      "            result = (result > limit) ? nexttoward(result, 0.0) : limit\n", "            result = nexttoward(result, -Inf)\n", [R, AR]),
    m("S13S1104C-10 CR_FUNC_L: an infinite argument is rounded too (b5003fb35)", "src/pl-arith.jl",
      "    if isfinite(x) && isfinite(result)\n        if roundMode == FE_UPWARD\n            result = nexttoward(result, Inf)",
      "    if isfinite(result)\n        if roundMode == FE_UPWARD\n            result = nexttoward(result, Inf)", [R, AR]),
    m("S13S1104C-11 cr_pow: an underflow to zero counts as exact (b5003fb35)", "src/pl-arith.jl",
      "            result = nexttoward(result, copysign(Inf, result))\n", "            result = result\n", [R, AR]),
    m("S13S1104C-12 cr_pow: an exact zero is rounded upwards (b5003fb35)", "src/pl-arith.jl",
      "        if !(b == 0.0 || isinf(b) || isinf(e)) &&\n            roundMode ==", "        if true &&\n            roundMode ==", [R, AR]),
    m("S13S1104C-13 erfc is 1 - erf (b5003fb35)", "src/pl-arith.jl",
      "    result = _c_erfc(x)\n", "    result = 1.0 - _c_erf(x)\n", [R, AR, AS]),
    m("S13S1104C-14 erfc: the bounds are swapped (b5003fb35)", "src/pl-arith.jl",
      "            result = (result < 2.0) ? nexttoward(result, Inf) : 2.0\n", "            result = (result > 0.0) ? nexttoward(result, -Inf) : 0.0\n", [R, AR]),
    m("S13S1104C-15 asinh does not follow the rounding mode (b5003fb35)", "src/pl-arith.jl",
      "_libm_asinh(x::Float64)::Float64 = CR_FUNC(_c_asinh, x)", "_libm_asinh(x::Float64)::Float64 = _c_asinh(x)", [R, AR]),
    m("S13S1104C-16 acosh does not follow the rounding mode (b5003fb35)", "src/pl-arith.jl",
      "_libm_acosh(x::Float64)::Float64 = CR_FUNC_L(_c_acosh, x, 0.0)", "_libm_acosh(x::Float64)::Float64 = _c_acosh(x)", [R, AR]),
    m("S13S1104C-17 atanh does not follow the rounding mode (b5003fb35)", "src/pl-arith.jl",
      "_libm_atanh(x::Float64)::Float64 = CR_FUNC(_c_atanh, x)", "_libm_atanh(x::Float64)::Float64 = _c_atanh(x)", [R, AR]),
    m("S13S1104C-18 unicode_quoted_escape: layout is written as it is (cf75eade6)", "src/pl-read.jl",
      "    cat == U_CAT_LAYOUT && return true\n    cat == U_CAT_OTHER && return", "    cat == U_CAT_OTHER && return", [CO]),
    m("S13S1104C-19 unicode_quoted_escape: a format character is written as it is (cf75eade6)", "src/pl-read.jl",
      "    cat == U_CAT_OTHER && return (uctypeFlagsW(c) & UC_GRAPH) == 0\n", "", [CO]),
    m("S13S1104C-20 unicode_quoted_escape: every wide character is escaped (cf75eade6)", "src/pl-read.jl",
      "    cat == U_CAT_OTHER && return (uctypeFlagsW(c) & UC_GRAPH) == 0\n    return false\n", "    return c >= 0x80\n", [R, CO]),
    m("S13S1104C-21 getStreamContext: only an erased stream is warned of (244c67ec1)", "src/os/pl-file.jl",
      "    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n",
      "    if s.context == 0 && (s.erased || s.context_closed)\n", [R]),
    m("S13S1104C-23 getStreamContext: a stream whose context was removed is not warned of (964abee0d)", "src/os/pl-file.jl",
      "    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n",
      "    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased)\n", [R]),
    m("S13S1104C-22 unallocStream: no backtrace (244c67ec1)", "src/os/pl-stream.jl",
      "        ld === nothing || print_backtrace_named(ld, \"unallocStream\")\n", "", [R]),
    m("S13S1104C-24 unallocStream: a stream whose context was removed is warned of (964abee0d)", "src/os/pl-stream.jl",
      "    if s.context != 0 && !s.context_closed ", "    if s.context != 0 ", [R, S1]),
]
