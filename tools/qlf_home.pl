% ORIGINAL: compiles the home tree's library to .qlf files, as swipl's INSTALL_QLF target does (src/CMakeLists.txt:380-394 runs
% qlf_make/0). qlf_home/1 is the body of qlf_make/0 (library/prolog_qlfmake.pl) with one difference: the files are the ones an
% installation of swipl holds as .qlf (tools/swipl_qlf_files.txt), not every .pl of the tree: our ext/ directories are links to
% whole packages, their tests included, which upstream does not install.
% A listed file whose .pl is not in the home is printed as `missing: <file>`.

:- use_module(library(prolog_qlfmake)).
:- use_module(library(readutil)).

qlf_home(ListFile) :-
    set_prolog_flag(optimise, true),
    set_prolog_flag(optimise_debug, true),
    prolog_qlfmake:preload(library(apply_macros), []),
    prolog_qlfmake:preload_pldoc,
    prolog_qlfmake:qmake_aggregates,
    listed_files(ListFile, Files),
    include(prolog_qlfmake:qlf_needs_rebuild, Files, Rebuild),
    prolog_qlfmake:qcompile_files(Rebuild).

listed_files(ListFile, Files) :-
    current_prolog_flag(home, Home),
    setup_call_cleanup(
        open(ListFile, read, In),
        read_string(In, _, Text),
        close(In)),
    split_string(Text, "\n", "", Lines),
    findall(Pl, ( member(Line, Lines), Line \== "", listed_pl(Home, Line, Pl) ), Files).

listed_pl(Home, Line, Pl) :-
    string_concat(Base, ".qlf", Line),
    atomic_list_concat([Home, '/', Base, '.pl'], Pl0),
    (   exists_file(Pl0)
    ->  Pl = Pl0
    ;   format("missing: ~w.pl~n", [Base]),
        fail
    ).
