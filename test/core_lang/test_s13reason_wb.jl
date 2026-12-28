# ORIGINAL: S13REASON — pl-alloc.c initTCMalloc, malloc_property, set_malloc (:1650-1846) and pl-read.c atom_text_to_nfc (:981-1010) at
# swipl-devel af9e2e7e. The expected values are read off the C: the installed swipl has no tcmalloc, so its answer is only that of a process
# without it (test_allocgap2.jl, rows ag5 and ag6). tcmalloc is played by two C-callable functions below. NOT RUN when written (edit-only).
# TERM TYPES PER CHUNK: ALL — the predicates read and build terms: src/pl-alloc.jl, src/pl-read.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _RSN = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RSN_VALUES = Dict{String, Csize_t}()
const _RSN_SET = Tuple{String, Int}[]

function _rsn_get(name::Ptr{UInt8}, val::Ptr{Csize_t})::Cint
    v = get(_RSN_VALUES, unsafe_string(name), nothing)
    v === nothing && return Cint(0)
    unsafe_store!(val, v)
    return Cint(1)
end
function _rsn_set(name::Ptr{UInt8}, val::Csize_t)::Cint
    unsafe_string(name) == "generic.heap_size" && return Cint(0)
    push!(_RSN_SET, (unsafe_string(name), Int(val)))
    return Cint(1)
end
const _RSN_GET = @cfunction(_rsn_get, Cint, (Ptr{UInt8}, Ptr{Csize_t}))
const _RSN_PUT = @cfunction(_rsn_set, Cint, (Ptr{UInt8}, Csize_t))

function _rsn_values(pairs...)
    empty!(_RSN_VALUES)
    for (k, v) in pairs
        _RSN_VALUES[k] = v
    end
end
function _rsn_dbs()
    gd = LK.PL_global_data{_RSN}()
    return gd, LK.PL_local_data{_RSN}(gd)
end
function _rsn_term(ld, text::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text))
    return t
end
_rsn_text(ld, t) = String(copy(LK.PL_get_chars(ld, t, UInt32(LK.CVT_WRITEQ))))
"The formal term of the pending error, which is cleared; `nothing` without one."
function _rsn_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, formal)
    s = _rsn_text(ld, formal)
    LK.PL_clear_exception(ld)
    return s
end
_rsn_ctl(ctl, rc=0) = LK.control_t{_RSN}(ctl, UInt(rc), nothing)
_rsn_defined(gd, name) =
    let p = LK.isCurrentProcedure(sym_key(lk_sym(_RSN, name)), 1, LK.MODULE_system(gd))
        p !== nothing && LK.isDefinedProcedure(gd, p)
    end
_rsn_flag(gd) =
    let f = LK.current_prolog_flag(gd, "malloc")
        f === nothing ? nothing : String(sym_text(f.a))
    end

@testset "initTCMalloc: the flag and the predicates only where tcmalloc is in use" begin
    gd, ld = _rsn_dbs()
    LK.cleanupPrologFlags!(gd, ld)
    @test LK.initTCMalloc(gd, C_NULL, C_NULL) == 0
    _rsn_values("generic.current_allocated_bytes" => 100000)        # in_use > 100000
    @test LK.initTCMalloc(gd, _RSN_GET, _RSN_PUT) == 0
    @test _rsn_flag(gd) === nothing
    @test !_rsn_defined(gd, :malloc_property) && !_rsn_defined(gd, :set_malloc)

    _rsn_values("generic.current_allocated_bytes" => 100001)
    @test LK.initTCMalloc(gd, _RSN_GET, _RSN_PUT) == 2
    @test _rsn_flag(gd) == "tcmalloc"
    @test _rsn_defined(gd, :malloc_property) && _rsn_defined(gd, :set_malloc)

    gd, ld = _rsn_dbs()
    @test LK.initTCMalloc(gd, _RSN_GET, C_NULL) == 1
    @test _rsn_defined(gd, :malloc_property) && !_rsn_defined(gd, :set_malloc)
end

