# ORIGINAL: SURGE-S3's gate — the class-A helpers of pl-init.c (src/pl-init.jl: `find_longopt`, `is_boot_session`, `remove_trailing_whitespace`, `match_abi_version`, `is_hash_bang_file`, `replace_extension`, `getVarFromStream`, `PL_is_initialised`); upstream has no such test.
# test/core_lang/test_pl_init_class_a_swipl.jl — on every term type (the one row group that takes a database, `PL_is_initialised`, builds
# `PL_global_data{T}` for the term type under test; the string helpers do not touch a term).
#
# EXPECTED VALUES are HAND-WRITTEN, from src/pl-init.c at swipl-devel 18168e629eab: every function here is `static` (or a C-interface
# function with no Prolog predicate), so swipl cannot be asked. Each row's comment names the C lines it follows; the rows that pin a
# behaviour that looks odd (an option name matched by prefix, bytes of 0x80 or more cut as white space) say so where they stand.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-init.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A stream on the text `s`, read as bytes (`Sopen_string`)."
_pi_stream(s::String) = LK.Sopen_string(Vector{UInt8}(codeunits(s)), ncodeunits(s), "r")

"Every `name=value` pair `getVarFromStream` reads from `text`, then `:eof` for the read that answers `nothing`."
function _pi_pairs(text::String)
    s = _pi_stream(text)
    out = Any[]
    while true
        r = LK.getVarFromStream(s)
        r === nothing && break
        push!(out, r)
        length(out) > 20 && break
    end
    LK.Sclose(s)
    return out
end

@testset "find_longopt (pl-init.c:147-161)" begin
    @test LK.find_longopt("home", ["swipl", "--home=/x", "a"]) == "home=/x"
    @test LK.find_longopt("home", ["--foo", "--home", "x"]) == "home"
    @test LK.find_longopt("home", ["--foo", "--bar=1"]) === nothing
    @test LK.find_longopt("home", String[]) === nothing
    # `--` ends the arguments (:153): a long option after it is not seen
    @test LK.find_longopt("home", ["--", "--home=/x"]) === nothing
    @test LK.find_longopt("home", ["--home=/a", "--", "--home=/b"]) == "home=/a"
    # a single dash is no long option; the match is by case
    @test LK.find_longopt("home", ["-home=/x"]) === nothing
    @test LK.find_longopt("home", ["--HOME=/x"]) === nothing
    # `optcmp` lets `-` and `_` match each other (:129-132)
    @test LK.find_longopt("auto_load", ["--auto-load=true"]) == "auto-load=true"
    @test LK.find_longopt("auto-load", ["--auto_load"]) == "auto_load"
    # AS IS: a word that is shorter than the option does not match; one that goes on after the name does (optcmp's `!*opt` test only
    # asks that `opt` is used up: `--homex` answers `homex`)
    @test LK.find_longopt("home", ["--ho"]) === nothing
    @test LK.find_longopt("home", ["--homex"]) == "homex"
    # the word handed to `is_longopt` by findHome (:679): `is_longopt(find_longopt(...), name)` is the value after `=`
    r = LK.find_longopt("home", ["swipl", "--home=/opt/swi"])
    @test LK.is_longopt(r, "home") == "/opt/swi"
    @test LK.find_longopt("home", SubString.(["--home=/y"], 1)) == "home=/y"
end

@testset "is_boot_session (pl-init.c:661-671)" begin
    @test LK.is_boot_session(["swipl", "-b", "boot/init.pl"])
    @test LK.is_boot_session(["swipl", "x", "-b"])
    @test !LK.is_boot_session(String[])
    @test !LK.is_boot_session(["swipl"])
    @test !LK.is_boot_session(["swipl", "-bx"])            # strcmp: the whole word
    @test !LK.is_boot_session(["swipl", "--", "-b"])       # `--` ends the scan (:666)
    @test LK.is_boot_session(["-b", "--"])
end

@testset "remove_trailing_whitespace (pl-init.c:322-328)" begin
    @test LK.remove_trailing_whitespace("abc") == "abc"
    @test LK.remove_trailing_whitespace("abc  \n") == "abc"
    @test LK.remove_trailing_whitespace("a b \t\r\n") == "a b"      # an inner blank stays
    @test LK.remove_trailing_whitespace("   ") == ""
    @test LK.remove_trailing_whitespace("") == ""
    @test LK.remove_trailing_whitespace("a\x01 ") == "a"           # any byte <= ' '
    @test LK.remove_trailing_whitespace(" a") == " a"               # leading white space stays
    # `strlen` ends the text at the first NUL byte (:324)
    @test LK.remove_trailing_whitespace("ab\0cd  ") == "ab"
    # HAND-WRITTEN, the mechanical result of the C: `e[-1] <= ' '` compares a `char`, signed on the pin's x86-64 build, so the bytes
    # of a non-ASCII text (0x80 and up, negative) are cut like white space. An ABI file is ASCII; this is not a swipl-visible answer.
    @test LK.remove_trailing_whitespace("é") == ""
    @test LK.remove_trailing_whitespace("ab é") == "ab"
end

