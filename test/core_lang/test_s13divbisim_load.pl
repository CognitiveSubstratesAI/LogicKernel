% ORIGINAL: the rows of test/core_lang/test_s13divbisim_load_swipl.jl: the foreign library predicates of pl-load.c with arguments they refuse, as error terms.
% test_s13divbisim_load.out is swipl 11.1.0's standard output of `swipl -q -f none -F none` on this file.
:- initialization(main).
p(L,G) :- write(L), write(' '), (catch(G,E,(print_e(E))) -> write(' yes') ; write(' no')), nl.
print_e(E) :- copy_term(E,C), numbervars(C,0,_), write_canonical(C).
main :-
  p(a1, open_shared_object(_,_)), p(a2, open_shared_object(1,_)), p(a3, open_shared_object(f(x),_)),
  p(a4, open_shared_object('/nonexistent_xx',_)), p(a5, open_shared_object('/nonexistent_xx',_,[load(false)])),
  p(a8, open_shared_object(x,_,[resolve(1)])), p(a9, open_shared_object(x,_,[now(maybe)])),
  p(a10, open_shared_object(x,_,foo)), p(a11, open_shared_object(x,_,[foo(a)|_])), p(a12, open_shared_object("/nonexistent_xx",_)),
  p(a13, open_shared_object('',_)), p(a14, open_shared_object([],_)),
  p(c1, close_shared_object(_)), p(c2, close_shared_object(a)), p(c3, close_shared_object(100)), p(c4, close_shared_object(0)),
  p(c5, close_shared_object(123456789012345678901)), p(c6, close_shared_object(2.0)), p(c7, close_shared_object("1")),
  p(f1, call_shared_object_function(_, foo)), p(f2, call_shared_object_function(99, foo)), p(f3, call_shared_object_function(a, _)),
  p(s1, '$activate_static_extension'(_)), p(s2, '$activate_static_extension'(nosuch_ext)), p(s3, '$activate_static_extension'(1)),
  p(s4, '$activate_static_extension'(f(a))), p(s5, '$activate_static_extension'("nosuch2")),
  p(o1, use_foreign_library(foreign(nosuch_lib))),
  p(o2, load_foreign_library(_)), p(o3, load_foreign_library(foreign(nosuch), nofn)),
  halt.
