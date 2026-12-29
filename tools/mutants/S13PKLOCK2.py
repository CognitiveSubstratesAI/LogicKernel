# ORIGINAL: S13PKLOCK2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13PKLOCK2.py - the tables all threads share. NOT RUN (edit-only). A `K` id names the row of TK that kills it, an `L` id
# that of TL. RACE: killed by two threads that meet, so one run in many may pass.
TK = "test/core_lang/test_s13pklock2_wb.jl"
TL = "test/library/test_s13pklock2_pkg_wb.jl"
TF = "test/core_lang/test_flaggap1_swipl.jl"
TP = "test/core_lang/test_prolog_flag_swipl.jl"
TX = "test/core_lang/test_format_predicate_swipl.jl"
TW = "test/core_lang/test_top1b_wrap_swipl.jl"
TT = "test/core_lang/test_thr_t2_class_a_swipl.jl"
TD = "test/core_lang/test_tabling_state_swipl.jl"
TE = "test/library/test_s13edit1_wb.jl"
TC = "test/library/test_s13pdt_wb.jl"
TA = "test/library/test_s13leafm2_time_types.jl"
TN = "test/core_lang/test_s13ptab_swipl.jl"
TS = "test/thread/test_s13stress_swipl.jl"          # threads on one table: may see a row, need not
TU = "test/library/test_s13stresspkg_swipl.jl"      # the same for the packages
TARGETS = [TK, TL, TF, TP, TX, TW, TT, TD, TE, TC, TA, TN, TS, TU]
PF = "src/os/pl-prologflag.jl"
I = "src/pl-incl.jl"
G = "src/pl-global.jl"
S = "src/os/pl-stream.jl"
H = "src/pl-thread.jl"
CT = "packages/clib/time.jl"


def m(i, file, old, new, targets):
    return dict(id="S13PKLOCK2-" + i, file=file, targets=targets, old=old, new=new)


ADD = """        @assert !haskey(tab.table, w) "addNewHTableWP: the table holds the flag already"
        push!(tab.names, k)
        push!(tab.entries, f)
        tab.table[w] = f
"""

