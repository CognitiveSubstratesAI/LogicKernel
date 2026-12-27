# ORIGINAL: S13TEX2B: the term builder of packages/ltx2htm/tex.c (packages/ltx2htm/tex_build.jl), driven by
# tokens made by hand, as the parser gives them. The expected list of a case with a TeX source
# named beside it is what swipl's `tex` library answers for that source. The forms swipl was not
# asked for (env/4, non-text brace arguments of \st, verb/2, verbatim/2, the nesting limits) are
# white box, from tex.c. Not covered here: tex_tokens/2, tex_atom_to_tokens/2, `\prolog` and
# CA_TEXT arguments, which run the parser.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at
# milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TXB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _txb_db()
    gd = LK.PL_global_data{_TXB}()
    ld = LK.PL_local_data{_TXB}(gd)
    return ld
end

function _txb_tok(type::Int; string=nothing, context=nothing, cmd=nothing, env=nothing)
    return LK.tex_token(type, 0, 0, context, string, cmd, env)
end

_txb_word(s) = _txb_tok(LK.TEX_TOK_WORD; string=s)
_txb_space() = _txb_tok(LK.TEX_TOK_SPACE)
_txb_line() = _txb_tok(LK.TEX_TOK_LINE)
_txb_open() = _txb_tok(LK.TEX_TOK_BEGIN_GROUP)
_txb_close() = _txb_tok(LK.TEX_TOK_END_GROUP)

_txb_args(flags) = LK.cmd_arg[LK.cmd_arg(f) for f in flags]

function _txb_cmd(name, argflags, values; declared=0, flags=0)
    d = LK.cmd_descr(
        name, declared, _txb_args(argflags), length(argflags), 0, 0, LK.TEXF_CMD_NORMAL,
        nothing, nothing
    )
    g = LK.tex_command(d, flags, Union{Nothing, String}[values...])
    return _txb_tok(LK.TEX_TOK_CMD; cmd=g)
end

function _txb_env(name, argflags, values; declared=0, flags=0)
    d = LK.env_descr(
        name, declared, _txb_args(argflags), length(argflags), LK.TEXF_ENV_NORMAL, nothing,
        nothing
    )
    e = LK.environment(d, flags, Union{Nothing, String}[values...])
    return _txb_tok(LK.TEX_TOK_BEGIN_ENV; env=e)
end

_txb_end_env() = _txb_tok(LK.TEX_TOK_END_ENV)

# the list the tokens build, and whether it is identical to the term the text `expected` reads as
function _txb_check(ld, tokens, expected::String; emit_space=0)::Bool
    LK._tex(ld).emit_space = emit_space
    refs = LK.PL_new_term_refs(ld, 2)
    ctx = LK._tex_pl_context(ld, refs)
    for t in tokens
        LK._tex_build_list(ld, t, ctx) || return false
    end
    LK._tex_build_list(ld, _txb_tok(LK.TEX_TOK_EOF), ctx) || return false
    bytes = Vector{UInt8}(expected)
    @assert LK.PL_put_term_from_chars(ld, refs + 1, LK.REP_UTF8, -1, bytes)
    return LK.PL_compare(ld, refs, refs + 1) == 0
end

@testset "tex.c build_list: words and blank space (S13TEX2B)" begin
    ld = _txb_db()
    a, b = _txb_word("a"), _txb_word("b")
    # 'a\nb'
    @test _txb_check(ld, [a, _txb_line(), b], "[a,b]")
    @test _txb_check(ld, [a, _txb_line(), b], "[a,' ',b]"; emit_space=1)
    @test _txb_check(ld, [a, _txb_space(), b], "[a,' ',b]"; emit_space=1)
    # '{a {b c} d} e'
    s, l = _txb_space(), _txb_line()
    nested = [
        _txb_open(), a, s, _txb_open(), b, s, _txb_word("c"), _txb_close(), s,
        _txb_word("d"), _txb_close(), s, _txb_word("e")
    ]
    @test _txb_check(ld, nested, "[[a,' ',[b,c],' ',d],' ',e]")
    # '{a}\nb', '{a}  b', 'a {b}', and a trailing blank
    @test _txb_check(ld, [_txb_open(), a, _txb_close(), l, b], "[[a],'\\n',b]")
    @test _txb_check(ld, [_txb_open(), a, _txb_close(), s, b], "[[a],' ',b]")
    @test _txb_check(ld, [a, s, _txb_open(), b, _txb_close()], "[a,' ',[b]]")
    @test _txb_check(ld, [a, s], "[a]")
    # 'a\n\\nil', and a blank between a command and a word (build_list of tex.c: the blank comes back unless both are words)
    nil = _txb_cmd("nil", (), ())
    @test _txb_check(ld, [a, l, nil], "[a,'\\n',\\(nil)]")
    @test _txb_check(ld, [nil, s, b], "[\\(nil),' ',b]")
