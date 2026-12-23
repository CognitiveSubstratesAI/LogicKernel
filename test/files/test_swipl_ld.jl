# ORIGINAL: unit tests of src/swipl-ld.jl (TOOLS2); swipl has no query for the driver's internal helpers, so every expected value is hand-derived from the C text of src/swipl-ld.c at 18168e629eab, each with the function it follows
# test/files/test_swipl_ld.jl — file_name_extension, replaceExtension, shell_quote, os_path, quoted_name, oserror, removeTempFiles and xfree of swipl-ld.c. UNTESTED when written (TOOLS2 writer, edit-only).
using Test, LogicKernel
const LK = LogicKernel

@testset "TOOLS2 swipl-ld: file_name_extension" begin
    @test LK.file_name_extension("a.c") == "c"
    @test LK.file_name_extension("a.tar.gz") == "gz"            # the last dot
    @test LK.file_name_extension("a") === nothing
    @test LK.file_name_extension("") === nothing
    @test LK.file_name_extension("a.") == ""                    # an empty extension is not NULL
    @test LK.file_name_extension(".bashrc") == "bashrc"         # a leading dot starts an extension
    @test LK.file_name_extension("x.y/z.pl") == "pl"
    @test LK.file_name_extension("dir.d/a") === nothing         # a `/` after the dot resets
    @test LK.file_name_extension("dir.d\\a") === nothing        # so does a backslash
    @test LK.file_name_extension("a.c/") === nothing
    @test LK.file_name_extension("a.c\\") === nothing
    @test LK.file_name_extension("a.b\\c.d") == "d"
    @test LK.file_name_extension("/.") == ""
    @test LK.file_name_extension("é.c") == "c"                  # multi-byte text passes through
    @test LK.file_name_extension("a.é") == "é"
end

@testset "TOOLS2 swipl-ld: replaceExtension" begin
    @test LK.replaceExtension("foo.c", "o") == "foo.o"
    @test LK.replaceExtension("foo", "o") == "foo.o"            # no extension: one is added
    @test LK.replaceExtension("a.b/foo", "o") == "a.b/foo.o"    # a dot before a separator is not an extension
    @test LK.replaceExtension("a.b\\foo", "o") == "a.b\\foo.o"
    @test LK.replaceExtension("a.b.c", "o") == "a.b.o"          # the last dot
    @test LK.replaceExtension("", "o") == ".o"
    @test LK.replaceExtension("foo.", "o") == "foo.o"
    @test LK.replaceExtension(".x", "ext") == ".ext"            # a leading dot counts
    @test LK.replaceExtension("dir\\f.c", "obj") == "dir\\f.obj"
    @test LK.replaceExtension("a/", "o") == "a/.o"
    @test LK.replaceExtension("foo.c", "") == "foo."            # an empty extension keeps the dot
    @test LK.replaceExtension("foo", "") == "foo."
    @test LK.replaceExtension("é.c", "o") == "é.o"
end

@testset "TOOLS2 swipl-ld: shell_quote" begin
    for w in (false, true)
        @test LK.shell_quote("plain", w) == "plain"
        @test LK.shell_quote("a b", w) == "a b"                 # a blank is not in the quote set
        @test LK.shell_quote("", w) == ""
        @test LK.shell_quote("a\\b", w) == "a\\b"               # a backslash needs no quote ...
        @test LK.shell_quote("a\\*b", w) == "\"a\\*b\""         # ... and is never escaped
        @test LK.shell_quote("-DX=1", w) == "-DX=1"
        for c in "#!|<>*?\$'\""                                 # each character of C's `needq`
            @test LK.shell_quote("a" * c * "b", w)[1] == '"'
            @test LK.shell_quote("a" * c * "b", w)[end] == '"'
        end
        @test LK.shell_quote("a*b", w) == "\"a*b\""
        @test LK.shell_quote("it's", w) == "\"it's\""
        @test LK.shell_quote("say \"hi\"", w) == "\"say \\\"hi\\\"\""    # a double quote inside gets a backslash
        @test LK.shell_quote("\x01a*b", w) == "a*b"             # the not-quote marker: as it is, marker dropped
        @test LK.shell_quote("\x01", w) == ""
        @test LK.shell_quote("\x01\"x", w) == "\"x"
        @test LK.shell_quote("a\x01*", w) == "\"a\x01*\""       # the marker counts only first
        @test LK.shell_quote("é*", w) == "\"é*\""
    end
    @test LK.shell_quote("\$HOME", false) == "\"\$HOME\""       # not escaped outside Windows
    @test LK.shell_quote("\$HOME", true) == "\"\\\$HOME\""      # HOST_OS_WINDOWS: a dollar sign is escaped inside quotes
    @test LK.shell_quote("a\$", true) == "\"a\\\$\""
    @test LK.shell_quote("a\"\$b", true) == "\"a\\\"\\\$b\""
    @test LK.shell_quote("ab", true) == "ab"                    # nothing to quote: no escape
