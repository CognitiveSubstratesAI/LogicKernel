# ORIGINAL: white-box rows of the pl-index.c functions that changed between swipl 10.1.20 and 10.1.21 (assess_remove_duplicates, indexableCompound,
# get_existing_index, sort_indexes through set_candidate_indexes). The two predicates are those of upstream's own tests `word_frame` and `catch_all` (tests/db/test_jit.pl).
# test/db/test_sync10121_index.jl — 10.1.21; the installed swipl is 10.1.20 and answers differently (named at each row), so the expected
# values come from the C of V10.1.21 and from its tests/db/test_jit.pl.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/SYNC10121C.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the index layer reads clause heads built on the term layer: src/pl-index.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_si_sym(n) = lk_sym(_SI, Symbol(n))
_si_gnd(v) = lk_gnd(_SI, v)
_si_e(f, xs...) = mk_expr(_SI, _SI[_si_sym(f), xs...])

"A booted database with its foreign frame open: `(gd, ld)`."
function _si_engine()
    gd = LK.PL_global_data{_SI}()
    ld = LK.PL_local_data{_SI}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The definition of the static predicate `name/arity` with the facts `rows`, each compiled and added at the end."
function _si_facts!(gd, ld, name::Symbol, rows)
    user = LK.MODULE_user(gd)
    pr = LK.lookupProcedure(_si_sym(name), length(first(rows)), user)
    for r in rows
        cl = LK.compileClause(gd, ld, _si_e(name, r...), nothing, pr, user)
        LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    end
    return pr.definition
end

"Run `set_candidate_indexes!` for at most 10 indexes, as the first call of a static predicate does."
_si_candidates!(gd, def) =
    LK.set_candidate_indexes!(gd, def, def.impl_clauses, 10, true, gd.clause_index)

"An assessment of argument 2 with the keys `counts` (key i occurs counts[i] times) and `var_count` clauses with a variable."
function _si_assessment(counts::Vector{Int}, var_count::Int)
    keys = LK.key_asm[]
    for (i, n) in enumerate(counts)
        push!(keys, LK.key_asm(UInt64(i) << 8, UInt32(n), UInt32(0)))
    end
    return LK.hash_assessment(
        (0x02, 0x00, 0x00, 0x00), length(keys), length(keys), var_count, 0, 0.0f0, 0.0f0,
        false, keys
    )
end

@testset "assess_remove_duplicates: a few clauses with a variable in a small table" begin
    gd, _ = _si_engine()
    conf = gd.clause_index
    @test LK.MAX_VAR_FRAC(conf) == 0.1f0
    # catch_all/2: 7 keys and one variable among 8 clauses. 1/7 > 0.1, but 1*7 <= 8, so it is an index; 10.1.20 refuses it.
    # speedup = 8*7/(8-1+1*7) = 4.0, no deviation
    a = _si_assessment(fill(1, 7), 1)
    @test LK.assess_remove_duplicates!(a, 8, conf)
    @test a.speedup == 4.0f0
    # var_count*size == clause_count is still an index (`>` in the C): 2 variables, 5 keys, 10 clauses
    a = _si_assessment([2, 2, 2, 1, 1], 2)
    @test LK.assess_remove_duplicates!(a, 10, conf)
    @test a.speedup > 0.0f0
    # one variable clause more than the clauses can pay for: 3*4 = 12 > 11
    a = _si_assessment([2, 2, 2, 2], 3)
    @test !LK.assess_remove_duplicates!(a, 11, conf)
    @test a.speedup == 0.0f0
    # not above max_var_fraction (2/20 == 0.1) the space does not matter, although 2*20 > 22
    a = _si_assessment(fill(1, 20), 2)
    @test LK.assess_remove_duplicates!(a, 22, conf)
    @test a.speedup > 0.0f0
end

