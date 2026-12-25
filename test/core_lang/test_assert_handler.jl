# ORIGINAL: the gate of src/pl-assert.jl (pl-assert.c __assert_fail): the message of a failed assertion, the context report it asks for and the process
# end. No swipl goal reaches the handler (it is the C library's `assert()` handler), so the pins are read from pl-assert.c:76-88. The process end is the
# database's halt seam (`gd.halt_exit` false records the exit status and returns), so the test process lives.
# TERM TYPES PER CHUNK: ALL — src/pl-assert.jl
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _AH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Run the handler on a fresh local data; the messages it added, the calls of the context report and the recorded exit statuses."
function _assert_run(line::UInt32)
    gd = LK.PL_global_data{_AH}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_AH}(gd)
    n0 = length(ld.messages)
    calls = Tuple{Bool, String, Int}[]                  # (the same ld, the why, messages written before the report)
    report = (l, why) -> push!(calls, (l === ld, why, length(l.messages) - n0))
    LK.__assert_fail(gd, ld, "x > 0", "pl-foo.c", line, "bar", report)
    return (ld.messages[(n0 + 1):end], calls, copy(gd.halt_exited))
end

@testset "__assert_fail reports, asks for the context and ends the process" begin
    msgs, calls, exited = _assert_run(UInt32(42))
    @test length(msgs) == 1
    @test msgs[1][1] === :error
    @test lk_name(msgs[1][2]) ==
        Symbol("\nERROR: pl-foo.c:42: bar: Assertion failed: x > 0\n")
    @test calls == [(true, "assert_fail", 1)]           # once, after the message
    @test exited == [134]                               # 128 + SIGABRT
end

@testset "__assert_fail prints the line as %d prints an unsigned int" begin
    msgs, _, _ = _assert_run(typemax(UInt32))
    @test lk_name(msgs[1][2]) ==
        Symbol("\nERROR: pl-foo.c:-1: bar: Assertion failed: x > 0\n")
end
