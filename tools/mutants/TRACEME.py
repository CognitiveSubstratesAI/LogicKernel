# ORIGINAL: TRACEME's mutant list — no swipl-devel counterpart.
# tools/mutants/TRACEME.py — the mutation battery of TRACEME: the debugger flag TRACE_ME, set for a predicate whose name does not
# start with `$` (pl-proc.c resetProcedure `userpred`, reached by lookupProcedure and abolish; pl-ext.c registerBuiltins `defflags`),
# in src/pl-proc.jl `traceMeFlag`, `lookupProcedure`, `_resetProcedure!` and src/pl-ext.jl `registerBuiltins!`. Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as PR1c.py): `id`, `file`, `old`
# (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Verdicts: written by the battery, not yet run; every `old`
# was checked to occur exactly once in the source at wip/traceme (a text count, no Julia).
# KILLERS: test/db/test_procedures.jl (the `d.flags == TRACE_ME` row, the `$q` row, the TRACE_ME testset: a new and a reset
# procedure, `''`, `[]`, a blob name), test/core_lang/test_pr1_swipl.jl (rows pr129-pr139, pinned from swipl 10.1.20: `trace` and
# `notrace` of a user predicate, a built-in, a `$` name, a hidden one, an abolished one) and test/core_lang/test_framewatch_swipl.jl
# (fw35-fw37, `prolog_frame_attribute(F, hidden, V)`). `registerBuiltins!` asserts `def.flags == defflags` for every table entry, so
# a mutant of `lookupProcedure`/`traceMeFlag` that moves the new definition's flags off the table's `defflags` fails the BOOT: it is
# killed by every file below (a boot error, not a verdict of one row).
# TARGETS (audit D-0238): every test file that exercises the mutated code: the step's own files first (a run stops at the first
# target that decides), then the files that run abolish/reset (PR1's), the procedure registrations (test_builtins_swipl.jl), the
# boot image and the loader (test_boot_image_*, test_qlf_swipl.jl, test_source_file_swipl.jl, test_prolog_flag_swipl.jl) and the
# `$notrace` rows (test_notrace_swipl.jl, test_bootpred3_swipl.jl).
TS = [
    "test/db/test_procedures.jl", "test/core_lang/test_framewatch_swipl.jl", "test/core_lang/test_pr1_swipl.jl",
]
TARGETS = TS + [
    "test/core_lang/test_declare_destroy_swipl.jl", "test/core_lang/test_export_import_swipl.jl",
    "test/core_lang/test_tabling_tb5wrap_swipl.jl", "test/db/test_boot_image_swipl.jl", "test/db/test_boot_image_readers.jl",
    "test/foreign/test_builtins_swipl.jl", "test/db/test_source_file_swipl.jl", "test/core_lang/test_prolog_flag_swipl.jl",
    "test/files/test_qlf_swipl.jl", "test/core_lang/test_notrace_swipl.jl", "test/core_lang/test_bootpred3_swipl.jl",
]
P = "src/pl-proc.jl"
E = "src/pl-ext.jl"
MUTANTS = [
    dict(id="TRACEME-A1 lookupProcedure drops the constructor's flag: a new procedure starts with 0 (KILL: the boot, registerBuiltins!'s assert; test_procedures.jl `d.flags == TRACE_ME`)",
         file=P, targets=TARGETS,
         old="key, arity, clauses, traceMeFlag(name), name, cd.virgin",
         new="key, arity, clauses, UInt64(0), name, cd.virgin"),
    dict(id="TRACEME-A2 _resetProcedure! drops the TRACE_ME line: an abolished predicate loses the bit (KILL: test_procedures.jl reset rows, pr136, pr137)",
         file=P, targets=TARGETS,
         old="    def.flags |= traceMeFlag(def.name)                  # if ( userpred ) flags |= TRACE_ME\n",
         new=""),
    dict(id="TRACEME-A3 traceMeFlag inverts the `$` test: TRACE_ME for a `$` name only (KILL: the boot assert, test_procedures.jl, pr130-pr134)",
         file=P, targets=TARGETS,
         old="sym_first_byte(name) != UInt8('$')) ? TRACE_ME",
         new="sym_first_byte(name) == UInt8('$')) ? TRACE_ME"),
    dict(id="TRACEME-A4 traceMeFlag is always TRACE_ME: a `$` name has the bit too (KILL: the boot assert, test_procedures.jl `$q` row, pr133, pr138, pr139)",
         file=P, targets=TARGETS,
         old="    return (is_blob(name) || sym_first_byte(name) != UInt8('$')) ? TRACE_ME : UInt64(0)\n",
         new="    return TRACE_ME\n"),
    dict(id="TRACEME-A5 traceMeFlag never sets TRACE_ME (KILL: the boot assert, test_procedures.jl, fw35-fw37, pr129-pr131)",
         file=P, targets=TARGETS,
         old="    return (is_blob(name) || sym_first_byte(name) != UInt8('$')) ? TRACE_ME : UInt64(0)\n",
         new="    return UInt64(0)\n"),
    dict(id="TRACEME-A6 traceMeFlag asks the first byte of a blob (KILL: the blob row of test_procedures.jl, `sym_first_byte` throws on a blob)",
         file=P, targets=TS,
         old="    return (is_blob(name) || sym_first_byte(name)",
         new="    return (false || sym_first_byte(name)"),
    dict(id="TRACEME-A7 _resetProcedure! sets TRACE_ME for every name, `$` ones too (KILL: test_procedures.jl `$rp` reset row, pr139)",
         file=P, targets=TARGETS,
         old="    def.flags |= traceMeFlag(def.name)                  # if ( userpred ) flags |= TRACE_ME\n",
         new="    def.flags |= TRACE_ME\n"),
    dict(id="TRACEME-B1 registerBuiltins! takes defflags 0: the assert fails for a non-`$` table entry (KILL: the boot, every file)",
         file=E, targets=TARGETS,
         old="defflags = startswith(name, '\\$') ? UInt64(0) : TRACE_ME",
         new="defflags = UInt64(0)"),
    dict(id="TRACEME-B2 registerBuiltins! inverts userpred: TRACE_ME for the `$` entries (KILL: the boot, the assert fails for the first `$` entry)",
         file=E, targets=TARGETS,
         old="defflags = startswith(name, '\\$') ? UInt64(0) : TRACE_ME",
         new="defflags = startswith(name, '\\$') ? TRACE_ME : UInt64(0)"),
    dict(id="TRACEME-B3 builtin_pred_flags ignores PL_FA_NOTRACE: notrace/0 and the other NOTRACE entries keep the bit (EQUIVALENT today, by reading: every ported PL_FA_NOTRACE entry, `$fail`, `$notrace/2`, `$restore_trace/2`, is `$`-named so defflags is already 0; swipl's non-`$` NOTRACE entries notrace/0, trace/0, tracing/0 are not ported; killable by a row once one is)",
         file=E, targets=TARGETS,
         old="    (regflags & PL_FA_NOTRACE) != 0 && (flags &= ~TRACE_ME)\n",
         new=""),
    dict(id="TRACEME-B4 setBuiltinPredicateProperties! does not clear TRACE_ME of dcall1 (`<meta-call>`) (KILL: none by a row until a frame of the goal clause reads `hidden`; fw35-fw37 are the candidates: ROW GAP if it survives)",
         file=E, targets=TARGETS,
         old="    d.flags &= ~(HIDE_CHILDS | TRACE_ME)\n",
         new="    d.flags &= ~HIDE_CHILDS\n"),
]
