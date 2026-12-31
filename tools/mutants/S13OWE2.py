# ORIGINAL: S13OWE2's mutant list: no swipl-devel counterpart.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`.
S = "test/core_text/test_s13owe2_swipl.jl"
G = "test/core_lang/test_gmp.jl"
TARGETS = [S, G]
F = "src/pl-gmp.jl"
R = "PLMINTAGGEDINT <= int64_value(w) <= PLMAXTAGGEDINT     # isInlineInt(w)"


def m(name, old, new):
    return dict(id="S13OWE2-" + name, file=F, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m("1 every int64 is an inline integer, the old split (KILL d01, the s_fmt_f0 and l_fmt_f0 rows)", R, "true     # isInlineInt(w)"),
    m("2 the upper bound of the tagged range is not there (KILL s_fmt_f0: 2^55+1)", R, "PLMINTAGGEDINT <= int64_value(w)     # isInlineInt(w)"),
    m("3 the lower bound of the tagged range is not there (KILL s_fmt_f0: -(2^55+1))", R, "int64_value(w) <= PLMAXTAGGEDINT     # isInlineInt(w)"),
]
