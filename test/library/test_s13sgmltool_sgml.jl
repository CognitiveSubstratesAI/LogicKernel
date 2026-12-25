# ORIGINAL: the standalone program of packages/sgml/sgml.c (packages/sgml/sgml.jl). Upstream builds no such
# program and has no expected text for it, so every expectation is read off the C's format strings.
# TERM-FREE: the program reads files and writes text; no term is built.
# NOT RUN when written (S13SGMLTOOL): every expectation is UNVERIFIED.

using Test, LogicKernel
const LK = LogicKernel

function _sgt_run(args::Vector{String}, name::String, text::String)
    mktempdir() do dir
        file = joinpath(dir, name)
        write(file, text)
        out, err = IOBuffer(), IOBuffer()
        rc = LK.sgml_main(String["/usr/bin/sgml"; args; file]; out=out, err=err)
        (rc, String(take!(out)), String(take!(err)))
    end
end

function _sgt_parser()
    out, err = IOBuffer(), IOBuffer()
    pg = LK.sgml_program("sgml", 0, 0, false, out, err)
    p = LK.new_dtd_parser(typeof(pg), LK.new_dtd(nothing))
    p.closure = pg
    return p, pg, out, err
end

_sgt_codes(s) = UInt32[UInt32(c) for c in s]

@testset "sgml: the program on an XML document" begin
    rc, out, _ = _sgt_run(String[], "t.xml", "<a x=\"1\"><b>t\\u</b></a>\n")
    @test rc == 0
    @test out == "Ax CDATA 1\n(a\n(b\n-t\\\\u\n)b\n)a\nC\n"

    rc, out, _ = _sgt_run(String["-s"], "t.xml", "<a>x</a>\n")
    @test (rc, out) == (0, "")                      # -s: no output, the `C` neither (sgml.c:446 `output &&`)

    # the program's name is what follows the FIRST `/` (sgml.c:387 strchr)
    rc, out, err = _sgt_run(String["-bad"], "t.xml", "<a/>\n")
    @test rc == 1
    @test startswith(err, "Usage: usr/bin/sgml [-xml] [-s] [-nodefs] [file.dtd] [file]\n\n")
end

# parser.c:5338-5348: `<b/x/` is `<b>x</b>` where the DTD allows short tags. The elements are swipl's own answer to `load_structure/3` with
# `dialect(sgml)`: [element(a,[],[p,element(b,[],[x]),q])].
@testset "sgml: a tag that ends in / (S13SA1)" begin
    dtd = "<!DOCTYPE a [<!ELEMENT a - - (#PCDATA|b)*><!ELEMENT b - - (#PCDATA)>]>"
    rc, out, _ = _sgt_run(String[], "t.sgml", dtd * "<a>p<b/x/q</a>\n")
    @test rc == 0
    @test occursin("(A\n-p\n(B\n-x\n)B\n-q\n)A\n", out)      # print_word: a name is written in upper case
end

@testset "sgml: the printers" begin
    p, pg, out, err = _sgt_parser()
    io = IOBuffer()

    LK.wprint_escaped(io, _sgt_codes("a\\b\tc\nd\x01é"), 9)
    @test String(take!(io)) == "a\\\\b\tc\\nd\\001é"

    p.dtd.case_sensitive = false
    LK.print_word(p, '(', _sgt_codes("abc"), 2)
    @test String(take!(out)) == "(AB"
    p.dtd.case_sensitive = true
    LK.print_word(p, '(', _sgt_codes("abc"), nothing)
    @test String(take!(out)) == "(abc"

    @test LK.print_data(p, LK.EC_SDATA, 2, _sgt_codes("xy"))
    @test LK.print_data(p, LK.EC_NDATA, 1, _sgt_codes("xy"))
    @test LK.on_entity(p, nothing, 955)
    @test LK.on_pi(p, _sgt_codes("pi\nx"))
    @test String(take!(out)) == "Sxy\nNx\n&#955;\n?pi\\nx"

    @test LK.find_attrdef(LK.AT_IDREFS).name == "IDREF"
    @test LK.find_attrdef(LK.AT_IDREFS).islist

    e = LK.dtd_error()
    e.location = LK.dtd_srcloc()
    e.location.line, e.location.linepos = 3, 4
    e.location.name_file = _sgt_codes("f.xml")
    e.plain_message = _sgt_codes("boom")
    e.severity = LK.ERS_STYLE
    @test LK.on_error(p, e)
    @test String(take!(err)) == ""
    e.severity = LK.ERS_WARNING
    @test LK.on_error(p, e)
    e.severity = LK.ERS_ERROR
    e.location.name_file = nothing
    @test LK.on_error(p, e)
    @test (pg.nwarnings, pg.nerrors) == (1, 1)
    d = p.dtd.dialect == LK.DL_SGML ? "sgml" : "xml"
    @test String(take!(err)) ==
        "sgml: ($d mode) Warning: f.xml:3:4 boom\nsgml: ($d mode) Error: 3:4 boom\n"
end

# parser.c tests `p->on_x` before each call; here the closure is tested with it (packages/sgml/parser_h.jl).
@testset "sgml: a parser without a client, and the call-backs the program leaves unset" begin
    p, _, _, err = _sgt_parser()
    LK.set_functions(p, true)
    @test (p.on_decl, p.on_xmlns) == (false, false)         # sgml.c's set_functions leaves both NULL
    @test p.on_error && p.on_pi && p.on_data && p.on_begin_element && p.on_end_element
    @test !LK.gripe(p, LK.ERC_SYNTAX_ERROR, "Bad", nothing)
    @test !isempty(take!(err))                              # the client's handler has the message

    q = LK.new_dtd_parser(Nothing, LK.new_dtd(nothing))
    q.on_error = true
    mktemp() do path, io
        redirect_stderr(io) do
            @test !LK.gripe(q, LK.ERC_SYNTAX_ERROR, "Bad", nothing)
        end
        close(io)
        @test startswith(read(path, String), "SGML: ")      # no client: the C's fprintf(stderr, "SGML: %s\n")
    end
end
