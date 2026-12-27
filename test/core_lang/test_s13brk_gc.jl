# ORIGINAL: S13BRKFIX — a stop at a breakpoint that starts the tracer or the debugger, then a stack collection (src/pl-trace.jl `debugmode`, `tracemode`;
# pl-vmi.c D_BREAK, pl-trace.c debugmode and tracemode, 18168e629eab). The run loop has no foreign frame of its own at a breakpoint, so the
# references of the messages debug_mode(true) and trace_mode(true) must not count in the frame below the query: its slots end where the query
# begins, and the next collection takes words of the query for references of that frame. The C makes them inside `printMessage`'s own frame.
# No terminal is asked: the tracer is silent (leash(-all), visible(-all)).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the messages of the debug and the trace mode: src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _BG_PROGRAM = raw"""
:- dynamic act/1, stop/1.
:- leash(-all), visible(-all).
w(_).
p(X) :- w(X), w(X).
hold(T) :- T = f(A, _, "text", [1,2,3], 1.5, 123456789012345678901234567890), A = g(h(1), "more").
off :- clause(p(_), _, C), '$break_at'(C, 0, false), nodebug.
brk(A, mode(D, T)) :-
    retractall(act(_)), retractall(stop(_)), assertz(act(A)),
    clause(p(_), _, C), '$break_at'(C, 0, true),
    ( A == nohook -> debug ; true ),
    p(a),
    current_prolog_flag(debug, D), ( tracing -> T = true ; T = false ),
    off.
row(A, R) :-
    hold(H), brk(A, M), findall(X-f(X), between(1, 50, X), L), garbage_collect,
    length(L, N), last(L, E), findall(P, stop(P), Ps),
    numbervars(H, 0, _), format(atom(R), "~q", [r(M, Ps, N, E, H)]).
"""

const _BG_HOOK = raw"""
:- multifile prolog:break_hook/7.
:- dynamic prolog:break_hook/7.
prolog:break_hook(_, PC, _, _, _, _, A) :- user:act(A), assertz(user:stop(PC)).
"""

# swipl 10.1.20: `swipl -q -f none -F none -g "consult(P),row(A,R),writeln(R),halt" </dev/null`, P the program above, with the hook but for `nohook`.
const _BG_HELD = "f(g(h(1),\"more\"),A,\"text\",[1,2,3],1.5,123456789012345678901234567890)"
const _BG_ROWS = (
    (:nohook, "r(mode(true,true),[],50,50-f(50),$_BG_HELD)"),       # default_action: BRK_TRACE in debug mode
    (:trace, "r(mode(true,true),[0],50,50-f(50),$_BG_HELD)"),
    (:debug, "r(mode(true,false),[0],50,50-f(50),$_BG_HELD)"),
    (:continue, "r(mode(false,false),[0],50,50-f(50),$_BG_HELD)")   # the control: no message
)

"An engine with the program loaded, and the hook unless `action` is `nohook`."
function _bg_engine(action::Symbol)
    gd = LK.PL_global_data{_BG}()
    gd.halt_exit = false                            # a system error records its status 134 and returns, so that the row has a verdict
    ld = LK.PL_local_data{_BG}(gd)
    mktempdir() do dir
        file = joinpath(dir, "s13brk_gc.pl")
        write(file, _BG_PROGRAM * (action === :nohook ? "" : _BG_HOOK))
        st, _ = LK.load_file!(gd, ld, file)
        @test st === :ok
    end
    return gd, ld
end

"Leave old words above the top of the local stack, as finished calls do: references to compound terms that are gone."
function _bg_old_words(ld)
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, 64)
    term = mk_expr(_BG, _BG[lk_sym(_BG, :old), lk_sym(_BG, :word)])
    for i in 1:64
        LK.putSlotValue!(ld, args + i, term, LK.PutVarMap())
    end
    LK.PL_discard_foreign_frame(ld, fid)
    return nothing
end

"Call `name(action, R)` once: its truth, how much the frame below the query grew, and the text of `R` (`nothing` when it is no atom)."
function _bg_call(gd, ld, name::Symbol, action::Symbol)
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, args, lk_sym(_BG, action))
    fr = ld.fli_context
    before = ld.fliframes[fr].size
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_BG, name)), 2, LK.MODULE_user(gd))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_PASS_EXCEPTION, proc, args)
    rc = LK.PL_next_solution(gd, ld, qid) != 0
    grown = ld.fliframes[fr].size - before
    answer = rc ? lk_answer(ld, args + 1) : nothing
    text = answer !== nothing && kind(answer) === SYM ? sym_text(answer) : nothing
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc, grown, text
end

@testset "S13BRKFIX: a breakpoint that answers $action, then a collection" for (
        action, expected
    ) in _BG_ROWS

    gd, ld = _bg_engine(action)
    # the size first, without a collection: a frame that grew covers the old words, and the collection below ends in a system error
    rc, grown, _ = _bg_call(gd, ld, :brk, action)
    @test rc
    @test grown == 0
    @test isempty(LK.stack_violations(ld))
    _bg_old_words(ld)
    rc, grown, text = try
        _bg_call(gd, ld, :row, action)
    catch e
        false, 0, first(sprint(showerror, e), 200)
    end
    @test isempty(gd.halt_exited)                   # without the frame: a system error, the relocation counts differ
    @test text == expected
    @test rc
    @test grown == 0
    @test isempty(LK.stack_violations(ld))
end
