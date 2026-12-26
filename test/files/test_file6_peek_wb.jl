# ORIGINAL: a white-box row for FM31 (tools/mutants/FILE6.py): no swipl-devel counterpart.
# test/files/test_file6_peek_wb.jl: pl-file.c peek_string/3, `if ( s->limitp - s->bufp == s->bufsize ) Ssetbuffer(s, NULL, s->bufsize*2)`. Without it a full
# buffer that is too short for the text is asked for ever. Here the pipe has nothing after the first 4096 bytes and the stream a time limit, so the second
# fill ends either way, and the size of the buffer says whether it was doubled. swipl 10.1.20, asked with
# open(pipe('yes | head -c 4096; exec sleep 2'),read,S), set_stream(S,timeout(0.3)), peek_string(S,5000,_): timeout_error(read,S), then buffer_size(8192).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "peek_string/3 doubles a full buffer before it asks for more (FM31)" begin
    gd = LK.PL_global_data{_P6}()
    ld = LK.PL_local_data{_P6}(gd)
    LK.PL_open_foreign_frame(ld)
    s, _ = LK.Sopen_pipe("yes | head -c 4096; exec sleep 2", "r")
    @test s isa LK.IOSTREAM
    s.timeout = 300                                             # ms
    t = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_unify_stream(ld, t, s)
    LK.PL_put_integer(ld, t + 1, 5000)
    ctx = LK.foreign_context{_P6}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_peek_string3_va(ld, t, 3, ctx) == LK.FFALSE
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    ex == 0 || @test sym_text(child(child(lk_answer(ld, ex), 2), 1)) == "timeout_error"
    LK.PL_clear_exception(ld)
    @test s.limitp - s.bufp == 4096                             # what came is still unread
    @test s.bufsize == 8192
    LK.Sclose(s)
end
