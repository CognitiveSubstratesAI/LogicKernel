# ORIGINAL: white-box rows of the class-A functions of pl-index.c SMALL6 ported (`canIndex`, `index_of_word`, `free_keys_in_assessment_set`, `free_assessment_set`, `sizeofClauseIndex`); swipl cannot be asked for them (C helpers, `sizeofClauseIndex` is the byte count of C structs), so the expected values are HAND-WRITTEN from pl-index.c and pl-incl.h at the pin 18168e62 (a comment per row names the C line's logic).
# test/core_lang/test_index_small6.jl — src/pl-index.jl.
#   * canIndex(argv[i]): false for an unbound or attributed variable, true for everything else, references followed (pl-index.c:202-216);
#     here on the argv views (`argv_frame`, `argv_cells`), the negation of `_argv_is_var`;
#   * index_of_word(w) is indexOfWord(w) (pl-index.c:254-257): the key `_index_key_loc` gives, 0 for a variable, the atom word for an atom, the
#     functor word for a compound;
#   * free_keys_in_assessment_set / free_assessment_set (pl-index.c:2484-2497): the keys of every assessment are gone, the assessments stay;
#     then the set itself is released;
#   * sizeofClauseIndex(ci) (pl-index.c:3797-3817): sizeof(clause_index) 48, and for a realised index buckets * sizeof(clause_bucket) 32
#     + size * usize + (clause_refs of the first bucket's chain with key 0) * buckets * usize, usize = 72 (SIZEOF_CREF_LIST) for a list index,
#     24 (SIZEOF_CREF_CLAUSE) otherwise (LP64 sizes measured with gcc on the pin's structs).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the keys and the clause references ride the term layer: src/pl-index.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"An engine with an open foreign frame and one term reference per value of `vs`, each put: `(ld, t)`."
function _s6_engine(::Type{T}, vs::Vector{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v)
    end
    return ld, t
end

"The chain of clause references holding `keys`, in order (`nothing` for no key)."
function _s6_chain(::Type{T}, keys::Vector{UInt64}) where {T}
    head = nothing
    for k in reverse(keys)
        head = LK.ClauseRef{T}(head, k, nothing, nothing)
    end
    return head
end

"A clause index of `buckets` buckets and `size` clauses whose first bucket chains `keys`; unrealised (no entries) when `buckets` is 0."
function _s6_index(
    ::Type{T}, buckets::Int, size::Int, is_list::Bool, keys::Vector{UInt64}
) where {T}
    entries = nothing
    if buckets > 0
        entries = LK.ClauseBucket{T}[LK.ClauseBucket{T}() for _ in 1:buckets]
        entries[1].head = _s6_chain(T, keys)
    end
    return LK.ClauseIndex{T}(
        UInt32(buckets), UInt32(size), UInt32(0), UInt32(0), UInt32(0), is_list, false,
        false,
        false, false, (0x00, 0x00, 0x00, 0x00), ntuple(_ -> 0xff, 8), 1.0f0, UInt64(0),
        LK.GOOD_NEVER, entries
    )
end

@testset "canIndex (pl-index.c:202)" begin
    vs = _R[
        _rs("a"),
        _rv(1),
        _rf("f", _rs("a")),
        _rg(Int64(7)),
        _rg(2.5),
        _rv(2),
        _rv(3),
        _rs("x"),
        _rnil()
    ]
    ld, t = _s6_engine(_R, vs)
    av = LK.argv_frame(ld, t)
    # TAG_VAR: false; everything else (atom, compound, number, float, []) true
    @test !LK.canIndex(av, 1) && !LK.canIndex(av, 5) && !LK.canIndex(av, 6)
    for i in (0, 2, 3, 4, 7, 8)
        @test LK.canIndex(av, i)
    end
    # canIndex is the negation of is_var on every position
    for i in 0:(length(vs) - 1)
        @test LK.canIndex(av, i) == !LK._argv_is_var(av, i)
    end
    # TAG_REFERENCE: the chain is followed; variable 2 bound to variable 3 stays a variable, then bound to an atom it can be indexed
    @test LK.do_unify_cells(ld, -(t + 6), -(t + 7)) == LK.BOOLEX_TRUE
    @test !LK.canIndex(av, 5) && !LK.canIndex(av, 6)
    @test LK.do_unify_cells(ld, -(t + 6), -(t + 8)) == LK.BOOLEX_TRUE
    @test LK.canIndex(av, 5) && LK.canIndex(av, 6)
    # the argument cells of a compound: p(f(a), V)
    ld2, t2 = _s6_engine(_R, _R[_rf("p", _rf("f", _rs("a")), _rv(1))])
    w = ld2.slots[t2 + 1]
    @test LK._is_gcompound(w)
    ac = LK.argv_cells(ld2, LK.valPtr(w))
    @test LK.canIndex(ac, 0)
    @test !LK.canIndex(ac, 1)
end

@testset "index_of_word (pl-index.c:254)" begin
    vs = _R[
        _rs("a"),
        _rv(1),
        _rf("f", _rs("a")),
        _rf("f", _rs("b")),
        _rf("g", _rs("a")),
        _rg(Int64(7)),
        _rg("str"),
        _rnil()
    ]
    ld, t = _s6_engine(_R, vs)
    av = LK.argv_frame(ld, t)
    keys = LK.word[]
    for i in 0:(length(vs) - 1)
        k, w, p = LK._deref_loc(ld, LK._argv_loc(av, i))
        push!(keys, LK.index_of_word(ld, k, w, p))
        # the non-inlined copy of indexOfWord: the same key as every other reader of the word
        @test keys[end] == LK._argv_key(av, i)
        @test keys[end] == LK._index_key_loc(ld, k, w, p)
    end
    @test keys[1] == LK._atom_word!(ld, _rs("a"))                       # TAG_ATOM: the atom_t
    @test keys[2] == 0                                                  # TAG_VAR: 0
    @test keys[3] == LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rs("f")), 1)   # TAG_COMPOUND: its functor_t
    @test keys[3] == keys[4] && keys[3] != keys[5]                      # the functor, not the arguments
    ld.int_word_keys && @test keys[6] == LK.consInt(7)                  # TAG_INTEGER, STG_INLINE: the word
    @test keys[7] != 0                                                  # an indirect string: a hashed, non-zero key
    @test keys[8] == LK.ATOM_nil
    # getIndexOfTerm is indexOfWord of the term reference's word
    @test LK.index_of_word(ld, LK._deref_loc(ld, -(t + 3))...) ==
        LK.getIndexOfTerm(ld, t + 2)
