# ORIGINAL: S13TEX3: the writer of packages/ltx2htm/tex.c and put_tex_token/1, put_html_token/1,
# tex_emit_spaces/2, tex_debug/2, tex_tell/1, tex_told/0. Every expected text is what
# swipl's `tex` library writes for the same calls in the same order; the two last testsets
# are white box (token types no predicate builds; a form swipl has no answer for).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at
# milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TXW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TXW_DECLS = (
    raw"'\\begin=begin\t\t2 1'", raw"'\\end{-}=end\t\t1 2'", raw"'\\mycmd{+}\t\t1 2'",
    raw"'\\opt[+]{-}\t\t% 0'", raw"'{myenv}[-]{-}'"
)

function _txw_db()
    gd = LK.PL_global_data{_TXW}()
    ld = LK.PL_local_data{_TXW}(gd)
    return ld
end

# `n` term references read from the Prolog texts `texts` (an empty text: a variable)
function _txw_refs(ld, texts::String...)::Int
    a = LK.PL_new_term_refs(ld, length(texts))
    for (i, text) in enumerate(texts)
        isempty(text) && continue
        bytes = Vector{UInt8}(text)
        @assert LK.PL_put_term_from_chars(ld, a + i - 1, LK.REP_UTF8, -1, bytes)
    end
    return a
end