MUTANTS = [
    m("1 a flag lookup takes the writers' lock (KILL K1)", PF, "    return get(tab.table, w, nothing)\n",
      "    return @lock tab.table.lock get(tab.table, w, nothing)\n", [TK]),
    m("2 checkPrologFlagsAccess takes L_PLFLAG (KILL K1)", PF, "        for i in eachindex(tbl.entries)                 # FOR_TABLE",
      "        PL_LOCK(gd, L_PLFLAG)\n        PL_UNLOCK(gd, L_PLFLAG)\n        for i in eachindex(tbl.entries)                 # FOR_TABLE", [TK]),
    m("3 an add of a flag takes no lock (KILL K3)", PF,
      "    lock(tab.entries.lock)\n    try\n" + ADD + "    finally\n        unlock(tab.entries.lock)\n    end\n", ADD, [TK, TF, TP, TS]),
    m("4 the flag goes before its name (KILL K2, RACE)", PF, "        push!(tab.names, k)\n        push!(tab.entries, f)\n",
      "        push!(tab.entries, f)\n        push!(tab.names, k)\n", [TK]),
    m("5 a deleted flag keeps its slot (KILL K2)", PF, "    tab.entries[i::Int] = nothing\n", "", [TK, TP]),
    m("6 pop! leaves the value (KILL K2, K4)", I, "        @atomic :release kvs.values[i] = nothing\n", "", [TK, TN, TP]),
    m("7 pop! answers the default (KILL K4)", I, "        return value\n    finally\n        unlock(t.lock)\n",
      "        return default\n    finally\n        unlock(t.lock)\n", [TK, TT]),
    m("8 the alias table is a Dict (KILL K4 isa)", I, "const thread_table::name_table{UInt64, UInt64} ",
      "const thread_table::Dict{UInt64, UInt64} ", [TK, TT, TS]),
    m("9 the table of debugged classes is a Dict (KILL K5 isa)", I, "const debug_classes::name_table{UInt64, Bool} ",
      "const debug_classes::Dict{UInt64, Bool} ", [TK]),
    m("10 the delay infos are a Dict (KILL K7 isa)", G, "tabling_answer_delay_infos::name_table{Int, delay_info} ",
      "tabling_answer_delay_infos::Dict{Int, delay_info} ", [TK, TD]),
    m("11 format_predicate/2 takes no lock (KILL K6)", "src/os/pl-fmt.jl", "    @lock tbl.lock begin ", "    begin ", [TK, TX, TS]),
    m("12 a record is added in place (KILL K8)", S, "        @atomic :release l.items = AbstractSfilter[x; old]\n",
      "        pushfirst!(old, x)\n", [TK, TE]),
    m("13 a record is taken out in place (KILL K8)", S, "        @atomic :release l.items = filter(y -> y !== x, old)\n",
      "        filter!(y -> y !== x, old)\n", [TK, TE, TC]),
    m("14 an engine is entered without the lock (KILL K9)", S,
      "    @lock tbl.lock begin                                    # two engines", "    begin                                    # two engines", [TK, TW]),
    m("15 an entry is freed without the lock (KILL K9)", S, "    @lock tbl.lock if 1 <= i <= length(tbl.entries)\n",
      "    if 1 <= i <= length(tbl.entries)\n", [TK, TW]),
    m("16 an engine is read without the lock (KILL K9)", S, "@lock t.lock t.entries[i]\n", "t.entries[i]\n", [TK, TW]),
    m("17 a copy shares the lock (KILL K9)", "src/gd_template.jl", "LDTable(_copy_stream_free(collect(x)))",
      "LDTable(_copy_stream_free(collect(x)), x.lock)", [TK, TW]),
    m("26 the copy of a database has no alias and no debugged class (KILL K5)", "src/gd_template.jl",
      "            elseif ft <: Union{Dict, name_table}\n", "            elseif ft <: Dict\n", [TK, TT]),
    m("18 a parser's number is the length, no lock (KILL L5)", "packages/semweb/turtle.jl",
      "    n = registry_add!(gd.turtle_parsers, ttl_parser_symbol{T}(ts, TTL_PARSER_MAGIC)) ",
      "    n = length(push!(gd.turtle_parsers, ttl_parser_symbol{T}(ts, TTL_PARSER_MAGIC))) ", [TL, TU]),
    m("19 an alarm is made under the schedule's lock (KILL L1)", CT,
      "    lock(s.events_lock)\n    ev = try\n", "    lock(s.cond)\n    unlock(s.cond)\n    ev = try\n", [TL, TA]),
    m("20 an alarm is freed without the lock (KILL L1)", CT, "    @lock s.events_lock begin\n", "    begin\n", [TL, TA, TU]),
    m("21 an alarm is found without the lock (KILL L1)", CT, "(@lock sched.events_lock sched.events[serial])", "(sched.events[serial])",
      [TL, TA, TU]),
    m("22 a socket is found without the lock (KILL L2)", "packages/clib/nonblockio.jl",
      "    @lock NBIO_LOCK get(NBIO_SOCKETS, id, nothing)\n", "    get(NBIO_SOCKETS, id, nothing)\n", [TL, TU]),
    m("23 a connection is found without the lock (KILL L3)", "packages/odbc/odbc.jl", "@lock st.mutex get(st.by_id, ptr, nothing)",
      "get(st.by_id, ptr, nothing)", [TL]),
    m("24 a statement is found without the lock (KILL L3)", "packages/odbc/odbc_exec.jl",
      "    return @lock st.context_mutex get(st.statements, ", "    return get(st.statements, ", [TL]),
    m("25 the retry of in_table/3 takes no lock (KILL L4)", "packages/table/table.jl", "(@lock st.lock st.queries[k])",
      "(st.queries[k])", [TL, TU]),
]
