# ORIGINAL: S13RULED1's mutant list, the named divergences of the core and their rows - a test tool with no twin in swipl-devel. NOT RUN
# (edit-only step).
T = "test/core_lang/test_s13ruled1_wb.jl"
TP = "test/core_lang/test_s13ptab_swipl.jl"
TD = "test/core_lang/test_s13divproc_wb.jl"
TW = "test/core_lang/test_wrap_swipl.jl"
TS = "test/core_lang/test_supgap1.jl"
TT = "test/core_lang/test_trie_swipl.jl"
TR = "test/core_lang/test_trie_preds_swipl.jl"
TX = "test/thread/test_s13stress_swipl.jl"
TF = "test/db/test_flag_swipl.jl"
TM = "test/library/test_s13cmemf_swipl.jl"
TB = "test/core_lang/test_s13big1_swipl.jl"
TI = "test/core_lang/test_struct_d.jl"
TC = "test/core_lang/test_proc1_swipl.jl"
TARGETS = [T, TP, TD, TW, TS, TT, TR, TX, TF, TM, TB, TI, TC]
P = "src/pl-proc.jl"


def m(i, file, old, new, targets):
    return dict(id="S13RULED1-" + i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("1 the procedure that lost the race stays counted (KILL the row of the race)", P,
      "            @atomic m.definitions -= 1                   # unallocProcedure(proc): `m` is in use, so no candidate\n", "", [T, TP, TD]),
    m("2 the predicate that lost the race stays in the statistics (KILL the row of the race)", P,
      "            @atomic m.code_gc.statistics_predicates -= 1\n            return oproc\n", "            return oproc\n", [T, TP, TD]),
    m("3 a freed node is taken out of its trie (KILL the trie row)", "src/pl-trie.jl",
      "            push!(tr.free_ids, nid)\n",
      "            push!(tr.free_ids, nid)\n            tr.nodes[nid] = trie_node(UInt64(0), UInt64(0), 0, 0, UInt32(0), nothing)\n", [T, TT, TR]),
    m("4 a record is not looked at again under the lock (KILL the erase row)", "src/pl-rec.jl",
      "            rref.record === nothing && return FFALSE\n            l = rref.list                                       # l = r->list\n",
      "            l = rref.list                                       # l = r->list\n", [T, TX]),
    # 5 and 6 (the clause references the predicate has now, not those of the codes read) went with the merge: code and table are read as one pair
    # (`installed_supervisor`), S13RULE1E-W2 is that mutant
    m("7 current_flag/1 leaves out the flag made last (KILL the current_flag row)", "src/pl-flag.jl",
      "        unifyKey(ld, k, key) || continue ", "        (key != gd.flags_order[end] && unifyKey(ld, k, key)) || continue ", [T, TF]),
    m("8 a size above typemax(Int) is taken as it is (KILL the ext_size row)", "src/pl-rec.jl",
      "    return v > (typemax(Int) % UInt) ? -1 : Int(v)\n", "    return v % Int\n", [T, TM]),
    m("9 the procedure of the last reference is not marked freed (KILL the row of a freed procedure)", P,
      "    flags & PROC_FREED == 0 && (@atomicreplace proc.flags flags => flags | PROC_FREED)\n", "", [T, TB]),
    m("10 a definition lingers without L_MISC (KILL the lingering row)", P,
      "    PL_LOCK(gd, L_MISC)\n    try\n        m.lingering = list_cell{Definition{T}}(def, m.lingering)    # c->value = def; c->next = o; m->lingering = c\n    finally\n        PL_UNLOCK(gd, L_MISC)\n    end\n",
      "    m.lingering = list_cell{Definition{T}}(def, m.lingering)\n", [T, TI, TC]),
]
