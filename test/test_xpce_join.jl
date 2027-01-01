# ORIGINAL: xpce (packages/xpce) as a module of the compiled package — no swipl-devel counterpart. No xpce starts here: its own tests
# are packages/xpce/test, each a process of its own (test/xpce_units.jl).
using Test, LogicKernel
const _XJ = LogicKernel.XPCE

@testset "xpce is in the package, with the kernel around it, and has not started" begin
    @test _XJ.UNDER_KERNEL && parentmodule(_XJ) === LogicKernel
    @test !_XJ.GD.XPCE_initialised                  # loading and precompiling run no start-up code
    @test !_XJ.S_pl2xpce.pce_initialised
    @test isempty(_XJ.S_pl2xpce.blob_objects)
end

@testset "every file of the port is there for this system" begin
    dir = joinpath(pkgdir(LogicKernel), "packages", "xpce", "src")
    lists = (
        _XJ.SOURCES, _XJ.SOURCES_WINDOWS, _XJ.SOURCES_APPLE, _XJ.SOURCES_LINUX,
        _XJ.SOURCES_HOST
    )
    @test [f for l in lists for f in l if !isfile(joinpath(dir, f))] == String[]
end

@testset "no name of the kernel is a function or a type of xpce" begin
    of_xpce(n) = begin
        v = isdefined(LogicKernel, n) ? getglobal(LogicKernel, n) : nothing
        (v isa Function || v isa Type && Base.unwrap_unionall(v) isa DataType) &&
            startswith(string(parentmodule(v)), "LogicKernel.XPCE")
    end
    @test filter(of_xpce, names(LogicKernel; all=true, imported=true)) == Symbol[]
    @test isempty(intersect(names(LogicKernel), names(_XJ)))
end

@testset "library(pce)'s foreign half: the static extension and its rows (pl-load.c, interface.c 638-683)" begin
    rows = [e for e in LogicKernel.static_extensions if e[1] == "pl2xpce"]
    @test length(rows) == 1 && rows[1][2] === _XJ.install_pl2xpce
    for (first_, table) in (
        (LogicKernel._EXT_PCECALL_FIRST, _XJ.pcecall_extension),
        (LogicKernel._EXT_PL2XPCE_FIRST, _XJ.pl2xpce_extension)
    )
        @test !isempty(table) && first_ >= LogicKernel._N_BUILTIN_VA
        @test all(k -> LogicKernel._FOREIGN_VA[first_ + k] === table[k], eachindex(table))
    end
    @test LogicKernel._EXT_PL2XPCE_FIRST + length(_XJ.pl2xpce_extension) ==
        length(LogicKernel._FOREIGN_VA)
end
