% The rows of test_s13man_section.jl: the manual of one package made from its sources, as tools/build_doc.jl does it, in the
% current directory, then read by library(help). The sources and the programs are upstream's: the directory `upstream` of the current
% directory holds them (man/, packages/paxos, packages/ltx2htm of the pin). A generated file is shown by its length and its MD5 sum.
s13man_upstream(Rel, Path) :-
    working_directory(Dir, Dir),
    atom_concat(Dir, Rel, Path).

:- s13man_upstream('upstream/man/doc2tex', F), use_module(F, []).
:- s13man_upstream('upstream/man/pldoc2tex', F), use_module(F, []).
:- s13man_upstream('upstream/packages/ltx2htm/latex2html', F), use_module(F, [latex2html/2]).
:- use_module(library(help)).
:- use_module(library(pldoc/man_index), []).
:- use_module(library(md5)).
:- use_module(library(readutil)).
:- use_module(library(prolog_source), []).

:- multifile user:file_search_path/2.
:- dynamic user:file_search_path/2.
user:file_search_path(swi_man_packages, '.').

:- s13man_upstream('upstream/packages/paxos/paxos.plx', Plx),
   assertz(s13man_source(Plx)).

s13man_file(File, Length-Sum) :-
    read_file_to_string(File, Text, [encoding(utf8)]),
    string_length(Text, Length),
    md5_hash(Text, Sum, []).

s13man_case(t01, X) :-                          % doc2tex.pl: .plx to .tex
    s13man_source(Plx),
    doc2tex:main([Plx, 'paxos.tex']),
    s13man_file('paxos.tex', X).
s13man_case(t02, X) :-                          % pldoc2tex.pl: the comments of a library to .tex
    pltotex:main(['--out=libpaxos.tex', '--section', 'library(\'paxos\')']),
    s13man_file('libpaxos.tex', X).
s13man_case(t03, X) :-                          % latex2html.pl: .tex to HTML
    latex2html(paxos, [quiet(true)]),
    s13man_file('paxos.html', X).
s13man_case(t04, X) :-                          % the index of the manual pages: this directory's and no other
    prolog_manual_index:clean_man_index,
    prolog_manual_index:index_man_directory('.', [ class(packages), symbolic(swi_man_packages(.)), file_errors(fail) ]),
    findall(o(O, S, Base, At),
            ( prolog_manual_index:manual_object(O0, S, File, packages, At),
              file_base_name(File, Base),
              (   O0 = section(L, Nr, Id, _)
              ->  O = section(L, Nr, Id)
              ;   O = O0
              )
            ),
            X).
s13man_case(t05, X) :-                          % help/1 prints the entry
    set_prolog_flag(help_pager, false),
    with_output_to(string(X), help(paxos_get/1)).
s13man_case(t06, X) :-                          % the section
    with_output_to(string(S), help(section('sec:paxos'))),
    sub_string(S, 0, 200, _, X).
s13man_case(t07, X) :-                          % apropos/1 prints a message
    s13man_messages(apropos(paxos_set), X).

:- dynamic s13man_message/1.
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3.

s13man_messages(Goal, Lines) :-
    setup_call_cleanup(
        asserta((user:message_hook(Term, _, Ls) :- s13man_keep(Term, Ls)), Ref),
        Goal,
        erase(Ref)),
    findall(L, retract(s13man_message(L)), Lines).

s13man_keep(Term, Lines) :-
    Term = help(_),
    assertz(s13man_message(Lines)).

t(Name, Line) :-
    (   catch(s13man_case(Name, X), E, X = ex(E))
    ->  format(atom(Line), "~q", [X])
    ;   Line = no
    ).