end

@testset "tex.c build_list, build_arguments: commands and environments (S13TEX2B)" begin
    ld = _txb_db()
    opt = LK.TEX_CA_OPTIONAL
    mod = LK.TEX_CMD_MODIFY
    # '\\b', '\\b[m n]' with \b[-]
    @test _txb_check(ld, [_txb_cmd("b", (opt,), (nothing,))], "[\\(b,['[]'])]") == false
    @test _txb_check(ld, [_txb_cmd("b", (opt,), (nothing,))], "[\\(b,[[]])]")
    @test _txb_check(ld, [_txb_cmd("b", (opt,), ("m n",))], "[\\(b,[['m n']])]")
    # '\\st*[k]{z}' and '\\st{z}' with an optional and a mandatory argument taken as text atoms
    st_star = _txb_cmd("st", (opt, 0), ("k", "z"); declared=mod, flags=mod)
    @test _txb_check(ld, [st_star], "[\\(st,*,[[k],{}(z)])]")
    st_plain = _txb_cmd("st", (opt, 0), (nothing, "z"); declared=mod)
    @test _txb_check(ld, [st_plain], "[\\(st,-,[[],{}(z)])]")
    # an implicit paragraph, 'p\n\nq'
    par = _txb_tok(LK.TEX_TOK_PAR)
    @test _txb_check(ld, [_txb_word("p"), par, _txb_word("q")], "[p,\\(par),q]")
    # '\\begin{plain}x\\end{plain} y'
    x, y = _txb_word("x"), _txb_word("y")
    plain = [_txb_env("plain", (), ()), x, _txb_end_env(), y]
    @test _txb_check(ld, plain, "[env(plain,[],[x]),y]")
    # '\\begin{myenv}[o]{r}x\\end{myenv}'
    myenv = [_txb_env("myenv", (opt, 0), ("o", "r")), x, _txb_end_env()]
    @test _txb_check(ld, myenv, "[env(myenv,[[o],{}(r)],[x])]")
    # '\\begin{senv*}y\\end{senv*}' with {senv}: the modifier is dropped without a declared one
    senv = [_txb_env("senv", (), (); flags=mod), y, _txb_end_env()]
    @test _txb_check(ld, senv, "[env(senv,[],[y])]")
    modenv = [_txb_env("senv", (), (); declared=mod, flags=mod), y, _txb_end_env()]
    @test _txb_check(ld, modenv, "[env(senv,*,[],[y])]")
end

@testset "tex.c build_list: math and verbatim (S13TEX2B)" begin
    ld = _txb_db()
    # '$x y$ and $$z$$'
    math = [
        _txb_tok(LK.TEX_TOK_MATH; string="x y"), _txb_space(), _txb_word("and"),
        _txb_space(), _txb_tok(LK.TEX_TOK_MATH_ENV; string="z")
    ]
    @test _txb_check(ld, math, "['\$'(\"x y\"),' ',and,' ','\$\$'(\"z\")]")
    # white box: the verb/2 and verbatim/2 forms of tex.c:2285-2298
    verb = _txb_tok(LK.TEX_TOK_VERB; context="|", string="a b")
    @test _txb_check(ld, [verb], "[verb('|',\"a b\")]")
    verbatim = _txb_tok(LK.TEX_TOK_VERBATIM; context="verbatim", string="v  v\n")
    @test _txb_check(ld, [verbatim], "[verbatim(verbatim,\"v  v\\n\")]")
end

@testset "tex.c popStack and the nesting limit (S13TEX2B)" begin
    ld = _txb_db()
    @test_throws LK.tex_exit _txb_check(ld, [_txb_close()], "[]")
    full = [_txb_open() for _ in 1:LK.TEX_MAXENVNESTING]
    refs = LK.PL_new_term_refs(ld, 1)
    ctx = LK._tex_pl_context(ld, refs)
    @test all(t -> LK._tex_build_list(ld, t, ctx), full)
    @test ctx.envnesting == LK.TEX_MAXENVNESTING
    @test_throws LK.tex_exit LK._tex_build_list(ld, _txb_open(), ctx)
end
