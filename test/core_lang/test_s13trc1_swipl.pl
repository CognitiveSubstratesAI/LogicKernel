% ORIGINAL: the rows of test/core_lang/test_s13trc1_swipl.jl: the ports of the debugger in the run loop (S13TRC1: pl-vmi.c at 18168e629eab).
% `c(Name, Goal, Acts, Mode)` traces Goal; the hook prolog_trace_interception/4 records each port of a predicate `t_*` and answers the
% action `act(Port, Name, Action)` once, else `continue`. A row is the answers and the ports. `go_to(File)` writes one line per row.
% Not rows: an undefined procedure at the meta-call and `ignore` at a redo port (the answer names swipl's own frames and variables).
:- dynamic ev/2, act/3.
:- multifile user:prolog_trace_interception/4.
:- dynamic user:prolog_trace_interception/4.
t_d(1).
t_n(1). t_n(2).
t_b(X) :- t_n(X), X > 1.
t_f :- t_n(3).
t_c(X) :- t_n(X), !.
t_g(X) :- catch(t_n(X), _, true).
t_s(X), X > 0 => t_d(X).
t_o(X) :- ( t_n(X) ; X = 9 ).
t_r(X) :- t_d(X).
t_uf :- um:t_zz.
:- set_prolog_flag(um:unknown, fail).
:- dynamic t_u/0.
user:prolog_trace_interception(P, F, _, A) :-
    prolog_frame_attribute(F, goal, G0), strip_module(G0,_,G), functor(G,N,_),
    ( P = redo(_) -> Q = redo ; P = cut_call(_) -> Q = cut_call ; P = cut_exit(_) -> Q = cut_exit ; Q = P ),
    ( sub_atom(N,0,2,_,t_) -> assertz(ev(Q,N)) ; true ),
    ( retract(act(Q,N,A0)) -> A = A0 ; A = continue ).
run(G, Acts, All, L) :-
    retractall(ev(_,_)), retractall(act(_,_,_)),
    forall(mb(X,Acts), assertz(X)),
    visible(+full), visible(+unify), visible(+cut_exit), leash(-all),
    ( All == all -> catch(findall(G,(trace,G),R),E,R=E) ; catch((trace, G -> R=G ; R=no),E,R=E) ),
    notrace, nodebug,
    findall(Q-N, ev(Q,N), L0), L = R/L0.
c(d, t_d(_), [], all). c(n, t_n(_), [], all). c(b, t_b(_), [], all). c(f, t_f, [], all).
c(cut, t_c(_), [], all). c(catch, t_g(_), [], all). c(ssu, t_s(1), [], all). c(or, t_o(_), [], all).
c(undef, t_u, [], all).
c(ign, t_f, [act(call,t_n,ignore)], once). c(failc, t_r(_), [act(call,t_d,fail)], once).
c(faile, t_b(_), [act(exit,t_n,fail)], once). c(failu, t_r(_), [act(unify,t_r,fail)], once).
c(rete, t_r(_), [act(exit,t_r,retry)], once). c(retf, t_f, [act(fail,t_n,retry)], once).
c(retr, t_b(_), [act(redo,t_n,retry)], once). c(cutf, t_c(_), [act(cut_call,t_c,fail)], once).
c(cutr, t_c(_), [act(cut_exit,t_c,retry)], once).
c(unkf, t_uf, [], all). c(cute, t_c(_), [act(cut_exit,t_c,fail)], once). c(ssun, t_s(-1), [], all). c(retru, t_r(_), [act(unify,t_r,retry)], once). c(retrd, t_o(_), [act(exit,t_o,fail)], once).
mb(X, [X|_]).
mb(X, [_|T]) :- mb(X, T).
go_to(File) :-
    open(File, write, S),
    forall(c(K, G, A, M),
           ( run(G, A, M, L), numbervars(L, 0, _),
             format(S, "~w: ~W~n", [K, L, [quoted(true), numbervars(true)]]) )),
    close(S).
