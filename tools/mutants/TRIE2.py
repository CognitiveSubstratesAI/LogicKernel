# ORIGINAL: TRIE2's mutant list — the children accessors and the atom-GC refusals of pl-trie.c carry PORT markers; the list itself has no swipl-devel counterpart.
# tools/mutants/TRIE2.py — the mutation battery of the 14 pl-trie.c functions coded by TRIE1 (commit 032f56ce8, swipl-devel 18168e62) in
# src/pl-trie.jl: load_children, publish_children!, lock_children, unlock_children (the children word of a node and the write lock,
# pl-trie.c :515-531, :692-716) and the atom references acquire_key, release_key,
# register_trie_clause_atom; the functions of the chunk list and the marking are in tools/mutants/S13AGM2.py.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as TRIE1.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, `targets`, optional `equivalent`.
# Each id names its KILL, the assertion that must fail, in test/core_lang/test_trie_swipl.jl (TW), the testset "trie accessors: load/publish
# children, the no-op write lock" (function `_tr_acc_rows`, run on the three term types by the file's `_TT` and `_TW`).
# TARGETS (audit D-0238): the test files that run the mutated code. No ported function calls these 14 (the refusals have no caller, the
#   accessors are called by the TW rows only; the static-analysis manifest only types them), so TW is the one file that sees them; the
#   boot path and the predicate files (test_trie_preds_swipl.jl, test_trie_gen_swipl.jl, test_trie_attvar_swipl.jl) never reach them.
# VERDICTS: the CI mutation battery runs one fresh process per mutant and its verdicts are authoritative.
# PIECE 2 (the functions coded after TRIE1: write_trie_ref, release_trie_ref, save_trie, load_trie, unify_node_id, start_trie_code,
#   clean_trie_compile_state; rows in the testset "trie blob hooks, unify_node_id, start_trie_code, clean_trie_compile_state", `_tr_hook_rows`):
#   `unify_node_id` is also the data step of `trie_gen_unify_data` (the `$trie_gen_node/3` handle), so TR2-N1 and TR2-N2 list the files that
#   read that handle: TG (t17), TP, TA (audit D-0238).
# DEFERRED KILL (audit D-0374 item 2): TR2-S2 (the wording of save_trie's warning): the row runs with the report of the warning off, no row
#   reads the text; it must SURVIVE until a row collects the message through `user:message_hook/3`.
# Otherwise no equivalent mutant is declared. Every `old` was counted EXACTLY once in src/pl-trie.jl by a python3 -I script (no Julia ran);
#   `new` != `old`; no duplicate id. RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
TW = "test/core_lang/test_trie_swipl.jl"
TG = "test/core_lang/test_trie_gen_swipl.jl"
TP = "test/core_lang/test_trie_preds_swipl.jl"
TA = "test/core_lang/test_trie_attvar_swipl.jl"
TARGETS = [TW, TG, TP, TA]
T = [TW]
TN = [TW, TG, TP, TA]
F = "src/pl-trie.jl"

LC = "    c = tr.nodes[nid].children\n    MEMORY_ACQUIRE()\n"
PC = "    tr.nodes[nid].children = c\n    return nothing\n"
UK = "unlock_children(m::Nothing)::Nothing = nothing"

