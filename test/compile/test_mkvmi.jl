# ORIGINAL: unit tests of src/mkvmi.jl (TOOLS2); swipl has no mkvmi program to query (it is a build tool, not part of the binary), so every expected value is hand-derived from the C text of src/mkvmi.c at 18168e629eab, each with the line of C it follows
# test/compile/test_mkvmi.jl — the string scanners, the lower-casing copy, the synopsis buffer and the file comparison of mkvmi.c. UNTESTED when written (TOOLS2 writer, edit-only).
using Test, LogicKernel
const LK = LogicKernel

# a C string: the bytes of `s` and the NUL
cs(s::String)::Vector{UInt8} = push!(Vector{UInt8}(codeunits(s)), 0x00)
# the text of a C string up to its NUL
function txt(b::Vector{UInt8})::String
    n = findfirst(==(0x00), b)
    return String(b[1:(n === nothing ? length(b) : n - 1)])
end

@testset "TOOLS2 mkvmi: skip_ws" begin
    b = cs("  \tVMI(")
    @test LK.skip_ws(b, 1) == 4                   # two spaces and a tab, then `V`
    @test LK.skip_ws(b, 4) == 4                   # already on a non-blank
    @test LK.skip_ws(b, 2) == 4
    @test LK.skip_ws(cs(" \n"), 1) == 2           # a newline is not a blank (mkvmi.c tests ' ' and '\t' only)
    @test LK.skip_ws(cs("   "), 1) === nothing    # the NUL is reached: NULL
    @test LK.skip_ws(cs(""), 1) === nothing
    @test LK.skip_ws(b, nothing) === nothing      # `if ( s )`: a NULL pointer stays NULL
end

@testset "TOOLS2 mkvmi: skip_id" begin
    @test LK.skip_id(cs("I_A_X1(a"), 1, false) == 7        # letters, `_` and digits, up to the `(`
    @test LK.skip_id(cs("abc"), 1, false) == 1             # a lower case letter ends an id when it is not allowed ...
    @test LK.skip_id(cs("abc"), 1, true) === nothing       # ... and runs to the NUL when it is
    @test LK.skip_id(cs("AbC"), 1, false) == 2
    @test LK.skip_id(cs("AbC,"), 1, true) == 4
    @test LK.skip_id(cs("9_Z,"), 1, false) == 4            # a digit is part of an id, also the first
    @test LK.skip_id(cs("@AZ[09:"), 1, false) == 1         # `@` is below `A`
    @test LK.skip_id(cs("AZ[09:"), 1, false) == 3          # `[` is above `Z`
    @test LK.skip_id(cs("09:"), 1, false) == 3             # `:` is above `9`
    @test LK.skip_id(cs("/09"), 1, false) == 1             # `/` is below `0`
    @test LK.skip_id(cs("`az{"), 1, true) == 1             # `\`` is below `a`
    @test LK.skip_id(cs("az{"), 1, true) == 3              # `{` is above `z`
    @test LK.skip_id(cs("  FOO,"), 3, false) == 6          # from the index given
    @test LK.skip_id(cs("FOO"), nothing, true) === nothing
end

@testset "TOOLS2 mkvmi: skip_flags" begin
    b = cs("VIF_FOO|BAR+3,")
    @test LK.skip_flags(b, 1) == 14                        # upper case, `_`, `|`, `+` and digits, up to the `,`
    @test LK.skip_flags(cs("A|B"), 1) === nothing          # to the NUL
    @test LK.skip_flags(cs("A+B"), 1) === nothing
    @test LK.skip_flags(cs("A-B"), 1) == 2
    @test LK.skip_flags(cs("A B"), 1) == 2
    @test LK.skip_flags(cs("Ab"), 1) == 2                  # no lower case in a flag
    @test LK.skip_flags(cs("AZ[09:"), 1) == 3
    @test LK.skip_flags(cs("@A"), 1) == 1
    @test LK.skip_flags(cs("09:"), 1) == 3
    @test LK.skip_flags(cs("/9"), 1) == 1
    @test LK.skip_flags(cs("_|+("), 1) == 4
    @test LK.skip_flags(b, 9) == 14                        # from the index given
    @test LK.skip_flags(b, nothing) === nothing
end

@testset "TOOLS2 mkvmi: skip_over" begin
    b = cs("ab,cd,e")
    @test LK.skip_over(b, 1, UInt8(',')) == 4              # the index just after the first `,`
    @test LK.skip_over(b, 4, UInt8(',')) == 7              # the next one, from the index given
    @test LK.skip_over(b, 7, UInt8(',')) === nothing       # none left
    @test LK.skip_over(cs("ab,"), 1, UInt8(',')) == 4      # a `,` at the end: the NUL's index
    @test LK.skip_over(b, 1, UInt8('(')) === nothing
    @test LK.skip_over(b, 1, 0x00) === nothing             # the loop stops at the NUL before it compares
    @test LK.skip_over(b, nothing, UInt8(',')) === nothing
    @test LK.skip_over(cs(",x"), 1, UInt8(',')) == 2       # the first byte counts
