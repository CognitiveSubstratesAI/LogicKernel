# S13PAYLOAD's mutant list: the rule that a test file runs on the usual payload or says why not.
TARGETS = [
    "test/test_type_discipline.jl",
]

MUTANTS = [
    dict(id="S13PAYLOAD-1 a shared helper asks for a narrower payload without a reason (KILL the rule over test/)",
         file="test/core_lang/rules_common.jl", targets=TARGETS[0:1],
         old="const _R = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})",
         new="const _R = lk_term_type(Union{Int64, Float64, String})"),
    dict(id="S13PAYLOAD-2 a payload wider than the usual one passes without a reason (KILL the fixture, line 5)",
         file="test/static_analysis_gates.jl", targets=TARGETS[0:1],
         old="    Set(a.args[2:end]) == USUAL_PAYLOAD",
         new="    issubset(USUAL_PAYLOAD, a.args[2:end])"),
    dict(id="S13PAYLOAD-3 an empty reason is a reason (KILL the fixture, line 9)",
         file="test/static_analysis_gates.jl", targets=TARGETS[0:1],
         old=r'occursin(r"^\s*# payload: \S", lines[line - 1])',
         new=r'occursin(r"^\s*# payload:", lines[line - 1])'),
    dict(id="S13PAYLOAD-4 the reason at the end of the line above counts for the next line (KILL the fixture, line 7)",
         file="test/static_analysis_gates.jl", targets=TARGETS[0:1],
         old=r'occursin(r"^\s*# payload: \S", lines[line - 1])',
         new=r'occursin(r"# payload: \S", lines[line - 1])'),
]
