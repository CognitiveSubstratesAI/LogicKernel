# ORIGINAL: S13EDIT2 — the line tail, the prompt, the buffered line and the function swap of packages/libedit (libedit4pl.c).
# White box, without a terminal. Expected values are read from the C at e61e7798bb28.
# TERM TYPES PER CHUNK: ALL — packages/libedit/libedit4pl.jl, included by src/LogicKernel.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _E2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_e2_bytes(s) = Vector{UInt8}(codeunits(s))
function _e2_context()
    gd = LK.setupProlog(_E2)
    return gd, LK.PL_local_data{_E2}(gd), LK.alloc_context(gd, 4242)
end

@testset "the unfinished output line (libedit4pl.c line_tail_add, note_output)" begin
    _, _, ctx = _e2_context()
    out = _e2_bytes("done\nab\e[31mc")
    @test !LK.note_output(ctx, out, 1, length(out))         # a newline, then an unfinished line
    @test LK.note_output(ctx, _e2_bytes("z\n"), 1, 2)
    LK.note_output(ctx, out, 1, length(out))
    @test ctx.line_tail_cols == 3
    @test LK.adopted_line_tail(ctx) == _e2_bytes("ab\e[31mc")
    ctx.cols = 3
    @test LK.adopted_line_tail(ctx) === nothing             # as wide as the terminal
    ctx.cols = 4
    @test LK.adopted_line_tail(ctx) == _e2_bytes("ab\e[31mc")
    @test !LK.note_output(ctx, _e2_bytes("x\r"), 1, 2)
    @test LK.adopted_line_tail(ctx) === nothing
    LK.line_tail_add(ctx, Int(0xe9), LK.TAIL_CODE, true)
    @test LK.adopted_line_tail(ctx) == [0xc3, 0xa9]
    LK.line_tail_add(ctx, Int(0xe9), LK.TAIL_ASCII, true)
    @test !ctx.line_tail_ok
    LK.line_tail_clear(ctx)
    for _ in 1:(LK.MAX_LINE_TAIL)
        LK.line_tail_add(ctx, 97, LK.TAIL_UTF8, true)
    end
    @test ctx.line_tail_ok
    LK.line_tail_add(ctx, 97, LK.TAIL_UTF8, true)
    @test !ctx.line_tail_ok
end

@testset "the prompt (libedit4pl.c escape_length, prompt_with_literals, marked_prompt)" begin
    len(s) = LK.escape_length(_e2_bytes(s), 1)
    @test len("\e[1;31mx") == 7
    @test len("\e]133;A\e\\x") == 9
    @test len("\e]0;t\ax") == 6
    @test len("\e(Bx") == 3
    @test len("\e[1;") == 0
    @test len("x") == 0
    lit(s) = String(LK.prompt_with_literals(_e2_bytes(s)))
    @test lit("?- ") == "?- \0"
    @test lit("\e[1m\e[4m?") == "\x01\e[1m\e[4m\x01?\0"       # one run
    @test lit("\x01A\x02B") == "\x01A\x01B\0"
    @test lit("\x01A\x02\e[0mB") == "\x01A\e[0m\x01B\0"         # merged with the run before
    @test String(LK.marked_prompt(_e2_bytes("?- "), false)) ==
        "\x01\e]133;A\e\\\x01?- \x01\e]133;B\e\\\x01\0"
    @test String(LK.marked_prompt(UInt8[], true)) ==
        "\x01\e]133;A;k=s\e\\\e]133;B\e\\\x01\0"
end

@testset "a line longer than the buffer (libedit4pl.c send_one_buffer)" begin
    _, _, ctx = _e2_context()
    mem = zeros(UInt8, 8)
    @test LK.send_one_buffer(ctx, _e2_bytes("abcdef"), mem, 2, 4) == 4
    @test mem[2:5] == _e2_bytes("abcd")
    @test ctx.buffered == _e2_bytes("ef")
    @test LK.send_one_buffer(ctx, ctx.buffered, mem, 1, 4) == 2
    @test ctx.buffered === nothing
    @test LK.utf8_chars([0x61, 0xc3, 0xa9], 3) == 2
end

@testset "the stream functions swapped and given back (libedit4pl.c el_wrap, el_unwrap)" begin
    _, ld, ctx = _e2_context()
    s = LK.Suser_output(ld)
    own = s.functions
    filter = s.filter
    LK.el_replace_functions(s, ctx)
    first_record = s.filter[]
    LK.el_replace_functions(s, ctx)                          # `out` and `err` may be one stream
    @test s.filter[] === first_record
    @test s.functions == LK.Sfilterfunctions
    @test first_record.orig_functions == own
    LK.el_restore_functions(s, ctx)
    @test s.functions == own
    @test s.filter === filter
end