MUTANTS = [
    dict(id="TR2-L1 load_children reads the root node, not node `nid` (KILL TW `_tr_acc_rows`: `load_children(tr, ids[1]) == 0`, the leaf)",
         file=F, targets=T, old=LC, new="    c = tr.nodes[1].children\n    MEMORY_ACQUIRE()\n"),
    dict(id="TR2-L2 load_children drops the low bit, the single-child tag (KILL TW `_tr_acc_rows`: `load_children(tr, ids[2]) == (7 << 1) | 1`)",
         file=F, targets=T, old=LC, new="    c = tr.nodes[nid].children & ~1\n    MEMORY_ACQUIRE()\n"),
    dict(id="TR2-P1 publish_children! stores into the root node (KILL TW `_tr_acc_rows`: `tr.nodes[ids[2]].children == (7 << 1) | 1`)",
         file=F, targets=T, old=PC, new="    tr.nodes[1].children = c\n    return nothing\n"),
    dict(id="TR2-P2 publish_children! drops the low bit of the word (KILL TW `_tr_acc_rows`: `tr.nodes[ids[2]].children == (7 << 1) | 1`)",
         file=F, targets=T, old=PC, new="    tr.nodes[nid].children = c & ~1\n    return nothing\n"),
    dict(id="TR2-P3 publish_children! stores nothing (KILL TW `_tr_acc_rows`: `tr.nodes[ids[2]].children == (7 << 1) | 1`)",
         file=F, targets=T, old=PC, new="    tr.nodes[nid].children\n    return nothing\n"),
    dict(id="TR2-P4 publish_children! returns the word, not nothing (KILL TW `_tr_acc_rows`: `publish_children!(...) === nothing`)",
         file=F, targets=T, old=PC, new="    tr.nodes[nid].children = c\n    return c\n"),
    dict(id="TR2-K2 unlock_children takes any handle (KILL TW `_tr_acc_rows`: `@test_throws MethodError LK.unlock_children(1)`)",
         file=F, targets=T, old=UK, new="unlock_children(m::Any)::Nothing = nothing"),
    dict(id="TR2-K3 unlock_children returns true (KILL TW `_tr_acc_rows`: `unlock_children(m) === nothing`)",
         file=F, targets=T, old=UK, new="unlock_children(m::Nothing)::Any = true"),
]

SK = "    st.try_ = false\n    st.last_is_fail = false\n    st.maxvar = 0\n    st.has_attvars = false\n"
SE = "    empty!(st.codes)\n    empty!(st.literals)\n    st.try_ = false\n"
CE = "    empty!(st.codes)\n    empty!(st.literals)\n    st.else_loc = 0\n"
RT = "    trie_destroy(gd, t, ld)\n    return true\n"
WARN = 'return PL_warningX(gd, ld, "Cannot save reference to " * write_trie_ref(gd, aref))'
HND = '    return PL_unify_pointer(ld, t, trie_node_handle(tr, nid))'
UND = "    return unify_node_id(ld, Data, tr, nid, nothing)"

