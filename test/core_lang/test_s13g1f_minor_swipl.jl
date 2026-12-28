# ORIGINAL: programs that hold big integers, floats and strings while a collection of the generational collector runs at every safe point,
# against swipl 11.1.0 (S13G1F).
# test_s13g1f_minor_swipl.pl is consulted by the kernel; every row's answer is compared with swipl's, captured in test_s13g1f_minor_swipl.out
# (`swipl -q -f none -F none -g "go,halt" test_s13g1f_minor_swipl.pl`, 10.1.20 and 11.1.0 (af9e2e7e) answer the same). Each row runs twice: as it is,
# and with the flag gc_generational on and a collection forced at each ALLOW_GC site (`ld.gc_force`). The holders are an old term's
# arguments, the trail, attributed variables, global variables, the results of findall/3 and choice points.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A new engine that has consulted the program."
function _gp_engine()
    gd = LK.PL_global_data{_GP}()
    ld = LK.PL_local_data{_GP}(gd)
    f = joinpath(mktempdir(), "p.pl")
    cp(joinpath(@__DIR__, "test_s13g1f_minor_swipl.pl"), f)
    st, _ = LK.load_file!(gd, ld, f)
    return gd, ld, st
end

"The single answer of `name/1` of `user`, as text; `force`: with a collection at every safe point, minor where the collector may."
function _gp_row(gd, ld, name::String, force::Bool)::String
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_GP, Symbol(name))), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_GP, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    force && LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    ld.gc_force = force
    rc = try
        LK.PL_next_solution(gd, ld, qid)
    finally
        ld.gc_force = false
    end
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

@testset "values held over minor collections == swipl 11.1.0, through a program" begin
    expected = readlines(joinpath(@__DIR__, "test_s13g1f_minor_swipl.out"))
    @test length(expected) == 8
    for line in expected
        name = String(first(split(line, " "; limit=2)))
        gd, ld, st = _gp_engine()
        @test st === :ok
        @test "$name $(_gp_row(gd, ld, name, false))" == line
        totals = ld.gc.stats.totals
        minor0 = totals.minor_collections
        @test "$name $(_gp_row(gd, ld, name, true))" == line
        # the row is empty without them; the check of the stacks reads the table: the boxes ascend, each names its own entry
        @test (name, totals.minor_collections - minor0 >= 10) == (name, true)
        @test LK.check_stacks!(ld) > 0
        @test (ld.gc.young_base, ld.gc.old_boxes) == (0, 0)
    end
end
