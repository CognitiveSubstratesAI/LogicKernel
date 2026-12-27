# ORIGINAL: white-box rows for lines of pl-init.c's vwarning and set_cleanup_timeout no other file fails on: no swipl-devel counterpart.
# test/core_lang/test_init_wb.jl — FLIAPI-TW13, -TW29, -TW30 (tools/mutants/FLIAPI.py) and INIT1-G15 (tools/mutants/INIT1.py). Hand-written from
# pl-init.c:2348-2412 and :2225-2239 (18168e629eab): no goal reaches vwarning in a boot session, and swipl has no switch for the end of its process.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _iw_db()
    gd = LK.PL_global_data{_IW}()
    ld = LK.PL_local_data{_IW}(gd)
    gd.halt_exit = false
    LK.PL_open_foreign_frame(ld)
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    text() = (LK.Sflush(LK.Suser_error(ld)); String(take!(err)))
    return gd, ld, text
end

@testset "a warning in the boot session does not call print_message/2 (FLIAPI-TW13; pl-init.c:2356)" begin
    gd, ld, text = _iw_db()
    gd.bootsession = true
    @test LK.PL_warning(gd, ld, "x\ny") === false
    gd.bootsession = false
    @test text() == "ERROR: x\ny\n"                         # print_message/2 starts each line with `ERROR: [Thread main] `
end

@testset "the pause after the text print_message/2 did not write (FLIAPI-TW29; pl-init.c:2406)" begin
    gd, ld, text = _iw_db()
    LK.PL_warning(gd, ld, "\$first")                        # compiles
    seconds = @elapsed LK.PL_warning(gd, ld, "\$second")
    @test text() == "ERROR: \$first\nERROR: \$second\n"
    @test seconds >= 0.19                                   # Pause(0.2)
end

@testset "a warning ends the redirect of the current output to a string (FLIAPI-TW30; pl-init.c:2350)" begin
    gd, ld, text = _iw_db()
    out = LK.Scurout(ld)
    @test LK.tellString(
        ld, Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), LK.ENC_UTF8
    )
    @test LK.Scurout(ld) !== out
    LK.PL_warning(gd, ld, "\$redirected")
    @test LK.Scurout(ld) === out
    @test text() == "ERROR: \$redirected\n"
end

# LK-ONLY: under the fault a timer that fires with the process end on ends this process, which is no verdict. So the end stays off here, and the task is asked
# what it kept of the moment it was armed. test_lb7_swipl.jl has the row that switches the end on before the timer fires.
@testset "the clean-up timer remembers that the process end was off when it was armed (INIT1-G15)" begin
    gd, _, _ = _iw_db()
    empty!(gd.halt_exited)
    t = LK.set_cleanup_timeout(gd, 1)
    @test t isa Task
    @test hasfield(typeof(t.code), :ends) && getfield(t.code, :ends) === false
    wait(t)
    @test gd.halt_exited == [134]                           # the end was off all the time: abort_sig's status is recorded
end
