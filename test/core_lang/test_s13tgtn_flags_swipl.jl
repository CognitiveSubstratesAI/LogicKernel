# ORIGINAL: the Prolog flags, the signal and the statistics key that swipl-devel 10.1.21 and 11.1.0 add (gc_generational, gc_code,
# prolog:trace_gc, minor_collections) against swipl 11.1.0 (af9e2e7e).
# test_s13tgtn_flags_swipl.pl is consulted by the kernel; every row's answer is compared with swipl's, captured in
# test_s13tgtn_flags_swipl.out (`swipl -q -f none -F none -g "go,halt" test_s13tgtn_flags_swipl.pl`). The oracle on the path may be
# 10.1.20 still, which has none of these: no live comparison.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fls(x) = lk_sym(_FL, Symbol(x))

function _fl_consult(text::String)
    gd = LK.PL_global_data{_FL}()
    ld = LK.PL_local_data{_FL}(gd)
    f = joinpath(mktempdir(), "p.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    return gd, ld, st, f
end

# the single answer of `name/1` of `user`, as text
function _fl_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_fls(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_FL, LK.fresh_var_keys!(1)), pvm)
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

@testset "the flags, the signal and the key == swipl 11.1.0, through a program" begin
    expected = readlines(joinpath(@__DIR__, "test_s13tgtn_flags_swipl.out"))
    @test length(expected) == 15
    gd, ld, st, _ = _fl_consult(
        read(joinpath(@__DIR__, "test_s13tgtn_flags_swipl.pl"), String)
    )
    @test st === :ok
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_fl_row(gd, ld, String(name)))" == "$name $answer"
    end
end

# The default is the row t_f00: `current_prolog_flag(gc_generational, V)` in a fresh swipl 11.1.0 (pl-prologflag.c:2609 at af9e2e7e). The bit
# the collector reads (`gen_minor_gc`) is the same flag's.
@testset "gc_generational is on by default: the answer and the collector's bit" begin
    row = only(
        filter(
            startswith("t_f00 "),
            readlines(joinpath(@__DIR__, "test_s13tgtn_flags_swipl.out"))
        )
    )
    @test row == "t_f00 true"
    ld = LK.PL_local_data{_FL}(LK.PL_global_data{_FL}())
    @test LK.truePrologFlag(ld, LK.PLFLAG_GC_GENERATIONAL)
end
