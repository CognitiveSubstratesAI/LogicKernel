# ORIGINAL: the parts of the Windows files that call no Windows, run on every host: src/os/windows/pl-os-win.jl (pl-os.c, the O_XOS and
# O_HASDRIVES branches), pl-stream-win.jl (pl-stream.c's Windows names), uxnt-win.jl and win32_nt.jl (the C structs) and src/pl-nt-win.jl.
# test/core_lang/test_s13winfiles_wb.jl — no term type, so the file runs once. swipl on Linux has none of these functions and cannot be
# asked: the expected values are the C's at the pin 18168e629eab, hand-written, and each testset names the function it follows. The offsets
# and sizes of the C structs are those of the 64-bit Windows headers. What Windows itself would answer is a stand-in, or a control
# function of the test. Mutation-tested by tools/mutants/S13WINFILES.py.
using Test, LogicKernel
const LK = LogicKernel

_wf_u8(s::String) = Vector{UInt8}(codeunits(s))
_wf_u16(s::String) = transcode(UInt16, s)

@testset "pl-os.c IsAbsolutePath, isDriveRelativePath, GetCurrentDriveLetter with O_HASDRIVES" begin
    absolute = [
        "/d:/x", "/d:", "d:", "D:x", "d:/x", "//host/share", "\\\\host\\share", "http://a/b"
    ]
    relative = ["", "x", "/", "/x", "/d:x", "/1:/x", "1:/x", "\\x", "/\\x", "\\/x", "x/d:"]
    @test LK.IsAbsolutePath_drives.(absolute) == fill(true, length(absolute))
    @test LK.IsAbsolutePath_drives.(relative) == fill(false, length(relative))
    # __MINGW32__: /c/ is c:
    @test [
        LK.IsAbsolutePath_drives(p; mingw=true) for p in ("/c/x", "/c", "/cx", "/1/x")
    ] ==
        [true, true, false, false]
    @test !LK.IsAbsolutePath_drives("/c/x")
    # '/...' or '\...' that is not absolute
    @test LK.isDriveRelativePath_drives.(["/x", "\\x", "/", "/\\x"]) == fill(true, 4)
    @test LK.isDriveRelativePath_drives.(["x", "", "//host/share", "/d:/x", "d:/x"]) ==
        fill(false, 5)
    # _getdrive() + 'a' - 1: drive 1 is a:
    @test LK.GetCurrentDriveLetter(() -> 1) === 'a' &&
        LK.GetCurrentDriveLetter(() -> 3) === 'c'
end

@testset "pl-os.c PrologPath and TemporaryFile with O_XOS" begin
    xs = LK.XosState()
    @test LK.PrologPath_xos(xs, "c:\\Tmp\\é") == "C:/Tmp/é"        # _xos_canonical_filename: the drive upper case, / for \
    full = p -> p                                                # GetFullPathNameW of an absolute name
    seen = Tuple{String, String}[]
    named(answer) =
        (get_full_path_name=full,
            wtempnam=(d, i) ->
                (push!(seen, (transcode(String, d), transcode(String, i))); answer))
    tmp(w, id, ext) = LK.TemporaryFile_xos_name(xs, w, "c:\\tmp", id, ext, 7)
    # the name of _wtempnam(), which gets the directory without the \\?\ prefix, in Prolog's form
    @test tmp(named(_wf_u16("c:\\tmp\\id2")), "id", "") == "C:/tmp/id2"
    @test tmp(named(_wf_u16("c:\\tmp\\id2")), "id", "txt") == "C:/tmp/id2.txt"     # _wtempnam() has no extension (pl-os.c, 11.1.0)
    @test seen == [("c:\\tmp", "id"), ("c:\\tmp", "id")]
    # _wtempnam() gives none: "%s/swipl_%s%s%d%s%s", the separators only beside a text
    @test tmp(named(nothing), "id", "txt") == "c:\\tmp/swipl_id_7.txt"
    @test tmp(named(nothing), "", "") == "c:\\tmp/swipl_7"
    @test length(seen) == 4
end

"A stream whose control function answers `value` for the action `op` and -1 for every other one; `seen` keeps the actions."
struct _WFControl <: LK.AbstractSfilter
    op::Int
    value::Any
    seen::Vector{Int}
end
function LK.Sfilter_control(f::_WFControl, op::Int, @nospecialize(arg))::Int
    push!(f.seen, op)
    op == f.op || return -1
    f.value === nothing || (arg[] = f.value)
    return 0
end
_wf_stream(f::_WFControl) = LK.Snew(f, LK.SIO_INPUT, LK.Sfilterfunctions)

