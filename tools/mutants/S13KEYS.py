# ORIGINAL: S13KEYS's mutant list. Each id names the rows that kill it. NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13KEYS.py
T = "test/core_lang/test_s13keys_swipl.jl"
C = "test/core_lang/test_s13gct8_swipl.jl"
TARGETS = [T, C]
P, R = "src/pl-proc.jl", "src/pl-prims.jl"


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("KEYS-S1 a compiled clause is not counted (KILL stat t_assert_new, t_assert_more, t_localise, t_ref)", "src/pl-comp.jl",
      "    ATOMIC_ADD(gd, Val(:statistics_clauses), 1)                 # ATOMIC_INC(&GD->statistics.clauses)\n    return cl\n", "    return cl\n"),
    m("KEYS-S2 a freed clause stays in the count (KILL stat t_retract_gc, t_retractall_gc, t_local_gc)", P,
      "    ATOMIC_SUB(gd, Val(:statistics_clauses), 1) ", "    nothing "),
    m("KEYS-S3 a new database counts the boot's clauses (KILL stat t_boot)", "src/gd_template.jl",
      "    statistics_clauses=:reset, ", "    "),
    m("KEYS-S4 statistics(predicates) counts procedures: a definition is not counted where a procedure gets a new one (KILL stat t_unlink)", P,
      "    @atomic m.code_gc.statistics_predicates += 1        # ATOMIC_INC(&GD->statistics.predicates): every caller does\n", ""),
    m("KEYS-S5 the instance of a thread-local predicate is not counted (KILL stat t_localise)", "src/pl-thread.jl",
      "    @atomic gd.modules.gc_sync.statistics_predicates += 1       # ATOMIC_INC", "    # ATOMIC_INC"),
    m("KEYS-S6 a destroyed definition stays in the count (KILL stat t_thread)", P,
      "    @atomic gd.modules.gc_sync.statistics_predicates -= 1       # ATOMIC_DEC(&GD->statistics.predicates)\n", ""),
    m("KEYS-S7 '$vm_assert'/3 counts no clause (KILL stat t_vm_assert)", "src/pl-comp.jl",
      "    ATOMIC_ADD(gd, Val(:statistics_clauses), 1)                 # ATOMIC_INC(&GD->statistics.clauses)\n    if orig", "    if orig"),
    m("KEYS-S8 '$vm_assert'/3 counts its code words once (KILL stat t_codes_vm)", "src/pl-comp.jl",
      "    ATOMIC_ADD(gd, Val(:statistics_codes), length(cl.codes))    # GD->statistics.codes += clause.code_size\n", ""),
    m("KEYS-S9 a new procedure's definition is not counted (KILL stat t_assert_new, t_dynamic, t_thread_local)", P,
      "    def = newDefinition(name, arity, m, true)\n    _userpred(name) && set(def, TRACE_ME)                # resetProcedure",
      "    def = newDefinition(name, arity, m, true)\n    @atomic m.code_gc.statistics_predicates -= 1\n    _userpred(name) && set(def, TRACE_ME)                # resetProcedure"),
    # S13KEYS2: '$get_clause_attribute'/3, set_stream/2 (test_s13keys_sset.pl)
    m("KEYS-A1 the clause attribute fact takes on and off, as PL_unify_bool (KILL sset t_fact)", P,
      "        return PL_unify_atom(ld, value, mk_sym(T, Symbol(fact))) ? FTRUE : FFALSE", "        return PL_unify_bool(ld, value, fact) ? FTRUE : FFALSE"),
    m("KEYS-A2 the clause attribute erased takes on and off (KILL sset t_erased)", P,
      "        return PL_unify_atom(ld, value, mk_sym(T, Symbol(erased))) ? FTRUE : FFALSE", "        return PL_unify_bool(ld, value, erased) ? FTRUE : FFALSE"),
    m("KEYS-A3 set_stream(S, representation_errors(none)) leaves the mode (KILL sset t_representation_none)", "src/os/pl-file.jl",
      "        s.flags &= ~(SIO_REPXML | SIO_REPPL | SIO_REPPLU)\n\n        if _sym_is(val, :error)", "        if _sym_is(val, :error)"),
    m("KEYS-A4 a timeout no int holds is the largest int (KILL sset t_timeout_big)", "src/os/pl-file.jl",
      "            tmo = -2147483649.0 < ms < 2147483648.0 ? trunc(Int, ms) : 0", "            tmo = -2147483649.0 < ms < 2147483648.0 ? trunc(Int, ms) : 2147483647"),
    # S13KEYS2: threads, engines, queues, mutexes (test_s13keys_thr.pl)
    m("KEYS-T1 a thread made without a class option is of class system (KILL thr t_create_class, t_thread_done)", "src/pl-thread.jl",
      "    info.class = class === nothing ? mk_sym(T, :user) : class::T", "    info.class = class === nothing ? mk_sym(T, :system) : class::T"),
    m("KEYS-T2 queue_max_size of thread_create/3 is dropped (KILL thr t_create_queue)", "src/pl-thread.jl",
      "    attr.max_queue_size = queue_max\n", "    attr.max_queue_size = 0\n"),
    m("KEYS-T3 stack_limit(inf) of an engine is refused (KILL thr t_engine_limit_inf)", "src/pl-thread.jl",
      "    PL_option_t(:stack_limit, OPT_SIZE | OPT_INF),", "    PL_option_t(:stack_limit, OPT_SIZE),"),
    m("KEYS-T4 an unbounded queue has max_size(0) (KILL thr t_queue_anonymous)", "src/pl-thread.jl",
      "    ms = q.max_size\n    if ms != 0", "    ms = q.max_size\n    if true"),
    m("KEYS-T5 a timeout below 0 scans once (KILL thr t_timeout, t_wait)", "src/pl-thread.jl",
      "        elseif tmo == 0.0\n            dlop = now", "        elseif tmo <= 0.0\n            dlop = now"),
    # S13KEYS2: operators, source files, zip, blob types (test_s13keys_misc.pl)
    m("KEYS-M1 op/3 takes -1 in user too (KILL misc t_op_bad)", "src/pl-op.jl",
      "(p == -1 && m != MODULE_user(gd).index)", "(p == -1)"),
    m("KEYS-M2 the zip level 10 is taken (KILL misc t_zip_options)", "src/pl-zip.jl",
      "    if level < 1 || level > 9\n", "    if level < 1 || level > 10\n"),
    m("KEYS-M3 the attribute from_state of a file not loaded is true (KILL misc t_src_bad)", "src/pl-srcfile.jl",
      "PL_unify_bool(ld, A3, sf === nothing ? false : sf.from_state)", "PL_unify_bool(ld, A3, sf === nothing ? true : sf.from_state)"),
    m("KEYS-M4 a zip entry is read as binary by default (KILL misc t_zip_open)", "src/pl-zip.jl",
      "    type = vals[1] isa T ? vals[1]::T : mk_sym(T, :text)", "    type = vals[1] isa T ? vals[1]::T : mk_sym(T, :binary)"),
    m("KEYS-M5 the blob type undo ranks before zipper (KILL misc t_ranks)", "src/pl-setup.jl",
      "    initUndo!(atoms)    ", "    nothing    "),
    # S13KEYS2: open/4, write_term/2, read_term/2, format/2 (test_s13keys_io.pl)
    m("KEYS-I1 open/4 takes an unknown lock (KILL io t_open_atom)", "src/os/pl-file.jl",
      "            PL_error(ld, ERR_DOMAIN, mk_sym(T, :lock), l)\n            return nothing\n", ""),
    m("KEYS-I2 newline is checked for a binary stream too (KILL io t_open_atom)", "src/os/pl-file.jl",
      "    if newline !== nothing && !_sym_is(type, :binary)", "    if newline !== nothing"),
    m("KEYS-I3 write_term's priority is 999 by default (KILL io t_write_priority)", "src/pl-write.jl",
      "    priority = something(vals[20], 1200)::Int\n    partial", "    priority = something(vals[20], 999)::Int\n    partial"),
    m("KEYS-I4 read_term's module(M) of no module fails (KILL io t_read_wrong)", "src/pl-read.jl",
      "        m = isCurrentModule(gd.modules, mname::T)\n        m === nothing && (m = MODULE_user(gd))\n        set_module_read_data(rd, m.index)",
      "        m = isCurrentModule(gd.modules, mname::T)\n        m === nothing && return false\n        set_module_read_data(rd, m.index)"),
    m("KEYS-I5 ~I takes any group size (KILL io t_format_limit)", "src/os/pl-fmt.jl",
      "(arg < 0 || arg >= typemax(Int8))", "(arg < 0)"),
]
