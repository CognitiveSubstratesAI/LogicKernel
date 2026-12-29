# ORIGINAL: tests of pl-glob.c mb_add_path (NEXT2): the readdir name in the locale's multibyte encoding, recoded as UTF-8
# test/files/test_next2.jl — `mb_add_path` white box (the entries `glob_info.files` after a call, the `fend` count) and
# `expand` over a directory whose names are not ASCII (the path of `expand_file_name/2`, through `expand`). The expected
# names are swipl 10.1.20's own (`expand_file_name('<dir>/*', L)` in a UTF-8 locale, read 2026-12-14: base names
# [97,46,116,120,116] [115,117,98] [233,46,116,120,116] [26085,26412,46,116,120,116] [128512,46,116,120,116], and
# [120,233] for `<dir>/sub/*`); sorted by code point, `sub` between `a.txt` and `é.txt`. A name that is not valid UTF-8
# has no swipl row (the swipl on PATH is a debug build), so the rows below pin what the kernel does (it drops the name, as
# a release build of upstream does), by a comment and by name.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# the conversion is libc's, under the process LC_CTYPE: the rows run in a UTF-8 locale, as swipl's did
LK.ansi_locale_init()
const _N2_LOCALE = first(LK._libc_setlocale(LK.LC_CTYPE, nothing))
LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")

_n2_info() = LK.glob_info(String[], LK.initPattern(), 0, 0)
_n2_ld() = LK.PL_local_data{_TL}(LK.PL_global_data{_TL}())
_n2_codes(s::AbstractString) = Int[Int(c) for c in s]

@testset "NEXT2: mb_add_path adds the name as UTF-8 (pl-glob.c mb_add_path)" begin
    info = _n2_info()
    @test LK.mb_add_path("a.txt", info) === nothing
    @test info.files == ["a.txt"] && info.fend == 1
    LK.mb_add_path("dir/é.txt", info)                           # 2-byte sequence
    LK.mb_add_path("日本", info)                                  # 3-byte sequences
    LK.mb_add_path("😀", info)                                   # a 4-byte sequence
    @test info.fend == 4
    @test info.files[2] == "dir/é.txt" && ncodeunits(info.files[2]) == 10
    @test codeunits(info.files[3]) == UInt8[0xe6, 0x97, 0xa5, 0xe6, 0x9c, 0xac]
    @test codeunits(info.files[4]) == UInt8[0xf0, 0x9f, 0x98, 0x80]
    @test all(isvalid, info.files)
    # the empty name is added too (upstream adds `strlen(path)+1` bytes: the NUL alone)
    LK.mb_add_path("", info)
    @test info.files[5] == "" && info.fend == 5
    # the entry's index is its place: `expand_entry` reads what `mb_add_path` appended, in order
    @test [LK.expand_entry(info, i) for i in 0:4] ==
        ["a.txt", "dir/é.txt", "日本", "😀", ""]
end

@testset "NEXT2: mb_add_path drops a name that is not valid in the locale (as a release build of upstream does)" begin
    info = _n2_info()
    LK.mb_add_path("ok", info)
    bad = String(UInt8[0x62, 0x61, 0x64, 0xff, 0x2e, 0x74])      # "bad" + a lone 0xFF byte
    @test !isvalid(bad)
    @test LK.mb_add_path(bad, info) === nothing
    @test info.files == ["ok"] && info.fend == 1                # not added, not counted
    # a Latin-1 byte (0xE9 alone) is not UTF-8 either
    @test !isvalid(String(UInt8[0x6c, 0xe9]))
    LK.mb_add_path(String(UInt8[0x6c, 0xe9]), info)
    # an incomplete sequence at the end, and a surrogate (ED A0 80)
    LK.mb_add_path(String(UInt8[0x62, 0xc3]), info)
    LK.mb_add_path(String(UInt8[0xed, 0xa0, 0x80]), info)
    @test info.files == ["ok"] && info.fend == 1
    LK.mb_add_path("fine", info)                                # the buffer still takes a good name after the refusals
    @test info.files == ["ok", "fine"] && info.fend == 2
end

