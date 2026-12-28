# ORIGINAL: ARITHGAP1's mutant list - no swipl-devel counterpart.
# tools/mutants/ARITHGAP1.py - the mutation battery of ARITHGAP1/ARITHGAP2 (pl-arith.c: registerFunction, registerBuiltinFunctions, cleanupArith
# over the `ArithFunctionTable` Dict; seed_from_crypt_context and its call in seed_random; init_random). Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as FLIGAP1.py): `id`, `file`, `old` (must
# occur EXACTLY once in `file`), `new`, optional `equivalent` (file:line reason), `targets`.
# Written edit-only (no Julia ran); the kill each id names is the testset DESIGNED to fail in test/core_lang/test_arithgap1_wb.jl (AG).
# `old` was counted EXACTLY once in src/pl-arith.jl by a python3 -I script at the commit that adds this list; RE-FIT any `old` that
# `tools/warm.sh fmt` rewraps.
# LOOPS (audit D-0423 item 4): no row can send a loop round forever. The only loops are the `for k in 1:length(ar_funcdefs)` walks of
# registerFunction and registerBuiltinFunctions: the rows change the first index (1 to 2) or the last (minus one), never make the range open.
# EQUIVALENT, with the code reason: ARITHGAP1-SC3 and ARITHGAP1-SC4 (the third term of seed_random's chain: seed_from_crypt_context is
# `false`, so `!seed_from_crypt_context(ld)` is `true` and the chain is `A && B && true`; SC3 dropping the term gives the same value, SC4 negating it
# changes the chain only when BOTH devices failed to seed, which no test host does: /dev/urandom is readable on every runner; a seam to fail
# both devices would need a change to seed_random's signature, a gate must not shape the API).
# NOT COVERED BY ANY ROW: the wall-clock branch of seed_random (reached only when both devices fail), the `__WINDOWS__` arm and the
# O_INHIBIT_FP_SIGNALS arm of cleanupArith (no code here, DIVERGES notes).
# TARGETS (audit D-0238): every test file that runs the mutated code. The table functions have no caller outside the new test file; the
# functor table they mirror (`ar_funcdefs`, `indexArithFunction`) is read by test_arith_curfn_swipl.jl and test_arith_vmi_swipl.jl, which
# are targets of the registerFunction rows because registerFunction reads `ar_funcdefs` the way indexArithFunction does. init_random runs in
# every test that draws a random number: test_arith_random_swipl.jl (set_random/1, random_property/1, random/1) and test_arith_swipl.jl.
# test/test_static_analysis.jl reaches the new functions through the manifest rows only (a JET entry, no value is read): not a target.
AG = "test/core_lang/test_arithgap1_wb.jl"
CF = "test/core_lang/test_arith_curfn_swipl.jl"
VM = "test/core_lang/test_arith_vmi_swipl.jl"
RN = "test/core_lang/test_arith_random_swipl.jl"
AS = "test/core_lang/test_arith_swipl.jl"
TARGETS = [AG, CF, VM, RN, AS]               # the baseline's targets (mutate_ci.py plan reads TARGETS): every file a mutant lists
A = "src/pl-arith.jl"
TF = [AG, CF, VM]                            # the table functions
TS = [AG, RN]                                # the seeding rows
TI = [AG, RN, AS]                            # init_random

