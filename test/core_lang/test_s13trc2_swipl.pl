% S13TRC2: what an uncaught exception does at its throw (pl-vmi.c b_throw_debug) and the exception port of the debug-mode
% unwinding (b_throw_unwind_debug). Loaded by test_s13trc2_swipl.jl and by swipl: run(File) writes the log to File.
% The log: row(Id), then msg(Kind, Term) of every error or warning message, port(PI, Exception) of every exception port of a
% p_* predicate, and the marks the case adds. Every p_* predicate but p_det has two clauses: the port needs a choice point of
% its frame. r_det has one clause: its port needs the debugger's choice point of the call port.
:- dynamic logged/1, want_retry/0, first_call/0.
:- multifile user:message_hook/3, user:prolog_trace_interception/4.

add(T) :- assertz(logged(T)).

user:message_hook(Term, Kind, _) :-
    ( Kind == error ; Kind == warning ),
    !,
    add(msg(Kind, Term)).

user:prolog_trace_interception(Port, Frame, _Choice, Action) :-
    (   Port = exception(E),
        prolog_frame_attribute(Frame, predicate_indicator, PI0),
        unqualified(PI0, Name/Arity),
        traced_name(Name)
    ->  add(port(Name/Arity, E)),
        (   retract(want_retry)
        ->  Action = retry
        ;   Action = continue
        )
    ;   Action = continue
    ).

unqualified(_:PI, PI) :- !.
unqualified(PI, PI).

traced_name(Name) :- sub_atom(Name, 0, _, _, p_), !.
traced_name(r_det).

p_plain :- throw(my_ball).
p_plain.

p_err :- throw(error(type_error(integer, abc), context(foo/1, _))).
p_err.

p_unwind :- throw(unwind(abort)).
p_unwind.

p_outer :- p_err, add(after_inner).
p_outer.

p_retry :-
    (   retract(first_call)
    ->  add(first_call),
        throw(my_ball)
    ;   add(second_call)
    ).
p_retry :- add(second_clause).

p_exit :- thread_exit(foo), add(after_exit).
p_exit.

r_det :- throw(my_ball), add(after_det).

no_catch(G) :-
    '$call_no_catch'(G),
    add(returned).

case(Id, DebugOnError, Debug, Goal) :-
    add(row(Id)),
    set_prolog_flag(debug_on_error, DebugOnError),
    (   Debug == trace
    ->  trace
    ;   true
    ),
    call(Goal),
    !,
    notrace,
    nodebug,
    set_prolog_flag(debug_on_error, false).
case(Id, _, _, _) :-
    notrace,
    nodebug,
    set_prolog_flag(debug_on_error, false),
    add(failed(Id)).

% a plain ball: printed as unhandled, no tracer
t(01) :- case(01, true, off, no_catch(p_plain)).
% the same while tracing: the exception port
t(02) :- case(02, false, trace, no_catch(p_plain)).
% error/2 with debug_on_error: the message, then the tracer
t(03) :- case(03, true, off, no_catch(p_err)).
% error/2 without it: unhandled_exception, no tracer
t(04) :- case(04, false, off, no_catch(p_err)).
% without it while tracing
t(05) :- case(05, false, trace, no_catch(p_err)).
% unwind(abort): no message
t(06) :- case(06, true, off, no_catch(p_unwind)).
t(07) :- case(07, true, trace, no_catch(p_unwind)).
% under catch/3 inside the query: nothing printed
t(08) :- case(08, true, off, no_catch(catch(p_err, error(E, _), add(caught(E))))).
t(09) :- case(09, true, trace, no_catch(catch(p_err, error(E, _), add(caught(E))))).
% catch/3 around a PL_Q_NORMAL query does not make the exception caught
t(10) :- case(10, false, off, catch(no_catch(p_plain), B, add(outside(B)))).
% two frames with a choice point: the port of each, inner first
t(11) :- case(11, false, trace, no_catch(p_outer)).
% retry from the exception port: the second call succeeds
t(12) :-
    assertz(first_call),
    assertz(want_retry),
    case(12, false, trace, no_catch(p_retry)).
% sig_atomic/1 passes the exception up (PL_Q_PASS_EXCEPTION): printed once
t(13) :- case(13, false, off, no_catch(sig_atomic(p_err))).
t(14) :- case(14, true, off, no_catch(sig_atomic(p_err))).
% below sig_atomic/1 a catch/3 of the parent is seen: nothing printed
t(15) :- case(15, true, off, no_catch(catch(sig_atomic(p_err), error(E, _), add(caught(E))))).
% thread_exit/1 where no query handles the unwind: an uncaught error/2
t(16) :- case(16, true, off, no_catch(p_exit)).
t(17) :- case(17, false, off, no_catch(p_exit)).
% a deterministic frame: only the debugger's own choice point makes its port
t(18) :- case(18, false, trace, no_catch(r_det)).

run(File) :-
    forall(between(1, 18, I), t(I)),
    open(File, write, S),
    forall(logged(T), put_line(S, T)),
    close(S).

put_line(S, T) :-
    numbervars(T, 0, _),
    write_term(S, T, [quoted(true), numbervars(true)]),
    nl(S).

% the kernel alone (a query opened with PL_Q_CATCH_EXCEPTION from the host: swipl has no such query from Prolog)
q_setup :- set_prolog_flag(debug_on_error, true).
q_quiet :- \+ logged(msg(_, _)).