end

@testset "free_keys_in_assessment_set, free_assessment_set (pl-index.c:2484, :2493)" begin
    as = LK.init_assessment_set()
    a1 = LK.alloc_assessment!(as, (0x01, 0x00, 0x00, 0x00))
    a2 = LK.alloc_assessment!(as, (0x02, 0x00, 0x00, 0x00))
    a3 = LK.alloc_assessment!(as, (0x01, 0x02, 0x00, 0x00))
    a1.keys = LK.key_asm[LK.key_asm(UInt64(5), UInt32(2), UInt32(0))]
    a3.keys = LK.key_asm[
        LK.key_asm(UInt64(6), UInt32(1), UInt32(1)),
        LK.key_asm(UInt64(7), UInt32(1), UInt32(0))
    ]
    a3.size = 2
    @test a1.keys !== nothing && a2.keys === nothing && a3.keys !== nothing
    # the keys of each assessment go (free(a->keys) where non-NULL); nothing else of the assessment or the set changes
    @test LK.free_keys_in_assessment_set!(as) === nothing
    @test a1.keys === nothing && a2.keys === nothing && a3.keys === nothing
    @test length(as.assessments) == 3
    @test a3.size == 2 && a3.args == LK.canonicalHap((0x01, 0x02, 0x00, 0x00))
    # freeing keys of a set that holds none is a no-op, and the empty set is fine
    @test LK.free_keys_in_assessment_set!(as) === nothing
    @test LK.free_keys_in_assessment_set!(LK.init_assessment_set()) === nothing
    # free_assessment_set: the array of the set is released
    @test LK.free_assessment_set!(as) === nothing
    @test isempty(as.assessments)
    @test LK.free_assessment_set!(LK.init_assessment_set()) === nothing
end

@testset "sizeofClauseIndex (pl-index.c:3797)" begin
    # the LP64 sizes of the structs (pl-incl.h:1569, :1715, :1738, SIZEOF_CREF_* at :1581-1583)
    @test LK.SIZEOF_CLAUSE_INDEX == 64
    @test LK.SIZEOF_CLAUSE_BUCKET == 32
    @test LK.SIZEOF_CREF_LIST == 72
    @test LK.SIZEOF_CREF_CLAUSE_BYTES == 24
    # no entries: sizeof(*ci) only
    @test LK.sizeofClauseIndex(_s6_index(_R, 0, 0, false, UInt64[])) == 64
    @test LK.sizeofClauseIndex(_s6_index(_R, 0, 9, true, UInt64[])) == 64
    # 4 buckets, 3 clauses, no variable key in the first bucket: 64 + 4*32 + 3*24
    @test LK.sizeofClauseIndex(_s6_index(_R, 4, 3, false, UInt64[11, 12])) == 64 + 128 + 72
    # a variable clause (key 0) of the first chain is counted in every bucket: two of them add 2 * 4 * 24
    @test LK.sizeofClauseIndex(_s6_index(_R, 4, 3, false, UInt64[0, 11, 0])) ==
        64 + 128 + 72 + 192
    # a list index: usize is SIZEOF_CREF_LIST: 64 + 2*32 + 5*72 + 1*2*72
    @test LK.sizeofClauseIndex(_s6_index(_R, 2, 5, true, UInt64[0, 9])) ==
        64 + 64 + 360 + 144
    # only the FIRST bucket's chain is scanned for key 0
    ci = _s6_index(_R, 2, 4, false, UInt64[3])
    ci.entries[2].head = _s6_chain(_R, UInt64[0, 0])
    @test LK.sizeofClauseIndex(ci) == 64 + 64 + 96
    # the empty first chain adds nothing
    @test LK.sizeofClauseIndex(_s6_index(_R, 8, 0, false, UInt64[])) == 64 + 256
end
