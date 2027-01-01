# ORIGINAL: test of packages/xpce/src/msw/msuxnt.jl, with the kernel around it: its src/os/windows/uxnt.jl is what the file calls. The
# expected values are read from uxnt.c. Only what takes a name apart runs here; the functions that call Windows have never run.
# One term type a process: LOGICKERNEL_TERM=alt chooses another. xpce's files hold no terms.
using Test, LogicKernel

const LK = LogicKernel
isdefined(LK, :XPCE) || Base.include(LK, joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = LK.XPCE
include("msw_files.jl")
load_msw(X, "msuxnt")

@testset "names of files (uxnt.c)" begin
    @test X._xos_canonical_filename("c:\\Foo\\bar.txt") == "C:/Foo/bar.txt"
    @test X._xos_canonical_filename("d:/x") == "D:/x"
    @test X._xos_canonical_filenameW(transcode(Cwchar_t, "c:\\d\u00e9j\u00e0"), 100) ==
        "C:/d\u00e9j\u00e0"
    @test X._xos_limited_os_filename("C:/Foo Bar", 100) == "c:/foo bar"
    @test X._xos_is_absolute_filename("c:/x") && X._xos_is_absolute_filename("//host/share")
    @test !X._xos_is_absolute_filename("/x") && !X._xos_is_absolute_filename("x") &&
        !X._xos_is_absolute_filename("")
end

@testset "a name that is too long leaves its errno" begin
    f() = X._xos_canonical_filename("abcdefgh", 10)
    f()
    Libc.errno(0)
    r = f()
    e = Libc.errno()
    @test r === nothing && e == LK.XOS_ENAMETOOLONG
    @test X.S_msuxnt !== nothing && X.S_msuxnt isa LK.XosState                    # xpce's own copy of the statics
end

@testset "the constants of uxnt.h" begin
    @test (X._XOS_FILE, X._XOS_DIR) == (1, 2)
    @test (X.XOS_TIME_CREATE, X.XOS_TIME_ACCESS, X.XOS_TIME_MODIFIED) == (1, 2, 3)
end
