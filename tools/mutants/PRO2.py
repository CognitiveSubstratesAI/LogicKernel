# ORIGINAL: PRO2's mutant list (the pl-pro.c and pl-prims.c functions of commits e23b36bf8 and cba89ba42; no swipl-devel counterpart).
# tools/mutants/PRO2.py - the mutation battery of PRO2: pl-pro.c setAccessLevel, getAccessLevelMask, accessLevel, pl_metacut, trap_gdb,
# `$trap_gdb`/0 (pl_trap_gdb0_va), is_ht_capacity, llvm_dummy (src/pl-pro.jl) and pl-prims.c compareStandardOrder, PL_is_acyclic, PL_is_ground,
# ph_visited, visited, empty_visited (src/pl-prims.jl), run ONCE, in CI (.github/workflows/mutation.yml). The format is
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): test_pro2.jl (pl-pro.c rows), test_acyclic_cells.jl (the PRO2 rows of pl-prims.c, which call PL_is_acyclic, PL_is_ground,
# compareStandardOrder, visited, ph_visited directly), and the files that reach the same code through a predicate: ph_visited sits in
# ph_ground_cells, which ground/1 runs (test_prims_c_swipl.jl, test_bips.jl); compare_std_cells in order mode is what compare/3 runs
# (test_compare_swipl.jl, test_compare_cells.jl, test_partial_compare_swipl.jl).
# NO MUTANT, nothing reachable (written without Julia, edit-only lane):
#  - initvisited (src/pl-prims.jl, `@inline function initvisited`) and initCyclic (`@inline function initCyclic`): upstream sets the segstack
#    `unit_size`; the kernel's `ld.cycle_vstack` and `ld.cycle_cells` are `Vector{Int}`, so the body is `return nothing` and no state changes.
#    (A `return 1` would be a type error of the `::Nothing` return, not a behaviour of the port.)
#  - pl_trap_gdb0_va's call of trap_gdb(): the body of trap_gdb is `return 0`, so dropping the call changes nothing observable (PRO2-40 is
#    that mutant, recorded `equivalent` with the reason).
# A suspicion about a mutant that no row can change is a comment "candidate equivalent: <reason>"; only a mutant whose reason is certain
# carries an `equivalent=` field.
# Each `old` was counted by a python scan of this tree (once per file). Written BEFORE `tools/warm.sh fmt`: re-check after it.
TARGETS = [
    "test/core_lang/test_pro2.jl",
    "test/core_lang/test_acyclic_cells.jl",
    "test/core_lang/test_compare_swipl.jl",
    "test/core_lang/test_compare_cells.jl",
    "test/core_lang/test_partial_compare_swipl.jl",
    "test/core_lang/test_prims_c_swipl.jl",
    "test/core_lang/test_bips.jl",
]
PRO = ["test/core_lang/test_pro2.jl"]
PRIMS_NEW = ["test/core_lang/test_acyclic_cells.jl"]
GROUND = ["test/core_lang/test_acyclic_cells.jl", "test/core_lang/test_prims_c_swipl.jl", "test/core_lang/test_bips.jl"]
COMPARE = ["test/core_lang/test_acyclic_cells.jl", "test/core_lang/test_compare_swipl.jl", "test/core_lang/test_compare_cells.jl",
           "test/core_lang/test_partial_compare_swipl.jl"]
P = "src/pl-pro.jl"
M = "src/pl-prims.jl"
MUTANTS = [
    # ---- pl-pro.c setAccessLevel (pl-pro.c:682-689), aimed by test_pro2.jl "setAccessLevel returns the old level"
    dict(id="PRO2-1 setAccessLevel returns the new level, not the old one", file=P, targets=PRO,
         old='''    ld.prolog_flag_access_level = accept
    return old''',
         new='''    ld.prolog_flag_access_level = accept
    return accept'''),
    dict(id="PRO2-2 setAccessLevel does not store the new level", file=P, targets=PRO,
         old='''    ld.prolog_flag_access_level = accept
    return old''',
         new='''    ld.prolog_flag_access_level = old
    return old'''),
    dict(id="PRO2-3 setAccessLevel stores the level plus one", file=P, targets=PRO,
         old='''    ld.prolog_flag_access_level = accept
    return old''',
         new='''    ld.prolog_flag_access_level = accept + 1
    return old'''),
    # ---- pl-pro.c getAccessLevelMask (pl-pro.c:1026-1037), aimed by test_pro2.jl "getAccessLevelMask maps user and system"
    dict(id="PRO2-4 getAccessLevelMask maps `user` to the system level", file=P, targets=PRO,
         old='''        val[] = ACCESS_LEVEL_USER
    elseif''',
         new='''        val[] = ACCESS_LEVEL_SYSTEM
    elseif'''),
    dict(id="PRO2-5 getAccessLevelMask maps `system` to the user level", file=P, targets=PRO,
         old='''        val[] = ACCESS_LEVEL_SYSTEM
    else''',
         new='''        val[] = ACCESS_LEVEL_USER
    else'''),
    dict(id="PRO2-6 getAccessLevelMask accepts any atom as `user`", file=P, targets=PRO,
         old='''    else
        return false
    end

    return true''',
         new='''    else
        val[] = ACCESS_LEVEL_USER
    end

    return true'''),
    dict(id="PRO2-7 getAccessLevelMask writes the level of a refused atom", file=P, targets=PRO,
         old='''    else
        return false
    end

    return true''',
         new='''    else
        val[] = ACCESS_LEVEL_SYSTEM
        return false
    end

    return true'''),
    dict(id="PRO2-8 getAccessLevelMask takes `user` and `system` for the same atom (the `system` arm tests :user)", file=P, targets=PRO,
         old='''    elseif k == sym_key(mk_sym(T, :system))''',
         new='''    elseif k == sym_key(mk_sym(T, :user))'''),
    dict(id="PRO2-9 getAccessLevelMask is true for no atom (the final return)", file=P, targets=PRO,
         old='''    end

    return true
end

# PORT: pl-pro.c accessLevel''',
         new='''    end

    return false
end

# PORT: pl-pro.c accessLevel'''),
    # ---- pl-pro.c accessLevel (pl-pro.c:1039-1049), aimed by test_pro2.jl "setAccessLevel returns the old level; accessLevel names it"
    dict(id="PRO2-10 accessLevel names the user level `system`", file=P, targets=PRO,
         old='''    level == ACCESS_LEVEL_USER && return mk_sym(T, :user)''',
         new='''    level == ACCESS_LEVEL_USER && return mk_sym(T, :system)'''),
    dict(id="PRO2-11 accessLevel names the system level `user`", file=P, targets=PRO,
         old='''    level == ACCESS_LEVEL_SYSTEM && return mk_sym(T, :system)''',
         new='''    level == ACCESS_LEVEL_SYSTEM && return mk_sym(T, :user)'''),
    dict(id="PRO2-12 accessLevel names every level from the system one up `system` (the test sets level 2)", file=P, targets=PRO,
         old='''    level == ACCESS_LEVEL_SYSTEM && return mk_sym(T, :system)''',
         new='''    level >= ACCESS_LEVEL_SYSTEM && return mk_sym(T, :system)'''),
    dict(id="PRO2-13 accessLevel names an unknown level `user` (NULL_ATOM becomes an atom)", file=P, targets=PRO,
         old='''    level == ACCESS_LEVEL_SYSTEM && return mk_sym(T, :system)

    return nothing''',
         new='''    level == ACCESS_LEVEL_SYSTEM && return mk_sym(T, :system)

    return mk_sym(T, :user)'''),
    # ---- pl-pro.c pl_metacut, trap_gdb, $trap_gdb/0, llvm_dummy, aimed by test_pro2.jl "pl_metacut, $trap_gdb/0, trap_gdb and llvm_dummy"
    dict(id="PRO2-14 pl_metacut fails", file=P, targets=PRO,
         old='''function pl_metacut(ld::PL_local_data)::foreign_t
    return FTRUE''',
         new='''function pl_metacut(ld::PL_local_data)::foreign_t
    return FFALSE'''),
    dict(id="PRO2-15 trap_gdb returns 1", file=P, targets=PRO,
         old='''function trap_gdb()::Int
    return 0''',
         new='''function trap_gdb()::Int
    return 1'''),
    dict(id="PRO2-16 `$trap_gdb`/0 fails", file=P, targets=PRO,
         old='''    trap_gdb()
    return FTRUE''',
         new='''    trap_gdb()
    return FFALSE'''),
    dict(id="PRO2-17 llvm_dummy returns 1", file=P, targets=PRO,
         old='''function llvm_dummy()::Int
    return 0''',
         new='''function llvm_dummy()::Int
    return 1'''),
    # ---- pl-pro.c is_ht_capacity (pl-pro.c:782-789), aimed by test_pro2.jl "is_ht_capacity is true for 89 and each cap*2+1"
    dict(id="PRO2-18 is_ht_capacity starts at capacity 90", file=P, targets=PRO,
         old='''    cap = 89                            # chr_hashtable_store.pl''',
         new='''    cap = 90                            # chr_hashtable_store.pl'''),
    dict(id="PRO2-19 is_ht_capacity doubles without adding one", file=P, targets=PRO,
         old='''        cap = cap * 2 + 1''',
         new='''        cap = cap * 2'''),
    dict(id="PRO2-20 is_ht_capacity grows by 2*cap+3", file=P, targets=PRO,
         old='''        cap = cap * 2 + 1''',
         new='''        cap = cap * 2 + 3'''),
    dict(id="PRO2-21 is_ht_capacity loops while cap <= arity (89 itself is refused)", file=P, targets=PRO,
         old='''    while cap < arity''',
         new='''    while cap <= arity'''),
    dict(id="PRO2-22 is_ht_capacity accepts every arity at or below its capacity", file=P, targets=PRO,
         old='''    return cap == arity
end''',
         new='''    return cap >= arity
end'''),
    dict(id="PRO2-23 is_ht_capacity accepts the capacity and the next arity (cap + 1 is a capacity too)", file=P, targets=PRO,
         old='''    return cap == arity
end''',
         new='''    return cap == arity || cap + 1 == arity
end'''),
    # ---- pl-prims.c PL_is_acyclic, PL_is_ground (src/pl-prims.jl), aimed by the PRO2 rows of test_acyclic_cells.jl
    dict(id="PRO2-24 PL_is_acyclic reads the location of the term reference below", file=M, targets=PRIMS_NEW,
         old='''    return is_acyclic_cells(ld, -(t + 1))                   # is_acyclic(valTermRef(t))''',
         new='''    return is_acyclic_cells(ld, -t)                         # is_acyclic(valTermRef(t))'''),
    dict(id="PRO2-25 PL_is_acyclic answers the negation", file=M, targets=PRIMS_NEW,
         old='''    return is_acyclic_cells(ld, -(t + 1))                   # is_acyclic(valTermRef(t))''',
         new='''    return !is_acyclic_cells(ld, -(t + 1))                  # is_acyclic(valTermRef(t))'''),
    dict(id="PRO2-26 PL_is_ground answers the negation (non-ground is true)", file=M, targets=PRIMS_NEW,
         old='''    return ground_cells(ld, -(t + 1)) == 0                  # ground(valTermRef(t)) == NULL''',
         new='''    return ground_cells(ld, -(t + 1)) != 0                  # ground(valTermRef(t)) == NULL'''),
    dict(id="PRO2-27 PL_is_ground reads the location of the term reference below", file=M, targets=PRIMS_NEW,
         old='''    return ground_cells(ld, -(t + 1)) == 0                  # ground(valTermRef(t)) == NULL''',
         new='''    return ground_cells(ld, -t) == 0                        # ground(valTermRef(t)) == NULL'''),
    # ---- pl-prims.c compareStandardOrder (src/pl-prims.jl), aimed by the PRO2 row "compareStandardOrder is the standard order in order mode"
    dict(id="PRO2-28 compareStandardOrder runs in equality mode (CMP_NOTEQ for a pair that differs)", file=M, targets=COMPARE,
         old=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)''',
         new=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_EQUAL, cul)'''),
    dict(id="PRO2-29 compareStandardOrder compares the second term with the first", file=M, targets=COMPARE,
         old=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)''',
         new=''') where {T} = compare_std_cells(ld, l2, l1, CMP_MODE_ORDER, cul)'''),
    dict(id="PRO2-30 compareStandardOrder answers the negated order", file=M, targets=COMPARE,
         old=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)''',
         new=''') where {T} = -compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)'''),
    # candidate equivalent: the rows compare terms without a variable, where partial mode answers as order mode (the variable branch of
    # compare_std_cells, src/pl-prims.jl:1495/1503, is the only difference); needs the widened run and the audit's ruling.
    dict(id="PRO2-31 compareStandardOrder runs in partial mode (candidate equivalent on variable-free terms)", file=M, targets=COMPARE,
         old=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)''',
         new=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_PARTIAL, cul)'''),
    # ---- pl-prims.c ph_visited, visited, empty_visited (src/pl-prims.jl), aimed by the PRO2 row "visited, ph_visited, empty_visited, ..."
    # and, for ph_visited, the ground/1 rows of test_prims_c_swipl.jl (ph_ground_cells marks, then unmarks the same functors)
    dict(id="PRO2-32 ph_visited runs the opposite phase (mark and unmark swapped)", file=M, targets=GROUND,
         old='''    return ph_visited_cells(ld, c, mark)                    # ph_visitedWord(&f->definition, ph)''',
         new='''    return ph_visited_cells(ld, c, !mark)                   # ph_visitedWord(&f->definition, ph)'''),
    dict(id="PRO2-33 ph_visited never reports a visited compound", file=M, targets=GROUND,
         old='''    return ph_visited_cells(ld, c, mark)                    # ph_visitedWord(&f->definition, ph)''',
         new='''    ph_visited_cells(ld, c, mark)                           # ph_visitedWord(&f->definition, ph)
    return false'''),
    dict(id="PRO2-34 ph_visited reports every compound as visited", file=M, targets=GROUND,
         old='''    return ph_visited_cells(ld, c, mark)                    # ph_visitedWord(&f->definition, ph)''',
         new='''    ph_visited_cells(ld, c, mark)                           # ph_visitedWord(&f->definition, ph)
    return true'''),
    dict(id="PRO2-35 ph_ground_cells descends a compound only when it was visited already", file=M, targets=GROUND,
         old='''            if !ph_visited(ld, c, mark)''',
         new='''            if ph_visited(ld, c, mark)'''),
    dict(id="PRO2-36 visited answers the negation (a fresh compound is `visited`)", file=M, targets=PRIMS_NEW,
         old='''    return visitedWord_cells(ld, c)                         # visitedWord(&f->definition)''',
         new='''    return !visitedWord_cells(ld, c)                        # visitedWord(&f->definition)'''),
    dict(id="PRO2-37 visited never reports a visited compound (marks and pushes, answers false)", file=M, targets=PRIMS_NEW,
         old='''    return visitedWord_cells(ld, c)                         # visitedWord(&f->definition)''',
         new='''    visitedWord_cells(ld, c)                                # visitedWord(&f->definition)
    return false'''),
    dict(id="PRO2-38 empty_visited answers the negation", file=M, targets=PRIMS_NEW,
         old='    return isempty(ld.cycle_vstack)\n',
         new='    return !isempty(ld.cycle_vstack)\n'),
    dict(id="PRO2-39 empty_visited is true for a stack of at most one cell", file=M, targets=PRIMS_NEW,
         old='    return isempty(ld.cycle_vstack)\n',
         new='    return length(ld.cycle_vstack) <= 1\n'),
    dict(id="PRO2-40 `$trap_gdb`/0 does not call trap_gdb (a breakpoint place)", file=P, targets=PRO,
         old='''    trap_gdb()
    return FTRUE''',
         new='''    return FTRUE''',
         equivalent="src/pl-pro.jl trap_gdb: the body is `return 0` and no state is read or written, so the call has no observable effect "
                    "(upstream's call exists for a debugger breakpoint, pl-pro.c:706-715)"),
]
