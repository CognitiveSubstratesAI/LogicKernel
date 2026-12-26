# ORIGINAL: PLAT5's rows — the Unix-on-NT layer of swipl-devel 18168e629eab (the pin): src/os/windows/utf8.c, uxnt.c and
# ssl_applink.c, as src/os/windows/uxnt.jl. The expected values are the C at the pin, hand-written: swipl on Linux cannot be asked
# for a Windows C function, so each testset names the C lines it follows (convention of test_locgap1.jl). Every Win32 or CRT
# call is an injected callable, a field of the NamedTuple `w` the test builds (`_x_w`), so the logic around the call runs on Linux.
# test/core_lang/test_plat5.jl — no term type (the layer works on UTF-8 and UTF-16 vectors), so the file runs once:
#   * utf8.c: the 2 to 6 byte decoder and encoder; uxnt.c: errno mapping, the wide/UTF-8 conversions and their size limits;
#   * name handling: UNC test, `\\?\` prefixes, reserved device names, the Prolog <-> Windows name conversions, canonical form;
#   * the on-disk case walk with its directory cache, file identity, `_xos_access`' three modes, remove/rename/size/time,
#     opendir/readdir, getcwd, the environment calls and `OPENSSL_Applink`.
# Windows SDK numbers (ERROR_*, errno of the MSVC CRT, GENERIC_*, the FILETIME epoch) are not in the pin: UNVERIFIED, marked at the row.
# NOT HERE: `_xos_close _xos_read _xos_write _xos_lseek _xos_tell` and `__declspec` (PLATFORM: a bare CRT call or an attribute).
# Mutation-tested by tools/mutants/PLAT5.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# ---- helpers ----------------------------------------------------------------------------------------------------------------
_x_u8(s::AbstractString)::Vector{UInt8} = Vector{UInt8}(codeunits(s))
_x_u16(s::AbstractString)::Vector{UInt16} = transcode(UInt16, String(s))
_x_s8(b::Vector{UInt8})::String = String(copy(b))
_x_s16(v::Vector{UInt16})::String = transcode(String, v)
# a fake Win32 layer: `kw` override or add fields of the NamedTuple the functions under test read
_x_w(; kw...) = NamedTuple(kw)

@testset "utf8.c:59-90 _xos_utf8_get_char: forms of 2 to 6 bytes, and a byte that starts no form is its own value" begin
    # UNVERIFIED on the kernel: gate decides
    g(b) = LK._xos_utf8_get_char(UInt8.(b), 1)
    @test g([0x41]) == (2, 0x41)                                   # one byte: the last line, `*chr = (*in)&0xff`
    @test g([0xc3, 0xa9]) == (3, 0xe9)                             # 2-byte: ((0xc3&0x1f)<<6)|(0xa9&0x3f) (:61-64)
    @test g([0xe2, 0x82, 0xac]) == (4, 0x20ac)                     # 3-byte, EURO SIGN (:66-69)
    @test g([0xf0, 0x9f, 0x98, 0x80]) == (5, 0x1f600)              # 4-byte (:71-74)
    @test g([0xf8, 0x88, 0x80, 0x80, 0x80]) == (6, 0x200000)       # 5-byte: ((0xf8&3)<<24)|(8<<18) (:76-79)
    @test g([0xfc, 0x84, 0x80, 0x80, 0x80, 0x80]) == (7, 0x4000000)  # 6-byte: ((0xfc&1)<<30)|(4<<24) (:81-84)
    @test g([0xc0, 0x80]) == (3, 0)                                # the overlong form is accepted as the C reads it
    # Error: no valid form -> the byte, one step on (:86-88)
    @test g([0x80]) == (2, 0x80)                                   # a lone continuation byte
    @test g([0xc3, 0x41]) == (2, 0xc3)                             # the continuation test CONT(1) fails
    @test g([0xe2, 0x82]) == (2, 0xe2)                             # truncated 3-byte: CONT(2) reads the terminating 0
    @test g([0xff]) == (2, 0xff)
    @test g([0xfe, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80]) == (2, 0xfe)  # (in[0]&0xfe)==0xfc fails for 0xfe
    @test LK._xos_utf8_get_char(UInt8[], 1) == (2, 0)              # past the end reads the terminating 0
    @test LK._xos_utf8_get_char(_x_u8("aé"), 2) == (4, 0xe9)       # read from an index, not only the start
end

@testset "utf8.c:92-125 _xos_utf8_put_char: every range boundary, and no output at or above 0x80000000" begin
    # UNVERIFIED on the kernel: gate decides
    p(c) = (o=UInt8[]; LK._xos_utf8_put_char(o, Int(c)); o)
    @test p(0x41) == [0x41]
    @test p(0x7f) == [0x7f]                                        # chr < 0x80 (:94)
    @test p(0x80) == [0xc2, 0x80]                                  # chr < 0x800 (:96-98)
    @test p(0x7ff) == [0xdf, 0xbf]
    @test p(0x800) == [0xe0, 0xa0, 0x80]                           # chr < 0x10000 (:99-102)
    @test p(0xffff) == [0xef, 0xbf, 0xbf]
    @test p(0x10000) == [0xf0, 0x90, 0x80, 0x80]                   # chr < 0x200000 (:103-107)
    @test p(0x1fffff) == [0xf7, 0xbf, 0xbf, 0xbf]
    @test p(0x200000) == [0xf8, 0x88, 0x80, 0x80, 0x80]            # chr < 0x4000000 (:108-113)
    @test p(0x3ffffff) == [0xfb, 0xbf, 0xbf, 0xbf, 0xbf]
    @test p(0x4000000) == [0xfc, 0x84, 0x80, 0x80, 0x80, 0x80]     # (unsigned)chr < 0x80000000 (:114-121)
    @test p(0x7fffffff) == [0xfd, 0xbf, 0xbf, 0xbf, 0xbf, 0xbf]
    @test p(0x80000000) == UInt8[]                                 # none of the branches: nothing is written
    # the encoder and the decoder are inverse over every boundary
    for c in (
        0x0,
        0x7f,
        0x80,
        0x7ff,
        0x800,
        0xffff,
        0x10000,
        0x1fffff,
        0x200000,
        0x3ffffff,
        0x4000000,
        0x7fffffff
    )
        b = p(c)
        @test LK._xos_utf8_get_char(b, 1) == (length(b) + 1, Int(c))
    end
    o = UInt8[0x61]
    LK._xos_utf8_put_char(o, 0xe9 % Int)                               # appends: the C returns the moved pointer
    @test o == [0x61, 0xc3, 0xa9]
end

@testset "uxnt.c:92 _xos_errno and :97-113 set_posix_error: the four Win32 errors, else 0" begin
    # UNVERIFIED on the kernel: gate decides. The Win32 numbers are winerror.h's and the errno numbers the MSVC CRT's: not in the pin.
    st = LK.XosState()
    @test LK._xos_errno(st) == 0                                   # a fresh state: errno 0
    for (win, errno) in ((5, 13), (2, 2), (32, 11), (183, 17))      # ACCESS_DENIED->EACCES, FILE_NOT_FOUND->ENOENT, SHARING->EAGAIN, ALREADY_EXISTS->EEXIST
        LK.set_posix_error(st, win)
        @test LK._xos_errno(st) == errno
    end
    LK.set_posix_error(st, 5)
    LK.set_posix_error(st, 1234)                                   # any other code resets it to 0 (`int error = 0` and no default arm)
    @test LK._xos_errno(st) == 0
    st.errno = 7
    @test LK._xos_errno(st) == 7                                   # it is the state's field
    @test LK.XOS_EACCES == 13 && LK.XOS_ENOENT == 2 && LK.XOS_EAGAIN == 11 &&
        LK.XOS_EEXIST == 17 && LK.XOS_ENAMETOOLONG == 38
end

@testset "uxnt.c:118-139 wcstoutf8: UTF-16 to UTF-8 within len-1 bytes, ENAMETOOLONG when it does not fit" begin
    # UNVERIFIED on the kernel: gate decides (ENAMETOOLONG = 38 is the MSVC CRT's)
    st = LK.XosState()
    @test LK.wcstoutf8(st, _x_u16("abc"), 4) == _x_u8("abc")       # 3 bytes + the 0 fit in 4
    @test st.errno == 0
    @test LK.wcstoutf8(st, _x_u16("abc"), 3) === nothing           # `FITS_UTF8(c, o, e)`: 2+1 <= e=2 fails (:128-131)
    @test st.errno == 38
    st.errno = 0
    @test LK.wcstoutf8(st, _x_u16("é€"), 6) == _x_u8("é€")         # 2 + 3 bytes + the 0
    @test LK.wcstoutf8(st, _x_u16("é€"), 5) === nothing            # 2 + 3 > e=4
    @test st.errno == 38
    @test LK.wcstoutf8(st, [0xd83d, 0xde00], 5) == [0xf0, 0x9f, 0x98, 0x80]   # a surrogate pair is one 4-byte character
    @test LK.wcstoutf8(st, UInt16[], 1) == UInt8[]                 # the empty text fits one byte
    @test LK.wcstoutf8(st, UInt16[0x61, 0x0, 0x62], 9) == [0x61]   # a 0 unit ends the text
    @test LK.wcstoutf8(st, [0xd800], 4) == [0xed, 0xa0, 0x80]      # a lone surrogate keeps its code point
end

@testset "uxnt.c:141-162 wcutf8len and :164-187 _xos_utf8towcs, :189-205 utf8_wcslen" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.wcutf8len(UInt16[]) == 0
    @test LK.wcutf8len(_x_u16("abc")) == 3                         # c < 0x80: one byte (:150-151)
    @test LK.wcutf8len(_x_u16("é€😀")) == 2 + 3 + 4                # the byte count of `utf8_put_char` of each (:153-157)
    @test LK.wcutf8len(UInt16[0x61, 0x0, 0x62]) == 1               # stops at the 0
    @test LK.wcutf8len([0xd800]) == 3
    st = LK.XosState()
    @test LK._xos_utf8towcs(st, _x_u8("abc"), 4) == _x_u16("abc")
    @test LK._xos_utf8towcs(st, _x_u8("abc"), 3) === nothing       # `o+wl >= e` against the room for the 0 (:174-179)
    @test st.errno == 38
    st.errno = 0
    @test LK._xos_utf8towcs(st, _x_u8("😀"), 3) == [0xd83d, 0xde00]  # two units, then the 0, fit in 3
    @test LK._xos_utf8towcs(st, _x_u8("😀"), 2) === nothing
    @test st.errno == 38
    @test LK._xos_utf8towcs(st, UInt8[0xff, 0x61], 9) == [0x00ff, 0x61]  # an invalid byte is its own code point (utf8.c Error arm)
    @test LK._xos_utf8towcs(st, UInt8[0x61, 0x0, 0x62], 9) == [0x61]
    # utf8_wcslen counts the UTF-16 units of the first `len` bytes: a character starting inside the window counts whole
    s = _x_u8("a€😀")                                              # 1 + 3 + 4 bytes
    @test LK.utf8_wcslen(s, 8) == 1 + 1 + 2
    @test LK.utf8_wcslen(s, 4) == 2                                # "a€"
    @test LK.utf8_wcslen(s, 2) == 2                                # `while (s < e)` takes the € that starts at byte 2
    @test LK.utf8_wcslen(s, 1) == 1
    @test LK.utf8_wcslen(s, 0) == 0
