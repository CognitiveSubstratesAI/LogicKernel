# ORIGINAL: AUTOLOAD1 A5 part 1 (audit D-0398, D-0416 item 2): the swipl-COMPARED rows of the autoloader hook on the booted database
# (pl-proc.c `autoLoader` :2962 and `trapUndefined` :3008-3063 at swipl-devel cbf4e189; boot/init.pl `'$undefined_procedure'/4` :949-969).
# test/core_lang/test_autoload_swipl.jl — a PROGRAM of `user:exception/3` clauses (init.pl:959-963: `exception(undefined_predicate, Pred, Action)`,
# `Pred` = `Name/Arity` in `user`, `Module:Name/Arity` elsewhere), consulted by the kernel's loader and by swipl, and goal predicates `gNN(R)`
# that run an undefined predicate and answer how it ended. The Action is `fail`, `error`, any other atom, `retry` with a clause that defines the
# predicate (retry once) and `retry` without (retry twice: the warning "exception handler failed to define"), in `user`, in another module, with
# arguments, through `call/1` and as a plain body goal, with the `autoload` flag false, with no clause for the name (the hook's own clauses:
# `$autoload` finds nothing), and with the module's `unknown` flag `fail`.
#   * The answers are swipl 11.1.0's, PINNED (evidence/AUTOLOAD1/gen_autoload_rows.py in the channel repo: it builds the program and the goals
#     from THIS file, runs swipl twice under `timeout -s KILL 20` and requires byte-identical output); the kernel's lines are compared with the pins.
#   * The retry warning is a line `msg([...])`: on both sides a `user:message_hook/3` sees `message_lines(["..."])` (kind `error`,
#     pl-init.c `vwarning`, ported as `warning`, src/pl-init.jl), records it and fails, so print_message/2 also prints it and counts it.
#     The kernel's hook is term_under_test.jl's printing collector. The line comes BEFORE its goal's answer, on both sides.
#   * LK-ONLY rows (not compared with swipl: read from messages.pl, whose print_message/2 calls `'$inc_message_count'/1` when the hooks
#     fail): the count of printed errors each goal adds, and the texts on `user_error`.
#   * The pins are for `debug_on_error` false, set on both sides. With the flag on the retry warning starts the tracer (pl-init.c `vwarning`):
#     the second testset, whose program hides the ports (`_AS_NO_PORTS`: `all` leaves the exception port out, and swipl reads its answer
#     from the terminal there). swipl 11.1.0's lines are then the pins with the warning of g17 twice.
# Mutation-tested by tools/mutants/AUTOLOAD1.py (A3b-A3r: the swipl-compared kill rows next to test_autoload_trap.jl's white-box ones).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the autoloader (src/pl-proc.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# the program, as it stands in the file both systems consult
const _AS_PROGRAM = raw"""
exception(undefined_predicate, as_fail/0, fail).
exception(undefined_predicate, as_error/0, error).
exception(undefined_predicate, as_other/0, nonsense).
exception(undefined_predicate, as_number/0, 42).
exception(undefined_predicate, as_retry/0, retry) :- assertz(user:as_retry).
exception(undefined_predicate, as_twice/0, retry).
exception(undefined_predicate, as_args/2, retry) :- assertz(user:as_args(a, b)).
exception(undefined_predicate, asmod:as_mod/0, retry) :- assertz(asmod:as_mod).
exception(undefined_predicate, as_flag/0, retry) :- assertz(user:as_flag).
exception(undefined_predicate, as_plain/0, retry) :- assertz(user:as_plain).
exception(undefined_predicate, as_plainfail/0, fail).
exception(undefined_predicate, as_ctx/0, retry) :- assertz(user:as_ctx).

as_res(G, R) :- catch(( call(G) -> R = yes ; R = no ), error(E, _), R = caught(E)).

g01(R) :- as_res(as_fail, R).
g02(R) :- as_res(as_error, R).
g03(R) :- as_res(as_other, R).
g04(R) :- as_res(as_number, R).
g05(R) :- as_res(as_retry, R).
g06(R) :- as_res(as_retry, R).
g07(R) :- as_res(as_twice, R).
g08(R) :- as_res(as_args(X, Y), R0), R = res(R0, X, Y).
g09(R) :- as_res(asmod:as_mod, R).
g10(R) :- as_res(as_nosuch_name, R).
g11(R) :- as_res(asmod:as_nosuch_mod, R).
g12(R) :- set_prolog_flag(autoload, false), as_res(as_flag, R0), set_prolog_flag(autoload, true),
          ( current_predicate(as_flag/0) -> R = res(R0, defined) ; R = res(R0, undefined) ).
g13(R) :- as_res(as_flag, R).
g14(R) :- catch(( as_plain, R = yes ), error(E, _), R = caught(E)).
g15(R) :- catch(( as_plainfail, R = yes ), error(E, _), R = caught(E)).
g16(R) :- set_prolog_flag(asmod:unknown, fail), as_res(asmod:as_unknown_mod, R),
          set_prolog_flag(asmod:unknown, error).
g17(R) :- as_res(as_twice, R).
g18(R) :- catch(( as_ctx, as_ctx, R = yes ), error(E, _), R = caught(E)).
"""
# the goals, in order: the answers of each, then `end`
const _AS_GOALS = ["g01", "g02", "g03", "g04", "g05", "g06", "g07", "g08", "g09", "g10",
    "g11", "g12", "g13", "g14", "g15", "g16", "g17", "g18"]
