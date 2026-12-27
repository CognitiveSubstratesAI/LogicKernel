% The rows of test_s13syncb_swipl.jl: t(Name, Line), one answer line per row. What swipl 10.1.21 changed in boot/ (messages,
% license, autoload, init, syspred) and in library/ (prolog_source, edit, git, settings, prolog_jiti), without a foreign library.
:- use_module(library(prolog_source)).
:- use_module(library(edit)).
:- use_module(library(git)).
:- use_module(library(settings)).
:- use_module(library(prolog_jiti)).
:- use_module(library(lists)).

% '$initialise' creates the flag print_write_options that messages.pl reads (t14, t15); the kernel's test starts no toplevel
:- '$toplevel':init_debug_flags.

:- dynamic ran/0, cond_ran/0.
:- discontiguous t/2.

line(Goal, T, L) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(string(S), "~W", [R2, [quoted(true), numbervars(true)]]),
    atom_string(L, S).

% the text of a message and whether mark/0 or mark_portray/2 ran while it was made
text(Lines, S) :-
    with_output_to(string(S), print_message_lines(current_output, '', Lines)).
message(Message, S-Ran) :-
    retractall(ran),
    '$messages':translate_message(Message, Lines, []),
    text(Lines, S),
    ( ran -> Ran = true ; Ran = false ).

mark :- assertz(ran).
mark_portray(_, _) :- mark.

% upstream's tests/core_text/test_messages.pl, unit exception_format (ae5f83641)
t(t01, L) :- line(message(error(format('~@', [user:mark]), _), R), R, L).
t(t02, L) :- line(message(error(format('~W', [x, [portray_goal(user:mark_portray)]]), _), R), R, L).
t(t03, L) :- line(message(unhandled_exception(format('~@', [user:mark])), R), R, L).
t(t04, L) :- line(message(abnormal_thread_completion(g, exception(format('~@', [user:mark]))), R), R, L).
t(t05, L) :- line(message(unhandled_exception(unhandled_exception(format('~@', [user:mark]))), R), R, L).
t(t06, L) :- line(message(error(format('a ~w', [1]), _), R), R, L).
t(t07, L) :- line(message(error(format('~~@ ~w', [x]), _), R), R, L).
t(t08, L) :- line(message(format('~@', [user:mark]), R), R, L).
% the argument of a directive: a character, a star, digits
t(t09, L) :- line(message(unhandled_exception(format('~`@t~5|~w', [x])), R), R, L).
t(t10, L) :- line(message(unhandled_exception(format('~*@', [3, user:mark])), R), R, L).
t(t11, L) :- line(message(unhandled_exception(format('~12@', [user:mark])), R), R, L).
t(t12, L) :- line(message(unhandled_exception(format("a~~~w~n", [b])), R), R, L).
t(t13, L) :- line(message(unhandled_exception(format(f(x), [b])), R), R, L).

% f22d8c51b, 0a0110b20, 25ebf765d, ef5d47a01: messages that are new
t(t14, L) :- line(message(error(representation_error(uint(4294967296)), _), R), R, L).
t(t15, L) :- line(message(error(representation_error(nul_terminated_string("a\000\b")), _), R), R, L).
t(t16, L) :- line(message(error(representation_error(max_arity), _), R), R, L).
t(t17, L) :- line(message(error(syntax_error(encoding('Illegal UTF-8 start')), _), R), R, L).
t(t18, L) :- line(message(gc(done(1000, 20, 0.25, 30000, 40, 50000, 60)), R), R, L).
t(t19, L) :- line(message(gc(minor(1000, 20, 0.25, 30000, 40, 50000, 60)), R), R, L).
t(t20, L) :- line(message(gc(dropped(12345)), R), R, L).
t(t21, L) :- line(message(shift(done(1024, 2048, 4096, 0.001)), R), R, L).

% e8aa20493: license/0
t(t22, L) :- line(findall(I-C, ( member(I, [sleepycat, epl, eplv2, gpl, mit]), license:license(I, C, _) ), Cs), Cs, L).
t(t23, L) :- line(( phrase(( license:copyleft_licenses([epl-[m1]]), license:gpl_conflict(true) ), Ls), text(Ls, S) ), S, L).
t(t24, L) :- line(( phrase(( license:copyleft_licenses([eplv2-[m1, m2]]), license:gpl_conflict(false) ), Ls), text(Ls, S) ), S, L).
t(t25, L) :- line(license:open_category(proprietary), x, L).

