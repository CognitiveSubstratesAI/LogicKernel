# ORIGINAL: S13DIVPROF1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVPROF1.py - the repairs of the full read of pl-prof.c, of pl-proc.c's registration table and of autoImport's lock.
# NOT RUN (edit-only).
# TARGETS: this step's file and the files that run the changed functions.
TARGETS = [
    "test/core_lang/test_s13divprof1_swipl.jl",
    "test/core_lang/test_prof_swipl.jl",
    "test/core_lang/test_prof1_swipl.jl",
    "test/core_lang/test_prof1_tail.jl",
    "test/core_lang/test_prof1_release_swipl.jl",
    "test/core_lang/test_s13prof1_swipl.jl",
    "test/core_lang/test_struct_d.jl",
    "test/core_lang/test_s13modlk_swipl.jl",
    "test/core_lang/test_module_path.jl",
    "test/core_lang/test_s13mut17.jl",
]
F = "src/pl-prof.jl"
Q = "src/pl-proc.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


GET = 'get_procedure(gd, ld, t, GP_FIND | GP_NAMEARITY | GP_TYPE_QUIET)'
MUTANTS = [
    m('DF-1 the term is looked up in its own module only (KILL g_visible)', F,
      GET, 'get_procedure(gd, ld, t, GP_FINDHERE | GP_NAMEARITY | GP_TYPE_QUIET)'),
    m('DF-2 an unqualified term is looked up in user (KILL g_context_indicator, g_context_head)', F,
      GET, 'get_procedure_namearity(gd, ld, t, MODULE_user(gd), GP_FIND | GP_NAMEARITY)'),
    m('DF-3 an indicator is read as a head (KILL g_indicator, g_context_indicator, g_errors)', F,
      GET, 'get_procedure(gd, ld, t, GP_FIND | GP_TYPE_QUIET)'),
    m('DF-4 the summary handles no signals (KILL sumProfile)', F,
      '        PL_handle_signals(ld) < 0 && return -1\n', ''),
    # With one node of the procedure the -1 is the sum all the same: the row has two.
    dict(id='DF-5 the exception of a child is counted as a node (KILL: two nodes, the first one raises)', file=F,
         targets=["test/core_lang/test_s13mut17.jl"],
         old='        c < 0 && return c\n', new=''),
    m('DF-6 the predicate goes on after the exception of a handler (KILL sumProfile, the last rows)', F,
      '        c < 0 && return FFALSE\n', '        c < 0 && (c = 1)\n'),
    m('DF-7 a period out of 32 bits is kept whole (KILL g_rate_negative, g_rate_small)', F,
      'Int(trunc(Int, x) % UInt32) : 0', 'trunc(Int, x) : 0'),
    m('DF-8 a period out of 64 bits is an error in Julia (KILL g_rate_zero, g_rate_tiny)', F,
      '    abs(x) < 9.223372036854775e18 ? ', '    abs(x) >= 0.0 ? '),
    m('DF-9 the window stays open when the counter went back (KILL the clock differences)', F,
      '        if (now - p.clock.win_start) % UInt64 >= p.clock.win_length % UInt64 ', '        if (now - p.clock.win_start) >= p.clock.win_length '),
    m('DF-10 the units of a window are signed (KILL the clock differences)', F,
      '    raw = (now - p.clock.win_start - ldelta) % UInt64 ', '    raw = (now - p.clock.win_start - ldelta) '),
    m('DF-11 the units of the whole profile are signed (KILL the clock differences)', F,
      '    raw = (p.clock.last - p.clock.start) % UInt64\n', '    raw = p.clock.last - p.clock.start\n'),
    m('DF-12 a freed node is taken for an ancestor (KILL the freed choice point node)', F,
      '        n === nothing && return false\n        node = n.parent\n', '        n === nothing && return true\n        node = n.parent\n'),
    m('DF-13 a freed node becomes the current one (KILL the freed choice point node, g_freed_node)', F,
      '    ld.profile.current = prof_node_at(ld, cp_node) === nothing ? 0 : cp_node\n', '    ld.profile.current = cp_node\n'),
    m('DF-14 autoImport drops the definition without L_THREAD (KILL autoImport takes L_THREAD)', Q,
      '                PL_LOCK(gd, L_THREAD)\n                try\n                    if gd.statistics_threads_created',
      '                gd.mutexes[L_THREAD + 1].lock_count += UInt32(1)\n                lock(gd.mutexes[L_THREAD + 1].mutex)\n                try\n                    if gd.statistics_threads_created'),
    m('DF-15 retractall/1 is registered deterministic (KILL the registration tables, the supervisor)', Q,
      '        PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS\n    ),\n    PL_extension(\n        "\\$set_predicate_attribute"',
      '        PL_FA_ISO | PL_FA_VARARGS\n    ),\n    PL_extension(\n        "\\$set_predicate_attribute"'),
]
