# ORIGINAL: R1e's write/1 family gate — write/1,2, writeq/1,2, writeln/1,2, print/1,2, write_term/2,3 (PL_scan_options), nl/0,1 over the standard streams, against swipl 10.1.16.
# test/core_text/test_write_family_swipl.jl — the rest of R1e, part one (decision 2a, user
# 2026-10-07: the current output a Julia IO the host sets, with the aliases `user_output` and
# `user_error`; decision 3a: print/1 as swipl's with portray/1 undefined):
#   * THE PREDICATES, as swipl runs them: every term of the writer's hand corpus and 1,000 random
#     terms, each written by 40 calls — write/1, writeq/1, print/1, writeln/1, their /2 forms to
#     `user_output`, `user_error` and `user`, write_term/2 with 30 option lists (every option the
#     kernel ports, `Name = Value` and bare `Name` forms) and write_term/3 to `user_error` — each
#     compared on THREE things: the text on user_output, the text on user_error, and the verdict
#     (true, false, or the exception term, context included). swipl's run rebinds `user_output`,
#     `user_error` and the current output to files per call, as the host gives the kernel
#     a buffer for each (`set_standard_stream!`). Variables are named by first occurrence on both
#     sides before the texts are compared;
#   * THE ERRORS AND EDGES, 91 hand goals as whole goals: every stream argument (`foo`, `1`, a
#     variable, `user_input`, `current_input`), every option error (a non-list, a
#     partial list, a bad item, a bad value of each type, an unknown option ignored), the
#     `variable_names` option (its errors; a `'$VAR'` written in the term stays a term), max_depth,
#     max_text and `truncated`, fullstop and nl, nl/0,1;
#   * PORTRAY (group F, D-0123: upstream's `callPortray`; until then refused, decision 3a): print/1
#     and portray(true) with a user portray/1 — 20 goals, each on a database of its own, compared
#     with swipl on the same three things;
#   * PORTRAY_GOAL (group F, D-0123: upstream's `call(G, Term, Options)`; until then refused,
#     NotPortedError): write_term's option — 20 goals on a database of their own and 6 error goals,
#     compared with swipl the same way;
#   * THE HOST: the streams opened over stdin/stdout/stderr when first asked for; one replaced
#     (`set_standard_stream!`) — current output follows; a write error on a stream (a closed
#     buffer) is `io_error(write, Alias)`; the `variable_names` bindings are undone after the write.
#   * a standard alias with no stream is `existence_error(stream, Alias)`: compared with swipl
#     among the hand goals since upstream's fix cd76c1a (docs/upstream_reports.md #13), and pinned
#     against the expected term where there is no swipl; upstream's own unit is in
#     test/core_text/test_io.jl.
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "text_corpora_testlib.jl"))
const _WF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_wfs(x) = lk_sym(_WF, Symbol(x))
_wf_var() = mk_var(_WF, LK.fresh_var_keys!(1))

const _WF_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _WF_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

const _WF_GD = LK.PL_global_data{_WF}()
const _WF_LD = LK.PL_local_data{_WF}(_WF_GD)

"Run predicate `name` on `args`: `(rc, ball)` — `:true`, `:false`, `:exception` (and its ball), or `:notported`."
function _wf_call(name::String, args::Vector{_WF}; gd=_WF_GD, ld=_WF_LD)
    proc = LK.isCurrentProcedure(sym_key(_wfs(name)), length(args), LK.MODULE_system(gd))
    @assert proc !== nothing "no system predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    out = try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            (:true, nothing)
        elseif rc == LK.PL_S_EXCEPTION
            (:exception, lk_answer(ld, LK.PL_exception(ld, qid)))
        else
            (:false, nothing)
        end
    catch e
        e isa LK.NotPortedError || rethrow()
        (:notported, nothing)
    end
    out[1] === :notported || LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

