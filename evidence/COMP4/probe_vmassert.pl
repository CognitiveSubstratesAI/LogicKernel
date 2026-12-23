% swipl 10.1.20: '$vm_assert'/3 round trips (COMP4d); run: swipl -q -g halt probe_vmassert.pl (one process, success paths only:
% every error of '$vm_assert'/3 in 10.1.20 is the type_error(db_reference, PI) that PL_get_clref leaves pending, see row e)
:- dynamic vmd/1.
cc.
show(Tag, G) :- ( catch(G, error(E, _), (format("~w raised ~q~n", [Tag, E]), fail)) -> true ; format("~w failed~n", [Tag]) ).
% a: a fact; its code is the compiled fact's
:- show(a, ('$vm_assert'(vmf/1, [h_atom(a), i_exitfact], R), vm_list(R), (vmf(a) -> writeln(a_call_a_yes) ; writeln(a_call_a_no)), (vmf(b) -> writeln(a_call_b_yes) ; writeln(a_call_b_no)))).
vmg(a).
:- show(a2, (clause(vmg(_), true, R), vm_list(R))).
% b: a rule, the layout of `vmr :- cc`
:- show(b, ('$vm_assert'(vmr/0, [i_enter, i_depart(cc/0), i_exit], R), vm_list(R), (vmr -> writeln(b_call_yes) ; writeln(b_call_no)))).
vms :- cc.
:- show(b2, (clause(vms, _, R), vm_list(R))).
% c: replacing by reference keeps the position, erases the old clause
:- assertz(vmd(x)), assertz(vmd(y)), assertz(vmd(z)).
:- show(c, (clause(vmd(y), true, R), '$vm_assert'(R, [h_atom(q), i_exitfact], R2), (R == R2 -> writeln(c_same) ; writeln(c_other)), (catch(clause(_, _, R), _, fail) -> writeln(c_old_alive) ; writeln(c_old_erased)), findall(X, vmd(X), L), writeln(L))).
% d: appended at the end of a dynamic predicate
:- show(d, ('$vm_assert'(vmd/1, [h_atom(w), i_exitfact], _), findall(X, vmd(X), L), writeln(L))).
% e: a variable operand (a fact `vmv(_)`) and its call
:- show(e, ('$vm_assert'(vmv/1, [h_void, i_exitfact], R), vm_list(R), (vmv(zz) -> writeln(e_call_yes) ; writeln(e_call_no)))).