end

@testset "uxnt.c:287-300 is_unc_char / is_unc_path, :302-312 _xos_win_prefix_length, :327-337 is_reserved_name, :339-352 remove_win_prefix" begin
    # UNVERIFIED on the kernel: gate decides
    for c in ('a', 'Z', '5', '.', ':')
        @test LK.is_unc_char(Int(c))                               # ASCII alnum, `.` and `:`
    end
    for c in ('/', '\\', ' ', '_', '-', '\0')
        @test !LK.is_unc_char(Int(c))
    end
    @test !LK.is_unc_char(233)                                  # not ASCII: `c < 0x80` fails
    @test LK.is_unc_path(_x_u8("//host/x"))                        # two separators, host characters, a separator
    @test LK.is_unc_path(_x_u8("\\\\host\\x"))
    @test LK.is_unc_path(_x_u8("//a.b:80/x"))
    @test !LK.is_unc_path(_x_u8("//host"))                         # no separator after the host
    @test !LK.is_unc_path(_x_u8("//"))
    @test !LK.is_unc_path(_x_u8("/host/x"))
    @test !LK.is_unc_path(_x_u8("//h-st/x"))                       # `-` ends the host without a separator
    @test LK.is_unc_path(_x_u8("///x"))                            # an empty host: the third separator already matches
    @test !LK.is_unc_path(UInt8[])
    # the path prefix is tested first, so the UNC prefix `\\?\UNC` is read as `\\?\` (4): the C's order (:304-311)
    @test LK._xos_win_prefix_length(_x_u16("\\\\?\\C:\\x")) == 4
    @test LK._xos_win_prefix_length(_x_u16("\\\\?\\UNC\\h\\s")) == 4
    @test LK._xos_win_prefix_length(_x_u16("\\\\?\\")) == 4
    @test LK._xos_win_prefix_length(_x_u16("C:\\x")) == 0
    @test LK._xos_win_prefix_length(_x_u16("\\\\h\\s")) == 0
    @test LK._xos_win_prefix_length(UInt16[]) == 0
    for n in
        ("CON", "PRN", "AUX", "NUL", "COM1", "COM9", "LPT1", "LPT9", "nul", "Com5", "lPt3")
        @test LK.is_reserved_name(_x_u16(n))                       # the table of :314-324, compared without regard to case
    end
    for n in ("CON1", "COM0", "LPT", "COMM1", "", "NULL", "AU", "CON.txt")
        @test !LK.is_reserved_name(_x_u16(n))
    end
    s = _x_u16("\\\\?\\C:\\x")
    LK.remove_win_prefix(s)
    @test s == _x_u16("C:\\x")                                     # the tail moves over the prefix
    s = _x_u16("C:\\x")
    LK.remove_win_prefix(s)
    @test s == _x_u16("C:\\x")                                     # no prefix: unchanged
end

@testset "uxnt.c:365-436 _xos_os_filenameW: \\\\?\\ names, the UNC form, a reserved name, a relative name that resolves to a UNC path" begin
    # UNVERIFIED on the kernel: gate decides (ENAMETOOLONG = 38 is the MSVC CRT's)
    st = LK.XosState()
    bs(v) = UInt16[c == UInt16('/') ? UInt16('\\') : c for c in v]    # a GetFullPathNameW that only turns / into \
    w = _x_w(get_full_path_name=bs)
    f(name, len) = LK._xos_os_filenameW(st, w, _x_u8(name), len)
    @test f("C:/foo/bar", 15) == _x_u16("\\\\?\\C:\\foo\\bar")     # plen 4 + tlen 10 + 1 <= len (:417-422)
    @test f("C:/foo/bar", 14) === nothing                          # one short
    @test st.errno == 38                                           # `errno = ENAMETOOLONG` (:432)
    st.errno = 0
    # GetFullPathNameW may answer its own \\?\ prefix: remove_win_prefix drops it, the prefix is put back once (:411)
    w2 = _x_w(get_full_path_name=p -> _x_u16("\\\\?\\C:\\foo"))
    @test LK._xos_os_filenameW(st, w2, _x_u8("C:/foo"), 100) == _x_u16("\\\\?\\C:\\foo")
    # UNC: `\\?\UNC` + `\` + the full name from its third unit (:392-405); len is cut by plen-1 = 6 first
    @test f("//server/share/x", 23) == _x_u16("\\\\?\\UNC\\server\\share\\x")
    @test f("//server/share/x", 22) === nothing                    # the full name is 16 units: it needs len-6 >= 17
    @test st.errno == 38
    st.errno = 0
    # a relative name that GetFullPathNameW resolves to a UNC path (the CWD is a UNC path): `\\?\UNC` + full[1:] (:409-416)
    w3 = _x_w(get_full_path_name=p -> _x_u16("\\\\host\\share\\rel"))
    @test LK._xos_os_filenameW(st, w3, _x_u8("rel"), 23) ==
        _x_u16("\\\\?\\UNC\\host\\share\\rel")   # 7 + 15 + 1 <= 23
    @test LK._xos_os_filenameW(st, w3, _x_u8("rel"), 22) === nothing
    # a reserved device name is returned as it is, without a call to GetFullPathNameW (:372-375)
    w4 = _x_w(get_full_path_name=p -> error("must not be called"))
    @test LK._xos_os_filenameW(st, w4, _x_u8("NUL"), 100) == _x_u16("NUL")
    @test LK._xos_os_filenameW(st, w4, _x_u8("com3"), 100) == _x_u16("com3")
    # GetFullPathNameW answers 0: the C falls to the ENAMETOOLONG exit
    st.errno = 0
    @test LK._xos_os_filenameW(
        st, _x_w(get_full_path_name=p -> nothing), _x_u8("C:/x"), 100
    ) === nothing
    @test st.errno == 38
    # a name that does not convert (more than PATH_MAX units) stops at the conversion
    @test LK._xos_os_filenameW(st, w, _x_u8("a"^LK.XOS_PATH_MAX), 100000) === nothing
end

@testset "uxnt.c:438-490 _xos_os_filename: backslashes, runs of separators, trailing ones, the drive root and the UNC host" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.XosState()
    f(name, len=100) =
        (r=LK._xos_os_filename(st, _x_u8(name), len); r === nothing ? nothing : _x_s8(r))
    @test f("a/b/c") == "a\\b\\c"
    @test f("a\\b") == "a\\b"
    @test f("a//b///c") == "a\\b\\c"                               # consecutive separators: one (`o[-1] != '\\'`, :466)
    @test f("C:/") == "C:\\"                                       # the backslash after the drive stays (`o[-2] != ':'`, :480)
    @test f("C:/foo/") == "C:\\foo"                                # a trailing one goes
    @test f("C:/foo//") == "C:\\foo"
    @test f("/") == "\\"                                           # a lone separator: `o == osname` inserts it
    @test f("") == ""
    @test f("//") == "\\"                                          # the UNC mark `\\`, then the trailing loop strips the second
    @test f("//host/share") == "\\\\host\\share"                   # UNC: both leading backslashes kept (:462-465)
    @test f("//host//share") == "\\\\host\\share"
    @test f("//host/") == "\\\\host\\"                             # `eh` is the end of the host: the backslash at `eh` stays (:480)
    @test f("//host/share/") == "\\\\host\\share\\"                # `eh` is set at EVERY separator while `unc` holds, so this one stays
    @test f("é/€") == "é\\€"                                       # multi-byte characters are copied whole
    @test f("abc", 4) == "abc"                                     # e = osname+len-1 = 3 bytes
    st.errno = 0
    @test f("abc", 3) === nothing                                  # FITS_UTF8(c, o, e): 2+1 <= 2 fails (:469-473, 483-488)
    @test st.errno == 38
    st.errno = 0
    @test f("a/", 2) === nothing                                   # a separator is checked too: 1+1 <= e=1 fails
    @test st.errno == 38
    @test f("a/", 3) == "a"                                        # and with room the trailing backslash goes again
    @test f("é", 3) == "é"
    @test f("é", 2) === nothing
end

@testset "uxnt.c:492-535 _xos_canonical_filenameW/_xos_canonical_filename, :537-549 _xos_is_absolute_filename" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.XosState()
    cw(s, len=100) = (
        r=LK._xos_canonical_filenameW(st, _x_u16(s), len);
        r === nothing ? nothing : _x_s8(r)
    )
    @test cw("c:\\foo\\bar") == "C:/foo/bar"                       # a lower case drive letter made upper case, `\` made `/`
    @test cw("C:\\x") == "C:/x"
    @test cw("c:") == "C:"
    @test cw("é:\\x") == "é:/x"                                    # not an ASCII letter: kept
    @test cw("1:\\x") == "1:/x"
    @test cw("\\\\host\\share") == "//host/share"
    @test cw("rel\\x/y") == "rel/x/y"
    @test cw("") == ""
    @test cw("a😀") == "a😀"                                        # a surrogate pair comes out as one 4-byte character
    @test cw("ab", 8) == "ab"                                      # `o+6 >= e` is tested before each character (:511-516)
    st.errno = 0
    @test cw("ab", 7) === nothing
    @test st.errno == 38
    @test _x_s8(LK._xos_canonical_filename(st, _x_u8("c:\\Dir\\é"), 100)) == "C:/Dir/é"   # the UTF-8 entry converts first
    @test LK._xos_canonical_filename(st, _x_u8("a"^LK.XOS_PATH_MAX), 100000) === nothing   # no room for PATH_MAX units
    a(s) = LK._xos_is_absolute_filename(_x_u8(s))
    @test a("C:foo") && a("c:") && a("Z:\\x")                      # a drive: an ASCII letter and `:`
    @test !a("1:") && !a("é:") && !a(":")
    @test a("//x") && a("\\\\x") && a("/\\x")                      # two separators: UNC
    @test !a("/x") && !a("\\x") && !a("x") && !a("")
end

