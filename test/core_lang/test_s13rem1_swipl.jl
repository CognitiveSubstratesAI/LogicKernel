# ORIGINAL: LK-ONLY — S13REM1: `'$track_atom'/2` (pl-atom.c:1108-1131, `O_DEBUG_ATOMGC`). A release swipl has no such predicate
# (`current_predicate(system:'$track_atom'/2)` is false), so the expected values are hand-written from the C text.
using Test, LogicKernel

const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — '$track_atom'/2: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_r1_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))

@testset "'\$track_atom'/2 keeps the tracked text and the log stream (pl-atom.c:1108)" begin
    gd = LK.PL_global_data{_R1T}()
    ld = LK.PL_local_data{_R1T}(gd)
    ctx = LK.foreign_context{_R1T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t = LK.PL_new_term_refs(ld, 2)
    function track(which::String, stream::String)
        @test LK.PL_chars_to_term(ld, _r1_bytes(which), t)
        @test LK.PL_chars_to_term(ld, _r1_bytes(stream), t + 1)
        return LK.pl_track_atom2_va(ld, t, 2, ctx)
    end

    @test ld.atoms.t_tracking === nothing && ld.atoms.atomLogFd === nothing
    @test track("\"lk_rem1_name\"", "user_error") == LK.FTRUE
    @test ld.atoms.t_tracking == vcat(_r1_bytes("lk_rem1_name"), 0x00)
    @test ld.atoms.atomLogFd === LK.PL_get_stream_handle(ld, t + 1)

    # a code list is a text too (CVT_LIST); a later call replaces the earlier one
    @test track("[108,107]", "user_error") == LK.FTRUE
    @test ld.atoms.t_tracking == vcat(_r1_bytes("lk"), 0x00)

    # `[]` as the stream forgets both, and `Text` is not read
    @test track("42", "[]") == LK.FTRUE
    @test ld.atoms.t_tracking === nothing && ld.atoms.atomLogFd === nothing

    # an atom is no text here (no CVT_ATOM): fails with an exception, after both were forgotten
    @test track("\"lk\"", "user_error") == LK.FTRUE
    @test track("lk_rem1_atom", "user_error") == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    @test ld.atoms.t_tracking === nothing && ld.atoms.atomLogFd === nothing
    LK.PL_clear_exception(ld)

    # no stream: fails, and the name is not stored
    @test track("\"lk\"", "lk_rem1_no_stream") == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    @test ld.atoms.t_tracking === nothing && ld.atoms.atomLogFd === nothing
end
