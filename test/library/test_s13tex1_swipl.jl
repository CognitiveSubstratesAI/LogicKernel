# ORIGINAL: S13TEX1: the reader and command tables of packages/ltx2htm/tex.c (tex_read.jl). The expected answers
# are those of
# swipl's `tex` library (tex.so, loaded with use_foreign_library/2) to the same declarations; the rows on the input stack
# and `_tex_getCommand` are read from the C text, which no predicate shows, and `space` pins our own answer
# (packages/ltx2htm/tex_read.jl, `_tex_lookupCommand`, `# DIVERGES:`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TX1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# spec, what tex_declare/1 answers, name, (pre, post) or nothing, function or nothing
const _TX1_COMMANDS = (
    ("\\section*{+}=item21", true, "section", (2, 1), "item"),
    ("\\x {-}[+] % c", false, "x", (-1, 0), nothing),
    ("\\y%3", true, "y", (-1, 3), nothing),
    ("\\z 2", true, "z", (2, 0), nothing),
    ("\\w=begin % c", false, "w", (-1, 0), "begin"),
    ("\\v{q}", false, "v", (0, 0), nothing),
    ("\\u[+}", false, "u", (0, 0), nothing),
    ("\\t{+} {-}", false, "t", (0, 0), nothing),
    ("\\s 1 2 3", false, "s", (1, 2), nothing),
    ("\\\"{+}", true, "\"", (0, 0), nothing),
    ("  % nothing", true, "none", nothing, nothing),
    ("", true, "none", nothing, nothing),
    ("junk", false, "junk", nothing, nothing),
    ("\\a{d}=verb", true, "a", (0, 0), "verb"),
    ("\\p=prolog 1", true, "p", (1, 0), "prolog"),
    ("\\item=list", true, "item", (0, 0), "list")
)

# spec, what tex_declare/1 answers, environment, function or nothing
const _TX1_ENVIRONMENTS = (
    ("{figure*}{+}=float", true, "figure", "float"),
    ("{list}=list", true, "list", "list"),
    ("{bad", false, "bad", nothing),
    ("{bad2 x}", false, "bad2", nothing),
    ("{v}{-}=verbatim % x", true, "v", "verbatim"),
    ("{n}[-]", true, "n", nothing),
    ("{m} junk", false, "m", nothing)
)

function _tx1_engine()
    gd = LK.PL_global_data{_TX1}()
    ld = LK.PL_local_data{_TX1}(gd)
    return ld, LK.foreign_context{_TX1}(LK.FRG_FIRST_CALL, UInt(0), nothing)
end

# call a predicate of `arity` on the atom `a` (its first argument): the term refs, and whether it succeeded
function _tx1_call(ld, ctx, f, a::String, arity::Int)
    t0 = LK.PL_new_term_refs(ld, arity)
    LK.PL_put_atom_chars(ld, t0, Vector{UInt8}(codeunits(a)))
    return t0, f(ld, t0, arity, ctx) == LK.FTRUE
end

_tx1_declare(ld, ctx, spec) = _tx1_call(ld, ctx, LK.pl_tex_declare1_va, spec, 1)[2]

function _tx1_property(ld, ctx, name)
    t0, ok = _tx1_call(ld, ctx, LK.pl_tex_command_property3_va, name, 3)
    ok || return nothing
    return (LK.PL_get_integer(ld, t0 + 1), LK.PL_get_integer(ld, t0 + 2))
end

function _tx1_function(ld, ctx, f, name)
    t0, ok = _tx1_call(ld, ctx, f, name, 2)
    ok || return nothing
    return String(copy(LK.PL_get_atom_chars(ld, t0 + 1)))
end

_tx1_cfunction(ld, ctx, n) = _tx1_function(ld, ctx, LK.pl_tex_command_function2_va, n)
_tx1_efunction(ld, ctx, n) = _tx1_function(ld, ctx, LK.pl_tex_environment_function2_va, n)

@testset "S13TEX1: tex_declare/1, tex_command_property/3 and tex_command_function/2" begin
    ld, ctx = _tx1_engine()
    for (spec, ok, name, lines, fn) in _TX1_COMMANDS
        @test _tx1_declare(ld, ctx, spec) == ok
        @test _tx1_property(ld, ctx, name) == lines
        @test _tx1_cfunction(ld, ctx, name) == fn
    end
    m() = LK._tex_lookupCommand(ld, UInt8['m'])
    @test _tx1_declare(ld, ctx, "\\m*")
    @test m().flags == LK.TEX_CMD_MODIFY
    @test _tx1_declare(ld, ctx, "\\m")
    @test m().flags == 0
    # a second declaration keeps the function and the lines it does not give
    @test _tx1_declare(ld, ctx, "\\q=list")
    @test (_tx1_cfunction(ld, ctx, "q"), _tx1_property(ld, ctx, "q")) == ("list", (0, 0))
    @test _tx1_declare(ld, ctx, "\\q 3")
    @test (_tx1_cfunction(ld, ctx, "q"), _tx1_property(ld, ctx, "q")) == ("list", (3, 0))
