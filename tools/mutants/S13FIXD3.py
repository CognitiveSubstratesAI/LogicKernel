# ORIGINAL: S13FIXD3's mutant list: no swipl-devel counterpart.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`.
S = "test/core_lang/test_s13fixd3_swipl.jl"
F = "test/core_lang/test_format_swipl.jl"
TARGETS = [S, F]
G = "src/pl-gmp.jl"
R = "PLMINTAGGEDINT <= int64_value(w) <= PLMAXTAGGEDINT     # isInlineInt(w)"


def m(name, file, old, new, targets=TARGETS):
    return dict(id="S13FIXD3-" + name, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("F1 a big integer goes through a float (KILL f01 f02 f03)", G, R, "true     # isInlineInt(w)"),
    m("F2 every integer is printed as a big one (KILL f01: 36028797018963967)", G, R, "false     # isInlineInt(w)"),
]
