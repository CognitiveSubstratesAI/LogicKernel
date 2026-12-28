# ORIGINAL: S13MODGC - statistics(modules, N) counts the modules that exist (`GD->statistics.modules`, pl-prims.c, pl-modul.c), against swipl
# 11.1.0 (af9e2e7e). The kernel's module table keeps the place of a collected module for a new one, so its length is no count.
# test_s13modgc_swipl.pl is consulted by the kernel; every row's answer is compared with swipl's, captured in test_s13modgc_swipl.out
# (`swipl -q -f none -F none -g "go,halt" test_s13modgc_swipl.pl`). The oracle on the path may be 10.1.20 still, which collects no modules: no
# live comparison.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_mgs(x) = lk_sym(_MG, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _mg_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_mgs(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_MG, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

# the modules of the table that are not collected
_mg_live(gd) = count(m -> (@atomic m.gc_flags) & LK.MG_DESTROY == 0, gd.modules)

@testset "the number of modules == swipl 11.1.0, through a program" begin
    gd = LK.PL_global_data{_MG}()
    ld = LK.PL_local_data{_MG}(gd)
    # the count of a booted database, a copy of the template, is right before anything is made
    @test LK._statistics_modules(gd) == _mg_live(gd) == length(gd.modules.names)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13modgc_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13modgc_swipl.out"))
    @test length(expected) == 10
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_mg_row(gd, ld, String(name)))" == "$name $answer"
    end
    @test LK._statistics_modules(gd) == _mg_live(gd) == length(gd.modules.names)
    # the table did keep places, else the rows above show nothing
    @test length(gd.modules) > LK._statistics_modules(gd) + 900
end
