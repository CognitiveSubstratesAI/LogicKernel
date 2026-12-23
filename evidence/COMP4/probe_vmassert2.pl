% swipl 10.1.20: variable operands of '$vm_assert'/3 (COMP4d): the call of a clause with h_var / h_firstvar
:- dynamic vmw/2.
:- '$vm_assert'(vmw/2, [h_firstvar(0), h_var(0), i_exitfact], R), vm_list(R), ( vmw(1, 1) -> writeln(call_11_yes) ; writeln(call_11_no) ), ( vmw(1, 2) -> writeln(call_12_yes) ; writeln(call_12_no) ).