# swipl's side only: the hook that prints the retry warning's `message_lines`, and no tracer on an error message
const _AS_SWIPL_ONLY = raw"""
:- set_prolog_flag(debug_on_error, false).
:- multifile user:message_hook/3.
user:message_hook(message_lines(Ls), error, _) :- write_canonical(msg(Ls)), nl, fail.
"""

# the answers swipl 11.1.0 gives, one line per answer, `end` after each goal (filled by evidence/AUTOLOAD1/gen_autoload_rows.py)
const _AS_PINNED = [
    # PINS-BEGIN
    "g01(caught(existence_error(procedure,/(as_fail,0)))) det",
    "end",
    "g02(caught(existence_error(procedure,/(as_error,0)))) det",
    "end",
    "g03(caught(existence_error(procedure,/(as_other,0)))) det",
    "end",
    "g04(caught(existence_error(procedure,/(as_number,0)))) det",
    "end",
    "g05(yes) det",
    "end",
    "g06(yes) det",
    "end",
    "msg([\"[Thread 1]: exception handler failed to define as_twice/0\"])",
    "msg([\"[Thread 1]: exception handler failed to define as_twice/0\"])",
    "g07(caught(existence_error(procedure,/(as_twice,0)))) det",
    "end",
    "g08(res(yes,a,b)) det",
    "end",
    "g09(yes) det",
    "end",
    "g10(caught(existence_error(procedure,/(as_nosuch_name,0)))) det",
    "end",
    "g11(caught(existence_error(procedure,:(asmod,/(as_nosuch_mod,0))))) det",
    "end",
    "g12(res(caught(existence_error(procedure,/(as_flag,0))),undefined)) det",
    "end",
    "g13(yes) det",
    "end",
    "g14(yes) det",
    "end",
    "g15(caught(existence_error(procedure,/(as_plainfail,0)))) det",
    "end",
    "g16(no) det",
    "end",
    "msg([\"[Thread 1]: exception handler failed to define as_twice/0\"])",
    "g17(caught(existence_error(procedure,/(as_twice,0)))) det",
    "end",
    "g18(yes) det",
    "end"
    # PINS-END
]

"The line swipl's hook writes for the error message `t`; another error message is a line that matches no pin."
function _as_message_line(t::_R)::String
    kind(t) === EXPR && nchildren(t) == 2 && lk_name(child(t, 1)) === :message_lines ||
        return "error:" * _rcanonical(t)
    return "msg(" * _rcanonical(child(t, 2)) * ")"
end

"""
The kernel's lines: the retry warnings of each goal (as swipl's hook prints them), then its answers, then `end`; and,
per goal, what it added to the count of printed errors. The collector must be installed.
"""
function _as_kernel_lines(
    db::_RDB, goals::Vector{String}
)::Tuple{Vector{String}, Vector{Int}}
    out = String[]
    counts = Int[]
    lk_take_messages!(db.ld)                                    # earlier messages are no goal's
    for g in goals
        n0 = @atomic db.gd.statistics_errors
        answers = _rcall(db, _rf(g, _rv(1)))
        push!(counts, (@atomic db.gd.statistics_errors) - n0)
        for (_, t) in lk_take_messages!(db.ld)
            push!(out, _as_message_line(t))
        end
        for (a, det) in answers
            push!(out, a * (det ? " det" : " nondet"))
        end
        push!(out, "end")
    end
    return out, counts
