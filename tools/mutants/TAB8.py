# ORIGINAL: TAB8's mutant list - the stack S08 (TABLING) pieces that had no mutants: SURGE-S22 (the O_DEBUG prints of pl-tabling.c and
# `put_delay_info`), SURGE-S8 (the `=@=` cell helpers `init_agenda`, `univ`, `reset_terms` of pl-variant.c) and pl-termset.c (the AA tree
# of term references, src/pl-termset.jl). No twin in swipl-devel.
# tools/mutants/TAB8.py. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once in its file), `new`, `targets`, and
# `equivalent=` (file:line and the reason) for a mutant no test can tell from the original. Nothing was compiled or run: the verdicts are
# the battery's. Every `old` was counted to occur exactly once in its file and every `new` differs (python3 -I, evidence/TAB-S08B).
# TARGETS (audit D-0238):
#   * pl-termset.jl: its only caller is test_variant_termset_swipl.jl (grep term_set/TermNode over src and test).
#   * the prints of pl-tabling.c (`print_worklist`, `print_dl_dependency`, `print_delay`, `print_answer`, `print_answer_table`) and
#     `_tbl_debug_term_text` have no caller in src (the `DEBUG` call sites are not kept): test_surge_s22_class_a_swipl.jl alone.
#     `put_delay_info`: its one caller is `print_answer`, and test_variant_termset_swipl.jl calls it directly: both files.
#   * `init_agenda`, `univ`, `reset_terms` and the `=@=` walk of pl-variant.jl on cells: callers `pl_variant2_va`, `pl_not_variant2_va`
#     (`=@=/2`, `\=@=/2`), `is_variant_frame` (pl-alloc.jl, from `non_terminating_recursion`) and `find_dep` / `mono_index_find`
#     (pl-tabling.jl:8856, :8942). CELLS is the termset test plus the files that run them (the three groups are listed at the
#     definition, widened in TAB-S08C from the first six). test_variant_swipl.jl and test_tabling_variant_swipl.jl use the generic
#     `is_variant_ptr` (term layer, `variant(push_start_args(...))`): not listed. `init_agenda` is also run by every walk: CELLS.
# NOT MUTATED (with the reason):
#   * the `"Thread ["` text of `print_answer_table` and the shared-table arm of `variant_table(...)` in the prints: every row of the S22 test
#     builds private tables (TRIE_ISSHARED unset), so the shared arm is not reached by a test (a coverage gap of the test, not of the rows).
#   * `999` (the priority) of `_tbl_debug_term_text`: the terms written (`s22_p(1)`, `ret(7)`) print the same at 999 and at 1200.
#   * the swap of `lm` and `ln` in the `vt_push_args!` calls of the walk: `=@=` is symmetric, the pair order leaves a verdict as it was.
#   * the `ii <= jj` direction of the union in `isomorphic_cells`: either direction merges the two classes.
T = ["test/core_lang/test_variant_termset_swipl.jl"]
S22 = ["test/core_lang/test_surge_s22_class_a_swipl.jl"]
PDI = S22 + T                                   # put_delay_info: the print_answer test and the direct one
# the walk's callers, by what runs it (audit D-0238; each file below was read for a goal or call that EXECUTES it on the kernel):
#   `=@=`/`\=@=` goals run by the kernel (pl_variant2_va, pl_not_variant2_va) or `is_variant_ptr_cells` called directly:
_CELLS_GOALS = [
    "test/core_lang/test_variant_cells.jl",
    "test/core_lang/test_unify_swipl.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_term.jl",
    "test/core_lang/test_tabling_answers_swipl.jl",
    "test/core_lang/test_attvar_wakeup.jl",                  # X =@= Y and f(X) =@= f(Y) with attributed variables
    "test/foreign/test_builtins_swipl.jl",                   # `=@=` among the random goals of the foreign call path
    "test/core_lang/test_gc_upstream_swipl.jl",              # upstream's gc test: H =@= H2, B =@= B2 in run/4
    "test/core_lang/test_trie_gen_swipl.jl",                 # t17: K2 =@= K, run on the kernel through the .pl program
    "test/core_lang/test_trie_compiled_swipl.jl",            # the rows compare answers with R0 =@= R1
    "test/core_lang/test_prims_c_swipl.jl",                  # T =@= T3 in the .pl program
    "test/core_lang/test_tabling_answer_insert_upstream_swipl.jl",   # E2 =@= E, X-Y =@= _-_ (plunit test heads and assertions)
    "test/core_lang/test_tabling_incr_answer_subsumption_upstream_swipl.jl",   # assertion(Found =@= Expected)
    "test/core_lang/test_tabling_monotonic_lazy_upstream_swipl.jl",
    "test/core_lang/test_tabling_monotonic_upstream_swipl.jl",
    "test/core_lang/test_tabling_reeval_upstream_swipl.jl",
    "test/core_lang/test_tabling_reeval_exceptions_upstream_swipl.jl",
    "test/core_lang/test_tabling_wfs_upstream_swipl.jl",     # D =@= [...] in the test head
    "test/core_lang/test_tabling_tb4rows2_swipl.jl",         # m17_tab: K =@= K0
]
#   `is_variant_frame` (pl-alloc.jl, `non_terminating_recursion`, reached by `outOfStack!` of a local overflow): the files whose
#   overflow context shows the optional `cycle` / `non_terminating` / `stack` key (overflow_ctx_common.jl: OVF_OPTIONAL):
_CELLS_FRAME = [
    "test/core_lang/test_stack_overflow_swipl.jl",
    "test/core_lang/test_overflow_context_swipl.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_local_stack.jl",
]
#   the monotonic IDG edge checks (pl-tabling.jl `find_dep` and `mono_index_find`, through `idg_add_child_dep`): the files that
#   declare `as monotonic` tables and dependencies, or add one through `$idg_add_monotonic_dep`:
_CELLS_IDG = [
    "test/core_lang/test_tabling_monotonic_swipl.jl",
    "test/core_lang/test_tabling_tb7rows_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_tb9rows_swipl.jl",
    "test/core_lang/test_tabling_mono_reuse_upstream_swipl.jl",
    "test/core_lang/test_tabling_mono_subsumptive_upstream_swipl.jl",
    "test/core_lang/test_tabling_w2_swipl.jl",
    "test/core_lang/test_tabling_triech_swipl.jl",
    "test/core_lang/test_tabling_transaction_swipl.jl",
    "test/core_lang/test_tabling_events_swipl.jl",
    "test/core_lang/test_tabling_abolish_bulk_upstream_swipl.jl",
]
CELLS = list(dict.fromkeys(T + _CELLS_GOALS + _CELLS_FRAME + _CELLS_IDG))
TARGETS = list(dict.fromkeys(S22 + CELLS))                           # the baseline's (mutate_ci.py plan reads TARGETS): the union
TS = "src/pl-termset.jl"
TB = "src/pl-tabling.jl"
VA = "src/pl-variant.jl"