@testset "match_abi_version and the BAD_HOME answers (pl-init.c:331-339)" begin
    @test LK.BAD_HOME_NO_ABI == -1
    @test LK.BAD_HOME_BAD_ABI == -2
    @test LK.BAD_HOME_ABI_MISMATCH == -3
    @test LK.BAD_HOME_NO_DIR == -4
    @test LK.match_abi_version("swipl-abi-2-68-0000abcd-00001234", "swipl-abi-2-68-0000abcd-00001234") == 1
    @test LK.match_abi_version("swipl-abi-2-68-0000abcd-00001234", "swipl-abi-2-68-0000abcd-00001235") == -3
    @test LK.match_abi_version("a", "a ") == -3                      # strcmp: a trailing blank is a difference
    @test LK.match_abi_version("a", "A") == -3
    @test LK.match_abi_version("", "") == 1
    @test LK.match_abi_version("a", "") == LK.BAD_HOME_ABI_MISMATCH
    # `check_home` cuts the file's text first: the two together accept an `ABI` file that ends in a newline
    @test LK.match_abi_version("k-1", LK.remove_trailing_whitespace("k-1\n")) == 1
end

@testset "is_hash_bang_file (pl-init.c:759-777)" begin
    mktempdir() do d
        f(name, text) = (p = joinpath(d, name); write(p, text); p)
        @test LK.is_hash_bang_file(f("a.pl", "#!/usr/bin/swipl\n:- initialization(main).\n"))
        @test LK.is_hash_bang_file(f("b.pl", "#!"))
        @test !LK.is_hash_bang_file(f("c.pl", "#"))                 # the second Sgetc is EOF
        @test !LK.is_hash_bang_file(f("d.pl", ""))
        @test !LK.is_hash_bang_file(f("e.pl", "# !/usr/bin/swipl\n"))
        @test !LK.is_hash_bang_file(f("f.pl", "!#"))
        @test !LK.is_hash_bang_file(f("g.pl", ":- true.\n#!x\n"))     # only the first two bytes count
        @test !LK.is_hash_bang_file(joinpath(d, "no_such_file.pl")) # Sopen_file fails: false
    end
    # a name of PATH_MAX bytes or more: PrologPath answers NULL (ENAMETOOLONG), the answer is false
    @test !LK.is_hash_bang_file("/" * "a"^(LK.PATH_MAX + 1))
end

@testset "replace_extension (pl-init.c:1323-1339)" begin
    @test LK.replace_extension("swipl", "prc") == "swipl.prc"
    @test LK.replace_extension("/usr/bin/swipl", "prc") == "/usr/bin/swipl.prc"
    @test LK.replace_extension("swipl.exe", "prc") == "swipl.prc"
    @test LK.replace_extension("/usr/bin/swipl.bin", "prc") == "/usr/bin/swipl.prc"
    @test LK.replace_extension("a.b.c", "x") == "a.b.x"             # the last dot
    @test LK.replace_extension("swipl.", "prc") == "swipl.prc"
    # the scan stops at the last `/`: a dot in a directory name is no extension (:1332)
    @test LK.replace_extension("/a.b/swipl", "prc") == "/a.b/swipl.prc"
    @test LK.replace_extension("a/", "p") == "a/.p"
    # AS IS: the scan runs down to `s > path`, so a leading dot is an extension separator
    @test LK.replace_extension(".bashrc", "prc") == ".prc"
    @test LK.replace_extension("", "prc") == ".prc"
    @test LK.replace_extension("x.prc", "") == "x."
end

@testset "getVarFromStream (pl-init.c:1018-1052)" begin
    @test _pi_pairs("a=b\n") == [("a", "b")]
    @test _pi_pairs("stack_limit=1g\nhome=/x\n") == [("stack_limit", "1g"), ("home", "/x")]
    # a line with no `=` is dropped at its newline (:1033-1035)
    @test _pi_pairs("novalue\nk=v\n") == [("k", "v")]
    @test _pi_pairs("\n\nx=1\n") == [("x", "1")]
    # the value ends at the newline or at the end of the file (:1045-1047)
    @test _pi_pairs("k=v") == [("k", "v")]
    @test _pi_pairs("k=") == [("k", "")]
    @test _pi_pairs("k=\nj=2\n") == [("k", ""), ("j", "2")]
    @test _pi_pairs("=v\n") == [("", "v")]
    @test _pi_pairs("a=b=c\n") == [("a", "b=c")]                    # only the first `=` splits
    @test _pi_pairs("k=v\r\n") == [("k", "v\r")]                    # no carriage-return handling
    # the end of the file before an `=` answers false (:1028)
    @test isempty(_pi_pairs(""))
    @test isempty(_pi_pairs("abc"))
    @test isempty(_pi_pairs("abc\n"))
    @test _pi_pairs("a=b\nrest") == [("a", "b")]
end

@testset "PL_is_initialised (pl-init.c:1393-1405)" begin
    gd = LK.PL_global_data{_PI}()
    @test LK.PL_is_initialised(gd) == (false, 0, String[])
    # the arguments are set at :1501-1503, long before `GD->initialised = true` (:1667): they do not make it true
    gd.cmdline.os_argv = String["swipl", "-q", "x.pl"]
    @test LK.PL_is_initialised(gd) == (false, 0, String[])
    gd.cmdline.initialised = true                                    # what PL_initialise_tail! does at :1667
    ok, argc, argv = LK.PL_is_initialised(gd)
    @test ok
    @test argc == 3
    @test argv == String["swipl", "-q", "x.pl"]
    # two databases keep their own flag
    gd2 = LK.PL_global_data{_PI}()
    @test LK.PL_is_initialised(gd2) == (false, 0, String[])
end