@testset "catch_all/2: argument 2 is a candidate" begin
    gd, ld = _si_engine()
    rows = [
        [_si_gnd(i), _si_sym(c)] for
        (i, c) in enumerate(["a", "b", "c", "d", "e", "f", "g"])
    ]
    push!(rows, [_si_gnd(8), lk_var(_SI, UInt64(1))])
    def = _si_facts!(gd, ld, :catch_all, rows)
    @test _si_candidates!(gd, def)
    ix = LK.unify_index_pattern(def)
    # swipl 11.1.0's '$candidate_indexes'(catch_all(_, _), I, 10) gives this one alone: argument 1 is the primary index, and
    # create_good_indexes skips it for a predicate of at most min_clauses (10) clauses
    @test [d.arguments for d in ix] == [[2]]
    @test ix[1].speedup == 4.0f0
end

@testset "word_frame/3: the candidates are sorted by speedup" begin
    gd, ld = _si_engine()
    n = 200
    frame(i) =
        (
            k=i % 5;
            if k == 0
                _si_sym("adj")
            elseif k == 1
                _si_sym("noun")
            else
                _si_e("verb", _si_gnd(k % 3))
            end
        )
    rows = [[_si_gnd(i % (n ÷ 10)), frame(i), _si_gnd(i % (n ÷ 5))] for i in 1:n]
    def = _si_facts!(gd, ld, :word_frame, rows)
    @test _si_candidates!(gd, def)
    cip = def.impl_clauses.clause_indexes
    @test length(cip) >= 2
    @test LK.isSortedIndexes(cip)
    @test all(cip[i - 1].speedup >= cip[i].speedup for i in 2:length(cip))
    # the word index comes before every index on the frame alone (upstream's test: only argument 1 is realised by word_frame(5, adj, S))
    one = findfirst(c -> c.args == (0x01, 0x00, 0x00, 0x00), cip)
    two = findfirst(c -> c.args == (0x02, 0x00, 0x00, 0x00), cip)
    @test one !== nothing
    @test two === nothing || one < two
end

@testset "get_existing_index: every search starts at the first slot" begin
    mkci(arg) = LK.ClauseIndex{_SI}(
        UInt32(0), UInt32(0), UInt32(0), UInt32(0), UInt32(0), false, false, false,
        false,
        false, (UInt8(arg), 0x00, 0x00, 0x00), ntuple(_ -> 0xff, 8), 1.0f0, LK.gen_t(0),
        LK.GOOD_NEVER, nothing
    )
    c3, c1 = mkci(3), mkci(1)
    org = Union{Nothing, LK.ClauseIndex{_SI}}[LK.DEAD_INDEX, c3, c1]
    hint(arg) = (h=LK.hash_hints(); h.args=(UInt8(arg), 0x00, 0x00, 0x00); h)
    @test LK.get_existing_index(org, hint(1)) === c1
    @test LK.get_existing_index(org, hint(3)) === c3        # 10.1.20: not found after `c1`, its search had passed it
    @test LK.get_existing_index(org, hint(2)) === nothing
    @test LK.get_existing_index(nothing, hint(1)) === nothing
end

@testset "indexableCompound: the head may end inside the compound" begin
    gd, _ = _si_engine()
    lits = _SI[]
    pc(codes...) = LK.Code{_SI}(LK.code[codes...], lits, 1)
    # H_POP, or the instruction that ends the head after an H_R* last argument: no argument but variables
    for c in (
        LK.H_POP, LK.I_EXITCATCH, LK.I_EXITRESET, LK.I_EXITFACT, LK.I_EXIT, LK.I_ENTER,
        LK.I_SSU_COMMIT, LK.I_SSU_CHOICE
    )
        @test !LK.indexableCompound(gd, pc(LK.H_RLIST, LK.H_VOID, c))
    end
    @test LK.indexableCompound(gd, pc(LK.H_RLIST, LK.H_VOID, LK.H_NIL, LK.I_EXITFACT))
end