end

@testset "TOOLS2 mkvmi: my_strndup" begin
    src = cs("hello world")
    @test LK.my_strndup(src, 7, 5) == cs("world")          # `len + 1` bytes: the copy and a NUL
    @test LK.my_strndup(src, 1, 5) == cs("hello")
    @test LK.my_strndup(src, 3, 0) == UInt8[0x00]          # `if( len )` skips the copy, the NUL is written
    @test LK.my_strndup([0x61, 0x00, 0x62, 0x00], 1, 3) == [0x61, 0x00, 0x00, 0x00]    # strncpy stops at the NUL, pads with NULs
    @test length(LK.my_strndup(src, 1, 3)) == 4
    d = LK.my_strndup(src, 1, 5)
    d[1] = UInt8('J')
    @test src == cs("hello world")                         # a fresh copy, not a view
end

@testset "TOOLS2 mkvmi: mystrlwr" begin
    to = zeros(UInt8, 20)
    r = LK.mystrlwr(to, cs("VMI_ARG-Z9"), 1)
    @test r === to                                         # answers `to`
    @test txt(to) == "vmi_arg-z9"
    @test to[11] == 0x00
    @test txt(LK.mystrlwr(zeros(UInt8, 8), cs("@AZ[az"), 1)) == "@az[az"    # only `A`-`Z`
    @test txt(LK.mystrlwr(zeros(UInt8, 8), cs("xxABC"), 3)) == "abc"        # from the index given
    @test LK.mystrlwr(zeros(UInt8, 3), UInt8[0xc9, 0xe9, 0x00], 1) == [0xc9, 0xe9, 0x00]    # a byte above 0x7f is unchanged (C locale)
    to = fill(0x7a, 6)
    LK.mystrlwr(to, cs("AB"), 1)
    @test to == [0x61, 0x62, 0x00, 0x7a, 0x7a, 0x7a]       # only the string and its NUL are written
    @test_throws BoundsError LK.mystrlwr(zeros(UInt8, 2), cs("ab"), 1)    # the text does not fit
end

@testset "TOOLS2 mkvmi: add_synopsis!" begin
    syn = LK.mkvmi_synopsis()
    @test (length(syn.synopsis), syn.syn_size, syn.syn_allocated) == (0, 0, 0)
    LK.add_synopsis!(syn, cs("VMI_X"), 1, 5)
    @test syn.syn_allocated == 1024                        # the first call allocates 1024 bytes
    @test length(syn.synopsis) == 1024
    @test syn.syn_size == 6                                # the 5 bytes and the `&`
    @test String(syn.synopsis[1:6]) == "VMI_X&"
    LK.add_synopsis!(syn, cs("xxABxx"), 3, 2)              # from the index given
    @test String(syn.synopsis[1:syn.syn_size]) == "VMI_X&AB&"
    LK.add_synopsis!(syn, cs("zz"), 1, 0)                  # len 0: the `&` alone
    @test String(syn.synopsis[1:syn.syn_size]) == "VMI_X&AB&&"
    @test syn.syn_allocated == 1024

    syn = LK.mkvmi_synopsis()                              # strncpy: a NUL inside `len` ends the copy, the rest is NULs
    LK.add_synopsis!(syn, cs("ab"), 1, 4)
    @test syn.synopsis[1:5] == [0x61, 0x62, 0x00, 0x00, 0x26]
    @test syn.syn_size == 5

    # the buffer doubles exactly when `syn_size + len + 1 > syn_allocated`
    syn = LK.mkvmi_synopsis()
    big = cs("x"^1022)
    LK.add_synopsis!(syn, big, 1, 1022)
    @test (syn.syn_size, syn.syn_allocated) == (1023, 1024)
    LK.add_synopsis!(syn, big, 1, 0)                       # 1023 + 0 + 1 == 1024: it fits
    @test (syn.syn_size, syn.syn_allocated) == (1024, 1024)
    LK.add_synopsis!(syn, big, 1, 0)                       # 1024 + 0 + 1 > 1024: doubled
    @test (syn.syn_size, syn.syn_allocated) == (1025, 2048)
    @test length(syn.synopsis) == 2048
    @test syn.synopsis[1:1022] == fill(UInt8('x'), 1022)   # the old text is kept by the growth
    @test syn.synopsis[1023:1025] == fill(UInt8('&'), 3)

    # many small pieces: every piece lands, in order, through two growths
    syn = LK.mkvmi_synopsis()
    expect = IOBuffer()
    for k in 1:500
        piece = "p" * string(k)
        LK.add_synopsis!(syn, cs(piece), 1, length(piece))
        print(expect, piece, "&")
    end
    @test String(syn.synopsis[1:syn.syn_size]) == String(take!(expect))
    @test syn.syn_allocated == 4096                        # the 500 pieces hold 2392 bytes: 1024 -> 2048 -> 4096

    # DIVERGES (src/mkvmi.jl): the kernel grows the buffer until the text fits
    syn = LK.mkvmi_synopsis()
    huge = cs("y"^3000)
    LK.add_synopsis!(syn, huge, 1, 3000)
    @test syn.syn_size == 3001
    @test String(syn.synopsis[1:3001]) == "y"^3000 * "&"
