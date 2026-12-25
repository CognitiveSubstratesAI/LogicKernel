# ORIGINAL: the DTD printer of packages/sgml/prolog.c and the program dtd2pl (packages/sgml/prolog.jl).
# Upstream builds no such program and has no expected text for it, so every expectation is read off the C.
# TERM-FREE: the program reads a file and writes text; no term is built.
# NOT RUN when written (S13SGMLTOOL): every expectation is UNVERIFIED.

using Test, LogicKernel
const LK = LogicKernel

_dpl_codes(s) = UInt32[UInt32(c) for c in s]

@testset "dtd2pl: atoms as the C quotes them" begin
    @test LK.bool(true) == "true"
    @test LK.atom(_dpl_codes("a")) == "a"
    @test LK.atom(_dpl_codes("A")) == "'A'"
    @test LK.atom(_dpl_codes(";")) == ";"
    @test LK.atom(_dpl_codes(".")) == "'.'"
    @test LK.atom(_dpl_codes("")) == "''"
    # the characters are read as the bytes of the wide string: a longer name is quoted
    @test LK.atom(_dpl_codes("para")) == "'para'"
    @test LK.atomType(_dpl_codes("para"), 4) == LK.AT_QUOTE
    @test LK.atom(_dpl_codes("a'\n")) == "'a\\'\\n'"
end

@testset "dtd2pl: a DTD" begin
    mktempdir() do dir
        file = joinpath(dir, "t.dtd")
        write(
            file,
            """
    <!ENTITY e "v">
    <!ELEMENT a - O (b, c*)>
    <!ELEMENT (b|c) - - (#PCDATA)>
    <!ATTLIST a x CDATA #REQUIRED y (p|q) #IMPLIED z NUMBER 3>
    """
        )
        out, err = IOBuffer(), IOBuffer()
        @test LK.dtd2pl_main(String["dtd2pl", file]; out=out, err=err) == 0
        text = String(take!(out))
        @test startswith(text, "/*  This file represents the SGML DOCTYPE \"test\"\n")
        @test occursin(":- module(test_dtd, []).\n", text)
        @test occursin("\nentity(e, v).\n", text)
        @test occursin(
            "\n% Element <A>\nelement(a, omit(false, true), model((b, c*))).\n", text
        )
        @test occursin("    attribute(a, x, cdata, required).\n", text)
        @test occursin("    attribute(a, y, nameof([p, q]), implied).\n", text)
        # the C prints the word of the `att_def` union with %ld; dtd2pl leaves number_mode at NU_TOKEN, so it is a symbol's address
        # (asked of the pinned dtd2pl.c, built with gcc: `default(105951627242928)`, another number each run)
        z = match(r"\n    attribute\(a, z, number, default\((\d+)\)\)\.\n", text)
        @test z !== nothing && parse(Int, z[1]) > 4096
        @test occursin("element(b, omit(false, false), model('#pcdata')).\n", text) ||
            occursin("element(b, omit(false, false), model(('#pcdata'))).\n", text)

        out, err = IOBuffer(), IOBuffer()
        @test LK.dtd2pl_main(String["dtd2pl", "-bad", file]; out=out, err=err) == 1
        @test String(take!(err)) == "Usage: dtd2pl [-xml|sgml] file.dtd\n"
    end
end
