% swipl 10.1.20: the case maps of Latin-1 characters whose mapping leaves Latin-1, and the unicode_atoms flag default
:- initialization(main, main).
main :-
  forall(member(C,[0xb5,0xff,0x41,0xe9,0xc9,0x61,0x149,0x1c5,0x3a3,0x130,0x131,0xdf,0x3c2]),
     ( char_code(Ch,C), upcase_atom(Ch,U), atom_codes(U,UC), downcase_atom(Ch,D), atom_codes(D,DC),
       format("~16r up=~w down=~w~n",[C,UC,DC]))),
  atom_codes(A,[0xb5,0x41,0xff,0x42]), upcase_atom(A,U1), atom_codes(U1,L1), format("mix up ~w~n",[L1]),
  downcase_atom(A,U2), atom_codes(U2,L2), format("mix down ~w~n",[L2]),
  string_upper("µx", S), string_codes(S,SC), format("str up ~w~n",[SC]),
  upcase_atom('', E), format("empty ~q~n",[E]),
  current_prolog_flag(unicode_atoms, UA), format("unicode_atoms ~w~n",[UA]),
  forall(member(X,[12,f(x),"s"]), (catch(setlocale(all,_,X),Er,true), Er = error(F,_), format("setlocale ~q~n",[F]))),
  forall(member(X,[ab,1.5]), (catch(char_type(X,alpha),Er,true), Er = error(F,_), format("char_type ~q~n",[F]))),
  ( catch(upcase_atom(a, f(x)), error(F2,_), true) -> format("upcase out ~q~n",[F2]) ; true ).
