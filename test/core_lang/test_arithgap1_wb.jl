# ORIGINAL: white-box rows of the pl-arith.c functions ARITHGAP1 writes (seed_from_crypt_context, registerFunction,
# registerBuiltinFunctions, cleanupArith) and of seed_random/init_random, which call the first — no swipl-devel counterpart for a
# C-level table of the evaluator. The one question swipl 10.1.20 (the pin) CAN answer is which functors are evaluable: the
# table registerBuiltinFunctions fills must hold exactly those. test_arithgap1_wb.pl prints them (sorted, name as a code list,
# arity), test_arithgap1_wb.out is its output at the pin (evidence/ARITHGAP1/probe_curfn.{pl,out} are the same files); when
# `swipl` is on PATH the .out is checked against a live run too, so it cannot go stale. Hand-written (swipl cannot answer): the
# 1-based entry position of a functor in `ar_funcdefs` (`+`/2 first, `roundtoward`/2 last, as the file's PORT comment of
# ar_funcdefs says), the return values of the table functions (the kernel's own representation, DIVERGES in src/pl-arith.jl).
# NOT RUN when written (edit-only step): the first run may need a correction of an expectation.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the table's keys are atom names, read through the term layer: src/pl-arith.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _AG_OUT = joinpath(@__DIR__, "test_arithgap1_wb.out")
const _AG_PL = joinpath(@__DIR__, "test_arithgap1_wb.pl")

"The key of the atom `nm` (what `indexArithFunction` takes)."
_ag_key(nm::Symbol) = LK.sym_key(LK.mk_sym(_AG, nm))

"The (name, arity) pairs of a swipl output (`count N`, then `[codes] arity` lines), and N."
function _ag_parse(text::AbstractString)
    lines = split(chomp(text), '\n'; keepempty=false)
    n = parse(Int, split(lines[1])[2])
    @assert startswith(lines[1], "count ")
    pairs = Tuple{Symbol, Int}[]
    for l in lines[2:end]
        m = match(r"^\[([0-9,]*)\] (\d+)$", l)
        m === nothing && error("unparsable line: $l")
        codes = parse.(Int, split(m[1], ','; keepempty=false))
        push!(pairs, (Symbol(String(Char.(codes))), parse(Int, m[2])))
    end
    return n, pairs
end

"A fresh engine (no boot): its global and local data."
function _ag_engine()
    gd = LK.PL_global_data{_AG}()
    return gd, LK.PL_local_data{_AG}(gd)
end

"The generator state of a fresh `gmp_randinit_mt` at seed 5489 (what `init_random` makes before it seeds from the system)."
function _ag_default_state()
    st = zeros(UInt32, LK.MT_N + 1)
    LK._mt_randseed!(st, BigInt(5489))
    return st
end

@testset "ARITHGAP1: the evaluable functors == swipl's, through registerBuiltinFunctions" begin
    n, sw = _ag_parse(read(_AG_OUT, String))
    @test n == 79 && length(sw) == n                 # not vacuous: the pin's table, read through one parser
    @test length(unique(sw)) == n
    @test length(LK.ar_funcdefs) == n

    t = LK.ArithFunctionTable()
    @test isempty(t)
    @test LK.registerBuiltinFunctions(t) === nothing
    @test length(t) == n
    @test Set(keys(t)) == Set(sw)                    # the same functors as swipl's current_arithmetic_function/1
    @test Set(keys(t)) == Set(LK.ar_funcdefs)
    for k in eachindex(LK.ar_funcdefs)
        @test t[LK.ar_funcdefs[k]] == k              # the value is the entry's 1-based position in ar_funcdefs
    end
    @test t[(:+, 2)] == 1                            # the first entry
    @test t[(:roundtoward, 2)] == n                  # the last entry
    @test t[(:-, 1)] == 5 && t[(:-, 2)] == 2         # same name, two arities, two entries
    @test t[(:atan2, 2)] == t[(:atan, 2)] + 1        # atan/2 and atan2/2 are neighbours (they share ar_atan2)
    @test !haskey(t, (:+, 3)) && !haskey(t, (:foo, 1)) && !haskey(t, (:sin, 2))

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "ARITHGAP1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        live = read(
            pipeline(`swipl -q -g main -t halt $_AG_PL`; stdin=devnull, stderr=devnull),
            String
        )
        @test live == read(_AG_OUT, String)          # the .out is swipl's, still
    end
end

