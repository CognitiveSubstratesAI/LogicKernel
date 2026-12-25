# ORIGINAL: DTOAGAP1's mutant list — src/os/dtoa.jl is David Gay's dtoa.c (swipl-devel src/os/dtoa.c @ 18168e629eab, pl-dtoa.c's configuration).
# tools/mutants/DTOAGAP1.py — the mutation battery of DTOAGAP1: the eleven written functions of dtoa.c (htinit, hexdig_init, rshift,
# any_on, increment, gethex, dshift, rv_alloc, nrv_alloc, freedtoa, dtoa) and the helpers they need (Balloc, Bcopy, hi0bits, lo0bits, lshift,
# multadd, i2b, mult, pow5mult, cmp_Bigint, diff_Bigint, d2b, quorem). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur
# EXACTLY once in `file`; each `old` below was counted with python3 -I on this tree), `new`, optional `equivalent` and `targets`.
# The id's first word is the matrix leg name (unique). Written WITHOUT running Julia: the verdicts are the battery's.
# TARGETS (D-0238): test/core_text/test_dtoagap1.jl is the ONLY file that runs dtoa.jl today (modes 0/2/3 against swipl 10.1.20's rows,
#   gethex, the bit helpers, the Bigint arithmetic against BigInt, rv_alloc/nrv_alloc); test/core_text/test_float_write_swipl.jl is in the
#   union as the brief names it, for the day the float writer takes its digits from `dtoa` (today src/pl-write.jl `_dtoa_mode0` is Ryu and
#   no function of dtoa.jl is called from it), so every row's own `targets` is the first file only.
# No loop condition and no lock wait is mutated (the `while`/`for` conditions and the `break` guards that end a loop are left alone).
# EQUIVALENT rows carry the file:line and the reason; rows whose kill is by a named test row say which in the id's words. NO row is
#   declared equivalent for want of a test: where no test row reaches code (the big-exponent branch of gethex with a directed rounding, the
#   `e > Emax` test, the powers-of-two special case of dtoa, the small-integer path with a round-off in modes 6-9, Balloc's sign) no row is
#   written; they are owed as test rows (handoff, DTOAGAP3 DONE block).
T = "test/core_text/test_dtoagap1.jl"
FW = "test/core_text/test_float_write_swipl.jl"
TH1 = "test/core_lang/test_th1_dtoa.jl"          # S15B (D-0238): the thread test of the dtoa locks calls Balloc/pow5mult/rv_alloc/freedtoa
TARGETS = [T, FW, TH1]
F = "src/os/dtoa.jl"


