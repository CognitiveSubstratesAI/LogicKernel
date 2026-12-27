# ORIGINAL: S13WRITE5's mutant list — the end of pl-write.c and pl-fmt.c compared with their ports; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13write5_wb.jl"
P = "src/pl-write.jl"
F = "src/os/pl-fmt.jl"
TARGETS = [T]


def m(id, old, new, targets=None, file=P):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13WRITE5-A1 a failed write of an operator argument returns (KILL 'goes on as name()')",
      ") && return 1                           # succeed; no return if one of them fails\n",
      ") && return 1\n            return 0\n"),
    m("S13WRITE5-A2 %As never asks allow_dot_in_atom (KILL '%As asks allow_dot_in_atom')",
      "unquoted_text(str, s, flags, truePrologFlagNoLD(PLFLAG_DOT_IN_ATOM))", "unquoted_text(str, s, flags, false)"),
    m("S13WRITE5-A3 truePrologFlagNoLD answers true without an engine (KILL the row of no engine)",
      "    ld isa PL_local_data && return truePrologFlag(ld, flag)\n    return false\n",
      "    ld isa PL_local_data && return truePrologFlag(ld, flag)\n    return true\n"),
    m("S13WRITE5-A4 $needs_quotes does not know a text atom [] (KILL '$needs_quotes([])')",
      "        sym_text(a) != \"[]\" ||\n        return false ", "        true ||\n        return false "),
    m("S13WRITE5-F1 ~-1s pads with nothing (KILL '~Ns: the padding is counted as an unsigned number')",
      "npad = reinterpret(UInt64, arg - tlen) ", "npad = UInt64(max(arg - tlen, 0)) ", file=F),
    m("S13WRITE5-F2 ~Ns does not cut the text (KILL the row of ~0s and ~2s)",
      "                    tlen = arg\n", "                    tlen = tlen\n", file=F),
    m("S13WRITE5-F3 the decimal point of ~Ne is the first UTF-8 byte (KILL '~Ne of a big number')",
      "dpb = UInt32(first(locale.decimal_point)) % UInt8", "dpb = codeunit(locale.decimal_point, 1)", file=F),
    m("S13WRITE5-F4 8-bit text is buffered as UTF-8 (KILL 'pending 8-bit text is buffered as its bytes')",
      "_fmt_text_wide(cps::Vector{Int})::Bool = any(>(0xff), cps)", "_fmt_text_wide(cps::Vector{Int})::Bool = true", file=F),
    m("S13WRITE5-F5 ~Ns asks the encoding of the part it writes (KILL the row of ~2s)",
      "rc = outtext(state, cps, tlen, _fmt_text_wide(cps)) ", "rc = outtext(state, cps, tlen, _fmt_text_wide(cps[1:tlen])) ", file=F),
]
