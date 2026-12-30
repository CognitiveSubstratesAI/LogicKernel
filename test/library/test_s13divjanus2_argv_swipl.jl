# ORIGINAL: S13DIVJANUS2 - py_initialize/3 reads its Argv as Python reads a command line, against swipl 11.1.0
# (af9e2e7e): test_s13divjanus2_argv_swipl.pl is consulted by the kernel and its answer compared with swipl's
# (test_s13divjanus2_argv_swipl.out). Python starts once in a process, so the row runs in a Julia of its own.
# Needs libpython3.12.so.1.0. NOT RUN when written.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ARGV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The single answer of `name/1` of `user`, as text."
function _argv_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_ARGV, Symbol(name))), 1, LK.MODULE_user(gd)
    )
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_ARGV, LK.fresh_var_keys!(1)), pvm)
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

"Whether this file ends well in a Julia of its own that runs the row only; it is ended after `seconds`."
function _argv_child(; seconds::Float64=900.0)::Bool
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(Base.active_project()) $(@__FILE__)`,
        "LK_DIVJANUS2_CHILD" => "1",
        "LOGICKERNEL_TERM" => "reference",
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    p = run(ignorestatus(cmd), devnull, RawFD(1), RawFD(2); wait=false)
    timedwait(() -> process_exited(p), seconds) === :ok && return success(p)
    println("test_s13divjanus2_argv: the row did not end in $seconds s")
    kill(p, Base.SIGTERM)
    timedwait(() -> process_exited(p), 30.0) === :ok || kill(p, Base.SIGKILL)
    return false
end

if get(ENV, "LK_DIVJANUS2_CHILD", "") == "1"
    @testset "S13DIVJANUS2: py_initialize/3 == swipl 11.1.0" begin
        gd = LK.PL_global_data{_ARGV}()
        ld = LK.PL_local_data{_ARGV}(gd)
        st, _ = LK.load_file!(
            gd, ld, joinpath(@__DIR__, "test_s13divjanus2_argv_swipl.pl")
        )
        @test st === :ok
        expected = readlines(joinpath(@__DIR__, "test_s13divjanus2_argv_swipl.out"))
        @test length(expected) == 1
        for line in expected
            name, answer = split(line, ' '; limit=2)
            @test "$name $(_argv_row(gd, ld, String(name)))" == "$name $answer"
        end
    end
else
    @testset "S13DIVJANUS2: the Argv of py_initialize/3, in a Julia of its own" begin
        @test _argv_child()
    end
end
