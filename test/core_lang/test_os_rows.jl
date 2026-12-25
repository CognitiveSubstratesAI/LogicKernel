# ORIGINAL: the unit test of the pl-os.c ports of LEFT-ROWS7 (src/os/pl-os.jl): `OsError`, `CpuCount`, `setOSPrologFlags`,
# `UsedMemory`, `FreeMemory`. Expected values: strerror(2) of glibc ("No such file or directory", the text swipl 10.1.20 prints for
# `catch(open('/nonexistent/x', read, _), error(existence_error(_, _), context(_, M)), true)`), the processor count Julia itself
# reports, and the C text's own answers for the memory rows (0, and RLIM_INFINITY's -1; pl-prims.jl's `qp_statistics` note says swipl
# answers these two without malloc statistics).
# test/core_lang/test_os_rows.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "pl-os.c OsError" begin
    @test LK.OsError(2) == "No such file or directory"              # ENOENT
    @test LK.OsError(13) == "Permission denied"                     # EACCES
    @test LK.OsError(2) == Base.Libc.strerror(2)
    @test LK.OsError() isa String                                   # the errno of the calling task
    Base.Libc.errno(2)                                              # set it, read it at once (nothing runs between the two calls)
    @test LK.OsError() == "No such file or directory"
    Base.Libc.errno(13)
    @test LK.OsError() == "Permission denied"
end

@testset "pl-os.c CpuCount / setOSPrologFlags" begin
    @test LK.CpuCount() == Sys.CPU_THREADS && LK.CpuCount() > 0
    gd = LK.setupProlog(_OR)                                        # initPrologFlags! made the flag through setOSPrologFlags
    @test LK.PL_current_prolog_flag(gd, LK.mk_sym(_OR, :cpu_count), :integer) ==
        LK.CpuCount()
    @test LK.setOSPrologFlags(gd) === nothing                       # a second definition keeps one value
    @test LK.PL_current_prolog_flag(gd, LK.mk_sym(_OR, :cpu_count), :integer) ==
        LK.CpuCount()
    @test LK.current_prolog_flag_atom(gd, LK.mk_sym(_OR, :cpu_count)) === nothing    # an integer flag holds no atom
end

@testset "pl-os.c UsedMemory / FreeMemory" begin
    @test LK.UsedMemory() == 0
    @test LK.FreeMemory() == -1
end

# pl-prims.c's qp_statistics `memory` / `core` keys are [UsedMemory(), FreeMemory()] (swipl 10.1.20: statistics(memory, X) gives [0,-1]).
@testset "pl-os.c UsedMemory / FreeMemory reach qp_statistics" begin
    ld = LK.PL_local_data{_OR}(LK.PL_global_data{_OR}())
    for key in (:memory, :core)
        v = Int64[7, 7]
        @test LK.qp_statistics(ld, key, v) == 2
        @test v == [0, -1]
    end
end
