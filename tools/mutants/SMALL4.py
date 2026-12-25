# ORIGINAL: SMALL4's mutant list (the pl-flag.c and pl-termwalk.c functions of commits 0cb6877c5 and daa13603b; no swipl-devel counterpart).
# tools/mutants/SMALL4.py - the mutation battery of SMALL4: pl-flag.c initFlags, cleanupFlags, freeFlagValue, pl_current_flag
# (src/pl-flag.jl, registered in src/pl-ext.jl at pl-ext.c:173) and pl-termwalk.c initTermAgendaLR0, nextTermAgenda, initTermAgendaLRS,
# pushWorkAgendaLRS (src/pl-termwalk.jl, src/pl-prims.jl), run ONCE, in CI (.github/workflows/mutation.yml). The format is
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): test/db/test_flag_swipl.jl (rows fg21-fg26, fg32-fg35 and the LK-ONLY testset: the only file that runs current_flag/1,
# initFlags and cleanupFlags: `git ls-files test | xargs grep -l 'current_flag('` names no other) and test/core_lang/test_termwalk_agenda.jl
# (the direct rows of the four agenda functions). test_unify_swipl.jl and test_compare_swipl.jl are in TARGETS as the baseline guard the brief
# asks for, but NO source line calls initCellAgendaLR0!, nextCellAgenda!, initCellAgendaLRS or pushWorkCellAgendaLRS! (grep of src/*.jl at
# daa13603b: their definitions only), so no mutant of them can be judged by those files: each mutant's own `targets` is the file that runs it.
# NO MUTANT, nothing reachable (written without Julia, edit-only lane):
#  - freeFlagValue (src/pl-flag.jl:46, `function freeFlagValue`): the body is `return nothing`: upstream's one effect (`PL_unregister_atom` of an
#    atom value) is left out because the kernel has no atom GC (src/pl-flag.jl:41-45), so there is no state to change; set_flag/2 does not call it.
#  - cleanupFlags' call of freeFlagValue: SMALL4-3 (an `equivalent` row) is DROPPED in S15: tail5 moved the call into `freeFlagSymbol`, and
#    tools/mutants/TAIL5.py carries the row for that call (CALL), so its `old` is gone from this file.
# A suspicion about a mutant that no row can change is a comment "candidate equivalent: <reason>"; only a mutant whose reason is certain
# carries an `equivalent=` field.
# Each `old` was counted by a python scan of this tree (once per file). Written BEFORE `tools/warm.sh fmt`: re-check after it.
TARGETS = [
    "test/db/test_flag_swipl.jl",
    "test/core_lang/test_tail5.jl",
    "test/core_lang/test_termwalk_agenda.jl",
    "test/core_lang/test_unify_swipl.jl",
    "test/core_lang/test_compare_swipl.jl",
]
FL = ["test/db/test_flag_swipl.jl", "test/core_lang/test_tail5.jl"]
TW = ["test/core_lang/test_termwalk_agenda.jl"]
F = "src/pl-flag.jl"
E = "src/pl-ext.jl"
W = "src/pl-termwalk.jl"
X = "src/pl-prims.jl"
MUTANTS = [
    # ---- pl-flag.c initFlags, cleanupFlags (src/pl-flag.jl), aimed by the LK-ONLY testset of test_flag_swipl.jl (the only caller)
    dict(id="SMALL4-1 initFlags leaves the table as it was", file=F, targets=FL,
         old='''    empty!(gd.flags_table)                              # GD->flags.table = newHTableWP(FLAGHASHSIZE)''',
         new='''    # (the table is left)                              # GD->flags.table = newHTableWP(FLAGHASHSIZE)'''),
    dict(id="SMALL4-2 cleanupFlags does not empty the table", file=F, targets=FL,
         old='''    empty!(gd.flags_table)                              # GD->flags.table = NULL''',
         new='''    # (the table is left)                              # GD->flags.table = NULL'''),
    dict(id="SMALL4-4 initFlags empties the table only when it holds a single flag", file=F, targets=FL,
         old='''    empty!(gd.flags_table)                              # GD->flags.table = newHTableWP(FLAGHASHSIZE)''',
         new='''    length(gd.flags_table) <= 1 && empty!(gd.flags_table)  # GD->flags.table = newHTableWP(FLAGHASHSIZE)'''),
    # ---- current_flag/1: SMALL4-5..12 and 15 are retired (the lineage's S13AZ port of pl_current_flag is the one kept)
    # candidate equivalent: the return value of a cut call (FRG_CUTTED) is not read by the engine that frees the frame; needs the widened run
    # and the audit's ruling.
    dict(id="SMALL4-13 current_flag/1 answers without a redo (a deterministic exit)", file=F, targets=FL,
         old='''        return PL_retry(e)                              # ForeignRedoPtr(e)''',
         new='''        return FTRUE                                    # ForeignRedoPtr(e)'''),
    dict(id="SMALL4-14 current_flag/1 succeeds once the table is exhausted", file=F, targets=FL,
         old='''    return FFALSE                                       # freeTableEnum(e); return false''',
         new='''    return FTRUE                                        # freeTableEnum(e); return false'''),
    # ---- pl-ext.c:173 registration of current_flag/1 (src/pl-ext.jl)
    dict(id="SMALL4-16 current_flag/1 is registered deterministic", file=E, targets=FL,
         old='''    PL_extension("current_flag", 1, pl_current_flag, PL_FA_NONDETERMINISTIC),''',
         new='''    PL_extension("current_flag", 1, pl_current_flag, 0x00),'''),
    # ---- pl-termwalk.c initTermAgendaLR0 as initCellAgendaLR0! (src/pl-termwalk.jl), aimed by "initTermAgendaLR0: an agenda with no work"
    dict(id="SMALL4-17 initCellAgendaLR0! keeps the stack of pushed work", file=W, targets=TW,
         old='''function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    empty!(a.stack)
    a.size = 0''',
         new='''function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    a.size = 0'''),
    dict(id="SMALL4-18 initCellAgendaLR0! leaves the work size", file=W, targets=TW,
         old='''function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    empty!(a.stack)
    a.size = 0''',
         new='''function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    empty!(a.stack)'''),
    dict(id="SMALL4-19 initCellAgendaLR0! sets the work size to one", file=W, targets=TW,
         old='''function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    empty!(a.stack)
    a.size = 0''',
         new='''function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    empty!(a.stack)
    a.size = 1'''),
    # ---- pl-termwalk.c initTermAgendaLRS as initCellAgendaLRS, aimed by "initTermAgendaLRS and pushWorkAgendaLRS"
    dict(id="SMALL4-20 initCellAgendaLRS swaps the left and right compound", file=W, targets=TW,
         old='''    work = aNodeLRS{D}(left, right, 0, arity, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])''',
         new='''    work = aNodeLRS{D}(right, left, 0, arity, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])'''),
    dict(id="SMALL4-21 initCellAgendaLRS starts at the second argument pair", file=W, targets=TW,
         old='''    work = aNodeLRS{D}(left, right, 0, arity, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])''',
         new='''    work = aNodeLRS{D}(left, right, 1, arity, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])'''),
    dict(id="SMALL4-22 initCellAgendaLRS records one argument too few", file=W, targets=TW,
         old='''    work = aNodeLRS{D}(left, right, 0, arity, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])''',
         new='''    work = aNodeLRS{D}(left, right, 0, arity - 1, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])'''),
    dict(id="SMALL4-23 initCellAgendaLRS starts with a stack that holds the first work", file=W, targets=TW,
         old='''    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])''',
         new='''    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[work])'''),
    # ---- pl-termwalk.c pushWorkAgendaLRS as pushWorkCellAgendaLRS!, aimed by "initTermAgendaLRS and pushWorkAgendaLRS"
    dict(id="SMALL4-24 pushWorkCellAgendaLRS! does not keep the work in hand", file=W, targets=TW,
         old='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true''',
         new='''    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true'''),
    dict(id="SMALL4-25 pushWorkCellAgendaLRS! keeps the new work on the stack instead of the work in hand", file=W, targets=TW,
         old='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true''',
         new='''    push!(a.stack, aNodeLRS{D}(left, right, 0, arity, data))
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true'''),
    dict(id="SMALL4-26 pushWorkCellAgendaLRS! swaps the left and right compound", file=W, targets=TW,
         old='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true''',
         new='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(right, left, 0, arity, data)
    return true'''),
    dict(id="SMALL4-27 pushWorkCellAgendaLRS! starts the new work at the second argument pair", file=W, targets=TW,
         old='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true''',
         new='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 1, arity, data)
    return true'''),
    dict(id="SMALL4-28 pushWorkCellAgendaLRS! gives the new work the arity of the work in hand", file=W, targets=TW,
         old='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true''',
         new='''    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, a.work.arity, data)
    return true'''),
    dict(id="SMALL4-29 pushWorkCellAgendaLRS! answers false", file=W, targets=TW,
         old='''    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true''',
         new='''    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return false'''),
    # ---- pl-termwalk.c nextTermAgenda as nextCellAgenda! (src/pl-prims.jl), aimed by "nextTermAgenda: the next cell, dereferenced"
    dict(id="SMALL4-30 nextCellAgenda! does not dereference the cell (the bound argument is read as the reference cell)", file=X, targets=TW,
         old='''    return _deref_loc(ld, p)                                # deRef(p)''',
         new='''    return (DU_WORD, ld.gstack[p], p)                       # deRef(p)'''),
    dict(id="SMALL4-31 nextCellAgenda! answers a cell when the agenda is done", file=X, targets=TW,
         old='''    p == 0 && return nothing                                # return NULL''',
         new='''    p == 0 && return (DU_CELL, zero(word), 0)               # return NULL'''),
    dict(id="SMALL4-32 nextCellAgenda! dereferences the position above", file=X, targets=TW,
         old='''    return _deref_loc(ld, p)                                # deRef(p)''',
         new='''    return _deref_loc(ld, p + 1)                            # deRef(p)'''),
]
