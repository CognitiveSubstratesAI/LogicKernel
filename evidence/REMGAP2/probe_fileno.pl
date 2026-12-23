% REMGAP2 probe: controlWrappedIO. set_prolog_IO/3 wraps the input stream (wrapIO, pl-file.c);
% a control request (file_no, encoding) through the wrapper answers as it does on the plain stream.
t(G) :- ( catch(G, E, (print_message(silent, E), fail)) -> R = yes ; R = no ), format("~q ~w~n", [G, R]).
:- initialization(main).
main :-
    stream_property(user_input, file_no(A)), format("before ~w~n", [A]),
    open_null_stream(Null),
    stream_property(user_output, file_no(O)), format("out ~w~n", [O]),
    set_prolog_IO(user_input, user_output, user_error),
    stream_property(user_input, file_no(B)), format("after ~w~n", [B]),
    stream_property(user_input, encoding(E1)), format("enc ~w~n", [E1]),
    close(Null),
    halt.
