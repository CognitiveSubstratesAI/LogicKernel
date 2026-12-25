# ORIGINAL: S13BH's mutant list: no swipl-devel counterpart.
# tools/mutants/S13BH.py: the mutation battery of '$foreign_predicate_source'/2, '$require'/1 and '$default_predicate'/2
# (src/pl-proc.jl, src/pl-ext.jl). Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py): `id`, `file`, `old` (must
# occur EXACTLY once), `new`, optional `equivalent` and `targets`. Verdicts: written by the battery, not yet run (NOT RUN).
# Every `old` was counted once in its file by a text count (python3 -I), no Julia.
# TARGETS (audit D-0238): the S13BH rows are in test_export_import_swipl.jl; test_load_swipl.jl reaches
# '$foreign_predicate_source'/2 through syspred.pl's '$foreign_source_location'/3 (a message's location), and
# test_boot_image_swipl.jl reads the registrations and their flags.
TARGETS = [
    "test/core_lang/test_export_import_swipl.jl",
    "test/files/test_load_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]
P = "src/pl-proc.jl"
E = "src/pl-ext.jl"
MUTANTS = [
    dict(id="S13BH-1 '$foreign_predicate_source'/2 succeeds for a visible predicate (KILL f01)",
         file=P, targets=TARGETS,
         old="    def = getProcDefinition(gd, ld, proc)\n    if (def.flags & P_FOREIGN) != 0\n        buf = addr2line(def.impl_foreign_function)\n        if buf !== nothing\n            return PL_unify_atomic(ld, PL__t0 + 1, mk_gnd(T, buf)) ? FTRUE : FFALSE\n        end\n    end\n    return FFALSE\n",
         new="    def = getProcDefinition(gd, ld, proc)\n    if (def.flags & P_FOREIGN) != 0\n        buf = addr2line(def.impl_foreign_function)\n        if buf !== nothing\n            return PL_unify_atomic(ld, PL__t0 + 1, mk_gnd(T, buf)) ? FTRUE : FFALSE\n        end\n    end\n    return FTRUE\n"),
    dict(id="S13BH-2 '$foreign_predicate_source'/2 is not registered transparent (KILL f07)",
         file=P, targets=TARGETS,
         old="pl_foreign_predicate_source2_va,\n        PL_FA_TRANSPARENT | PL_FA_VARARGS",
         new="pl_foreign_predicate_source2_va,\n        PL_FA_VARARGS"),
    dict(id="S13BH-3 '$require'/1 defines at the first lookup (KILL r03 / r08 and the white box: module me, user atom/1)",
         file=P, targets=TARGETS,
         old="    if get_procedure(gd, ld, pred, GP_RESOLVE) === nothing",
         new="    if get_procedure(gd, ld, pred, GP_DEFINE) === nothing"),
    dict(id="S13BH-4 '$require'/1 fails for a head it resolves (KILL r01)",
         file=P, targets=TARGETS,
         old="        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FFALSE : FTRUE\n    end\n\n    return FTRUE",
         new="        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FFALSE : FTRUE\n    end\n\n    return FFALSE"),
    dict(id="S13BH-5 '$require'/1: the second lookup only finds (equivalent)",
         file=P, targets=TARGETS,
         old="        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing",
         new="        return get_procedure(gd, ld, pred, GP_FIND) === nothing",
         equivalent="the first lookup (GP_RESOLVE) returns nothing only when `get_head_functor` raised an error (src/pl-proc.jl get_procedure: resolveProcedure always gives a procedure); the second lookup reads the same head and raises again before the mode is looked at"),
    dict(id="S13BH-6 '$require'/1 is not registered transparent (KILL r10)",
         file=E, targets=TARGETS,
         old="PL_extension(\"\\$require\", 1, pl_require, PL_FA_TRANSPARENT),",
         new="PL_extension(\"\\$require\", 1, pl_require, 0x00),"),
    dict(id="S13BH-7 '$default_predicate'/2 needs both conditions (KILL d01)",
         file=P, targets=TARGETS,
         old="(p1.definition === p2.definition || !isDefinedProcedure(gd, p1))",
         new="(p1.definition === p2.definition && !isDefinedProcedure(gd, p1))"),
    dict(id="S13BH-8 '$default_predicate'/2 ignores an undefined P1 (KILL d13)",
         file=P, targets=TARGETS,
         old="(p1.definition === p2.definition || !isDefinedProcedure(gd, p1))",
         new="(p1.definition === p2.definition)"),
    dict(id="S13BH-9 '$default_predicate'/2 asks whether P2 is undefined (KILL d13)",
         file=P, targets=TARGETS,
         old="(p1.definition === p2.definition || !isDefinedProcedure(gd, p1))",
         new="(p1.definition === p2.definition || !isDefinedProcedure(gd, p2))"),
    dict(id="S13BH-10 '$default_predicate'/2 creates an unknown P1 (KILL d06)",
         file=P, targets=TARGETS,
         old="    p1 = get_procedure(gd, ld, PL__t0, GP_FIND)",
         new="    p1 = get_procedure(gd, ld, PL__t0, GP_RESOLVE)"),
    dict(id="S13BH-11 '$default_predicate'/2 creates an unknown P2 (KILL d16)",
         file=P, targets=TARGETS,
         old="    p2 = get_procedure(gd, ld, PL__t0 + 1, GP_FIND)",
         new="    p2 = get_procedure(gd, ld, PL__t0 + 1, GP_RESOLVE)"),
    dict(id="S13BH-12 '$default_predicate'/2 is not registered transparent (KILL d15)",
         file=P, targets=TARGETS,
         old="pl_default_predicate2_va,\n        PL_FA_TRANSPARENT | PL_FA_VARARGS",
         new="pl_default_predicate2_va,\n        PL_FA_VARARGS"),
]