def m(i, file, old, new, targets, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # ---- pl-termset.c: the constants and the keys
    m("TAB8-ts-chunk", TS, "const TERMNODE_CHUNK = 256", "const TERMNODE_CHUNK = 128", T),
    m("TAB8-ts-chunkvec", TS, "[TermNode() for _ in 1:TERMNODE_CHUNK]", "[TermNode() for _ in 1:(TERMNODE_CHUNK - 1)]", T),
    m("TAB8-ts-key", TS, "@inline keyval(t::term_t)::Int = t", "@inline keyval(t::term_t)::Int = -t", T),
    m("TAB8-ts-node0", TS, "TermNode() = TermNode(0, nothing, nothing, 0)", "TermNode() = TermNode(0, nothing, nothing, 1)", T,
      equivalent="src/pl-termset.jl:27: every node a chunk holds is overwritten by `alloc_node` (key, left, right, level = 1) before the tree "
                 "reads it, so the level of an unused node is never seen"),
    # ---- alloc_node
    m("TAB8-an-full", TS, "c === nothing || c.used >= TERMNODE_CHUNK", "c === nothing || c.used > TERMNODE_CHUNK", T),
    m("TAB8-an-empty", TS, "c === nothing || c.used >= TERMNODE_CHUNK", "c !== nothing || c.used >= TERMNODE_CHUNK", T),
    m("TAB8-an-link", TS, "c = TermNodeChunk(s.chunks)                         # c = malloc",
      "c = TermNodeChunk(nothing)                         # c = malloc", T),
    m("TAB8-an-used", TS, "    c.used += 1\n    n = c.nodes[c.used]", "    c.used += 2\n    n = c.nodes[c.used]", T),
    m("TAB8-an-key", TS, "    n.key = t\n    n.left = nothing", "    n.key = t + 1\n    n.left = nothing", T),
    m("TAB8-an-level", TS, "    n.right = nothing\n    n.level = 1\n", "    n.right = nothing\n    n.level = 2\n", T),
    m("TAB8-an-left", TS, "    n.left = nothing\n    n.right = nothing\n    n.level = 1", "    n.left = n.left\n    n.right = nothing\n    n.level = 1", T,
      equivalent="src/pl-termset.jl:62: a node is taken from a chunk once (`used` only grows, `new_term_set` drops the chunks) and starts as "
                 "`TermNode()` with nothing on both sides, so resetting `left` writes what is already there"),
    # ---- skew
    m("TAB8-sk-left", TS, "if n !== nothing && n.left !== nothing && n.left.level == n.level", "if n !== nothing && n.left.level == n.level", T),
    m("TAB8-sk-level", TS, "n.left !== nothing && n.left.level == n.level", "n.left !== nothing && n.left.level != n.level", T),
    m("TAB8-sk-move", TS, "        n.left = L.right\n        L.right = n\n        return L", "        n.left = nothing\n        L.right = n\n        return L", T),
    m("TAB8-sk-link", TS, "        n.left = L.right\n        L.right = n\n        return L", "        n.left = L.right\n        L.right = L.right\n        return L", T),
    m("TAB8-sk-ret", TS, "        L.right = n\n        return L", "        L.right = n\n        return n", T),
    # ---- split
    m("TAB8-sp-right", TS, "if n !== nothing && n.right !== nothing && n.right.right !== nothing &&",
      "if n !== nothing && n.right.right !== nothing &&", T),
    m("TAB8-sp-rr", TS, "if n !== nothing && n.right !== nothing && n.right.right !== nothing &&",
      "if n !== nothing && n.right !== nothing &&", T),
    m("TAB8-sp-level", TS, "        n.right.right.level == n.level\n", "        n.right.right.level != n.level\n", T),
    m("TAB8-sp-move", TS, "        n.right = R.left\n        R.left = n\n", "        n.right = nothing\n        R.left = n\n", T),
    m("TAB8-sp-link", TS, "        n.right = R.left\n        R.left = n\n", "        n.right = R.left\n        R.left = R.left\n", T),
    m("TAB8-sp-raise", TS, "        R.level += 1\n        return R", "        R.level += 0\n        return R", T),
    m("TAB8-sp-ret", TS, "        R.level += 1\n        return R", "        R.level += 1\n        return n", T),
    # ---- insert_node
    m("TAB8-in-new", TS, "        return (alloc_node(s, t), true)", "        return (alloc_node(s, t), false)", T),
    m("TAB8-in-dup", TS, "        return (n, false)\n    end\n\n    n = skew(n)", "        return (n, true)\n    end\n\n    n = skew(n)", T),
    m("TAB8-in-lt", TS, "    if k < nk\n        n.left, inserted", "    if k > nk\n        n.left, inserted", T),
    m("TAB8-in-gt", TS, "    elseif k > nk\n        n.right, inserted", "    elseif k < nk\n        n.right, inserted", T),
    m("TAB8-in-keys", TS, "k, nk = keyval(t), keyval(n.key)", "k, nk = keyval(n.key), keyval(t)", T),
    m("TAB8-in-skew", TS, "    n = skew(n)\n    n = termset_split(n)\n\n    return (n, inserted)",
      "    n = n\n    n = termset_split(n)\n\n    return (n, inserted)", T),
    m("TAB8-in-split", TS, "    n = skew(n)\n    n = termset_split(n)\n\n    return (n, inserted)",
      "    n = skew(n)\n    n = n\n\n    return (n, inserted)", T),
    m("TAB8-in-inserted", TS, "    return (n, inserted)\nend", "    return (n, true)\nend", T),
    # ---- contains_node
    m("TAB8-cn-lt", TS, "        if k < nk\n            n = n.left\n        elseif k > nk", "        if k > nk\n            n = n.left\n        elseif k > nk", T),
    m("TAB8-cn-left", TS, "        if k < nk\n            n = n.left", "        if k < nk\n            n = n.right", T),
    m("TAB8-cn-right", TS, "        elseif k > nk\n            n = n.right\n        else", "        elseif k > nk\n            n = n.left\n        else", T),
    m("TAB8-cn-found", TS, "        else\n            return true\n        end\n    end\n    return false", "        else\n            return false\n        end\n    end\n    return false", T),
    m("TAB8-cn-miss", TS, "            return true\n        end\n    end\n    return false", "            return true\n        end\n    end\n    return true", T),
    # ---- new_term_set, term_set_destroy, term_set_insert, term_set_contains
    m("TAB8-nt-root", TS, "    s.root = nothing\n    s.chunks = nothing\n    return nothing", "    s.root = s.root\n    s.chunks = nothing\n    return nothing", T),
    m("TAB8-nt-chunks", TS, "    s.root = nothing\n    s.chunks = nothing\n    return nothing", "    s.root = nothing\n    s.chunks = s.chunks\n    return nothing", T),
    m("TAB8-td-chunks", TS, "    s.chunks = nothing\n    s.root = nothing\n    return nothing", "    s.chunks = s.chunks\n    s.root = nothing\n    return nothing", T),
    m("TAB8-td-root", TS, "    s.chunks = nothing\n    s.root = nothing\n    return nothing", "    s.chunks = nothing\n    s.root = s.root\n    return nothing", T),
    m("TAB8-td-free", TS, "        c.next = nothing                                    # free(c)", "        c.next = c.next                                     # free(c)", T,
      equivalent="src/pl-termset.jl:153: `free(c)` is dropping the link; the chunks are unreachable once `s.chunks` is set to nothing (line 156), "
                 "so whether each one keeps its `next` is not observable"),
    m("TAB8-ti-ret", TS, "    s.root, inserted = insert_node(s, s.root, t)\n\n    return inserted", "    s.root, inserted = insert_node(s, s.root, t)\n\n    return true", T),
    m("TAB8-ti-root", TS, "    s.root, inserted = insert_node(s, s.root, t)", "    _, inserted = insert_node(s, s.root, t)", T),
    m("TAB8-tc-neg", TS, "    return contains_node(s.root, t)", "    return !contains_node(s.root, t)", T),
    # ---- pl-variant.c: init_agenda, univ, reset_terms
    m("TAB8-ia-empty", VA, "    empty!(a.stack)\n    return nothing\nend\n\n# PORT: pl-variant.c univ", "    return nothing\nend\n\n# PORT: pl-variant.c univ", CELLS),
    m("TAB8-ia-call", VA, "    @assert isempty(ld.vt_nodes)\n    init_agenda(a)\n", "    @assert isempty(ld.vt_nodes)\n", CELLS,
      equivalent="src/pl-variant.jl:423-430: every `is_variant_ptr_cells` ends with `empty!(a.stack)` (line 430), so the agenda stack is empty when "
                 "the next walk starts; the call of `init_agenda` before the walk empties an empty stack"),
    m("TAB8-un-def", VA, "    return (ld.gstack[f], f + 1)", "    return (ld.gstack[f + 1], f + 1)", CELLS),
    m("TAB8-un-args", VA, "    return (ld.gstack[f], f + 1)", "    return (ld.gstack[f], f + 2)", CELLS),
    m("TAB8-un-arg0", VA, "    return (ld.gstack[f], f + 1)", "    return (ld.gstack[f], f)", CELLS),
    m("TAB8-rt-guard", VA, "    r.bp > 0 && (ld.vt_ids[r.bp] = Int32(0))", "    r.bp >= 0 && (ld.vt_ids[r.bp] = Int32(0))", CELLS),
    m("TAB8-rt-neg", VA, "    r.bp > 0 && (ld.vt_ids[r.bp] = Int32(0))", "    r.bp < 0 && (ld.vt_ids[r.bp] = Int32(0))", CELLS),
    m("TAB8-rt-val", VA, "    r.bp > 0 && (ld.vt_ids[r.bp] = Int32(0))", "    r.bp > 0 && (ld.vt_ids[r.bp] = Int32(1))", CELLS),
    m("TAB8-ip-reset", VA, "        reset_terms(ld, r)\n    end\n    empty!(ld.vt_nodes)", "        nothing\n    end\n    empty!(ld.vt_nodes)", CELLS),
    m("TAB8-ip-nodes", VA, "    empty!(ld.vt_nodes)\n    empty!(a.stack)", "    empty!(a.stack)", CELLS),
    m("TAB8-ip-stack", VA, "    empty!(ld.vt_nodes)\n    empty!(a.stack)", "    empty!(ld.vt_nodes)", CELLS),
    m("TAB8-iso-same", VA, "    i == j && return 1\n    vt_push_args!(a, 0, 0, 1)", "    i == j && return 0\n    vt_push_args!(a, 0, 0, 1)", CELLS),
    m("TAB8-iso-def", VA, "    dm != dn && return 0\n    vt_push_args!(a, lm, ln, arityFunctor(ld.functors, dm))\n    while true",
      "    dm == dn && return 0\n    vt_push_args!(a, lm, ln, arityFunctor(ld.functors, dm))\n    while true", CELLS),
    m("TAB8-iso-args", VA, "    dm != dn && return 0\n    vt_push_args!(a, lm, ln, arityFunctor(ld.functors, dm))\n    while true",
      "    dm != dn && return 0\n    vt_push_args!(a, lm + 1, ln, arityFunctor(ld.functors, dm))\n    while true", CELLS),
    m("TAB8-iso-first", VA, "    dm, lm = univ(ld, ld.vt_nodes[i].orig)      # univ(node_orig(Node(i, buf)), &dm, &lm)\n    dn, ln = univ(ld, ld.vt_nodes[j].orig)",
      "    dm, lm = univ(ld, ld.vt_nodes[j].orig)      # univ(node_orig(Node(i, buf)), &dm, &lm)\n    dn, ln = univ(ld, ld.vt_nodes[j].orig)", CELLS),
    m("TAB8-iso-merge", VA, "        ii == jj && continue\n        dm, lm = univ(ld, ld.vt_nodes[ii].orig)", "        ii != jj && continue\n        dm, lm = univ(ld, ld.vt_nodes[ii].orig)", CELLS),
    m("TAB8-iso-udef", VA, "        dm != dn && return 0\n        if ii <= jj", "        dm == dn && return 0\n        if ii <= jj", CELLS),
    m("TAB8-iso-uargs", VA, "        vt_push_args!(a, lm, ln, arityFunctor(ld.functors, dm))\n    end\nend\n\n# PORT: pl-variant.c variant as variant_cells",
      "        vt_push_args!(a, lm + 1, ln, arityFunctor(ld.functors, dm))\n    end\nend\n\n# PORT: pl-variant.c variant as variant_cells", CELLS),
    m("TAB8-vc-known", VA, "        if kk != 0\n            h = isomorphic_cells(ld, a, kk, j)", "        if kk == 0\n            h = isomorphic_cells(ld, a, kk, j)", CELLS),
    m("TAB8-vc-def", VA, "        dm != dn && return 0\n        ld.vt_nodes[i] = vt_node(mnode.bp, mnode.orig, j, mnode.b)",
      "        dm == dn && return 0\n        ld.vt_nodes[i] = vt_node(mnode.bp, mnode.orig, j, mnode.b)", CELLS),
    m("TAB8-vc-args", VA, "# node_variant(m) = j\n        vt_push_args!(a, lm, ln, arityFunctor(ld.functors, dm))",
      "# node_variant(m) = j\n        vt_push_args!(a, lm, ln + 1, arityFunctor(ld.functors, dm))", CELLS),
    m("TAB8-vc-first", VA, "        dm, lm = univ(ld, mnode.orig)           # univ(node_orig(m), &dm, &lm)", "        dm, lm = univ(ld, ld.vt_nodes[j].orig)  # univ(node_orig(m), &dm, &lm)", CELLS),
    # ---- pl-tabling.c: put_delay_info
    m("TAB8-pd-var", TB, "return PL_put_variable(ld, t) && unify_delay_info(ld, t, tr, nid, skel, false)", "return unify_delay_info(ld, t, tr, nid, skel, false)", PDI),
    m("TAB8-pd-or", TB, "return PL_put_variable(ld, t) && unify_delay_info(ld, t, tr, nid, skel, false)", "return PL_put_variable(ld, t) || unify_delay_info(ld, t, tr, nid, skel, false)", PDI),
    m("TAB8-pd-node", TB, "return PL_put_variable(ld, t) && unify_delay_info(ld, t, tr, nid, skel, false)", "return PL_put_variable(ld, t) && unify_delay_info(ld, t, tr, 1, skel, false)", PDI),
    # ---- pl-tabling.c: _tbl_debug_term_text
    m("TAB8-tt-flags", TB, "PL_write_term(_query_gd(ld), ld, s, t, 999, flags)", "PL_write_term(_query_gd(ld), ld, s, t, 999, 0)", S22),
    m("TAB8-tt-close", TB, "    PL_write_term(_query_gd(ld), ld, s, t, 999, flags)\n    Sclose(s, ld)\n", "    PL_write_term(_query_gd(ld), ld, s, t, 999, flags)\n", S22),
    m("TAB8-tt-size", TB, "return sizep[] > 0 ? String((bufp[]::Vector{UInt8})[1:sizep[]]) : \"\"", "return \"\"", S22),
    m("TAB8-tt-enc", TB, "    s.encoding = ENC_UTF8\n    PL_write_term(_query_gd(ld)", "    PL_write_term(_query_gd(ld)", S22,
      equivalent="src/pl-tabling.jl:1704: every text the S22 test writes is ASCII (`s22_p(1)`, `ret(7)`, `undefined`), the same bytes in the "
                 "memory stream's default encoding and in UTF-8"),
    # ---- print_worklist
    m("TAB8-pw-prefix", TB, "    io = IOBuffer()\n    print(io, prefix)", "    io = IOBuffer()\n    print(io, \"\")", S22),
    m("TAB8-pw-type", TB, "        if c.type == CLUSTER_ANSWERS\n            print(io, \"ACP(\"", "        if c.type != CLUSTER_ANSWERS\n            print(io, \"ACP(\"", S22),
    m("TAB8-pw-acp", TB, "print(io, \"ACP(\", acp_size(c), \")\"", "print(io, \"ACP(\", scp_size(c), \")\"", S22),
    m("TAB8-pw-riac", TB, "c === wl.riac ? \"[RIAC]\" : \"\"", "c !== wl.riac ? \"[RIAC]\" : \"\"", S22),
    m("TAB8-pw-space", TB, "print(io, \"SCP(\", scp_size(c), \") \")", "print(io, \"SCP(\", scp_size(c), \")\")", S22),
    m("TAB8-pw-next", TB, "        c = c.next\n    end\n    print(io, \"\\n\")", "        c = nothing\n    end\n    print(io, \"\\n\")", S22),
    m("TAB8-pw-nl", TB, "    print(io, \"\\n\")\n    _qlf_Sdprintf!(ld, String(take!(io)))", "    print(io, \"\")\n    _qlf_Sdprintf!(ld, String(take!(io)))", S22),
    # ---- print_dl_dependency
    m("TAB8-dd-from", TB, "    if from.variant != 0\n", "    if from.variant == 0\n", S22),
    m("TAB8-dd-to", TB, "    if to.variant != 0\n", "    if to.variant == 0\n", S22),
    m("TAB8-dd-text", TB, "\"Delay list dep from \", from.serial", "\"Delay list dep to \", from.serial", S22),
    m("TAB8-dd-serial", TB, "\") -> \", to.serial, \" (\"", "\") -> \", from.serial, \" (\"", S22),
    # ---- print_delay
    m("TAB8-pe-tilde", TB, "answer != 0 ? \"\" : \"~\",", "answer == 0 ? \"\" : \"~\",", S22),
    m("TAB8-pe-nl", TB, "_tbl_debug_term_text(ld, t, answer != 0 ? 0 : PL_WRT_NEWLINE)", "_tbl_debug_term_text(ld, t, answer != 0 ? PL_WRT_NEWLINE : 0)", S22),
    m("TAB8-pe-guard", TB, "    if answer != 0\n        PL_put_variable(ld, t)", "    if answer == 0\n        PL_put_variable(ld, t)", S22),
    m("TAB8-pe-answer", TB, "text = string(text, \", answer: \", _tbl_debug_term_text(ld, t, PL_WRT_NEWLINE))", "text = string(text, \", answer: \", _tbl_debug_term_text(ld, t, 0))", S22),
    m("TAB8-pe-msg", TB, "        msg, \": \", answer != 0", "        msg, \"\", answer != 0", S22),
    # ---- print_answer
    m("TAB8-pa-variant", TB, "    if at.variant != 0\n", "    if at.variant == 0\n", S22),
    m("TAB8-pa-thread", TB, "\"[Thread \", PL_thread_self(ld), \"] \", msg, \": variant \"", "\"[Thread \", 2, \"] \", msg, \": variant \"", S22),
    m("TAB8-pa-text", TB, "\"] \", msg, \": variant \"", "\"] \", msg, \": var \"", S22),
    m("TAB8-pa-answer", TB, "    unify_trie_term(ld, at, answer, t)\n    text = string(text, \", answer: \"", "    unify_trie_term(ld, at, at.variant, t)\n    text = string(text, \", answer: \"", S22),
    m("TAB8-pa-null", TB, "at.nodes[answer].value == 0 && (text = string(text, \" (NULL)\"))", "at.nodes[answer].value != 0 && (text = string(text, \" (NULL)\"))", S22),
    m("TAB8-pa-cond", TB, "    if answer_is_conditional(_query_gd(ld), at, answer)\n        put_delay_info", "    if !answer_is_conditional(_query_gd(ld), at, answer)\n        put_delay_info", S22),
    m("TAB8-pa-put", TB, "        put_delay_info(ld, t, at, answer)\n        text = string(text, \" (IF \"", "        nothing\n        text = string(text, \" (IF \"", S22),
    m("TAB8-pa-if", TB, "\" (IF \", _tbl_debug_term_text(ld, t, 0), \")\\n\")", "\" (if \", _tbl_debug_term_text(ld, t, 0), \")\\n\")", S22),
    m("TAB8-pa-nl", TB, "    else\n        text = string(text, \"\\n\")\n    end\n    _qlf_Sdprintf!(ld, text)", "    else\n        text = string(text, \"\")\n    end\n    _qlf_Sdprintf!(ld, text)", S22),
    # ---- print_answer_table
    m("TAB8-pt-variant", TB, "    if atrie.variant != 0\n        unify_trie_term(\n            ld, variant_table(ld, (atrie.flags & TRIE_ISSHARED) != 0), atrie.variant, t\n        )\n    end\n    text = \"\"",
      "    if atrie.variant == 0\n        unify_trie_term(\n            ld, variant_table(ld, (atrie.flags & TRIE_ISSHARED) != 0), atrie.variant, t\n        )\n    end\n    text = \"\"", S22),
    m("TAB8-pt-msg", TB, "    if msg !== nothing\n        (atrie.flags", "    if msg === nothing\n        (atrie.flags", S22),
    m("TAB8-pt-shared", TB, "(atrie.flags & TRIE_ISSHARED) != 0 &&\n            (text = string(text, \"Thread [\"", "(atrie.flags & TRIE_ISSHARED) == 0 &&\n            (text = string(text, \"Thread [\"", S22),
    m("TAB8-pt-trie", TB, "text = string(text, msg, \": <trie>(\", atrie.serial, \") for \")", "text = string(text, msg, \": <trie>[\", atrie.serial, \") for \")", S22),
    m("TAB8-pt-serial", TB, "\": <trie>(\", atrie.serial, \") for \"", "\": <trie>(\", atrie.serial + 1, \") for \"", S22),
    m("TAB8-pt-nl", TB, "_qlf_Sdprintf!(ld, string(text, _tbl_debug_term_text(ld, t, PL_WRT_NEWLINE)))", "_qlf_Sdprintf!(ld, string(text, _tbl_debug_term_text(ld, t, 0)))", S22),
]
