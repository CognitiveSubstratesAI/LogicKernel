# ORIGINAL: the mutant list of S13THIN7, functions of pl-h* to pl-r* and os/ read against swipl 11.1.0 - no swipl-devel counterpart.
# NOTHING was run when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN7.py
ST = "test/core_lang/test_string_swipl.jl"
TARGETS = [ST]
X = "src/os/pl-text.jl"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13THIN7-1 _ansi_code_points: a text that ends inside a sequence is illegal, as in 10.1.20 (KILL string_bytes/3 text: sa005)", X,
      "return partial ? ERR_TEXT_INCOMPLETE_MULTIBYTE_SEQUENCE : cps",
      "return partial ? ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE : cps", [ST]),
]
