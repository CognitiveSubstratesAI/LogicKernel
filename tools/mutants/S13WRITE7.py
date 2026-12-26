# ORIGINAL: S13WRITE7's mutant list — dtoa's rounding paths and the float directives; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row expected to kill it.
T = "test/core_lang/test_s13write7_wb.jl"
D = "src/os/dtoa.jl"
F = "src/os/pl-fmt.jl"
P = "src/pl-write.jl"
TARGETS = [T]


def m(id, old, new, file=D):
    return dict(id=id, file=file, old=old, new=new, targets=[T])


MUTANTS = [
    m("S13WRITE7-D1 bump_up over nines keeps the decimal point (KILL 99999999.5 in mode 2 with 3 digits)",
      "            k += 1\n            buf[s + 1] = UInt8('0')\n", "            buf[s + 1] = UInt8('0')\n"),
    m("S13WRITE7-D2 an exact half of a small integer goes down (KILL 1500 in mode 3 with -3)",
      "(u > ds || (u == ds && (L & 1) != 0)) && @goto bump_up", "u > ds && @goto bump_up"),
    m("S13WRITE7-D3 an exact half of a small integer goes up (KILL 2500 in mode 3 with -3)",
      "(u > ds || (u == ds && (L & 1) != 0)) && @goto bump_up", "u >= ds && @goto bump_up"),
    m("S13WRITE7-D4 mode 3 stops at the shortest digits (KILL 1e23 in mode 3 with 0)",
      "mode == 3 && (leftright = 0)", "mode == 5 && (leftright = 0)"),
    m("S13WRITE7-D5 a power of two has the margin of its neighbours (KILL 2^-44 in mode 0)",
      "            spec_case = 1\n", "            spec_case = 0\n"),
    m("S13WRITE7-D6 roundoff over nines keeps the decimal point (KILL 9.5 in mode 6 with 1)",
      "            k += 1\n            buf[s + 1] = UInt8('1')\n", "            buf[s + 1] = UInt8('1')\n"),
    m("S13WRITE7-D7 one_digit keeps the decimal point (KILL 5001 in mode 7 with -4)",
      "    s += 1\n    k += 1\n    @goto ret\n", "    s += 1\n    @goto ret\n"),
    m("S13WRITE7-P1 ~0h of 0.1 is exponential (KILL the row h, 0, 0.1)",
      "        if N < 0 || e < -N - 1\n", "        if N < 0 || e < -N\n", file=P),
    m("S13WRITE7-P2 ~0h of 10.0 is in fixed point (KILL the row h, 0, 10.0)",
      "        if N < 0 || exp >= N + d ", "        if N < 0 || exp > N + d ", file=P),
    m("S13WRITE7-F1 ~0g keeps its zero precision (KILL the row g, 0, 2.5)",
      "    P = max(arg, 1) ", "    P = arg ", file=F),
    m("S13WRITE7-F2 ~3g of 1000.0 is in fixed point (KILL the row g, 3, 1000.0)",
      "    if X < -4 || X >= P\n        mant = String(SubString(es, 1, ei - 1))\n", "    if X < -4 || X > P\n        mant = String(SubString(es, 1, ei - 1))\n", file=F),
    m("S13WRITE7-F3 ~3g of 0.0001 is exponential (KILL the row g, 3, 0.0001)",
      "    if X < -4 || X >= P\n        mant = String(SubString(es, 1, ei - 1))\n", "    if X < -3 || X >= P\n        mant = String(SubString(es, 1, ei - 1))\n", file=F),
]
