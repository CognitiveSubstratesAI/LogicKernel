% ORIGINAL: the rows of test/core_text/test_locale_stream_swipl.jl: the locale of the OUTPUT STREAM (pl-stream.c initStreamLocale, Ssetlocale; pl-locale.c
% set_locale/1's loop over the five standard streams; pl-fmt.c:689-692 and :741-742, `~:d` and `~:f` read `fd->locale`).
% test/core_text/test_locale_stream_swipl.pl - PORT-D3 rows. Each `tN(R)` is one row with ONE solution (a list: every action of the row, in order);
% test_locale_stream_swipl.out holds swipl 10.1.20's answers, as the test's driver prints them (`ok`, then one line per row).
% Every locale a row makes is made from the name "C" with decimal_point, thousands_sep and grouping given EXPLICITLY (the machine's locale is never
% read); every row makes it current with set_locale/1 and puts the old current locale back at its end, the alias destroyed.
ls_res(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = error(E)).
% run Goal under a current locale made from Props
ls_with(Props, Goal) :-
    current_locale(Old),
    locale_create(L, "C", [alias(lsx)|Props]),
    setup_call_cleanup(set_locale(L), once(Goal), ( set_locale(Old), catch(locale_destroy(lsx), error(_, _), true) )).
ls_fmt(Fmt, Args, A) :- format(atom(A), Fmt, Args).
ls_pt([decimal_point(','), thousands_sep('.'), grouping([repeat(3)])]).
% `~:d`: the stream made under the locale (format(atom(_))) groups with it; `~d` and `~D` do not use it
t0(R) :- ls_pt(P),
    ls_with(P, ( ls_fmt('~:d', [0], A0), ls_fmt('~:d', [1000], A1), ls_fmt('~:d', [1234567], A2), ls_fmt('~2:d', [100000], A3),
                 ls_fmt('~:d', [-1234567], A4), ls_fmt('~d', [1000], A5), ls_fmt('~D', [1000], A6), ls_fmt('~2D', [100000], A7),
                 ls_fmt('~:d', [123456789012345678901234567890], A8) )),
    R = [A0, A1, A2, A3, A4, A5, A6, A7, A8].
% `~:f` for an integer, a float, a big integer and a rational; `~f`, `~e` and `~g` are not locale sensitive
t1(R) :- ls_pt(P),
    ls_with(P, ( ls_fmt('~2:f', [1000], A0), ls_fmt('~2:f', [1234567.891], A1), ls_fmt('~2:f', [12345678901234567890], A2),
                 ls_fmt('~2:f', [1234567 rdiv 3], A3), ls_fmt('~0:f', [1234567.5], A4), ls_fmt('~2:F', [1000], A5),
                 ls_fmt('~2f', [1234567.891], A6), ls_fmt('~2:e', [1234567.891], A7), ls_fmt('~2:g', [1234567.891], A8),
                 ls_fmt('~2:f', [-1234567.891], A9) )),
    R = [A0, A1, A2, A3, A4, A5, A6, A7, A8, A9].
% a grouping that changes size, and another separator and decimal point
t2(R) :-
    ls_with([decimal_point(';'), thousands_sep('_'), grouping([3,repeat(2)])],
            ( ls_fmt('~:d', [123456789], A0), ls_fmt('~2:d', [123456789], A1), ls_fmt('~2:f', [123456789], A2), ls_fmt('~1:f', [9876543.21], A3) )),
    R = [A0, A1, A2, A3].
% no grouping at all (the empty list), the stream still takes the decimal point
t3(R) :-
    ls_with([decimal_point(','), thousands_sep('.'), grouping([])],
            ( ls_fmt('~:d', [1234567], A0), ls_fmt('~2:d', [1234567], A1), ls_fmt('~2:f', [1234567.891], A2) )),
    R = [A0, A1, A2].
% the stream kinds that are made by an engine call: with_output_to/2 (string, atom, codes), format/3 with atom, string, codes
t4(R) :- ls_pt(P),
    ls_with(P, ( with_output_to(string(S0), format('~:d', [1000])), with_output_to(atom(S1), format('~2:f', [1000])),
                 with_output_to(codes(S2), format('~:d', [1000])), format(string(S3), '~:d', [1000]), format(codes(S4), '~:d', [1000]),
                 with_output_to(string(S5), ( format('~:d', [1000]), format('~2:f', [1000]) )) )),
    R = [S0, S1, S2, S3, S4, S5].
% set_locale/1 loops the standard streams, current_output included: a with_output_to/2 stream made under the base locale takes the new one, then the
% base locale again. (The base locale is made explicitly: the default locale is the machine's.)
ls_base([decimal_point('.'), thousands_sep(','), grouping([repeat(3)])]).
t5(R) :- ls_base(B),
    ls_with(B, ( current_locale(Cur),
                 locale_create(L, "C", [alias(lsx5), decimal_point(','), thousands_sep('.'), grouping([repeat(3)])]),
                 with_output_to(string(S0), ( format('~:d', [1000]), set_locale(L), format('~:d', [1000]), set_locale(Cur), format('~:d', [1000]) )),
                 locale_destroy(lsx5) )),
    R = [S0].
% the stream holds the locale that was current when it was made, or the one set_locale/1 gave it as a standard stream: inside the inner
% with_output_to/2 `set_locale(L)` reaches the INNER stream (the current output), not the outer one; the outer stream, current output again
% once the inner one is closed, keeps its own (base) locale although L is the current locale then
t6(R) :- ls_base(B),
    ls_with(B, ( current_locale(Cur),
                 locale_create(L, "C", [alias(lsx6), decimal_point(','), thousands_sep('.'), grouping([repeat(3)])]),
                 with_output_to(string(S0), ( with_output_to(string(S1), ( set_locale(L), format('~:d', [1000]) )), current_locale(C1), format('~:d', [1000]),
                                              ( C1 == L -> format('~a', [cur_is_l]) ; format('~a', [cur_is_not_l]) ) )),
                 set_locale(Cur), locale_destroy(lsx6) )),
    R = [S0, S1].
% the locale of the format/3 target is the current one, whatever the locale of user_output is (format(atom(_)) makes its own stream)
t7(R) :- ls_pt(P),
    ls_with(P, ( ls_fmt('~:d', [1000], A0), ls_fmt('~a~:d~a', [x, 1000, y], A1), ls_fmt('~t~:d~10|', [1000], A2), ls_fmt('~:d~t~10|~:d', [1000, 2000], A3),
                 ls_fmt('~`*t~2:f~12|', [1000], A4) )),
    R = [A0, A1, A2, A3, A4].
% a stream opened to a file under the locale (open/4): written with `~:d` and `~2:f`, read back code by code (the file is a temporary one)
ls_codes(I, Cs) :- get_code(I, C), ( C == -1 -> Cs = [] ; Cs = [C|T], ls_codes(I, T) ).
t8(R) :- ls_pt(P),
    tmp_file(lsstream, F),
    ls_with(P, ( open(F, write, S), format(S, '~:d ~2:f', [1234567, 1234567.5]), close(S), open(F, read, I), ls_codes(I, Cs), close(I), atom_codes(A0, Cs) )),
    delete_file(F),
    R = [A0].
% open/4 locale(L) and set_stream/2 locale(L): the stream takes L while another locale is current; the errors of getLocaleEx
ls_file(G, A) :- tmp_file(lsstream, F), call(G, F), open(F, read, I), ls_codes(I, Cs), close(I), delete_file(F), atom_codes(A, Cs).
ls_w(Opts, F) :- open(F, write, S, Opts), format(S, '~:d', [1234567]), close(S).
ls_s(L, F) :- open(F, write, S), format(S, '~:d;', [1234567]), set_stream(S, locale(L)), format(S, '~:d', [1234567]), close(S).
t9(R) :- ls_base(B),
    ls_with(B, ( locale_create(L, "C", [alias(lsx9), decimal_point(','), thousands_sep('.'), grouping([repeat(3)])]),
                 ls_file(ls_w([locale(L)]), A0), ls_file(ls_w([locale(lsx9)]), A1), ls_file(ls_w([]), A2), ls_file(ls_s(lsx9), A3),
                 locale_destroy(lsx9) )),
    R = [A0, A1, A2, A3].
ls_err(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = E).
t10(R) :- tmp_file(lsstream, F),
    ls_err(open(F, write, _, [locale(lsx_no)]), R0), ls_err(open(F, write, _, [locale(1)]), R1),
    ( exists_file(F) -> R2 = exists ; R2 = none ),
    ls_err(set_stream(user_output, locale(lsx_no)), R3), ls_err(set_stream(user_output, locale(f(x))), R4),
    R = [R0, R1, R2, R3, R4].