@testset "uxnt.c:211-224 existsAndWriteableDir and :226-282 _xos_home: HOME, USERPROFILE, HOMEDRIVE+HOMEPATH, the Windows directory, the drive" begin
    # UNVERIFIED on the kernel: gate decides (the attribute bits are winnt.h's: DIRECTORY 0x10, READONLY 0x1)
    attrs = Dict{String, UInt32}("C:\\w" => 0x10, "C:\\ro" => 0x11, "C:\\file" => 0x20)
    fa(p) = get(attrs, _x_s16(p), nothing)
    w = _x_w(get_file_attributes=fa)
    @test LK.existsAndWriteableDir(w, _x_u16("C:\\w"))             # a directory, not read-only
    @test !LK.existsAndWriteableDir(w, _x_u16("C:\\ro"))           # read-only
    @test !LK.existsAndWriteableDir(w, _x_u16("C:\\file"))         # not a directory
    @test !LK.existsAndWriteableDir(w, _x_u16("C:\\none"))         # INVALID_FILE_ATTRIBUTES
    env(d) = _x_w(
        get_file_attributes=fa,
        get_environment_variable=n ->
            (v=get(d, _x_s16(n), nothing); v === nothing ? nothing : _x_u16(v)),
        get_windows_directory=() -> nothing, getdrive=() -> 3
    )
    home(d, w=env(d)) = (st=LK.XosState(); (_x_s8(LK._xos_home(st, w)), st))
    @test home(Dict("HOME" => "C:\\w"))[1] == "C:/w"
    @test home(Dict("HOME" => "C:\\ro", "USERPROFILE" => "C:\\w"))[1] == "C:/w"     # HOME is not writeable: USERPROFILE
    @test home(
        Dict(
            "HOME" => "C:\\none",
            "USERPROFILE" => "C:\\ro",
            "HOMEDRIVE" => "d:",
            "HOMEPATH" => "\\u"
        )
    )[1] == "D:/u"
    @test home(Dict("HOMEDRIVE" => "d:", "HOMEPATH" => "\\Users\\x"))[1] == "D:/Users/x"   # both: concatenated (Windows-NT)
    @test home(Dict("HOMEDRIVE" => "d:"))[1] == "D:/"              # the drive alone gets a backslash
    @test home(Dict("HOMEPATH" => "\\home"))[1] == "/home"         # the path alone
    @test home(Dict("HOME" => ""))[1] == "C:/"                     # an empty value counts as 0; nothing else: the drive letter (3 = c)
    @test home(Dict{String, String}(), env(Dict{String, String}()))[1] == "C:/"
    wd = _x_w(
        get_file_attributes=fa, get_environment_variable=n -> nothing,
        get_windows_directory=() -> _x_u16("c:\\Windows"), getdrive=() -> 3
    )
    @test home(Dict{String, String}(), wd)[1] == "C:/Windows"      # GetWindowsDirectory
    st = LK.XosState()
    d1 = Dict("HOME" => "C:\\w")
    @test _x_s8(LK._xos_home(st, env(d1))) == "C:/w"
    @test st.home_done
    @test _x_s8(
        LK._xos_home(st, env(Dict("HOMEDRIVE" => "d:", "HOMEPATH" => "\\other")))
    ) == "C:/w"   # computed once (`static done`)
end

@testset "uxnt.c:578-608 is_dot_component and last_component, :717-733 wcs_downcase, :735-745 dircache_hash" begin
    # UNVERIFIED on the kernel: gate decides (ENAMETOOLONG = 38 is the MSVC CRT's)
    d(s, a, b) = LK.is_dot_component(_x_u16(s), a, b)             # units a up to but not including b, 1-based
    @test d(".", 1, 2) && d("..", 1, 3) && d("x\\..", 3, 5) && d("x\\.", 3, 4)
    @test !d("...", 1, 4) && !d("a", 1, 2) && !d(".a", 1, 3) && !d("a.", 1, 3) &&
        !d("..", 1, 2 + 1 + 1)
    lc(s) = (r=LK.last_component(_x_u16(s)); r)
    @test lc("C:\\a\\b") == 6                                      # the index of the first unit after the last separator
    @test lc("a/b") == 3                                           # both separators count
    @test lc("C:\\a\\") === nothing                                # a trailing separator: no last component
    @test lc("abc") === nothing                                    # no separator
    @test lc("\\") === nothing && lc("") === nothing
    st = LK.XosState()
    @test LK.wcs_downcase(st, _x_u16("ABc"), 4) == _x_u16("abc")
    @test LK.wcs_downcase(st, _x_u16("ÉÀ"), 3) == _x_u16("éà")     # towlower of non-ASCII
    @test LK.wcs_downcase(st, _x_u16("ABc"), 3) === nothing        # `o >= e` against len-1
    @test st.errno == 38
    @test LK.dircache_hash(_x_u16("a")) == 97                      # h = h*31 + unit, masked to DIRCACHE_SIZE-1 = 127
    @test LK.dircache_hash(_x_u16("ab")) == (97 * 31 + 98) & 127 == 33
    @test LK.dircache_hash(UInt16[]) == 0
    @test LK.dircache_hash(UInt16[0x61, 0x0, 0x62]) == 97          # stops at the 0
    @test LK.XOS_DIRCACHE_SIZE == 128
end

@testset "uxnt.c:746-800 dircache_get/put/del: one slot per hash, a value shorter than len, a copy" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.XosState()
    k, v = _x_u16("c:\\x"), _x_u16("C:\\X")
    @test LK.dircache_get(st, k, 100) === nothing                  # a miss
    LK.dircache_put(st, k, v)
    @test LK.dircache_get(st, k, 100) == v
    @test LK.dircache_get(st, k, 5) == v                           # the value must be shorter than len (4 < 5)
    @test LK.dircache_get(st, k, 4) === nothing
    r = LK.dircache_get(st, k, 100)
    r[1] = 0x7a
    @test LK.dircache_get(st, k, 100) == v                         # the answer is a copy
    # two keys of one slot (97 and 225 are 97 mod 128): the later put replaces the earlier
    ka, kb = _x_u16("a"), UInt16[225]
    @test LK.dircache_hash(ka) == LK.dircache_hash(kb)
    LK.dircache_put(st, ka, _x_u16("A"))
    LK.dircache_put(st, kb, _x_u16("B"))
    @test LK.dircache_get(st, ka, 10) === nothing                  # the slot holds the other key now
    @test LK.dircache_get(st, kb, 10) == _x_u16("B")
    LK.dircache_del(st, ka)                                        # a delete of a key the slot does not hold changes nothing
    @test LK.dircache_get(st, kb, 10) == _x_u16("B")
    LK.dircache_del(st, kb)
    @test LK.dircache_get(st, kb, 10) === nothing
    LK.dircache_del(st, kb)                                        # an empty slot: no effect
    @test all(isnothing, st.dircache_key) == false                 # `c:\x` is still there
    LK.dircache_del(st, k)
    @test all(isnothing, st.dircache_key) && all(isnothing, st.dircache_value)
end

@testset "uxnt.c:611-715 resolve_component and walk_components, :802-840 dir_case_current and resolve_dir (the case cache)" begin
    # UNVERIFIED on the kernel: gate decides
    tbl = Dict{String, String}(
        "c:\\windows" => "Windows", "c:\\windows\\system32" => "System32",
        "c:\\windows\\system32\\drivers" => "Drivers",
        "c:\\windows\\notepad.exe" => "NOTEPAD.EXE", "c:\\dir\\file" => "File",
        "\\\\?\\c:\\windows" => "Windows"
    )
    calls = Ref(0)
    # FindFirstFile takes either separator: the stand-in looks the lower-cased path up with `/` read as `\`
    key(p) = replace(lowercase(_x_s16(p)), '/' => '\\')
    ff(p) = (calls[] += 1; v=get(tbl, key(p), nothing); v === nothing ? nothing : _x_u16(v))
    w = _x_w(find_first_file=ff)
    st = LK.XosState()
    # resolve_component: `comp` is the 0-based offset of the component; the path is changed in place
    p = _x_u16("c:\\dir\\file")
    @test LK.resolve_component(st, w, p, 7, 100) == (11, true)
    @test _x_s16(p) == "c:\\dir\\File"                             # the on-disk spelling replaces the component
    p = _x_u16("c:\\dir\\file")
    @test LK.resolve_component(st, w, p, 7, 11) == (nothing, true) # comp + l = 11 >= e = 11
    @test st.errno == 38
    p = _x_u16("c:\\dir\\nofile")
    @test LK.resolve_component(st, w, p, 7, 100) == (13, false)    # not found: kept as written, `resolved` false
    @test _x_s16(p) == "c:\\dir\\nofile"
    n = calls[]
    @test LK.resolve_component(st, w, _x_u16("c:\\dir\\.."), 7, 100) == (9, true)   # `.` and `..` are not looked up
    @test LK.resolve_component(st, w, _x_u16("c:\\dir\\"), 7, 100) == (7, true)     # an empty component either
    @test calls[] == n
    # walk_components: the drive and the separators verbatim, each component resolved against the path so far
    wc(s, len=100) = (
        r=LK.walk_components(st, w, _x_u16(s), len);
        (r[1] === nothing ? nothing : _x_s16(r[1]), r[2])
    )
    @test wc("c:\\windows\\system32\\drivers") == ("c:\\Windows\\System32\\Drivers", true)
    @test wc("c:/windows/system32") == ("c:/Windows/System32", true)     # the separators are copied as they are
    @test wc("c:\\windows\\nodir\\x") == ("c:\\Windows\\nodir\\x", false)  # the first missing component: the rest verbatim, incomplete
    @test wc("\\\\?\\c:\\windows") == ("\\\\?\\c:\\Windows", true)        # the `\\?\` prefix and the drive copied verbatim
    @test wc("c:\\windows", 10) == (nothing, true)                 # e = len-1 = 9: the 10 units do not fit
    @test st.errno == 38
    # resolve_dir: the first call walks and caches, the second asks only whether the last component is still spelled so
    st = LK.XosState()
    calls[] = 0
    dir = _x_u16("c:\\windows\\system32\\drivers")
    @test _x_s16(LK.resolve_dir(st, w, dir, 100)) == "c:\\Windows\\System32\\Drivers"
    @test calls[] == 3
    @test _x_s16(LK.resolve_dir(st, w, dir, 100)) == "c:\\Windows\\System32\\Drivers"
    @test calls[] == 4                                             # one dir_case_current, no walk
    tbl["c:\\windows\\system32\\drivers"] = "DRIVERS"              # the directory was renamed on disk
    @test _x_s16(LK.resolve_dir(st, w, dir, 100)) == "c:\\Windows\\System32\\DRIVERS"   # stale: deleted, walked again
    @test calls[] == 4 + 1 + 3
    @test _x_s16(LK.resolve_dir(st, w, dir, 100)) == "c:\\Windows\\System32\\DRIVERS"
    @test calls[] == 4 + 1 + 3 + 1
    st2 = LK.XosState()                                            # an incomplete walk is not cached
    @test _x_s16(LK.resolve_dir(st2, w, _x_u16("c:\\windows\\nodir"), 100)) ==
        "c:\\Windows\\nodir"
    @test all(isnothing, st2.dircache_key)
    # dir_case_current: the last component against what FindFirstFile says
    delete!(tbl, "c:\\windows\\system32")                         # FindFirstFile then finds nothing (uxnt.c:813-816)
    @test LK.dir_case_current(w, _x_u16("c:\\windows\\System32")) == false   # FindFirstFile finds nothing: not current
    tbl["c:\\windows\\system32"] = "System32"
    @test LK.dir_case_current(w, _x_u16("c:\\windows\\System32")) == true    # spelled as on disk
    @test LK.dir_case_current(w, _x_u16("c:\\windows\\system32")) == false   # spelled differently
    @test LK.dir_case_current(w, _x_u16("c:")) == true             # no last component: a root cannot change case
end

