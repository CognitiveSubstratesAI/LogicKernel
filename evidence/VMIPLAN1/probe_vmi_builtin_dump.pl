% VMIPLAN1: the code of the optimised clauses of probe_vmi_builtin.pl (so that the rows know which instruction they exercise).
:- consult('probe_vmi_builtin.pl').
dump(Ref) :- dump(Ref, 0, L), writeq(L), nl.
dump(Ref, PC, L) :- ( '$fetch_vm'(Ref, PC, Next, I) -> L = [I|T], dump(Ref, Next, T) ; L = [] ).
:- forall(member(H, [to_isadd(_,_), to_isadd2(_,_), to_cmp(_,_), to_arg(_,_), to_arg2(_,_), t_user, t_cond(_), t_unify(_,_), t_fail, t_true, t_eq_vv(_,_), t_eq_vc(_), t_neq_vc(_), t_var(_), t_int(_), t_callable(_)]), ( clause(H, _, R), writeq(H), nl, dump(R) )).
