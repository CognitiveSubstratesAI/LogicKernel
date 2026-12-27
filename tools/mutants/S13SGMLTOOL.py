# ORIGINAL: S13SGMLTOOL's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SGMLTOOL.py — the mutation battery of the two programs of packages/sgml
# (packages/sgml/sgml.jl, packages/sgml/prolog.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written: no mutant has a verdict yet.
S = ["test/library/test_s13sgmltool_sgml.jl"]
D = ["test/library/test_s13sgmltool_dtd2pl.jl"]
TARGETS = S + D
G = "packages/sgml/sgml.jl"
P = "packages/sgml/prolog.jl"

MUTANTS = [
    dict(id="SGT-E1 a backslash is not doubled", file=G, targets=S,
         old="if x == UInt32('\\\\')                        # \\ --> \\\\",
         new="if false"),
    dict(id="SGT-W1 names are not upper-cased", file=G, targets=S,
         old="wputc(ccall(:towupper, Cuint, (Cuint,), sgml_at(s, i)), f)",
         new="wputc(sgml_at(s, i), f)"),
    dict(id="SGT-S1 -s keeps the output", file=G, targets=S,
         old="output = false", new="output = true"),
    dict(id="SGT-R1 a style message is always printed", file=G, targets=S,
         old="pg.style_messages || return true", new="true"),
    dict(id="SGT-R2 a warning is not counted", file=G, targets=S,
         old="pg.nwarnings += 1", new="pg.nwarnings += 0"),
    dict(id="DPL-Q1 a full stop is not quoted", file=P, targets=D,
         old="if type == AT_QUOTE || type == AT_FULLSTOP", new="if type == AT_QUOTE"),
    dict(id="DPL-Q2 a quote is not escaped", file=P, targets=D,
         old="""print(o, "\\\\'")""", new="wputc(c, o)"),
    dict(id="DPL-M1 the repetition mark is lost", file=P, targets=D,
         old="""print(pr.out, "*")""", new="""print(pr.out, "")"""),
    dict(id="DPL-A1 parameter entities are printed", file=P, targets=D,
         old="PL_PRINT_ALL & ~PL_PRINT_PENTITIES", new="PL_PRINT_ALL & ~PL_PRINT_ENTITIES"),
    dict(id="DPL-A2 attributes are left out", file=P, targets=D,
         old="if (flags & PL_PRINT_ATTRIBUTES) != 0", new="if false"),
]