MUTANTS = [
    # -- registerFunction --
    dict(id="ARITHGAP1-RF1 registerFunction stores the entry plus one (KILL AG: registerFunction, t[(nm, ar)] == k)",
         file=A, targets=TF,
         old="    functions[f] = func\n    for k in 1:length(ar_funcdefs)\n",
         new="    functions[f] = func + 1\n    for k in 1:length(ar_funcdefs)\n"),
    dict(id="ARITHGAP1-RF2 registerFunction stores nothing (KILL AG: registerFunction, t[(nm, ar)] == k)",
         file=A, targets=TF,
         old="    functions[f] = func\n    for k in 1:length(ar_funcdefs)\n",
         new="    for k in 1:length(ar_funcdefs)\n"),
    dict(id="ARITHGAP1-RF3 registerFunction answers a 1-based index (KILL AG: registerFunction, index k - 1)",
         file=A, targets=TF,
         old="        ar_funcdefs[k] == f && return k - 1\n",
         new="        ar_funcdefs[k] == f && return k\n"),
    dict(id="ARITHGAP1-RF4 registerFunction skips the first entry (KILL AG: registerFunction, (:+, 2) is index 0)",
         file=A, targets=TF,
         old="    for k in 1:length(ar_funcdefs)\n        ar_funcdefs[k] == f && return k - 1\n",
         new="    for k in 2:length(ar_funcdefs)\n        ar_funcdefs[k] == f && return k - 1\n"),
    dict(id="ARITHGAP1-RF5 registerFunction answers 0 for a functor with no entry (KILL AG: registerFunction, :nosuch is -1)",
         file=A, targets=TF,
         old="    return -1\nend\n\n# PORT: pl-arith.c registerBuiltinFunctions",
         new="    return 0\nend\n\n# PORT: pl-arith.c registerBuiltinFunctions"),
    dict(id="ARITHGAP1-RF6 registerFunction finds the entry by name alone (KILL AG: registerFunction, -/1 is index 4, not -/2's 1)",
         file=A, targets=TF,
         old="        ar_funcdefs[k] == f && return k - 1\n",
         new="        ar_funcdefs[k][1] == f[1] && return k - 1\n"),
    # -- registerBuiltinFunctions --
    dict(id="ARITHGAP1-RB1 registerBuiltinFunctions leaves out the last entry (KILL AG: the table holds 79 functors)",
         file=A, targets=TF,
         old="    for k in 1:length(ar_funcdefs)\n        registerFunction(functions, ar_funcdefs[k], k)\n",
         new="    for k in 1:(length(ar_funcdefs) - 1)\n        registerFunction(functions, ar_funcdefs[k], k)\n"),
    dict(id="ARITHGAP1-RB2 registerBuiltinFunctions leaves out the first entry (KILL AG: the table holds 79 functors)",
         file=A, targets=TF,
         old="    for k in 1:length(ar_funcdefs)\n        registerFunction(functions, ar_funcdefs[k], k)\n",
         new="    for k in 2:length(ar_funcdefs)\n        registerFunction(functions, ar_funcdefs[k], k)\n"),
    dict(id="ARITHGAP1-RB3 registerBuiltinFunctions registers the position minus one (KILL AG: t[(:+, 2)] == 1)",
         file=A, targets=TF,
         old="        registerFunction(functions, ar_funcdefs[k], k)\n",
         new="        registerFunction(functions, ar_funcdefs[k], k - 1)\n"),
    dict(id="ARITHGAP1-RB4 registerBuiltinFunctions empties the table first (KILL AG: a foreign entry is kept)",
         file=A, targets=TF,
         old="function registerBuiltinFunctions(functions::ArithFunctionTable)::Nothing\n",
         new="function registerBuiltinFunctions(functions::ArithFunctionTable)::Nothing\n    empty!(functions)\n"),
    # -- cleanupArith --
    dict(id="ARITHGAP1-CL1 cleanupArith empties nothing (KILL AG: cleanupArith, the table is empty)",
         file=A, targets=TF,
         old="    empty!(functions)\n    return nothing\n",
         new="    nothing\n    return nothing\n"),
    dict(id="ARITHGAP1-CL2 cleanupArith removes one entry only (KILL AG: cleanupArith, the table is empty)",
         file=A, targets=TF,
         old="    empty!(functions)\n    return nothing\n",
         new="    delete!(functions, (:+, 2))\n    return nothing\n"),
    # -- seed_from_crypt_context, seed_random, init_random --
    dict(id="ARITHGAP1-SC1 seed_from_crypt_context answers true (KILL AG: seed_from_crypt_context === false)",
         file=A, targets=TS,
         old="        return false\n    end\nend\n\n# PORT: pl-arith.c seed_random",
         new="        return true\n    end\nend\n\n# PORT: pl-arith.c seed_random"),
    dict(id="ARITHGAP1-SC2 seed_random never seeds from a device (KILL AG: seed_random leaves the default state)",
         file=A, targets=TS,
         old='if !seed_from_dev(ld, "/dev/urandom") &&',
         new='if false &&'),
    dict(id="ARITHGAP1-SC3 seed_random drops the crypt-context term (EQUIVALENT: the term is `true`)",
         file=A, targets=TS,
         old=' &&\n        !seed_from_crypt_context(ld)\n',
         new='\n',
         equivalent="src/pl-arith.jl seed_random: seed_from_crypt_context returns false, so `!seed_from_crypt_context(ld)` is true and `A && B && true` is `A && B`."),
    dict(id="ARITHGAP1-SC4 seed_random negates the crypt-context term (EQUIVALENT while a device seeds)",
         file=A, targets=TS,
         old='!seed_from_crypt_context(ld)\n        key',
         new='seed_from_crypt_context(ld)\n        key',
         equivalent="src/pl-arith.jl seed_random: the third term is reached only when /dev/urandom and /dev/random both failed to seed, which does not happen on a test host; there the clock seed is skipped, the state stays the default."),
    dict(id="ARITHGAP1-IR1 init_random seeds on every call (KILL AG: init_random keeps an existing state; RN: set_random then random)",
         file=A, targets=TI,
         old="    if isempty(ld.random_state)\n        resize!(ld.random_state, MT_N + 1)\n",
         new="    if true\n        resize!(ld.random_state, MT_N + 1)\n"),
    dict(id="ARITHGAP1-IR2 init_random does not seed from the system (KILL AG: init_random leaves the default state)",
         file=A, targets=TI,
         old="        seed_random(ld)\n    end\n    return nothing\nend\n\n# GMP source",
         new="        nothing\n    end\n    return nothing\nend\n\n# GMP source"),
]