@testset "NEXT2: expand over a directory of non-ASCII names == expand_file_name/2 of swipl" begin
    ld = _n2_ld()
    mktempdir() do d
        for n in ("a.txt", "é.txt", "日本.txt", "😀.txt")
            write(joinpath(d, n), "")
        end
        mkdir(joinpath(d, "sub"))
        write(joinpath(d, "sub", "xé"), "")
        base(l) = [_n2_codes(basename(x)) for x in LK.sort_expand(ld, l)]

        all5 = LK.expand(ld, d * "/*")
        @test all5 !== nothing && length(all5) == 5
        @test all(isvalid, all5)
        @test base(all5) == [
            [97, 46, 116, 120, 116], [115, 117, 98], [233, 46, 116, 120, 116],
            [26085, 26412, 46, 116, 120, 116], [128512, 46, 116, 120, 116]
        ]
        txt = LK.expand(ld, d * "/*.txt")
        @test length(txt) == 4 && base(txt) == base(all5)[[1, 3, 4, 5]]
        sub = LK.expand(ld, d * "/sub/*")
        @test base(sub) == [[120, 233]]
        @test dirname(only(sub)) == d * "/sub"                  # the directory part is the prefix, same as given
        # a pattern with a non-ASCII wildcard head
        @test base(LK.expand(ld, d * "/é*")) == [[233, 46, 116, 120, 116]]
        @test base(LK.expand(ld, d * "/日?.txt")) == [[26085, 26412, 46, 116, 120, 116]]
        @test LK.expand(ld, d * "/nothing*") == String[]
    end
end

# no swipl row (see the header): the kernel drops a name that is not valid UTF-8; the names that are valid stay.
# The file is made by libc with the bytes as they are, and the testset first sees it in the directory: a file system that
# refuses the name (macOS) is skipped by name, not passed in silence
@testset "NEXT2: expand drops a directory entry whose name is not valid UTF-8 (kernel behaviour; swipl stops on it)" begin
    if Sys.islinux()
        ld = _n2_ld()
        mktempdir() do d
            write(joinpath(d, "good.txt"), "")
            bad = String(UInt8[0x62, 0x61, 0x64, 0xff, 0x2e, 0x74, 0x78, 0x74])
            f = ccall(:fopen, Ptr{Cvoid}, (Cstring, Cstring), string(d, "/", bad), "w")
            @test f != C_NULL
            f == C_NULL || ccall(:fclose, Cint, (Ptr{Cvoid},), f)
            names = LK._readdir_names(d)
            @test bad in names && "good.txt" in names
            r = LK.expand(ld, d * "/*")
            @test r !== nothing && all(isvalid, r)
            @test [basename(x) for x in r] == ["good.txt"]
            ccall(:unlink, Cint, (Cstring,), string(d, "/", bad))
        end
    else
        @test_skip "this file system may refuse a name that is not valid UTF-8"
    end
end

# pl-glob.c mb_add_path's ENC_ANSI text: in the C locale mbrtowc takes no byte above 127, so the name is not added
@testset "NEXT2: mb_add_path in the C locale drops a non-ASCII name" begin
    LK._libc_setlocale(LK.LC_CTYPE, "C")
    info = _n2_info()
    LK.mb_add_path("é.txt", info)
    LK.mb_add_path("a.txt", info)
    @test info.files == ["a.txt"] && info.fend == 1
    LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")
end

# the same through `expand` (NEXT2-13: it adds the directory's names with mb_add_path, not as they are). In a UTF-8 locale and in the C locale
# the later `utf8_exists_file` of each name gives the same answer either way; in an ISO 8859-1 locale the name of the byte 0xE9 is found only when
# it was recoded. The locale is compiled here by `localedef` into a temporary directory (LOCPATH), nothing is installed. swipl 11.1.0 in that
# locale: `expand_file_name('*', L)` of this directory answers a.txt and é.txt
@testset "NEXT2: expand in an ISO 8859-1 locale answers the names as UTF-8" begin
    if Sys.islinux() && Sys.which("localedef") !== nothing &&
        isfile("/usr/share/i18n/locales/en_US")
        ld = _n2_ld()
        mktempdir() do locdir
            run(`localedef -i en_US -f ISO-8859-1 $(joinpath(locdir, "latin1"))`)
            mktempdir() do d
                write(joinpath(d, "a.txt"), "")
                name = string(d, "/", String(UInt8[0xe9, 0x2e, 0x74, 0x78, 0x74]))
                f = ccall(:fopen, Ptr{Cvoid}, (Cstring, Cstring), name, "w")
                @test f != C_NULL
                f == C_NULL || ccall(:fclose, Cint, (Ptr{Cvoid},), f)
                r = withenv("LOCPATH" => locdir) do
                    try
                        LK._libc_setlocale(LK.LC_CTYPE, "latin1")
                        @test first(LK._libc_setlocale(LK.LC_CTYPE, nothing)) == "latin1"
                        LK.expand(ld, d * "/*")
                    finally
                        delete!(ENV, "LOCPATH")
                        LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")
                    end
                end
                @test r !== nothing && sort([basename(x) for x in r]) == ["a.txt", "é.txt"]
                ccall(:unlink, Cint, (Cstring,), name)
            end
        end
    else
        @test_skip "no localedef or no locale sources here: no ISO 8859-1 locale can be made"
    end
end

_N2_LOCALE === nothing || LK._libc_setlocale(LK.LC_CTYPE, _N2_LOCALE)
