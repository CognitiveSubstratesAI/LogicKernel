# ORIGINAL: PORT-D3 LOCALE2's mutant list (the locale of a stream: src/os/pl-locale.jl initStreamLocale, initDefaultsStreamsLocale, set_locale/1's loop;
# src/os/pl-stream.jl Ssetlocale; src/os/pl-fmt.jl `~:d`/`~:f` reading `fd->locale`; the creators in src/os/pl-file.jl); its counterpart is the port itself.
# tools/mutants/LOCALE2.py — the mutation battery of LOCALE2, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's
# (as LOCALE.py): `id`, `file`, `old` (must occur EXACTLY once in its file), `new`, optional `equivalent` and `targets`.
# Killed by test/core_text/test_locale_stream_swipl.jl (rows t0-t8 of test_locale_stream_swipl.pl, the .out is the pin's swipl, and its white-box testsets).
# Not yet run; every `old` was checked to occur exactly once in its file (a text count, no Julia, UNTESTED code).
# NOT LISTED (each with its reason):
#   * open_null_stream/1's initStreamLocale and tellString's: a null stream discards what it is given, and tellString has no format/2 row here
#     (its reader is the string a redirect fills): no row can see the locale of either.
#   * set_standard_stream!'s initStreamLocale (a host interface the rows do not call).
# TARGETS (audit D-0238): `git grep -l -E "set_locale|~[0-9]*:[dfD]|current_locale|locale_create" -- test` names the files that exercise the mutated
# code: the three below and the setlocale test (setlocale/3 reaches the default locale the streams snapshot); the manifest and the type-discipline
# test only name the functions.
TS = [
    "test/core_text/test_locale_stream_swipl.jl",
    "test/core_text/test_locale_swipl.jl",
    "test/core_lang/test_format_swipl.jl",
    "test/core_lang/test_setlocale_swipl.jl",
]
TARGETS = TS
F = "src/os/pl-fmt.jl"
L = "src/os/pl-locale.jl"
O = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="LS-1 `~:f` ignores the stream's locale (KILL t1, t2, t7 of test_locale_stream_swipl.pl; test_locale_swipl default_decimal_point)",
         file=F, targets=TS,
         old='                    fd.locale === nothing ? prolog_locale : fd.locale\n                else',
         new='                    prolog_locale\n                else'),
    dict(id="LS-2 `~:d` ignores the stream's locale (KILL t0, t2, t3, t8; the `group` rows of the pin's test_locale.pl)",
         file=F, targets=TS,
         old='l = fd.locale === nothing ? prolog_locale : fd.locale   # pl-fmt.c:741-742',
         new='l = prolog_locale   # pl-fmt.c:741-742'),
    dict(id="LS-3 `~:e`/`~:g` take the stream's locale too (KILL t1: `~2:e` and `~2:g` stay C)",
         file=F, targets=TS,
         old="(c == Int('f') || c == Int('F')) && mod_colon",
         new='mod_colon'),
    dict(id='LS-4 set_locale/1 sets no standard stream (KILL t5, t6, the white-box set_locale testset)',
         file=L, targets=TS,
         old='for i in 1:5                                            # set locale of standard streams',
         new='for i in 1:0                                            # set locale of standard streams'),
    dict(id='LS-5 set_locale/1 stops before current_output (KILL t5: the with_output_to/2 stream keeps the base locale)',
         file=L, targets=TS,
         old='for i in 1:5                                            # set locale of standard streams',
         new='for i in 1:3                                            # set locale of standard streams'),
    dict(id='LS-6 initStreamLocale gives the stream no locale (KILL t0-t8)',
         file=L, targets=TS,
         old='    l === nothing || Ssetlocale(s, _locale_snapshot(ld.GD::PL_global_data{T}, l))\n    return true',
         new='    return true'),
    dict(id='LS-7 initStreamLocale takes the default locale, not the current one (KILL t0: the current locale is not the default)',
         file=L, targets=TS,
         old='    l = ld.locale_current\n    l === nothing || Ssetlocale(s, _locale_snapshot(ld.GD',
         new='    l = ld.GD.locale.default_locale\n    l === nothing || Ssetlocale(s, _locale_snapshot(ld.GD'),
    dict(id='LS-8 initDefaultsStreamsLocale sets no stream (KILL the white-box standard-streams testset: user_input and user_output have the default locale)',
         file=L, targets=TS,
         old='            s.locale === nothing && Ssetlocale(s, _locale_snapshot(gd, l))\n        end\n    end\n    return nothing',
         new='            s.locale === nothing && nothing\n        end\n    end\n    return nothing'),
    dict(id='LS-9 the snapshot shares the grouping vector (KILL the divergence testset: s.locale.grouping == old[3])',
         file=L, targets=TS,
         old="return PL_locale(\n        l.decimal_point, l.thousands_sep, copy(l.grouping), _locale_serial!(gd, l),\n        l.references\n    )",
         new="return PL_locale(\n        l.decimal_point, l.thousands_sep, l.grouping, _locale_serial!(gd, l),\n        l.references\n    )"),
    dict(id='LS-10 setupOutputRedirect: the format(atom(_)) / with_output_to stream gets no locale (KILL t0-t7)',
         file=O, targets=TS,
         old='        initStreamLocale(ld, stream)         # pl-stream.c Snew\n',
         new=''),
    dict(id='LS-11 open/4: the file stream gets no locale (KILL t8)',
         file=O, targets=TS,
         old='    initStreamLocale(ld, s)                                         # pl-stream.c Snew\n',
         new=''),
    dict(id='LS-12 initIO: the first two standard streams get no default locale (KILL the white-box standard-streams testset)',
         file=O, targets=TS,
         old='    initDefaultsStreamsLocale(gd, sin, sout)        # pl-locale.c initLocale: the first two streams get the default locale\n',
         new='    nothing\n'),
    dict(id='LS-13 Ssetlocale does not set (KILL t5, t6, the white-box testsets)',
         file=S, targets=TS,
         old='    old = s.locale\n    s.locale = new\n    if new',
         new='    old = s.locale\n    if new'),
    dict(id='LS-14 Ssetlocale returns the new locale, not the old one (KILL the white-box testset: the old locale is returned)',
         file=S, targets=TS,
         old='    old = s.locale\n    s.locale = new\n    if new',
         new='    old = new\n    s.locale = new\n    if new'),
]