end

@testset "S13TEX1: a white space name falls back to the space command" begin
    ld, ctx = _tx1_engine()
    @test _tx1_property(ld, ctx, " ") === nothing    # swipl does not return here
    @test _tx1_property(ld, ctx, "\n") === nothing
    @test _tx1_declare(ld, ctx, "\\  4 5")
    for n in (" ", "\n", "\t")
        @test _tx1_property(ld, ctx, n) == (4, 5)
    end
end

@testset "S13TEX1: environments" begin
    ld, ctx = _tx1_engine()
    for (spec, ok, name, fn) in _TX1_ENVIRONMENTS
        @test _tx1_declare(ld, ctx, spec) == ok
        @test _tx1_efunction(ld, ctx, name) == fn
    end
    @test _tx1_efunction(ld, ctx, "nosuch") === nothing
    figure = LK._tex_lookupEnvironment(ld, Vector{UInt8}(codeunits("figure")))
    @test figure.flags == LK.TEX_CMD_MODIFY
    @test [a.flags for a in figure.arguments] == [LK.TEX_CA_TEXT]
    n = LK._tex_lookupEnvironment(ld, Vector{UInt8}(codeunits("n")))
    @test [a.flags for a in n.arguments] == [LK.TEX_CA_OPTIONAL]
end

@testset "S13TEX1: an unknown function is fatal" begin
    ld, ctx = _tx1_engine()
    @test_throws LK.tex_exit _tx1_declare(ld, ctx, "\\f=nosuch")
    @test_throws LK.tex_exit _tx1_declare(ld, ctx, "{f}=")
end

@testset "S13TEX1: tex_read_commands/1" begin
    ld, ctx = _tx1_engine()
    read_commands(f) = _tx1_call(ld, ctx, LK.pl_tex_read_commands1_va, f, 1)[2]
    cd(mktempdir()) do
        write("s.cmd", "% c\n\\alpha 1\n\n{doc}=list\n\\bad{x}\n\\beta%\n\\gamma{+} =item")
        @test read_commands("s.cmd")
        @test _tx1_property(ld, ctx, "alpha") == (1, 0)
        @test _tx1_efunction(ld, ctx, "doc") == "list"
        @test _tx1_property(ld, ctx, "beta") == (-1, 0)
        @test _tx1_property(ld, ctx, "bad") == (0, 0)
        @test _tx1_cfunction(ld, ctx, "gamma") == "item"
        @test read_commands(".")                      # a directory reads as empty
        @test !read_commands("nonexistent.cmd")
        @test LK._tex(ld).curin === nothing
        write("e.cmd", "\\ok\n\\f=nosuch\n")
        @test_throws LK.tex_exit read_commands("e.cmd")
        @test LK._tex(ld).curin === nothing
    end
end

@testset "S13TEX1: the input stack" begin
    ld, _ = _tx1_engine()
    @test (LK._tex_texfile(ld), LK._tex_texline(ld)) == ("no input", -1)
    cd(mktempdir()) do
        write("i.tex", "ab\ncd\n")
        f = LK._tex_openInputFile(ld, "i.tex")
        @test LK._tex_myfgets(3, f) == UInt8['a', 'b']
        @test LK._tex_myfgets(80, f) == UInt8['\n']
        @test (LK._tex_texfile(ld), LK._tex_texline(ld)) == ("i.tex", 2)
        s = LK._tex_openInputString(ld, "x\ny")
        @test LK._tex_texline(ld) == 2
        @test [LK._tex_mygetc(s), LK._tex_mygetc(s)] == [Int('x'), Int('\n')]
        @test (LK._tex_texfile(ld), LK._tex_texline(ld)) == ("i.tex", 3)
        LK._tex_myungetc(Int('\n'), s)
        @test (s.lineno, LK._tex_mygetc(s), LK._tex_mygetc(s)) == (1, Int('\n'), Int('y'))
        @test LK._tex_mygetc(s) == -1
        LK._tex_myungetc(-1, s)
        @test LK._tex_mygetc(s) == -1
        LK._tex_closeInput(ld, s)
        LK._tex_closeInput(ld, f)
        @test LK._tex_texfile(ld) == "no input"
    end
    s = LK._tex_openInputString(ld, "abc def")
    @test LK._tex_texfile(ld) == "abc def"
    @test LK._tex_getCommand(ld, s, LK.TEX_MAXCMD) == "abc"
    @test LK._tex_getCommand(ld, s, LK.TEX_MAXCMD) == " "
    @test_throws LK.tex_exit LK._tex_getCommand(ld, s, 4)
    @test LK._tex_myfgets(80, LK._tex_openInputString(ld, "")) === nothing
end

@testset "S13TEX1: the hash of a name" begin
    hash(s) = LK._tex_stringHashValue(Vector{UInt8}(codeunits(s)), 256)
    # worked from the C text: 'a' - 'a' = 0; 'b' - 'a' = 1, shifted by 5
    @test (hash(""), hash("a"), hash("b"), hash("ab")) == (0, 0, 32, 32)
end
