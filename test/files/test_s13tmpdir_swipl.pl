% The rows of test_s13tmpdir_swipl.jl: tmp_directory/2 (os/pl-files.c, os/pl-os.c TemporaryDirectory, 10.1.21), delete_directory/1 and
% delete_file/1 on what it made. A name differs per run (process number, counter): a row answers the counter's steps or a fact
% about the name, never the name. Every row removes what it makes, but for t16's directory: the halt does.
r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% Name is <tmp_dir>/swipl_<Id>[_]<pid>_<Counter>
shape(Name, Id, Counter) :-
    current_prolog_flag(tmp_dir, Tmp),
    current_prolog_flag(pid, Pid),
    ( Id == '' -> Sep = '' ; Sep = '_' ),
    atomic_list_concat([Tmp, '/swipl_', Id, Sep, Pid, '_'], Prefix),
    atom_concat(Prefix, C, Name),
    atom_number(C, Counter).
state(Name, S) :-
    (   exists_directory(Name) -> S = dir
    ;   exists_file(Name) -> S = file
    ;   S = none
    ).
mk(Name) :- open(Name, write, S), close(S).
made(Base, Id, State) :-
    tmp_directory(Base, D), shape(D, Id, _), state(D, State), delete_directory(D).
% the name after the next one: Goal makes something of the next name first
clash(Make, Step, Next) :-
    tmp_file(c, N), shape(N, c, C0), C1 is C0+1,
    current_prolog_flag(tmp_dir, Tmp), current_prolog_flag(pid, Pid),
    atomic_list_concat([Tmp, '/swipl_c_', Pid, '_', C1], Name),
    call(Make, Name),
    tmp_directory(c, D), shape(D, c, C), Step is C-C0,
    state(Name, Next),
    delete_directory(D),
    ( Next == dir -> delete_directory(Name) ; delete_file(Name) ).
with_tmp(Dir, Goal) :-
    current_prolog_flag(tmp_dir, Old),
    setup_call_cleanup(set_prolog_flag(tmp_dir, Dir), Goal, set_prolog_flag(tmp_dir, Old)).
long(N, A) :- length(L, N), maplist(=(0'a), L), atom_codes(A, L).

t(t01, L) :- r(made(base, base, S), S, L).
t(t02, L) :- r(made("str", str, S), S, L).
t(t03, L) :- r(made(12, 12, S), S, L).
t(t04, L) :- r(made([0'a, 0'b], ab, S), S, L).
t(t05, L) :- r(made('', '', S), S, L).
% one counter for files and directories
t(t06, L) :- r(( tmp_file(a, N), tmp_directory(a, D1), tmp_directory(a, D2), shape(N, a, C0), shape(D1, a, C1), shape(D2, a, C2),
                 X is C1-C0, Y is C2-C0, delete_directory(D1), delete_directory(D2) ), X-Y, L).
% a name that exists is skipped
t(t07, L) :- r(clash(make_directory, S, N), S-N, L).
t(t08, L) :- r(clash(mk, S, N), S-N, L).
% a removed directory is gone; delete_file/1 of a temporary directory
t(t09, L) :- r(( tmp_directory(a, D), delete_directory(D), state(D, S) ), S, L).
t(t10, L) :- r(( tmp_directory(a, D), delete_file(D), state(D, S) ), S, L).
t(t11, L) :- r(( tmp_directory(a, D), atom_concat(D, '/f', F), mk(F), catch(delete_directory(D), error(E, _), true), E =.. [K, A, T, _],
                 delete_file(F), delete_directory(D), state(D, S) ), [K, A, T, S], L).
% errors
t(t12, L) :- r(tmp_directory(_, _), made, L).
t(t13, L) :- r(tmp_directory(f(x), _), made, L).
t(t14, L) :- r(tmp_directory('a\0\b', _), made, L).
t(t15, L) :- r(tmp_directory('\u4e00', _), made, L).
t(t16, L) :- r(tmp_directory(a, foo), made, L).
t(t17, L) :- r(tmp_directory('no/such', _), made, L).
t(t18, L) :- r(( long(300, A), tmp_directory(A, _) ), made, L).
t(t19, L) :- r(( long(5000, A), tmp_directory(A, _) ), made, L).
t(t20, L) :- r(with_tmp('/nosuch', tmp_directory(a, _)), made, L).
t(t21, L) :- r(( tmp_directory(a, P), with_tmp(P, tmp_directory(b, D)), file_directory_name(D, P1), ( P == P1 -> X = inside ; X = outside ),
                 delete_directory(D), delete_directory(P) ), X, L).
