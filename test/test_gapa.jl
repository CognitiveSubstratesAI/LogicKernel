# ORIGINAL: the unit test of GAPA (src/pl-alloc.jl): globalBlob, malloc_property/1 and set_malloc/1 of pl-alloc.c. Neither predicate exists in
# a swipl without tcmalloc (upstream registers them in initTCMalloc only when the weak symbols resolve), so there is no live differential:
# the expected values are the C text's own (read at the pin 18168e62, src/pl-alloc.c:865-880 globalBlob, :1610-1696 malloc_property,
# :1698-1730 set_malloc), the property source and the setter are fakes passed as the weak symbols' stand-ins. NOT RUN when written (edit-only lane).
# test/test_gapa.jl — globalBlob, pl_malloc_property1_va, pl_set_malloc1_va.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "term_under_test.jl"))
const _GA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_ganew() = (gd=LK.PL_global_data{_GA}(); (gd, LK.PL_local_data{_GA}(gd)))

# the property source: four of upstream's nine names answer, in the order of the table (1st, 2nd, 8th, 9th)
const _GA_PROPS = Dict(
    "generic.current_allocated_bytes" => 123456,
    "generic.heap_size" => 200000,
    "tcmalloc.pageheap_free_bytes" => 42,
    "tcmalloc.pageheap_unmapped_bytes" => 7
)
_ga_get(name::String) = get(_GA_PROPS, name, nothing)

"A setter that records what it was asked and refuses `tcmalloc.pageheap_free_bytes`."
function _ga_setter(log::Vector{Pair{String, Int}})
    return function (name::String, val::Int)
        name == "tcmalloc.pageheap_free_bytes" && return false
        push!(log, name => val)
        return true
    end
end

_ga_first() = LK.foreign_context{_GA}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_ga_redo(rc) = LK.foreign_context{_GA}(LK.FRG_REDO, UInt(rc), nothing)
_ga_cutted() = LK.foreign_context{_GA}(LK.FRG_CUTTED, UInt(0), nothing)

"A term reference to `name(val)`, or to `name(_)` for `val === nothing`; `name` an atom's text."
function _ga_prop(ld, name::Symbol, val::Union{Nothing, Int, Symbol})
    t = LK.PL_new_term_ref(ld)
    @assert LK.PL_unify_functor(ld, t, LK.mk_sym(_GA, name), 1)
    a = LK.PL_new_term_ref(ld)
    @assert LK._PL_get_arg(ld, 1, t, a)
    val isa Int && @assert LK.PL_unify_int64(ld, a, val)
    val isa Symbol && @assert LK.PL_unify_atom(ld, a, LK.mk_sym(_GA, val))
    return t
end

"`(name, value)` of the answer `name(Value)` the term reference `t` holds."
function _ga_answer(ld, t)
    na = LK.PL_get_name_arity(ld, t)
    a = LK.PL_new_term_ref(ld)
    @assert LK._PL_get_arg(ld, 1, t, a)
    return (LK.sym_text(na[1]), LK.PL_get_int64(ld, a))
end

"`(formal's name, text of its first argument)` of the pending exception `error(Formal, _)`; the exception is cleared."
function _ga_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    e1 = LK.PL_new_term_ref(ld)
    @assert LK._PL_get_arg(ld, 1, ex, e1)
    na = LK.PL_get_name_arity(ld, e1)
    a = LK.PL_new_term_ref(ld)
    @assert LK._PL_get_arg(ld, 1, e1, a)
    nb = LK.PL_get_name_arity(ld, a)
    LK.PL_clear_exception(ld)
    return (LK.sym_text(na[1]), LK.sym_text(nb[1]))
end

