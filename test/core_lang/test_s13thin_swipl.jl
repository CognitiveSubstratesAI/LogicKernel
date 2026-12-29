# ORIGINAL: S13THIN - logic that lacked under a marker, against swipl 11.1.0 (af9e2e7e).
#   * COVERAGE: a thread made by a collecting thread shares its coverage data and is active too (pl-thread.c `copy_local_data`, pl-coverage.c).
#     test_s13thin_swipl.pl is consulted by the kernel; every row's answer is compared with swipl's, captured in test_s13thin_swipl.out
#     (`swipl -q -f none -F none -g "go,halt" test_s13thin_swipl.pl`).
#   * WARNING: `vwarning` switches the tracer on under the flag `debug_on_error` (pl-init.c).
#   * ARITHMETIC: a long expression handles pending signals every 1024 compounds and starts again when the stacks moved (pl-arith.c
#     `evalExpression`). Read off the C: which signal is pending at which compound no program can say.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TN = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tns(x) = lk_sym(_TN, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _tn_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_tns(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TN, LK.fresh_var_keys!(1)), pvm)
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

@testset "coverage data shared by threads, a warning and the tracer == swipl 11.1.0, through a program" begin
    gd = LK.PL_global_data{_TN}()
    ld = LK.PL_local_data{_TN}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13thin_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13thin_swipl.out"))
    @test length(expected) == 10
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_tn_row(gd, ld, String(name)))" == "$name $answer"
    end
    @test ld.coverage.data === nothing
end

@testset "_cov_add!: of two adds under one key the first one's object stays" begin
    cov = LK.newCoverageData(_TN)
    c = _tns("c")
    o1 = LK.cov_obj{_TN}(LK.COV_CLAUSE, c, 1, -1, 0, 0)
    o2 = LK.cov_obj{_TN}(LK.COV_CLAUSE, c, 1, -1, 0, 0)
    key = LK._cov_key(1, LK.COV_KEY_CLAUSE)
    @test LK._cov_add!(cov, key, o1) == (UInt64(1), true)
    @test LK._cov_add!(cov, key, o2) == (UInt64(1), false)          # obj2 != obj
    @test LK._cov_object(cov, UInt64(1)) === o1 && length(cov.objs) == 1
end

# 1+(1+(…)), `n` compounds
function _tn_sum(n::Int)
    one = lk_gnd(_TN, 1)
    t = one
    for _ in 1:n
        t = mk_expr(_TN, _TN[_tns("+"), one, t])
    end
    return t
end

# `f(ld, expression reference)` with the sum of `n` compounds on the stack
function _tn_eval(f, n::Int)
    gd = LK.PL_global_data{_TN}()
    ld = LK.PL_local_data{_TN}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, _tn_sum(n), LK.PutVarMap())
    f(ld, a)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "evalExpression: a pending signal in a long expression" begin
    _tn_eval(3000) do ld, a                                         # nothing pending
        r = LK.number()
        @test LK.evalExpression_cells(ld, a, r) && r.i == 3001
    end
    _tn_eval(3000) do ld, a                                         # a collection, with garbage above the expression: the walk starts again
        top, cells = ld.arith_top, length(ld.arith_cells)
        LK.allocGlobalCells!(ld, 64)
        g0, c0 = ld.gTop, Int(ld.gc.stats.totals.collections)
        @test LK.raiseSignal(ld, LK.SIG_GC)
        r = LK.number()
        @test LK.evalExpression_cells(ld, a, r) && r.i == 3001
        @test !LK.pendingGcSignal(ld, LK.SIG_GC) &&
            Int(ld.gc.stats.totals.collections) >= c0 + 1
        @test ld.gTop < g0                                          # the stack did move
        @test ld.arith_top == top && length(ld.arith_cells) == cells
    end
    let gd = LK.PL_global_data{_TN}(), ld = LK.PL_local_data{_TN}(gd)   # garbage below: the collection moves the expression
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.allocGlobalCells!(ld, 4096)
        LK.putSlotValue!(ld, a + 1, _tn_sum(3000), LK.PutVarMap())
        g0 = ld.gTop
        @test LK.raiseSignal(ld, LK.SIG_GC)
        r = LK.number()
        @test LK.evalExpression_cells(ld, a, r) && r.i == 3001
        @test ld.gTop < g0
        LK.PL_close_foreign_frame(ld, fid)
    end
    _tn_eval(1000) do ld, a                                         # fewer than 1024 compounds: the signal waits
        @test LK.raiseSignal(ld, LK.SIG_GC)
        r = LK.number()
        @test LK.evalExpression_cells(ld, a, r) && r.i == 1001
        @test LK.pendingGcSignal(ld, LK.SIG_GC)
    end
    _tn_eval(3000) do ld, a                                         # `PL_handle_signals` < 0: the evaluation fails
        top, cells = ld.arith_top, length(ld.arith_cells)
        @test LK.raiseSignal(ld, 14)                                # SIGALRM's entry of initSignals raises (PLSIG_THROW)
        @test !LK.evalExpression_cells(ld, a, LK.number())
        @test ld.exception_term != 0 && (@atomic ld.gc.sig_pending) == 0
        LK.PL_clear_exception(ld)
        @test ld.arith_top == top && length(ld.arith_cells) == cells
    end
end
