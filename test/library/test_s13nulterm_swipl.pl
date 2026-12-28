% The rows of test_s13nulterm_swipl.jl: a text with a 0 code where the C function takes a 0-terminated string (nul_terminated_text
% of pl-fli.c, 10.1.21), in the kernel and in library(sgml). One program on both sides.
:- use_module(library(sgml)).
:- use_module(library(zip)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% a signal name (PL_get_signum_ex): a text with a 0 code or a character above 0xff is none
t(t01, L) :- r(prolog_alert_signal(Old, 'int\0\'), Old, L).
t(t02, L) :- r(prolog_alert_signal(Old, '\u4e00'), Old, L).
t(t03, L) :- r(prolog_alert_signal(Old, []), Old, L).
t(t04, L) :- r(prolog_alert_signal(Old, nosuch), Old, L).
% locale_create/3 asks without an error flag: the name with a 0 code is looked up as an alias
t(t05, L) :- r(locale_create(_, 'C\0\x', []), made, L).
t(t06, L) :- r(locale_create(_, "C\0\", []), made, L).
t(t07, L) :- r(( locale_create(X, "C", []), locale_property(X, decimal_point(D)) ), D, L).
% an option that is a string (OPT_STRING)
zipped(Options) :-
    tmp_file(zp, F),
    setup_call_cleanup(
        zip_open(F, write, Z, []),
        ( zipper_open_new_file_in_zip(Z, m, S, Options), close(S) ),
        zip_close(Z)),
    delete_file(F).
t(t08, L) :- r(zipped([comment('a\0\b')]), made, L).
t(t09, L) :- r(zipped([extra("\0\")]), made, L).
t(t10, L) :- r(zipped([comment(ab)]), made, L).
% the flag tmp_dir
tmp(Dir, Base) :-
    current_prolog_flag(tmp_dir, Old),
    setup_call_cleanup(
        set_prolog_flag(tmp_dir, Dir),
        ( tmp_file(x, F), file_directory_name(F, Base) ),
        set_prolog_flag(tmp_dir, Old)).
t(t11, L) :- r(tmp('/nosuch\0\dir', B), B, L).
t(t12, L) :- r(tmp('/nosuch', B), B, L).
t(t13, L) :- r(prolog_debug('MSG\0\'), done, L).
t(t14, L) :- r(tty_put("a\0\b", 1), done, L).

% library(sgml)
t(t15, L) :- r(new_dtd('ht\0\ml', _), made, L).
parser(P, Goal) :- setup_call_cleanup(new_sgml_parser(P, []), Goal, free_sgml_parser(P)).
t(t16, L) :- r(parser(P, set_sgml_parser(P, file('a\0\b'))), set, L).
t(t17, L) :- r(parser(P, set_sgml_parser(P, doctype('a\0\b'))), set, L).
t(t18, L) :- r(parser(P, set_sgml_parser(P, xmlns('a\0\b'))), set, L).
t(t19, L) :- r(parser(P, set_sgml_parser(P, xmlns('a\0\b', u))), set, L).
t(t20, L) :- r(parser(P, set_sgml_parser(P, xmlns(a, 'u\0\'))), set, L).
doc(D, Goal) :-
    setup_call_cleanup(
        new_dtd(a, D),
        ( setup_call_cleanup(
              open_dtd(D, [dialect(sgml)], Out),
              write(Out, '<!ELEMENT a - - (#PCDATA)><!ATTLIST a b CDATA #IMPLIED>\
<!ENTITY e "v"><!NOTATION n SYSTEM "s">'),
              close(Out)),
          Goal ),
        free_dtd(D)).
t(t21, L) :- r(doc(D, dtd_property(D, element(a, O, C))), O-C, L).
t(t22, L) :- r(doc(D, dtd_property(D, element('a\0\', O, C))), O-C, L).
t(t23, L) :- r(doc(D, dtd_property(D, attributes('a\0\', As))), As, L).
t(t24, L) :- r(doc(D, dtd_property(D, attribute(a, 'b\0\', T, V))), T-V, L).
t(t25, L) :- r(doc(D, dtd_property(D, attribute(a, b, T, V))), T-V, L).
t(t26, L) :- r(doc(D, dtd_property(D, entity('e\0\', V))), V, L).
t(t27, L) :- r(doc(D, dtd_property(D, entity(e, V))), V, L).
t(t28, L) :- r(doc(D, dtd_property(D, notation('n\0\', V))), V, L).
t(t29, L) :- r(doc(D, dtd_property(D, notation(n, V))), V, L).
t(t30, L) :- r(sgml:sgml_register_catalog_file('a\0\b', start), done, L).
