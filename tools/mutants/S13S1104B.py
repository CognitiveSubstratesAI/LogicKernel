# ORIGINAL: S13S1104B's mutant list — the tabling commits of swipl-devel after af9e2e7e, up to V11.0.4. Format: tools/mutate_drive.py's.
# NOT RUN (written edit-only): each KILL is read off the upstream test named, run by test/core_lang/test_s13_1104b_tabling.jl (UP),
# test/thread/test_s13_1104b_leader.jl (UL) or test/thread/test_s13thrup_shared1.jl (US). The first run gives the verdicts.
UP = 'test/core_lang/test_s13_1104b_tabling.jl'
UL = 'test/thread/test_s13_1104b_leader.jl'
US = 'test/thread/test_s13thrup_shared1.jl'
TRIE = 'src/pl-trie.jl'
TAB = 'src/pl-tabling.jl'
WAM = 'src/pl-wam.jl'
CONT = 'src/pl-cont.jl'
WB = 'test/core_lang/test_s13_1104b_wb.jl'
UG = 'test/core_lang/test_s13up_gc2.jl'
EV = 'src/pl-event.jl'
PROC = 'src/pl-proc.jl'
T2 = 'test/core_lang/test_thr_t2_class_a_swipl.jl'
TARGETS = [UP, UL, US, WB, UG, T2]
MUTANTS = [
    # ── a7ed11c0f ──
    dict(id='S13S1104B-T1 a variant deleted from a variant trie in use does not ask for the pruning (KILL UP test_abolish_prune: the node count grows)',
         file=TRIE, targets=[UP],
         old='                set(tr, TRIE_NEEDS_PRUNE)                       # prune on last release_trie()\n',
         new=''),
    dict(id='S13S1104B-T2 the last release does not prune (KILL UP test_abolish_prune: the node count grows)', file=TRIE, targets=[UP],
         old='        prune_trie(gd, tr, 1, nothing, ld)\n    end\n    return nothing\nend\n\n# PORT: pl-trie.h acquire_trie\n',
         new='    end\n    return nothing\nend\n\n# PORT: pl-trie.h acquire_trie\n'),
    # ── ebcaef9c1 ──
    dict(id='S13S1104B-C1 a resumed frame is not marked (KILL UP test_tabling_cut: a cut in the clause raises nothing)', file=CONT, targets=[UP],
         old='            ef.flags |= FR_TBL_RESUMED\n', new='            ef.flags |= UInt32(0)\n'),
    dict(id='S13S1104B-C2 the slot of a suspended choice point names the newest one (KILL UP test_tabling_cut: ->/2 and \\+/1 raise nothing)',
         file=CONT, targets=[UP],
         old='        elseif tabling && c == cut                              # tabling && *ep == ATOM_cut\n',
         new='        elseif false\n'),
    dict(id='S13S1104B-C3 a cut in a resumed frame goes on (KILL UP test_tabling_cut)', file=WAM, targets=[UP],
         old='    (ld.frames[FR].flags & FR_TBL_RESUMED) != 0 && @goto tbl_illegal_cut    # SYNC 11.0.4: ebcaef9c1\n', new=''),
    # ── 029c140d3, 8c0816087, 565eb39b8, b943f6d78: KILL UP test_wfs_model (each a wrong truth value against the well-founded model) ──
    dict(id='S13S1104B-W1 an answer made unconditional by the simplification does not mark its worklist (KILL UP test_wfs_model)', file=TAB,
         targets=[UP],
         old='        wl.has_answers = true                                   # SYNC 11.0.4: 029c140d3\n', new=''),
    dict(id='S13S1104B-W2 an answer derived unconditionally later does not mark its worklist (KILL UP test_wfs_model)', file=TAB, targets=[UP],
         old='            wl.has_answers = true                               # SYNC 11.0.4: 029c140d3\n', new=''),
    dict(id='S13S1104B-W3 an answer removed during the evaluation is false at once (KILL UP test_wfs_model)', file=TAB, targets=[UP],
         old='    agenda.defer_false = evaluating\n', new='    agenda.defer_false = false\n'),
    dict(id='S13S1104B-W4 the deferred answer does not ask for the simplification of the component (KILL UP test_wfs_model '
            'removed_answer_no_negation_in_component)', file=TAB, targets=[UP],
         old='                if c.neg_status == SCC_NEG_NONE || c.neg_status == SCC_NEG_SIMPLIFY\n', new='                if false\n'),
    dict(id="S13S1104B-W5 '$tbl_answer_ac'/3 names the goals, not the tables (KILL UP test_wfs_model)", file=TRIE, targets=[UP],
         old='DELAY_INFO_AC &&\n        return unify_delay_info(ld, Data, tr, nid, skel, true)\n',
         new='DELAY_INFO_AC &&\n        return unify_delay_info(ld, Data, tr, nid, skel, false)\n'),
    # ── 317e57a63, 66e539327, d38bb55cc, 156a6ed00, 1d6456d7d, 96fd74db4 ──
    dict(id='S13S1104B-S1 a table repeating a variable is not noted (KILL UP test_subsumptive_lookup: the list instead of the failure)', file=TAB,
         targets=[UP], old='    elseif shape == SUB_REPEATED\n        tp.sub_unknown = true\n', new='    elseif shape == SUB_REPEATED\n'),
    dict(id='S13S1104B-S2 the most general table comes first (KILL UP test_subsumptive_lookup: the order of the tables)', file=TAB, targets=[UP],
         old='        sort!(cands; by=_sub_mask_bound, rev=true)', new='        sort!(cands; by=_sub_mask_bound)'),
    dict(id='S13S1104B-S3 a wide mask with a bit the call lacks is tried (KILL UP test_subsumptive_lookup)', file=TAB, targets=[UP],
         old='                sub_mask_subsumes(n.mask, callmask) && push!(cands, n.mask)\n',
         new='                push!(cands, n.mask)\n'),
    dict(id="S13S1104B-S4 '$tbl_consumer_status'/4 does not merge the component (KILL UP test_incr_subsumptive)", file=TAB, targets=[UP],
         old='        wl.owner === ld.tabling.handles && !merge_consumer_component(ld, wl)\n', new='        false\n'),
    dict(id="S13S1104B-S5 '$tbl_existing_variant_table'/5 answers a fresh table (KILL US test_shared_units fresh_variant)", file=TAB, targets=[US],
         old='    atrie = get_answer_table(ld, def, A2, A5, AT_NOFRESH, Ref(word(0)))', new='    atrie = get_answer_table(ld, def, A2, A5, 0, Ref(word(0)))'),
    dict(id="S13S1104B-S6 '$tbl_consumer_status'/4 does not wait for the owner (KILL US test_shared_units wait_owner)", file=TAB, targets=[US],
         old='        if atrie.tid != 0 && atrie.tid != mytid\n            LOCK_SHARED_TABLE(gd)\n', new='        if false\n            LOCK_SHARED_TABLE(gd)\n'),
    dict(id='S13S1104B-S7 a predicate with variant tabling answers the empty list (KILL UP test_wfs: `Goal :- ???` in the residual program)',
         file=TAB, targets=[UP],
         old='    if tp === nothing || tp.sub_unknown || (tp.flags & TP_VARIANT) != 0     # patterns are not recorded\n',
         new='    if tp === nothing || tp.sub_unknown\n'),
    # ── 0434f6498 ──
    dict(id='S13S1104B-B1 findReset passes a predicate marked shift_barrier (KILL UP test_shift_barrier aggregate_all: a partial count, no error)',
         file=CONT, targets=[UP],
         old='        ((f.predicate::Definition{T}).flags & P_SHIFT_BARRIER) != 0 &&\n            return (FRESET_BARRIER, fr)\n', new=''),
    dict(id='S13S1104B-B2 findReset does not look at the foreign caller (KILL UP test_shift_barrier foreign: the message names no foreign predicate)',
         file=CONT, targets=[UP],
         old='        if f.parent == 0\n            caller = parentFrame(ld, fr)\n', new='        if false\n            caller = parentFrame(ld, fr)\n'),
    # ── c7ca1aff8 ──
    dict(id='S13S1104B-M1 the forcing stops at the direct monotonic dependents (KILL UP test_monotonic_lazy forced_dependent)', file=TAB, targets=[UP],
         old='                    if !idg_set_is_empty(n.affected)    # its monotonic dependents lose their source too\n',
         new='                    if false\n'),
    # ── 04b9284af ──
    dict(id='S13S1104B-M2 a new edge from an invalid child does not count (KILL UP test_monotonic_lazy new_edge)', file=TAB, targets=[UP],
         old='        @atomic parent.falsecount += UInt32(1)          # ATOMIC_INC(&parent->falsecount)\n',
         new='        nothing\n'),
    # ── d2d35e358 ──
    dict(id='S13S1104B-M3 a rollback does not force the dependents of a forced table (KILL UP test_transact_mono)', file=TAB, targets=[UP],
         old='                idg_propagate_change(ld, n, IDG_PROPAGATE_FORCE)\n            end\n        end\n    end\n\n    return rc\n',
         new='            end\n        end\n    end\n\n    return rc\n'),
    dict(id='S13S1104B-M4 the rollback of a nested transaction records the tables it invalidates (KILL UP test_transact_mono nested_rollback)',
         file=TAB, targets=[UP], old='        ld.transaction.generation = 0\n        rc = tt_rollback_tables(ld, tt.tables)\n',
         new='        rc = tt_rollback_tables(ld, tt.tables)\n'),
    # ── bf890687e, aaf3a0596 ──
    dict(id='S13S1104B-M5 idg_reset keeps force_reeval (KILL UP test_mono_shared mono_abolish_after_retract: [1] after the second assert)', file=TAB,
         targets=[UP], old='    node.reevaluating = false\n    node.force_reeval = false\n', new='    node.reevaluating = false\n'),
    dict(id='S13S1104B-M6 a monotonic dependency on a complete shared table gets the clause (KILL UP test_mono_shared mono_complete_consumer: a type '
            'error)', file=TAB, targets=[UP],
         old='        clref[] = word(0)                       # the monotonic dependency needs the trie\n', new=''),
    # ── dd910ca8a ──
    dict(id='S13S1104B-M7 a walk reads a freed dependency (KILL WB: a TypeError for the released dependency)', file=TAB, targets=[WB, UP],
         old='        mdep.magic == IDG_MDEP_MAGIC &&                 # not dead; SYNC 11.0.4: dd910ca8a\n', new=''),
    # ── fac115783 ──
    dict(id="S13S1104B-K1 '$tbl_wkl_work'/6 fails at an empty cluster (KILL UP test_answer_subsumption grid_fixpoint: cells below the fixpoint)",
         file=TAB, targets=[UP],
         old='            sz_acp > 0 && sz_scp > 0 && break       # else empty, e.g., pruned\n',
         new='            sz_acp > 0 && sz_scp > 0 && break\n            return FFALSE\n'),
    # ── 5c75c0cd1 ──
    dict(id='S13S1104B-L1 an exception leaves the fresh component (KILL UL test_leader_interrupt variant, moded, subsumptive, abstract, shared)',
         file=TAB, targets=[UL], old='    c !== nothing && c === ld.tabling.component && table_discard_all(ld, c)\n', new=''),
    dict(id="S13S1104B-L2 '$tbl_leader'/5 does not clear the fresh component (KILL UL, UP: an exception caught inside the leader discards its tables)",
         file=WAM, targets=[UL, UP],
         old="    if icc_arity == 5                               # '$tbl_leader'/5: the leader is protected; SYNC 11.0.4: 5c75c0cd1\n",
         new="    if false\n"),
    dict(id='S13S1104B-L3 a signal handler sees the fresh component (KILL UL test_leader_interrupt signal: an exception caught in the handler)',
         file='src/pl-setup.jl', targets=[UL],
         old='    ld.tabling.fresh_component = nothing\n', new=''),
    # ── 12368d470 ──
    dict(id='S13S1104B-E1 an empty list counts as a hook (KILL UG test_proc_gc unlisten_erase)', file=EV, targets=[UG],
         old='    return list !== nothing && !isempty(list.callbacks)\n', new='    return list !== nothing\n'),
    # ── 969ea5d59 ──
    dict(id='S13S1104B-E2 a removed callback is freed while the list is walked (KILL US test_prolog_listen unlisten_self: the listeners after it)',
         file=EV, targets=[US], old='    if list.calling != 0\n        cb.flags |= EV_CALLBACK_REMOVED\n', new='    if false\n        cb.flags |= EV_CALLBACK_REMOVED\n'),
    dict(id='S13S1104B-E3 a listener removed during the walk is called (KILL US test_prolog_listen abolish_in_listener)', file=EV, targets=[US],
         old='                (ev.flags & EV_CALLBACK_REMOVED) != 0 && continue\n', new=''),
    dict(id='S13S1104B-E4 abolish/1 leaves the listeners (KILL US test_prolog_listen abolish_in_listener)', file=PROC, targets=[US],
         old='        proc\n    )\n    events && clearEventsProcedure(ld, def)             # SYNC 11.0.4: 969ea5d59\n', new='        proc\n    )\n'),
    # ── c5162e6cc ──
    dict(id='S13S1104B-E5 a listener replaced by name keeps its predicate (KILL US test_prolog_listen named_replace, named_replace_closure)', file=EV,
         targets=[US], old='                ev.procedure = proc\n                ev.closure = cterm\n', new='                ev.closure = cterm\n'),
    # ── aedc66dad ── (the order of the two reads itself is a race: no row can show it)
    dict(id='S13S1104B-H1 highest_thread_id answers the last id handed out (KILL T2 r04: 4, not 3)', file='src/pl-thread.jl', targets=[T2],
         old='    high = ts.highest_id\n', new='    high = ts.highest_allocated\n'),
]
