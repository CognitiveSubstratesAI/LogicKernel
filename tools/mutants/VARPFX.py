# ORIGINAL: PORT-D2 VARPFX's mutant list (src/pl-write.jl, pl-write.c's var_prefix handling: out_var_prefix, PutVarPrefix, PutVarName, needSpace, atomType, writeNumberVar); its counterpart is the port itself.
# tools/mutants/VARPFX.py — the mutation battery of VARPFX, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's
# (as LOCALE.py): `id`, `file`, `old` (must occur EXACTLY once in its file), `new`, optional `equivalent` and `targets`.
# Killed by test/core_text/test_var_prefix_swipl.jl (rows t0-t33 of test_var_prefix_swipl.pl; the .out is the pin's swipl). Not yet run;
# every `old` was checked to occur exactly once in its file (a text count, no Julia, UNTESTED code).
# TARGETS (audit D-0238): the mutated code is the token layer every write goes through (needSpace, PutToken, atomType): the write tests
# below exercise it with the prefix 0, so a mutant that breaks the prefix-0 path is also killed there; the manifest and the type-discipline
# test name the functions.
TS = [
    "test/core_text/test_var_prefix_swipl.jl",
    "test/core_lang/test_write_swipl.jl",
    "test/core_lang/test_write_family_swipl.jl",
]
TARGETS = TS
W = "src/pl-write.jl"
MUTANTS = [
    dict(id="VP-1 out_var_prefix: always 0 (KILL t11 f(?x,?x,Foo,_foo), t24 ?A)",
         file=W, targets=TS,
         old='out_var_prefix(options::write_options)::Int = options.m.var_prefix',
         new='out_var_prefix(options::write_options)::Int = 0'),
    dict(id="VP-2 needSpace: no space between the prefix and an identifier character (KILL t16 `?(a,?x)` written a? ?x, t17)",
         file=W, targets=TS,
         old='    if prefix != 0 && lastc == prefix &&            # avoid ?(a,x) -> a?x',
         new='    if false && lastc == prefix &&            # avoid ?(a,x) -> a?x'),
    dict(id="VP-3 PutVarName: no prefix before a fresh variable's name (KILL t29 f(?_)",
         file=W, targets=TS,
         old='    if prefix != 0 && (isempty(name) || Int(name[1]) != prefix)',
         new='    if false && (isempty(name) || Int(name[1]) != prefix)'),
    dict(id="VP-4 atomType: 'Foo' is quoted under a prefix (KILL t11, t20, t31)",
         file=W, targets=TS,
         old='        (var_prefix != 0 && f_is_prolog_var_start(c0) && c0 != var_prefix)',
         new='        false'),
    dict(id="VP-5 writeNumberVar: no prefix before a '$VAR'(N) letter (KILL t24 ?A, t30 ?B1 ?S_1)",
         file=W, targets=TS,
         old='        out_var_prefix(options) != 0 && (PutVarPrefix(options) || return -1)',
         new='        false && (PutVarPrefix(options) || return -1)'),
    dict(id="VP-6 writeNumberVar: no prefix before a standard name '$VAR'('Foo') (KILL t24 ?Foo, t25 _Foo)",
         file=W, targets=TS,
         old='            !plain && !PutVarPrefix(options) && return -1',
         new='            false && return -1'),
    dict(id="VP-7 PutVarPrefix: the stream keeps the prefix as its last character, so a space follows it (KILL t24 `? A`, t29)",
         file=W, targets=TS,
         old='    options.out.lastc = EOF                         # no space after the prefix',
         new='    nothing'),
    dict(id="VP-8 writeNumberVar: a name that already starts with the prefix gets another (KILL t27 ?x, t24 ?x)",
         file=W, targets=TS,
         old='        plain = atomIsVarName(name, prefix) || (!std && atomIsAnyVarName(name))   # e.g. ?x',
         new='        plain = false'),
]