# tests of pl-alloc.c globalBlob
@testset "globalBlob" begin
    gd, ld = _ganew()
    # (len, lw = (len+8)/8, pad = lw*8-len): the header says how many data words and how many pad bytes (8 reads as 0 in the field, padHdr gives 8)
    sizes = ((5, 1, 3), (7, 1, 1), (8, 2, 8), (0, 1, 8), (16, 3, 8), (23, 3, 1))
    for (len, lw, pad) in sizes
        g0 = ld.gTop
        p = LK.globalBlob(ld, len, LK.TAG_STRING)
        @test p == g0 + 1                                   # Word p = allocGlobal(2 + lw): the first cell
        @test ld.gTop == g0 + 2 + lw                        # header, lw data words, header
        hdr = ld.gstack[p]
        @test hdr == LK.mkBlobHdr(lw, pad, LK.TAG_STRING)   # p[0] = m
        @test LK.wsizeofInd(hdr) == lw && LK.padHdr(hdr) == pad
        @test ld.gstack[p + lw] == 0                        # p[lw] = 0L: the last data word, pad bytes zero
        @test ld.gstack[p + lw + 1] == hdr                  # p[lw+1] = m: the closing header
    end
    p = LK.globalBlob(ld, 5, LK.TAG_FLOAT)                  # the tag is the header's
    @test ld.gstack[p] == LK.mkBlobHdr(1, 3, LK.TAG_FLOAT)
    @test ld.gstack[p] != LK.mkBlobHdr(1, 3, LK.TAG_STRING)
    @test ld.gstack[p + 2] == ld.gstack[p]
end

@testset "globalBlob: no room is NULL with the overflow raised, exactly at the limit is room" begin
    gd, ld = _ganew()
    ld.stacks_limit = LK._stacks_in_use(ld, 0) + 3          # a 5-byte blob takes 3 cells
    g0 = ld.gTop
    @test LK.globalBlob(ld, 5, LK.TAG_STRING) == g0 + 1     # exactly at the limit
    @test !ld.exception_processing
    gd2, ld2 = _ganew()
    ld2.stacks_limit = LK._stacks_in_use(ld2, 0) + 2        # one cell short
    h0 = ld2.gTop
    @test LK.globalBlob(ld2, 5, LK.TAG_STRING) == 0         # if ( !p ) return NULL
    @test ld2.exception_processing && ld2.outofstack === :global
    @test ld2.gTop >= h0                                    # the blob's cells were not laid (the ball's are)
    @test ld2.gstack[h0 + 1] != LK.mkBlobHdr(1, 3, LK.TAG_STRING)
end

# tests of pl-alloc.c malloc_property
@testset "malloc_property: tcmalloc_properties is upstream's table, in its order" begin
    @test LK.tcmalloc_properties == (
        "generic.current_allocated_bytes", "generic.heap_size",
        "tcmalloc.max_total_thread_cache_bytes",
        "tcmalloc.current_total_thread_cache_bytes",
        "tcmalloc.central_cache_free_bytes", "tcmalloc.transfer_cache_free_bytes",
        "tcmalloc.thread_cache_free_bytes", "tcmalloc.pageheap_free_bytes",
        "tcmalloc.pageheap_unmapped_bytes"
    )
    # the unresolved weak symbols: no property, nothing set
    @test LK.MallocExtension_GetNumericProperty("generic.heap_size") === nothing
    @test !LK.MallocExtension_SetNumericProperty("generic.heap_size", 1)
    # the predicates are registered only with tcmalloc: not in the table the kernel loads
    names = ("malloc_property", "set_malloc")
    @test !any(e -> e.predicate_name in names, LK.PL_predicates_from_alloc)
end

@testset "malloc_property: a given name answers its value, or fails" begin
    gd, ld = _ganew()
    t = _ga_prop(ld, Symbol("generic.heap_size"), nothing)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FTRUE
    @test _ga_answer(ld, t) == ("generic.heap_size", 200000)
    # the value is checked against the property
    t = _ga_prop(ld, Symbol("generic.heap_size"), 200000)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FTRUE
    t = _ga_prop(ld, Symbol("generic.heap_size"), 5)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FFALSE
    # a name of the table the source has no value for; a name not in the table; arity 2; an atom
    t = _ga_prop(ld, Symbol("tcmalloc.central_cache_free_bytes"), nothing)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FFALSE
    t = _ga_prop(ld, :heap_size, nothing)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FFALSE
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, t, LK.mk_sym(_GA, Symbol("generic.heap_size")))
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FFALSE
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_functor(ld, t, LK.mk_sym(_GA, Symbol("generic.heap_size")), 2)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get) == LK.FFALSE
    @test LK.PL_exception(ld, 0) == 0
    # the cut of a retry: true, nothing to free
    t = LK.PL_new_term_ref(ld)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_cutted(), _ga_get) == LK.FTRUE
end