@testset "pl-stream.c Swinhandle, Swinsock, the pseudo console, isatty" begin
    h = Ptr{Cvoid}(UInt(0x1234))
    never = fd -> error("_get_osfhandle must not be called")
    # the numbers of SWI-Stream.h
    @test (
        LK.SIO_GETWINSOCK,
        LK.SIO_GETWINHANDLE,
        LK.SIO_GETWINPSEUDOCONSOLE,
        LK.SIO_RELWINPSEUDOCONSOLE
    ) ==
        (6, 9, 10, 11)
    @test LK.Swinhandle(never, _wf_stream(_WFControl(9, h, Int[]))) == h
    @test LK.Swinhandle(never, _wf_stream(_WFControl(0, nothing, Int[]))) == C_NULL      # no control answer, no file number
    @test LK.Swinsock(_wf_stream(_WFControl(6, UInt(77), Int[]))) == 77
    @test LK.Swinsock(_wf_stream(_WFControl(0, nothing, Int[]))) == typemax(UInt)        # INVALID_SOCKET
    @test LK.Swinpseudoconsole(_wf_stream(_WFControl(10, h, Int[]))) == h
    @test LK.Swinpseudoconsole(_wf_stream(_WFControl(0, nothing, Int[]))) == C_NULL
    @test LK.Swinpseudoconsole(nothing) == C_NULL
    rel = _WFControl(11, nothing, Int[])
    s = _wf_stream(rel)
    empty!(rel.seen)
    @test LK.Swinrelease_pseudoconsole(s) === nothing && rel.seen == [11]
    @test LK.Swinrelease_pseudoconsole(nothing) === nothing && rel.seen == [11]
    # a file stream answers no Windows action: the handle is that of its file number
    mktemp() do path, io
        f, err = LK.Sopen_file(path, "r")
        @test f !== nothing && err == 0
        asked = Int[]
        @test LK.Swinhandle(fd -> (push!(asked, fd); h), f) == h
        @test asked == [LK.Sfileno(f)] && asked[1] >= 0
        @test LK.Swinsock(f) == typemax(UInt)
        LK.Sclose(f)
    end
    # GetConsoleMode() fails on a handle that is no console
    @test LK.win_isatty(
        fd -> Ptr{Cvoid}(UInt(fd)), p -> p == Ptr{Cvoid}(UInt(1)) ? 3 : nothing, 1
    )
    @test !LK.win_isatty(
        fd -> Ptr{Cvoid}(UInt(fd)), p -> p == Ptr{Cvoid}(UInt(1)) ? 3 : nothing, 2
    )
end

@testset "the C structs of uxnt.c and pl-nt.c as bytes" begin
    # WIN32_FIND_DATAW: cFileName at 44, up to its NUL
    data = zeros(UInt8, 592)
    data[45:50] .= [0x61, 0x00, 0xe9, 0x00, 0x62, 0x00]
    data[53:54] .= [0x7a, 0x00]                                  # after the NUL
    @test LK.XOS_SIZEOF_FIND_DATA == 592
    @test LK._xos_find_data_name(data) == UInt16[0x61, 0xe9, 0x62]
    info = collect(UInt32, 1:13)
    @test LK._xos_file_identity(info) == (8, 12, 13)             # BY_HANDLE_FILE_INFORMATION: volume, index high, index low
    @test LK._xos_attribute_size(info[1:9]) == (8, 9)            # WIN32_FILE_ATTRIBUTE_DATA: size high, size low
    if Sys.WORD_SIZE == 64
        @test (LK.WIN32_SIZEOF_STARTUPINFOW, LK.WIN32_SIZEOF_STARTUPINFOEXW) == (104, 112)
        @test sizeof.((LK.WIN32_PROCESS_INFORMATION, LK.WIN32_MSG, LK.WIN32_SYSTEM_INFO)) ==
            (24, 48, 48)
    end
    si = LK.StartupInfoW()
    si.cb, si.dwFlags, si.wShowWindow = 112, 0x00000101, 5
    si.hStdInput, si.hStdOutput, si.hStdError, si.lpAttributeList = Ptr{Cvoid}.(
        UInt.((1, 2, 3, 4))
    )
    c = LK._win32_startupinfo(si)
    @test (c.cb, c.dwFlags, c.wShowWindow) == (112, 0x101, 5)
    @test (c.hStdInput, c.hStdOutput, c.hStdError, c.lpAttributeList) ==
        Ptr{Cvoid}.(UInt.((1, 2, 3, 4)))
    @test (
        c.lpReserved,
        c.lpDesktop,
        c.lpTitle,
        c.dwX,
        c.dwFillAttribute,
        c.cbReserved2,
        c.lpReserved2
    ) ==
        (C_NULL, C_NULL, C_NULL, 0, 0, 0, C_NULL)                # memset(&startup, 0, sizeof(startup))
    @test LK._win32_dword(UInt8[0x78, 0x56, 0x34, 0x12, 0xff]) === 0x12345678
    @test LK._win32_dword(UInt8[0x78]) === 0x00000078
    @test LK._win32_units(UInt8[0x61, 0x00, 0xac, 0x20, 0x62], 5) == UInt16[0x61, 0x20ac]
    @test LK._win32_latin1(UInt8[0x61, 0xe9]) == "aé"
end

@testset "pl-nt.c reg_open_key's roots and win_registry_get_value's data" begin
    # (HKEY)(ULONG_PTR)((LONG)0x80000000) and the three after it
    root(n) = Ptr{Cvoid}(reinterpret(UInt, Int(reinterpret(Int32, UInt32(n)))))
    @test LK._nt_hkey.([
        :HKEY_CLASSES_ROOT, :HKEY_CURRENT_USER, :HKEY_LOCAL_MACHINE, :HKEY_USERS
    ]) ==
        root.([0x80000000, 0x80000001, 0x80000002, 0x80000003])
    @test LK._nt_hkey(Ptr{Cvoid}(UInt(42))) == Ptr{Cvoid}(UInt(42))
    @test_throws ArgumentError LK._nt_hkey(:HKEY_NONE)
    @test LK._nt_reg_value(4, UInt8[0x01, 0x02, 0x00, 0x00], 4) === 0x0201 % Int          # REG_DWORD
    @test LK._nt_reg_value(1, UInt8[0x61, 0x00, 0x62, 0x00], 4) == UInt16[0x61, 0x62]     # REG_SZ
    Sys.iswindows() || @test LK._WINDOWS_FOREIGNS === ()
end
