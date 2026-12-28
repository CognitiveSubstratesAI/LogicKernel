# ORIGINAL: the atom references of the exception a stream records (pl-stream.c Sset_exception, Sclearerr, unallocStream,
# S__close, Srelease); upstream has no unit test of them.
# test/files/test_s13sexc_swipl.jl — S13SEXC: the record of a stream's pending exception is erased when it is dropped.
#   * No swipl predicate reaches `Sset_exception` (its callers are C: signals, the .qlf loader). The counts follow from what a
#     record counts, which swipl 10.1.20 answers through `'$atom_references'/2`:
#       atom_codes(A, "sxc_a"), '$atom_references'(A, N0), recorda(k, error(f(A), c), Ref), '$atom_references'(A, N1),
#       erase(Ref), '$atom_references'(A, N2)          % N1-N0 = 1, N2-N0 = 0
#   * A caller with no engine (`ld` left out) drops the record and keeps its references: the last row pins it.
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SXC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sxc_sym(s::Symbol) = lk_sym(_SXC, s)
_sxc_f(f::Symbol, xs::_SXC...) = mk_expr(_SXC, _SXC[_sxc_sym(f), xs...])

function _sxc_refs(ld, a::Symbol)
    w = LK._atom_word!(ld, _sxc_sym(a))
    rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return LK.ATOM_REF_COUNT(@atomic rec.references)
end

_sxc_mem() = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")

"A term reference holding `error(f(a), c)`."
function _sxc_ball(ld, a::Symbol)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, _sxc_f(:error, _sxc_f(:f, _sxc_sym(a)), _sxc_sym(:c)))
    return r
end

"`f(gd, ld, s, a, b, n)` with a memory stream, the two balls' term references and `n()`: the changes of the two atoms' counts."
function _sxc_with(f)
    gd = LK.PL_global_data{_SXC}()
    ld = LK.PL_local_data{_SXC}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    try
        a = _sxc_ball(ld, :sxc_a)
        b = _sxc_ball(ld, :sxc_b)
        a0 = _sxc_refs(ld, :sxc_a)
        b0 = _sxc_refs(ld, :sxc_b)
        n() = (_sxc_refs(ld, :sxc_a) - a0, _sxc_refs(ld, :sxc_b) - b0)
        f(ld, _sxc_mem(), a, b, n)
    finally
        LK.PL_clear_exception(ld)
        LK.PL_discard_foreign_frame(ld, fid)
    end
    return nothing
end

@testset "x01 set twice erases the first record; Sclearerr the second" begin
    _sxc_with() do ld, s, a, b, n
        @test LK.Sset_exception(ld, s, a) == 0
        @test n() == (1, 0)
        @test LK.Sset_exception(ld, s, b) == 0
        @test n() == (0, 1)
        LK.Sclearerr(s, ld)
        @test n() == (0, 0)
        @test s.exception === nothing
    end
end

@testset "x02 a zero ex drops and erases the record" begin
    _sxc_with() do ld, s, a, b, n
        @test LK.Sset_exception(ld, s, a) == 0
        @test LK.Sset_exception(ld, s, 0) == 0
        @test n() == (0, 0)
        @test s.exception === nothing
    end
end

# (pl-stream.c: the loop over `upstream` returns at the end of its first round)
@testset "x03 a filter on the stream takes no reference" begin
    _sxc_with() do ld, s, a, b, n
        u = _sxc_mem()
        s.upstream = u
        @test LK.Sset_exception(ld, s, a) == 0
        @test n() == (1, 0)
        @test u.exception === nothing
        LK.Sclearerr(s, ld)
        @test n() == (0, 0)
        @test u.exception === nothing
    end
end

@testset "x04 close with an exception pending erases it" begin
    _sxc_with() do ld, s, a, b, n
        @test LK.Sset_exception(ld, s, a) == 0
        LK.Sclose(s, ld)
        @test n() == (0, 0)
        @test s.exception === nothing
    end
end

@testset "x05 a held stream keeps the record until its release" begin
    _sxc_with() do ld, s, a, b, n
        LK.Sacquire(s)
        @test LK.Sset_exception(ld, s, a) == 0
        LK.Sclose(s, ld)
        @test s.erased
        @test n() == (1, 0)
        @test LK.Srelease(s, ld)
        @test n() == (0, 0)
    end
end

@testset "x06 unallocStream and release_stream of a closed stream erase the record" begin
    _sxc_with() do ld, s, a, b, n
        @test LK.Sset_exception(ld, s, a) == 0
        @test LK.unallocStream(s, IOBuffer(), ld)
        @test n() == (0, 0)
        s2 = _sxc_mem()
        @test LK.Sset_exception(ld, s2, b) == 0
        s2.magic, s2.erased = LK.SIO_CMAGIC, true
        LK.Sacquire(s2)
        LK.S__mark_closed(s2)
        LK.release_stream(ld, LK.stream_ref(0, 0), 0, s2)
        @test n() == (0, 0)
        @test s2.exception === nothing
    end
end

@testset "x07 reportStreamError raises the ball and gives the record back" begin
    _sxc_with() do ld, s, a, b, n
        e = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
        @test LK.Sset_exception(ld, e, a) == 0
        @test n() == (1, 0)
        @test !LK.reportStreamError(ld, e)
        @test n() == (0, 0)
    end
end

@testset "x08 a close without an engine drops the record and keeps its references" begin
    _sxc_with() do ld, s, a, b, n
        @test LK.Sset_exception(ld, s, a) == 0
        LK.Sclose(s)
        @test n() == (1, 0)
    end
end
