% ORIGINAL: the rows of test_s13xrows_*_swipl.jl: what xpce answers about itself and to calls, one line a row. s13xrows_gen.py runs it
% on swipl (the reference) for the .out files, test/s13xrows_common.jl on the kernel: the same program on both sides. A row is named
% by a key; keys(Section, Chunk, Of, Keys) lists those of one chunk and row(Key, Line) answers one.
:- module(s13xrows_rows, []).
:- use_module(library(pce)).
% named, not left to the autoloader: chain_list/2 is what every list of a class is read with
:- use_module(library(pce_util), [chain_list/2]).
:- use_module(library(lists)).

:- dynamic made/2.
:- discontiguous goal_row/2, no_get/2.

% ---- the text of an answer: addresses and object numbers as N

line_of(Term, Line) :-
    copy_term(Term, Copy),
    numbervars(Copy, 0, _, [singletons(true)]),
    with_output_to(string(S0),
                   write_term(Copy, [quoted(true), numbervars(true), max_depth(12)])),
    string_codes(S0, C0),
    mask(C0, C1),
    atom_codes(Line, C1).

mask([], []).
mask([0'@|T], [0'@,0'N|R]) :-
    T = [D|_], code_type(D, digit), !,
    skip_digits(T, T2),
    mask(T2, R).
mask([0'0,0'x|T], [0'0,0'x,0'N|R]) :-
    T = [D|_], code_type(D, xdigit(_)), !,
    skip_xdigits(T, T2),
    mask(T2, R).
mask([C|T], [C2|R]) :-
    ( C < 32 -> C2 = 0'~ ; C2 = C ),
    mask(T, R).

skip_digits([D|T], R) :- code_type(D, digit), !, skip_digits(T, R).
skip_digits(R, R).
skip_xdigits([D|T], R) :- code_type(D, xdigit(_)), !, skip_xdigits(T, R).
skip_xdigits(R, R).

% describe(+Value, +Depth, -Text): what an answer is, with what a string, a chain or a vector holds
describe(V, _, V) :- var(V), !.
% above 32 bits it is an address (or a time in other units): it differs between two processes
describe(V, _, address) :- integer(V), V > 0xffffffff, !.
describe(V, _, V) :- number(V), !.
describe(V, D, Out) :- blob(V, pce), !,           % an object reference is a blob of this type
    ( catch(get(V, class_name, C), _, fail) -> true ; C = '?' ),
    describe_object(C, V, D, Out).
describe(V, _, V) :- atom(V), !.
describe(V, _, V) :- string(V), !.
describe('@'(A), _, '@'(A)) :- atom(A), !.
describe('@'(I), D, Out) :- !,
    ( catch(get('@'(I), class_name, C), _, fail) -> true ; C = '?' ),
    describe_object(C, '@'(I), D, Out).
describe(T, D, Out) :-
    T =.. [F|As],
    maplist_describe(As, D, Bs),
    Out =.. [F|Bs].

maplist_describe([], _, []).
maplist_describe([A|As], D, [B|Bs]) :- describe(A, D, B), maplist_describe(As, D, Bs).

describe_object(C, Ref, D, obj(C, Body)) :-
    D > 0, object_body(C, Ref, D, Body), !.
describe_object(C, _, _, obj(C)).

object_body(string, R, _, V) :- catch(get(R, value, V), _, fail).
object_body(chain, R, D, L) :-
    catch(chain_list(R, L0), _, fail), D1 is D - 1, first(12, L0, L1), maplist_describe(L1, D1, L).
object_body(vector, R, D, L) :-
    catch(vector_items(R, L0), _, fail), D1 is D - 1, first(12, L0, L1), maplist_describe(L1, D1, L).
object_body(point, R, _, p(X, Y)) :- catch((get(R, x, X), get(R, y, Y)), _, fail).
object_body(size, R, _, s(W, H)) :- catch((get(R, width, W), get(R, height, H)), _, fail).
object_body(area, R, _, a(X, Y, W, H)) :-
    catch((get(R, x, X), get(R, y, Y), get(R, width, W), get(R, height, H)), _, fail).

first(0, _, ['...']) :- !.
first(_, [], []) :- !.
first(N, [H|T], [H|R]) :- N1 is N - 1, first(N1, T, R).

vector_items(V, L) :-
    new(Ch, chain),
    send(V, for_all, message(Ch, append, @arg1)),
    chain_list(Ch, L).

% outcome(:Goal, +Answer, -Outcome): the answer, the failure or the error term
outcome(Goal, Answer, Out) :-
    ( catch(Goal, E, true)
    ->  ( nonvar(E) -> ( E = error(F, _) -> Out = error(F) ; Out = raised(E) )
        ; describe(Answer, 3, D), Out = ok(D)
        )
    ;   Out = false
    ).

% ---- classes

class_names(Sorted) :-
    ( made(classes, Sorted) -> true
    ; new(Ch, chain),
      send(@classes, for_all, message(Ch, append, @arg1)),
      chain_list(Ch, Names),
      sort(Names, Sorted),
      assertz(made(classes, Sorted))
    ).

class_of(Name, Class) :-
    get(@pce, convert, Name, class, Class),
    catch(send(Class, realise), _, true).

chain_of(Class, Sel, List) :-
    ( catch(get(Class, Sel, Ch), _, fail), Ch \== @nil, catch(chain_list(Ch, List), _, fail)
    -> true ; List = [] ).

vector_of(Class, Sel, List) :-
    ( catch(get(Class, Sel, V), _, fail), V \== @nil, catch(vector_items(V, List), _, fail)
    -> true ; List = [] ).

type_name(T, N) :-
    ( T == @nil -> N = '@nil' ; catch(get(T, name, N), _, fail) -> true ; N = '?' ).

method_types(M, Names) :-
    ( catch(get(M, types, V), _, fail), V \== @nil, vector_items(V, Ts)
    -> maplist_type(Ts, Names) ; Names = [] ).

maplist_type([], []).
maplist_type([T|Ts], [N|Ns]) :- type_name(T, N), maplist_type(Ts, Ns).

% ---- section reflection: one row for a class, a variable, a method and a class variable

reflect_items(C, Items) :-
    class_of(C, Class),
    chain_names(Class, send_methods, Sends),
    chain_names(Class, get_methods, Gets),
    chain_names(Class, class_variables, CVs),
    var_names(Class, Vars),
    findall(I, ( I = class
               ; member(N, Vars), I = var(N)
               ; member(N, Sends), I = send(N)
               ; member(N, Gets), I = get(N)
               ; member(N, CVs), I = classvar(N)
               ), Items).

chain_names(Class, Sel, Names) :-
    chain_of(Class, Sel, L),
    findall(N, (member(X, L), catch(get(X, name, N), _, fail)), Ns),
    sort(Ns, Names).

var_names(Class, Names) :-
    vector_of(Class, instance_variables, L),
    findall(N, (member(V, L), V \== @nil, get(V, name, N)), Ns),
    sort(Ns, Names).

find_named(List, Name, X) :- member(X, List), catch(get(X, name, Name), _, fail), !.

slot_value(Obj, Slot, V) :-
    ( catch(get(Obj, slot, Slot, V0), _, fail) -> describe(V0, 2, V) ; V = none ).

reflect(C, class, class(C, super(S), vars(NV), term_names(TN), solid(So))) :-
    class_of(C, Class),
    ( get(Class, super_class, Sup), Sup \== @nil -> get(Sup, name, S) ; S = '@nil' ),
    vector_of(Class, instance_variables, Vs), length(Vs, NV),
    slot_value(Class, term_names, TN),
    slot_value(Class, solid, So).
reflect(C, var(N), var(C, N, type(T), access(A), init(I), group(G))) :-
    class_of(C, Class),
    vector_of(Class, instance_variables, L),
    find_named(L, N, V),
    ( catch(get(V, type, Ty), _, fail) -> type_name(Ty, T) ; T = none ),
    slot_value(V, access, A),
    % the method, not the slot: the slot reads as an address, and so does the method for an alien value
    ( catch(get(V, alloc_value, I0), _, fail)
    -> describe(I0, 2, I)
    ;  I = none ),
    slot_value(V, group, G).
reflect(C, send(N), send(C, N, Types)) :-
    class_of(C, Class),
    chain_of(Class, send_methods, L),
    find_named(L, N, M),
    method_types(M, Types).
reflect(C, get(N), get(C, N, Types, returns(R))) :-
    class_of(C, Class),
    chain_of(Class, get_methods, L),
    find_named(L, N, M),
    method_types(M, Types),
    ( catch(get(M, return_type, RT), _, fail) -> type_name(RT, R) ; R = none ).
reflect(C, classvar(N), classvar(C, N, type(T), default(D))) :-
    class_of(C, Class),
    chain_of(Class, class_variables, L),
    find_named(L, N, V),
    ( catch(get(V, type, Ty), _, fail) -> type_name(Ty, T) ; T = none ),
    slot_value(V, default, D).

% ---- making an object with plain arguments

% classes no row makes, with the reason
no_make(display, 'a screen').
no_make(display_manager, 'a screen').
no_make(pce, 'the one object @pce; its methods end or change the process').
no_make(host, 'the host language: its methods call back and halt').
no_make(process, 'starts a process').
no_make(socket, 'opens a network connection').
no_make(stream, 'abstract; reads and writes').
no_make(stream_socket, 'opens a network connection').
no_make(c_pointer, 'a memory address').
no_make(class, 'making one changes the class table the other rows read').

makeable(C) :- \+ no_make(C, _).

% the initialise method of a class or of the nearest class above it
init_types(Class, Types) :-
    ( catch(get(Class, initialise_method, M), _, fail), M \== @nil
    -> method_types(M, Types)
    ;  Types = [] ).

optional(N) :- sub_atom(N, 0, _, _, '[').

required_args([], []).
required_args([T|Ts], Args) :-
    ( optional(T) -> ( some_required(Ts) -> Args = [@default|R], required_args(Ts, R) ; Args = [] )
    ; sub_atom(T, _, _, 0, '...') -> required_args(Ts, Args)
    ; plain(T, V), Args = [V|R], required_args(Ts, R)
    ).

some_required(Ts) :- member(T, Ts), \+ optional(T), \+ sub_atom(T, _, _, 0, '...'), !.

% plain(+TypeName, -Value): the first candidate the type takes
plain(TypeName, V) :-
    ( catch(get(@pce, convert, TypeName, type, Ty), _, fail),
      candidate(V), catch(send(Ty, validate, V), _, fail)
    -> true
    ;  V = a
    ).

candidate(1).
candidate(a).
candidate(@on).
candidate('abc').
candidate(point(1, 2)).
candidate(size(10, 10)).
candidate(area(0, 0, 10, 10)).
candidate(1.5).
candidate(string(abc)).
candidate(chain).
candidate(box(10, 10)).
candidate(colour(red)).
candidate(message(@prolog, true)).
candidate(tuple(1, 2)).
candidate(vector(1, 2)).
candidate(bitmap(box(10, 10))).
candidate(int).
candidate(box).
candidate(device).
candidate(@nil).
candidate(@default).

make(C, Obj) :-
    makeable(C),
    class_of(C, Class),
    init_types(Class, Types),
    required_args(Types, Args),
    Term =.. [C|Args],
    new(Obj, Term).

% get methods no plain call asks, with the reason
no_get(confirm, 'waits for the user').
no_get(confirm_centered, 'waits for the user').
no_get(prompt, 'waits for the user').
no_get(read_line, 'reads the terminal').
no_get(open_file, 'waits for the user').
no_get(saveFile, 'waits for the user').
no_get(save_file, 'waits for the user').
no_get(paste, 'the clipboard of a screen').
no_get(pasted, 'the clipboard of a screen').
no_get(clipboard, 'the clipboard of a screen').
no_get(selection_owner, 'a screen').
no_get(pointer_location, 'a screen').
no_get(user, 'the machine').
no_get(home, 'the machine').
no_get(hostname, 'the machine').
no_get(pid, 'the process').
no_get(os, 'the machine').
no_get(window_system, 'the machine').
no_get(window_system_version, 'the machine').
no_get(working_directory, 'the machine').
no_get(cwd, 'the machine').
no_get(absolute_path, 'holds the directory the run stands in').
no_get(path, 'holds the directory the run stands in').
no_get(directory, 'holds the directory the run stands in').
no_get(modified, 'a time of a file').
no_get(time, 'the clock').
no_get(date, 'the clock').
no_get(now, 'the clock').
no_get(age, 'the clock').
no_get(cpu_time, 'the clock').
no_get(real_time, 'the clock').
no_get(random, 'a random number').
no_get(object_references, 'a count that depends on what ran before').
no_get(references, 'a count that depends on what ran before').
no_get(core_usage, 'memory use').
no_get(address, 'a memory address').
no_get(c_address, 'a memory address').

% classes that draw with a font of the machine or stand on a screen: their geometry is left out
font_bound(C) :-
    class_of(C, Class),
    super_of(Class, S),
    member(S, [text, dialog_item, text_image, editor, list_browser, dialog, window, frame, font, label_box, menu_bar]), !.

super_of(Class, N) :- get(Class, name, N).
super_of(Class, N) :- get(Class, super_class, S), S \== @nil, super_of(S, N).

geometry(G) :-
    member(G, [x, y, width, height, area, size, position, center, bounding_box, left_side, right_side, top_side, bottom_side,
               corner, ascent, descent, baseline, ex, em, advance, pixel, reference, reference_x, reference_y, column,
               ideal_width, label_width, value_width]).

no_get(object_reference, 'an address').
no_get(display_position, 'no window on a screen: the answer is not initialised memory').

gettable(C, N) :-
    C \== date,                        % a date made with no argument is now: every answer of it is the clock
    \+ no_get(N, _),
    \+ ( geometry(N), font_bound(C) ).

% ---- section objects: an object of each class, then every variable and every get method without arguments

object_items(C, Items) :-
    class_of(C, Class),
    ( makeable(C)
    -> var_names(Class, Vars),
       all_get_methods(Class, Gets0),
       exclude_taken(Gets0, C, Gets),
       findall(I, ( I = new ; member(N, Vars), gettable(C, N), I = slot(N) ; member(N, Gets), I = ask(N) ), Items)
    ;  Items = [skipped]
    ).

exclude_taken([], _, []).
exclude_taken([N|Ns], C, R) :-
    ( gettable(C, N) -> R = [N|R1] ; R = R1 ),
    exclude_taken(Ns, C, R1).

% the get methods without a required argument, of the class and of those above it up to object
all_get_methods(Class, Names) :-
    findall(N, ( super_classes(Class, K), chain_of(K, get_methods, L), member(M, L),
                 method_types(M, Ts), \+ some_required(Ts), get(M, name, N) ), Ns),
    sort(Ns, Names).

super_classes(Class, Class).
super_classes(Class, K) :- get(Class, super_class, S), S \== @nil, super_classes(S, K).

kept_object(C, Obj) :-
    ( made(obj(C), Obj) -> true
    ; make(C, Obj), ( Obj = @R -> catch(send(Obj, lock_object, @on), _, true), assertz(made(obj(C), @R)) ; true )
    ).

object_row(C, skipped, C-skipped(Why)) :- no_make(C, Why).
object_row(C, new, C-new(Out)) :-
    outcome(kept_object(C, O), O, Out).
object_row(C, slot(N), C-slot(N, Out)) :-
    ( catch(kept_object(C, O), _, fail) -> outcome(get(O, slot, N, V), V, Out) ; Out = no_object ).
object_row(C, ask(N), C-get(N, Out)) :-
    ( catch(kept_object(C, O), _, fail) -> outcome(get(O, N, V), V, Out) ; Out = no_object ).

% ---- section calls: every send and get method of a class with valid and with odd arguments

% methods no row calls, with the reason
no_call(N, 'ends, blocks, waits for a screen or the user, or leaves the process') :-
    member(N, [free, done, kill, die, halt, quit, exit, open, open_centered, open_dialog, confirm, confirm_done, confirm_centered,
               run, dispatch, event_loop, synchronise, wait, pause, sleep, shell, system, exec, execute_shell, prompt,
               read_line, grab_pointer, grab_keyboard, focus, bell, flash, unlink, remove, remove_file, rename, delete_file,
               catch_all, manual, help, inspect, edit, show, expose, hide, create, popup, start, stop, attach, message_loop,
               save_file, open_file, saveFile, load, load_file, import, paste, pasted, clipboard, copy_to_clipboard]).

call_items(C, Items) :-
    ( makeable(C)
    -> class_of(C, Class),
       chain_names(Class, send_methods, Sends),
       chain_names(Class, get_methods, Gets),
       findall(I, ( member(K-L, [s-Sends, g-Gets]), member(N, L), \+ no_call(N, _), \+ (K == g, \+ gettable(C, N)),
                    member(Var, [ok, wrong, more, few]), I = call(K, N, Var), args_exist(Class, K, N, Var) ), Items)
    ;  Items = []
    ).

method_of(Class, s, N, M) :- chain_of(Class, send_methods, L), find_named(L, N, M).
method_of(Class, g, N, M) :- chain_of(Class, get_methods, L), find_named(L, N, M).

args_exist(Class, K, N, Var) :-
    method_of(Class, K, N, M),
    method_types(M, Ts),
    ( Var == few -> some_required(Ts)
    ; Var == wrong -> Ts \== []
    ; true ).

call_args(Ts, ok, Args) :- required_args(Ts, Args).
call_args([T|Ts], wrong, [W|R]) :- !,
    wrong_value(T, W),
    required_args(Ts, R).
call_args(Ts, more, Args) :-
    required_args(Ts, A0),
    length(Ts, Max), length(A0, Len), Pad is Max - Len,
    length(P, Pad), maplist_default(P),
    append([A0, P, [1]], Args).
call_args(Ts, few, Args) :-
    required_args(Ts, A0),
    append(Args, [_], A0).

maplist_default([]).
maplist_default([@default|T]) :- maplist_default(T).

wrong_value(TypeName, W) :-
    ( catch(get(@pce, convert, TypeName, type, Ty), _, fail),
      member(W, [no_such_value_here, point(1, 2), @nil, 1.5, -1, @on]),
      \+ catch(send(Ty, validate, W), _, fail)
    -> true
    ;  W = point(3, 4)
    ).

% the receiver of a call is a new object each time; the answer of a get is described
call_row(C, call(K, N, Var), C-K-N-Var-Out) :-
    class_of(C, Class),
    method_of(Class, K, N, M),
    method_types(M, Ts),
    ( call_args(Ts, Var, Args) -> true ; Args = [] ),
    ( catch(make(C, O), _, fail)
    -> Sel =.. [N|Args],
       ( K == s -> outcome(send(O, Sel), sent, Out) ; outcome(get(O, Sel, V), V, Out) )
    ;  Out = no_object
    ).

% ---- section goals: text, regex, chains, tables, sheets, dates, colours, geometry, vector output, save and load

goal_keys(Keys) :- findall(K, goal_row(K, _), Keys).

goal(Key, Out) :-
    goal_row(Key, G-R), !,
    outcome(G, R, Out).

% text buffers and strings
goal_row(string_size, (new(S, string('hello world')), get(S, size, R))-R).
goal_row(string_sub, (new(S, string('hello world')), get(S, sub, 0, 5, R))-R).
goal_row(string_sub_back, (new(S, string('hello world')), get(S, sub, 5, 0, R))-R).
goal_row(string_format, (new(S, string('%s=%d', a, 42)), get(S, value, R))-R).
goal_row(string_format_float, (new(S, string('%.3f|%5.1e|%g', 3.14159, 12345.678, 1.0e20)), get(S, value, R))-R).
goal_row(string_format_pad, (new(S, string('%-6s|%06d|%+d|%x|%o|%c', ab, 42, 7, 255, 8, 65)), get(S, value, R))-R).
goal_row(string_format_missing, (new(S, string('%s and %s', a)), get(S, value, R))-R).
goal_row(string_insert, (new(S, string(abc)), send(S, insert, 1, 'XY'), get(S, value, R))-R).
goal_row(string_delete, (new(S, string(abcdef)), send(S, delete, 1, 2), get(S, value, R))-R).
goal_row(string_translate, (new(S, string('a.b.c')), send(S, translate, 0'., 0'/), get(S, value, R))-R).
goal_row(string_upcase, (new(S, string('MiXed')), send(S, upcase), get(S, value, R))-R).
goal_row(string_downcase, (new(S, string('MiXed')), send(S, downcase), get(S, value, R))-R).
goal_row(string_capitalise, (new(S, string('hELLO wORLD')), send(S, capitalise), get(S, value, R))-R).
goal_row(string_strip, (new(S, string('  a b  ')), send(S, strip), get(S, value, R))-R).
goal_row(string_strip_leading, (new(S, string('  a b  ')), send(S, strip, leading), get(S, value, R))-R).
goal_row(string_append, (new(S, string(ab)), send(S, append, cd), get(S, value, R))-R).
goal_row(string_prepend, (new(S, string(ab)), send(S, prepend, cd), get(S, value, R))-R).
goal_row(string_truncate, (new(S, string(abcdef)), send(S, truncate, 3), get(S, value, R))-R).
goal_row(string_character, (new(S, string(abc)), get(S, character, 1, R))-R).
goal_row(string_index, (new(S, string(abcabc)), get(S, index, 0'c, R))-R).
goal_row(string_rindex, (new(S, string(abcabc)), get(S, rindex, 0'c, R))-R).
goal_row(string_compare, (new(S, string(abc)), get(S, compare, abd, R))-R).
goal_row(string_compare_case, (new(S, string(abc)), get(S, compare, 'ABC', @on, R))-R).
goal_row(string_equal_nocase, (new(S, string(abc)), send(S, equal, 'ABC', @on))-yes).
goal_row(string_prefix, (new(S, string(abcdef)), send(S, prefix, abc))-yes).
goal_row(string_suffix_no, (new(S, string(abcdef)), send(S, suffix, abc))-yes).
goal_row(string_wide, (new(S, string('αβγ€')), get(S, size, N), get(S, sub, 1, 3, Sub))-(N-Sub)).
goal_row(string_split, (new(S, string('a,b,,c')), get(S, split, ',', C), chain_list(C, L), strings(L, R))-R).
goal_row(number_add, (new(N, number(5)), send(N, plus, 3), get(N, value, R))-R).
goal_row(number_times_overflow, (new(N, number(1000000000)), send(N, times, 1000000000), get(N, value, R))-R).
goal_row(number_divide_zero, (new(N, number(5)), send(N, divide, 0), get(N, value, R))-R).
goal_row(real_print, (new(N, real(2.5)), send(N, times, 3), get(N, value, R))-R).
goal_row(list_bad_element, (get(@pce, convert, [a, @s13xrows_no_such_object], chain, R))-R).
goal_row(name_convert, (get(@pce, convert, 'foo bar', name, R))-R).
goal_row(name_capitalise, (get(string('hello_world'), capitalise, R))-R).

% regex
goal_row(regex_match, (new(Re, regex('a+b')), send(Re, match, aaab))-yes).
goal_row(regex_nomatch, (new(Re, regex('^b')), send(Re, match, ab))-yes).
goal_row(regex_registers, (new(Re, regex('([0-9]+)-([0-9]+)')), send(Re, match, '10-25'),
                           get(Re, register_value, '10-25', 1, name, A), get(Re, register_value, '10-25', 2, int, B))-(A-B)).
goal_row(regex_register_start, (new(Re, regex('(b+)')), send(Re, search, abbbc), get(Re, register_start, 1, A),
                                get(Re, register_end, 1, B), get(Re, register_size, 1, C))-[A, B, C]).
goal_row(regex_search, (new(Re, regex(bc)), get(Re, search, abcabc, R))-R).
goal_row(regex_search_from, (new(Re, regex(bc)), get(Re, search, abcabc, 2, R))-R).
goal_row(regex_search_back, (new(Re, regex(bc)), get(Re, search, abcabc, 6, 0, R))-R).
goal_row(regex_ignore_case, (new(Re, regex('ABC', @off)), send(Re, match, abc))-yes).
goal_row(regex_replace, (new(S, string('a1b22c')), new(Re, regex('[0-9]+')), send(Re, for_all, S, message(Re, replace, S, '#')),
                         get(S, value, R))-R).
goal_row(regex_replace_group, (new(S, string('key=value')), new(Re, regex('(\\w+)=(\\w+)')), send(Re, search, S),
                               send(Re, replace, S, '\\2=\\1'), get(S, value, R))-R).
goal_row(regex_bad, (new(Re, regex('(')), send(Re, match, a))-yes).
goal_row(regex_quantifier, (new(Re, regex('x{2,3}')), get(Re, search, axxxxb, R))-R).
goal_row(regex_class, (new(Re, regex('[[:alpha:]]+')), send(Re, search, '12abc34'), get(Re, register_value, '12abc34', 0, name, R))-R).
goal_row(regex_word, (new(Re, regex('\\<foo\\>')), send(Re, search, 'a foo b'))-yes).

% chains
goal_row(chain_new, (new(C, chain(a, b, c)), chain_list(C, R))-R).
goal_row(chain_append, (new(C, chain(a)), send(C, append, b), send(C, prepend, z), chain_list(C, R))-R).
goal_row(chain_insert_after, (new(C, chain(a, c)), send(C, insert_after, b, a), chain_list(C, R))-R).
goal_row(chain_insert_before, (new(C, chain(a, c)), send(C, insert_before, b, c), chain_list(C, R))-R).
goal_row(chain_delete, (new(C, chain(a, b, c)), send(C, delete, b), chain_list(C, R))-R).
goal_row(chain_delete_absent, (new(C, chain(a)), send(C, delete, q))-yes).
goal_row(chain_delete_all, (new(C, chain(a, b, a)), send(C, delete_all, a), chain_list(C, R))-R).
goal_row(chain_member, (new(C, chain(a, b)), send(C, member, b))-yes).
goal_row(chain_index, (new(C, chain(a, b, c)), get(C, index, c, R))-R).
goal_row(chain_nth1, (new(C, chain(a, b, c)), get(C, nth1, 2, R))-R).
goal_row(chain_nth0, (new(C, chain(a, b, c)), get(C, nth0, 0, R))-R).
goal_row(chain_nth_out, (new(C, chain(a)), get(C, nth1, 5, R))-R).
goal_row(chain_head_tail, (new(C, chain(a, b, c)), get(C, head, H), get(C, tail, T))-(H-T)).
goal_row(chain_reverse, (new(C, chain(1, 2, 3)), send(C, reverse), chain_list(C, R))-R).
goal_row(chain_sort, (new(C, chain(c, a, b, a)), send(C, sort, ?(@arg1, compare, @arg2)), chain_list(C, R))-R).
goal_row(chain_sort_unique, (new(C, chain(c, a, b, a)), send(C, sort, ?(@arg1, compare, @arg2), @on), chain_list(C, R))-R).
goal_row(chain_sort_numbers, (new(C, chain(3, 1, 2)), send(C, sort, ?(@arg1, compare, @arg2)), chain_list(C, R))-R).
goal_row(chain_map, (new(C, chain(a, b)), get(C, map, ?(@arg1, upcase), M), chain_list(M, R))-R).
goal_row(chain_find, (new(C, chain(1, 2, 3)), get(C, find, @arg1 > 1, R))-R).
goal_row(chain_find_all, (new(C, chain(1, 2, 3)), get(C, find_all, @arg1 > 1, F), chain_list(F, R))-R).
goal_row(chain_for_all, (new(C, chain(1, 2, 3)), new(N, number(0)), send(C, for_all, message(N, plus, @arg1)), get(N, value, R))-R).
goal_row(chain_for_all_delete, (new(C, chain(a, b, c)), send(C, for_all, message(C, delete, @arg1)), chain_list(C, R))-R).
goal_row(chain_merge, (new(C, chain(a)), send(C, merge, chain(b, c)), chain_list(C, R))-R).
goal_row(chain_subtract, (new(C, chain(a, b, c)), send(C, subtract, chain(b)), chain_list(C, R))-R).
goal_row(chain_intersection, (new(C, chain(a, b, c)), get(C, intersection, chain(c, b), I), chain_list(I, R))-R).
goal_row(chain_union, (new(C, chain(a, b)), get(C, union, chain(c, b), I), chain_list(I, R))-R).
goal_row(chain_size_empty, (new(C, chain), get(C, size, N), send(C, empty))-N).

% hash tables, sheets, vectors, tuples
goal_row(hash_member, (new(H, hash_table), send(H, append, k, v), get(H, member, k, R))-R).
goal_row(hash_missing, (new(H, hash_table), get(H, member, k, R))-R).
goal_row(hash_replace, (new(H, hash_table), send(H, append, k, 1), send(H, append, k, 2), get(H, member, k, R), get(H, size, N))-(R-N)).
goal_row(hash_delete, (new(H, hash_table), send(H, append, k, 1), send(H, delete, k), get(H, size, R))-R).
goal_row(hash_many, (new(H, hash_table), forall(between(1, 200, I), send(H, append, I, I)), get(H, size, R), get(H, member, 137, V))-(R-V)).
goal_row(hash_for_all, (new(H, hash_table), send(H, append, a, 1), send(H, append, b, 2), new(N, number(0)),
                        send(H, for_all, message(N, plus, @arg2)), get(N, value, R))-R).
goal_row(sheet_value, (new(S, sheet(attribute(a, 1), attribute(b, 2))), get(S, value, b, R))-R).
goal_row(sheet_set, (new(S, sheet), send(S, value, x, 5), send(S, value, x, 6), get(S, value, x, R))-R).
goal_row(sheet_missing, (new(S, sheet), get(S, value, q, R))-R).
goal_row(sheet_delete, (new(S, sheet(attribute(a, 1))), send(S, delete, a), get(S, value, a, R))-R).
goal_row(sheet_members, (new(S, sheet(attribute(a, 1), attribute(b, 2))), new(C, chain),
                         send(S, for_all, message(C, append, @arg1?name)), chain_list(C, R))-R).
goal_row(vector_new, (new(V, vector(a, b, c)), get(V, element, 2, E), get(V, size, N))-(E-N)).
goal_row(vector_fill, (new(V, vector), send(V, element, 3, x), get(V, size, N), get(V, lowest_index, L))-(N-L)).
goal_row(vector_below, (new(V, vector(a)), send(V, element, -1, z), get(V, lowest_index, L), get(V, size, N))-(L-N)).
goal_row(vector_out, (new(V, vector(a)), get(V, element, 7, R))-R).
goal_row(tuple, (new(T, tuple(a, 1)), get(T, first, F), get(T, second, S))-(F-S)).
goal_row(code_if, (new(N, number(0)), send(if(3 > 2, message(N, value, 1), message(N, value, 2)), execute), get(N, value, R))-R).
goal_row(code_and_fail, (send(and(message(@prolog, fail), message(@prolog, true)), execute))-yes).
goal_row(code_or, (send(or(message(@prolog, fail), message(@prolog, true)), execute))-yes).
goal_row(code_not, (send(not(message(@prolog, fail)), execute))-yes).
goal_row(code_while, (new(N, number(0)), send(while(N < 5, message(N, plus, 1)), execute), get(N, value, R))-R).
goal_row(code_quote_var, (new(V, var), send(assign(V, 7), execute), get(V, '_value', R))-R).

% dates (the run sets TZ to UTC)
goal_row(date_string, (new(D, date('1 January 2020 12:00:00')), get(D, year, Y), get(D, month, M), get(D, day, Dd),
                       get(D, hour, H))-[Y, M, Dd, H]).
goal_row(date_parts, (new(D, date), send(D, date, 30, 15, 12, 29, 2, 2020), get(D, posix_value, R))-R).
goal_row(date_posix, (new(D, date), send(D, posix_value, 1000000000), get(D, value, R))-R).
goal_row(date_iso, (new(D, date), send(D, posix_value, 0), get(D, print_name, R))-R).
goal_row(date_week_day, (new(D, date('2 March 2021')), get(D, week_day, R))-R).
goal_row(date_year_day, (new(D, date('31 December 2020')), get(D, year_day, R))-R).
goal_row(date_advance, (new(D, date('28 February 2020')), send(D, advance, 1, day), get(D, day, Dd), get(D, month, M))-(Dd-M)).
goal_row(date_advance_month, (new(D, date('31 January 2021')), send(D, advance, 1, month), get(D, day, Dd), get(D, month, M))-(Dd-M)).
goal_row(date_difference, (new(A, date('1 January 2021')), new(B, date('2 January 2021')), get(A, difference, B, hour, R))-R).
goal_row(date_bad, (new(D, date('not a date')), get(D, year, R))-R).

% colours
goal_row(colour_named_red, (new(C, colour(red)), get(C, red, R), get(C, green, G), get(C, blue, B))-[R, G, B]).
goal_row(colour_named_case, (new(C, colour('Dark Slate Grey')), get(C, red, R), get(C, green, G))-[R, G]).
goal_row(colour_hex, (new(C, colour('#336699')), get(C, red, R), get(C, green, G), get(C, blue, B))-[R, G, B]).
goal_row(colour_rgb, (new(C, colour(@default, 255, 128, 0)), get(C, name, N), get(C, hue, H), get(C, saturation, S),
                      get(C, brightness, Br))-[N, H, S, Br]).
goal_row(colour_hsv, (new(C, colour(@default, 120, 100, 50, hsv)), get(C, red, R), get(C, green, G), get(C, blue, B))-[R, G, B]).
goal_row(colour_unknown, (new(C, colour(no_such_colour)), get(C, red, R))-R).
goal_row(colour_intensity, (new(C, colour(yellow)), get(C, intensity, R))-R).
goal_row(colour_hilite, (new(C, colour(gray50)), get(C, hilite, H), get(H, red, R))-R).
goal_row(colour_reduce, (new(C, colour(gray50)), get(C, reduce, H), get(H, red, R))-R).
% the last digit is that of the C library's cbrt() (red-gray), sin() and atan2() (red-green)
goal_row(colour_distance, (new(R, colour(red)), new(G, colour(@default, 127, 127, 127)), new(V, colour(@default, 0, 255, 0)),
                           get(R, distance, G, D1), get(R, distance, V, D2), get(V, distance, colour(yellow), D3))-[D1, D2, D3]).

% geometry of figures without text
goal_row(point_plus, (new(P, point(3, 4)), send(P, plus, point(1, 1)), get(P, x, X), get(P, y, Y))-(X-Y)).
goal_row(point_distance, (new(P, point(0, 0)), get(P, distance, point(3, 4), R))-R).
goal_row(area_normalise, (new(A, area(10, 20, -5, 3)), send(A, normalise), get(A, x, X), get(A, width, W))-(X-W)).
goal_row(area_union, (new(A, area(0, 0, 5, 5)), send(A, union, area(10, 10, 5, 5)), get(A, width, W), get(A, height, H))-(W-H)).
goal_row(area_intersection, (new(A, area(0, 0, 10, 10)), get(A, intersection, area(5, 5, 10, 10), I), get(I, width, W))-W).
goal_row(area_overlap_no, (new(A, area(0, 0, 1, 1)), send(A, overlap, area(5, 5, 1, 1)))-yes).
goal_row(area_orientation, (new(A, area(0, 0, -5, 5)), get(A, orientation, R))-R).
goal_row(area_measure, (new(A, area(0, 0, 3, 4)), get(A, measure, R))-R).
goal_row(box_area, (new(B, box(30, 20)), send(B, set, 5, 6), box_of(B, R))-R).
goal_row(device_bounding, (new(D, device), send(D, display, box(10, 10), point(5, 5)), send(D, display, box(10, 10), point(30, 40)),
                           box_of(D, R))-R).
goal_row(device_move, (new(D, device), send(D, display, box(10, 10)), send(D, position, point(100, 100)), box_of(D, R))-R).
goal_row(circle_area, (new(C, circle(20)), send(C, center, point(50, 50)), box_of(C, R))-R).
goal_row(ellipse_area, (new(E, ellipse(20, 10)), box_of(E, R))-R).
goal_row(line_area, (new(L, line(10, 10, 40, 30)), box_of(L, R))-R).
goal_row(line_length, (new(L, line(0, 0, 3, 4)), get(L, length, R))-R).
goal_row(path_points, (new(P, path), send(P, append, point(0, 0)), send(P, append, point(10, 5)), send(P, append, point(4, 12)),
                       box_of(P, R))-R).
goal_row(arc_area, (new(A, arc(20, 0, 90)), box_of(A, R))-R).
goal_row(bezier_area, (new(B, bezier_curve(point(0, 0), point(10, 20), point(20, 0))), box_of(B, R))-R).
goal_row(line_arrows, (new(L, line(0, 0, 50, 0)), send(L, arrows, both), get(L, arrows, R))-R).
goal_row(pen_dash, (new(B, box(10, 10)), send(B, pen, 3), send(B, texture, dashed), send(B, radius, 4), get(B, texture, T),
                    box_of(B, R))-(T-R)).
goal_row(node_tree, (new(T, tree(node(box(10, 10)))), get(T, root, Root), send(Root, son, node(box(20, 10))),
                     send(Root, son, node(box(30, 10))), send(T, layout), get(Root, sons, S), chain_list(S, L), nodes(L, R))-R).

% layout of a device with boxes: tables (dialog items draw text, so these hold boxes only)
goal_row(table_two, (new(D, device), new(T, table), send(D, layout_manager, T), send(T, append, box(10, 10)),
                     send(T, append, box(30, 20)), send(T, next_row), send(T, append, box(5, 40)), send(T, append, box(5, 5)),
                     send(D, layout), children(D, R))-R).
goal_row(table_spacing, (new(D, device), new(T, table), send(D, layout_manager, T), send(T, cell_spacing, size(7, 3)),
                         send(T, cell_padding, size(0, 0)), send(T, append, box(10, 10)), send(T, append, box(10, 10)),
                         send(T, next_row), send(T, append, box(10, 10)), send(D, layout), children(D, R))-R).
goal_row(table_span, (new(D, device), new(T, table), send(D, layout_manager, T), new(C, table_cell(box(50, 10), @default, @default)),
                      send(C, col_span, 2), send(T, append, C), send(T, next_row), send(T, append, box(10, 10)),
                      send(T, append, box(10, 10)), send(D, layout), children(D, R))-R).
goal_row(table_align, (new(D, device), new(T, table), send(D, layout_manager, T), new(C, table_cell(box(5, 5), right, bottom)),
                       send(T, append, box(40, 40)), send(T, next_row), send(T, append, C), send(D, layout), children(D, R))-R).
goal_row(dialog_boxes, (new(D, dialog), send(D, append, box(20, 20)), send(D, append, box(20, 20), right),
                        send(D, append, box(40, 10), below), send(D, layout), children(D, R))-R).
goal_row(dialog_gap, (new(D, dialog), send(D, gap, size(3, 5)), send(D, border, size(2, 2)), send(D, append, box(20, 20)),
                      send(D, append, box(20, 20)), send(D, layout), children(D, R))-R).
goal_row(format_device, (new(D, device), send(D, format, new(F, format(horizontal, 2, @on))), send(F, column_sep, 4),
                         send(D, display, box(10, 10)), send(D, display, box(20, 10)), send(D, display, box(10, 30)),
                         children(D, R))-R).

% vector output of plain figures (postscript is asked too: the answer of the reference says whether it exists)
goal_row(postscript_get, (new(B, box(20, 10)), get(B, postscript, R))-R).
goal_row(postscript_send, (new(B, box(20, 10)), send(B, postscript, file('s13x.ps')))-yes).
goal_row(svg_box, (new(D, device), send(D, display, box(20, 10)), send(D, svg, file('s13x.svg')), svg_shape('s13x.svg', R))-R).
goal_row(svg_figures, (new(D, device), send(D, display, circle(20), point(5, 5)), send(D, display, line(0, 0, 30, 30)),
                       send(D, svg, file('s13y.svg')), svg_shape('s13y.svg', R))-R).
goal_row(pdf_box, (new(D, device), send(D, display, box(20, 10)), send(D, pdf, file('s13x.pdf')),
                   exists_file('s13x.pdf'))-yes).

% object save and load
goal_row(save_chain, (new(C, chain(a, 1, 2.5, string(text))), save_load(C, L), describe(L, 3, R))-R).
goal_row(save_point, (save_load(point(3, 4), P), describe(P, 3, R))-R).
goal_row(save_sheet, (new(S, sheet(attribute(a, 1))), save_load(S, L), get(L, value, a, R))-R).
goal_row(save_nested, (new(C, chain(chain(x), vector(y, z), area(1, 2, 3, 4))), save_load(C, L), describe(L, 4, R))-R).
goal_row(save_shared, (new(P, point(1, 1)), new(C, chain(P, P)), save_load(C, L), get(L, head, H), get(L, tail, T),
                       (H == T -> R = shared ; R = copied))-R).
goal_row(save_device, (new(D, device), send(D, display, box(10, 20), point(1, 2)), save_load(D, L), box_of(L, R))-R).
goal_row(load_missing, (new(F, file('no_such_file')), get(F, object, O))-O).
goal_row(load_not_object, (save_text('s13x.txt', 'plain text'), new(F, file('s13x.txt')), get(F, object, O))-O).
goal_row(object_clone, (new(C, chain(point(1, 2))), get(C, clone, D), get(D, head, P), get(P, y, R))-R).

strings(L, R) :- findall(V, (member(S, L), get(S, value, V)), R).
box_of(G, a(X, Y, W, H)) :- get(G, x, X), get(G, y, Y), get(G, width, W), get(G, height, H).
children(D, R) :- get(D, graphicals, C), chain_list(C, L), findall(B, (member(G, L), box_of(G, B)), R).
nodes(L, R) :- findall(P, (member(N, L), get(N, image, I), box_of(I, P)), R).
save_load(Obj, Loaded) :-
    new(F, file('s13x.obj')), send(Obj, save_in_file, F), get(F, object, Loaded).
save_text(Name, Text) :-
    setup_call_cleanup(open(Name, write, S), write(S, Text), close(S)).
% the size of an svg picture and the number of its paths: the rest of the text follows the version of cairo
svg_shape(File, shape(W, H, Paths)) :-
    setup_call_cleanup(open(File, read, S, [encoding(utf8)]), read_string(S, _, Text), close(S)),
    attribute_of(Text, 'width="', W), attribute_of(Text, 'height="', H),
    findall(x, sub_string(Text, _, _, _, "<path"), Xs), length(Xs, Paths).
attribute_of(Text, Tag, V) :-
    ( sub_string(Text, B, L, _, Tag)
    -> Start is B + L, sub_string(Text, Start, _, 0, Rest), split_string(Rest, "\"", "", [V|_])
    ;  V = none ).

% ---- the rows of a section and chunk, and one row

section_keys(Section, K, Of, Keys) :-
    ( Section == goals -> goal_keys(Gs), findall(g(G), member(G, Gs), Keys0)
    ; class_names(Cs),
      findall(Key, ( nth0(I, Cs, C), I mod Of =:= K - 1, section_key(Section, C, Key) ), Keys0)
    ),
    maplist_key(Keys0, Keys).

maplist_key([], []).
maplist_key([T|Ts], [A|As]) :- term_to_atom(T, A), maplist_key(Ts, As).

section_key(reflect, C, r(C, I)) :- reflect_items(C, Is), member(I, Is).
section_key(objects, C, o(C, I)) :- object_items(C, Is), member(I, Is).
section_key(calls, C, c(C, I)) :- call_items(C, Is), member(I, Is).

answer(r(C, I), R) :- reflect(C, I, R0), !, describe(R0, 2, R).
answer(o(C, I), R) :- object_row(C, I, R).
answer(c(C, I), R) :- call_row(C, I, R).
answer(g(G), R) :- goal(G, R).

row(KeyAtom, Line) :-
    term_to_atom(Key, KeyAtom),
    ( catch(answer(Key, R0), E, true) -> ( var(E) -> R = R0 ; ( E = error(F, _) -> R = raised(F) ; R = raised(E) ) )
    ; R = no_answer ),
    line_of(R, Line).