% 60321f463: the dialect an autoload/1,2 declaration is resolved in
dialect_in(M, D) :-
    setup_call_cleanup(
        set_prolog_flag(emulated_dialect, sicstus),
        '$autoload':in_module_dialect(M, current_prolog_flag(emulated_dialect, D)),
        set_prolog_flag(emulated_dialect, swi)).
t(t26, L) :- line(dialect_in(lists, D), D, L).
t(t27, L) :- line(dialect_in(system, D), D, L).
t(t28, L) :- line(dialect_in(user, D), D, L).
t(t29, L) :- line(( dialect_in(lists, _), current_prolog_flag(emulated_dialect, D) ), D, L).

% acd73b1ee: no .qlf file is written in system mode
t(t30, L) :- line('$qlf_may_write', x, L).
t(t31, L) :-
    line(setup_call_cleanup(
             set_prolog_flag(access_level, system),
             '$qlf_may_write',
             set_prolog_flag(access_level, user)), x, L).

% b0f79ff79: the portray_goal option of term_string/3 is a goal of the caller's module
s13syncb_m:pg(a, _) :- write(portrayed).
t(t32, L) :- line(@(term_string(f(a, b), S, [portray(true), portray_goal(pg)]), s13syncb_m), S, L).

% 12058a575, 4b9707cf2: prolog_file_directives/3 and prolog_canonical_source/2
t(t33, L) :- line(prolog_source:safe_cond((current_prolog_flag(bounded, false), \+ fail ; true -> true)), x, L).
t(t34, L) :- line(prolog_source:safe_cond((true, assertz(user:cond_ran))), x, L).
t(t35, L) :- line(prolog_source:safe_cond(_), x, L).
t(t36, L) :- line(prolog_source:safe_cond(user:true), x, L).
directives(Text, Ds) :-
    setup_call_cleanup(
        tmp_file_stream(File, Out, [extension(pl)]),
        ( write(Out, Text), close(Out), prolog_file_directives(File, Ds, []) ),
        delete_file(File)).
t(t37, L) :-
    line(( directives(":- if(assertz(user:cond_ran)).\n:- dynamic(a/0).\n:- endif.\n:- dynamic(b/0).\n", Ds),
           ( cond_ran -> R = ran ; R = not_ran ) ), Ds-R, L).
t(t38, L) :- line(directives(":- if(true).\n:- dynamic(a/0).\n:- else.\n:- dynamic(b/0).\n:- endif.\n", Ds), Ds, L).
t(t39, L) :-
    line(( prolog_canonical_source(library('lists.pl'), Id),
           absolute_file_name(library(lists), Abs, [file_type(prolog), access(read)]),
           ( Id == Abs -> R = same ; R = differs ) ), R, L).

% 3eae4be9c: library(edit); 994c03711: library(git)
t(t40, L) :- line(prolog_edit:shell_safe_file('a b.pl', 'a b.pl'), x, L).
t(t41, L) :- line(prolog_edit:shell_safe_file('a"b.pl', 'a"b.pl'), x, L).
t(t42, L) :- line(prolog_edit:shell_safe_file(f, 'a\nb.pl'), x, L).
t(t43, L) :- line(git:git_argument('--upload-pack=x'), x, L).
t(t44, L) :- line(git:git_argument(master), x, L).
t(t45, L) :- line(git:git_argument(f(-)), x, L).

% b42806965: the sandbox reads a setting of the calling module only
t(t46, L) :- line(sandbox:safe_meta(settings:setting(a, _), Cs), Cs, L).
t(t47, L) :- line(sandbox:safe_meta(settings:setting(m:a, _), Cs), Cs, L).
t(t48, L) :- line(sandbox:safe_meta(settings:setting(_, _), Cs), Cs, L).

% 2ca71e9ef: an index as jiti_list/1 shows it
t(t49, L) :-
    line(( jiti_index_columns(_{arguments:[1,2], position:[], buckets:8, speedup:3.5, list:false, realised:true,
                                collisions:0}, C),
           dict_pairs(C, _, Ps) ), Ps, L).
t(t50, L) :-
    line(( jiti_index_columns(_{arguments:[2], position:[1], buckets:8, speedup:3.5, list:true, realised:false,
                                collisions:1}, C),
           dict_pairs(C, _, Ps) ), Ps, L).
