"""S13UPFIX8A: planted faults for upstream's repairs 34cfa8828, b71f5a8e4, 356ec9cfc, ba6496011 and 160ced419."""

T = "test/db/test_s13upfix8a_swipl.jl"
TARGETS = [T]
PT = "src/pl-transaction.jl"
PS = "src/pl-srcfile.jl"
PP = "src/pl-proc.jl"
PI = "src/pl-inline.jl"


def m(ident, file, old, new):
    return dict(id="S13UPFIX8A-" + ident, file=file, targets=[T], old=old, new=new)


MUTANTS = [
    m("M1 merge_clause_tables replaces the parent's assertion entry (KILL t_nested_retract)", PT,
      "        elseif v == GEN_NESTED_RETRACT && IS_ASSERT_GEN(old)\n", "        elseif false\n"),
    m("M2 unloadFile keeps the source index (KILL t_change_unload)", PS,
      "                unlinkProcedureSource(gd, ld, sf, proc)     # SYNC: 11.1.4 b71f5a8e4\n", ""),
    m("M3 delete_old_predicates keeps the source index (KILL t_change_reconsult)", PS,
      "            unlinkProcedureSource(gd, ld, sf, proc)         # SYNC: 11.1.4 b71f5a8e4\n", ""),
    m("M4 redefineProcedure leaves the predicate with the old file (KILL t_redefine_unload)", PP,
      "            unlinkRedefinedProcedure(gd, ld, proc, owner)           # SYNC: 11.1.4 356ec9cfc\n", ""),
    m("M5 a transactional reload marks the shared generations (KILL t_unchanged)", PS,
      "        if transactional_reload(ld, def)\n            hide_transaction_clauses(ld, sf, def)\n",
      "        if false\n            hide_transaction_clauses(ld, sf, def)\n"),
    m("M6 visibleClause does not hide the pending clauses (KILL t_changed)", PI,
      "            pending !== nothing && haskey(pending, cl) && return false\n", ""),
    m("M7 endReconsult does not retract the pending clauses (KILL t_removed)", PS,
      "        rc = retract_pending(gd, ld, sf, nothing)\n", ""),
    m("M8 a rollback does not mark the file (KILL t_outdated)", PT,
      "        rollback && setOutdatedSourceFile(sf, true)\n", ""),
    m("M9 a nested level drops its changed files (KILL t_outdated_nested)", PT,
      "                merge_sources(parent, tr.sources)           # SYNC: 11.1.4 160ced419\n", ""),
    m("M10 startConsult keeps the mark (KILL t_outdated)", PS,
      "    setOutdatedSourceFile(sf, false)                # SYNC: 11.1.4 160ced419\n", ""),
    m("M11 source_file_property counts the loader's number after a transactional reload (KILL t_changed)", PS,
      "    sf.recount || return Int(sf.number_of_clauses)\n", "    return Int(sf.number_of_clauses)\n"),
]