function _txw_call(ld, pred, texts::String...)::Bool
    ctx = LK.foreign_context{_TXW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    a = _txw_refs(ld, texts...)
    return pred(ld, a, length(texts), ctx) == LK.FTRUE
end

# the text the tokens write through `pred` between tex_tell/1 and tex_told/0
function _txw_run(ld, pred, tokens)::String
    @test _txw_call(ld, LK.pl_tex_tell1_va, "'out.txt'")
    for t in tokens
        @test _txw_call(ld, pred, t)
    end
    ctx = LK.foreign_context{_TXW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_tex_told0_va(ld, 0, 0, ctx) == LK.FTRUE
    return read("out.txt", String)
end

const _TXW_X = "x"^40

const _TXW_HTML = (
    (
        "words", ["a", "b", "' '", "c", raw"'\n'", "d", "'<&>'", "nospace('e<')", "f"],
        "a b c d &lt;&amp;&gt;e&lt;f"
    ),
    (
        "margin", [_TXW_X, "' '", _TXW_X, "' '", "yy", _TXW_X],
        " " * _TXW_X * " \n" * _TXW_X * " yy \n" * _TXW_X
    ),
    (
        "forms",
        [
            "html('<h1>', 2, 1)", "'T'", "html('</h1>')", raw"pre('a<b&c>  d\n\n\n')",
            raw"verbatim('x   <y>\n\n\n\n\tz')", "verb('q  r')", "12", "\"s t\""
        ],
        "\n\n<h1>\nT</h1>a&lt;b&amp;c&gt;  d\n\n\nx   <y>\n\n\n\n\tzq  r12 s t"
    ),
    (
        "white", [raw"html('a   b\n\n\n\nc\t d')", "' '", "' '", raw"'\n'", raw"'\n'", "e"],
        "a b\n\nc d e"
    )
)

const _TXW_TEX = (
    (
        "tex",
        [
            raw"'\\{'", "a", "b", raw"'\\}'", "' '", "c", raw"'\n'", "'\$'(x)", "'\$\$'(y)",
            "verb('|', 'a  <b>')", raw"verbatim(verbatim, '\n a  <\n\n\n')", "w"
        ],
        "{a b} c\n\$x\$\$\$y\$\$\\verb|a  <b>|\n\n" *
        "\\begin{verbatim}\n a  <\n\n\n\\end{verbatim}\nw"
    ),
    (
        "cmds",
        [
            "z", raw"'\\'(mycmd, [arg(v)])", raw"'\\'(mycmd, *, [arg(w)])",
            raw"'\\'(mycmd, [])", raw"'\\'(opt, [a(o), b(r)])", raw"'\\'(opt, [a(o)])",
            raw"'\\'(mycmd, [a(1)])", "k"
        ],
        " z\n\\mycmd{v}\n\n\\mycmd*{w}\n\n\\mycmd{(null)}\n\n" *
        "%\n\\opt[o]{r}%\n\\opt[o]{(null)}\n\\mycmd{1}\n\nk"
    ),
    (
        "envs",
        ["env(myenv, [a(o), b(r)])", "t", "env(myenv, *, [a(1)])", "env(noenv, [])",
            raw"'\\'(mycmd, [a(1)])"],
        "\n\n\\begin{myenv}[o]{r}\nt\n\n\\begin{myenv*}[1]{(null)}\n\n" *
        "\\begin{noenv}\n\\mycmd{1}\n\n"
    )
)

@testset "S13TEX3: put_html_token/1 and put_tex_token/1 write what swipl writes" begin
    ld = _txw_db()
    for d in _TXW_DECLS
        @test _txw_call(ld, LK.pl_tex_declare1_va, d)
    end
    cd(mktempdir()) do
        for (name, tokens, want) in _TXW_HTML
            got = _txw_run(ld, LK.pl_put_html_token1_va, tokens)
            got == want || println(stderr, "  ", name, ": kernel ", repr(got))
            @test got == want
        end
        for (name, tokens, want) in _TXW_TEX
            got = _txw_run(ld, LK.pl_put_tex_token1_va, tokens)
            got == want || println(stderr, "  ", name, ": kernel ", repr(got))
            @test got == want
        end
    end
end

@testset "S13TEX3: the debug level, odd tokens, refusals and the switches" begin
    ld = _txw_db()
    for d in _TXW_DECLS
        @test _txw_call(ld, LK.pl_tex_declare1_va, d)
    end
    cd(mktempdir()) do
        @test _txw_call(ld, LK.pl_tex_tell1_va, "'out.txt'")
        @test _txw_call(ld, LK.pl_tex_debug2_va, "", "1")
        for t in ("a", "b", "'\$'(x)", raw"'\\'(mycmd, [arg(v)])")
            @test _txw_call(ld, LK.pl_put_tex_token1_va, t)
        end
        @test _txw_call(ld, LK.pl_tex_debug2_va, "", "0")
        @test _txw_call(ld, LK.pl_put_tex_token1_va, "c")
        ctx = LK.foreign_context{_TXW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.pl_tex_told0_va(ld, 0, 0, ctx) == LK.FTRUE
        @test read("out.txt", String) == "[S]a[EOF][S] b[\$\$]\$x\$[CMD]\n\\mycmd{v}\n\nc"

        for (token, want) in
            (("[a,b]", "ab"), ("'[]'", "[]"), ("{}", "{}"), ("3.5", "3.5"), ("\"\"", ""))
            @test _txw_run(_txw_db(), LK.pl_put_html_token1_va, [token]) == want
        end

        @test !_txw_call(ld, LK.pl_put_tex_token1_va, "f(x)")
        @test !_txw_call(ld, LK.pl_put_html_token1_va, "[]")
        @test !_txw_call(ld, LK.pl_put_html_token1_va, "html(a, b, c)")
        @test !_txw_call(ld, LK.pl_tex_tell1_va, "'/nonexistent/x'")
    end

    # tex_emit_spaces(-Old, +New): false, then true, then false twice (a value that is
    # not `true` is off)
    for (old, new) in (("false", "true"), ("true", "false"), ("false", "x"), ("false", "x"))
        @test _txw_call(ld, LK.pl_tex_emit_spaces2_va, old, new)
    end
    @test !_txw_call(ld, LK.pl_tex_emit_spaces2_va, "true", "true")
end

# `\end{..}`, the implicit paragraph and the end of file: tex.c `put_token` as its text
# reads (`\begin{` for an end).
@testset "S13TEX3: the tokens only the parser builds (white box)" begin
    ld = _txw_db()
    for d in _TXW_DECLS
        @test _txw_call(ld, LK.pl_tex_declare1_va, d)
    end
    cd(mktempdir()) do
        @test _txw_call(ld, LK.pl_tex_tell1_va, "'out.txt'")
        pp = LK._tex(ld).ppctx
        for (type, s) in (
            (LK.TEX_TOK_END_ENV, "x"), (LK.TEX_TOK_PAR, nothing), (LK.TEX_TOK_EOF, nothing)
        )
            t = LK.tex_token(type, 0, 0, nothing, s, nothing, nothing)
            LK._tex_put_token(ld, t, pp)
        end
        pp.verbatim = LK.TEX_VERB_VERBATIM
        pp.left_margin = 10
        LK._tex_nl(pp)
        ctx = LK.foreign_context{_TXW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.pl_tex_told0_va(ld, 0, 0, ctx) == LK.FTRUE
        @test read("out.txt", String) == "\n\\begin{x}\n\n\n\t  "
    end
end

# `\/1` of a command that takes arguments: our own answer, which differs from upstream:
# each required one is written `(null)`.
@testset "S13TEX3: \\/1 of a command with arguments, and of an undeclared one" begin
    ld = _txw_db()
    @test _txw_call(ld, LK.pl_tex_declare1_va, _TXW_DECLS[3])
    cd(mktempdir()) do
        got = _txw_run(ld, LK.pl_put_tex_token1_va, [raw"'\\'(mycmd)", raw"'\\'(nosuch)"])
        @test got == "\n\\mycmd{(null)}\n\n\\nosuch "
    end
end
