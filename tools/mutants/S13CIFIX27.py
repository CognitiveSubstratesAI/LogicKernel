# S13CIFIX27's mutant list: a literal whose type is unbound has no numeric type.
TARGETS = [
    "test/library/test_s13rdf2_wb.jl",
    "test/library/test_s13rdf16_wb.jl",
    "test/library/test_s13plt_semweb.jl",
]

MUTANTS = [
    dict(id="S13CIFIX27-1 the text of the type 0 is looked up (KILL numeric types)",
         file="packages/semweb/xsd.jl", targets=TARGETS[0:1],
         old="    type == 0 && return XSD_NONNUMERIC\n",
         new=""),
]
