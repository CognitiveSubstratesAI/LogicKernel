% ORIGINAL: the program of test_s13fdmove_swipl.jl: `set_system_IO/3` with three file streams, run by swipl 11.1.0 and by the kernel.
moved(Dir) :-
    atom_concat(Dir, '/in.txt', InF), atom_concat(Dir, '/out.txt', OutF), atom_concat(Dir, '/err.txt', ErrF),
    setup_call_cleanup(open(InF, write, W), format(W, 'hello(world).~nsecond.~n', []), close(W)),
    open(InF, read, In, [bom(false)]), open(OutF, write, Out), open(ErrF, write, Err),
    write(before), nl, flush_output,
    set_system_IO(In, Out, Err),
    write(after_write), nl, flush_output,
    format(user_error, 'after_err~n', []),
    shell('echo from_shell'),
    shell('echo from_shell_err >&2'),
    read(user_input, T1), writeq(read(T1)), nl,
    shell('cat'),
    stream_property(user_input, file_no(N0)), stream_property(user_output, file_no(N1)),
    stream_property(user_error, file_no(N2)), writeq(std(N0, N1, N2)), nl,
    stream_property(Out, file_no(N)), ( N > 2 -> writeq(file_kept_its_number) ; writeq(file_number(N)) ), nl,
    close(Out), write(after_close), nl, flush_output,
    format(Err, 'to_err_stream~n', []), flush_output(Err).

% a stream that read its whole file at `open` (the mark detection) leaves descriptor 0 at the end of the file
moved_at_end(Dir) :-
    atom_concat(Dir, '/in.txt', InF),
    setup_call_cleanup(open(InF, write, W), format(W, 'hello(world).~n', []), close(W)),
    open(InF, read, In),
    set_system_IO(In, user_output, user_error),
    read(user_input, T), writeq(read(T)), nl.

refused(Dir) :-
    atom_concat(Dir, '/r.txt', F), open(F, write, S),
    open_string(x, M),
    forall(member(G, [set_system_IO(M, user_output, user_error),
                      set_system_IO(user_input, S, S)]),
           ( catch(G, error(E, _), true) -> ( var(E) -> writeq(ok) ; functor(E, Name, _), writeq(Name) ), nl
           ; writeq(failed), nl )).

% a pipe stream has a descriptor: it moves onto 0, and a child of `shell/1` reads from it (`bom(false)`: nothing read at `open`)
moved_pipe(_) :-
    open(pipe('echo through_the_pipe'), read, P, [bom(false)]),
    stream_property(P, file_no(N)), N > 2,
    set_system_IO(P, user_output, user_error),
    shell('cat').

% which built-ins leave a reference on an atom made at run time: `$atom_references/2`, and whether `$atom_completions/2` offers it
made(atom_codes, A) :- atom_codes(A, "zzq01").
made(atom_chars, A) :- atom_chars(A, [z,z,q,'0','2']).
made(atom_string, A) :- atom_string(A, "zzq03").
made(atom_concat, A) :- atom_codes(W, "zzq05xx"), atom_concat(A, xx, W).
made(sub_atom, A) :- atom_codes(W, "zzq06yy"), sub_atom(W, 0, 5, _, A).
made(upcase_atom, A) :- upcase_atom("zzq07", A).
made(name, A) :- name(A, "zzq09").
made(term_to_atom, A) :- term_to_atom(A, "zzq10").
made(atom_to_term, A) :- atom_to_term("zzq13", A, _).
made(atomic_list_concat, A) :- atomic_list_concat(["zz", "q15"], "_", A).
made(format_atom, A) :- format(atom(A), "zzq~d", [17]).
made(with_output_to, A) :- with_output_to(atom(A), write("zzq18")).
made(read_term, A) :- open_string("zzq19. ", S), read_term(S, A, []), close(S).
made(string_to_atom, A) :- string_to_atom("zzq23", A).
made(normalize_space, A) :- normalize_space(atom(A), "  zzq24 ").
made(file_base_name, A) :- file_base_name("/a/zzq26", A).
made(gensym, A) :- atom_codes(B, "zzq28_"), gensym(B, A).
made(wide, A) :- atom_codes(A, [0'z,0'z,0'q,0x101]).
made(exception, A) :- catch((atom_codes(B, "zzq41"), throw(B)), A, true).
made(assert_retract, A) :- atom_codes(A, "zzq32"), assertz(zzp(A)), retract(zzp(_)).

references(_) :-
    forall(made(Tag, A),
           ( '$atom_references'(A, N),
             sub_atom(A, 0, 4, _, P), '$atom_completions'(P, L),
             ( memberchk(A, L) -> C = offered ; C = hidden ),
             writeq(Tag-N-C), nl )).
