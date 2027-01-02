# ORIGINAL: the rows upstream's tests/save/test_qlf.pl has after V11.1.3 for six fixes (test/db/test_qlf_11_1.pl, run by
# test/core_lang/up_tests_runner.jl), and white-box rows of pl-qlf.c writeSourceMarks (f3321f88d) that no test file of upstream's holds.
# NOT RUN when written (edit-only, S13UPFIX8B): no swipl with these fixes exists here; every answer is the commits' own demand.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _U8B = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _U8B_ROWS = normpath(joinpath(@__DIR__, ".."))        # the directory that holds db/

@testset "upstream tests/save/test_qlf.pl, the rows after V11.1.3 [$(nameof(_U8B))]" begin
    up_run_test_file(_U8B, "db", "test_qlf_11_1.pl"; root=_U8B_ROWS, passed=9)
end

@testset "a .qlf file cut at every byte gives an error term or a complete load [$(nameof(_U8B))]" begin
    up_run_test_file(_U8B, "db", "test_s13upfix8c_cuts.pl"; root=_U8B_ROWS, passed=1)
end

"What `writeSourceMarks` answers for the marks `marks`, the bytes it wrote and the formal of the error it left."
function _u8b_marks(marks::Vector{Int})
    gd = LK.PL_global_data{_U8B}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_U8B}(gd)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    state = LK.wic_state{_U8B}()
    state.wicFd = w
    for m in marks
        pm = LK.source_mark(m, nothing)
        if state.source_mark_tail === nothing
            (state.source_mark_head = pm)
        else
            (state.source_mark_tail.next = pm)
        end
        state.source_mark_tail = pm
    end
    ok = LK.writeSourceMarks(ld, state)
    LK.Sclose(w)
    bytes = sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]]
    return (ok, bytes, ld.exception_term != 0, state.source_mark_head)
end

@testset "writeSourceMarks (pl-qlf.c, f3321f88d): unsigned four-byte offsets and their count" begin
    @test _u8b_marks([90, 0x80000000]) == (
        true,
        UInt8[0, 0, 0, 90, 0x80, 0, 0, 0, 0, 0, 0, 2],
        false,
        nothing
    )
    # a mark of five bytes: nothing more is written and an error is left
    @test _u8b_marks([7, 1 << 32, 9]) ==
        (false, UInt8[0, 0, 0, 7], true, nothing)
end