"The kernel's read of `text` (term_to_atom/2), or `nothing`."
function _wf_read(text::String)::Union{Nothing, _WF}
    v = _wf_var()
    fid = LK.PL_open_foreign_frame(_WF_LD)
    a = LK.PL_new_term_refs(_WF_LD, 2)
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    LK.putSlotValue!(_WF_LD, a + 1, v, pvm)
    LK.putSlotValue!(_WF_LD, a + 2, lk_gnd(_WF, text), pvm)
    proc = LK.isCurrentProcedure(sym_key(_wfs("term_to_atom")), 2, LK.MODULE_system(_WF_GD))
    qid = LK.PL_open_query(
        _WF_GD, _WF_LD, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(_WF_GD, _WF_LD, qid)
    t = if (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST)
        lk_answer(_WF_LD, a)
    else
        nothing
    end
    LK.PL_close_query(_WF_LD, qid)
    LK.PL_close_foreign_frame(_WF_LD, fid)
    return t
end

"The kernel's writeq text of `t` (term_to_atom/2)."
function _wf_text(t::_WF)::String
    fid = LK.PL_open_foreign_frame(_WF_LD)
    a = LK.PL_new_term_refs(_WF_LD, 2)
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    LK.putSlotValue!(_WF_LD, a + 1, t, pvm)
    LK.putSlotValue!(_WF_LD, a + 2, _wf_var(), pvm)
    proc = LK.isCurrentProcedure(sym_key(_wfs("term_to_atom")), 2, LK.MODULE_system(_WF_GD))
    qid = LK.PL_open_query(
        _WF_GD, _WF_LD, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(_WF_GD, _WF_LD, qid)
    @assert rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    s = sym_text(lk_answer(_WF_LD, a + 1))
    LK.PL_close_query(_WF_LD, qid)
    LK.PL_close_foreign_frame(_WF_LD, fid)
    return s
end

"""
Call `name` on `args` with user_output and user_error each a fresh buffer: `[out, err, verdict]` —
the verdict `true`, `false`, `NOTPORTED`, or `ex:` and the ball's writeq text.
"""
function _wf_run(name::String, args::Vector{_WF})::Vector{String}
    out, err = IOBuffer(), IOBuffer()
    LK.set_standard_stream!(_WF_LD, LK.SNO_USER_OUTPUT, out)
    LK.set_standard_stream!(_WF_LD, LK.SNO_USER_ERROR, err)
    rc, ball = _wf_call(name, args)
    LK.Sflush(LK.Suser_output(_WF_LD))
    LK.Sflush(LK.Suser_error(_WF_LD))
    verdict = if rc === :true
        "true"
    elseif rc === :false
        "false"
    elseif rc === :notported
        "NOTPORTED"
    else
        "ex:" * _wf_text(ball::_WF)
    end
    return [String(take!(out)), String(take!(err)), verdict]
end

"""
Run the goal text `g` through call/1 on a FRESH database — the user predicates it asserts are its
own, as swipl's `glc` removes them after it — with user_output and user_error each a fresh buffer:
`[out, err, verdict]` as `_wf_run`'s. No portray call is left open after it.
"""
function _wf_run_fresh(g::String)::Vector{String}
    gd = LK.PL_global_data{_WF}()
    ld = LK.PL_local_data{_WF}(gd)
    out, err = IOBuffer(), IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    rc, ball = _wf_call("call", _WF[_wf_read(g)::_WF]; gd=gd, ld=ld)
    LK.Sflush(LK.Suser_output(ld))
    LK.Sflush(LK.Suser_error(ld))
    @test ld.IO_portray_nesting == 0
    verdict = if rc === :true
        "true"
    elseif rc === :false
        "false"
    elseif rc === :notported
        "NOTPORTED"
    else
        "ex:" * _wf_text(ball::_WF)
    end
    return [String(take!(out)), String(take!(err)), verdict]
end

"The arguments of a list term."
function _wf_list(l::_WF)::Vector{_WF}
    xs = _WF[]
    while is_pair(l)
        push!(xs, child(l, 2))
        l = child(l, 3)
    end
    return xs
end

# The calls each term is written by: o(Pred, ArgsBefore, ArgsAfter) — the term goes between.
const _WF_OPS_TEXT = """[
    o(write, [], []), o(writeq, [], []), o(print, [], []), o(writeln, [], []),
    o(write, [user_output], []), o(write, [user_error], []), o(writeq, [user], []),
    o(print, [user_error], []), o(writeln, [user_error], []),
    o(write_term, [], [[]]), o(write_term, [], [[quoted(true)]]),
    o(write_term, [], [[quoted(true), ignore_ops(true)]]),
    o(write_term, [], [[quoted(true), dotlists(true)]]),
    o(write_term, [], [[quoted(true), no_lists(true)]]),
    o(write_term, [], [[quoted(true), brace_terms(false)]]),
    o(write_term, [], [[quoted(true), portable(true)]]),
    o(write_term, [], [[quoted(true), quote_non_ascii(true)]]),
    o(write_term, [], [[quoted(true), pattern_syntax_solo(true)]]),
    o(write_term, [], [[quoted(true), character_escapes(false)]]),
    o(write_term, [], [[quoted(true), character_escapes_unicode(false)]]),
    o(write_term, [], [[max_depth(3)]]), o(write_term, [], [[max_depth(2), quoted(true)]]),
    o(write_term, [], [[max_text(2), quoted(true)]]),
    o(write_term, [], [[spacing(next_argument), quoted(true)]]),
    o(write_term, [], [[quoted(true), fullstop(true)]]),
    o(write_term, [], [[fullstop(true), nl(true)]]), o(write_term, [], [[nl(true)]]),
    o(write_term, [], [[portray(true)]]), o(write_term, [], [[portrayed(true), quoted(true)]]),
    o(write_term, [], [[numbervars(true)]]), o(write_term, [], [[numbervars(false), quoted(true)]]),
    o(write_term, [], [[priority(999), quoted(true)]]), o(write_term, [], [[priority(0)]]),
    o(write_term, [], [[partial(true)]]), o(write_term, [], [[quoted, numbervars]]),
    o(write_term, [], [[quoted = true, max_depth = 4]]),
    o(write_term, [], [[back_quotes(string), quoted(true)]]),
    o(write_term, [], [[module(user), quoted(true), blobs(portray), attributes(ignore)]]),
    o(write_term, [], [[unknown_option_foo(1), quoted(on), cycles(true)]]),
    o(write_term, [user_error], [[quoted(true), spacing(standard)]])
]"""

"The calls, as `(name, before, after)`."
function _wf_ops()::Vector{Tuple{String, Vector{_WF}, Vector{_WF}}}
    l = _wf_read(_WF_OPS_TEXT)::_WF
    return [
        (sym_text(child(o, 2)), _wf_list(child(o, 3)), _wf_list(child(o, 4))) for
        o in _wf_list(l)
    ]
end

"The kernel's results of every call on `t`."
_wf_term_results(t::_WF, ops) =
    [_wf_run(name, _WF[pre..., t, post...]) for (name, pre, post) in ops]

# The hand goals: whole goals, each run as read. (`protocol`: a standard alias with no stream —
# those three are pinned below too.)
const _WF_GOALS = [
    "nl", "nl(user_output)", "nl(user_error)", "nl(user)", "nl(foo)", "nl(_)", "nl(1)",
    "write(protocol, x)", "nl(protocol)", "write_term(protocol, x, [])",
    "nl(user_input)", "nl(current_output)", "write(foo, x)", "write(1, x)",
    "write(f(x), x)",
    "write(_, x)", "write(user_input, x)", "write(current_input, x)",
    "write(current_output, x)",
    "write([], x)", "writeq('\$VAR'(1))", "print('\$VAR'(1))", "write('\$VAR'(25))",
    "print('\$VAR'('Foo'))", "print('\$VAR'(\"Foo\"))", "writeln(user_error, 'a b')",
    "write_term(a, foo)", "write_term(a, [foo])", "write_term(a, [foo(1)])",
    "write_term(a, [quoted(maybe)])", "write_term(a, [quoted(true)|_])",
    "write_term(a, [_])",
    "write_term(a, [quoted(true)|foo])", "write_term(a, [f(a,b)])", "write_term(a, [1])",
    "write_term(a, [X = true])", "write_term('A', [quoted = 1])",
    "write_term('A', [quoted(2)])",
    "write_term(a, [priority(1300)])", "write_term(a, [priority(-1)])",
    "write_term(a, [priority(x)])", "write_term(a, [priority])",
    "write_term(a, [spacing(odd)])",
    "write_term(a, [spacing(1)])", "write_term(a, [max_depth(x)])",
    "write_term(a, [max_depth(99999999999999999999)])", "write_term(a, [module(nosuch)])",
    "write_term(a, [module(1)])", "write_term(a, [attributes(x)])",
    "write_term(a, [blobs(x)])",
    "write_term(a, [back_quotes(x)])", "write_term(a, quoted(true))",
    "write_term(a, [quoted(true), quoted(false)])", "write_term('A', [fullstop(true)])",
    "write_term(- 1, [fullstop(true)])",
    "write_term(f(X,Y,X), [variable_names(['X'=X, 'Y'=Y])])",
    "write_term(f(X,Y), [variable_names(['X'=X, x=Y])])",
    "write_term(f(X), [variable_names(['X'=X|_])])",
    "write_term(f(X), [variable_names(foo)])",
    "write_term(f(X), [variable_names([foo])])",
    "write_term(f(X), [variable_names([1=X])])",
    "write_term(f(X), [variable_names(['X'=a])])",
    "write_term(f('\$VAR'(1), X), [variable_names(['X'=X])])",
    "write_term(f('\$VAR'(1), X), [variable_names(['X'=X]), numbervars(true)])",
    "write_term([a|X], [variable_names(['X'=X])])",
    "write_term([a|X], [variable_names(['X'=X]), dotlists(true)])",
    "write_term(f(A,B), [variable_names(['_'=A, '_X'=B]), quoted(true)])",
    "write_term(f(X), [variable_names(['X'=X, 'Y'=X])])",
    # upstream's tests/core_text/test_write.pl `variable_names` units of c1d618a1 (a variable name
    # with a code point above 0xffff — a surrogate pair where wchar_t is 16 bits; the kernel walks
    # code points). Its third unit, `float_format('\\U0001D431~w')`, needs a float_format other
    # than `~h`: ported since WR2, its row is t63 of test_wr2_swipl.pl.
    "write_term(a(A), [variable_names(['X\\x1D431\\'=A]), quoted(true)])",
    "print('\$VAR'('X\\x1D431\\'))",
    "write_term([1,2,3,4,5,6,7,8,9,10,11,12], [max_depth(3)])",
    "write_term(f(g(h(i(j)))), [max_depth(3)])", "write_term(aaaaaaaaaa, [max_text(3)])",
    "write_term(\"aaaaaaaaaa\", [max_text(3), quoted(true)])",
    "write_term(f(a,b), [max_depth(1), truncated(T)])",
    "write_term(f(a), [max_depth(5), truncated(false)])",
    "write_term(f(a), [max_depth(5), truncated(true)])", "write_term(f(a), [truncated(x)])",
    "write_term(user_error, a, [quoted(true)])", "write_term(foo, a, [])",
    "write_term(_, a, [quoted(true)])",
    # each option feature reached by one goal (the mutation run's targets)
    "write_term('A', [quoted])", "write_term('A', [quoted(on)])", "writeq('a\\nb')",
    "writeq(user_error, 'A b')", "print('a b')", "write_term('\$VAR'(1), [portray(true)])",
    "write_term({a,b}, [ignore_ops(true)])",
    "write_term(\"s\", [back_quotes(string), quoted(true)])",
    "write_term(-, [fullstop(true)])", "write_term(-, [fullstop(true), nl(true)])",
    "print('\\x1\\')", "write_term('\\x1\\', [quoted(true)])", "writeq('\\x1\\')",
    "write_term(f(X), [variable_names(['X'=X]), portray(true)])",
    # past 1,000 names the list is checked (`lengthList`): the culprit is the 1,000th
    "write_term(a, [variable_names([" * join(fill("'A'=_", 1001), ",") * "|foo])])"
]

# print/1 and portray(true) with a user portray/1 (group F, D-0123: upstream's `callPortray`; until
# then refused, decision 3a): each goal on a database of its own (`_wf_run_fresh`, swipl's `glc`).
# portray/1 that succeeds, fails, writes partly and fails (the writer goes on), raises (caught and
# not), binds (undone), nests print/1 (and too deep: resource_error), is never asked about a
# variable, is asked about `'$VAR'` terms, lists, operator arguments; print/2 to user_error.
const _WF_PORTRAY_GOALS = [
    "assertz((portray(foo) :- write(bar))), print(f(foo, [foo, x], 'A b'))",
    "assertz((portray(foo) :- write(bar))), writeq(f(foo)), write(' '), write_term(f(foo), [portray(true)]), write(' '), write_term(f(foo), [portrayed(true)]), write(' '), write_term(f(foo), [portray(false)])",
    "assertz((portray(foo) :- write(bar))), print(user_error, g(foo))",
    "assertz((portray(X) :- X == y, write(yy))), print([x, y, f(y)])",
    "assertz((portray(_) :- write(partial), fail)), print(f(a))",
    "assertz((portray(_) :- throw(oops))), catch(print(f(a)), B, true), write(caught(B))",
    "assertz((portray(_) :- throw(oops))), print(f(a))",
    "assertz((portray(X) :- integer(X), Y is X * 10, write(Y))), print(f(1, [2, 3], -(4)))",
    "assertz((portray(f(X)) :- print(g(X)))), print(h(f(f(a))))",
    "assertz((portray(X) :- var(X), write(var))), print(f(_))",
    "assertz((portray('\$VAR'(N)) :- write(v(N)))), print(f('\$VAR'(1)))",
    "assertz((portray(x) :- write(px))), print('\$VAR'(1))",
    "assertz((portray(X) :- X = [_|_], write(list))), print(f([a, b]))",
    "assertz((portray(X) :- X == a, write('A'))), print(- a)",
    "assertz((portray(X) :- X == 1, write(one))), print(1 + a)",
    "assertz((portray(f(Y)) :- Y = b, write(fb))), T = f(_), print(T), write(' '), write(T)",
    "assertz(portray(_)), print(f(a))",
    "assertz((portray(X) :- print(X))), print(a)",
    "assertz((portray(_) :- fail)), print(f('A', \"s\", [1]))",
    "print(f(a))"
]

# write_term/2,3's `portray_goal(G)` (group F, D-0123: upstream calls `call(G, Term, Options)`, the
# options without `priority/1` plus `priority(P)` bound to the subterm's priority; until then
# refused, NotPortedError): G succeeds, fails, writes partly, raises; `portray`, `numbervars` and
# `blobs` with it; a qualified G, an extra argument; the stream of write_term/3.
const _WF_PORTRAY_GOAL_GOALS = [
    "assertz((pg(x, _) :- write(px))), write_term(f(x, y), [portray_goal(pg)])",
    "assertz((pg(T, O) :- T == x, write(O))), write_term(f(x), [portray_goal(pg), quoted(true)])",
    "assertz((pg(T, O) :- T == x, write(O))), write_term(f(x), [quoted(true), priority(999), portray_goal(pg)])",
    "assertz((pg(T, P) :- T == x, write(P))), write_term(f(x) + x, [portray_goal(pg)])",
    "assertz((pg(_, _) :- fail)), write_term(f(x, 'A'), [portray_goal(pg)])",
    "assertz((pg(_, _) :- write(p), fail)), write_term(f(x), [portray_goal(pg)])",
    "assertz((pg(_, _) :- throw(oops))), catch(write_term(f(x), [portray_goal(pg)]), B, true), write(caught(B))",
    "assertz((pg(_, _) :- throw(oops))), write_term(f(x), [portray_goal(pg)])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(f(_, x), [portray_goal(pg)])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(f('\$VAR'(1), x), [portray_goal(pg)])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(f('\$VAR'(1), x), [portray_goal(pg), numbervars(false)])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(f(x), [portray_goal(user:pg)])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(f(x), [portray_goal(pg), portray(false)])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(f(x), [portray_goal(pg), blobs(portray)])",
    "assertz((pg(T, _, Z) :- T == x, write(Z))), write_term(f(x), [portray_goal(pg(zz))])",
    "assertz((pg(Z, T, _) :- T == x, write(Z))), write_term(f(x), [portray_goal(pg(zz))])",
    "assertz((pg(T, _) :- T == x, write(px))), write_term(user_error, f(x), [portray_goal(pg)])",
    "assertz((pg(T, _) :- T == x, write(user_output, px))), write_term(user_error, f(x), [portray_goal(pg)])",
    "assertz((pg(f(Y), _) :- Y = b, write(fb))), T = f(_), write_term(T, [portray_goal(pg)]), write(' '), write(T)",
    "assertz((portray(_) :- write(no))), assertz((pg(T, _) :- T == x, write(px))), write_term(f(x), [portray_goal(pg)])"
]

"The kernel's results of the hand goals."
function _wf_goal_results(goals::Vector{String})::Vector{Vector{String}}
    res = Vector{String}[]
    for g in goals
        t = _wf_read(g)::_WF
        name, args = if kind(t) === SYM
            (sym_text(t), _WF[])
        else
            (sym_text(child(t, 1)), _WF[child(t, i) for i in 2:nchildren(t)])
        end
        push!(res, _wf_run(name, args))
    end
    return res
end

# (No `:- op(0, fx, $).` in the driver since LB4 b2: that line hid swipl's own `op(1, fx, $)`, so swipl wrote `$` as the kernel did
# before the boot. The booted kernel has the operator (boot/topvars.pl:49), so both sides now write `- ($)` and `$(a)`.)
const _WF_DRIVER = raw"""
dec(a(Cs), A, _) :- !, atom_codes(A, Cs).
dec(nil, [], _) :- !.
dec(i(N), N, _) :- !.
dec(q(N, D), Q, _) :- !, Q is N rdiv D.
dec(s(Cs), S, _) :- !, string_codes(S, Cs).
dec(v(K), V, Vs) :- !, nth0(K, Vs, V).
dec(cn(As), T, Vs) :- !, decl(As, Xs, Vs), compound_name_arguments(T, [], Xs).
dec(c(Cs, As), T, Vs) :- atom_codes(N, Cs), decl(As, Xs, Vs), compound_name_arguments(T, N, Xs).
decl([], [], _).
decl([A|As], [X|Xs], Vs) :- dec(A, X, Vs), decl(As, Xs, Vs).
% G with user_output, user_error and the current output each a fresh file: their texts and the verdict
:- tmp_file(wfo, Fo), tmp_file(wfe, Fe), assertz(cap_files(Fo, Fe)).
cap(G) :-
    cap_files(Fo, Fe),
    open(Fo, write, SO, [encoding(utf8)]), open(Fe, write, SE, [encoding(utf8)]),
    stream_property(OO, alias(user_output)), stream_property(OE, alias(user_error)),
    current_output(OC),
    set_stream(SO, alias(user_output)), set_stream(SE, alias(user_error)), set_output(SO),
    ( catch(G, E, true) -> ( var(E) -> R = true ; R = ex(E) ) ; R = false ),
    set_stream(OO, alias(user_output)), set_stream(OE, alias(user_error)), set_output(OC),
    close(SO), close(SE),
    read_file_to_codes(Fo, CO, [encoding(utf8)]), read_file_to_codes(Fe, CE, [encoding(utf8)]),
    format("~w ~w ", [CO, CE]),
    ( R = ex(B) -> term_to_atom(B, BA), atom_codes(BA, BC), format("~w", [BC]) ; write(R) ), nl.
ops(T, Ops) :- forall(member(o(P, Pre, Post), Ops), (append(Pre, [T|Post], Args), G =.. [P|Args], cap(G))).
wf(Cs, Ops) :- atom_codes(A, Cs),
    ( catch(term_to_atom(T, A), _, fail) -> ops(T, Ops)
    ; forall(member(_, Ops), (write('unreadable unreadable unreadable'), nl)) ).
wfe(Enc, Ops) :- length(Vs, 8), dec(Enc, T, Vs), ops(T, Ops).
gl(Cs) :- atom_codes(A, Cs), term_to_atom(G, A), cap(G).
% a goal on a database of its own: the user predicates it asserts are removed after it (group F)
glc(Cs) :- gl(Cs), forall(member(P, [portray(_), pg(_, _), pg(_, _, _)]), retractall(user:P)).
"""

_wf_codes(s::String)::String = "[" * join(Int.(collect(s)), ",") * "]"

"swipl's results for `goals` (each prints one line per call), from one swipl process."
function _wf_swipl(goals::Vector{String})::Vector{Vector{String}}
    prog = IOBuffer()
    print(prog, _WF_DRIVER, "run :- ")
    for g in goals
        print(prog, g, ", ")
    end
    println(prog, "true.\n:- initialization((run, halt)).")
    out = mktempdir() do d
        f = joinpath(d, "wf.pl")
        write(f, String(take!(prog)))
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    lines = split(chomp(out), '\n')
    return [
        begin
            ws = split(l, ' ')
            @assert length(ws) == 3 "swipl line: $l"
            [
                ws[1] == "unreadable" ? "unreadable" : _wf_decode(ws[1]),
                ws[2] == "unreadable" ? "unreadable" : _wf_decode(ws[2]),
                startswith(ws[3], "[") ? "ex:" * _wf_decode(ws[3]) : String(ws[3])
            ]
        end for l in lines
    ]
end

_wf_decode(w::AbstractString)::String =
    String(Char.(parse.(Int, split(w[2:(end - 1)], ','; keepempty=false))))

"Name the variables of a text `_V0`, `_V1`… by first occurrence (their numbers differ)."
function _wf_norm(s::String)::String
    seen = Dict{String, Int}()
    return replace(
        s,
        r"(?<![A-Za-z0-9_])_G?[0-9]+(?![A-Za-z0-9_])" =>
            m -> "_V" * string(get!(seen, m, length(seen)))
    )
end

"Compare the kernel's and swipl's results, label by label; print the first divergences."
function _wf_compare(labels, ours, theirs)
    @test length(ours) == length(theirs)
    bad = String[]
    for k in 1:min(length(ours), length(theirs))
        o = [_wf_norm(x) for x in ours[k]]
        s = [_wf_norm(x) for x in theirs[k]]
        o == s && continue
        lk_range_edge_skip(@__FILE__, labels[k]; edge=_tc_edge_var(labels[k])) && continue
        push!(bad, "$(labels[k])\n    kernel $(repr(o))\n    swipl  $(repr(s))")
    end
    for b in bad[1:min(end, 12)]
        println(stderr, "  DIVERGES: ", b)
    end
    @test isempty(bad)
    return length(bad)
end

if _WF_SWIPL !== nothing
    @testset "the hand corpus: written by 40 calls each, as swipl" begin
        ops = _wf_ops()
        @test length(ops) == 40
        texts = unique(_TW_CORPUS)
        labels, ours = String[], Vector{String}[]
        unread = String[]
        for s in texts
            t = _wf_read(s)
            if t === nothing
                push!(unread, s)
                for (name, _, _) in ops
                    push!(labels, "$(repr(s)) $name")
                    push!(ours, ["unreadable", "unreadable", "unreadable"])
                end
                continue
            end
            for (op, r) in zip(ops, _wf_term_results(t, ops))
                push!(labels, "$(repr(s)) $(op[1])/$(length(op[2]) + 1 + length(op[3]))")
                push!(ours, r)
            end
        end
        theirs = _wf_swipl([
            "wf(" * _wf_codes(s) * ", " * _WF_OPS_TEXT * ")" for s in texts
        ])
        # what the kernel cannot read is what the reader refuses: an atom holding the character 0
        # (the term interface's named gap, R1f's review); swipl reads it — so its lines differ
        nul = [k for k in eachindex(ours) if ours[k][1] == "unreadable"]
        @test all(s -> occursin('\0', s), unread)
        for k in nul
            theirs[k] = ours[k]
        end
        println(stderr, "  hand corpus: $(length(texts)) terms × $(length(ops)) calls; ",
            "$(length(unread)) unreadable here (the character 0)")
        @test _wf_compare(labels, ours, theirs) == 0
        # not vacuous: texts on both streams, and swipl's own lines carry them
        @test count(r -> !isempty(r[1]), theirs) > 0.7 * length(theirs)
        @test count(r -> !isempty(r[2]), theirs) > 0.08 * length(theirs)   # 4 of 40 calls
        @test count(r -> r[3] == "true", theirs) > 0.9 * length(theirs)
    end

    @testset "random terms: written by 40 calls each, as swipl" begin
        ops = _wf_ops()
        rng = MersenneTwister(20261009)
        labels, ours, goals = String[], Vector{String}[], String[]
        for i in 1:1000
            vars = _WF[_wf_var() for _ in 1:4]
            enc, t = _tc_gen(_WF, rng, 4, vars)
            push!(goals, "wfe(" * enc * ", " * _WF_OPS_TEXT * ")")
            for (op, r) in zip(ops, _wf_term_results(t, ops))
                push!(labels, "$enc $(op[1])")
                push!(ours, r)
            end
        end
        theirs = _wf_swipl(goals)
        @test _wf_compare(labels, ours, theirs) == 0
        @test count(r -> !isempty(r[1]), theirs) > 0.7 * length(theirs)
        @test count(r -> !isempty(r[2]), theirs) > 0.08 * length(theirs)   # 4 of 40 calls
    end

    @testset "the hand goals: stream and option errors, variable_names, depth, as swipl" begin
        ours = _wf_goal_results(_WF_GOALS)
        theirs = _wf_swipl(["gl(" * _wf_codes(g) * ")" for g in _WF_GOALS])
        @test _wf_compare(_WF_GOALS, ours, theirs) == 0
        # the goals reach what they are for: errors of each kind, and texts
        verdicts = [r[3] for r in ours]
        @test count(v -> startswith(v, "ex:error(existence_error(stream"), verdicts) >= 3
        @test count(
            v -> startswith(v, "ex:error(domain_error(stream_or_alias"), verdicts
        ) >= 3
        @test count(
            v -> startswith(v, "ex:error(permission_error(write,stream"), verdicts
        ) >= 3
        @test count(v -> startswith(v, "ex:error(type_error(option"), verdicts) >= 3
        @test count(v -> v == "true", verdicts) >= 30
    end

    @testset "print/1 with a user portray/1, as swipl (group F, D-0123: callPortray)" begin
        ours = [_wf_run_fresh(g) for g in _WF_PORTRAY_GOALS]
        theirs = _wf_swipl(["glc(" * _wf_codes(g) * ")" for g in _WF_PORTRAY_GOALS])
        @test _wf_compare(_WF_PORTRAY_GOALS, ours, theirs) == 0
        # the goals reach what they are for: portray/1's text, a raise, the nesting limit
        @test ours[1][1] == "f(bar,[bar,x],'A b')"
        @test ours[7][3] == "ex:oops"
        @test startswith(ours[18][3], "ex:error(resource_error(portray_nesting)")
        @test count(r -> r[3] == "true", ours) >= 16
    end

    @testset "write_term's portray_goal option, as swipl (group F, D-0123: call/3)" begin
        ours = [_wf_run_fresh(g) for g in _WF_PORTRAY_GOAL_GOALS]
        theirs = _wf_swipl(["glc(" * _wf_codes(g) * ")" for g in _WF_PORTRAY_GOAL_GOALS])
        @test _wf_compare(_WF_PORTRAY_GOAL_GOALS, ours, theirs) == 0
        # the goals reach what they are for: the goal's text, its options list, a raise
        @test ours[1][1] == "f(px,y)"
        @test ours[4][1] ==
            "f([portray_goal(pg),priority(999)])+[portray_goal(pg),priority(499)]"
        @test ours[8][3] == "ex:oops"
        @test count(r -> r[3] == "true", ours) >= 18
    end
elseif _WF_SWIPL_REQUIRED
    error(
        "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the write family differential would be skipped"
    )
else
    @info "WRITE FAMILY DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
    @testset "write family differential skipped only where it is not required" begin
        @test !_WF_SWIPL_REQUIRED
    end
end

@testset "a standard alias with no stream is existence_error(stream, Alias) (upstream's cd76c1a)" begin
    for g in ("write(protocol, x)", "nl(protocol)", "write_term(protocol, x, [])")
        r = _wf_goal_results([g])[1]
        @test r[1] == "" && r[2] == ""
        @test startswith(r[3], "ex:error(existence_error(stream,protocol),context(system:")
    end
end

@testset "a cyclic option list is type_error(list, L) after 1,000 items (as swipl, probed)" begin
    # L = [quoted(true)|L]: built with a binding on the cells (L1f f3: until then a keyed variable
    # bound in the store), as the reader cannot write one
    fid = LK.PL_open_foreign_frame(_WF_LD)
    l = _wf_var()
    proc = LK.isCurrentProcedure(sym_key(_wfs("write_term")), 2, LK.MODULE_system(_WF_GD))
    a = LK.PL_new_term_refs(_WF_LD, 2)
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    LK.putSlotValue!(_WF_LD, a + 1, _wfs("a"), pvm)
    LK.putSlotValue!(_WF_LD, a + 2, l, pvm)
    # the ball holds the cyclic list, which no term of the interface can hold: it is read on the
    # cells, through term references made here, in the caller's frame, before the query
    r = LK.PL_new_term_refs(_WF_LD, 7)
    cell, f, h, c, t, h2, t2 = (r + i for i in 0:6)
    LK.putSlotValue!(
        _WF_LD, cell + 1,
        mk_expr(_WF, _WF[_wfs("[|]"), mk_expr(_WF, _WF[_wfs("quoted"), _wfs("true")]), l]),
        pvm
    )                                                     # its tail is L's cell (one PutVarMap)
    @test LK.PL_unify(_WF_LD, a + 1, cell)                # L = [quoted(true)|L]
    qid = LK.PL_open_query(
        _WF_GD, _WF_LD, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(_WF_GD, _WF_LD, qid)
    @test rc == LK.PL_S_EXCEPTION
    if rc == LK.PL_S_EXCEPTION
        ex = LK.PL_exception(_WF_LD, qid)
        @test LK._PL_get_arg(_WF_LD, 1, ex, f) &&
            LK.PL_is_functor(_WF_LD, f, _wfs("type_error"), 2)
        @test LK._PL_get_arg(_WF_LD, 1, f, h) &&
            (n=LK.PL_get_atom(_WF_LD, h); n !== nothing && sym_text(n) == "list")
        # the culprit is the options list itself, cyclic (swipl: type_error(list, L)); the ball is a
        # copy (`duplicate_term`), so a `[quoted(true)|T]` cell whose tail is a cell that leads back
        # to ITSELF. Not necessarily to `c`: the culprit is the dereferenced cell, the walk meets
        # it before its variable (swipl: one cell, `same_term/2` on the list and its tail is true —
        # the L1 checklist).
        @test LK._PL_get_arg(_WF_LD, 2, f, c) && !LK.is_acyclic_cells(_WF_LD, -(c + 1))
        quoted(x, hx, tx) =
            LK.PL_get_list(_WF_LD, x, hx, tx) &&
            LK.PL_is_functor(_WF_LD, hx, _wfs("quoted"), 1)
        @test quoted(c, h, t) && quoted(t, h2, t2) && LK.PL_same_term(_WF_LD, t2, t)
    end
    # no reference into the ball when the query closes (the references are the caller's, made before
    # the query, so they are overwritten rather than reset)
    for x in (f, h, c, t, h2, t2)
        LK.putSlotValue!(_WF_LD, x + 1, _wfs("x"))
    end
    LK.PL_close_query(_WF_LD, qid)
    LK.PL_discard_foreign_frame(_WF_LD, fid)
end

# write_term's portray_goal with a goal that is no procedure: the errors call/3 raises (group F,
# D-0123). Until then the option was refused: `r == ["", "", "NOTPORTED"]` for the first goal.
const _WF_PORTRAY_GOAL_ERRORS = [
    "write_term(a, [portray_goal(foo)])", "write_term(f(x), [portray_goal(_)])",
    "write_term(f(x), [portray_goal(1)])", "write_term(f(x), [portray_goal(nosuch)])",
    "write_term(f(x), [portray_goal(user:nosuch)])",
    "write_term(user_error, f(x), [portray_goal(foo(1))])"
]

@testset "write_term's portray_goal: a goal that is no procedure raises call/3's error, as swipl" begin
    ours = _wf_goal_results(_WF_PORTRAY_GOAL_ERRORS)
    @test startswith(
        ours[1][3], "ex:error(existence_error(procedure,foo/2),context(system:call/3,"
    )
    @test all(r -> startswith(r[3], "ex:error("), ours)
    if _WF_SWIPL !== nothing
        theirs = _wf_swipl(["gl(" * _wf_codes(g) * ")" for g in _WF_PORTRAY_GOAL_ERRORS])
        @test _wf_compare(_WF_PORTRAY_GOAL_ERRORS, ours, theirs) == 0
    elseif _WF_SWIPL_REQUIRED
        @test false
    end
end

@testset "the host: standard streams, replaced, a write error, bindings undone" begin
    # a new local data has stdin/stdout/stderr open as the user streams (initIO); no protocol stream
    ld = LK.PL_local_data{_WF}(_WF_GD)
    @test ld.IO_initialised && !any(isnothing, ld.IO_streams[1:5]) &&
        ld.IO_streams[6] === nothing
    @test LK.Scurout(ld) === LK.Suser_output(ld)
    @test (LK.Suser_output(ld).flags & LK.SIO_LBUF) != 0
    @test (LK.Suser_error(ld).flags & LK.SIO_NBUF) != 0
    # replacing user_output moves the current output with it; user_error stays unbuffered
    b = IOBuffer()
    s = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, b)
    @test LK.Suser_output(ld) === s && LK.Scurout(ld) === s
    e = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    @test (e.flags & LK.SIO_NBUF) != 0 && LK.Scurout(ld) === s
    # a write error: user_error over a closed buffer is io_error(write, user_error). The stream is unbuffered, so the text is
    # written by its release (Sunlock), after streamStatus looked at the error flags: the first call fails without an exception,
    # the next one finds the flag and raises (swipl 10.1.20 with 2>/dev/full: `false`, then the error)
    closed = IOBuffer()
    close(closed)
    LK.set_standard_stream!(_WF_LD, LK.SNO_USER_ERROR, closed)
    rc, _ = _wf_call("write", _WF[_wfs("user_error"), _wfs("x")])
    @test rc === :false
    rc, ball = _wf_call("write", _WF[_wfs("user_error"), _wfs("x")])
    @test rc === :exception
    @test startswith(_wf_text(ball::_WF), "error(io_error(write,user_error),context(")
    # write_term's variable_names binds inside a frame it discards: X is unbound after
    x = _wf_var()
    cons(h, t) = mk_expr(_WF, _WF[_wfs("[|]"), h, t])
    vn = mk_expr(
        _WF,
        _WF[
            _wfs("variable_names"),
            cons(
                mk_expr(_WF, _WF[_wfs("="), _wfs("X"), x]), mk_nil(_WF))
        ]
    )
    out = _wf_run("write_term", _WF[mk_expr(_WF, _WF[_wfs("f"), x]), cons(vn, mk_nil(_WF))])
    @test out == ["f(X)", "", "true"]
    @test _WF_LD.var_names_numbervars_frame == 0
    # …and unbound INSIDE the query, after write_term/2 succeeded (swipl: `write_term(f(X),
    # [variable_names(['X'=X])]), var(X)` succeeds) — closing the query would undo it anyway
    LK.set_standard_stream!(_WF_LD, LK.SNO_USER_OUTPUT, IOBuffer())
    proc = LK.isCurrentProcedure(sym_key(_wfs("write_term")), 2, LK.MODULE_system(_WF_GD))
    fid = LK.PL_open_foreign_frame(_WF_LD)
    a = LK.PL_new_term_refs(_WF_LD, 2)
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    LK.putSlotValue!(_WF_LD, a + 1, mk_expr(_WF, _WF[_wfs("f"), x]), pvm)
    LK.putSlotValue!(_WF_LD, a + 2, cons(vn, mk_nil(_WF)), pvm)
    qid = LK.PL_open_query(
        _WF_GD, _WF_LD, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(_WF_GD, _WF_LD, qid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    # before the query closes — the CELL the put made of `x`: the Julia variable itself is never bound
    # (a guard on `x` could not fail; the step-battery re-run, 2026-10-20)
    xp = pvm.cells[var_key(x)]                        # the put's cell of `x` (a position)
    @test LK._deref_loc(_WF_LD, xp) == (LK.DU_CELL, LK.word(0), xp)   # unbound: it dereferences to itself
    LK.PL_close_query(_WF_LD, qid)
    LK.PL_close_foreign_frame(_WF_LD, fid)
end