@testset "malloc_property/1: a named property" begin
    _, ld = _rsn_dbs()
    _rsn_values("generic.heap_size" => 4096)
    ask(text) =
        let t = _rsn_term(ld, text)
            rc = LK.malloc_property(ld, _RSN_GET, t, _rsn_ctl(LK.FRG_FIRST_CALL))
            (rc == LK.FTRUE, _rsn_text(ld, t))
        end
    @test _rsn_text(ld, _rsn_term(ld, "'generic.heap_size'(1)")) == "'generic.heap_size'(1)"
    @test ask("'generic.heap_size'(X)") == (true, "'generic.heap_size'(4096)")
    @test ask("'generic.heap_size'(4096)")[1]
    @test !ask("'generic.heap_size'(4097)")[1]
    @test !ask("'tcmalloc.pageheap_free_bytes'(X)")[1]              # the reader answers 0
    @test !ask("no_property(X)")[1]
    @test !ask("'generic.heap_size'")[1]
    @test _rsn_formal(ld) === nothing
end

@testset "malloc_property/1: enumeration in the order of the table" begin
    _, ld = _rsn_dbs()
    function all_answers()
        out = String[]
        t = LK.PL_new_term_ref(ld)
        rc = LK.foreign_t(0)
        ctl = LK.FRG_FIRST_CALL
        while length(out) < 20
            fid = LK.PL_open_foreign_frame(ld)
            rc = LK.malloc_property(ld, _RSN_GET, t, _rsn_ctl(ctl, rc))
            rc == LK.FFALSE || push!(out, _rsn_text(ld, t))
            LK.PL_rewind_foreign_frame(ld, fid)
            LK.PL_close_foreign_frame(ld, fid)
            (rc == LK.FFALSE || rc == LK.FTRUE) && break
            ctl = LK.FRG_REDO
        end
        return out, rc == LK.FTRUE
    end
    _rsn_values(
        "generic.heap_size" => 2, "tcmalloc.pageheap_unmapped_bytes" => 9,
        "tcmalloc.central_cache_free_bytes" => 5
    )
    # the last property of the table leaves no choice point
    @test all_answers() == (
        [
            "'generic.heap_size'(2)", "'tcmalloc.central_cache_free_bytes'(5)",
            "'tcmalloc.pageheap_unmapped_bytes'(9)"
        ],
        true
    )
    _rsn_values("generic.heap_size" => 2)
    @test all_answers() == (["'generic.heap_size'(2)"], false)
    _rsn_values()
    @test all_answers() == (String[], false)
    @test LK.malloc_property(
        ld, _RSN_GET, LK.PL_new_term_ref(ld),
        _rsn_ctl(LK.FRG_CUTTED, LK.PL_retry_address(2))
    ) == LK.FTRUE
end

@testset "set_malloc/1" begin
    _, ld = _rsn_dbs()
    empty!(_RSN_SET)
    ask(text) = LK.set_malloc(ld, _RSN_PUT, _rsn_term(ld, text)) == LK.FTRUE
    @test ask("'tcmalloc.max_total_thread_cache_bytes'(1000)")
    @test _RSN_SET == [("tcmalloc.max_total_thread_cache_bytes", 1000)]
    @test _rsn_formal(ld) === nothing
    @test !ask("'generic.heap_size'(1)")
    @test _rsn_formal(ld) == "permission_error(set,malloc_property,'generic.heap_size'(1))"
    @test !ask("foo(1)")
    @test _rsn_formal(ld) == "domain_error(malloc_property,foo(1))"
    @test !ask("foo(a)")                                            # the value is read before the name
    @test _rsn_formal(ld) == "type_error(integer,a)"
    @test !ask("foo(1,2)")
    @test _rsn_formal(ld) == "type_error(malloc_property,foo(1,2))"
    @test length(_RSN_SET) == 1
end

@testset "atom_text_to_nfc" begin
    gd, _ = _rsn_dbs()
    gd.atoms.normalize_hook = nothing
    @test LK.atom_text_to_nfc(gd, "e\u0301") == "e\u0301"           # no hook
    gd.atoms.normalize_hook = LK._normalize_hook
    @test LK.atom_text_to_nfc(gd, "e\u0301") == "\u00e9"
    @test LK.atom_text_to_nfc(gd, "\u0958") == "\u0915\u093c"       # the normal form is longer
    @test LK.atom_text_to_nfc(gd, "abc") == "abc"
    bad = String(UInt8[0x61, 0xff])
    @test codeunits(LK.atom_text_to_nfc(gd, bad)) == UInt8[0x61, 0xff]     # cannot be normalised: as it is
end