@testset "uxnt.c:842-934 _xos_long_file_nameW, _xos_case_canonical_filename, _xos_long_file_name_toA, _xos_long_file_name, _xos_absolute_filename" begin
    # UNVERIFIED on the kernel: gate decides (ENAMETOOLONG = 38 is the MSVC CRT's)
    tbl = Dict{String, String}(
        "c:\\windows" => "Windows", "c:\\windows\\notepad.exe" => "NOTEPAD.EXE",
        "\\x" => "X", "x" => "X"
    )
    ff(p) = (
        v=get(tbl, replace(lowercase(_x_s16(p)), '/' => '\\'), nothing);
        v === nothing ? nothing : _x_u16(v)
    )
    w = _x_w(find_first_file=ff)
    st = LK.XosState()
    lf(s, len=100) = (
        r=LK._xos_long_file_nameW(st, w, _x_u16(s), len);
        r === nothing ? nothing : _x_s16(r)
    )
    @test lf("c:\\windows\\notepad.exe") == "c:\\Windows\\NOTEPAD.EXE"   # directory through resolve_dir, the base through resolve_component
    @test lf("c:/windows/notepad.exe") == "c:/Windows/NOTEPAD.EXE"       # the original separator is kept
    @test lf("\\x") == "\\X"                                       # `base-1 > 1` fails: walk_components
    @test lf("x") == "X"                                           # no directory part
    @test lf("c:\\windows\\notepad.exe", 24) == "c:\\Windows\\NOTEPAD.EXE"
    @test lf("c:\\windows\\notepad.exe", 22) === nothing           # clen + 1 + blen = 22 >= len
    @test st.errno == 38
    st.errno = 0
    @test lf("c:\\windows\\notepad.exe", 23) === nothing           # it fits here, but the component's `comp + l >= e` does not
    @test st.errno == 38
    @test _x_s8(
        LK._xos_case_canonical_filename(st, w, _x_u8("c:/windows/notepad.exe"), 100)
    ) == "C:/Windows/NOTEPAD.EXE"
    @test _x_s8(LK._xos_long_file_name(st, w, _x_u8("c:\\windows\\notepad.exe"), 100)) ==
        "c:\\Windows\\NOTEPAD.EXE"
    @test _x_s8(
        LK._xos_long_file_name_toA(st, w, _x_u16("c:\\windows\\notepad.exe"), 100)
    ) == "c:\\Windows\\NOTEPAD.EXE"
    st.errno = 0
    @test LK._xos_long_file_name_toA(st, w, _x_u16("c:\\windows\\notepad.exe"), 22) ===
        nothing   # wcstoutf8 does not fit
    @test st.errno == 38
    # _xos_absolute_filename: the `\\?\` name through GetFullPathName, then the canonical form (a stand-in that drops the prefix)
    strip_pfx(p) = (
        n=LK._xos_win_prefix_length(p);
        UInt16[c == UInt16('/') ? UInt16('\\') : c for c in p[(n + 1):end]]
    )
    wa = _x_w(get_full_path_name=strip_pfx)
    @test _x_s8(LK._xos_absolute_filename(st, wa, _x_u8("c:/x/y"), 100)) == "C:/x/y"
    @test LK._xos_absolute_filename(
        st, _x_w(get_full_path_name=p -> nothing), _x_u8("c:/x"), 100
    ) === nothing
end

@testset "uxnt.c:952-1020 delete_trailing_slash, compare_file_identifiers, _xos_same_file; :1022-1048 _xos_limited_os_filename" begin
    # UNVERIFIED on the kernel: gate decides
    s = _x_u16("a\\\\\\")
    LK.delete_trailing_slash(s)
    @test s == _x_u16("a")
    s = _x_u16("\\")
    LK.delete_trailing_slash(s)
    @test isempty(s)
    s = _x_u16("a/")
    LK.delete_trailing_slash(s)
    @test s == _x_u16("a/")                                        # only the backslash
    s = UInt16[]
    LK.delete_trailing_slash(s)
    @test isempty(s)
    # compare_file_identifiers: serial number, index high, index low; every handle opened is closed
    closed = Symbol[]
    ids = Dict(
        "p1" => (:h1, (1, 2, 3)),
        "p2" => (:h2, (1, 2, 3)),
        "p3" => (:h3, (1, 2, 4)),
        "p4" => (:h4, (9, 2, 3)),
        "p5" => (:h5, (1, 9, 3))
    )
    ids_info(h) = first(v[2] for v in values(ids) if v[1] === h)
    nopfx(p) = replace(_x_s16(p), "\\\\?\\" => "")             # the identity of a name is looked up without its `\\?\` prefix
    mk(infos=Dict{Symbol, Any}()) = _x_w(
        create_file_identity=p ->
            (e=get(ids, nopfx(p), nothing); e === nothing ? nothing : e[1]),
        get_file_information=h -> get(infos, h, ids_info(h)),
        close_handle=h -> (push!(closed, h); true)
    )
    w = mk()
    c(a, b) = LK.compare_file_identifiers(w, _x_u16(a), _x_u16(b))
    @test c("p1", "p2")
    @test closed == [:h1, :h2]
    empty!(closed)
    @test !c("p1", "p3") && !c("p1", "p4") && !c("p1", "p5")       # each of the three fields decides
    @test length(closed) == 6
    empty!(closed)
    @test !c("none", "p2")                                         # the first does not open: the second is not opened, nothing to close
    @test isempty(closed)
    @test !c("p1", "none")
    @test closed == [:h1]                                          # only the handle that was opened is closed
    empty!(closed)
    w = mk(Dict{Symbol, Any}(:h1 => nothing))                      # GetFileInformationByHandle fails
    @test !c("p1", "p2")
    @test closed == [:h1, :h2]
    # _xos_same_file: equal bytes, equal after conversion without regard to case, trailing backslashes, identity, failure
    bs(v) = UInt16[c == UInt16('/') ? UInt16('\\') : c for c in v]
    st = LK.XosState()
    w = merge(mk(), _x_w(get_full_path_name=bs))
    same(a, b) = LK._xos_same_file(st, w, _x_u8(a), _x_u8(b))
    @test LK._xos_same_file(
        st,
        _x_w(get_full_path_name=p -> error("must not be called")),
        _x_u8("a/b"),
        _x_u8("a/b")
    ) == 1
    @test same("C:/Dir/F", "c:/dir/f") == 1                        # _tcsicmp of the converted names
    @test same("C:/dir/", "C:/dir") == 1                           # the trailing backslash is deleted first
    @test same("p1", "p2") == 1                                    # not equal names, the same file
    @test same("p1", "p3") == 0
    @test LK._xos_same_file(
        st, _x_w(get_full_path_name=p -> nothing), _x_u8("a"), _x_u8("b")
    ) == -1   # a conversion fails
    # _xos_limited_os_filename: every character through towlower((wchar_t)c)
    lim(s, len=100) = (
        r=LK._xos_limited_os_filename(st, _x_u8(s), len);
        r === nothing ? nothing : _x_s8(r)
    )
    @test lim("ABC É") == "abc é"
    @test lim("😀") == "\uf600"                                    # `(wchar_t)0x1F600` = 0xF600 (the pin's cast; towlower of it)
    @test lim("abc", 4) == "abc"
    st.errno = 0
    @test lim("abc", 3) === nothing
    @test st.errno == 38
end

# ---- piece 4: the file manipulations, directories and environment of uxnt.c:1050-1560, ssl_applink.c:57-80 ----------------------
# a GetFullPathNameW that only turns / into \ : the name "C:/x" converts to `\\?\C:\x` (uxnt.c:417-422)
_x_bs(v::Vector{UInt16})::Vector{UInt16} =
    UInt16[c == UInt16('/') ? UInt16('\\') : c for c in v]

@testset "uxnt.c:1049-1063 _xos_open and :1098-1113 _xos_fopen: the converted name, the flags, errno from the CRT call" begin
    # UNVERIFIED on the kernel: gate decides (the errno numbers are the MSVC CRT's)
    st = LK.XosState()
    calls = Any[]
    w = _x_w(
        get_full_path_name=_x_bs,
        wopen=(p, a, m) -> (push!(calls, (_x_s16(p), a, m)); (7, 0))
    )
    @test LK._xos_open(st, w, _x_u8("C:/x"), 2, 384) == 7          # `_wopen(buf, access, mode)` of the converted name (:1059-1062)
    @test calls == [("\\\\?\\C:\\x", 2, 384)]
    w = _x_w(get_full_path_name=_x_bs, wopen=(p, a, m) -> (-1, 2))
    @test LK._xos_open(st, w, _x_u8("C:/x"), 0, 0) == -1
    @test LK._xos_errno(st) == 2                                   # the CRT's errno is the answer's
    # a name that does not convert returns -1 without a call to `_wopen` (:1059-1060)
    w = _x_w(
        get_full_path_name=p -> nothing, wopen=(p, a, m) -> error("must not be called")
    )
    st.errno = 0
    @test LK._xos_open(st, w, _x_u8("C:/x"), 0, 0) == -1
    @test LK._xos_errno(st) == 38
    # _xos_fopen: the mode widened by `& 0xff`, at most MAX_FOPEN_FLAGS-1 = 9 characters of it (:1076-1094)
    fcalls = Any[]
    wf = _x_w(
        get_full_path_name=_x_bs,
        wfopen=(p, m) -> (push!(fcalls, (_x_s16(p), copy(m))); (:file, 0))
    )
    @test LK._xos_fopen(st, wf, _x_u8("C:/x"), _x_u8("rb")) == :file
    @test fcalls == [("\\\\?\\C:\\x", _x_u16("rb"))]
    empty!(fcalls)
    LK._xos_fopen(st, wf, _x_u8("C:/x"), _x_u8("0123456789ab"))
    @test fcalls[1][2] == _x_u16("012345678")                      # `i < MAX_FOPEN_FLAGS-1`: nine units, not ten
    empty!(fcalls)
    LK._xos_fopen(st, wf, _x_u8("C:/x"), _x_u8("012345678"))
    @test fcalls[1][2] == _x_u16("012345678")                      # exactly nine: all of them
    empty!(fcalls)
    LK._xos_fopen(st, wf, _x_u8("C:/x"), UInt8[])
    @test fcalls[1][2] == UInt16[]                                 # an empty mode: `m[0] = 0`
    empty!(fcalls)
    LK._xos_fopen(st, wf, _x_u8("C:/x"), UInt8[0x72, 0xe9])
    @test fcalls[1][2] == UInt16[0x0072, 0x00e9]                   # a byte is one unit, not decoded
    wf2 = _x_w(get_full_path_name=_x_bs, wfopen=(p, m) -> (nothing, 13))
    @test LK._xos_fopen(st, wf2, _x_u8("C:/x"), _x_u8("r")) === nothing
    @test LK._xos_errno(st) == 13                                  # the CRT's errno when `_wfopen` fails
    wf3 = _x_w(
        get_full_path_name=p -> nothing, wfopen=(p, m) -> error("must not be called")
    )
    @test LK._xos_fopen(st, wf3, _x_u8("C:/x"), _x_u8("r")) === nothing   # NULL without a call (:1104-1105)
end

@testset "uxnt.c:1119-1132 _xos_set_win_file_access_check and _xos_get_win_file_access_check: the static starts at OPENCLOSE" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.XosState()
    @test LK._xos_get_win_file_access_check(st) == 2               # `static int win_file_access_check = XOS_ACCESS_OPENCLOSE` (uxnt.h:136)
    @test LK.XOS_ACCESS_ACCESS == 0 && LK.XOS_ACCESS_GETFILESECURITY == 1 &&
        LK.XOS_ACCESS_OPENCLOSE == 2
    @test LK._xos_set_win_file_access_check(st, 0) == 2            # the old value is the answer
    @test LK._xos_get_win_file_access_check(st) == 0
    @test LK._xos_set_win_file_access_check(st, 1) == 0
    @test LK._xos_set_win_file_access_check(st, 1) == 1
    @test LK._xos_get_win_file_access_check(st) == 1
    st2 = LK.XosState()
    @test LK._xos_get_win_file_access_check(st2) == 2              # the static is the state's, not shared
end

