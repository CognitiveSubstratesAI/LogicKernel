% The rows of test/files/test_s13divstr10_swipl.jl: the process's own standard streams, set_stream/2's file_name, the stream
% arguments of set_prolog_IO/3. all(A) answers a text of one line per row; it runs in a fresh directory.

all(A) :-
    findall(L, (clause(row(N, G, T), true), row_line(N, G, T, L)), Ls),
    atomic_list_concat(Ls, A).

row_line(N, G, T, L) :-
    (   catch(G, E, true)
    ->  (   var(E) -> R = T ; E = error(F, _) -> R = ex(F) ; R = ex(E) )
    ;   R = failed
    ),
    format(atom(L), '~w ~q~n', [N, R]).

rebound(Name, Mode, S0, S1) :-
    stream_property(S0, alias(Name)),
    open(f, write, F0), close(F0),
    open(f, Mode, F),
    set_stream(F, alias(Name)),
    close(F),
    stream_property(S1, alias(Name)).

yn(G, R) :- ( G -> R = yes ; R = no ).

std_nos(L) :- findall(N, (stream_property(_, file_no(N)), N < 3), L0), msort(L0, L).

row(output_back, (rebound(user_output, write, A, B), yn(A == B, R)), R).
row(error_back, (rebound(user_error, write, A, B), yn(A == B, R)), R).
row(input_back, (rebound(user_input, read, A, B), yn(A == B, R)), R).
row(one_each, (std_nos(L0), rebound(user_output, write, _, _), rebound(user_error, append, _, _), std_nos(L)), L0-L).
row(position_kept, (line_position(user_error, P0), set_stream(user_error, line_position(3)), rebound(user_error, write, _, _),
                    line_position(user_error, P), set_stream(user_error, line_position(P0))), P).
row(redirect_closed, (stream_property(O, alias(user_output)), open(f, write, F), set_stream(F, alias(user_output)),
                      open(g, write, G), set_output(G),
                      with_output_to(string(T), (write(hi), close(G))),
                      current_output(C), yn(C == O, R), set_stream(O, alias(user_output)), set_output(O), close(F)), T-R).
row(pop_empty, (stream_property(I, alias(user_input)), open(f, write, F0), close(F0), open(f, read, F),
                set_stream(F, alias(user_input)), set_input(F), yn('$pop_input_context', P),
                current_input(C), yn(C == I, R), set_stream(I, alias(user_input)), set_input(I), close(F)), P-R).
row(name_nil, (open(f, write, F), set_stream(F, file_name([])), stream_property(F, file_name(N)), yn(N == [], R), close(F)), R).
row(name_atom, (open(f, write, F), set_stream(F, file_name('[]')), stream_property(F, file_name(N)), yn(N == '[]', R), close(F)), R).
row(name_string, (open(f, write, F), set_stream(F, file_name("a b")), stream_property(F, file_name(N)), close(F)), N).
row(name_none, (open(f, write, F), set_stream(F, file_name('')), yn(stream_property(F, file_name(_)), R), close(F)), R).
row(name_int, (open(f, write, F), call_cleanup(set_stream(F, file_name(1)), close(F))), F).
row(io_in, set_prolog_IO(1, user_output, user_error), none).
row(io_out, set_prolog_IO(user_input, f(x), user_error), none).
row(io_err, set_prolog_IO(user_input, user_output, "s"), none).
row(io_mode, set_prolog_IO(user_output, user_output, user_error), none).
row(sys_in, set_system_IO(1, user_output, user_error), none).
row(eos, set_end_of_stream(1), none).
row(eos_mode, set_end_of_stream(user_input), none).
row(count, line_count(1, _), none).
