:- consult(fw).
:- initialization((forall(between(1, 38, I), ( format(atom(N), "t_fw~|~`0t~d~2+", [I]), G =.. [N, R], ( catch(G, E, (R = exc(E))) -> true ; R = failed ), print(N-R), nl )), halt)).
