# ORIGINAL: S13PLAT8, white-box rows for the arms of pl-os.c, pl-osnum.jl and the library names that any system can call. Each
# expected value is worked out from the C or the source named beside it; swipl on Linux has no answer for them.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

@testset "canonicaliseFileName with drives and hosts (pl-os.c:1432-1485)" begin
    for (path, expected) in (
        ("c:foo", "c:/foo"), ("c:/a/../b", "c:/b"), ("c:/a//b", "c:/a/b"),
        ("/c/a", "c:/a"), ("/c/", "c:/"), ("/cd/a", "/cd/a"),
        ("/c//a", "c://a"),                                     # `in` stands behind the `/` of `/c/`
        ("//host/share", "//host/share"), ("//my-host.org/a//b", "//my-host.org/a/b"),
        ("//host", "/host")
    )
        @test LK.canonicaliseFileName(path, true) == expected
    end
    # without them, the POSIX build: `c:` is a name like another, and `//` is one `/`
    @test LK.canonicaliseFileName("c:foo", false) == "c:foo"
    @test LK.canonicaliseFileName("/c/a", false) == "/c/a"
    @test LK.canonicaliseFileName("//host/share", false) == "/host/share"
    if !Sys.iswindows()
        @test LK.canonicaliseFileName("//host/share") == "/host/share"
    end
end

@testset "okToExec with extensions (pl-os.c, EXEC_EXTENSIONS)" begin
    there(names...) = p -> p in names
    @test LK.okToExec_extensions(there("a.exe"), "a.exe") == "a.exe"
    @test LK.okToExec_extensions(there(), "a.exe") === nothing
    @test LK.okToExec_extensions(there("a.exe.bat"), "a.exe") === nothing
    @test LK.okToExec_extensions(there("a.bat", "a.cmd"), "a") == "a.bat"
    @test LK.okToExec_extensions(there("a"), "a") === nothing
end

@testset "libuv's errors" begin
    @test LK.os_uv_errno(Base.UV_ENOENT) == Libc.ENOENT
    @test LK.os_uv_errno(Base.UV_EEXIST, true) == Libc.EEXIST
    @test LK.os_uv_errno(-4095, true) == 4095                   # UV__EOF has no row
end

@testset "library names per system" begin
    systems = ((false, false), (true, false), (false, true))    # Linux, macOS, Windows
    names(linux, base) = [LK.os_library(linux, base, d, w) for (d, w) in systems]
    @test names("libyaml-0.so.2", "yaml") ==
        ["libyaml-0.so.2", "libyaml.dylib", "libyaml-0-2.dll"]
    @test names("libarchive.so.13", "archive") ==
        ["libarchive.so.13", "libarchive.dylib", "libarchive-13.dll"]
    @test LK.crypt_libraries(false, false) == ["libcrypt.so.1", "libcrypt.so.2"]
    @test LK.crypt_libraries(true, false) == ["libc.dylib"]     # HAVE_CRYPT
    @test isempty(LK.crypt_libraries(false, true))              # bsd-crypt.c
    @test [LK.py_library(d, w) for (d, w) in systems] ==
        ["libpython3.12.so.1.0", "libpython3.12.dylib", "python312.dll"]
end