@testset "uxnt.c:1402-1424 exists_file_or_dir and :1425-1433 _xos_exists: the DIR flag decides first, then FILE" begin
    # UNVERIFIED on the kernel: gate decides (FILE_ATTRIBUTE_DIRECTORY 0x10, READONLY 0x1, ARCHIVE 0x20 are winnt.h's)
    attrs = Dict(
        "\\\\?\\C:\\d" => UInt32(0x10),
        "\\\\?\\C:\\f" => UInt32(0x20),
        "\\\\?\\C:\\ro" => UInt32(0x21)
    )
    w = _x_w(
        get_full_path_name=_x_bs, get_file_attributes=p -> get(attrs, _x_s16(p), nothing)
    )
    e(name, flags) = LK.exists_file_or_dir(w, _x_u16("\\\\?\\C:\\" * name), flags)
    @test e("d", 2) == 1 && e("f", 2) == 0 && e("ro", 2) == 0      # _XOS_DIR: a directory only (:1405-1411)
    @test e("d", 1) == 0 && e("f", 1) == 1 && e("ro", 1) == 1      # _XOS_FILE: a directory is refused (:1412-1416)
    @test e("d", 0) == 1 && e("f", 0) == 1                         # no flag: anything that exists (:1417)
    @test e("d", 3) == 1 && e("f", 3) == 0                         # both flags: the DIR arm answers first
    @test e("missing", 0) == 0 && e("missing", 1) == 0 && e("missing", 2) == 0   # INVALID_FILE_ATTRIBUTES (:1420)
    # _xos_exists converts the name first; -1 when it cannot (:1428-1430)
    x(name, flags) = LK._xos_exists(LK.XosState(), w, _x_u8(name), flags)
    @test x("C:/d", 2) == 1 && x("C:/f", 2) == 0 && x("C:/f", 1) == 1 &&
        x("C:/nope", 0) == 0
    @test LK._xos_exists(
        LK.XosState(), _x_w(get_full_path_name=p -> nothing), _x_u8("C:/d"), 2
    ) == -1
end

@testset "uxnt.c:1259-1278 _xos_access_dir and _xos_chmod: the converted name, the mode as it is, errno from the CRT" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.XosState()
    calls = Any[]
    w = _x_w(
        get_full_path_name=_x_bs,
        waccess=(p, m) -> (push!(calls, (:waccess, _x_s16(p), m)); (0, 0)),
        wchmod=(p, m) -> (push!(calls, (:wchmod, _x_s16(p), m)); (-1, 13))
    )
    @test LK._xos_access_dir(st, w, _x_u8("C:/d"), 6) == 0
    @test calls == [(:waccess, "\\\\?\\C:\\d", 6)]                 # `_waccess(buf, mode)`: no extra opening or mode change
    empty!(calls)
    @test LK._xos_chmod(st, w, _x_u8("C:/d"), 256) == -1
    @test calls == [(:wchmod, "\\\\?\\C:\\d", 256)]
    @test LK._xos_errno(st) == 13                                  # errno of `_wchmod`
    w = _x_w(
        get_full_path_name=p -> nothing,
        waccess=(p, m) -> error("must not be called"),
        wchmod=(p, m) -> error("must not be called")
    )
    @test LK._xos_access_dir(st, w, _x_u8("C:/d"), 6) == -1
    @test LK._xos_chmod(st, w, _x_u8("C:/d"), 256) == -1           # a name that does not convert: -1, no call
end

@testset "uxnt.c:1134-1258 _xos_access: F_OK and the mode ACCESS through _waccess, the mode OPENCLOSE through open and close" begin
    # UNVERIFIED on the kernel: gate decides (_O_RDONLY 0, _O_WRONLY 1, _O_RDWR 2 and the errno numbers are the MSVC CRT's)
    st = LK.XosState()
    log = Any[]
    attrs = Dict("\\\\?\\C:\\d" => UInt32(0x10), "\\\\?\\C:\\f" => UInt32(0x20))
    wopen_rc = Ref((5, 0))
    base = _x_w(
        get_full_path_name=_x_bs, get_file_attributes=p -> get(attrs, _x_s16(p), nothing),
        waccess=(p, m) -> (push!(log, (:waccess, _x_s16(p), m)); (0, 0)),
        wopen=(p, f, m) -> (push!(log, (:wopen, _x_s16(p), f, m)); wopen_rc[]),
        close_fd=fd -> push!(log, (:close_fd, fd))
    )
    acc(name, mode, mod=base) = LK._xos_access(st, mod, _x_u8(name), mode)
    # the default is OPENCLOSE; F_OK always goes to _waccess (:1155-1156)
    @test acc("C:/f", 0) == 0
    @test log == [(:waccess, "\\\\?\\C:\\f", 0)]
    empty!(log)
    # a directory: _waccess with the mode as it was (:1162-1163)
    @test acc("C:/d", 6) == 0
    @test log == [(:waccess, "\\\\?\\C:\\d", 6)]
    empty!(log)
    # a file: opened and closed with the flags the mode maps to (:1158-1180)
    @test acc("C:/f", 4) == 0                                      # R_OK -> _O_RDONLY
    @test log == [(:wopen, "\\\\?\\C:\\f", 0, 0), (:close_fd, 5)]
    empty!(log)
    @test acc("C:/f", 2) == 0                                      # W_OK -> _O_WRONLY
    @test log[1] == (:wopen, "\\\\?\\C:\\f", 1, 0)
    empty!(log)
    @test acc("C:/f", 6) == 0                                      # R_OK|W_OK -> _O_RDWR
    @test log[1] == (:wopen, "\\\\?\\C:\\f", 2, 0)
    empty!(log)
    @test acc("C:/f", 1) == 0                                      # X_OK is read access (:1166): _O_RDONLY
    @test log[1] == (:wopen, "\\\\?\\C:\\f", 0, 0)
    empty!(log)
    @test acc("C:/f", 3) == 0                                      # X_OK|W_OK -> R_OK|W_OK|X_OK: _O_RDWR
    @test log[1] == (:wopen, "\\\\?\\C:\\f", 2, 0)
    empty!(log)
    # descriptor 0 is a valid one (`fd >= 0`): it is closed and the answer is 0
    wopen_rc[] = (0, 0)
    @test acc("C:/f", 4) == 0
    @test log[end] == (:close_fd, 0)
    empty!(log)
    # the open fails: -1, nothing to close, the CRT's errno stays
    wopen_rc[] = (-1, 13)
    @test acc("C:/f", 4) == -1
    @test length(log) == 1 && log[1][1] === :wopen
    @test LK._xos_errno(st) == 13
    wopen_rc[] = (5, 0)
    empty!(log)
    # the mode ACCESS: _waccess for every mode, no opening, even for a file (:1155)
    LK._xos_set_win_file_access_check(st, LK.XOS_ACCESS_ACCESS)
    @test acc("C:/f", 4) == 0
    @test log == [(:waccess, "\\\\?\\C:\\f", 4)]
    empty!(log)
    wa = merge(base, _x_w(waccess=(p, m) -> (-1, 13)))
    @test acc("C:/f", 2, wa) == -1 && LK._xos_errno(st) == 13      # the CRT's answer and errno
    # a name that does not convert: -1 before any call (:1152-1153)
    wbad = merge(base, _x_w(get_full_path_name=p -> nothing))
    @test acc("C:/f", 4, wbad) == -1
    @test isempty(log)
end

# the HANDLE values the mocks of the Windows calls hand out
const _X_H1 = Ptr{Cvoid}(UInt(0x11))
const _X_H9 = Ptr{Cvoid}(UInt(0x19))
const _X_TT = Ptr{Cvoid}(UInt(0x21))
const _X_PT = Ptr{Cvoid}(UInt(0x22))
const _X_IMP = Ptr{Cvoid}(UInt(0x23))

@testset "uxnt.c:1183-1257 _xos_access, mode GETFILESECURITY: the descriptor, the token, the access check, and the fall back to _waccess" begin
    # UNVERIFIED on the kernel: gate decides (ERROR_INVALID_FUNCTION 1, ERROR_INSUFFICIENT_BUFFER 122, ERROR_NO_TOKEN 1008, GENERIC_READ
    # 0x80000000, GENERIC_WRITE 0x40000000, GENERIC_EXECUTE 0x20000000 are the SDK's)
    st = LK.XosState()
    LK._xos_set_win_file_access_check(st, LK.XOS_ACCESS_GETFILESECURITY)
    log = Any[]
    closed = Any[]
    sizes = Int[]
    function secw(;
        gfs=[(true, 0)],
        err=0,
        thread=_X_TT,
        process=_X_PT,
        dup=_X_IMP,
        check=true,
        extra=NamedTuple()
    )
        i = Ref(0)
        base = _x_w(
            get_full_path_name=_x_bs,
            waccess=(p, m) -> (push!(log, (:waccess, _x_s16(p), m)); (0, 0)),
            get_file_security=(p, n) ->
                (push!(sizes, n); i[] += 1; gfs[min(i[], length(gfs))]),
            get_last_error=() -> err,
            open_thread_token=() -> thread, open_process_token=() -> process,
            duplicate_token=t -> dup,
            map_generic_mask=d -> (push!(log, (:map, d)); d | UInt32(1)),
            access_check=(t, d) -> (push!(log, (:check, t, d)); check),
            close_handle=h -> (push!(closed, h); true)
        )
        return merge(base, extra)
    end
    reset() = (empty!(log); empty!(closed); empty!(sizes); st.errno=0)
    acc(w, mode) = LK._xos_access(st, w, _x_u8("C:/f"), mode)
    pf = "\\\\?\\C:\\f"
    # the whole ladder succeeds: the descriptor read with a 512 byte buffer, the mask mapped, the check made on the impersonation token
    reset()
    @test acc(secw(), 4) == 0
    @test sizes == [512]
    @test log == [(:map, 0x80000000), (:check, _X_IMP, 0x80000001)]  # GENERIC_READ only; the mapped mask goes to AccessCheck (:1223-1240)
    @test closed == [_X_IMP, _X_TT]                                    # `out:` closes imp_token, then token (:1246-1251)
    reset()
    @test acc(secw(), 2) == 0                                      # W_OK: the read-only bit is looked at first (:1201-1203)
    @test log == [(:waccess, pf, 2), (:map, 0x40000000), (:check, _X_IMP, 0x40000001)]
    reset()
    @test acc(secw(), 1) == 0
    @test log == [(:map, 0x20000000), (:check, _X_IMP, 0x20000001)]  # X_OK: GENERIC_EXECUTE
    reset()
    @test acc(secw(), 7) == 0
    @test log[2][2] == 0xe0000000                                  # all three bits
    reset()
    @test acc(secw(; check=false), 4) == -1                      # `access_status` false: retval stays -1 (:1243-1244)
    @test closed == [_X_IMP, _X_TT]
    reset()
    @test acc(secw(; check=nothing), 4) == 0                     # AccessCheck itself fails: `simple`, _waccess of the original mode
    @test log[end] == (:waccess, pf, 4) && closed == [_X_IMP, _X_TT]
    # GetFileSecurity fails: INVALID_FUNCTION -> simple (:1184-1185); any other code except INSUFFICIENT_BUFFER -> ENOENT, -1 (:1186-1189)
    reset()
    @test acc(secw(; gfs=[(false, 0)], err=1), 4) == 0
    @test log == [(:waccess, pf, 4)] && isempty(closed)
    reset()
    @test acc(secw(; gfs=[(false, 0)], err=5), 4) == -1
    @test st.errno == 2 && isempty(log)                            # `errno = ENOENT`; _waccess is not called
    # INSUFFICIENT_BUFFER: the descriptor is read again with the size that was asked for (:1196)
    reset()
    @test acc(secw(; gfs=[(false, 1000), (true, 0)], err=122), 4) == 0
    @test sizes == [512, 1000]
    @test log == [(:map, 0x80000000), (:check, _X_IMP, 0x80000001)]
    reset()
    @test acc(secw(; gfs=[(false, 1000), (false, 0)], err=122), 4) == 0   # the second read fails: simple
    @test sizes == [512, 1000] && log == [(:waccess, pf, 4)]
    # W_OK with the read-only bit set: -1 through `out`, errno from _waccess, no token is opened (:1201-1203)
    reset()
    @test acc(
        secw(;
            extra=_x_w(
                waccess=(p, m) -> (-1, 13),
                open_thread_token=() -> error("must not be called")
            )
        ),
        2
    ) == -1
    @test st.errno == 13 && isempty(closed) && isempty(log)
    # no thread token (ERROR_NO_TOKEN): the process token is used (:1209-1216)
    reset()
    @test acc(secw(; thread=C_NULL, err=1008), 4) == 0
    @test closed == [_X_IMP, _X_PT]
    reset()
    @test acc(secw(; thread=C_NULL, err=5), 4) == 0           # another error: simple
    @test log == [(:waccess, pf, 4)] && isempty(closed)
    reset()
    @test acc(secw(; thread=C_NULL, process=C_NULL, err=1008), 4) == 0   # no process token either: simple
    @test log == [(:waccess, pf, 4)] && isempty(closed)
    # DuplicateToken fails: simple, and the token that was opened is closed (:1218-1221)
    reset()
    @test acc(secw(; dup=C_NULL), 4) == 0
    @test log == [(:waccess, pf, 4)] && closed == [_X_TT]
    # F_OK never reaches the descriptor (:1155)
    reset()
    @test acc(
        secw(; extra=_x_w(get_file_security=(p, n) -> error("must not be called"))), 0
    ) == 0
    @test log == [(:waccess, pf, 0)]