end

@testset "TOOLS2 swipl-ld: os_path" begin
    @test LK.os_path("a/b/c") == "a\\b\\c"
    @test LK.os_path("abc") == "abc"
    @test LK.os_path("/") == "\\"
    @test LK.os_path("") == ""
    @test LK.os_path("a\\b/c") == "a\\b\\c"
    @test LK.os_path("é/ü") == "é\\ü"
end

@testset "TOOLS2 swipl-ld: quoted_name" begin
    @test LK.quoted_name("foo") == "foo"
    @test LK.quoted_name("a") == "a"
    @test LK.quoted_name("z") == "z"
    @test LK.quoted_name("foo_Bar9") == "foo_Bar9"
    @test LK.quoted_name("az09AZ_") == "az09AZ_"                # the bounds of each class
    @test LK.quoted_name("Foo") == "'Foo'"                      # an upper case first letter is quoted
    @test LK.quoted_name("9a") == "'9a'"
    @test LK.quoted_name("_a") == "'_a'"
    @test LK.quoted_name("") == "''"
    @test LK.quoted_name("a b") == "'a b'"
    @test LK.quoted_name("it's") == "'it''s'"                   # a single quote is doubled
    @test LK.quoted_name("'") == "''''"
    @test LK.quoted_name("a-b") == "'a-b'"
    @test LK.quoted_name("a\\b") == "'a\\b'"                    # a backslash is not escaped
    @test LK.quoted_name("aé") == "'aé'"                        # C locale: a byte above 0x7f is no letter
    @test LK.quoted_name("é") == "'é'"
    for c in ('`', '{', '@', '[', '/', ':')                    # just outside a-z, A-Z, 0-9
        @test LK.quoted_name("a" * c) == "'a" * c * "'"
    end
    @test LK.quoted_name("`a") == "'`a'"
    @test LK.quoted_name("{a") == "'{a'"
end

@testset "TOOLS2 swipl-ld: oserror and xfree" begin
    # glibc's strerror texts (hand values: the driver reads libc, and the kernel host is Linux)
    @test LK.oserror(2) == "No such file or directory"          # ENOENT
    @test LK.oserror(13) == "Permission denied"                 # EACCES
    @test LK.oserror(17) == "File exists"                       # EEXIST
    @test LK.oserror(2) != LK.oserror(13)
    @test LK.xfree(nothing) === nothing                         # `if ( mem )`: NULL is fine
    keep = [1, 2, 3]
    @test LK.xfree(keep) === nothing
    @test keep == [1, 2, 3]                                     # nothing happens to a value (garbage collected)
end

@testset "TOOLS2 swipl-ld: removeTempFiles" begin
    dir = mktempdir()
    f1 = joinpath(dir, "one.o")
    f2 = joinpath(dir, "two.o")
    gone = joinpath(dir, "never-made.o")
    write(f1, "x")
    write(f2, "y")

    io = IOBuffer()
    LK.removeTempFiles([f1, gone, f2], true, io)
    @test !ispath(f1)
    @test !ispath(f2)
    @test String(take!(io)) == "\trm $f1\n\trm $f2\n"          # in order; the file that is not there is silent

    write(f1, "x")                                              # not verbose: removed, nothing printed
    LK.removeTempFiles([f1], false, io)
    @test !ispath(f1)
    @test String(take!(io)) == ""

    sub = joinpath(dir, "sub")                                  # remove(3) takes an empty directory ...
    mkdir(sub)
    LK.removeTempFiles([sub], true, io)
    @test !ispath(sub)
    @test String(take!(io)) == "\trm $sub\n"
    mkdir(sub)                                                  # ... and fails on one that is not empty: skipped
    write(joinpath(sub, "inner"), "z")
    LK.removeTempFiles([sub], true, io)
    @test isdir(sub)
    @test String(take!(io)) == ""

    LK.removeTempFiles(String[], true, io)                      # an empty list does nothing
    @test String(take!(io)) == ""
end
