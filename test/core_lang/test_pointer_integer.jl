# ORIGINAL: the conformance suite of the term interface's pointer integer (swipl-devel 0bf03c7fb) on every term type;
# upstream's own tests (tests/core_lang/test_ptrint.pl) are of the built-ins and are in test_ptrint_swipl.jl.
# TERM TYPES PER CHUNK: ALL — src/term_interface.jl, src/default_term.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test
using LogicKernel

const LK = LogicKernel
const _UT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "pointer integers: the term interface" begin
    p = mk_pointer(_UT, Int64(42))
    i = mk_gnd(_UT, Int64(42))
    @test is_pointer_integer(p)
    @test !is_pointer_integer(i)
    @test !is_pointer_integer(mk_sym(_UT, :a))
    @test !is_pointer_integer(mk_gnd(_UT, 42.0))
    # an integer for every type test, the address its value
    @test number_kind(p) === LK.NUM_INTEGER
    @test integer_is_int64(p) && int64_value(p) == 42
    # never identical to the plain integer; directly after it
    @test atomic_compare(i, p) == -1
    @test atomic_compare(p, i) == 1
    @test atomic_compare(p, mk_pointer(_UT, Int64(42))) == 0
    @test gnd_equal(p, mk_pointer(_UT, Int64(42)))
    @test !gnd_equal(p, i) && !gnd_equal(i, p)
    # by value first: 41 < ptr(42) < 43
    @test atomic_compare(mk_gnd(_UT, Int64(41)), p) == -1
    @test atomic_compare(p, mk_gnd(_UT, Int64(43))) == -1
    @test atomic_compare(mk_gnd(_UT, 42.0), p) == -1                    # a float before the integer of its value
    # the identity rules of plain numbers do not change
    @test atomic_compare(mk_gnd(_UT, 1.0), mk_gnd(_UT, Int64(1))) == -1
    @test !gnd_equal(mk_gnd(_UT, 1.0), mk_gnd(_UT, Int64(1)))
end

# The engine's cases, one goal each that succeeds exactly when a pointer integer is kept apart from the plain
# integer of its value where swipl 11.1.0 keeps them apart (probed with pin af9e2e7e: compare, msort, is_address;
# the rest are the cases of upstream's tests/core_lang/test_ptrint.pl).
include(joinpath(@__DIR__, "rules_common.jl"))

