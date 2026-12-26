# ORIGINAL: S13TEX2A: the parser of packages/ltx2htm/tex.c (tex_parse.jl). The expected tokens are those of
# swipl's `tex` library
# (tex.so, loaded with use_foreign_library/2), read from what tex_atom_to_tokens/2 answers to the same declarations and
# inputs. The errors (swipl's library ends the process) and the size limits are read from the C text. `\hsize (x` pins our
# own answer (packages/ltx2htm/tex_parse.jl, `_tex_getDimension`, `# DIVERGES:`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TX2A = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TX2A_DECLARATIONS = (
    "\\verb=verb", "\\begin=begin 2 1", "\\end{-}=end", "{verbatim}=verbatim",
    "{itemize}=list", "{fig}[-]{+}", "\\item[+]=item", "\\section*{+}", "\\hsize{d}",
    "\\two[-]{+}", "\\&", "\\m", "\\q=list", "\\vb=verbatim", "{ev}=verb"
)

const _TX2A_NAMES = (
    "cmd", "bg", "eg", "begin", "end", "verb", "verbatim", "pre", "math", "mathenv", "par",
    "word", "nospace", "space", "line", "eof"
)

_tx2a_args(v) = join((a === nothing ? "-" : string("{", a, "}") for a in v), "")

# one token as a string: the type, its value and, for verb and verbatim, its context
function _tx2a_show(t::LK.tex_token)::String
    name = _TX2A_NAMES[t.type + 1]
    if t.type == LK.TEX_TOK_CMD
        g = t.cmd
        star = g.flags == 0 ? "" : "*"
        return string(name, " ", g.command.name, star, _tx2a_args(g.arguments))
    elseif t.type == LK.TEX_TOK_BEGIN_ENV
        e = t.env
        star = e.flags == 0 ? "" : "*"
        return string(name, " ", e.environment.name, star, _tx2a_args(e.arguments))
    elseif t.type in (LK.TEX_TOK_VERB, LK.TEX_TOK_VERBATIM)
        return string(name, " ", t.context, " ", t.string)
    end
    return t.string === nothing ? name : string(name, " ", t.string)
end

_tx2a_collect(ld, t, out::Vector{String}) = (push!(out, _tx2a_show(t)); nothing)

function _tx2a_engine()
    gd = LK.PL_global_data{_TX2A}()
    ld = LK.PL_local_data{_TX2A}(gd)
    ctx = LK.foreign_context{_TX2A}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    for spec in _TX2A_DECLARATIONS
        t0 = LK.PL_new_term_refs(ld, 1)
        LK.PL_put_atom_chars(ld, t0, Vector{UInt8}(codeunits(spec)))
        @test LK.pl_tex_declare1_va(ld, t0, 1, ctx) == LK.FTRUE
    end
    return ld
end

function _tx2a_parse(ld, text::String)::Vector{String}
    out = String[]
    fd = LK._tex_openInputString(ld, text)
    try
        LK._tex_parseTeX(ld, fd, _tx2a_collect, out)
    finally
        LK._tex_closeInput(ld, fd)
    end
    return out
end

const _TX2A_CASES = (
    ("a b\nc\n\nd",
        ["word a", "space", "word b", "line", "word c", "par", "word d"]),
    ("{x}", ["bg {", "word x", "eg }"]),
    ("[] a", ["word \\[]", "space", "word a"]),
    ("don't a' `q'",
        ["word don't", "space", "word a", "nospace '", "space", "nospace `", "word q",
            "nospace '"]),
    ("a&b~c", ["word a", "word &", "word b", "word ~", "word c"]),
    ("% com\n  x", ["word x"]),
    ("\$x + {y\$}  z\$", ["math x + {y\$} z"]),
    ("\$\$a\$\$", ["mathenv a"]),
    ("\\m x", ["cmd m", "word x"]),
    ("\\two{a  b} c", ["cmd two-{a b}", "space", "word c"]),
    ("\\two [o{]}k]{a}", ["cmd two{o{]}k}{a}"]),
    ("\\section*{T}", ["cmd section*{T}"]),
    ("\\section * {T}", ["cmd section*{T}"]),
    ("\\section T", ["cmd section{T}"]),
    ("\\section{a\\}b", ["cmd section{a\\}", "word b"]),
    ("\\hsize 1.5cm x", ["cmd hsize{1.5cm}", "space", "word x"]),
    ("\\hsize\\x y", ["cmd hsize{\\x}", "space", "word y"]),
    ("\\hsize{3pt}", ["cmd hsize{3pt}"]),
    ("\\hsize (x", ["cmd hsize{}", "word x"]),
    ("\\verb|a {b|c", ["verb | a {b", "word c"]),
    ("\\begin{verbatim}a\\end{x}\n\\end{verbatim}b",
        ["verbatim verbatim a\\end{x}\n", "word b"]),
    ("\\begin{itemize}\\item[z] q\\end{itemize}",
        ["begin itemize", "cmd item{z}", "space", "word q", "end itemize"]),
    ("\\begin{fig}[p]{t}x\\end{fig*}", ["begin fig{p}{t}", "word x", "end fig*"]),
    ("\\begin{fig*}{t}", ["begin fig*-{t}"]),
    ("\\& x", ["cmd &", "space", "word x"]),
    ("\\zz{q}", ["cmd zz", "bg {", "word q", "eg }"]),
    ("\\begin{nn}", ["begin nn"]),
    ("\\q x", ["begin q", "word x"]),
    ("\\vb abc\\end{vb}d", ["verbatim vb abc", "word d"]),
    ("\\begin{ev}|a|b", ["verb | a", "word b"])
)

@testset "S13TEX2A: parseTeX on the tokens of swipl's tex library" begin
    ld = _tx2a_engine()
    for (text, tokens) in _TX2A_CASES
        @test (text, _tx2a_parse(ld, text)) == (text, [tokens; "eof"])
    end
end

@testset "S13TEX2A: the errors of the parser" begin
    ld = _tx2a_engine()
    for text in ("\\section{a", "\\two[a", "\$a", "\$\$a\$b", "\\hsize 1x", "\\verb|a")
        @test_throws LK.tex_exit _tx2a_parse(ld, text)
    end
    # a group of at most `size` bytes
    argument(text, size) = LK._tex_getArgument(
        ld, LK._tex_openInputString(ld, text), 0, size
    )
    @test argument("{abc}", 3) == codeunits("abc")
    @test_throws LK.tex_exit argument("{abcd}", 3)
    @test LK._tex(ld).texarg == "ab"
end

@testset "S13TEX2A: parseTeXFile" begin
    ld = _tx2a_engine()
    mktempdir() do dir
        file = joinpath(dir, "a.tex")
        write(file, "a {b}")
        out = String[]
        @test LK._tex_parseTeXFile(ld, file, _tx2a_collect, out)
        @test out == ["word a", "space", "bg {", "word b", "eg }", "eof"]
        @test LK._tex(ld).curin === nothing
        @test !LK._tex_parseTeXFile(ld, joinpath(dir, "none.tex"), _tx2a_collect, out)
    end
end