end

const _AS_NO_PORTS = ":- leash(-all), visible(-all), leash(-exception), visible(-exception).\n"

"A booted database with the flag `debug_on_error` as `trace` that has consulted `_AS_PROGRAM` (the loader's own status must be `:ok`)."
function _as_db(trace::Bool)::_RDB
    db = _RDB()
    if trace
        LK.setPrologFlagMask!(db.ld, LK.PLFLAG_DEBUG_ON_ERROR)
    else
        LK.clearPrologFlagMask!(db.ld, LK.PLFLAG_DEBUG_ON_ERROR)
    end
    path = joinpath(mktempdir(), "autoload_swipl.pl")
    write(path, trace ? _AS_PROGRAM * _AS_NO_PORTS : _AS_PROGRAM)
    st, ball = LK.load_file!(db.gd, db.ld, path)
    st === :ok || error("consulting the program failed: $st")
    return db
end

@testset "the autoloader hook through user:exception/3, as swipl 11.1.0" begin
    db = _as_db(false)
    lk_install_message_collector!(db.gd, db.ld; printing=true, kinds=(:error,))
    err = IOBuffer()
    LK.set_standard_stream!(db.ld, LK.SNO_USER_ERROR, err)
    lines, counts = _as_kernel_lines(db, _AS_GOALS)
    LK.Sflush(LK.Suser_error(db.ld))
    @test length(lines) == length(_AS_PINNED)
    for (k, p) in zip(lines, _AS_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # LK-ONLY: each retry warning is a printed error, counted once; g07 warns twice, g17 once, no other goal prints one
    @test counts == [
        if g == "g07"
            2
        elseif g == "g17"
            1
        else
            0
        end for g in _AS_GOALS
    ]
    printed = String(take!(err))
    @test count("[Thread 1]: exception handler failed to define as_twice/0", printed) == 3
    @test occursin("ERROR: ", printed)
    # not vacuous: the pins hold every kind of answer, through the one extractor: a defined predicate, an existence error, a failure of
    # the call, the retry warning, and as many `end` lines as goals
    @test count(==("end"), _AS_PINNED) == length(_AS_GOALS)
    @test count(l -> occursin("caught(existence_error(procedure,", l), _AS_PINNED) >= 8
    @test count(l -> occursin("(yes", l) || occursin(",yes", l), _AS_PINNED) >= 3
    @test count(
        l -> startswith(l, "msg([\"[Thread 1]: exception handler failed to define "),
        _AS_PINNED
    ) >= 1
    # the kernel side is not vacuous either: the program's twelve clauses are in `user:exception/3`
    ex = LK.lookupProcedure(_rs(:exception), 3, db.user)
    @test ex.definition.impl_clauses.number_of_clauses == 12
end

# With a collection at every safe point (`gc_force`). The row that fails when the tracer's messages have no foreign frame of their own is
# test_s13gcref_wb.jl's, which reads the size of the frame below the query; this one compares the answers only.
@testset "with the flag debug_on_error, as swipl 11.1.0" begin
    db = _as_db(true)
    lk_install_message_collector!(db.gd, db.ld; printing=true, kinds=(:error,))
    LK.set_standard_stream!(db.ld, LK.SNO_USER_ERROR, IOBuffer())
    @test LK.validUserStreams(db.ld)                            # else no tracer starts
    db.ld.gc_force = true
    lines = try
        first(_as_kernel_lines(db, _AS_GOALS))
    finally
        db.ld.gc_force = false
    end
    k = findfirst(startswith("g17("), _AS_PINNED)::Int
    # One warning more when a signal is pending at the call: the call port then looks the definition up before it serves the signal
    # (pl-vmi.c:1997-2000, swipl-devel af9e2e7e), and the lookup asks the hook again. swipl 11.1.0 does the same: as_twice under a
    # stream of thread_signal/2 gives the extra warning. Here a forced collection that took more than 20% of the time raises
    # SIG_TUNE_GC (pl-gc.c gc_stat_end), so the machine's speed decides between the two.
    warning = _AS_PINNED[k - 1]
    @test lines == [_AS_PINNED[1:(k - 1)]; warning; _AS_PINNED[k:end]] ||
        lines == [_AS_PINNED[1:(k - 1)]; warning; warning; _AS_PINNED[k:end]]
    @test db.ld.debugstatus_debugging                           # the warning did start it
    @test isempty(LK.stack_violations(db.ld))
end