MUTANTS += [
    dict(id="TR2-W1 write_trie_ref writes the number in decimal (KILL TW `_tr_hook_rows`: trie 17 is `<trie>(0x11)`)",
         file=F, targets=T, old="string(t.serial; base=16)", new="string(t.serial; base=10)"),
    dict(id="TR2-W2 write_trie_ref leaves the `0x` out (KILL TW `_tr_hook_rows`: `<trie>(0x11)`)",
         file=F, targets=T, old='"<trie>(0x" * string(', new='"<trie>(" * string('),
    dict(id="TR2-D1 release_trie_ref does not destroy the trie (KILL TW `_tr_hook_rows`: `tr.magic == TRIE_CMAGIC`)",
         file=F, targets=T, old='    if t.flags & TRIE_LOCAL == 0\n        trie_destroy(gd, t, ld)\n',
         new='    if t.flags & TRIE_LOCAL == 0\n        nothing\n'),
    dict(id="TR2-D2 release_trie_ref answers false (KILL TW `_tr_hook_rows`: `release_trie_ref(gd, w) === true`)",
         file=F, targets=T, old='        _trie_symbol_cas!(gd, t, aref, word(0))\n    end\n    return true\n',
         new='        _trie_symbol_cas!(gd, t, aref, word(0))\n    end\n    return false\n'),
    dict(id="TR2-S1 save_trie answers true without the warning (KILL TW `_tr_hook_rows`: `save_trie(gd, ld, w) === false`)",
         file=F, targets=T, old=WARN, new="return true"),
    dict(id="TR2-S2 save_trie's warning reads `Cannot save ref to` (DEFERRED KILL: no row reads the text, see the header)",
         file=F, targets=T, old='"Cannot save reference to "', new='"Cannot save ref to "',
         equivalent="DEFERRED KILL: owner a row that collects the warning through user:message_hook/3"),
    dict(id="TR2-LT1 load_trie takes three characters of the text (KILL TW `_tr_hook_rows`: `sym_text(load_trie(ld)) == \"<saved-trie-ref>\"`)",
         file=F, targets=T, old='codeunits("<saved-trie-ref>")', new='codeunits("<sa")'),
    dict(id="TR2-LT2 load_trie makes the atom `<saved-trie>` (KILL TW `_tr_hook_rows`: the text)",
         file=F, targets=T, old='codeunits("<saved-trie-ref>")', new='codeunits("<saved-trie>")'),
    dict(id="TR2-N1 unify_node_id unifies the handle of the next node (KILL TW `_tr_hook_rows`: `PL_get_int64 == trie_node_handle(tr, 5)`; TG t17)",
         file=F, targets=TN, old=HND, new='    return PL_unify_pointer(ld, t, trie_node_handle(tr, nid + 1))'),
    dict(id="TR2-N2 trie_gen_unify_data unifies the bare node id (KILL TG t17, the handle of `$trie_gen_node/3`)",
         file=F, targets=TN, old=UND, new="    return PL_unify_int64(ld, Data, nid)"),
    dict(id="TR2-C1 start_trie_code keeps the code (KILL TW `_tr_hook_rows`: `isempty(st.codes)`)",
         file=F, targets=T, old=SE, new="    empty!(st.literals)\n    st.try_ = false\n"),
    dict(id="TR2-C2 start_trie_code keeps the literals (KILL TW `_tr_hook_rows`: `isempty(st.literals)`)",
         file=F, targets=T, old=SE, new="    empty!(st.codes)\n    st.try_ = false\n"),
    dict(id="TR2-C3 start_trie_code leaves `try_` set (KILL TW `_tr_hook_rows`: `!st.try_`)",
         file=F, targets=T, old=SK, new=SK.replace("    st.try_ = false\n", "")),
    dict(id="TR2-C4 start_trie_code leaves `last_is_fail` set (KILL TW `_tr_hook_rows`: `!st.last_is_fail`)",
         file=F, targets=T, old=SK, new=SK.replace("    st.last_is_fail = false\n", "")),
    dict(id="TR2-C5 start_trie_code leaves `maxvar` (KILL TW `_tr_hook_rows`: `st.maxvar == 0`)",
         file=F, targets=T, old=SK, new=SK.replace("    st.maxvar = 0\n", "")),
    dict(id="TR2-C6 start_trie_code leaves `has_attvars` set (KILL TW `_tr_hook_rows`: `!st.has_attvars`)",
         file=F, targets=T, old=SK, new=SK.replace("    st.has_attvars = false\n", "")),
    dict(id="TR2-C7 start_trie_code does not check the pending else (KILL TW `_tr_hook_rows`: `@test_throws ErrorException`)",
         file=F, targets=T, old='st.else_loc == 0 || error("start_trie_code: an else is pending")',
         new="st.else_loc == 0 || nothing"),
    dict(id="TR2-C8 start_trie_code answers false (KILL TW `_tr_hook_rows`: `start_trie_code(st) === true`)",
         file=F, targets=T, old="    st.has_attvars = false\n    return true\n", new="    st.has_attvars = false\n    return false\n"),
    dict(id="TR2-E1 clean_trie_compile_state keeps the code (KILL TW `_tr_hook_rows`: `isempty(st.codes)` after the clean)",
         file=F, targets=T, old=CE, new="    empty!(st.literals)\n    st.else_loc = 0\n"),
    dict(id="TR2-E2 clean_trie_compile_state keeps the literals (KILL TW `_tr_hook_rows`: `isempty(st.literals)` after the clean)",
         file=F, targets=T, old=CE, new="    empty!(st.codes)\n    st.else_loc = 0\n"),
    dict(id="TR2-E3 clean_trie_compile_state keeps the else chain (KILL TW `_tr_hook_rows`: `st.else_loc == 0`; the row sets it again before the clean)",
         file=F, targets=T, old=CE, new="    empty!(st.codes)\n    empty!(st.literals)\n"),
]
