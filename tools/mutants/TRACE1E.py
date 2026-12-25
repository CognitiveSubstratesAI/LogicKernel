# ORIGINAL: TRACE1E mutant list: the registration of prolog_interrupt/0 (pl-trace.c:2073, :2839; src/pl-trace.jl PL_predicates_from_trace; src/pl-ext.jl registerBuiltins! and builtin_pred_flags, the flag half the new entry reads).
# Format: tools/mutate_drive.py's (as TRACE1D.py): `id`, `file`, `old` (EXACTLY ONCE in its file; each counted with python3 -I at wip/lb7-s13), `new`, optional `targets`.
# Verdicts: written by the battery, not yet run. TARGETS: the TRACE1E test file, which has a row for each mutant. The rows of src/pl-ext.jl are also run by every test file that boots a database;
# the killing row is this file's (the registered neighbours prolog_skip_level/2, prolog_frame_attribute/3), so no wider list is needed to kill them.
# Not mutated: the interrupt handler itself (TRACE1D's list), `_FOREIGN_VA`'s generated dispatch tree, and the `P_VARARG` bit of builtin_pred_flags (a built-in without it is called through the same tree; the file reads the bit on the registered predicate).
TARGETS = ["test/core_lang/test_trace1e_registration.jl"]
MUTANTS = [
    # kills: trace table: length(tab) == 4 and the entry list
    dict(id='TRACE1E-1 the entry is dropped from the table', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='    ),\n    PL_extension(                                   # (pl-trace.c:2839 at the pin, since TRACE1E)\n        "prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS\n    )\n)', new='    )\n)'),
    # kills: trace table: ent.flags == NOTRACE|VARARGS; registered predicate: TRACE_ME == 0
    dict(id='TRACE1E-2 the entry loses PL_FA_NOTRACE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS', new='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_VARARGS'),
    # kills: trace table: ent.flags; registered predicate: P_VARARG
    dict(id='TRACE1E-3 the entry loses PL_FA_VARARGS', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS', new='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE'),
    # kills: trace table: ent.flags and the TRANSPARENT row; registered predicate: P_TRANSPARENT == 0
    dict(id='TRACE1E-4 the entry is transparent', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS', new='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS | PL_FA_TRANSPARENT'),
    # kills: trace table: ent.flags and the NONDETERMINISTIC row; registered predicate: P_NONDET == 0
    dict(id='TRACE1E-5 the entry is non-deterministic', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS', new='"prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS | PL_FA_NONDETERMINISTIC'),
    # kills: trace table: (name, arity) list; registered predicate: arity 0 found
    dict(id='TRACE1E-6 the entry has arity 1', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va', new='"prolog_interrupt", 1, pl_prolog_interrupt0_va'),
    # kills: trace table: names; _teindex of prolog_interrupt/0 is 0
    dict(id='TRACE1E-7 the entry has another name', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va', new='"prolog_interrupt_", 0, pl_prolog_interrupt0_va'),
    # kills: trace table: function_ === pl_prolog_interrupt0_va; dispatch testset
    dict(id='TRACE1E-8 the entry runs another function', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_interrupt", 0, pl_prolog_interrupt0_va', new='"prolog_interrupt", 0, pl_prolog_skip_level2_va'),
    # kills: trace table: names in order; i == skip index + 1
    dict(id='TRACE1E-9 the entry precedes prolog_skip_level', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='    PL_extension(                                   # (pl-trace.c:2838 at the pin, since LEFTROWS)\n        "prolog_skip_level", 2, pl_prolog_skip_level2_va, PL_FA_NOTRACE | PL_FA_VARARGS\n    ),\n    PL_extension(                                   # (pl-trace.c:2839 at the pin, since TRACE1E)\n        "prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS\n    )\n)', new='    PL_extension(                                   # (pl-trace.c:2839 at the pin, since TRACE1E)\n        "prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS\n    ),\n    PL_extension(                                   # (pl-trace.c:2838 at the pin, since LEFTROWS)\n        "prolog_skip_level", 2, pl_prolog_skip_level2_va, PL_FA_NOTRACE | PL_FA_VARARGS\n    )\n)'),
    # kills: trace table: tab[3].flags; registered neighbour: skip TRACE_ME == 0
    dict(id='TRACE1E-10 prolog_skip_level loses PL_FA_NOTRACE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='"prolog_skip_level", 2, pl_prolog_skip_level2_va, PL_FA_NOTRACE | PL_FA_VARARGS', new='"prolog_skip_level", 2, pl_prolog_skip_level2_va, PL_FA_VARARGS'),
    # kills: trace table: tab[2].flags; registered neighbour: P_TRANSPARENT
    dict(id='TRACE1E-11 prolog_frame_attribute loses PL_FA_TRANSPARENT', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='        PL_FA_TRANSPARENT | PL_FA_VARARGS\n    ),\n    PL_extension(                                   # (pl-trace.c:2837', new='        PL_FA_VARARGS\n    ),\n    PL_extension(                                   # (pl-trace.c:2837'),
    # kills: trace table: tab[1].flags == VARARGS
    dict(id='TRACE1E-12 prolog_current_choice gains PL_FA_NOTRACE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='pl_prolog_current_choice1_va, PL_FA_VARARGS)', new='pl_prolog_current_choice1_va, PL_FA_NOTRACE | PL_FA_VARARGS)'),
    # kills: dispatch testset: the a row (r[] == FFALSE)
    dict(id='TRACE1E-13 pl_prolog_interrupt0_va always succeeds', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='    return PL_exception(ld, 0) == 0 ? FTRUE : FFALSE\nend\n\n# (the table follows', new='    return FTRUE\nend\n\n# (the table follows'),
    # kills: dispatch testset: length(ld.messages) > n0 and the a row
    dict(id='TRACE1E-14 pl_prolog_interrupt0_va does not run the handler', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='    PL_interrupt(ld, 2)\n    return PL_exception(ld, 0) == 0', new='    return PL_exception(ld, 0) == 0'),
    # kills: registered predicate: TRACE_ME == 0 of prolog_interrupt/0 and prolog_skip_level/2
    dict(id='TRACE1E-15 PL_FA_NOTRACE does not clear TRACE_ME', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='    (regflags & PL_FA_NOTRACE) != 0 && (flags &= ~TRACE_ME)\n', new=''),
    # kills: registered predicate: prolog_frame_attribute/3 has TRACE_ME
    dict(id='TRACE1E-16 a user predicate is not traced by default', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old="defflags = startswith(name, '\\$') ? UInt64(0) : TRACE_ME   # userpred ? TRACE_ME : 0\n        flags", new="defflags = startswith(name, '\\$') ? TRACE_ME : UInt64(0)\n        flags"),
    # kills: registered predicate: prolog_frame_attribute/3 has P_TRANSPARENT
    dict(id='TRACE1E-17 PL_FA_TRANSPARENT does not set P_TRANSPARENT', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='    (regflags & PL_FA_TRANSPARENT) != 0 && (flags |= P_TRANSPARENT)\n', new=''),
    # kills: registered predicate: P_LOCKED
    dict(id='TRACE1E-18 a registered built-in is not locked', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='flags = defflags | P_FOREIGN | HIDE_CHILDS | P_LOCKED', new='flags = defflags | P_FOREIGN | HIDE_CHILDS'),
    # kills: registered predicate: HIDE_CHILDS
    dict(id='TRACE1E-19 a registered built-in hides no children', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='flags = defflags | P_FOREIGN | HIDE_CHILDS | P_LOCKED', new='flags = defflags | P_FOREIGN | P_LOCKED'),
    # kills: registered predicate: P_FOREIGN
    dict(id='TRACE1E-20 a registered built-in is not foreign', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='flags = defflags | P_FOREIGN | HIDE_CHILDS | P_LOCKED', new='flags = defflags | HIDE_CHILDS | P_LOCKED'),
    # kills: registered predicate: def.impl_foreign_function == _teindex(...)
    dict(id='TRACE1E-21 the dispatch index is off by one', file='src/pl-ext.jl', targets=['test/core_lang/test_trace1e_registration.jl'], old='def.impl_foreign_function = first + k\n', new='def.impl_foreign_function = first + k + 1\n'),
]