@testset "ARITHGAP1: registerFunction (the index it returns, the entry it stores)" begin
    t = LK.ArithFunctionTable()
    # for every ported functor the index is indexArithFunction's: the 0-based position in ar_funcdefs
    for k in eachindex(LK.ar_funcdefs)
        nm, ar = LK.ar_funcdefs[k]
        @test LK.registerFunction(t, (nm, ar), k) ==
            LK.indexArithFunction(_AG, _ag_key(nm), ar) == k - 1
        @test t[(nm, ar)] == k
    end
    @test length(t) == length(LK.ar_funcdefs)
    # a functor with no entry in ar_funcdefs: index -1, and the table still stores it
    t2 = LK.ArithFunctionTable()
    @test LK.registerFunction(t2, (:nosuch, 3), 42) == -1
    @test t2[(:nosuch, 3)] == 42
    @test LK.registerFunction(t2, (:+, 3), 7) == -1  # right name, wrong arity
    @test t2[(:+, 3)] == 7 && length(t2) == 2
    # re-registering overwrites, and answers the same index
    @test LK.registerFunction(t2, (:+, 2), 5) == 0
    @test t2[(:+, 2)] == 5
    @test LK.registerFunction(t2, (:+, 2), 9) == 0
    @test t2[(:+, 2)] == 9 && length(t2) == 3
    @test LK.registerFunction(t2, (:roundtoward, 2), 1) == length(LK.ar_funcdefs) - 1   # the last index
    @test LK.registerFunction(t2, (:pi, 0), 1) ==
        LK.indexArithFunction(_AG, _ag_key(:pi), 0) >= 0
end

@testset "ARITHGAP1: registerBuiltinFunctions on a table that holds entries; cleanupArith" begin
    t = LK.ArithFunctionTable()
    t[(:+, 2)] = 999                                 # a stale value is overwritten ...
    t[(:nosuch, 3)] = 7                              # ... a foreign entry is kept (upstream only writes its own indexes)
    LK.registerBuiltinFunctions(t)
    @test t[(:+, 2)] == 1
    @test t[(:nosuch, 3)] == 7
    @test length(t) == length(LK.ar_funcdefs) + 1
    # registering twice changes nothing
    snap = copy(t)
    LK.registerBuiltinFunctions(t)
    @test t == snap

    other = LK.ArithFunctionTable((:keep, 1) => 1)
    @test LK.cleanupArith(t) === nothing
    @test isempty(t)                                 # every entry gone, the foreign one too
    @test length(other) == 1 && other[(:keep, 1)] == 1   # another table is untouched
    @test LK.cleanupArith(t) === nothing             # an empty table: nothing happens
    @test isempty(t)
    # the table can be filled again after cleanup
    LK.registerBuiltinFunctions(t)
    @test length(t) == length(LK.ar_funcdefs)
end

@testset "ARITHGAP1: seed_from_crypt_context, seed_random, init_random" begin
    _, ld = _ag_engine()
    # the POSIX arm of the C: false, and the state is untouched
    @test isempty(ld.random_state)
    @test LK.seed_from_crypt_context(ld) === false
    @test isempty(ld.random_state)
    resize!(ld.random_state, LK.MT_N + 1)
    LK._mt_randseed!(ld.random_state, BigInt(5489))
    before = copy(ld.random_state)
    @test LK.seed_from_crypt_context(ld) === false
    @test ld.random_state == before                  # nothing was seeded

    # seed_random reseeds from the system: the state leaves the default seed (5489) ...
    @test before == _ag_default_state()
    @test LK.seed_random(ld) === nothing
    @test length(ld.random_state) == LK.MT_N + 1
    @test ld.random_state != before
    # ... and a second call seeds again, from the device (a character device on Linux): another state
    if Base.Filesystem.ischardev(stat("/dev/urandom"))
        after1 = copy(ld.random_state)
        LK.seed_random(ld)
        @test ld.random_state != after1
    end

    # init_random: makes the state on first use (default seed, then seed_random) and does not reseed afterwards
    _, ld2 = _ag_engine()
    @test isempty(ld2.random_state)
    @test LK.init_random(ld2) === nothing
    @test length(ld2.random_state) == LK.MT_N + 1
    @test ld2.random_state != _ag_default_state()    # seed_random ran
    st = copy(ld2.random_state)
    LK.init_random(ld2)
    @test ld2.random_state == st                     # a state that exists is kept
end