@testset "malloc_property: a variable enumerates the names the source answers, in the table's order" begin
    gd, ld = _ganew()
    t = LK.PL_new_term_ref(ld)                              # older than the frame: its binding is trailed
    fid = LK.PL_open_foreign_frame(ld)
    want = [
        ("generic.current_allocated_bytes", 123456), ("generic.heap_size", 200000),
        ("tcmalloc.pageheap_free_bytes", 42), ("tcmalloc.pageheap_unmapped_bytes", 7)
    ]
    rc = LK.pl_malloc_property1_va(ld, t, 1, _ga_first(), _ga_get)
    for (i, w) in enumerate(want)
        @test rc != LK.FFALSE
        @test _ga_answer(ld, t) == w
        if i < length(want)
            @test rc != LK.FTRUE                            # a retry: PL_retry_address(pname)
            LK.PL_rewind_foreign_frame(ld, fid)
            @test LK.PL_is_variable(ld, t)
            rc = LK.pl_malloc_property1_va(ld, t, 1, _ga_redo(rc), _ga_get)
        else
            @test rc == LK.FTRUE                            # the table's last name answered: no more to try
        end
    end
    # a redo whose state is past the table's last name finds nothing (`for(; *pname; pname++)` ends at once)
    LK.PL_rewind_foreign_frame(ld, fid)
    past = _ga_redo(LK.PL_retry_address(10))
    @test LK.pl_malloc_property1_va(ld, t, 1, past, _ga_get) == LK.FFALSE
    @test LK.PL_exception(ld, 0) == 0
    # a source with no property: the enumeration fails at once (the kernel's own: no tcmalloc)
    LK.PL_rewind_foreign_frame(ld, fid)
    @test LK.pl_malloc_property1_va(ld, t, 1, _ga_first()) == LK.FFALSE
    @test LK.PL_is_variable(ld, t)
end

@testset "malloc_property: a redo resumes at the table position its state names" begin
    gd, ld = _ganew()
    t = LK.PL_new_term_ref(ld)
    fid = LK.PL_open_foreign_frame(ld)
    rc = LK.pl_malloc_property1_va(ld, t, 1, _ga_redo(LK.PL_retry_address(3)), _ga_get)
    @test _ga_answer(ld, t) == ("tcmalloc.pageheap_free_bytes", 42)   # names 3-7 have no value; the 8th answers
    @test rc != LK.FTRUE && rc != LK.FFALSE
    LK.PL_rewind_foreign_frame(ld, fid)
    rc = LK.pl_malloc_property1_va(ld, t, 1, _ga_redo(LK.PL_retry_address(9)), _ga_get)
    @test _ga_answer(ld, t) == ("tcmalloc.pageheap_unmapped_bytes", 7)
    @test rc == LK.FTRUE
end

# tests of pl-alloc.c set_malloc
@testset "set_malloc" begin
    gd, ld = _ganew()
    log = Pair{String, Int}[]
    set = _ga_setter(log)
    t = _ga_prop(ld, Symbol("generic.heap_size"), 5000)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FTRUE
    @test log == ["generic.heap_size" => 5000]
    # a name the setter refuses: permission_error(set, malloc_property, Prop)
    t = _ga_prop(ld, Symbol("tcmalloc.pageheap_free_bytes"), 1)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("permission_error", "set")
    @test length(log) == 1
    # the unresolved weak symbol (the kernel's own): every property of the table is refused
    t = _ga_prop(ld, Symbol("generic.heap_size"), 5000)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first()) == LK.FFALSE
    @test _ga_formal(ld) == ("permission_error", "set")
    # a name not in the table: domain_error(malloc_property, Prop)
    t = _ga_prop(ld, :heap_size, 5000)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("domain_error", "malloc_property")
    # no name(Size): type_error(malloc_property, Prop), for an atom and for arity 2
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, t, LK.mk_sym(_GA, Symbol("generic.heap_size")))
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("type_error", "malloc_property")
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_functor(ld, t, LK.mk_sym(_GA, Symbol("generic.heap_size")), 2)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("type_error", "malloc_property")
    # the size is checked first, as PL_get_size_ex raises: a non-integer, a negative size
    t = _ga_prop(ld, Symbol("generic.heap_size"), :abc)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("type_error", "integer")
    t = _ga_prop(ld, Symbol("generic.heap_size"), -1)
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("domain_error", "not_less_than_zero")
    t = _ga_prop(ld, :heap_size, :abc)                      # the size before the name
    @test LK.pl_set_malloc1_va(ld, t, 1, _ga_first(), set) == LK.FFALSE
    @test _ga_formal(ld) == ("type_error", "integer")
    @test log == ["generic.heap_size" => 5000]              # nothing else was set
end
