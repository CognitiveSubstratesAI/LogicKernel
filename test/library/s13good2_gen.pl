% ORIGINAL: writes test_s13good2_K_swipl.out under swipl 11.1.0.  From test/library, in an empty HOME:
%   TZ=UTC swipl -f none -F none -q s13good2_gen.pl -- K...
:- initialization(main, main).
main(Argv) :-
    prolog_load_context_dir(Dir), atomic_list_concat([Dir, '/s13good2_rows.pl'], P), user:consult(P),
    forall(member(A, Argv), gen(Dir, A)).
prolog_load_context_dir(Dir) :- s13g2_here(Dir).
gen(Dir, A) :-
    atom_number(A, K), atomic_list_concat([Dir, '/test_s13good2_', K, '_swipl.out'], Out),
    tmp_file(s13g2, T), make_directory(T), working_directory(Old, T),
    user:gprepare(K, N),
    setup_call_cleanup(open(Out, write, S, [encoding(utf8)]),
        forall(between(1, N, I), (user:grow_line(I, L) -> writeln(S, L) ; writeln(S, I-noanswer))),
        close(S)),
    working_directory(_, Old), format("~w: ~w rows~n", [K, N]).
:- dynamic s13g2_here/1.
:- prolog_load_context(directory, D), assertz(s13g2_here(D)).
