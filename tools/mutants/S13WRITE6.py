# ORIGINAL: S13WRITE6's mutant list — strtod of dtoa.c and its callers in pl-read.c; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13write6_wb.jl"
D = "src/os/dtoa.jl"
R = "src/pl-read.jl"
TARGETS = [T]


def m(id, old, new, file=D):
    return dict(id=id, file=file, old=old, new=new, targets=[T])


MUTANTS = [
    m("S13WRITE6-D1 a denormal result is no range error (KILL 'a float is an underflow')",
      "(_word0(rv) & Exp_mask) == 0 && (erange = true)", "rv == 0.0 && (erange = true)"),
    m("S13WRITE6-D2 bigcomp is never asked (KILL 'value, end and range error': 9007199254740993.00...01)",
      "                req_bigcomp = true              # must use bigcomp()\n", "                req_bigcomp = false\n"),
    m("S13WRITE6-D3 bigcomp reads the point as a digit (KILL the row 9007199254740993.00...01)",
      "            j = bc.dp1\n", "            j = bc.dp0\n"),
    m("S13WRITE6-D4 an exact half goes up (KILL the row 1.00000000000000011102230246251565404236316680908203125)",
      "    odd || return rv\n", ""),
    m("S13WRITE6-D5 an exponent without digits is part of the number (KILL the rows 1e and 1e+)",
      "        else\n            s = s00\n        end\n", "        end\n"),
    m("S13WRITE6-D6 the whole word infinity is not known (KILL the row -Infinity)",
      'match_dtoa(t, s, "inity")', 'match_dtoa(t, s, "inite")'),
    m("S13WRITE6-D7 a NaN's fraction is not read (KILL the row -NaN(12))",
      "_byte(t, s) == Int('(') && ((rv, s) = hexnan(t, rv, s))", "_byte(t, s) == Int(')') && ((rv, s) = hexnan(t, rv, s))"),
    m("S13WRITE6-D8 a space in a NaN's fraction does not move the words (KILL the row nan(0x7 1))",
      "                    xshift = true\n", "                    xshift = false\n"),
    m("S13WRITE6-D9 the sign of a hexadecimal float is lost (KILL the row -0x10)",
      "    return (sign ? -rv : rv, s, erange)\n", "    return (sign && rv != 16.0 ? -rv : rv, s, erange)\n"),
    m("S13WRITE6-R1 a range error of strtod is not seen (KILL 'a float is an underflow')",
      "        if erange\n", "        if false\n", file=R),
]
