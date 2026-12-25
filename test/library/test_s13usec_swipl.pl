% The rows of test_s13usec_swipl.jl: library(unicode_security) (packages/utf8proc/unicode_security.pl over
% unicode_security4pl.c). One program on both sides; each row prints its own answer.
:- use_module(library(unicode_security)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(F, _), R0 = ex(F)),
    copy_term(R0, R),
    numbervars(R, 0, _),
    format(atom(Line), "~W", [R, [quoted(true), numbervars(true)]]).

t(t001, L) :- r((unicode_script(0'A, S)), S, L).
t(t002, L) :- r((unicode_script(0'a, S)), S, L).
t(t003, L) :- r((unicode_script(0'0, S)), S, L).
t(t004, L) :- r((unicode_script(0x3b1, S)), S, L).
t(t005, L) :- r((unicode_script(0x430, S)), S, L).
t(t006, L) :- r((unicode_script(0x4e00, S)), S, L).
t(t007, L) :- r((unicode_script(0x3042, S)), S, L).
t(t008, L) :- r((unicode_script(0xac00, S)), S, L).
t(t009, L) :- r((unicode_script(0x300, S)), S, L).
t(t010, L) :- r((unicode_script(0x10ffff, S)), S, L).
t(t011, L) :- r((unicode_script(0x378, S)), S, L).
t(t012, L) :- r((unicode_script(0x1f600, S)), S, L).
t(t013, L) :- r((unicode_script(0x0, S)), S, L).
t(t014, L) :- r((unicode_script(-1, S)), S, L).
t(t015, L) :- r((unicode_script(0x110000, S)), S, L).
t(t016, L) :- r((unicode_script(a, S)), S, L).
t(t017, L) :- r((unicode_script(_, S)), S, L).
t(t018, L) :- r((unicode_script(0x100000000, S)), S, L).
t(t019, L) :- r((unicode_script(0'A, latin)), x, L).
t(t020, L) :- r((unicode_script(0'A, greek)), x, L).
t(t021, L) :- r((unicode_script_extensions(0'A, S)), S, L).
t(t022, L) :- r((unicode_script_extensions(0x640, S)), S, L).
t(t023, L) :- r((unicode_script_extensions(0x30fc, S)), S, L).
t(t024, L) :- r((unicode_script_extensions(0x951, S)), S, L).
t(t025, L) :- r((unicode_script_extensions(0x3001, S)), S, L).
t(t026, L) :- r((unicode_script_extensions(0x10ffff, S)), S, L).
t(t027, L) :- r((unicode_script_extensions(0x1cf4, S)), S, L).
t(t028, L) :- r((unicode_script_extensions(0x20, S)), S, L).
t(t029, L) :- r((unicode_script_extensions(0x378, S)), S, L).
t(t030, L) :- r((unicode_script_extensions(-1, S)), S, L).
t(t031, L) :- r((unicode_script_extensions(x, S)), S, L).
t(t032, L) :- r((unicode_script_extensions(0x640, [adlam|T])), T, L).
t(t033, L) :- r((unicode_script_extensions(0'A, [latin])), x, L).
t(t034, L) :- r((unicode_identifier_status(0'A, S)), S, L).
t(t035, L) :- r((unicode_identifier_status(0'_, S)), S, L).
t(t036, L) :- r((unicode_identifier_status(0' , S)), S, L).
t(t037, L) :- r((unicode_identifier_status(0x3b1, S)), S, L).
t(t038, L) :- r((unicode_identifier_status(0x2160, S)), S, L).
t(t039, L) :- r((unicode_identifier_status(0xfdfa, S)), S, L).
t(t040, L) :- r((unicode_identifier_status(-1, S)), S, L).
t(t041, L) :- r((unicode_identifier_status(0x110000, S)), S, L).
t(t042, L) :- r((unicode_identifier_status(foo, S)), S, L).
t(t043, L) :- r((unicode_identifier_status(0'A, restricted)), x, L).
t(t044, L) :- r((unicode_identifier_type(0'A, T)), T, L).
t(t045, L) :- r((unicode_identifier_type(0'_, T)), T, L).
t(t046, L) :- r((unicode_identifier_type(0xad, T)), T, L).
t(t047, L) :- r((unicode_identifier_type(0x2160, T)), T, L).
t(t048, L) :- r((unicode_identifier_type(0x1680, T)), T, L).
t(t049, L) :- r((unicode_identifier_type(0x5c6, T)), T, L).
t(t050, L) :- r((unicode_identifier_type(0x3b1, T)), T, L).
t(t051, L) :- r((unicode_identifier_type(0x1c4, T)), T, L).
t(t052, L) :- r((unicode_identifier_type(0x378, T)), T, L).
t(t053, L) :- r((unicode_identifier_type(0xe000, T)), T, L).
t(t054, L) :- r((unicode_identifier_type(-1, T)), T, L).
t(t055, L) :- r((unicode_identifier_type(0x110000, T)), T, L).
t(t056, L) :- r((unicode_identifier_type(0xfdfa, T)), T, L).
t(t057, L) :- r((unicode_identifier_type(0x200d, T)), T, L).
t(t058, L) :- r((unicode_identifier_type(0x19b0, T)), T, L).
t(t059, L) :- r((unicode_identifier_type(1.5, T)), T, L).
t(t060, L) :- r((unicode_identifier_type(384, T)), T, L).
t(t061, L) :- r((unicode_identifier_type(276, T)), T, L).
t(t062, L) :- r((unicode_identifier_type(329, T)), T, L).
t(t063, L) :- r((unicode_identifier_type(39, T)), T, L).
t(t064, L) :- r(((unicode_skeleton(paypal, S), atom_codes(S, Cs))), Cs, L).
t(t065, L) :- r(((unicode_skeleton('', S), atom_codes(S, Cs))), Cs, L).
t(t066, L) :- r(((unicode_skeleton('\x430\pple', S), atom_codes(S, Cs))), Cs, L).
t(t067, L) :- r(((unicode_skeleton('\x3A1\', S), atom_codes(S, Cs))), Cs, L).
t(t068, L) :- r(((unicode_skeleton(m, S), atom_codes(S, Cs))), Cs, L).
t(t069, L) :- r(((unicode_skeleton('0O1lI|', S), atom_codes(S, Cs))), Cs, L).
t(t070, L) :- r(((unicode_skeleton('\xE9\', S), atom_codes(S, Cs))), Cs, L).
t(t071, L) :- r(((unicode_skeleton('e\x301\', S), atom_codes(S, Cs))), Cs, L).
t(t072, L) :- r(((unicode_skeleton('\x2160\', S), atom_codes(S, Cs))), Cs, L).
t(t073, L) :- r(((unicode_skeleton('\xFDFA\', S), atom_codes(S, Cs))), Cs, L).
t(t074, L) :- r(((unicode_skeleton('\x1F600\x', S), atom_codes(S, Cs))), Cs, L).
t(t075, L) :- r(((unicode_skeleton('\x37E\', S), atom_codes(S, Cs))), Cs, L).
t(t076, L) :- r(((unicode_skeleton('\x2126\', S), atom_codes(S, Cs))), Cs, L).
t(t077, L) :- r(((unicode_skeleton("rn", S), atom_codes(S, Cs))), Cs, L).
t(t078, L) :- r(((unicode_skeleton([0'r, 0'n], S), atom_codes(S, Cs))), Cs, L).
t(t079, L) :- r(((unicode_skeleton([a,b], S), atom_codes(S, Cs))), Cs, L).
t(t080, L) :- r(((unicode_skeleton('\x0\a', S), atom_codes(S, Cs))), Cs, L).
t(t081, L) :- r((unicode_skeleton(f(x), S)), S, L).
t(t082, L) :- r((unicode_skeleton(_, S)), S, L).
t(t083, L) :- r((unicode_skeleton(12, S)), S, L).
t(t084, L) :- r((unicode_skeleton(1.5, S)), S, L).
t(t085, L) :- r((unicode_skeleton(paypal, paypal)), x, L).
t(t086, L) :- r(((unicode_skeleton(abc, S), atom(S))), S, L).
t(t087, L) :- r((unicode_confusable(paypal, 'p\x430\ypal')), x, L).
t(t088, L) :- r((unicode_confusable(paypal, paypai)), x, L).
t(t089, L) :- r((unicode_confusable('m', 'rn')), x, L).
t(t090, L) :- r((unicode_confusable('\xE9\', 'e\x301\')), x, L).
t(t091, L) :- r((unicode_confusable(_, a)), x, L).
t(t092, L) :- r((unicode_confusable(a, f(x))), x, L).
t(t093, L) :- r((unicode_confusable('\x3A1\', 'P')), x, L).
t(t094, L) :- r((unicode_confusable('\x3A1\', 'P', [])), x, L).
t(t095, L) :- r((unicode_confusable('\x3A1\', 'P', [ignore_intentional(true)])), x, L).
t(t096, L) :- r((unicode_confusable('\x3A1\', 'P', [ignore_intentional(false)])), x, L).
t(t097, L) :- r((unicode_confusable('\x3A1\', 'P', [ignore_intentional(true), ignore_intentional(false)])), x, L).
t(t098, L) :- r((unicode_confusable('\x430\', a, [ignore_intentional(true)])), x, L).
t(t099, L) :- r((unicode_confusable(a, a, [foo, bar(1), ignore_intentional, ignore_intentional(a, b), 3, _])), x, L).
t(t100, L) :- r((unicode_confusable(a, a, [ignore_intentional(yes)])), x, L).
t(t101, L) :- r((unicode_confusable(a, a, [ignore_intentional(1)])), x, L).
t(t102, L) :- r((unicode_confusable(a, a, [ignore_intentional(_)])), x, L).
t(t103, L) :- r((unicode_confusable(a, a, foo)), x, L).
t(t104, L) :- r((unicode_confusable(a, a, [a|_])), x, L).
t(t105, L) :- r((unicode_confusable(a, a, _)), x, L).
t(t106, L) :- r((unicode_resolved_scripts(abc, S)), S, L).
t(t107, L) :- r((unicode_resolved_scripts('', S)), S, L).
t(t108, L) :- r((unicode_resolved_scripts('123 !', S)), S, L).
t(t109, L) :- r((unicode_resolved_scripts('a\x3B1\', S)), S, L).
t(t110, L) :- r((unicode_resolved_scripts('\x4E00\', S)), S, L).
t(t111, L) :- r((unicode_resolved_scripts('\x3042\\x4E00\', S)), S, L).
t(t112, L) :- r((unicode_resolved_scripts('\x30FC\', S)), S, L).
t(t113, L) :- r((unicode_resolved_scripts('\xAC00\', S)), S, L).
t(t114, L) :- r((unicode_resolved_scripts('\x3105\', S)), S, L).
t(t115, L) :- r((unicode_resolved_scripts('a1.\x300\', S)), S, L).
t(t116, L) :- r((unicode_resolved_scripts('\x378\', S)), S, L).
t(t117, L) :- r((unicode_resolved_scripts('\x640\', S)), S, L).
t(t118, L) :- r((unicode_resolved_scripts([0'a], S)), S, L).
t(t119, L) :- r((unicode_resolved_scripts(f(x), S)), S, L).
t(t120, L) :- r((unicode_resolved_scripts(_, S)), S, L).
t(t121, L) :- r((unicode_resolved_scripts(abc, [latin])), x, L).
t(t122, L) :- r((unicode_restriction_level(abc, Lv)), Lv, L).
t(t123, L) :- r((unicode_restriction_level('', Lv)), Lv, L).
t(t124, L) :- r((unicode_restriction_level('a b', Lv)), Lv, L).
t(t125, L) :- r((unicode_restriction_level('\xE9\', Lv)), Lv, L).
t(t126, L) :- r((unicode_restriction_level('\x3B1\\x3B2\', Lv)), Lv, L).
t(t127, L) :- r((unicode_restriction_level('abc\x4E00\\x3042\', Lv)), Lv, L).
t(t128, L) :- r((unicode_restriction_level('a\x3105\\x4E00\', Lv)), Lv, L).
t(t129, L) :- r((unicode_restriction_level('a\xAC00\', Lv)), Lv, L).
t(t130, L) :- r((unicode_restriction_level('a\x430\', Lv)), Lv, L).
t(t131, L) :- r((unicode_restriction_level('a\x3B1\', Lv)), Lv, L).
t(t132, L) :- r((unicode_restriction_level('a\x531\', Lv)), Lv, L).
t(t133, L) :- r((unicode_restriction_level('a\x2D0\', Lv)), Lv, L).
t(t134, L) :- r((unicode_restriction_level('\x3B1\\x430\', Lv)), Lv, L).
t(t135, L) :- r((unicode_restriction_level('\x2160\', Lv)), Lv, L).
t(t136, L) :- r((unicode_restriction_level('a\x5D0\', Lv)), Lv, L).
t(t137, L) :- r((unicode_restriction_level('\x1F600\', Lv)), Lv, L).
t(t138, L) :- r((unicode_restriction_level('a\x200D\', Lv)), Lv, L).
t(t139, L) :- r((unicode_restriction_level('a\t', Lv)), Lv, L).
t(t140, L) :- r((unicode_restriction_level(f(x), Lv)), Lv, L).
t(t141, L) :- r((unicode_restriction_level(abc, ascii_only)), x, L).
t(t142, L) :- r((unicode_restriction_level(_, Lv)), Lv, L).

rows(142).
