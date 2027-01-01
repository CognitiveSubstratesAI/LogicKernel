# ORIGINAL: S13XJET2's test of a file name the locale cannot write (i18n.c nameToFN is NULL). C hands the NULL to the system
# call, which answers EFAULT; the answers below are those of swipl-devel af9e2e7e with xpce under LC_ALL=C.
using Test

include(joinpath(@__DIR__, "booted_streams.jl"))

"`f()` with the C library's LC_CTYPE set to `locale`."
function in_ctype(f, locale)
    lc_ctype = Cint(0)
    old = unsafe_string(@ccall setlocale(lc_ctype::Cint, C_NULL::Ptr{UInt8})::Cstring)
    @ccall setlocale(lc_ctype::Cint, locale::Cstring)::Cstring
    try
        return f()
    finally
        @ccall setlocale(lc_ctype::Cint, old::Cstring)::Cstring
    end
end

@testset "the C library's calls with no path: -1 and EFAULT" begin
    buf = X.STAT_TYPE()
    for call in (
        () -> X.access_unx(nothing, 0), () -> X.chdir_unx(nothing),
        () -> X.mkdir_unx(nothing, 0o777 % Int), () -> X.rmdir_unx(nothing),
        () -> X.open_unx(nothing, 0, 0), () -> X.remove_unx(nothing),
        () -> X.rename_unx(nothing, "b"), () -> X.rename_unx("a", nothing),
        () -> X.STAT_FUNC(nothing, buf)
    )
        @test failing(call) == (-1, Libc.EFAULT)
    end
end

if !Sys.iswindows()
    @testset "a file and a directory of such a name: they are not there" begin
        in_ctype("C") do
            name = X.UTF8ToName("a\u00e9\u20ac")
            @test X.nameToFN(name) === nothing
            f = kept(new(:ClassFile, name))
            d = kept(new(:ClassDirectory, name))
            @test !X.existsFile(f, X.DEFAULT)
            @test !X.accessFile(f, X.NAME_read)
            @test !X.existsDirectory(d)
            @test !X.accessDirectory(d, X.NAME_read)
            @test !X.removeFile(f)
            size, error = caught(() -> X.getSizeFile(f), X.NAME_cannotStat)
            @test size === nothing && error == X.NAME_cannotStat
        end
    end
end