@testset "pointer integers: the engine keeps them apart from plain integers" begin
    P, I, X, Y, R, T = _rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6)
    ptr = _rconj(
        _rf("\$fast_record", _rf("f", _rs("x")), P), _rf("is", I, _rf("+", P, _rg(0)))
    )
    holds(g...) = !isempty(_rcall(_rdb(_R[]), _rconj(ptr, g...)))
    no(g) = _rf("\\+", g)
    # type tests, arithmetic, identity
    @test holds(_rf("integer", P), _rf("number", P), _rf("=:=", I, P))
    @test holds(_rf("\\==", I, P), no(_rf("=", I, P)))
    # the standard order: directly after the plain integer
    @test holds(_rf("compare", _rs("<"), I, P), _rf("compare", _rs(">"), P, I))
    @test holds(_rf("msort", _rlist(P, I), _rlist(I, P)))
    @test holds(_rf("sort", _rlist(P, I, P), _rlist(I, P)))
    # is_address/1
    @test holds(_rf("is_address", P))
    @test holds(no(_rf("is_address", I)), no(_rf("is_address", _rg(42))))
    # writing and reading give the plain integer
    @test holds(_rf("term_to_atom", P, X), _rf("term_to_atom", Y, X), _rf("==", Y, I))
    # clauses: the head (H_PTRINT), its key, the body (B_PTRINT), the decompiler
    @test holds(_rf("assertz", _rf("pp_h", P)), no(_rf("pp_h", I)), _rf("pp_h", P))
    @test holds(
        _rf("assertz", _rf("pp_h", P)), _rf("clause", _rf("pp_h", X), _rs("true")),
        _rf("==", X, P)
    )
    @test holds(
        _rf("assertz", _rf("pp_idx", P, _rs("a"))),
        _rf("assertz", _rf("pp_idx", I, _rs("b"))),
        _rf("findall", X, _rf("pp_idx", P, X), _rlist(_rs("a"))),
        _rf("findall", Y, _rf("pp_idx", I, Y), _rlist(_rs("b")))
    )
    # the two keys differ, so a call leaves no choice point (argKey's H_PTRINT)
    for (key, val) in ((P, "a"), (I, "b"))
        goal = _rconj(
            ptr, _rf("assertz", _rf("pp_key", P, _rs("a"))),
            _rf("assertz", _rf("pp_key", I, _rs("b"))), _rf("pp_key", key, _rs(val))
        )
        sols = _rcall(_rdb(_R[]), _rconj(goal))
        @test length(sols) == 1 && sols[1][2]
    end
    @test holds(
        _rf("assertz", _rf(":-", _rf("pp_b", X), _rf("=", X, P))),
        _rf("pp_b", Y), _rf("==", Y, P)
    )
    # new code: X = P moves into the head, the clause is a fact (swipl 11.1.0); the body of dynamic code keeps it
    @test holds(
        _rf("assertz", _rf(":-", _rf("pp_b", X), _rf("=", X, P))),
        _rf("clause", _rf("pp_b", Y), _rs("true")), _rf("==", Y, P)
    )
    @test holds(
        _rf("dynamic", _rf("/", _rs("pp_d"), _rg(1))),
        _rf("assertz", _rf(":-", _rf("pp_d", X), _rf("=", X, P))),
        _rf("clause", _rf("pp_d", Y), _rf("=", Y, R)), _rf("==", R, P)
    )
    # records keep it, external records do not
    @test holds(
        _rf("recorda", _rs("pp_k"), P, R), _rf("recorded", _rs("pp_k"), X, R),
        _rf("erase", R), _rf("==", X, P)
    )
    @test holds(
        _rf("fast_term_serialized", P, X), _rf("fast_term_serialized", Y, X),
        _rf("==", Y, I)
    )
    # inside a compound too: an external record holds the plain integer (compileTermToHeap: `!info->external`)
    @test holds(
        _rf("fast_term_serialized", _rf("g", P), X), _rf("fast_term_serialized", Y, X),
        _rf("==", Y, _rf("g", I))
    )
    # a compiled trie (T_PTRINT)
    @test holds(
        _rf("trie_new", T), _rf("trie_insert", T, _rf("k", P), P),
        _rf("trie_gen_compiled", T, _rf("k", X), Y), _rf("==", X, P), _rf("==", Y, P),
        no(_rf("trie_lookup", T, _rf("k", I), R))
    )
end

# pl-trie.c compile_trie_node: the key TAGEX_PTRINT is T_PTRINT, TAGEX_SMALLINT is T_SMALLINT. swipl 11.1.0 names them
# (`t_smallint`, ...) for `'$trie_compile'/2` and `'$fetch_vm'/4`; a pointer integer exists only inside the engine.
@testset "pointer integers: the instructions of a compiled trie" begin
    P, I, C, L, N, PC, Ins, F, Fs, H, E, T, X = ntuple(_rv, 13)
    clause(head, body...) = _rf("assertz", _rf(":-", head, _rconj(body...)))
    # pp_names(C, PC, Names): the names of the instructions from PC on
    walk = clause(
        _rf("pp_names", C, PC, L),
        _rf(
            ";",
            _rf(
                "->",
                _rconj(
                    _rf("catch", _rf("\$fetch_vm", C, PC, N, Ins), E, _rs("fail")),
                    _rf("\\==", N, PC)
                ),
                _rconj(
                    _rf("=..", Ins, _rcons(F, H)), _rf("=", L, _rcons(F, Fs)),
                    _rf("pp_names", C, N, Fs)
                )
            ),
            _rf("=", L, _rnil())
        )
    )
    has = _rconj(
        _rf("assertz", _rf("pp_has", X, _rcons(X, H))),
        clause(_rf("pp_has", X, _rcons(H, T)), _rf("pp_has", X, T))
    )
    "The listing of the trie whose one key is `k(key)` has `yes` and not `no`."
    function listed(key, yes, no)
        goal = _rconj(
            _rf("\$fast_record", _rf("f", _rs("x")), P), _rf("is", I, _rf("+", P, _rg(0))),
            walk, has, _rf("trie_new", T), _rf("trie_insert", T, _rf("k", key), _rs("v")),
            _rf("\$trie_compile", T, C), _rf("pp_names", C, _rg(0), L),
            _rf("pp_has", _rs(yes), L), _rf("\\+", _rf("pp_has", _rs(no), L))
        )
        return !isempty(_rcall(_rdb(_R[]), goal))
    end
    @test listed(P, "t_ptrint", "t_smallint")
    @test listed(I, "t_smallint", "t_ptrint")
end