end

@testset "TOOLS2 mkvmi: cmp_file" begin
    dir = mktempdir()
    put(name, bytes) = (p=joinpath(dir, name); write(p, bytes); p)

    a = put("a", "line one\nline two\n")
    @test LK.mkvmi_cmp_file(a, put("a2", "line one\nline two\n")) == 0
    @test LK.mkvmi_cmp_file(a, a) == 0
    @test LK.mkvmi_cmp_file(a, put("b", "line one\nline twx\n")) == -1       # one byte differs
    @test LK.mkvmi_cmp_file(a, put("c", "line one\nline two\nmore\n")) == -1  # `to` is longer: the final fgets finds a line
    @test LK.mkvmi_cmp_file(put("d", "line one\nline two\nmore\n"), a) == -1  # `from` is longer
    @test LK.mkvmi_cmp_file(a, put("e", "line one\n")) == -1                  # `to` is shorter
    @test LK.mkvmi_cmp_file(put("f", "x"), put("g", "x\n")) == -1             # a missing newline is a difference
    @test LK.mkvmi_cmp_file(put("h", ""), put("i", "")) == 0                  # two empty files hold the same text
    @test LK.mkvmi_cmp_file(put("j", ""), a) == -1
    @test LK.mkvmi_cmp_file(a, put("k", "")) == -1
    @test LK.mkvmi_cmp_file(a, joinpath(dir, "absent")) == -1                 # a file that cannot be opened
    @test LK.mkvmi_cmp_file(joinpath(dir, "absent"), a) == -1
    @test LK.mkvmi_cmp_file(joinpath(dir, "absent"), joinpath(dir, "absent2")) == -1

    # fgets reads at most 1023 bytes a time: a long line is compared in chunks, and a difference in a later one counts
    longa = "a"^2500 * "\n"
    @test LK.mkvmi_cmp_file(put("l1", longa), put("l2", longa)) == 0
    @test LK.mkvmi_cmp_file(put("l3", longa), put("l4", "a"^2499 * "b\n")) == -1
    @test LK.mkvmi_cmp_file(
        put("l5", "a"^1023 * "b" * "a"^1476 * "\n"), put("l6", longa)
    ) == -1    # differs at the first byte of chunk 2
    @test LK.mkvmi_cmp_file(put("l7", "a"^1023), put("l8", "a"^1023)) == 0

    # strcmp compares C strings: a NUL ends the text compared, so two lines equal up to a NUL are equal (hand value: C strcmp)
    @test LK.mkvmi_cmp_file(put("n1", "a\0b\n"), put("n2", "a\0c\n")) == 0
    @test LK.mkvmi_cmp_file(put("n3", "a\0b\n"), put("n4", "x\0b\n")) == -1
end

@testset "TOOLS2 mkvmi: _fgets and _c_streq" begin
    # fgets(buf, n, fd): at most n - 1 bytes, ending after a newline (hand values: the C library's contract)
    io = IOBuffer("abcdef\nxyz")
    @test LK._fgets(io, 4) == Vector{UInt8}("abc")          # n - 1 = 3 bytes
    @test LK._fgets(io, 4) == Vector{UInt8}("def")
    @test LK._fgets(io, 4) == Vector{UInt8}("\n")           # the newline ends a chunk, also alone
    @test LK._fgets(io, 4) == Vector{UInt8}("xyz")          # the last chunk has no newline
    @test LK._fgets(io, 4) === nothing                      # the end of the stream: NULL
    io = IOBuffer("ab\ncd\n")
    @test LK._fgets(io, 1024) == Vector{UInt8}("ab\n")      # to the newline, not beyond
    @test LK._fgets(io, 1024) == Vector{UInt8}("cd\n")
    @test LK._fgets(IOBuffer(""), 1024) === nothing

    # strcmp(a, b) == 0: equal up to the first NUL
    @test LK._c_streq(Vector{UInt8}("abc"), Vector{UInt8}("abc"))
    @test !LK._c_streq(Vector{UInt8}("abc"), Vector{UInt8}("abd"))
    @test !LK._c_streq(Vector{UInt8}("ab"), Vector{UInt8}("abc"))
    @test LK._c_streq([0x61, 0x00, 0x62], [0x61, 0x00, 0x63])
    @test LK._c_streq([0x61, 0x00, 0x62], [0x61])
    @test LK._c_streq([0x00], UInt8[])
    @test !LK._c_streq([0x62, 0x00], [0x61, 0x00])
end