end

@testset "uxnt.c:1281-1305 _xos_remove: _wremove, then a read-only file with the attribute cleared" begin
    # UNVERIFIED on the kernel: gate decides (FILE_ATTRIBUTE_READONLY 0x1, ARCHIVE 0x20, EACCES 13 are the SDK's and the CRT's)
    st = LK.XosState()
    log = Any[]
    function rw(; rm=(0, 0), attr=UInt32(0x21), del=true)
        return _x_w(
            get_full_path_name=_x_bs, wremove=p -> (push!(log, (:wremove, _x_s16(p))); rm),
            get_file_attributes=p -> (push!(log, :getattr); attr),
            set_file_attributes=(p, a) -> (push!(log, (:setattr, a)); true),
            delete_file=p -> (push!(log, :delete); del)
        )
    end
    rm1(w) = LK._xos_remove(st, w, _x_u8("C:/f"))
    @test rm1(rw()) == 0
    @test log == [(:wremove, "\\\\?\\C:\\f")]                      # removed at once: no attribute call (:1290)
    empty!(log)
    @test rm1(rw(; rm=(-1, 13))) == 0                            # EACCES and READONLY: cleared, DeleteFile (:1291-1299)
    @test log == [(:wremove, "\\\\?\\C:\\f"), :getattr, (:setattr, UInt32(0x20)), :delete]
    empty!(log)
    @test rm1(rw(; rm=(-1, 13), del=false)) == -1              # DeleteFile fails: the attributes are put back (:1300)
    @test log == [
        (:wremove, "\\\\?\\C:\\f"),
        :getattr,
        (:setattr, UInt32(0x20)),
        :delete,
        (:setattr, UInt32(0x21))
    ]
    empty!(log)
    @test rm1(rw(; rm=(-1, 2))) == -1                            # another errno: -1 at once
    @test log == [(:wremove, "\\\\?\\C:\\f")]
    empty!(log)
    @test rm1(rw(; rm=(-1, 13), attr=UInt32(0x20))) == -1      # not read-only: nothing to retry
    @test log == [(:wremove, "\\\\?\\C:\\f"), :getattr]
    empty!(log)
    # GetFileAttributes fails: INVALID_FILE_ATTRIBUTES has the READONLY bit, so the C goes on with 0xfffffffe (:1293-1296)
    @test rm1(rw(; rm=(-1, 13), attr=nothing)) == 0
    @test log[3] == (:setattr, 0xfffffffe)
    empty!(log)
    @test LK._xos_remove(st, _x_w(get_full_path_name=p -> nothing), _x_u8("C:/f")) == -1   # no conversion: -1, no call
end

@testset "uxnt.c:1307-1322 _xos_rename: both names converted, MoveFileEx, EPERM when it fails" begin
    # UNVERIFIED on the kernel: gate decides (EPERM 1 is the CRT's)
    st = LK.XosState()
    conv = String[]
    moves = Any[]
    function mv(ok)
        return _x_w(
            get_full_path_name=p ->
                (s=_x_s16(p); push!(conv, s); occursin("bad", s) ? nothing : _x_bs(p)),
            move_file_ex=(a, b) -> (push!(moves, (_x_s16(a), _x_s16(b))); ok)
        )
    end
    @test LK._xos_rename(st, mv(true), _x_u8("C:/a"), _x_u8("C:/b")) == 0
    @test moves == [("\\\\?\\C:\\a", "\\\\?\\C:\\b")]               # MoveFileEx(osold, osnew, MOVEFILE_REPLACE_EXISTING) (:1316)
    empty!(moves)
    @test LK._xos_rename(st, mv(false), _x_u8("C:/a"), _x_u8("C:/b")) == -1
    @test st.errno == 1                                            # `errno = EPERM` (:1319)
    empty!(conv)
    st.errno = 0
    @test LK._xos_rename(st, mv(true), _x_u8("C:/bad"), _x_u8("C:/b")) == -1
    @test conv == ["C:/bad"]                                       # `||`: the second name is not converted (:1312-1313)
    @test st.errno == 38
    empty!(conv)
    empty!(moves)
    @test LK._xos_rename(st, mv(true), _x_u8("C:/a"), _x_u8("C:/bad")) == -1
    @test length(conv) == 2 && isempty(moves)                      # no move when the second does not convert
end

@testset "uxnt.c:1324-1343 _xos_file_size: nFileSizeHigh<<32 + nFileSizeLow, ENOENT when the attributes cannot be read" begin
    # UNVERIFIED on the kernel: gate decides (ENOENT 2 is the CRT's)
    st = LK.XosState()
    sz(info) = LK._xos_file_size(
        st,
        _x_w(get_full_path_name=_x_bs, get_file_attributes_ex=p -> info),
        _x_u8("C:/f")
    )
    @test sz((UInt32(0), UInt32(5))) == (0, UInt64(5))
    @test sz((UInt32(1), UInt32(5))) == (0, UInt64(4294967301))    # high word shifted by sizeof(nFileSizeHigh)*8 = 32 (:1335)
    @test sz((UInt32(0xffffffff), UInt32(0xffffffff))) == (0, typemax(UInt64))
    @test sz((UInt32(0), UInt32(0))) == (0, UInt64(0))             # an empty file is success
    st.errno = 0
    @test sz(nothing) == (-1, UInt64(0))
    @test st.errno == 2                                            # `errno = ENOENT` (:1341)
    st.errno = 0
    @test LK._xos_file_size(st, _x_w(get_full_path_name=p -> nothing), _x_u8("C:/f")) ==
        (-1, UInt64(0))
    @test st.errno == 38                                           # the conversion's errno, not ENOENT
end

@testset "uxnt.c:1345-1400 _xos_get_file_time: FILETIME ticks to Unix seconds, one handle per call, the error from GetLastError" begin
    # UNVERIFIED on the kernel: gate decides (the FILETIME epoch is the SDK's; Win32 2 and 5 map as in set_posix_error)
    st = LK.XosState()
    asked = Symbol[]
    closed = Any[]
    # a different time per field: a swapped CREATE/ACCESS/MODIFIED mapping shows
    tbl = Dict(:create => (UInt32(27111902), UInt32(3577643008)),        # Unix 0
        :access => (UInt32(29316075), UInt32(627916800)),                # Unix 946684800
        :modified => (UInt32(31070023), UInt32(3329032192)))             # Unix 1700000000
    function tw(; h=:hnd, ft=(hh, which) -> (push!(asked, which); tbl[which]), err=0)
        return _x_w(
            get_full_path_name=_x_bs, create_file_for_time=p -> h, get_file_time=ft,
            close_handle=hh -> (push!(closed, hh); true), get_last_error=() -> err
        )
    end
    gt(w, which) = LK._xos_get_file_time(st, w, _x_u8("C:/f"), which)
    r = gt(tw(), LK.XOS_TIME_CREATE)
    @test r[1] == 0 && isapprox(r[2], 0.0; atol=1.0e-3)          # (high*2^32 + low) * 100 ns - 11644473600 s (:1384-1388)
    r = gt(tw(), LK.XOS_TIME_ACCESS)
    @test r[1] == 0 && isapprox(r[2], 946684800.0; atol=1.0e-3)
    r = gt(tw(), LK.XOS_TIME_MODIFIED)
    @test r[1] == 0 && isapprox(r[2], 1.7e9; atol=1.0e-3)
    @test asked == [:create, :access, :modified]                   # 1, 2, 3 select the three FILETIMEs (:1368-1376)
    @test closed == [:hnd, :hnd, :hnd]                             # CloseHandle after every GetFileTime (:1380)
    @test LK.XOS_TIME_CREATE == 1 && LK.XOS_TIME_ACCESS == 2 && LK.XOS_TIME_MODIFIED == 3   # uxnt.h:138-140
    # a time before 1970 is negative: one day before the Unix epoch
    r = gt(tw(; ft=(hh, which) -> (UInt32(27111701), UInt32(3577643008))), 1)    # 201 high words (about 86333 s) earlier
    @test r[1] == 0 && isapprox(r[2], -201 * 429.4967296; atol=1.0e-3)
    # CreateFileW fails (INVALID_HANDLE_VALUE): the Win32 error becomes errno, -1 (:1396-1398)
    empty!(closed)
    st.errno = 0
    @test gt(tw(; h=nothing, err=2), 1) == (-1, 0.0)
    @test st.errno == 2 && isempty(closed)
    @test gt(tw(; h=nothing, err=5), 1) == (-1, 0.0)
    @test st.errno == 13
    # GetFileTime fails: the handle is still closed, then the same error exit
    @test gt(tw(; ft=(hh, which) -> nothing, err=32), 2) == (-1, 0.0)
    @test closed == [:hnd] && st.errno == 11
    # the name does not convert: `return false`, that is 0 (the pin's answer, :1354-1355), the time untouched
    wbad = _x_w(
        get_full_path_name=p -> nothing,
        create_file_for_time=p -> error("must not be called")
    )
    @test gt(wbad, 1) == (0, 0.0)
    # `assert(0)` of another selector is an ArgumentError here
    @test_throws ArgumentError gt(tw(), 0)
    @test_throws ArgumentError gt(tw(), 4)
end

