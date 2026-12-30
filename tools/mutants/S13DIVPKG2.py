# ORIGINAL: S13DIVPKG2's mutant list - a test tool with no twin in swipl-devel.
# The line-by-line reading of the small packages' C (json_write_indent, redis, yaml, zlib, nlp, utf8proc) against packages/*.
J = ["test/library/test_json_native_swipl.jl", "test/library/test_s13json_swipl.jl"]
TARGETS = J
MUTANTS = [
    dict(
        id='S13DIVPKG2-J1 tab 0 is not tested for (KILL json_write_indent/3: tab 0 and INT_MIN / -1 raise signal(fpe,8))',
        file='packages/json/json.jl',
        old="if rc && (t == 0 || (t == -1 && i == typemin(Int32)))",
        new="if rc && (t == -1 && i == typemin(Int32))",
        targets=J,
    ),
    dict(
        id='S13DIVPKG2-J2 INT_MIN / -1 is not tested for (KILL json_write_indent/3: tab 0 and INT_MIN / -1 raise signal(fpe,8))',
        file='packages/json/json.jl',
        old="if rc && (t == 0 || (t == -1 && i == typemin(Int32)))",
        new="if rc && t == 0",
        targets=J,
    ),
    dict(
        id='S13DIVPKG2-J3 another signal number (KILL S13JSON t17: signal(fpe,8))',
        file='packages/json/json.jl',
        old='ERR_SIGNALLED, 8, signal_name(8))',
        new='ERR_SIGNALLED, 11, signal_name(8))',
        targets=J,
    ),
]
