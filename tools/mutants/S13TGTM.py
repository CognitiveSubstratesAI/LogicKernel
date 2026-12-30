# ORIGINAL: S13TGTM's mutant list - no swipl-devel counterpart.
# tools/mutants/S13TGTM.py - the write barrier of the generational collector (every store into a cell that may be old: src/pl-wam.jl's trie
# state cells, Trail, TrailAssignment, setarg, gen_assign), its decision and its remembered set (src/pl-gcdriver.jl), and the two files that
# name a version (PLVERSION, tools/SYNC_TARGET).
#   tools/mutate.sh run tools/mutants/S13TGTM.py
T = "test/core_lang/test_s13tgtm_gengc_wb.jl"
AT = "test/core_lang/test_atom_table.jl"
PC = "test/test_port_check.jl"
TARGETS = [T, AT, PC, "test/core_lang/test_trie_compiled_swipl.jl"]
W = "src/pl-wam.jl"
D = "src/pl-gcdriver.jl"


def m(id, file, old, new, targets=None, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T], **kw)


C0 = "_trie_state_cell(ld, FR, 0)"
MUTANTS = [
    # ---- the trie state cells: a plain store (KILL push, pop and unwind; T_FUNCTOR and T_ATTVARA)
    m("S13TGTM-T1 push: TrieArgStackP without the barrier", W,
      "gen_assign(ld, s, consPtr(a, TAG_COMPOUND | STG_GLOBAL))", "ld.gstack[s] = consPtr(a, TAG_COMPOUND | STG_GLOBAL)"),
    m("S13TGTM-T2 pop: TrieTermP without the barrier", W,
      "gen_assign(ld, _trie_state_cell(ld, fr, 0), ld.gstack[a + 1])", "ld.gstack[_trie_state_cell(ld, fr, 0)] = ld.gstack[a + 1]"),
    m("S13TGTM-T3 pop: TrieArgStackP without the barrier", W,
      "gen_assign(ld, s, ld.gstack[a + 3])", "ld.gstack[s] = ld.gstack[a + 3]"),
    m("S13TGTM-T4 unwind: TrieTermP without the barrier", W,
      "gen_assign(ld, _trie_state_cell(ld, fr, 0), ld.gstack[as + 1])", "ld.gstack[_trie_state_cell(ld, fr, 0)] = ld.gstack[as + 1]"),
    m("S13TGTM-T5 T_FUNCTOR, write: TrieTermP without the barrier", W,
      "gen_assign(ld, " + C0 + ", tf_c)", "ld.gstack[" + C0 + "] = tf_c"),
    m("S13TGTM-T6 T_FUNCTOR, read: TrieTermP without the barrier", W,
      "gen_assign(ld, " + C0 + ", tf_w)", "ld.gstack[" + C0 + "] = tf_w"),
    m("S13TGTM-T7 T_ATTVARA: TrieTermP without the barrier", W,
      "gen_assign(ld, " + C0 + ", ta_tuple)", "ld.gstack[" + C0 + "] = ta_tuple"),
    # ---- the sites upstream has
    m("S13TGTM-B1 Trail and varBindConst remember nothing (KILL a binding)", "src/pl-attvar.jl",
      "        p <= ld.gen_bar && gen_remember(ld, p)      # old generation\n", ""),
    m("S13TGTM-B2 TrailAssignment remembers nothing (KILL TrailAssignment, setarg/3)", W,
      "    elseif p <= ld.gen_bar                          # old generation (V10.1.21)\n        gen_remember(ld, p)\n", ""),
    m("S13TGTM-B3 nb_setarg remembers nothing (KILL nb_linkarg/3)", "src/pl-prims.jl",
      "        gen_remember(ld, apos)\n", "        nothing\n"),
    m("S13TGTM-B4 gen_assign remembers nothing (KILL a store without the barrier)", D,
      "    p <= ld.gen_bar && gen_remember(ld, p)\n    ld.gstack[p] = w\n", "    ld.gstack[p] = w\n"),
    m("S13TGTM-B5 gen_assign leaves the last old cell out (KILL a minor collection; every row whose cell is the last)", D,
      "    p <= ld.gen_bar && gen_remember(ld, p)\n    ld.gstack[p] = w\n", "    p < ld.gen_bar && gen_remember(ld, p)\n    ld.gstack[p] = w\n"),
    # ---- the remembered set and the decision
    m("S13TGTM-R1 the overflow is not noted (KILL gen_remember)", D, "            r.overflow = true\n", ""),
    m("S13TGTM-R2 the last cell is remembered again (KILL gen_remember)", D,
      "    c > 0 && r.addrs[c] == p && return nothing\n", ""),
    m("S13TGTM-R3 a user's collection may be minor (KILL gen_minor_gc)", D, " || reason == GC_USER ||\n", " ||\n"),
    m("S13TGTM-R4 51 minor collections in a row (KILL gen_minor_gc)", D, "    ld.gc.minor_count >= 50 && return false\n",
      "    ld.gc.minor_count > 50 && return false\n"),
    m("S13TGTM-R5 force_major stays set (KILL gen_minor_gc)", D, "        ld.gc.force_major = false\n        return false\n", "        return false\n"),
    # ---- the versions
    m("S13TGTM-V1 PLVERSION one lower (KILL PLVERSION is the version tools/SWIPL_VERSION names)", "src/os/pl-prologflag.jl",
      "const PLVERSION = 110004\n", "const PLVERSION = 110003\n", [AT]),
    m("S13TGTM-V2 a SYNC_TARGET without a commit is no sync (KILL NEW_AT_TARGET, the reader)", "tools/sync_target.jl",
      "    length(found) == 1 ||\n", "    isempty(found) && return nothing\n    length(found) == 1 ||\n", [PC]),
    m("S13TGTM-V3 the first of two commits is taken (KILL NEW_AT_TARGET, the reader)", "tools/sync_target.jl",
      "    length(found) == 1 ||\n", "    length(found) >= 1 ||\n", [PC]),
]