@testset "uxnt.c:1446-1525 opendir, closedir, readdir (as xos_opendir, xos_closedir, xos_readdir): the pattern dir\\*, an unlistable directory, the first entry from FindFirstFile" begin
    # UNVERIFIED on the kernel: gate decides (ENAMETOOLONG 38 and EACCES 13 are the MSVC CRT's)
    st = LK.XosState()
    pats = String[]
    wlog = Any[]
    closed = Any[]
    first_rc = Ref{Any}((_X_H1, _x_u16(".")))
    access_rc = Ref((0, 0))
    w = _x_w(
        get_full_path_name=_x_bs,
        find_first_file_ex=p -> (push!(pats, _x_s16(p)); first_rc[]),
        waccess=(p, m) -> (push!(wlog, (_x_s16(p), m)); access_rc[]),
        find_close=h -> (push!(closed, h); true)
    )
    od(name) = LK.xos_opendir(st, w, _x_u8(name))
    dp = od("C:/d")
    @test dp isa LK.XosDir && dp.handle == _X_H1 && dp.first && dp.data == _x_u16(".")
    @test pats == ["\\\\?\\C:\\d\\*"]                              # the pattern is `dir\*` of the converted name
    empty!(pats)
    dp = od("C:/d/")
    @test pats == ["\\\\?\\C:\\d\\*"]                              # a trailing backslash is not doubled (`buf[len-1] == '\\'`)
    empty!(pats)
    # FindFirstFileExW fails: a readable directory (empty, or one that cannot be listed) is still a stream (waccess R_OK, no `\*`)
    first_rc[] = nothing
    dp = od("C:/d")
    @test dp isa LK.XosDir && dp.handle == LK.XOS_INVALID_HANDLE_VALUE && dp.first
    @test wlog == [("\\\\?\\C:\\d", 4)]
    empty!(wlog)
    dp = od("C:/d/")
    @test dp isa LK.XosDir && wlog == [("\\\\?\\C:\\d", 4)]        # `buf[len] = 0` cuts the pattern and the trailing backslash
    empty!(wlog)
    # ... an unreadable or missing one is NULL, with the errno of the access call (:1480-1486)
    access_rc[] = (-1, 13)
    @test od("C:/d") === nothing
    @test LK._xos_errno(st) == 13
    @test isempty(closed)                                          # `closedir(dp)` of a stream without a find handle: no FindClose
    access_rc[] = (0, 0)
    # the name that does not fit PATH_MAX-2 units: ENAMETOOLONG and NULL (:1463-1467); 4 + 32761 + 1 = 32766 is the last that fits
    first_rc[] = (_X_H1, UInt16[])
    st.errno = 0
    @test od("C:/" * "a"^32758) isa LK.XosDir
    @test od("C:/" * "a"^32759) === nothing
    @test LK._xos_errno(st) == 38
    st.errno = 0
    @test od("a"^LK.XOS_PATH_MAX) === nothing && LK._xos_errno(st) == 38      # does not even convert
    # xos_readdir: the first call answers the entry FindFirstFile left, then FindNextFile (:1508-1525)
    first_rc[] = (_X_H1, _x_u16("."))
    names = Any[_x_u16("a.txt"), _x_u16("é€"), _x_u16("a"^1024), _x_u16("b"^1025)]
    k = Ref(0)
    handles = Any[]
    wr = merge(
        w,
        _x_w(
            find_next_file=h ->
                (push!(handles, h); k[] += 1; k[] <= length(names) ? names[k[]] : nothing)
        )
    )
    dp = LK.xos_opendir(st, wr, _x_u8("C:/d"))
    @test LK.xos_readdir(st, wr, dp) === dp
    @test _x_s8(dp.d_name) == "." && isempty(handles) && !dp.first    # FindNextFile is not called for the first entry
    @test LK.xos_readdir(st, wr, dp) === dp
    @test _x_s8(dp.d_name) == "a.txt" && handles == [_X_H1]
    @test LK.xos_readdir(st, wr, dp) === dp
    @test _x_s8(dp.d_name) == "é€"                                 # the name is UTF-8 in d_name
    @test LK.xos_readdir(st, wr, dp) === dp
    @test _x_s8(dp.d_name) == "a"^1024                              # DIRENT_MAX+1 = 1025 bytes with the 0: 1024 fit
    @test LK.xos_readdir(st, wr, dp) === dp
    @test _x_s8(dp.d_name) == "a"^1024                             # 1025 do not: d_name keeps the last name (the pin leaves it half written)
    st.errno = 0
    @test LK.xos_readdir(st, wr, dp) === nothing                   # FindNextFile fails: NULL
    # a stream without a find handle: NULL at the first call, and the stream is no longer first
    dp0 = LK.XosDir()
    @test dp0.first && dp0.handle == LK.XOS_INVALID_HANDLE_VALUE
    @test LK.xos_readdir(st, wr, dp0) === nothing
    @test !dp0.first
    # closedir: -1 for NULL, FindClose only for a real handle (:1493-1503)
    @test LK.xos_closedir(w, nothing) == -1
    empty!(closed)
    @test LK.xos_closedir(w, dp0) == 0 && isempty(closed)
    dp1 = LK.XosDir()
    dp1.handle = _X_H9
    @test LK.xos_closedir(w, dp1) == 0 && closed == [_X_H9]
end

@testset "uxnt.c:1532-1566 _xos_chdir, _xos_mkdir, _xos_rmdir: no \\\\?\\ prefix to SetCurrentDirectoryW, the CRT's errno for the other two" begin
    # UNVERIFIED on the kernel: gate decides (ENOENT 2 and EEXIST 17 are the MSVC CRT's)
    st = LK.XosState()
    set = String[]
    ok = Ref(true)
    log = Any[]
    w = _x_w(
        get_full_path_name=_x_bs, set_current_directory=p -> (push!(set, _x_s16(p)); ok[]),
        wmkdir=p -> (push!(log, (:wmkdir, _x_s16(p))); (-1, 17)),
        wrmdir=p -> (push!(log, (:wrmdir, _x_s16(p))); (0, 0))
    )
    @test LK._xos_chdir(st, w, _x_u8("C:/x")) == 0
    @test set == ["C:\\x"]                                         # buf + _xos_win_prefix_length(buf): the 4 units of `\\?\` skipped (:1538)
    empty!(set)
    @test LK._xos_chdir(st, w, _x_u8("NUL")) == 0
    @test set == ["NUL"]                                           # a reserved name has no prefix
    empty!(set)
    # the pin's order of tests in _xos_win_prefix_length (`\\?\` before `\\?\UNC`, :304-311) leaves "UNC\..." for a UNC name
    @test LK._xos_chdir(st, w, _x_u8("//host/share/x")) == 0
    @test set == ["UNC\\host\\share\\x"]
    empty!(set)
    ok[] = false
    st.errno = 0
    @test LK._xos_chdir(st, w, _x_u8("C:/x")) == -1
    @test LK._xos_errno(st) == 2                                   # `errno = ENOENT` (:1541)
    empty!(set)
    wbad = merge(w, _x_w(get_full_path_name=p -> nothing))
    @test LK._xos_chdir(st, wbad, _x_u8("C:/x")) == -1 && isempty(set)
    # mkdir: the mode is not used; the CRT's answer and errno (:1547-1555); rmdir the same (:1558-1566)
    @test LK._xos_mkdir(st, w, _x_u8("C:/x"), Int(0o777)) == -1    # `int mode` (uxnt.c:1547)
    @test LK._xos_errno(st) == 17
    @test LK._xos_mkdir(st, w, _x_u8("C:/y"), 0) == -1
    @test LK._xos_rmdir(st, w, _x_u8("C:/x")) == 0
    @test log ==
        [(:wmkdir, "\\\\?\\C:\\x"), (:wmkdir, "\\\\?\\C:\\y"), (:wrmdir, "\\\\?\\C:\\x")]
    empty!(log)
    @test LK._xos_mkdir(st, wbad, _x_u8("C:/x"), 0) == -1 &&
        LK._xos_rmdir(st, wbad, _x_u8("C:/x")) == -1
    @test isempty(log)                                             # a name that does not convert: -1 before the CRT call
end

@testset "uxnt.c:1568-1580 _xos_getcwd: _wgetcwd, the on-disk case of every component, then the canonical UTF-8 form" begin
    # UNVERIFIED on the kernel: gate decides
    tbl = Dict{String, String}(
        "c:\\windows" => "Windows", "c:\\windows\\system32" => "System32"
    )
    ff(p) = (
        v=get(tbl, replace(lowercase(_x_s16(p)), '/' => '\\'), nothing);
        v === nothing ? nothing : _x_u16(v)
    )
    st = LK.XosState()
    cwd = Ref{Any}(_x_u16("c:\\windows\\system32"))
    w = _x_w(find_first_file=ff, wgetcwd=() -> cwd[])
    @test _x_s8(LK._xos_getcwd(st, w, 100)) == "C:/Windows/System32"     # case from the disk, drive upper case, `\` made `/`
    cwd[] = _x_u16("c:\\Windows")
    @test _x_s8(LK._xos_getcwd(st, w, 100)) == "C:/Windows"
    @test LK._xos_getcwd(st, w, 5) === nothing                     # the canonical form does not fit `len`
    cwd[] = nothing
    @test LK._xos_getcwd(st, w, 100) === nothing                   # _wgetcwd fails: NULL
end

@testset "uxnt.c:1586-1620 _xos_getenv: the value as UTF-8, its length in bytes also when it does not fit, -1 when unset or empty" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.XosState()
    asked = Any[]
    vals = Dict{String, Vector{UInt16}}(
        "HOME" => _x_u16("C:\\Users\\é"), "EMPTY" => UInt16[], "ZERO" => _x_u16("ab\x00cd"),
        "LONG" => _x_u16("abcdef"), "WIDE" => _x_u16("ééé")
    )
    w = _x_w(
        get_environment_variable=nm ->
            (push!(asked, _x_s16(nm)); get(vals, _x_s16(nm), nothing))
    )
    ge(name, len=100) = LK._xos_getenv(st, w, _x_u8(name), len)
    rc, buf = ge("HOME")
    @test rc == 11 && buf == _x_u8("C:\\Users\\é")                  # strlen of the UTF-8 text: 9 characters, one of two bytes
    @test asked == ["HOME"]                                        # the name was converted to UTF-16 first
    @test ge("UNSET") == (-1, UInt8[])                             # size 0: -1 (the (size_t)-1 of :1618)
    @test ge("EMPTY") == (-1, UInt8[])                             # an empty value reads as size 0 as well
    rc, buf = ge("ZERO")
    @test rc == 2 && buf == _x_u8("ab")                            # `size = wcslen(valp)`: the value stops at its first 0 (:1604)
    # buflen: 6 bytes and the 0 need 7; a smaller one answers the length that is needed, without the text (:1606-1609)
    @test ge("LONG", 7) == (6, _x_u8("abcdef"))
    @test ge("LONG", 6) == (6, UInt8[])
    @test ge("LONG", 1) == (6, UInt8[])
    @test ge("WIDE", 4) == (6, UInt8[])                            # wcutf8len counts bytes, not characters
    @test ge("WIDE", 7) == (6, _x_u8("ééé"))
    # a name that does not convert: -1 without asking the environment (:1594-1595)
    empty!(asked)
    @test ge("a"^LK.XOS_PATH_MAX) == (-1, UInt8[])
    @test isempty(asked)
end

