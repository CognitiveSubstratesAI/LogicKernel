# ORIGINAL: S13HOLD7's mutant list - no swipl-devel counterpart.
# tools/mutants/S13HOLD7.py - what a Julia error of the program leaves held (pl-undo.c, pl-proc.c, pl-comp.c, pl-tabling.c at af9e2e7e). Format:
# tools/mutate_drive.py's. KILL names the testset. Nothing was run when it was written.
H = "test/core_lang/test_s13hold_wb.jl"
RB = "test/core_lang/test_s13hold7_rollback_swipl.jl"
TR = "src/pl-transaction.jl"
LEFT = "test/core_lang/test_s13hold7_left_swipl.jl"
HOLD3 = "test/core_lang/test_s13hold3_functor_swipl.jl"
REC = "test/db/test_record_swipl.jl"
ENG = "test/core_lang/test_s02_eng_swipl.jl"
TRIE = ["test/core_lang/test_trie_swipl.jl", "test/core_lang/test_trie_preds_swipl.jl", "test/core_lang/test_trie_gen_swipl.jl"]
TRANS = "test/core_lang/test_transaction_swipl.jl"
COPY = "test/db/test_copy_predicate_clauses_swipl.jl"
TABEV = "test/core_lang/test_tabling_events_swipl.jl"
AL = "test/core_lang/test_autoload_swipl.jl"
ALT = "test/core_lang/test_autoload_trap.jl"
TARGETS = [H, RB, TRANS, COPY, TABEV, AL, ALT, LEFT, HOLD3, REC, ENG] + TRIE


def m(i, file, old, new, targets):
    return dict(id="S13HOLD7-" + i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("undo-stays-running (KILL h16 h_undo: undo/1 raises permission_error afterwards)", "src/pl-undo.jl",
      "        finally                                     # also when a Julia error leaves the goal (S13HOLD7): the C has no such exit\n            ld.undo_running -= 1 ",
      "        catch\n            rethrow()\n        end\n        let\n            ld.undo_running -= 1 ", [H, TRANS]),
    m("copy-walk-stays-open (KILL h17)", "src/pl-proc.jl",
      "            catch                                       # a Julia error of a listener ends the walk (S13HOLD7): the C has no such exit\n                release_def(ld)\n",
      "            catch\n", [H, COPY]),
    m("untable-walk-stays-open (KILL h17)", "src/pl-tabling.jl",
      "        untable_from_clause(gd, ld, cl)\n    catch\n        release_def(ld)\n", "        untable_from_clause(gd, ld, cl)\n    catch\n", [H, TABEV]),
    m("clause-keeps-the-procedure (KILL h18: the references)", "src/pl-comp.jl",
      "(S13HOLD7): the C has no such exit\n                releaseProcedureRef(proc)\n", "(S13HOLD7): the C has no such exit\n", [H, AL]),
    m("autoload-nesting-kept (KILL h18: the nesting)", "src/pl-proc.jl",
      "    finally                                             # also after a Julia error (S13HOLD7): else `def` is an autoload loop for good\n        pop!(ld.autoload_nesting)\n        pop_input_context(ld)\n    end\n",
      "    catch\n        rethrow()\n    end\n    pop!(ld.autoload_nesting)\n    pop_input_context(ld)\n", [H, AL, ALT]),
    m("rollback-walks-the-live-table (KILL inner_adds: an entry is skipped or told twice)", TR,
      "            for (cl, lgen) in collect(clauses)\n                def = cl.predicate\n", "            for (cl, lgen) in clauses\n                def = cl.predicate\n", [RB, H, TRANS]),
    m("rollback-shares-its-tables (KILL own_transaction)", TR,
      "        apart = tr.generation == 0\n", "        apart = false\n", [RB, H, TRANS]),
    m("rollback-julia-error-loses-the-table (KILL h19)", TR,
      "            tr.clauses = clauses\n            apart && (tr.table_trail = trail)\n", "            apart && (tr.table_trail = trail)\n", [H, RB, TRANS]),
    m("rollback-not-finished-after-a-listener's-transaction (KILL h19 true)", TR,
      "GEN_INFINITE || trans.clauses !== nothing ", "GEN_INFINITE ", [H, RB, TRANS]),
    m("rollback-listener's-ball-ignored (KILL fail, snapshot, inner)", TR,
      "                        rc = false\n                    end\n                end\n            end\n        catch\n", "                    end\n                end\n            end\n        catch\n", [RB, TRANS]),
    m("record-keeps-its-atoms (KILL v_record, v_record_keys: names, atoms)", "src/pl-rec.jl",
      "            ld, rec, a -> PL_unregister_atom(ld.atoms, a, ld),\n            f -> releaseFunctor(ld.functors, f)\n",
      "            ld, rec, a -> nothing,\n            f -> releaseFunctor(ld.functors, f)\n", [LEFT, HOLD3, REC]),
    m("trie-keeps-its-values (KILL v_trie: names)", "src/pl-trie.jl",
      "        erase_value!(gd, tr, value)\n    elseif isTriePtrValue(value)\n", "        nothing\n    elseif isTriePtrValue(value)\n", [LEFT, HOLD3] + TRIE),
    m("finished-engine-not-counted (KILL v_engines_end: engines)", "src/pl-thread.jl",
      "    PL_thread_destroy_engine()                      # PL_thread_destroy_engine();\n    @atomic gd.thread.engines_finished += 1 ",
      "    PL_thread_destroy_engine()                      # PL_thread_destroy_engine();\n    @atomic gd.thread.engines_finished += 0 ", [LEFT, ENG]),
]
