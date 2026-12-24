# ORIGINAL: S13LEAFM2 — white-box test of packages/ltx2htm/tex_types.jl, the constants, records and statics of tex.c at
# b98007b75290. No terms: term-free. The reader and the writer are later steps with tests that ask swipl.

using Test, LogicKernel
const LK = LogicKernel

@testset "tex.c's error numbers and texts" begin
    text(eno) = LK.TEX_ERROR_STRINGS[eno + 1]
    @test length(LK.TEX_ERROR_STRINGS) == 15                    # 0 to ERR_BAD_DIM
    @test text(0) == "No error"
    @test text(LK.TEX_ERR_UNEXPECTED_EOF) == "Unexpected end of file"
    @test text(LK.TEX_ERR_RUNAWAY_ARGUMENT) == "Runaway argument"
    @test text(LK.TEX_ERR_VERBATIM_TOO_LONG) == "Verbatim environment too long"
    @test text(LK.TEX_ERR_NOCMD_SPECS) == "Cannot find command specification file"
    @test text(LK.TEX_ERR_BAD_COMMAND_SPEC) == "Syntax error"
    @test text(LK.TEX_ERR_ENV_NESTING) == "Environment-stack overflow"
    @test text(LK.TEX_ERR_UNDEF_FUNCTION) == "Undefined function"
    @test text(LK.TEX_ERR_BAD_ARG_SPEC) == "Syntax error in argument definition"
    @test text(LK.TEX_ERR_BAD_ENV_SPEC) == "Syntax error in environment definition"
    @test text(LK.TEX_ERR_RUNAWAY_MATH) == "\$: Runaway argument"
    @test text(LK.TEX_ERR_BAD_MATH_ENV_CLOSURE) == "\$\$ closed by single \$"
    @test text(LK.TEX_ERR_ENV_UNDERFLOW) == "Too many '}' or \\end{}"
    @test text(LK.TEX_ERR_CMD_TOO_LONG) == "Command name too long"
    @test text(LK.TEX_ERR_BAD_DIM) == "Bad dimension"
end

@testset "tex.c's limits, flags and token types" begin
    @test (LK.TEX_MAXFUNC, LK.TEX_MAXCMD, LK.TEX_MAXARG, LK.TEX_MAXWORD, LK.TEX_MAXVERB,
        LK.TEX_MAXMATH, LK.TEX_MAXVERBATIM, LK.TEX_MAXOUTPUT, LK.TEX_MAXCMDARGS,
        LK.TEX_MAXENVNESTING) == (100, 256, 4096, 1024, 1024, 4096, 10240, 11000, 32, 256)
    @test (LK.TEX_CA_OPTIONAL, LK.TEX_CA_TEXT, LK.TEX_CA_DIM) == (0x01, 0x02, 0x04)     # three bits of one word
    @test (LK.TEX_TOK_CMD, LK.TEX_TOK_BEGIN_GROUP, LK.TEX_TOK_END_GROUP,
        LK.TEX_TOK_BEGIN_ENV, LK.TEX_TOK_END_ENV, LK.TEX_TOK_VERB, LK.TEX_TOK_VERBATIM,
        LK.TEX_TOK_PRE, LK.TEX_TOK_MATH, LK.TEX_TOK_MATH_ENV, LK.TEX_TOK_PAR,
        LK.TEX_TOK_WORD, LK.TEX_TOK_NOSPACEWORD, LK.TEX_TOK_SPACE, LK.TEX_TOK_LINE,
        LK.TEX_TOK_EOF) == ntuple(i -> i - 1, 16)
end

@testset "tex.c's statics, one record per database" begin
    s = LK.tex_statics()
    @test s.debuglevel == 0 && s.emit_space == 0 && s.curin === nothing && s.texarg == ""
    @test length(s.cmd_table) == 256 && all(isnothing, s.cmd_table)
    @test length(s.env_table) == 256 && all(isnothing, s.env_table)
    @test s.CMD_BEGIN === nothing && s.CMD_END === nothing
    @test !s.put_tex_last_is_word && !s.put_html_last_is_word
    pp = s.ppctx
    @test all(f -> getfield(pp, f) == 0, fieldnames(LK.ppcontext)[1:8]) && pp.fd === nothing
    # a command in the table, a use of it, and the token that carries it
    d = LK.cmd_descr("section", LK.TEX_CMD_MODIFY, [LK.cmd_arg(LK.TEX_CA_TEXT)], 1, 0, 0,
        LK.TEXF_CMD_NORMAL, nothing, nothing)
    s.cmd_table[1] = d
    c = LK.tex_command(d, 0, Union{Nothing, String}["Title"])
    t = LK.tex_token(LK.TEX_TOK_CMD, 0, 0, nothing, nothing, c, nothing)
    @test t.cmd.command === s.cmd_table[1] &&
        t.cmd.command.arguments[1].flags == LK.TEX_CA_TEXT
    @test all(isnothing, LK.tex_statics().cmd_table)            # another database does not see it
    @test_throws LK.tex_exit throw(LK.tex_exit(1))
end
