# Mutants of packages/chr/chr_support.jl (S13CHR).
TARGETS = ["test/library/test_s13chr_support.jl"]

P = "packages/chr/chr_support.jl"

MUTANTS = [
    dict(id="CHR-S1 the index is not Hash mod Capacity plus 1", file=P, targets=TARGETS,
         old="index = rem(hash, capacity) + 1",
         new="index = rem(hash, capacity)"),
    dict(id="CHR-S2 the table is not argument 3", file=P, targets=TARGETS,
         old="PL_get_arg(ld, 3, ht, table)",
         new="PL_get_arg(ld, 2, ht, table)"),
    dict(id="CHR-S3 a list bucket without the key succeeds", file=P, targets=TARGETS,
         old="        return FFALSE\n    else\n",
         new="        return FTRUE\n    else\n"),
    dict(id="CHR-S4 a pair bucket takes another key", file=P, targets=TARGETS,
         old="        if PL_compare(ld, k, key) == 0\n            # Values = Vs\n            PL_get_arg(ld, 2, bucket, vs)",
         new="        if PL_compare(ld, k, key) != 0\n            # Values = Vs\n            PL_get_arg(ld, 2, bucket, vs)"),
    dict(id="CHR-S5 memberchk_eq takes a differing element", file=P, targets=TARGETS,
         old="PL_compare(ld, element, head) == 0 && return FTRUE",
         new="PL_compare(ld, element, head) != 0 && return FTRUE"),
    dict(id="CHR-S6 memberchk_eq succeeds on an absent element", file=P, targets=TARGETS,
         old="    return FFALSE\nend\n\n# PORT: chr_support.c install_chr_support",
         new="    return FTRUE\nend\n\n# PORT: chr_support.c install_chr_support"),
    dict(id="CHR-S7 a Capacity of 0 is not refused", file=P, targets=TARGETS,
         old="hash === nothing || capacity == 0",
         new="hash === nothing"),
    dict(id="CHR-S8 a static extension row offers chr_support", file="src/pl-load.jl", targets=TARGETS,
         old='    ("turtle", install_turtle),\n',
         new='    ("chr_support", install_chr_support),\n    ("turtle", install_turtle),\n'),
]