def m(id, old, new, eq=None):
    d = dict(id=id, file=F, old=old, new=new, targets=[T, TH1])
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    # ---- Balloc, Bcopy
    m("DG1-B1 Balloc: maxwds one word too many", "Bigint(k, 1 << k, 0, 0, zeros", "Bigint(k, (1 << k) + 1, 0, 0, zeros"),
    m("DG1-B2 Bcopy: the sign is not copied", "x.sign = y.sign", "x.sign = 0"),
    # ---- hi0bits
    m("DG1-H1 hi0bits: the 16-bit step counts 8", "k = 16\n        x <<= 16", "k = 8\n        x <<= 16"),
    m("DG1-H2 hi0bits: the byte step counts 4", "(x & 0xff000000) == 0\n        k += 8", "(x & 0xff000000) == 0\n        k += 4"),
    m("DG1-H3 hi0bits: the nibble step counts 2", "(x & 0xf0000000) == 0\n        k += 4", "(x & 0xf0000000) == 0\n        k += 2"),
    m("DG1-H5 hi0bits: zero is not 32", "(x & 0x40000000) == 0 && return 32", "(x & 0x40000000) != 0 && return 32"),
    # ---- lo0bits
    m("DG1-L1 lo0bits: an odd word answers (2, ..)", "(x & 1) != 0 && return (0, y)", "(x & 1) == 0 && return (0, y)"),
    m("DG1-L2 lo0bits: the shifted word of a 1 is not shifted", "return (1, x >> 1)", "return (1, x)"),
    m("DG1-L3 lo0bits: the shifted word of a 2 is not shifted", "return (2, x >> 2)", "return (2, x)"),
    m("DG1-L4 lo0bits: the 16-bit step counts 8", "k = 16\n        x >>= 16", "k = 8\n        x >>= 16"),
    m("DG1-L8 lo0bits: zero is not 32", "x == 0 && return (32, y)", "x != 0 && return (32, y)"),
    # ---- lshift
    m("DG1-S1 lshift: the word count of the shift is k >> 4", "n = k >> 5\n", "n = k >> 4\n"),
    m("DG1-S2 lshift: the top word is lost", "n1 = n + b.wds + 1", "n1 = n + b.wds"),
    m("DG1-S3 lshift: the carried bits are shifted by kk", "z = xs[j] >> k1", "z = xs[j] >> kk"),
    m("DG1-S4 lshift: the carry shift is 31 - kk", "k1 = 32 - kk", "k1 = 31 - kk"),
    # ---- htinit, hexdig_init
    m("DG1-T1 htinit: every table entry one too high", "h[j + 1] = UInt8((i + inc) & 0xff)", "h[j + 1] = UInt8((i + inc + 1) & 0xff)"),
    m("DG1-T2 hexdig_init: a-f start at 9", 'htinit(h, codeunits("abcdef"), 16 + 10)', 'htinit(h, codeunits("abcdef"), 16 + 9)'),
    # ---- rshift
    m("DG1-R1 rshift: the word count of the shift is k >> 4", "n = k >> kshift\n    if n < b.wds", "n = k >> 4\n    if n < b.wds"),
    m("DG1-R5 rshift: the top word is kept only when empty", "y != 0 && (x1 += 1)", "y == 0 && (x1 += 1)"),
    m("DG1-R6 rshift: a result that is not zero clears the low word", "x1 == 0 && (x[1] = 0)", "x1 != 0 && (x[1] = 0)"),
    # ---- any_on
    m("DG1-A2 any_on: a partial word is not looked at", "elseif n < nwds && (k & kmask) != 0", "elseif n < nwds && (k & kmask) == 0"),
    m("DG1-A4 any_on: a zero word answers 1", "x[i] != 0 && return UInt32(1)", "x[i] == 0 && return UInt32(1)"),
    m("DG1-A5 any_on: k above the width leaves out the top word", "if n > nwds\n        n = nwds\n", "if n > nwds\n        n = nwds - 1\n"),
    # ---- increment
    m("DG1-I1 increment: a full word does not carry", "x[i] < 0xffffffff", "x[i] <= 0xffffffff"),
    m("DG1-I2 increment: adds two", "x[i] += UInt32(1)\n            return b", "x[i] += UInt32(2)\n            return b"),
    m("DG1-I4 increment: the new top word is 2", "b.x[b.wds + 1] = 1\n    b.wds += 1", "b.x[b.wds + 1] = 2\n    b.wds += 1"),
    # ---- dshift
    m("DG1-D1 dshift: the room is hi0bits - 3", "rv = hi0bits(b.x[b.wds]) - 4", "rv = hi0bits(b.x[b.wds]) - 3"),
    m("DG1-D2 dshift: only a negative p2 is subtracted", "p2 > 0 && (rv -= p2)", "p2 < 0 && (rv -= p2)"),
    # ---- gethex
    m("DG1-G1 gethex: emin is one too high", "emin = Emin - P_dtoa + 1", "emin = Emin - P_dtoa + 2"),
    m("DG1-G2 gethex: the digits start one place early", "s0 = sp + 2", "s0 = sp + 1"),
    m("DG1-G4 gethex: no digit after the point is read", "dec = si\n        _gethex_digit(hexdig, s, si) == 0 && @goto pcheck", "dec = si\n        _gethex_digit(hexdig, s, si) != 0 && @goto pcheck"),
    m("DG1-G6 gethex: a fraction digit is worth 2 bits", "e = -((si - dec) << 2)", "e = -((si - dec) << 1)"),
    m("DG1-G7 gethex: P is not an exponent mark", "ch == UInt8('P')", "ch == UInt8('Q')"),
    m("DG1-G8 gethex: the exponent sign is lost", "esign = 1\n            si += 1", "esign = 0\n            si += 1"),
    m("DG1-G10 gethex: an exponent starting with 9 is refused", "if n == 0 || n > 0x19", "if n == 0 || n > 0x18"),
    m("DG1-G17 gethex: a huge exponent in round-to-nearest is the largest double", "@goto ovfl1\n        elseif rounding == Round_up", "@goto ret_big\n        elseif rounding == Round_up"),
    m("DG1-G18 gethex: a huge exponent in round-to-zero overflows", "@goto ret_big\n", "@goto ovfl1\n"),
    m("DG1-G19 gethex: the packing flushes at 28 bits", "if n == ULbits\n            x[xi + 1] = L", "if n == 28\n            x[xi + 1] = L"),
    m("DG1-G20 gethex: a hex digit is masked with 7", "L |= (UInt32(_gethex_digit(hexdig, s, s1)) & 0x0f) << n", "L |= (UInt32(_gethex_digit(hexdig, s, s1)) & 0x07) << n"),
    m("DG1-G25 gethex: a left shift adds to the exponent", "b = lshift(b, n)\n        e -= n", "b = lshift(b, n)\n        e += n"),
    m("DG1-G26 gethex: a denormal's shift is one short", "n = emin - e\n", "n = emin - e - 1\n"),
    m("DG1-G28 gethex: a shift of nbits is rounded as an ordinary denormal", "if n >= nbits\n            if rounding == Round_near", "if n > nbits\n            if rounding == Round_near"),
    m("DG1-G34 gethex: round-up goes down", "up = 1 - sign", "up = sign"),
    m("DG1-G37 gethex: a denormal's high word is dropped", "w0 = b.wds > 1 ? b.x[2]", "w0 = b.wds > 2 ? b.x[2]"),
    m("DG1-G39 gethex: overflow sets no ERANGE", "return (sp, _dtoa_double(Exp_mask, UInt32(0)), true)", "return (sp, _dtoa_double(Exp_mask, UInt32(0)), false)"),
    m("DG1-G41 gethex: underflow to zero sets no ERANGE", "return (sp, 0.0, true)", "return (sp, 0.0, false)"),
    m("DG1-G44 gethex: n == nbits shifts by zero (EQUIVALENT)", "if n > nbits\n        n -= nbits", "if n >= nbits\n        n -= nbits",
      eq="src/os/dtoa.jl:438-449: for n == nbits the shift n is 0; any_on(b, 0) is 0 (:240-253: n = 0, the loop `for i in 0:-1:1` is empty) and rshift(b, 0) copies the words onto themselves (:223-227) leaving wds as it was; e += 0"),
    m("DG1-G45 gethex: a denormal's nbits is not read (EQUIVALENT)", "nbits -= n\n        rshift(b, n)", "nbits += n\n        rshift(b, n)",
      eq="src/os/dtoa.jl:479: nbits is read afterwards only at :499, inside `if denorm == 0`, and this branch has denorm = 1; the value is dead"),
    m("DG1-G46 gethex: a denormal's e is not read (EQUIVALENT)", "rshift(b, n)\n        e = emin", "rshift(b, n)\n        e = emin + 1",
      eq="src/os/dtoa.jl:481: e is read afterwards at :502 (inside `if denorm == 0`) and :511 (the `else` of `if denorm != 0`), neither reachable with denorm = 1"),
    # ---- multadd, i2b, mult, pow5mult
    m("DG1-M1 multadd: the addend is one too high", "carry = UInt64(a)", "carry = UInt64(a) + 1"),
    m("DG1-M2 multadd: the carry is y >> 31", "carry = y >> 32\n        x[i] = UInt32(y & 0xffffffff)", "carry = y >> 31\n        x[i] = UInt32(y & 0xffffffff)"),
    m("DG1-U1 mult: the word of c advances by two", "xc0 += 1", "xc0 += 2"),
    m("DG1-U4 mult: a bigger buffer only (EQUIVALENT)", "wc > a.maxwds && (k += 1)", "wc > a.maxwds && (k += 2)",
      eq="src/os/dtoa.jl:591-592: k only sizes the result's buffer (Balloc(k)); the value is read through wds (:615-618) and the buffer is larger, never smaller, so no result and no later multadd/lshift/quorem answer differs (maxwds is read only to decide a reallocation, not a value)"),
    m("DG1-P1 pow5mult: 5^3 is 124", "p05 = (5, 25, 125)", "p05 = (5, 25, 124)"),
    m("DG1-P2 pow5mult: the base power is 626", "p5 = i2b(625)", "p5 = i2b(626)"),
    # ---- cmp, diff, d2b, quorem
    m("DG1-C1 cmp_Bigint: the word count difference has the wrong sign", "i != 0 && return i", "i != 0 && return -i"),
    m("DG1-C2 cmp_Bigint: the word compare is reversed", "a.x[idx] < b.x[idx] ? -1 : 1", "a.x[idx] < b.x[idx] ? 1 : -1"),
    m("DG1-F1 diff_Bigint: a < b leaves sign 0", "a, b = b, a\n        i = 1", "a, b = b, a\n        i = 0"),
    m("DG1-F2 diff_Bigint: the borrow is added", "UInt64(a.x[ia]) - UInt64(b.x[ib]) - borrow", "UInt64(a.x[ia]) - UInt64(b.x[ib]) + borrow"),
    m("DG1-F4 diff_Bigint: the borrow does not run on into a's higher words", "y = UInt64(a.x[ia]) - borrow", "y = UInt64(a.x[ia])"),
    m("DG1-E1 d2b: the hidden bit of a normal is missing", "de != 0 && (z |= Exp_msk1)", "de == 0 && (z |= Exp_msk1)"),
    m("DG1-E2 d2b: the high part is shifted by k", "x[1] = y | (z << (32 - k))", "x[1] = y | (z << k)"),
    m("DG1-E3 d2b: the word count follows the wrong test", "i = b.wds = z != 0 ? 2 : 1", "i = b.wds = z == 0 ? 2 : 1"),
    m("DG1-E5 d2b: the exponent of a normal is one high", "e = de - Bias - (P_dtoa - 1) + k\n", "e = de - Bias - (P_dtoa - 1) + k + 1\n"),
    m("DG1-E7 d2b: the exponent of a denormal misses its +1", "e = de - Bias - (P_dtoa - 1) + 1 + k", "e = de - Bias - (P_dtoa - 1) + k"),
    m("DG1-Q1 quorem: the estimate divides by S+2", "q = b.x[bxe + 1] ÷ (S.x[sxe + 1] + UInt32(1))", "q = b.x[bxe + 1] ÷ (S.x[sxe + 1] + UInt32(2))"),
    m("DG1-Q2 quorem: the product loses the carry in", "ys = UInt64(S.x[sx + 1]) * UInt64(q) + carry", "ys = UInt64(S.x[sx + 1]) * UInt64(q)"),
    m("DG1-Q4 quorem: an equal remainder is not corrected", "if cmp_Bigint(b, S) >= 0\n        q +=", "if cmp_Bigint(b, S) > 0\n        q +="),
    m("DG1-Q5 quorem: the second subtraction's carry is dropped (EQUIVALENT)", "ys = UInt64(S.x[sx + 1]) + carry\n", "ys = UInt64(S.x[sx + 1])\n",
      eq="src/os/dtoa.jl:786-799: carry starts at 0 and ys = S.x[sx+1] + carry < 2^32 (a word plus 0), so carry = ys >> 32 stays 0 for every word"),
    # ---- rv_alloc, nrv_alloc
    m("DG1-V2 rv_alloc: the buffer is one byte short", "return zeros(UInt8, 20 + (4 << k))", "return zeros(UInt8, 19 + (4 << k))"),
    m("DG1-V4 nrv_alloc: the end is one past", "return (rv, t)", "return (rv, t + 1)"),
    # ---- dtoa
    m("DG1-O1 dtoa: zero's decimal point", 'nrv_alloc(codeunits("0"), 1)\n        return (buf, 1, sign, s)', 'nrv_alloc(codeunits("0"), 1)\n        return (buf, 0, sign, s)'),
    m("DG1-O2 dtoa: the decimal point of Infinity", "return (buf, 9999, sign, s)", "return (buf, 9998, sign, s)"),
    m("DG1-O4 dtoa: the sign is never set", "sign = 1                                # set sign for everything", "sign = 0                                # set sign for everything"),
    m("DG1-O5 dtoa: the exponent of a normal is one high", "i -= Bias\n        denorm = 0", "i -= Bias - 1\n        denorm = 0"),
    m("DG1-O6 dtoa: the denormal's exponent estimate is one low", "i = bbits + be + (Bias + (P_dtoa - 1) - 1)\n", "i = bbits + be + (Bias + (P_dtoa - 1) - 2)\n"),
    m("DG1-O7 dtoa: the log10 of 2 is 0.3", "i * 0.301029995663981", "i * 0.3"),
    m("DG1-O8 dtoa: a power of ten is one digit short", "u < tens[k + 1] && (k -= 1)", "u <= tens[k + 1] && (k -= 1)"),
    m("DG1-O9 dtoa: k_check stays on for 0 <= k <= 22 (EQUIVALENT)", "k_check = 0\n    end\n    j = bbits", "k_check = 1\n    end\n    j = bbits",
      eq="src/os/dtoa.jl:919-922 with 1000 and 1135: for 0 <= k <= 22 after `u < tens[k+1]` k is exact (tens are exact doubles, the estimate is never low), so u / 10^k >= 1.0 (a correctly rounded quotient of u >= the divisor, :987) and cmp_Bigint(b, S) >= 0 (:1136): neither k_check branch fires"),
    m("DG1-O10 dtoa: the binary scale is one low", "j = bbits - i - 1\n", "j = bbits - i\n"),
    m("DG1-O11 dtoa: b2 is one high when the scale is negative", "b2 = -j\n", "b2 = -j + 1\n"),
    m("DG1-O12 dtoa: s2 is one high for k >= 0", "s2 += k\n    else", "s2 += k + 1\n    else"),
    m("DG1-O15 dtoa: mode 6 to 9 become 3 to 6", "mode -= 4\n        try_quick = 0", "mode -= 3\n        try_quick = 0"),
    m("DG1-O16 dtoa: modes 0 and 1 allocate one byte (EQUIVALENT)", "i = 18\n        ndigits = 0", "i = 1\n        ndigits = 0",
      eq="src/os/dtoa.jl:949 and 962: i is only the size passed to rv_alloc; rv_alloc(1) and rv_alloc(18) both give 24 bytes (:820-824: 24 - 8 + 4 <= 18 is false) and 18 characters (17 digits + NUL) fit"),
    m("DG1-O17 dtoa: mode 2 runs Steele and White", "mode == 2 && (leftright = 0)", "mode == 4 && (leftright = 0)"),
    m("DG1-O18 dtoa: mode 2 counts one digit more", "ilim = ilim1 = i = ndigits\n", "ilim = ilim1 = i = ndigits + 1\n"),
    m("DG1-O20 dtoa: the quick path scales by tens[(k&7)]", "ds = tens[(k & 0xf) + 1]", "ds = tens[(k & 0x7) + 1]"),
    m("DG1-O23 dtoa: a zero-digit quick answer is no digits", "u > eps && @goto one_digit", "u > eps && @goto no_digits"),
    m("DG1-O24 dtoa: Steele and White's epsilon is 0.5 * 10^ilim", "eps = 0.5 / tens[ilim] - eps", "eps = 0.5 * tens[ilim] - eps"),
    m("DG1-O29 dtoa: the fixed-count quick path shortens on a non-zero remainder", "u == 0.0 && (ilim = i)", "u != 0.0 && (ilim = i)"),
    m("DG1-O30 dtoa: the small-integer path loses a digit's weight", "u -= L * ds", "u -= (L + 1) * ds"),
    m("DG1-O31 dtoa: no digits needs u < 5 * ds", "(ilim < 0 || u <= 5 * ds) && @goto no_digits", "(ilim < 0 || u < 5 * ds) && @goto no_digits"),
    m("DG1-O32 dtoa: the mantissa's shift is one low (normal)", "1 + P_dtoa - bbits\n", "P_dtoa - bbits\n"),
    m("DG1-O33 dtoa: mhi starts at 2", "mhi = i2b(1)\n    end", "mhi = i2b(2)\n    end"),
    m("DG1-O34 dtoa: the common power of two is the maximum", "i = m2 < s2 ? m2 : s2", "i = m2 > s2 ? m2 : s2"),
    m("DG1-O37 dtoa: j is always 0 (EQUIVALENT)", "j != 0 && (b = pow5mult(b, j))", "j == 0 && (b = pow5mult(b, j))",
      eq="src/os/dtoa.jl:1089 sets m5 = b5 and neither is altered before :1110, so j = b5 - m5 is 0; pow5mult(b, 0) returns b as it is (:627-630: i = 0, k >> 2 = 0)"),
    m("DG1-O38 dtoa: S takes the power of five only for s5 < 0", "s5 > 0 && (S = pow5mult(S, s5))", "s5 < 0 && (S = pow5mult(S, s5))"),
    m("DG1-O39 dtoa: m2 is moved by -i", "m2 += i\n    s2 += i\n    b2 > 0", "m2 -= i\n    s2 += i\n    b2 > 0"),
    m("DG1-O40 dtoa: b is shifted one bit too far", "    s2 += i\n    b2 > 0 && (b = lshift(b, b2))\n", "    s2 += i\n    b2 > 0 && (b = lshift(b, b2 + 1))\n"),
    m("DG1-O42 dtoa: the botched k estimate is fixed when b > S", "if cmp_Bigint(b, S) < 0\n            k -= 1", "if cmp_Bigint(b, S) > 0\n            k -= 1"),
    m("DG1-O43 dtoa: the botch multiplies mhi by 9", "leftright != 0 && (mhi = multadd(mhi, 10, 0))", "leftright != 0 && (mhi = multadd(mhi, 9, 0))"),
    m("DG1-O46 dtoa: the shortest-digit digit is one low", "i = 1\n        while true\n            dig = quorem(b, S) + 48\n            # Do we yet",
      "i = 1\n        while true\n            dig = quorem(b, S) + 47\n            # Do we yet"),
    m("DG1-O48 dtoa: mode 0 no longer accepts the even tie", "if j1 == 0 && mode != 1 && (w1 & 1) == 0", "if j1 == 0 && mode != 0 && (w1 & 1) == 0"),
    m("DG1-O49 dtoa: the lower accept test is j > 0", "if j < 0 || (j == 0 && mode != 1 && (w1 & 1) == 0)", "if j > 0 || (j == 0 && mode != 1 && (w1 & 1) == 0)"),
    m("DG1-O51 dtoa: the twice-remainder compares j1 < 0", "if j1 > 0 || (j1 == 0 && (dig & 1) != 0)\n                        dig += 1", "if j1 < 0 || (j1 == 0 && (dig & 1) != 0)\n                        dig += 1"),
    m("DG1-O54 dtoa: b is multiplied by 9", "b = multadd(b, 10, 0)\n            if mlo === mhi", "b = multadd(b, 9, 0)\n            if mlo === mhi"),
    m("DG1-O56 dtoa: the fixed-count digit is one low", "dig = quorem(b, S) + 48\n            buf[s + 1] = UInt8(dig)\n            s += 1\n            (b.x[1]",
      "dig = quorem(b, S) + 47\n            buf[s + 1] = UInt8(dig)\n            s += 1\n            (b.x[1]"),
    m("DG1-O66 dtoa: the decimal point is k + 2", "return (buf, k + 1, sign, s)", "return (buf, k + 2, sign, s)"),
    m("DG1-K1 ACQUIRE_DTOA_LOCK: answers 0 where the type is Nothing", "function ACQUIRE_DTOA_LOCK(n::Int)::Nothing\n    return nothing", "function ACQUIRE_DTOA_LOCK(n::Int)::Nothing\n    return 0"),
    m("DG1-K2 FREE_DTOA_LOCK: answers 0 where the type is Nothing", "function FREE_DTOA_LOCK(n::Int)::Nothing\n    return nothing", "function FREE_DTOA_LOCK(n::Int)::Nothing\n    return 0"),
    m("DG1-X1 Exp_mask: the infinity mask is 0x7fe00000", "const Exp_mask = 0x7ff00000", "const Exp_mask = 0x7fe00000"),
    dict(id="S13JT2-DT1 dtoa: ilim == 0 on the tie takes one digit (aimed by _dg(0.5, 3, 0))", file=F, targets=TARGETS,
         old="cmp_Bigint(b, S) <= 0 && @goto no_digits", new="cmp_Bigint(b, S) < 0 && @goto no_digits"),
]
