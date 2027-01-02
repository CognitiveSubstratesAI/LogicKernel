% ORIGINAL: (S13UPFIX8C) a .qlf file cut at every byte loads completely or raises an error term (pl-qlf.c, abf0a5006).
% No test file of upstream's cuts at every byte; its row short_read (test_qlf_11_1.pl) cuts at three places.

:- module(test_s13upfix8c_cuts,
          [ test_s13upfix8c_cuts/0
          ]).
:- use_module(library(plunit)).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(readutil)).

test_s13upfix8c_cuts :-
    run_tests([ qlf_cuts ]).

:- begin_tests(qlf_cuts).

test(every_cut,
     [ setup((tmp_file(qlf_cut, Base),
              file_name_extension(Base, pl, Pl),
              file_name_extension(Base, qlf, Qlf))),
       cleanup(forall(member(F, [Pl,Qlf]), catch(delete_file(F), _, true))),
       Wrong == []
     ]) :-
    setup_call_cleanup(
        open(Pl, write, S),
        format(S, ':- module(qlf_cut, []).~n\
                   p(a, "s", 1.5, 123456789012345678901234567890, 2r3).~n\
                   q(X) :- p(X, _, _, _, _), X \\== f(Y, Y).~n\
                   :- dynamic d/1.~n', []),
        close(S)),
    qcompile(Pl, [imports([])]),
    unload_file(Pl),
    read_file_to_codes(Qlf, Bytes, [type(binary)]),
    length(Bytes, Len),
    Last is Len - 1,
    findall(N-R,
            ( between(0, Last, N),
              cut_load(Pl, Qlf, Bytes, N, R),
              R \== ok
            ),
            Wrong).

:- end_tests(qlf_cuts).

%   cut_load(+Pl, +Qlf, +Bytes, +N, -Result): load the first N bytes.

cut_load(Pl, Qlf, Bytes, N, Result) :-
    length(Prefix, N),
    append(Prefix, _, Bytes),
    setup_call_cleanup(open(Qlf, write, Out, [type(binary)]),
                       maplist(put_byte(Out), Prefix), close(Out)),
    setup_call_cleanup(
        open(Qlf, read, In, [type(binary)]),
        (   catch('$qlf_load'(test_s13upfix8c_cuts:In, _), E, true)
        ->  (   var(E)
            ->  (   predicate_property(qlf_cut:p(_,_,_,_,_), defined)
                ->  Result = ok
                ;   Result = partial
                )
            ;   E = error(_, _)
            ->  Result = ok
            ;   Result = raised(E)
            )
        ;   Result = failed
        ),
        close(In)),
    unload_file(Pl).
