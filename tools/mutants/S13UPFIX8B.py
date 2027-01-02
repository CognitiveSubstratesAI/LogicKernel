# ORIGINAL: S13UPFIX8B, planted faults of upstream's fixes 14f77da11, 5453fa9b5, 0944232a5, b1d539468 and f3321f88d as ported.
Q = "src/pl-qlf.jl"
S = "src/pl-srcfile.jl"
ROWS = "test/db/test_s13upfix8b.jl"
TARGETS = [ROWS]
MUTANTS = [
    dict(id="S13UPFIX8B-P1 loadPredicate does not charge the module for a loaded clause (KILL `program_size`)",
         file=Q, targets=TARGETS,
         old="                ATOMIC_ADD(\n                    gd.modules[def.module_], Val(:code_size),",
         new="                ATOMIC_SUB(\n                    gd.modules[def.module_], Val(:code_size),"),
    dict(id="S13UPFIX8B-P2 keep_clause does not refund the dropped copy (KILL `program_size`)",
         file=S, targets=TARGETS,
         old="    ATOMIC_SUB(\n        gd.modules[r.predicate.module_], Val(:code_size),",
         new="    ATOMIC_ADD(\n        gd.modules[r.predicate.module_], Val(:code_size),"),
    dict(id="S13UPFIX8B-F1 loadPredicateFlags sets P_TRANSACT on a predicate already dynamic (KILL `dynamic_transaction_flags`)",
         file=Q, targets=TARGETS,
         old="(flags & PRED_DYNAMIC) != 0 && (def.flags & P_DYNAMIC) == 0",
         new="(flags & PRED_DYNAMIC) != 0"),
    dict(id="S13UPFIX8B-M1 a module conflict is printed as another message (KILL `module_conflict_output`)",
         file=Q, targets=TARGETS,
         old="ld, :module_conflict, _qlf_file_atom(ld, state)",
         new="ld, :module_clash, _qlf_file_atom(ld, state)"),
    dict(id="S13UPFIX8B-M2 a missing export is printed as another message (KILL `module_conflict_output`)",
         file=Q, targets=TARGETS,
         old="ld, :missing_export, _qlf_file_atom(ld, state)",
         new="ld, :missing_exports, _qlf_file_atom(ld, state)"),
    dict(id="S13UPFIX8B-S1 a skipped clause registers its source (KILL `skipped_module_keeps_definition`)",
         file=Q, targets=TARGETS,
         old="if !skip && of !== nothing && of !== csf",
         new="if of !== nothing && of !== csf"),
    dict(id="S13UPFIX8B-W1 writeSourceMarks takes a mark of five bytes (KILL `writeSourceMarks`)",
         file=Q, targets=TARGETS,
         old="pm.file_index > typemax(UInt32) || ",
         new=""),
    dict(id="S13UPFIX8B-W2 qlfFilesInfo reads a mark as a signed int (KILL `unsigned_source_mark`)",
         file=Q, targets=TARGETS,
         old="        qlfstart[i] = Int(v)\n",
         new="        qlfstart[i] = Int(reinterpret(Int32, v))\n"),
]
