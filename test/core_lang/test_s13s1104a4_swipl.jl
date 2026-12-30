# ORIGINAL: S13S1104A4 - the fixes of swipl-devel between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4, b610936f1): threads (group 4, the rest).
# test_s13s1104a4_swipl.pl is consulted by the kernel; every row is the test the upstream commit brought (named there) and its answer in
# test_s13s1104a4_swipl.out is what that test asks for. Asked of 11.0.4: the same (no live comparison).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fds(x) = lk_sym(_FD, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _fd_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_fds(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_FD, LK.fresh_var_keys!(1)), pvm)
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

# the formal of the pending error as `modify static_procedure name/arity`, and its context message; the error is cleared. Without a message and
# without a running predicate `PL_error` makes no context term (pl-error.c:837): a variable, `-` here.
function _fd_error(ld)
    ld.exception_term == 0 && return "none"
    ball = only(lk_answers(ld, ld.exception_term))
    LK.PL_clear_exception(ld)
    f, c = child(ball, 2), child(ball, 3)                   # error(Formal, Context)
    pi = child(f, 4)
    msg = kind(c) === VAR ? c : child(c, 3)
    text = kind(msg) === SYM ? sym_text(msg) : "-"
    return join((sym_text(child(f, i)) for i in 1:3), ' ') * " " * sym_text(child(pi, 2)) *
           ": " * text
end

@testset "thread_local/1 on a predicate in use (pl-proc.c setThreadLocalDefinition, assertDefinition_, swipl-devel 48e33cb0f)" begin
    gd = LK.PL_global_data{_FD}()
    ld = LK.PL_local_data{_FD}(gd)
    user = LK.MODULE_user(gd)
    fact(name, x) = mk_expr(_FD, _FD[_fds(name), _fds(x)])
    function pred(name)
        proc = LK.lookupProcedure(_fds(name), 1, user)
        return proc, proc.definition
    end
    # a supervisor other than S_VIRGIN: the predicate was called
    _, def = pred("fd_called")
    @test LK.setDynamicDefinition!(gd, def, true)
    def.codes = def.code_data.dynamic
    fl = def.flags
    @test !LK.setThreadLocalDefinition!(ld, def, true)
    @test _fd_error(ld) ==
        "permission_error modify procedure fd_called: predicate is in use"
    @test def.flags == fl && def.local_ === nothing
    # with clauses the error is the older one
    proc, def = pred("fd_clauses")
    @test LK.setDynamicDefinition!(gd, def, true)
    cl = LK.compileClause(gd, ld, fact("fd_clauses", "a"), nothing, proc, user)
    @test LK.assertDefinition!(gd, ld, def, cl, LK.CL_END) !== nothing
    @test !LK.setThreadLocalDefinition!(ld, def, true)
    @test _fd_error(ld) == "permission_error modify static_procedure fd_clauses: -"
    # only an erased clause: in use until clause GC has unlinked it
    @test LK.retractClauseDefinition!(gd, ld, def, cl, false)
    def.codes = def.code_data.virgin
    @test def.impl_clauses.number_of_clauses == 0 &&
        def.impl_clauses.first_clause !== nothing
    @test !LK.setThreadLocalDefinition!(ld, def, true)
    @test _fd_error(ld) ==
        "permission_error modify procedure fd_clauses: predicate is in use"
    @test def.local_ === nothing
    # an assert that fetched the definition before it became thread-local
    proc, def = pred("fd_late")
    late = LK.compileClause(gd, ld, fact("fd_late", "a"), nothing, proc, user)
    @test LK.setThreadLocalDefinition!(ld, def, true)
    @test LK.assertDefinition!(gd, ld, def, late, LK.CL_END) === nothing
    @test _fd_error(ld) ==
        "permission_error modify thread_local_procedure fd_late: predicate became thread-local"
    @test def.impl_clauses.first_clause === nothing &&
        def.impl_clauses.number_of_clauses == 0
    # the lock is free again
    @test LK.setThreadLocalDefinition!(ld, pred("fd_free")[2], true)
end

@testset "a closed stream is not made known again (pl-file.c register_stream, closed_stream_error, set_stream, swipl-devel 964abee0d)" begin
    gd = LK.PL_global_data{_FD}()
    ld = LK.PL_local_data{_FD}(gd)
    entries() = count(!isnothing, collect(gd.stream_table))
    # the culprit of the pending existence_error(stream, S); the error is cleared
    function culprit()
        ld.exception_term == 0 && return nothing
        f = child(only(lk_answers(ld, ld.exception_term)), 2)
        LK.PL_clear_exception(ld)
        @test sym_text(child(f, 1)) == "existence_error" &&
            sym_text(child(f, 2)) == "stream"
        return child(f, 3)
    end
    # `known`: the stream had a context before it was closed. We hold a reference, as a thread that inherited it does.
    for known in (false, true)
        s = LK._std_stream(ld, IOBuffer(), LK.SIO_OUTPUT | LK.SIO_LBUF)
        known && @test LK.register_stream(ld, s) && s.context != 0
        LK.Sacquire(s)
        @test !LK.stream_is_closed(s)
        @test LK.Sclose(s, ld) == 0
        @test s.context_closed && s.erased && LK.stream_is_closed(s)
        n = entries()
        @test !LK.register_stream(ld, s)
        t = LK.PL_new_term_ref(ld)
        @test !LK.PL_unify_stream(ld, t, s) && LK.PL_is_variable(ld, t)
        c = culprit()
        @test c !== nothing && is_blob(c)                   # existence_error(stream, <stream>(0x..))
        t = LK.PL_new_term_ref(ld)
        @test !LK.current_io(ld, t, s, :current_output)
        c = culprit()
        @test c !== nothing && sym_text(c) == "current_output"
        a = LK.PL_new_term_refs(ld, 2)
        LK.setSlotValue!(ld, a + 1, _fds("handle"))
        LK.setSlotValue!(ld, a + 2, _fds("fd_alias"))
        @test !LK.set_stream(ld, s, a, :alias, a + 1)
        c = culprit()
        @test c !== nothing && sym_text(c) == "handle"
        @test !haskey(gd.stream_aliases, sym_key(_fds("fd_alias")))
        @test entries() == n                                # nothing entered the table
        @test s.context != 0 && gd.stream_table[s.context] === nothing
    end
    # being closed: freeStream ran, the magic is still an open stream's
    s = LK._std_stream(ld, IOBuffer(), LK.SIO_OUTPUT | LK.SIO_LBUF)
    LK.freeStream(ld, s)
    @test s.magic == LK.SIO_MAGIC && !s.erased && !LK.register_stream(ld, s) &&
        s.context == 0
end

@testset "the rows of the 11.0.4 fixes, through a program" begin
    gd = LK.PL_global_data{_FD}()
    ld = LK.PL_local_data{_FD}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104a4_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13s1104a4_swipl.out"))
    @test !isempty(expected)
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_fd_row(gd, ld, String(name)))" == "$name $answer"
    end
end