@testset "uxnt.c:1623-1654 _xos_setenv and :1656-1667 _xos_unsetenv: overwrite, a value longer than PATH_MAX, ERROR_ENVVAR_NOT_FOUND is success" begin
    # UNVERIFIED on the kernel: gate decides (ERROR_ENVVAR_NOT_FOUND 203 and ERROR_ACCESS_DENIED 5 are winerror.h's)
    st = LK.XosState()
    env = Dict{String, Vector{UInt16}}("OLD" => _x_u16("1"), "EMPTYOLD" => UInt16[])
    sets = Any[]
    setrc = Ref(true)
    w = _x_w(
        get_environment_variable=nm -> get(env, _x_s16(nm), nothing),
        set_environment_variable=(nm, v) ->
            (push!(sets, (_x_s16(nm), v === nothing ? nothing : copy(v))); setrc[])
    )
    se(name, val, ow) = LK._xos_setenv(st, w, _x_u8(name), _x_u8(val), ow)
    @test se("NEW", "é€", 1) == 0
    @test sets == [("NEW", _x_u16("é€"))]                          # both converted to UTF-16 (:1631-1638)
    empty!(sets)
    @test se("OLD", "2", 1) == 0 && sets == [("OLD", _x_u16("2"))]   # overwrite: set whatever is there
    empty!(sets)
    @test se("OLD", "2", 0) == 0 && isempty(sets)                  # not overwrite and defined: 0 without a call (:1633)
    @test se("EMPTYOLD", "2", 0) == 0 && isempty(sets)             # an empty value is defined too: GetEnvironmentVariable(NULL, 0) is 1
    @test se("NEW", "x", 0) == 0 && length(sets) == 1              # not overwrite and unset: set
    empty!(sets)
    setrc[] = false
    @test se("NEW", "x", 1) == -1                                  # SetEnvironmentVariable fails: -1 (:1651)
    setrc[] = true
    empty!(sets)
    # a value of PATH_MAX units or more: the first conversion fails, a buffer of the exact size is used (:1636-1644)
    big = "a"^40000
    @test se("BIG", big, 1) == 0
    @test length(sets) == 1 && sets[1][1] == "BIG" && sets[1][2] == _x_u16(big)
    empty!(sets)
    # a name that does not convert: -1, no call (:1630-1631)
    @test se("a"^LK.XOS_PATH_MAX, "x", 1) == -1 && isempty(sets)
    # _xos_unsetenv: SetEnvironmentVariable(nm, NULL)
    ue(name) = LK._xos_unsetenv(st, w, _x_u8(name))
    @test ue("OLD") == 0 && sets == [("OLD", nothing)]
    empty!(sets)
    setrc[] = false
    errs = Ref(203)
    wu = merge(w, _x_w(get_last_error=() -> errs[]))
    @test LK._xos_unsetenv(st, wu, _x_u8("GONE")) == 0             # it fails with ENVVAR_NOT_FOUND: the variable was not there, success (:1663-1664)
    errs[] = 5
    @test LK._xos_unsetenv(st, wu, _x_u8("GONE")) == -1            # any other error: -1
    setrc[] = true
    wt = merge(w, _x_w(get_last_error=() -> error("must not be called")))
    @test LK._xos_unsetenv(st, wt, _x_u8("OLD")) == 0              # success does not read the last error (`||`)
    empty!(sets)
    @test ue("a"^LK.XOS_PATH_MAX) == -1 && isempty(sets)
end

@testset "ssl_applink.c:55-75 OPENSSL_Applink: looked up once, a failed lookup reported once, the found function chained" begin
    # UNVERIFIED on the kernel: gate decides (the C is compiled only under _MSC_VER)
    st = LK.ApplinkState()
    @test !st.applink_done && st.f == C_NULL
    mods = Any[]
    procs = Any[]
    msgs = String[]
    modh = Ref{Any}(:ssl)
    entry = Ptr{Cvoid}(UInt(0x51))                                  # the address GetProcAddress answers
    fn = Ref(entry)
    call = f -> (@assert(f == entry); [:applink_table])
    gmh = n -> (push!(mods, n); modh[])
    gpa = (m, n) -> (push!(procs, (m, n)); fn[])
    dbg = s -> push!(msgs, s)
    @test LK.OPENSSL_Applink(st, gmh, gpa, call, dbg) == [:applink_table]   # `return f()` (:70-71)
    @test mods == ["ssl4pl"] && procs == [(:ssl, "OPENSSL_Applink")] && isempty(msgs)
    @test st.applink_done
    @test LK.OPENSSL_Applink(st, gmh, gpa, call, dbg) == [:applink_table]
    @test length(mods) == 1 && length(procs) == 1                  # `applink_done`: no second lookup (:62)
    # the module is not loaded: one report, NULL, and the failure is remembered
    st = LK.ApplinkState()
    empty!(mods)
    empty!(procs)
    modh[] = nothing
    @test LK.OPENSSL_Applink(st, gmh, gpa, call, dbg) === nothing
    @test msgs == ["Could not find OPENSSL_Applink() in ssl4pl.dll\n"]
    @test isempty(procs)                                           # GetProcAddress needs the module (`if ( mod )`)
    @test LK.OPENSSL_Applink(st, gmh, gpa, call, dbg) === nothing
    @test length(msgs) == 1 && length(mods) == 1
    # the module is there but has no OPENSSL_Applink: the same report
    st = LK.ApplinkState()
    empty!(msgs)
    modh[] = :ssl
    fn[] = C_NULL
    @test LK.OPENSSL_Applink(st, gmh, gpa, call, dbg) === nothing
    @test msgs == ["Could not find OPENSSL_Applink() in ssl4pl.dll\n"]
end

# Rows added for the mutants of tools/mutants/PLAT5.py that survived the rows above (S13KILL1); the expected values are the C at the
# pin as the port reads it, by hand. The id before each block is the mutant it kills.
@testset "uxnt.c/utf8.c: errno of the CRT, the units and sizes at their bounds" begin
    st = LK.XosState()
    w = _x_w(get_full_path_name=_x_bs, waccess=(p, m) -> (-1, 13), wrmdir=p -> (-1, 41))
    # PLAT5-accessdir-no-errno, PLAT5-rmdir-no-errno: `_waccess`/`_wrmdir` set errno; the mutants answer the code and leave it 0
    @test LK._xos_access_dir(st, w, _x_u8("C:/d"), 6) == -1
    @test st.errno == 13
    @test LK._xos_rmdir(st, w, _x_u8("C:/d")) == -1
    @test st.errno == 41
    # PLAT5-cstrbytes-cut: `strlen` does not count the 0 (the mutant keeps it)
    @test LK._xos_cstrbytes(UInt8[0x61, 0x00, 0x62]) == UInt8[0x61]
    # PLAT5-wcsicmp-sign: `_wcsicmp` is negative when the first string is the lesser one
    @test LK._xos_wcsicmp(_x_u16("a"), _x_u16("B")) == -1
    @test LK._xos_wcsicmp(_x_u16("B"), _x_u16("a")) == 1
    # PLAT5-utf8get-cont-mask: utf8.c's CONT is `(c&0xc0) == 0x80`: a second lead byte is no continuation, so the first byte is its
    # own value and the decoder moves ONE byte; the mutant takes both bytes (3, 0xc3)
    @test LK._xos_utf8_get_char(UInt8[0xc3, 0xc3], 1) == (2, 0xc3)
    # PLAT5-wchar-put-bound, PLAT5-utf8towcs-pair, PLAT5-wcslen-pair: U+FFFF is ONE unit (`chr <= 0xffff`)
    ffff = UInt8[0xef, 0xbf, 0xbf]
    @test LK._xos_utf8towcs(st, ffff, 10) == UInt16[0xffff]
    @test LK._xos_utf8towcs(st, ffff, 2) == UInt16[0xffff]          # 1 unit and the 0 fit in 2
    @test LK.utf8_wcslen(ffff, 3) == 1
    # PLAT5-osfilename-relative-unc: a full name with ONE leading backslash is no UNC name: it gets `\\?\` as a whole
    w1 = _x_w(get_full_path_name=p -> _x_u16("\\x"))
    @test LK._xos_os_filenameW(st, w1, _x_u8("x"), 100) == _x_u16("\\\\?\\\\x")
    # PLAT5-canonical-len-ignored: `_xos_canonical_filename` passes ITS `len` on: 10 units do not fit 10 (6 are kept free)
    st.errno = 0
    @test LK._xos_canonical_filename(st, _x_u8("abcdefghij"), 10) === nothing
    @test st.errno == 38
end

@testset "uxnt.c: the case walk and its cache at their bounds" begin
    tbl = Dict{String, String}(
        "c:\\windows" => "Windows",
        "c:\\windows\\notepad.exe" => "NOTEPAD.EXE",
        "\\x" => "X"
    )
    seen = String[]
    ff(p) = (
        push!(seen, _x_s16(p));
        v=get(tbl, replace(lowercase(_x_s16(p)), '/' => '\\'), nothing);
        v === nothing ? nothing : _x_u16(v)
    )
    w = _x_w(find_first_file=ff)
    st = LK.XosState()
    # PLAT5-walk-limit: walk_components' `e = len-1`: 10 units do not fit 10, also for a component that is not found (a found one
    # is refused by resolve_component too, so only a missing one tells the two limits apart)
    @test LK.walk_components(st, w, _x_u16("c:\\abcdefg"), 10) == (nothing, true)
    @test st.errno == 38
    # PLAT5-longname-dirlen: a directory of one unit (`base - file > 1` fails) is walked, not resolved through the cache
    st = LK.XosState()
    @test LK._xos_long_file_nameW(st, w, _x_u16("\\x"), 100) == _x_u16("\\X")
    @test all(isnothing, st.dircache_key)
    # PLAT5-longname-room: `clen + 1 + blen >= len` (10 + 1 + 6 = 17) with a base that is not found, which resolve_component keeps
    st = LK.XosState()
    @test LK._xos_long_file_nameW(st, w, _x_u16("c:\\windows\\nofile"), 17) === nothing
    @test st.errno == 38
    # PLAT5-casecanon-slash: '/' is made '\' before the walk, so FindFirstFile never sees a '/'
    st = LK.XosState()
    empty!(seen)
    @test LK._xos_case_canonical_filename(st, w, _x_u8("c:/windows/notepad.exe"), 100) !==
        nothing
    @test !isempty(seen) && !any(contains('/'), seen)
    # PLAT5-casecanon-len, PLAT5-longname-len: the caller's `len` reaches the last conversion
    st = LK.XosState()
    @test LK._xos_case_canonical_filename(st, w, _x_u8("c:/windows/notepad.exe"), 10) ===
        nothing
    @test st.errno == 38
    st.errno = 0
    @test LK._xos_long_file_name(st, w, _x_u8("c:\\windows\\notepad.exe"), 22) === nothing
    @test st.errno == 38
    # PLAT5-resolvedir-stale-del: a cached directory that FindFirstFile no longer finds is deleted from the cache; the walk that
    # follows is incomplete and caches nothing, so no entry is left
    st = LK.XosState()
    @test LK.resolve_dir(st, w, _x_u16("c:\\windows"), 100) == _x_u16("c:\\Windows")
    @test !all(isnothing, st.dircache_key)
    delete!(tbl, "c:\\windows")
    @test LK.resolve_dir(st, w, _x_u16("c:\\windows"), 100) == _x_u16("c:\\windows")
    @test all(isnothing, st.dircache_key)
end
