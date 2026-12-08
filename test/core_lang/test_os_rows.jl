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
const _OR = lk_term_type(Union{Int64, Float64, String})

_or_flag_ref(ld, gd) = begin
    t = LK.PL_new_term_ref(ld)
    LK.PL_current_prolog_flag(gd, ld, LK.mk_sym(_OR, :cpu_count), t)
    t
end

@testset "pl-os.c OsError" begin
    @test LK.OsError(2) == "No such file or directory"              # ENOENT
    @test LK.OsError(13) == "Permission denied"                     # EACCES
    @test LK.OsError(2) == Base.Libc.strerror(2)
    @test LK.OsError() isa String                                   # the errno of the calling task
end

@testset "pl-os.c CpuCount / setOSPrologFlags" begin
    @test LK.CpuCount() == Sys.CPU_THREADS && LK.CpuCount() > 0
    gd = LK.PL_global_data{_OR}()                                   # initPrologFlags! made the flag through setOSPrologFlags
    ld = LK.PL_local_data{_OR}(gd)
    @test LK.setOSPrologFlags(gd) === nothing                       # a second definition keeps one value
    @test LK.current_prolog_flag_atom(gd, LK.mk_sym(_OR, :cpu_count)) === nothing    # an integer flag holds no atom
    @test LK.PL_get_integer(ld, _or_flag_ref(ld, gd)) == LK.CpuCount()
end

@testset "pl-os.c UsedMemory / FreeMemory" begin
    @test LK.UsedMemory() == 0
    @test LK.FreeMemory() == -1
end
