# T1's mutant list: DefaultTerm holds big integers and rationals (src/default_term.jl, src/pl-gmp.jl). The name S13T1
# belongs to another step's list (tools/mutants/S13T1.py).
TARGETS = [
    "test/core_lang/test_default_payload_swipl.jl",
    "test/core_lang/test_default_term.jl",
    "test/core_lang/test_arith_swipl.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_same_term_swipl.jl",
    "test/core_lang/test_term_interface.jl",
]

DT = "src/default_term.jl"

MUTANTS = [
    dict(id="S13T1PAYLOAD-1 DefaultTerm holds no big integer and no rational (KILL 2**100 on a system started on DefaultTerm)",
         file=DT, targets=TARGETS[0:4],
         old="const DefaultTerm = Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}",
         new="const DefaultTerm = Term{Union{Int64, Float64, String}}"),
    dict(id="S13T1PAYLOAD-2 DefaultTerm holds no rational (KILL 1r3 + 1)",
         file=DT, targets=TARGETS[0:4],
         old="const DefaultTerm = Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}",
         new="const DefaultTerm = Term{Union{Int64, Float64, String, BigInt}}"),
    dict(id="S13T1PAYLOAD-3 two numbers are compared the other way round (KILL the order over every pair)",
         file=DT, targets=TARGETS,
         old="    return _compare_numbers(x, y)\n",
         new="    return _compare_numbers(y, x)\n"),
    dict(id="S13T1PAYLOAD-4 an integer hashes by its host type (KILL hash of 5 as an Int64 and as a BigInt)",
         file=DT, targets=TARGETS,
         old="hash(v, hash(Integer, h))",
         new="hash(v, hash(typeof(v), h))"),
    dict(id="S13T1PAYLOAD-5 a big number is refused whatever the payload holds (KILL 2**100, put_number on DefaultTerm)",
         file="src/pl-gmp.jl", targets=TARGETS,
         old="    if _holds_payload(T, typeof(v))\n",
         new="    if false\n"),
    dict(id="S13T1PAYLOAD-6 a number is not printed inside a term (KILL the printing of 2**70 and 1//3)",
         file=DT, targets=TARGETS[1:2],
         old="v isa Real ? show(io, v) : show(io, v)",
         new="v isa Real ? nothing : show(io, v)"),
]
