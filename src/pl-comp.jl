# UPSTREAM: swipl-devel src/pl-comp.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-comp.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-comp.c (also the backports ea1b569b and 627ecb5d, already ported): cell-tag access behind pl-data.h macros, no change of value, order, error or side effect. Also re-cited: pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# THE CLAUSE COMPILER, HEAD SIDE — SWI-Prolog's pl-comp.c as far as compiling the head of a clause:
# the variable analysis of HEAD AND BODY (`analyse_variables!`, `analyseVariables2!` — the body's
# control structures, the branches of `;` and the goal of `\+`, with the control functors of the
# database's global data, src/pl-funct.jl), argument compilation (`compileArgument!`, upstream's
# iterative version), the instruction merging that turns runs of `H_VOID` into `H_VOID_N` and drops
# the voids before `H_POP`/`I_ENTER`/`I_EXITFACT` (`Output_0!`, `mergeInstructions!`, the table of
# `initVMIMerge`), and `compileClause` for a fact; the clause's LITERAL TABLE its operands index
# (V1 L2, below); the head decompiler (`decompile_head!`). Then the code readers the clause index
# uses: `stepPC`, `skipArgs`, `argKey`.
#
# A CLAUSE WITH A BODY is analysed, its head compiled up to `I_ENTER` and its body by `compileBody!`.
# `_compile_clause_head!` stops at the neck: test/compile/test_analyse_variables_swipl.jl compares
# the head code, every body variable's frame slot and the frame size with swipl's.
#
# WHY THE INDEX READS CODE, NOT TERMS (user, 2026-10-02): SWI computes a clause's index keys from
# this code, and the code's shape changes the result. Reading the code as upstream does keeps the
# kernel's index SWI's. (Until the 2026-10-11 sync there was one exception: SWI lost the key of an
# argument directly after two or more void arguments — `skipArgs`, an upstream defect, fixed in
# 0728e8c — which the kernel had fixed the same way on 2026-10-02.)
#
# ASSERT (since V9c): `assert_term!`, the path of assert/1, assertz/1 and asserta/1 — the clause's
# head and body, its predicate, compiled, added — and their registration table
# (`PL_predicates_from_comp`). Since NF2 clause/2 is registered there too, upstream's NON-DETERMINISTIC
# foreign predicate (`pl_clauseva_va`, `clause_ndet`, with `unify_head`, `unify_atom_compound` and
# `protected_predicate`); the sinks `pl_clause!` stay for their Julia callers until they are re-pointed
# (audit D-0136 Q3).
#
# CONTROL CONSTRUCTS (V9d, one per step): the disjunction `;` (and `|`) since 2026-10-12 —
# `compileBody!`'s frames, with the variable tables it balances (`setVars`, `balanceVars`, `c_var`,
# `orVars`, `copyVarTable`) — and the conditionals `(A -> B ; C)`, `(A -> B)` (`allocChoiceVar!`,
# `try_fast_condition!`), `\+` and the soft-cut `*->`; and, since V9f, `$/1` (`C_DET`, with
# `det_goal_error` and `start_of_cdet` for its errors) and `$/0` (`I_DET`).
# THE DECOMPILER (since V9d): `decompile!` rebuilds `Head :- Body` from a clause's code
# (`decompile_head!`, `decompileBody!`, `decompileBodyNoShift!`, `build_term!`), and clause/2
# answers for rule bodies (`pl_clause!` with a body). A clause with a unification moved into its
# head (`CL_HEAD_TERMS`) gets it back as a goal (`mark_bvar_access`, `moved_unifications!`).
#
# SSU (since SSU1): `Head => Body` and `?=>(Head, Body)` compile (`I_CHP`, `I_SSU_COMMIT`,
# `I_SSU_CHOICE`, upstream's `head_unify`: `?=>` always moves, `=>` never), decompile (the walkers
# treat `I_SSU_*` as `I_ENTER`; `clause_functor` gives the neck) and are read back by `'$rule'/2`
# (`pl_ruleva_va`, `IS_RULE`); the run loop executes them in SSU2.
#
# `islocal` compilation (goal clauses for the meta-call: `subclausearg`, `argvars`, `link_local_var`)
# is ported since V9e-2, as a function of its own (see the compiler of a goal clause below).
#
# The body compiler is ported since V2, and the instructions run in the VM since V4a
# (src/pl-wam.jl). THE COMPILER'S WARNINGS are ported since R1g: the variable analysis' `VD_*`
# flags — a singleton in one branch of `;`, in the goal of `\+`, a `_Name` used twice, an
# unbalanced variable — and the body compiler's goals with no effect (`==`, `\==`, a type test
# with a known outcome), collected for a caller that asks (`compiler_warning`,
# `push_compiler_warnings`) and printed by `assert_term!` when loading a file.

# ── argument positions (pl-comp.c) ──────────────────────────────────────────────────────────────
# PORT: pl-comp.c A_HEAD
"`compileArgument!`: argument in head (pl-comp.c)."
const A_HEAD = Int(0x01)
# PORT: pl-comp.c A_BODY
"`compileArgument!`: argument in body (pl-comp.c)."
const A_BODY = Int(0x02)
# PORT: pl-comp.c A_ARG
"`compileArgument!`: sub-argument (pl-comp.c)."
const A_ARG = Int(0x04)
# PORT: pl-comp.c A_RIGHT
"`compileArgument!`: rightmost argument (pl-comp.c)."
const A_RIGHT = Int(0x08)
# PORT: pl-comp.c A_NOARGVAR
"`compileArgument!`: do not compile using ci->argvar (pl-comp.c)."
const A_NOARGVAR = Int(0x10)

# ── instruction merging (pl-incl.h, pl-comp.c) ──────────────────────────────────────────────────
# PORT: pl-incl.h VMI_REPLACE
"Merge by replacing the previous instruction (pl-incl.h `vmi_merge_type`)."
const VMI_REPLACE = 0
# PORT: pl-incl.h VMI_STEP_ARGUMENT
"Merge by incrementing the previous instruction's argument (pl-incl.h `vmi_merge_type`)."
const VMI_STEP_ARGUMENT = 1

# PORT: pl-incl.h vmi_merge
"How an instruction merges with the one before it (pl-incl.h `vmi_merge`)."
struct vmi_merge
    code::code              # Code to merge with
    how::Int                # How to merge?
    merge_op::code          # Opcode of merge
    merge_ac::Int           # #arguments of merged code
    merge_av::code          # Argument vector — upstream's `merge_av[1]`
end

# PORT: pl-comp.c initVMIMerge
# DIVERGES: a constant table read through a function instead of `merge_def[]` filled at start-up
# (no module-level mutable state); each instruction's entries in upstream's order (pl-comp.c:1876-1888).
"""
The merges of instruction `c1` with the instruction that follows it (pl-comp.c `initVMIMerge`):
`H_VOID H_VOID` → `H_VOID_N 2`, `H_VOID_N H_VOID` → count + 1, and a void before `I_ENTER`,
`I_EXITFACT`, `I_SSU_COMMIT`, `I_SSU_CHOICE` or `H_POP` disappears.
"""
function initVMIMerge(c1::code)::Union{Nothing, NTuple{6, vmi_merge}}
    if c1 == H_VOID_N
        return (
            vmi_merge(H_VOID, VMI_STEP_ARGUMENT, code(0), 0, code(0)),  # mergeStep(H_VOID_N, H_VOID)
            vmi_merge(I_ENTER, VMI_REPLACE, I_ENTER, 0, code(0)),
            vmi_merge(I_EXITFACT, VMI_REPLACE, I_EXITFACT, 0, code(0)),
            vmi_merge(I_SSU_COMMIT, VMI_REPLACE, I_SSU_COMMIT, 0, code(0)),  # (SSU1, pl-comp.c:1884)
            vmi_merge(I_SSU_CHOICE, VMI_REPLACE, I_SSU_CHOICE, 0, code(0)),  # (SSU1, pl-comp.c:1886)
            vmi_merge(H_POP, VMI_REPLACE, H_POP, 0, code(0))
        )
    elseif c1 == H_VOID
        return (
            vmi_merge(H_VOID, VMI_REPLACE, H_VOID_N, 1, code(2)),     # mergeSeq(H_VOID, H_VOID, H_VOID_N, 1, 2)
            vmi_merge(I_ENTER, VMI_REPLACE, I_ENTER, 0, code(0)),
            vmi_merge(I_EXITFACT, VMI_REPLACE, I_EXITFACT, 0, code(0)),
            vmi_merge(I_SSU_COMMIT, VMI_REPLACE, I_SSU_COMMIT, 0, code(0)),  # (SSU1, pl-comp.c:1883)
            vmi_merge(I_SSU_CHOICE, VMI_REPLACE, I_SSU_CHOICE, 0, code(0)),  # (SSU1, pl-comp.c:1885)
            vmi_merge(H_POP, VMI_REPLACE, H_POP, 0, code(0))
        )
    end
    return nothing
end

# ── warning declarations (pl-comp.c), since R1g ─────────────────────────────────────────────────
# PORT: pl-comp.c CW_MAX_ARGC
"The most context arguments of a compiler warning (pl-comp.c)."
const CW_MAX_ARGC = 3

# PORT: pl-comp.c cw_def
"A compiler warning's declaration: its name and how many context arguments it takes (pl-comp.c `cw_def`)."
struct cw_def
    name::Symbol
    argc::Int
end

# PORT: pl-comp.c cw_defs
# DIVERGES: a tuple, without upstream's closing `CW(NULL, 0)`.
"The compiler's warnings (pl-comp.c `cw_defs`)."
const cw_defs = (
    cw_def(:eq_vv, 2),                  # Var == Var
    cw_def(:eq_singleton, 2),           # SingleTon == ?
    cw_def(:neq_vv, 2),                 # Var \== Var
    cw_def(:neq_singleton, 2),          # SingleTon \== ?
    cw_def(:unify_singleton, 2),        # SingleTon = ?
    cw_def(:always, 1),                 # always(Bool, pred(Arg))
    cw_def(:nonvar_false, 1),           # nonvar(SingleTonOrFirst)
    cw_def(:unbalanced_var, 1),         # Var initialised in some disjunctions
    cw_def(:branch_singleton, 1),       # Singleton in some branch
    cw_def(:negation_singleton, 1),     # Singleton in \+(Goal)
    cw_def(:multiton, 1),               # Multiple _Name variables
    cw_def(:integer_false, 1),          # integer(VarOrNonInt)
    cw_def(:integer_true, 1)            # integer(Integer)
)

# PORT: pl-comp.c c_warning
# DIVERGES: the context arguments are the terms themselves (`argv`), where upstream keeps their
# addresses and `push_compiler_warnings` makes term references of them (`av`); the warnings of one
# compilation are a vector in the order raised (`compileInfo.warnings`), so no `next`.
"A warning raised while compiling a clause (pl-comp.c `c_warning`)."
struct c_warning{T}
    def::cw_def         # Warning definition
    pc::Int             # PC offset in clause
    argv::Vector{T}     # context arguments
end

# ── compiler state (pl-comp.c) ──────────────────────────────────────────────────────────────────
# PORT: pl-comp.c vardef as VarDef
# DIVERGES: what the analysis needs of upstream's record — the slot, the occurrence count, the
# flags and the name. A variable is found by its `var_key` in `compileInfo.vardefs` where upstream
# overwrites the variable's cell with a reference to the record, so there is no `address` or
# `saved`: the variable of a slot is rebuilt from its key (`analyse_variables!`). `arg_value`, the
# term moved, is kept in `compileInfo.arg_value` by the argument's slot (this record has no term
# type); `arg_pos` identifies the `=/2` goal moved (see `annotate_unify!`). `name` is the atom's
# name as a `Symbol` (`nothing`: upstream's 0).
# DIVERGES: (pl-comp.c resetVars) upstream's `resetVars()` undoes the analysis' marks, `*vd->address = vd->saved` for
# the `filledVars` records, giving the variables their cells back; this record has no `address` or `saved` and the
# analysis writes nothing into the term, so there is nothing to restore (the call sites say so: `getTargetModule!`).
"The analysis of one variable of a clause (pl-comp.c `vardef`)."
mutable struct VarDef
    index::Int          # slot assigned by the analysis
    offset::Int         # offset in environment frame
    times::Int          # occurrences
    flags::UInt32       # VD_*
    arg_pos::Int        # the ordinal of the =/2 goal moved into the head (VD_ARGUMENT)
    name::Union{Nothing, Symbol}    # name (if available)
    an_node::Int        # Branch node (see an_node); 10.1.21
    an_last::Int        # Last node it was seen in (10.1.21)
end

# PORT: pl-comp.c VD_MAYBE_SINGLETON
"`VarDef` flag: used once in a branch of `;`, not yet seen after it (pl-comp.c)."
const VD_MAYBE_SINGLETON = UInt32(0x01)
# PORT: pl-comp.c VD_SINGLETON
"`VarDef` flag: introduced in the goal of `\\+` and used once there (pl-comp.c)."
const VD_SINGLETON = UInt32(0x02)
# PORT: pl-comp.c VD_MAYBE_UNBALANCED
"`VarDef` flag: met in one branch of `;` and not in the other (pl-comp.c)."
const VD_MAYBE_UNBALANCED = UInt32(0x04)
# PORT: pl-comp.c VD_UNBALANCED
"`VarDef` flag: unbalanced, and used after the branches (pl-comp.c)."
const VD_UNBALANCED = UInt32(0x08)

# PORT: pl-comp.c VD_ARGUMENT
"`VarDef` flag: unified against an argument — a unification moved into the head (pl-comp.c)."
const VD_ARGUMENT = UInt32(0x10)
# PORT: pl-comp.c VD_ARGUMENT_DONE
"`VarDef` flag: the moved unification's head code was generated (pl-comp.c)."
const VD_ARGUMENT_DONE = UInt32(0x20)
# PORT: pl-comp.c VD_NOSHARE
"`VarDef` flag: cannot share its slot — it occurs in more than one branch node (pl-comp.c; 10.1.21)."
const VD_NOSHARE = UInt32(0x40)

# PORT: pl-comp.c an_node
# (10.1.21) Branch-local slot sharing. The body is seen as a tree of branch nodes. Node 0 is the clause. Each alternative of a
# disjunction ((A;B), (C->T;E), (C*->T;E)) is a node whose parent is the node holding the disjunction. A variable whose occurrences are all in
# the same branch node (other than the clause) is "branch-local". Branch-local variables of different alternatives of the same disjunction can
# share a slot because alternatives never run concurrently: the next alternative starts only after the previous one has no more solutions.
# Different disjunctions in the same node use disjoint slots: backtracking into an earlier disjunction may resume code that reads its
# variables. Branch-local variables are given the slots from `clause.shared_base`. The decompiler uses this to create a new variable for
# such slots when it enters an alternative (see `decompileBodyIter!`).
# DIVERGES: nodes and disjunctions are numbered as upstream (0-based, node 0 the clause; `ci.an_nodes[n + 1]`), the sizes are `Int` where
# upstream's are `clsize_t`; the `tmp_buffer`s are Vectors (no MEMORY_OVERFLOW).
"A node of the branch tree of a clause body (pl-comp.c `an_node`)."
mutable struct an_node
    parent::Int         # Node holding the disjunction
    disj::Int           # Disjunction I am an alternative of
    own::Int            # # branch-local variables
    acc::Int            # Size of nested disjunctions
    size::Int           # own + acc
    own_next::Int       # Next slot for own variables
    disj_next::Int      # Next slot for nested disjunctions
    slots::Int          # Offset in ci.an_slots (0-based; 10.1.21)
    nslots::Int         # # slots used in the subtree (10.1.21)
end
an_node(parent::Int, disj::Int) = an_node(parent, disj, 0, 0, 0, 0, 0, 0, 0)

# PORT: pl-comp.c an_disj
"A disjunction of the branch tree of a clause body (pl-comp.c `an_disj`)."
mutable struct an_disj{T}
    parent::Int         # Node holding the disjunction
    first::Int          # First alternative node
    second::Int         # Second alternative node (10.1.21)
    size::Int           # Max size of the alternatives
    start::Int          # First slot
    placed::Bool        # start is assigned
    term::T             # The (A;B) term (10.1.21; upstream's `Word term`, here the compound itself, found by `===`)
end
an_disj{T}(parent::Int, term::T) where {T} = an_disj{T}(parent, 0, 0, 0, 0, false, term)

# PORT: pl-comp.c an_occ
"An occurrence of a variable in a branch node (pl-comp.c `an_occ`; 10.1.21)."
struct an_occ
    node::Int           # Node the variable appears in
    vd::VarDef          # The variable
end

# PORT: pl-comp.c slot_set
# DIVERGES: upstream's `slots` is a pointer into `ci->an_slots`; here that vector and the 0-based offset into it.
"A sorted set of slots: `size` entries of `slots` from the 0-based offset `off` (pl-comp.c `slot_set`; 10.1.21)."
struct slot_set
    slots::Vector{Int}
    off::Int
    size::Int
end

# PORT: pl-comp.c branch_var
"A variable met inside a branch of `;` or the goal of `\\+` (pl-comp.c `branch_var`)."
mutable struct branch_var
    vdef::VarDef        # Definition record
    saved_times::Int    # Times saved from left branch
    saved_flags::UInt32 # Flags saved from left branch
end

# PORT: pl-comp.c cutInfo
"How `!` compiles in the current context (pl-comp.c `cutInfo`): `var` 0 is a clause-level cut, `I_CUT`."
struct cutInfo
    var::Int                # Variable for local cuts
    nextvar::Int
    instruction::code       # Instruction to use: C_CUT/C_LCUT
end

# ── the compiler's view of a clause on the cells (L1f f3a, audit D-0044) ─────────────────────────────
# ORIGINAL: upstream's compiler reads the clause's CELLS (`Word`s); the kernel's takes VALUES (the L1 design
# keeps the compiler on values; upstream compiles from the cells). `export_cells` makes that value
# straight from the cells. ONE `cell_export` per clause: the same unbound cell is the same
# variable across head, body and `$variable_names`, each a fresh kernel key (`fresh_var_keys!`: no stamp,
# no cell, no binding); `cells` maps it back, so what the compiler hands back to Prolog (its warnings,
# whose variables `$variable_names` names) is the clause's own cells (`import_cells!`). A compound met
# twice is exported once (`done`); a value has no identity, so a CYCLE has no value — the callers test
# `is_acyclic_cells` first (representation_error(cyclic_term), as upstream's analysis raises), and the
# export throws on one.
"One clause's export from the cells (L1f f3a): its variables both ways, its compounds once."
struct cell_export{T}
    vars::Dict{Int, T}                  # an unbound cell's position → its variable
    cells::Dict{UInt64, Int}            # … the variable's key → the cell's position
    done::Dict{Int, T}                  # a compound's functor position → its value
    attvars::Set{UInt64}                # the keys of the variables whose cell is an attributed variable
end
cell_export{T}() where {T} = cell_export{T}(
    Dict{Int, T}(), Dict{UInt64, Int}(), Dict{Int, T}(), Set{UInt64}()
)

# PORT: pl-comp.c target_module_type
"What the `Module` of a `Module:Goal` (or `Goal@Module`) body is: none, a module, a variable (pl-comp.c; MOD3a)."
@enum target_module_type::UInt8 begin
    TM_NONE = 0             # No explicit target
    TM_MODULE               # Explicit module target
    TM_VAR                  # Explicit variable target
end

# PORT: pl-comp.c target_module
# DIVERGES: the module is its INDEX in the database's table (0 = none), as `definition.module_`.
"The target of a `Module:Goal` body context (pl-comp.c; MOD3a): its kind, the variable or the module."
struct target_module
    type::target_module_type        # Type of target module
    var_index::Int                  # Index of var if TM_VAR
    module_::Int                    # Module = TM_MODULE (its index)
end

"No explicit target (`type = TM_NONE`, pl-comp.c:2047)."
const TARGET_MODULE_NONE = target_module(TM_NONE, 0, 0)

# PORT: pl-comp.c compileInfo
# DIVERGES: the fields the head compiler, the variable analysis and the call operands use;
# `vardefs` is upstream's LD->comp.vardefs keyed by `var_key`, `mstate_candidates`/
# `mstate_merge_pos` are `mstate`, `used_var` is the VarTable (`vartablesize` its length),
# `branch_vars` is `nothing` or the vector upstream keeps in `branch_varbuf`, `literals` the
# clause's literal table as it is built (since V1 L2), and `procedures` its procedure table (since V1).
# `islocal`, `subclausearg`, `argvars`, `argvar` since V9e-2 (a GOAL clause for `call/1` of a control
# construct): the pseudo variables' cells are written as the clause compiles, into the frame at
# `local_base` of the local data `local_ld` (upstream writes them at `lTop` through LD); since f3b-3
# `local_words` holds, for a goal clause read off the cells (`localGoal`), each compound or string
# argument's placeholder and its WORD, which its pseudo variable's cell takes (`*k = *arg`) — a
# list, not an `IdDict`: two arguments of one value are one `===` key (a string compares by content,
# the interned implementation shares a ground compound), and each keeps its own word. No `clause`
# (the clause is created after the code). `progress` (the interrupt test's count, G1-C) and `ld`
# (LD, read by that test: the engine's local data, `nothing` in a compileInfo a test builds) come
# before `gd`. `colon_context` since MOD3a and `at_context` since MOD3b (last, before
# `gd`; upstream's come after `branch_vars`). Since R1g: `singletons`,
# `warning_list` (0: the caller wants no warnings) and `warnings` (`nothing` until the first one,
# then in the order raised — see `c_warning`); `styleCheck` is upstream's GLOBAL
# `debugstatus.styleCheck`, copied from the local data when the compilation starts, and
# `variable_names` the value of `$variable_names` then (`get_variable_names`). `cut` is a clause-level cut
# (`var` 0) until a condition sets a local one (since V9d). `variables` is `ci->clause->variables`,
# the frame size: the Prolog variables, then one slot per condition (`allocChoiceVar!`). `module_` is
# upstream's `module`, a Julia keyword. `procs` (SYNC: 11.1.0 ff01f74d8) is upstream's buffer of the procedures the compiler holds a
# reference to; `procedures` is the table that goes into the clause.
# DIVERGES: (pl-comp.c freeVarDefs) upstream's `freeVarDefs(ld)` (pl-setup.c:1774, when a thread's local data is freed)
# `freeHeap`s every `vardef` of `ld->comp.vardefs` and the array; `vardefs` here is a Dict owned by this
# compileInfo, collected with it, so there is nothing to free.
"The state of one clause compilation (pl-comp.c `compileInfo`)."

mutable struct compileInfo{T}
    const module_::module_t{T}                              # module: module to compile into
    const procedure::Procedure{T}                           # Procedure it belongs to
    arity::Int                                              # arity of top-goal
    codes::Vector{code}                                     # scratch code table
    vardefs::Dict{UInt64, VarDef}                           # variables with a slot
    used_var::BitVector                                     # boolean array of used variables
    mstate_candidates::Union{Nothing, NTuple{6, vmi_merge}} # Merge candidates
    mstate_merge_pos::Int                                   # The merge candidate location
    literals::Vector{T}                                     # the literal table being built
    procedures::Vector{Procedure{T}}                        # the procedure table being built
    branch_vars::Union{Nothing, Vector{branch_var}}         # We are in a branch
    cut::cutInfo                                            # how to compile !
    variables::Int                                          # (ci->clause->variables: the frame size)
    head_unify::Bool                                        # In unifications against arguments
    flags::UInt32                                           # (ci->clause's flags: CL_HEAD_TERMS, CL_SHARED_SLOTS)
    av_unify::Int                                           # (=/2 goals the analysis met)
    cb_unify::Int                                           # (=/2 goals the compiler met)
    arg_value::Dict{Int, T}                                 # (vardef arg_value, by argument slot)
    singletons::Int                                         # Marked singletons in disjunctions
    styleCheck::Int                                         # (debugstatus.styleCheck)
    warning_list::term_t                                    # see compiler_warning()
    warnings::Union{Nothing, Vector{c_warning{T}}}
    variable_names::Union{Nothing, T}                       # ($variable_names, resolved)
    cell_export::Union{Nothing, cell_export{T}}             # (L1f f3a: the clause's export, or none)
    islocal::Bool                                           # Temporary local clause
    subclausearg::Bool                                      # processing subclausearg
    argvars::Int                                            # islocal argument pseudo vars
    argvar::Int                                             # islocal current pseudo var
    local_ld::Union{Nothing, PL_local_data{T}}              # (islocal: the frame's local data)
    local_base::Int                                         # (islocal: the frame, lTop)
    local_words::Union{Nothing, Vector{Pair{T, word}}}      # (islocal on the cells: argvar → *arg)
    colon_context::target_module                            # Context:Goal (MOD3a)
    at_context::target_module                               # Call@Context (MOD3b)
    progress::Int                                           # Progress counter (G1-C)
    ld::Union{Nothing, PL_local_data{T}}                    # (LD: is_signalled(), G1-C)
    an_nodes::Vector{an_node}                               # an_node array (slot sharing; 10.1.21)
    an_disjs::Vector{an_disj{T}}                            # an_disj array (slot sharing)
    an_cur::Int                                             # Current an_node
    shared_base::Int                                        # (ci->clause->shared_base)
    an_occs::Vector{an_occ}                                 # an_occ array (slot sets; 10.1.21)
    an_slots::Vector{Int}                                   # clsize_t array (slot sets)
    an_index::IdDict{T, Tuple{Int, Int}}                    # Disjunctions by term -> (first, second) (upstream: `an_ref *`, sorted)
    an_valid::Bool                                          # Slot sets are available
    local_atoms::Bool                                       # Atoms stay local (P_LOCALISED; 10.1.21)
    held_atoms::Vector{word}                                # (the atoms the code names, held while it is made: `_ci_atom_word!`)
    held_functors::Vector{word}                             # (its functors: `_ci_functor!`)
    procs::Vector{Procedure{T}}                             # Referenced procedures; see release_compile_procs()
    const gd::PL_global_data{T}                             # (GD: its atom table, L1b C6b)
end

# PORT: pl-comp.c resetVarDefs as compileInfo
# DIVERGES: upstream's `resetVarDefs(n)` (called by `analyse_variables`) sets the `address` of the first `n` (= arity)
# records of `LD->comp.vardefs` to NULL, allocating the missing ones; this constructor starts a compilation with an
# EMPTY `vardefs` Dict, so no variable has a record and there is nothing to clear: the records of the arguments are
# made on first sight by `analyseVariables2!` (see `getVarDef` there).
"""
A fresh compilation, into module `m`, of a clause of procedure `proc`, whose predicate has `arity`
arguments (pl-comp.c `compileClause`).
"""
compileInfo{T}(
    gd::PL_global_data{T}, arity::Int, m::module_t{T}, proc::Procedure{T}
) where {T} =
    compileInfo{T}(
        m, proc, arity, code[], Dict{UInt64, VarDef}(), falses(0), nothing, 0, T[],
        Procedure{T}[], nothing, cutInfo(0, 0, code(0)),         # ci->cut.var = 0 (c:2068)
        0, false, UInt32(0), 0, 0, Dict{Int, T}(),              # head_unify: compileClause's
        0, 0, 0, nothing, nothing, nothing,                     # no style checks, no warnings, no export
        false, false, 0, 0, nothing, 0, nothing,                # not a goal clause
        TARGET_MODULE_NONE,                                     # ci->colon_context.type = TM_NONE (c:2047)
        TARGET_MODULE_NONE,                                     # ci->at_context.type = TM_NONE (c:2049)
        0, nothing,                                             # no progress; LD: set by the compiling caller
        an_node[an_node(-1, -1)], an_disj{T}[], 0, 0,            # node 0 (the clause): `analyseVariables2!` called alone sees it, as upstream's analyse_variables makes it
        an_occ[], Int[], IdDict{T, Tuple{Int, Int}}(), false,   # no slot sets yet (`an_slot_sets!`)
        false, word[], word[],                                  # ci->local_atoms: compileClause's; nothing held
        Procedure{T}[],                                         # initBuffer(&ci->procs)
        gd
    )

# PORT: pl-comp.c getTargetModule as getTargetModule!
# (pl-comp.c:1752-1784 at the pin:
#     deRef(t);
#     if ( (iv=isIndexedVarTerm(*t)) >= 0 )
#     { if ( ci->islocal || !isFirstVar(ci->used_var, iv) )
#       { if ( ci->islocal )
#         { if ( (rc=link_local_var(t, iv, ci)) != true ) return rc; }
#         tm->var_index = iv; tm->type = TM_VAR;
#       } else
#       { PL_error(NULL, 0, NULL, ERR_INSTANTIATION); return false; }
#     } else if ( isTextAtom(*t) )
#     { tm->module = lookupModule(word2atom(*t)); tm->type = TM_MODULE;
#       if ( !ci->islocal && tm->module->class == ATOM_temporary )
#         return PL_error(NULL, 0, "temporary module", ERR_PERMISSION,
#                         ATOM_reference, ATOM_module, pushWordAsTermRef(t));
#     } else
#     { resetVars(); PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_module, pushWordAsTermRef(t)); popTermRef(); return false; }
#     return true;)
# DIVERGES: the target is written into `ci.colon_context`, or `ci.at_context` with `at` (MOD3b:
# `Goal@Module`'s), where upstream writes through the pointer `tm`; `t` is the analysed term (no
# `deRef`); a culprit is a new term reference holding the term (`import_cells!` off the clause's
# export, as `compileClause`'s NOT_CALLABLE culprit), where upstream pushes a temporary one; no
# `resetVars` (the kernel's analysis keeps no marks in the term). A void `_` is no indexed variable:
# it is a type error as upstream's (`isIndexedVarTerm` -1).
"""
    getTargetModule!(gd, ld, ci, t, at=false) -> Bool

Make the `Module` `t` of a `Module:Goal` body the colon context of `ci` (with `at`: the `Module` of
a `Goal@Module` body its at context) (pl-comp.c): a variable
already met (or any variable of a goal clause) `TM_VAR`, a text atom its module (created) `TM_MODULE`.
False with the error raised: `instantiation_error` for a variable met first here, `type_error(module, T)`
for any other term, `permission_error(reference, module, M)` for a temporary module outside a goal clause.
"""
function getTargetModule!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ci::compileInfo{T}, t::T, at::Bool=false
)::Bool where {T}
    iv = kind(t) === VAR ? isIndexedVarTerm(ci, t) : -1
    if iv >= 0
        if ci.islocal || !isFirstVar(ci.used_var, iv)
            if ci.islocal
                link_local_var!(ci, t, iv) || return false
            end
            tm = target_module(TM_VAR, iv, 0)
            at ? (ci.at_context = tm) : (ci.colon_context = tm)    # tm->var_index = iv; tm->type = TM_VAR
        else
            PL_error(ld, ERR_INSTANTIATION)
            return false
        end
    elseif kind(t) === SYM && !is_reserved_symbol(t) && !is_blob(t)   # isTextAtom(*t)
        m = lookupModule(gd, t)
        tm = target_module(TM_MODULE, 0, m.index)
        at ? (ci.at_context = tm) : (ci.colon_context = tm)    # tm->module = lookupModule(…); tm->type = TM_MODULE
        if !ci.islocal && sym_key(m.class) == sym_key(mk_sym(T, :temporary))
            return PL_error(
                ld, "", 0, "temporary module", ERR_PERMISSION,
                mk_sym(T, :reference), mk_sym(T, :module), _target_culprit(ld, ci, t)
            )
        end
    else
        PL_error(ld, ERR_TYPE, mk_sym(T, :module), _target_culprit(ld, ci, t))
        return false
    end
    return true
end

# ORIGINAL (MOD3a): getTargetModule's culprit, as compileClause's NOT_CALLABLE culprit is made.
"A new term reference holding `t`, a term of `ci`'s clause (`pushWordAsTermRef(t)`; MOD3a)."
function _target_culprit(ld::PL_local_data{T}, ci::compileInfo{T}, t::T)::term_t where {T}
    b = PL_new_term_ref(ld)
    b == 0 && return 0
    ex = ci.cell_export
    if ex === nothing                                          # (a caller with terms: white box)
        setSlotValue!(ld, b + 1, t)
    else                                                       # (the clause's own cells)
        ld.slots[b + 1] = import_cells!(ld, ex, t)
    end
    return b
end

# PORT: pl-comp.c register_clause_atom
# SYNC: 10.1.21
# DIVERGES: `ctx` (upstream's unused `void *`) is the database, whose atom table holds the counts; so in the next one.
"The callback of `register_clause_symbols` that registers an atom of a clause: true (pl-comp.c)."
function register_clause_atom(a::word, ctx::PL_global_data, ld::L=nothing)::Bool where {L}
    PL_register_atom(ctx.atoms, a, ld)
    return true
end

# PORT: pl-comp.c register_local_clause_atom
# SYNC: 10.1.21
"As `register_clause_atom`, but a local atom stays local (pl-comp.c): true."
function register_local_clause_atom(a::word, ctx::PL_global_data)::Bool
    registerAtomLocally(ctx.atoms, a)
    return true
end

# PORT: pl-comp.c register_clause_symbols
# SYNC: 10.1.21; 11.1.0 ff01f74d8, 77c3148da: and to its procedures and modules
# DIVERGES: `gd` is the database and `ld` the running engine, `nothing` without one (see `for_atoms_in_codes`).
"""
    register_clause_symbols(gd, clause, islocal, ld=nothing)

Add the references of a new clause to its atoms, functors, procedures and modules (pl-comp.c). The clauses of a thread-local predicate (`islocal`) are
only accessible to their thread, so their atoms may stay local. `freeClause!` gives the references back over the same walk.
"""
function register_clause_symbols(
    gd::PL_global_data{T}, clause::Clause{T}, islocal::Bool, ld::L=nothing
)::Nothing where {T, L}
    forAtomsAndFunctorsInClause(
        a -> islocal ? register_local_clause_atom(a, gd) : register_clause_atom(a, gd, ld),
        gd, clause, f -> acquireFunctor(gd.functors, f), ld, acquireProcedureRef,
        m -> acquireModulePtr(gd, m)
    )
    return nothing
end

# PORT: pl-comp.c release_compile_procs
# SYNC: 11.1.0 ff01f74d8
# DIVERGES: `compileClause` calls it at its one exit, upstream at both of its own. `compileGoalClause` has no call: a local clause puts no
# procedure in `ci.procs`.
"""
The compiler holds a reference to each procedure it calls (see `lookupBodyProcedureRef`) until the clause is registered, which adds a
reference for each call (`register_clause_symbols`). Local clauses are not registered, so they call permanent procedures
(`lookupBodyProcedure`) (pl-comp.c).
"""
function release_compile_procs(ci::compileInfo)::Nothing
    for p in ci.procs
        releaseProcedureRef(p)
    end
    empty!(ci.procs)                                           # discardBuffer(&ci->procs)
    return nothing
end

# ORIGINAL: upstream's compiler copies the words of the term, which the stacks hold and an atom collection marks there, so the code
# needs no reference before `register_clause_symbols`. Here a clause is compiled from a term of the interface, which is on no stack: the
# compilation holds one reference on each atom and functor whose word it writes, and gives it back when the clause has its own or has failed
# (`_ci_release_symbols!`). The code of a goal clause is read from the cells of the goal, so it holds none.
"The atom word of the symbol `v` for the code of the compilation `ci`, which holds the atom unless it compiles a goal."
function _ci_atom_word!(ci::compileInfo{T}, v::T)::word where {T}
    atoms, syms = ci.gd.atoms, ci.gd.atom_symbols
    ci.islocal && return _uncounted_atom_word!(atoms, syms, v, ci.ld)
    w = _atom_word!(atoms, syms, v, ci.ld)                     # the lookup of a text takes the reference
    has_blob_handle(v) && registerAtomLocally(atoms, w)
    push!(ci.held_atoms, w)
    return w
end

# ORIGINAL: see `_ci_atom_word!`. The functor of a goal is a word of its cells or, once compiled, of the code (`make_atoms_reachable`).
"The functor word of `name/arity` for the code of the compilation `ci`, which holds the functor unless it compiles a goal."
function _ci_functor!(ci::compileInfo{T}, name::word, arity::Int)::word where {T}
    ci.islocal &&
        return lookupVolatileFunctor(ci.local_ld::PL_local_data{T}, name, arity)
    f = lookupFunctorRef(ci.gd.functors, name, arity, ci.ld)
    push!(ci.held_functors, f)
    return f
end

# ORIGINAL: see `_ci_atom_word!`.
"Give back the references the compilation `ci` holds on the atoms and functors of its code."
function _ci_release_symbols!(ci::compileInfo{T})::Nothing where {T}
    for a in ci.held_atoms
        PL_unregister_atom(ci.gd.atoms, a, ci.ld)
    end
    for f in ci.held_functors
        releaseFunctor(ci.gd.functors, f)
    end
    empty!(ci.held_atoms)
    empty!(ci.held_functors)
    return nothing
end

# PORT: pl-comp.c pushTargetModule as pushTargetModule!
# (pl-comp.c:1788-1798 at the pin: TM_MODULE → `Output_1(ci, B_ATOM, tm->module->name)`, else
# `Output_1(ci, B_ARGVAR, VAROFFSET(index))` — "TBD: Handle islocal", "Writing to a @ or : term")
# DIVERGES: the `B_ATOM` operand is the packed literal of the module's name (`atom_operand`, L1b C6b);
# `_ci_atom_word!` makes its word.
"Emit the code that pushes the target module `tm` as the next argument of a term being built (pl-comp.c; MOD3a)."
function pushTargetModule!(ci::compileInfo{T}, tm::target_module)::Nothing where {T}
    if tm.type == TM_MODULE
        a = ci.gd.modules[tm.module_].atom
        lit = addLiteral!(ci, a)
        Output_1!(
            ci, B_ATOM,                                        # tm->module->name
            atom_operand(lit, _ci_atom_word!(ci, a))
        )
    else                                                       # TBD: Handle islocal
        Output_1!(ci, B_ARGVAR, VAROFFSET(tm.var_index))       # Writing to a @ or : term
    end
    return nothing
end

# PORT: pl-comp.c getVarDef
# DIVERGES: no array of records by slot (`LD->comp.vardefs`, grown by doubling from 32 and reused
# by the next compilation, with `resetVarDefs` clearing it): a compilation holds its records in
# `compileInfo.vardefs`, keyed by the variable (`var_key`), and `analyseVariables2!` asks for the
# record of a slot when it meets the variable the first time, so the record is made there, with
# the occurrence count 1 where upstream's `memset` gives 0 and the caller counts the first
# occurrence itself (`vd->times++ == 0`). No `functor` word (`FUNCTOR_dvard1`: the record is
# never written into the term) and no `outOfCore()`.
"The record of the variable that gets slot `index`, as first met (pl-comp.c)."
function getVarDef(index::Int)::VarDef
    return VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)
end

# PORT: pl-comp.c pushBranchVar
"Record that variable `v` was met in the current branch (pl-comp.c)."
function pushBranchVar!(ci::compileInfo, v::VarDef)::Nothing
    bvs = ci.branch_vars
    bvs === nothing && error("pushBranchVar: not in a branch")
    push!(bvs, branch_var(v, 0, UInt32(0)))
    return nothing
end

# ── warnings (pl-comp.c), since R1g ─────────────────────────────────────────────────────────────
# PORT: pl-comp.c compiler_warning
# DIVERGES: the warning is named by a `Symbol` and its context arguments come as a vector of TERMS
# (upstream: varargs of addresses) — for `always` the value, the predicate's name and the argument,
# the first two made atoms by the caller (upstream makes them here, on the global stack, and can
# return `GLOBAL_OVERFLOW`); where the process end of `sysError` returns the answer is false. Nothing is
# allocated that can fail, so it returns `true`.
"""
Record the warning `name`, with its context arguments `argv`, for the clause being compiled — when
the caller of the compiler asked for warnings (`ci.warning_list`; pl-comp.c).
"""
function compiler_warning(ci::compileInfo{T}, name::Symbol, argv::Vector{T})::Bool where {T}
    ci.warning_list == 0 && return true

    k = findfirst(d -> d.name === name, cw_defs)
    k === nothing && return sysError(ci.ld, "Undefined compiler warning: $name")
    def = cw_defs[k]
    @assert length(argv) == def.argc + (name === :always ? 2 : 0)

    ws = ci.warnings
    if ws === nothing
        ws = c_warning{T}[]
        ci.warnings = ws
    end
    push!(ws, c_warning{T}(def, length(ci.codes), argv))        # w->pc = entriesBuffer(&ci->codes)

    return true
end

# ORIGINAL (L1f f3a): the variable of unbound cell `p`, made on first sight (see `cell_export`).
function _export_var!(ex::cell_export{T}, p::Int)::T where {T}
    v = get(ex.vars, p, nothing)
    v === nothing || return v
    v = mk_var(T, fresh_var_keys!(1))
    ex.vars[p] = v
    ex.cells[var_key(v)] = p
    return v
end

# ORIGINAL (L1f f3a): a dereferenced location's value when it is not a compound to walk: `nothing` for one.
function _export_leaf!(
    ld::PL_local_data{T}, ex::cell_export{T}, (k, w, p)::Tuple{UInt8, word, Int}
)::Union{Nothing, T} where {T}
    k == DU_CELL && return _export_var!(ex, p)
    if k == DU_ATTVAR       # an attributed variable: a variable outside (AV3), which the compiler tells apart
        v = _export_var!(ex, p)
        push!(ex.attvars, var_key(v))
        return v
    end
    k == DU_VALUE && return _value_term(ld, w)
    isAtomW(w) && return _atom_value(ld, w)
    return get(ex.done, valPtr(w), nothing)                 # a compound: exported already, or nothing
end

# ORIGINAL (L1f f3a): see `cell_export`.
"""
    export_cells(ld, ex, loc) -> T

The value of the term at location `loc` (a global position, or `-i` for slot `i`), read off the cells: its
unbound cells `ex`'s variables, its compounds built once. Throws an `ArgumentError` on a cycle.
"""
function export_cells(ld::PL_local_data{T}, ex::cell_export{T}, loc::Int)::T where {T}
    d = _deref_loc(ld, loc)
    v = _export_leaf!(ld, ex, d)
    v === nothing || return v
    stack = Tuple{Int, Vector{T}}[]                         # (functor position, children so far)
    on_path = Set{Int}()                                    # the compounds being exported
    q = valPtr(d[2])
    while true
        if q != 0                                           # start compound q
            q in on_path && throw(ArgumentError("export_cells: a cyclic term has no value"))
            push!(on_path, q)
            name = nameFunctor(ld.functors, ld.gstack[q])
            push!(stack, (q, name == ld.atom_dexpr ? T[] : T[_atom_value(ld, name)]))
            q = 0
        end
        f, kids = stack[end]
        fd = ld.gstack[f]
        n = arityFunctor(ld.functors, fd)
        i = length(kids) - (nameFunctor(ld.functors, fd) == ld.atom_dexpr ? 0 : 1) + 1
        if i > n
            pop!(stack)
            delete!(on_path, f)
            r = mk_expr(T, kids)
            ex.done[f] = r
            isempty(stack) && return r
            push!(stack[end][2], r)
            continue
        end
        da = _deref_loc(ld, f + i)
        a = _export_leaf!(ld, ex, da)
        if a === nothing
            q = valPtr(da[2])                               # a compound not exported yet
        else
            push!(kids, a)
        end
    end
end

# ORIGINAL (L1f f3a): the reverse of `export_cells` for what the compiler hands back (its warnings): `t`
# laid on the cells as the cold import lays a term (`_compound_word!`), but a variable `ex` made is its
# own cell again (`makeRefG`); anything else as `_word_of!` writes it — any other variable (f3-2,
# audit D-0111, f3's Q3) its binding followed, unbound ONE FRESH CELL per variable for this write
# (a write-local map, `_write_var_word!`), where until f3-2 `_word_of!` bound a keyed one to a fresh
# cell (`_import_var!`) that a later write of it shared.
"The word of the value `t` on the cells, `ex`'s variables back to their cells (L1f f3a)."
function import_cells!(ld::PL_local_data{T}, ex::cell_export{T}, t::T)::word where {T}
    if kind(t) === VAR
        p = get(ex.cells, var_key(t), 0)
        @assert p >= 0 "import_cells!: a variable on the local stack"   # a word may not name a slot (S13LV3)
        return p != 0 ? makeRefG(p) : _word_of!(ld, t)  # (a variable alone: a write of its own)
    end
    kind(t) === EXPR || return _word_of!(ld, t)
    todo = Tuple{T, Int}[]
    root = _import_layout!(ld, t, todo)
    vm = nothing                                        # (f3-2: this write's other variables, Q3)
    while !isempty(todo)
        u, p = pop!(todo)
        off = _import_offset(u)
        for i in 1:(nchildren(u) - off)
            c = child(u, i + off)
            kc = kind(c)
            ld.gstack[p + i] = if kc === EXPR
                _import_layout!(ld, c, todo)
            elseif kc === VAR
                q = get(ex.cells, var_key(c), 0)
                @assert q >= 0 "import_cells!: a variable on the local stack"
                if q != 0                               # a variable `ex` made: its own cell
                    makeRefG(q)
                else                                    # one fresh cell per variable per write
                    m = vm === nothing ? PutVarMap() : vm
                    vm = m
                    _write_var_word!(ld, m, var_key(c))
                end
            else
                _word_of!(ld, c)
            end
        end
    end
    return root
end

# PORT: pl-comp.c push_compiler_warnings
# DIVERGES: the list is built from the terms (see `c_warning`) and put into the term reference; the
# warnings are in the order raised already, where upstream walks a newest-first chain and conses
# each in front (the same list). Nothing can overflow, so it returns `true`; no
# `free_compiler_warnings` (Julia's GC).
"Turn the compiler's warnings into a Prolog list in `ci.warning_list`: `[Name(Arg, …), …]` (pl-comp.c)."
function push_compiler_warnings(ld::PL_local_data{T}, ci::compileInfo{T})::Bool where {T}
    l = ci.gd.atom_nil                                          # PL_put_nil(ci->warning_list)
    ws = ci.warnings
    if ws !== nothing
        for k in length(ws):-1:1
            cw = ws[k]
            w = mk_expr(T, T[mk_sym(T, cw.def.name); cw.argv])  # PL_cons_functor_v(tmp, f, cw->av)
            l = mk_expr(T, T[ci.gd.atom_dot, w, l])            # PL_cons_list(…)
        end
        free_compiler_warnings!(ci)                             # free_compiler_warnings(ci)
    end
    ex = ci.cell_export
    if ex === nothing
        setSlotValue!(ld, ci.warning_list + 1, l)
    else                                                        # (L1f f3a: the clause's own cells)
        ld.slots[ci.warning_list + 1] = import_cells!(ld, ex, l)
    end
    return true
end

# PORT: pl-comp.c get_variable_names
# DIVERGES: `compileClause` reads the global variable `$variable_names` (`gvar_value`, src/pl-gvar.jl;
# boot/init.pl:1949 sets it with `b_setval`) and resolves its value into `ci.variable_names` (`nothing`:
# `gvar_value` fails), a term without bindings as the clause is; a variable's record is found by its
# key, upstream's `isVarInfo(*v)`.
"Name the variable records that `\$variable_names` names (`[Name = Var, …]`); how many (pl-comp.c)."
function get_variable_names(ci::compileInfo{T})::Int where {T}
    found = 0

    p = ci.variable_names
    p === nothing && return found
    while _is_pair(ci.gd, p)                                    # isList(*p)
        b = child(p, 2)
        if _hasFunctor(b, mk_sym(T, :(=)), 2)                   # FUNCTOR_equals2
            n = child(b, 2)
            v = child(b, 3)
            if kind(n) === SYM && kind(v) === VAR               # isAtom(*n) && isVarInfo(*v)
                vd = get(ci.vardefs, var_key(v), nothing)
                if vd !== nothing
                    # vd->name = word2atom(*n): a blob counts as a named variable (`atom_is_named_var` reads its data, no `_`)
                    vd.name = is_blob(n) ? blob_type(n) : _sym_of_text(sym_text(n))
                    found += 1
                end
            end
        end
        p = child(p, 3)
    end

    return found
end

# PORT: pl-comp.c is_portable_smallint
# DIVERGES: takes the integer, not a cell — `isTaggedInt(w)` is then "within the tagged range" — and
# the local data explicitly, where upstream reaches `LD` for the flag.
"""
    is_portable_smallint(ld, i::Int64) -> Bool

Whether integer `i` may be an inline operand of a BODY instruction (pl-comp.c): it fits a tagged
word, and — under the `portable_vmi` flag, swipl's default — the int32 range too, so the code runs
on 32-bit VMs. Upstream uses it for `A_ADD_FC` (body arithmetic, c:3666) only. A HEAD integer is
chosen by STORAGE instead — tagged → `H_SMALLINT`, else `H_MPZ` (`_gnd_head_code`) — whatever the
flag: swipl 10.1.16's `vm_list` is identical under `portable_vmi` true and false, and puts
`2147483648` in an `h_smallint` (probed 2026-10-04).
"""
function is_portable_smallint(ld::PL_local_data, i::Int64)::Bool
    if PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT                # isTaggedInt(w)
        if truePrologFlag(ld, PLFLAG_PORTABLE_VMI)
            return typemin(Int32) <= i <= typemax(Int32)    # INT32_MIN <= i <= INT32_MAX
        end
        return true
    end
    return false
end

# PORT: pl-comp.c is_portable_constant
# DIVERGES: takes the term, not a word — an atom is `isAtom`, a tagged integer `isTaggedInt` — and rebuilds
# the word upstream holds, `consInt(i)`, to run its test: under `portable_vmi` the word must survive int32
# (`(word)(sword)(int32_t)(uint32_t)w == w`; 64-bit, so `SIZEOF_CODE == SIZEOF_WORD`). Since TAG1 (upstream
# bb4ccf71, `LMASK_BITS` 8) the word is `i << 8 | TAG_INTEGER`: it fits int32 for `-2^23 <= i < 2^23`, no longer
# the ±2^24 of 7 mask bits, and NOT `PLMINTAGGEDINT32 .. PLMAXTAGGEDINT32` (that range stays ±2^24, `term_hash/2`
# depends on it). A pointer integer (`isPtrInt`; upstream's `isTaggedInt` holds it too) sets the variant bit,
# inside the low 8 bits, so the test answers the same for it; the kernel has no term that is one. The flag is
# read from the caller's `ld` (a second thread has its own copy); no cell is held across the call, so a GC
# moves nothing here.
"""
    is_portable_constant(ld, w) -> Bool

Whether `w` stays the same as an inline code operand, and in 32-bit code under `portable_vmi`
(pl-comp.c): an atom, or a tagged integer whose word `consInt(i)` fits int32 under the flag
(`-2^23 <= i < 2^23` with 8 mask bits), any tagged one without it.
"""
function is_portable_constant(ld::PL_local_data, w)::Bool
    isAtom(w) && return true
    if isTaggedInt(w)
        if truePrologFlag(ld, PLFLAG_PORTABLE_VMI)
            cw = consInt(int64_value(w))                    # the word upstream holds
            c = UInt32(cw & 0xffffffff)                     # uint32_t c = (uint32_t)w
            i32 = reinterpret(Int32, c)                     # (int32_t)c
            return reinterpret(word, Int64(i32)) == cw      # (word)(sword)i32 == w
        end
        return true
    end
    return false
end

# PORT: pl-comp.c PC
"The position of the next instruction: the number of codes emitted (pl-comp.c `PC(ci)`)."
PC(ci::compileInfo)::Int = length(ci.codes)

# PORT: pl-comp.c initMerge
"No merge candidate (pl-comp.c)."
function initMerge!(ci::compileInfo)::Nothing
    ci.mstate_candidates = nothing
    return nothing
end

# PORT: pl-comp.c mergeInstructions
"Merge `c` with the candidate instruction if a merge says how; true when merged (pl-comp.c)."
function mergeInstructions!(ci::compileInfo, m::NTuple{6, vmi_merge}, c::code)::Bool
    for mm in m
        if mm.code == c
            if mm.how == VMI_REPLACE
                resize!(ci.codes, ci.mstate_merge_pos)          # seekBuffer(&ci->codes, merge_pos)
                ci.mstate_candidates = nothing
                Output_n!(ci, mm.merge_op, (mm.merge_av,), mm.merge_ac)
                return true
            elseif mm.how == VMI_STEP_ARGUMENT
                ci.codes[ci.mstate_merge_pos + 2] += 1         # OpCode(ci, merge_pos+1)++
                return true
            end
            break
        end
    end
    return false
end

# PORT: pl-comp.c Output_0
"Emit instruction `c`, merging it with the previous one where a merge applies (pl-comp.c)."
function Output_0!(ci::compileInfo, c::code)::Nothing
    m = ci.mstate_candidates
    if m !== nothing
        if mergeInstructions!(ci, m, c)
            return nothing
        end
        ci.mstate_candidates = nothing
    end
    m2 = initVMIMerge(c)                                       # merge_def[c]
    if m2 !== nothing
        ci.mstate_candidates = m2
        ci.mstate_merge_pos = PC(ci)
    end
    push!(ci.codes, c)                                         # encode(c)
    return nothing
end

# PORT: pl-comp.c Output_a
"Emit an operand word (pl-comp.c)."
function Output_a!(ci::compileInfo, c::code)::Nothing
    push!(ci.codes, c)
    return nothing
end

# PORT: pl-comp.c Output_1
"Emit instruction `c` with one operand (pl-comp.c)."
function Output_1!(ci::compileInfo, c::code, a::code)::Nothing
    Output_0!(ci, c)
    Output_a!(ci, a)
    return nothing
end

# PORT: pl-comp.c Output_2
"Emit instruction `c` with two operands (pl-comp.c)."
function Output_2!(ci::compileInfo, c::code, a0::code, a1::code)::Nothing
    Output_1!(ci, c, a0)
    Output_a!(ci, a1)
    return nothing
end

# PORT: pl-comp.c Output_3
"Emit instruction `c` with three operands (pl-comp.c)."
function Output_3!(ci::compileInfo, c::code, a0::code, a1::code, a2::code)::Nothing
    Output_2!(ci, c, a0, a1)
    Output_a!(ci, a2)
    return nothing
end

# PORT: pl-comp.c Output_an
# DIVERGES: `p` is a tuple of operand words where upstream passes a pointer to them.
"Emit the first `n` operand words of `p` (pl-comp.c)."
function Output_an!(ci::compileInfo, p::NTuple{N, code}, n::Int)::Nothing where {N}
    0 <= n <= N || throw(ArgumentError("Output_an: $n operands of $N"))
    for i in 1:n
        push!(ci.codes, p[i])
    end
    return nothing
end

# PORT: pl-comp.c Output_n
# DIVERGES: `p` is a tuple of operand words where upstream passes a pointer to them.
"Emit instruction `c` with the first `n` operand words of `p` (pl-comp.c)."
function Output_n!(ci::compileInfo, c::code, p::NTuple{N, code}, n::Int)::Nothing where {N}
    Output_0!(ci, c)
    Output_an!(ci, p, n)
    return nothing
end

"""
    NotPortedError{T}(culprit, what, step)

Raised where the clause compiler meets a construct whose compilation is not in the port — `what`,
named by the step `step` that owns it — instead of compiling it as something else:
upstream compiles each of them differently, so falling through would be wrong code.
"""
struct NotPortedError{T} <: Exception
    culprit::T
    what::String
    step::String
end

# PORT: pl-comp.c isFirstVarSet
"Mark variable slot `n` used; true when this is its first use (pl-comp.c)."
function isFirstVarSet!(vt::BitVector, n::Int)::Bool
    if vt[n + 1]
        return false
    end
    vt[n + 1] = true
    return true
end

# PORT: pl-comp.c isFirstVar
"True when variable slot `n` is not used yet (pl-comp.c)."
isFirstVar(vt::BitVector, n::Int)::Bool = !vt[n + 1]

# PORT: pl-comp.c isIndexedVarTerm
"The frame offset of the analysed variable `t`, or -1 for a void (pl-comp.c)."
function isIndexedVarTerm(ci::compileInfo, t)::Int
    vd = get(ci.vardefs, var_key(t), nothing)
    if vd === nothing
        return -1
    end
    return vd.offset
end

# PORT: pl-comp.c isFirstVarP
# DIVERGES: returns the slot, or -1 where upstream fails, instead of a flag and an out-parameter.
"""
The slot of `t` when it is a clause variable (not an argument) at its FIRST occurrence, else -1
(pl-comp.c).
"""
function isFirstVarP(ci::compileInfo, t)::Int
    kind(t) === VAR || return -1
    idx = isIndexedVarTerm(ci, t)
    if idx >= 0 && idx >= ci.arity && isFirstVar(ci.used_var, idx)
        return idx
    end
    return -1
end

# ── analysing variables (pl-comp.c) ─────────────────────────────────────────────────────────────
"An argument of a compound: its children from `off` on (2 below a symbol head, 1 otherwise)."
_comp_arg(t, off::Int, i::Int) = child(t, off + i)

"""
`(offset of argument 0, arity)` of a compound as the compiler sees it: below a symbol head, the
children after it; below any other head (a variable, a grounded value or a compound) or none, every
child — the functor `\$expr/n` (Q2, src/pl-ressymbol.jl).
"""
_comp_shape(t)::Tuple{Int, Int} =
    if nchildren(t) >= 1 && kind(child(t, 1)) === SYM
        (2, nchildren(t) - 1)
    else
        (1, nchildren(t))
    end

# PORT: pl-comp.c MAX_VARIABLES
"Most variables a clause may have: stay safely under signed int (pl-comp.c)."
const MAX_VARIABLES = 1_000_000_000

# PORT: pl-comp.c AV_ARG_LOOP
"`av_frame` kind: general N-arg descent (pl-comp.c `av_kind`)."
const AV_ARG_LOOP = 0
# PORT: pl-comp.c AV_SUBCLAUSE_LOOP
"`av_frame` kind: the arguments of a sub-goal of a goal clause — `islocal`, not a control functor (pl-comp.c `av_kind`)."
const AV_SUBCLAUSE_LOOP = 1
# PORT: pl-comp.c AV_SEMI_AFTER_LEFT
"`av_frame` kind: `(A;B)` after A — save and reset A's variables, then B (pl-comp.c `av_kind`)."
const AV_SEMI_AFTER_LEFT = 2
# PORT: pl-comp.c AV_SEMI_AFTER_RIGHT
"`av_frame` kind: `(A;B)` after B — each variable of the branches counts as in ONE (pl-comp.c)."
const AV_SEMI_AFTER_RIGHT = 3
# PORT: pl-comp.c AV_NOT_AFTER
"`av_frame` kind: `(\\+ A)` after A (pl-comp.c `av_kind`)."
const AV_NOT_AFTER = 4

# PORT: pl-comp.c av_frame
# DIVERGES: `base`/`off`/`next` stand for `head_next`, a pointer into the arguments; `obv` is
# whether a branch buffer existed when the frame was pushed (upstream keeps the pointer); no
# `depth_before_entry` (no cycle check here, see `analyseVariables2!`).
"A compound whose arguments the analysis is walking (pl-comp.c `av_frame`)."
struct av_frame{T}
    kind::Int               # AV_ARG_LOOP, AV_SUBCLAUSE_LOOP, AV_SEMI_AFTER_LEFT, …RIGHT, AV_NOT_AFTER
    base::T                 # the compound (the enclosing term `f` for SEMI/NOT)
    off::Int                # child index of its argument 0 (see `_comp_shape`)
    next::Int               # next argument (0-based)
    argn_next::Int          # argn to pass for the next iteration
    remaining::Int          # args still to process (incl. current)
    control::Bool           # control flag to pass down
    obv::Bool               # a previous ci->branch_vars existed (SEMI/NOT)
    start_vars::Int         # entries when frame was pushed (SEMI/NOT)
    at_branch_vars::Int     # entries after left branch (SEMI only)
end

# PORT: pl-comp.c AVARS_MAX
"The variable analysis' answer past `MAX_VARIABLES`: `compileClause` raises `representation_error(max_frame_size)` (pl-comp.c)."
const AVARS_MAX = -12

# PORT: pl-comp.c in_branch
# DIVERGES: the entries `from+1:to` of the branch buffer (0-based bounds, as the frame keeps them);
# a variable is its record (upstream compares `vdef->address`).
"Whether the variable of record `v` is among the branch variables `from+1:to` of `bvs` (pl-comp.c)."
function in_branch(bvs::Vector{branch_var}, from::Int, to::Int, v::VarDef)::Bool
    for i in (from + 1):to
        if bvs[i].vdef === v
            return true
        end
    end

    return false
end

# PORT: pl-comp.c an_node_ptr
"The record of branch node `n` (0-based; node 0 is the clause) (pl-comp.c; 10.1.21)."
an_node_ptr(ci::compileInfo, n::Int)::an_node = ci.an_nodes[n + 1]

# PORT: pl-comp.c an_disj_ptr
"The record of disjunction `d` (0-based) (pl-comp.c; 10.1.21)."
an_disj_ptr(ci::compileInfo{T}, d::Int) where {T} = ci.an_disjs[d + 1]::an_disj{T}

# PORT: pl-comp.c an_new_node
"Add a branch node, alternative of disjunction `disj` in node `parent`, and make it the current one (pl-comp.c; 10.1.21)."
function an_new_node!(ci::compileInfo, parent::Int, disj::Int)::Nothing
    push!(ci.an_nodes, an_node(parent, disj))
    ci.an_cur = length(ci.an_nodes) - 1
    return nothing
end

# PORT: pl-comp.c an_enter_disjunction
# (10.1.21: records the term `(A;B)` of the disjunction, upstream `(Word)f`)
"Enter the first alternative of a disjunction in the current node (pl-comp.c; 10.1.21)."
function an_enter_disjunction!(ci::compileInfo{T}, term::T)::Nothing where {T}
    push!(ci.an_disjs, an_disj{T}(ci.an_cur, term))
    di = length(ci.an_disjs) - 1
    an_new_node!(ci, ci.an_cur, di)
    an_disj_ptr(ci, di).first = ci.an_cur
    return nothing
end

# PORT: pl-comp.c an_next_alternative
"Leave the current alternative and enter the next one (pl-comp.c; 10.1.21)."
function an_next_alternative!(ci::compileInfo)::Nothing
    n = an_node_ptr(ci, ci.an_cur)
    disj = n.disj
    an_new_node!(ci, n.parent, disj)
    an_disj_ptr(ci, disj).second = ci.an_cur                    # 10.1.21
    return nothing
end

# PORT: pl-comp.c an_leave_disjunction
"Leave the current (last) alternative (pl-comp.c; 10.1.21)."
function an_leave_disjunction!(ci::compileInfo)::Nothing
    ci.an_cur = an_node_ptr(ci, ci.an_cur).parent
    return nothing
end

# PORT: pl-comp.c an_record
# DIVERGES: no MEMORY_OVERFLOW result (a Vector grows).
"Record that `vd` appears in the current node. Occurrences in the clause node are not needed; recording a variable twice for a node is harmless (pl-comp.c; 10.1.21)."
function an_record!(ci::compileInfo, vd::VarDef)::Nothing
    if vd.an_last != ci.an_cur
        vd.an_last = ci.an_cur
        if ci.an_cur > 0
            push!(ci.an_occs, an_occ(ci.an_cur, vd))
        end
    end
    return nothing
end

# PORT: pl-comp.c an_var_occurs
"A variable occurs in the current node: it cannot share its slot if it was met in another one (pl-comp.c; 10.1.21)."
function an_var_occurs!(ci::compileInfo, vd::VarDef)::Nothing
    if vd.an_node != ci.an_cur
        vd.flags |= VD_NOSHARE
    end
    an_record!(ci, vd)                                          # 10.1.21
    return nothing
end

# PORT: pl-comp.c is_branch_local
"Whether the variable of record `vd` is local to one alternative of a disjunction (pl-comp.c; 10.1.21)."
is_branch_local(vd::VarDef)::Bool = vd.an_node > 0 && (vd.flags & VD_NOSHARE) == 0

# PORT: pl-comp.c assign_shared_slots
# DIVERGES: the branch-local variables are passed as a Vector of their records `vds`, in slot order (upstream walks
# `LD->comp.vardefs[n]` for n from the arity: `analyse_variables!` collects them while it walks the slots, voids excluded as `vd->address`).
"""
Assign the slots from `base` to the branch-local variables `vds` (in slot order); returns the number of slots used
(pl-comp.c; 10.1.21). Node and disjunction records were created in depth-first order: a node has a lower index than the nodes and
disjunctions inside it and the alternatives of a disjunction are created in order.
"""
function assign_shared_slots!(ci::compileInfo, vds::Vector{VarDef}, base::Int)::Int
    nodes = ci.an_nodes
    disjs = ci.an_disjs
    nn = length(nodes)
    for vd in vds                                               # count branch-local vars
        nodes[vd.an_node + 1].own += 1
    end
    for i in (nn - 1):-1:0                                      # sizes, bottom-up
        n = nodes[i + 1]
        n.size = n.own + n.acc
        if i > 0
            d = disjs[n.disj + 1]
            if n.size > d.size
                d.size = n.size
            end
            if d.first == i                                     # all alternatives are done
                nodes[d.parent + 1].acc += d.size
            end
        end
    end
    nodes[1].own_next = base                                    # start slots, top-down; the clause has no own variables
    nodes[1].disj_next = base
    for i in 1:(nn - 1)
        n = nodes[i + 1]
        d = disjs[n.disj + 1]
        if !d.placed
            p = nodes[d.parent + 1]
            d.start = p.disj_next
            d.placed = true
            p.disj_next += d.size
        end
        n.own_next = d.start
        n.disj_next = d.start + n.own
    end
    for vd in vds
        n = nodes[vd.an_node + 1]
        vd.offset = n.own_next
        n.own_next += 1
    end
    return nodes[1].size
end

# PORT: pl-comp.c analyseVariables2
# DIVERGES: under `islocal` (a goal clause, V9e-2) the goal is `localGoal`'s: its control skeleton
# and its sub-goals read off the cells first, each compound or string argument a placeholder the
# analysis counts and never enters (f3b-3), where upstream dereferences each cell as it walks; the
# CYCLE_CHECK_AT test is `localGoal`'s for a goal clause and the callers' (`is_acyclic_cells`) for
# any other, so no depth is kept here — a kernel term is a tree — while the interrupt test is upstream's (below). A compound whose head is
# not a symbol has every child as an argument (see `compileArgument!`). Past MAX_VARIABLES it
# returns `AVARS_MAX` without unwinding the stack and the branch buffer (`error_unwind`): nothing
# outside `ci` has changed, and `ci` is dropped with the error. The control functors are the global
# data's (`gd`), where upstream reads `CONTROL_F` from GD's functor table (`valueFunctor`).
# DIVERGES: (pl-comp.c getVarDef) upstream's `getVarDef(i)` returns the `i`-th record of `LD->comp.vardefs`, growing the
# array (32, then doubling) and making a zeroed `vardef` with `functor = FUNCTOR_dvard1` on first use; here the get-or-create
# is inline below, `get(ci.vardefs, var_key(head), nothing)` then `VarDef(index, ...)` stored under the variable's key:
# the records are a Dict by variable, not an array by slot, so no growth and no `functor` field (the variable's cell is
# not overwritten with a reference to the record).
"""
Walk `head` giving each variable a slot — a variable standing as head argument `i` gets slot `i`,
any other the next slot above the arity — and counting its occurrences (pl-comp.c). With `control`
(a clause body), the arguments of a control functor (`gd.functors_control`) are control too, and a
variable met in the branches of a `;` counts as often as in the branch that has it more often — a
variable introduced in a branch and used once there is a void — while one introduced in the goal
of a `\\+` is not a branch variable of an enclosing `;`. Returns the number of slots above the
arity.
"""
function analyseVariables2!(
    gd::PL_global_data, ci::compileInfo, head, nvars::Int, argn::Int, control::Bool
)::Int
    cf = gd.functors_control                                   # valueFunctor(f)'s CONTROL_F
    T = term_type(head)
    stack = av_frame{T}[]
    @label next_head
    if kind(head) === VAR
        vd = get(ci.vardefs, var_key(head), nothing)
        if vd === nothing
            if argn >= 0 && argn < ci.arity
                index = argn
            else
                nvars >= MAX_VARIABLES && return AVARS_MAX
                index = ci.arity + nvars
                nvars += 1
            end
            vd = getVarDef(index)
            vd.an_node = ci.an_cur                              # (an_last = -1: getVarDef)
            ci.vardefs[var_key(head)] = vd
            an_record!(ci, vd)                                  # (10.1.21; no MEMORY_OVERFLOW path)
            if ci.branch_vars !== nothing
                pushBranchVar!(ci, vd)
            end
            control && (ci.head_unify = false)                 # variable goal: call/1
        else
            an_var_occurs!(ci, vd)                              # (10.1.21)
            control && (ci.head_unify = false)                 # variable goal: call/1
            vd.times += 1
            if vd.times == 1 && ci.branch_vars !== nothing      # vd->times++ == 0
                pushBranchVar!(ci, vd)
            else
                if (ci.styleCheck & VARBRANCH_CHECK) != 0
                    if (vd.flags & VD_MAYBE_UNBALANCED) != 0 &&
                        (vd.flags & VD_UNBALANCED) == 0
                        vd.flags |= VD_UNBALANCED
                        compiler_warning(ci, :unbalanced_var, T[head])  # vd->address
                    end
                end
                if (ci.styleCheck & SEMSINGLETON_CHECK) != 0
                    if (vd.flags & VD_MAYBE_SINGLETON) != 0
                        @assert vd.times > 1
                        vd.flags &= ~VD_MAYBE_SINGLETON     # Not a singleton
                        ci.singletons -= 1
                    end
                end
            end
        end
        @goto resume
    end
    if kind(head) === EXPR
        # GC-POINT pl-comp.c:971-974 (the signal test that lets i_metacall_common and assert_term
        # serve a pending SIG_GC; the cycle test before it, :966-970, is the callers', see above)
        #   if ( (++ci->progress%32768) == 0 && is_signalled() && !LD->critical )      (is_signalled_unblocked)
        #   { nvars = CHECK_INTERRUPT;
        #     goto error_unwind;
        #   }
        # DIVERGES: `ci.ld` is `nothing` in a compileInfo a test builds, which never interrupts; `error_unwind` drops nothing here
        # (`ci` is dropped by the caller, which compiles again).
        ci.progress += 1
        if ci.progress % 32768 == 0 && (sl = ci.ld) !== nothing &&
            is_signalled_unblocked(sl)
            return Int(CHECK_INTERRUPT)                         # nvars = CHECK_INTERRUPT
        end
        if ci.islocal
            if ci.subclausearg                                  # a compound argument: an argvar
                ci.argvars += 1
                @goto resume                                    # term done, no args processed
            elseif !_is_control(head, cf)
                soff, sar = _comp_shape(head)
                sar == 0 && @goto resume
                ci.subclausearg = true
                push!(
                    stack,
                    av_frame{T}(
                        AV_SUBCLAUSE_LOOP, head, soff, 0, ci.arity, sar, false, false, 0, 0
                    )
                )
                @goto resume
            end                                 # ci->local && control functor: the normal case
        end
        if control && !ci.islocal
            # Check for singletons in branches (A;B). These are variables introduced in a
            # branch, used only once in the branch and not used in code after the branches
            # re-unite.
            if _has_functor(head, cf.semicolon, 2) || _has_functor(head, cf.bar, 2)   # (10.1.21: `|` too)
                ci.head_unify = false
                an_enter_disjunction!(ci, head)                 # (10.1.21: the term; no MEMORY_OVERFLOW path)
                obv = ci.branch_vars !== nothing
                bvs = ci.branch_vars
                if bvs === nothing
                    ci.branch_vars = branch_var[]               # initBuffer(&ci->branch_varbuf)
                    start_vars = 0
                else
                    start_vars = length(bvs)
                end
                push!(
                    stack,
                    av_frame{T}(
                        AV_SEMI_AFTER_LEFT, head, 2, 0, argn, 0, control, obv, start_vars, 0
                    )
                )
                head = child(head, 2)                           # &f->arguments[0]
                @goto next_head
            end
            # check \+ Goal for singletons on Goal. These are variables introduced inside the
            # goal and only used once.
            if _has_functor(head, cf.not_provable, 1)
                ci.head_unify = false
                obv = ci.branch_vars !== nothing
                bvs = ci.branch_vars
                if bvs === nothing
                    ci.branch_vars = branch_var[]
                    start_vars = 0
                else
                    start_vars = length(bvs)
                end
                push!(
                    stack,
                    av_frame{T}(
                        AV_NOT_AFTER, head, 2, 0, argn, 0, control, obv, start_vars, 0
                    )
                )
                head = child(head, 2)                           # &f->arguments[0]
                @goto next_head
            end
        end
        # Find leading unifications against head arguments. DIVERGES: every =/2 at a control
        # position is counted (`av_unify`), so that `annotate_unify!` can record which one it moved.
        if control
            is_eq = _has_functor(head, gd.subclause_names.atom_equals, 2)
            is_eq && (ci.av_unify += 1)
            if ci.head_unify
                if is_eq
                    annotate_unification!(ci, head)
                elseif !_has_functor(head, cf.comma, 2)
                    ci.head_unify = false
                end
            end
        end
        # The default term processing case
        off, ar = _comp_shape(head)
        if ar > 0
            new_control = control && _is_control(head, cf)
            next_argn = argn < 0 ? 0 : ci.arity
            push!(
                stack,
                av_frame{T}(
                    AV_ARG_LOOP, head, off, 0, next_argn, ar, new_control, false, 0, 0
                )
            )
            @goto resume
        end
    end                                                         # arity 0: term done
    # e.g. atomic goals; a VARIABLE goal never gets here (`@goto resume` above) and ends the run
    # of moved unifications in its own branches (upstream defect, fixed in 699e53c)
    if control && !(kind(head) === SYM && sym_key(head) == gd.subclause_names.atom_true)
        ci.head_unify = false
    end
    if ci.subclausearg && isString(head)        # (an attvar: `localGoal`'s compound placeholder, above)
        ci.argvars += 1
    end
    @label resume
    if isempty(stack)
        return nvars
    end
    top = stack[end]
    if top.kind == AV_ARG_LOOP || top.kind == AV_SUBCLAUSE_LOOP
        if top.remaining > 0
            head = _comp_arg(top.base, top.off, top.next)
            argn = top.argn_next
            control = top.control
            stack[end] = av_frame{T}(
                top.kind, top.base, top.off, top.next + 1, top.argn_next + 1,
                top.remaining - 1, top.control, false, 0, 0
            )
            @goto next_head
        end
        top.kind == AV_SUBCLAUSE_LOOP && (ci.subclausearg = false)
        pop!(stack)
        @goto resume
    elseif top.kind == AV_SEMI_AFTER_LEFT
        bvs = ci.branch_vars::Vector{branch_var}
        at_branch_vars = length(bvs)
        for i in (top.start_vars + 1):at_branch_vars            # reset the left branch's vars
            bv = bvs[i]
            bv.saved_times = bv.vdef.times
            bv.saved_flags = bv.vdef.flags
            bv.vdef.times = 0
            bv.vdef.flags = UInt32(0)
        end
        stack[end] = av_frame{T}(
            AV_SEMI_AFTER_RIGHT, top.base, top.off, 0, top.argn_next, 0, top.control,
            top.obv, top.start_vars, at_branch_vars
        )
        an_next_alternative!(ci)                                # (10.1.21)
        head = child(top.base, 3)                               # &f->arguments[1]
        argn = top.argn_next
        control = top.control
        @goto next_head
    elseif top.kind == AV_SEMI_AFTER_RIGHT
        bvs = ci.branch_vars::Vector{branch_var}
        at_end_vars = length(bvs)
        for i in (top.start_vars + 1):at_end_vars
            bv = bvs[i]
            vd = bv.vdef
            if (ci.styleCheck & VARBRANCH_CHECK) != 0
                if bv.saved_times > 0 && vd.times == 0
                    vd.flags |= VD_MAYBE_UNBALANCED             # in left, not in right
                end
                if vd.times > 0 && !in_branch(bvs, top.start_vars, top.at_branch_vars, vd)
                    vd.flags |= VD_MAYBE_UNBALANCED             # in right, not in left
                end
            end
            if (ci.styleCheck & SEMSINGLETON_CHECK) != 0
                if bv.saved_times == 1 || vd.times == 1
                    if (vd.flags & VD_MAYBE_SINGLETON) == 0
                        vd.flags |= VD_MAYBE_SINGLETON          # Possible singleton
                        ci.singletons += 1
                    end
                end
            end
            if vd.times < bv.saved_times
                vd.times = bv.saved_times
            end
            vd.flags |= bv.saved_flags                          # TBD: Dubious
            bv.saved_times = 0
            bv.saved_flags = UInt32(0)
        end
        if !top.obv
            ci.branch_vars = nothing                            # discardBuffer(ci->branch_vars)
        end
        an_leave_disjunction!(ci)                               # (10.1.21)
        pop!(stack)
        @goto resume
    end
    # AV_NOT_AFTER
    nbvs = ci.branch_vars::Vector{branch_var}
    for i in (top.start_vars + 1):length(nbvs)                  # at_end_vars > top->start_vars
        vd = nbvs[i].vdef
        if vd.times == 1
            vd.flags |= VD_SINGLETON
            ci.singletons += 1
        end
    end
    if !top.obv
        ci.branch_vars = nothing
    else
        resize!(ci.branch_vars::Vector{branch_var}, top.start_vars)   # seekBuffer(start_vars)
    end
    pop!(stack)
    @goto resume
end

# PORT: pl-comp.c is_argument_var
"The `VarDef` of `p` if it is an argument variable — first met as a plain head argument — else `nothing` (pl-comp.c)."
function is_argument_var(ci::compileInfo{T}, p::T)::Union{Nothing, VarDef} where {T}
    kind(p) === VAR || return nothing                          # isVarInfo(*p)
    vd = get(ci.vardefs, var_key(p), nothing)
    (vd === nothing || vd.index >= ci.arity) && return nothing # index < ci->arity
    return vd
end

# PORT: pl-comp.c annotate_unify as annotate_unify!
# DIVERGES: the goal moved is recorded by its ORDINAL among the =/2 goals at control positions
# (`arg_pos`, from `ci.av_unify`), where upstream records the address of the other side
# (`arg_value`), which `isUnifiedArg` compares: the kernel's terms are values, and a term type may
# share structure (alt_interned), so two goals `X = a` could be one term (user, 2026-10-06). The
# term itself goes to `ci.arg_value`, by the argument's slot.
"""
`p1 = p2` (or the goal reversed, see `annotate_unification!`) leads the body: if `p1` is an argument
variable with no moved unification yet and `p2` is not a variable, move it into the head (pl-comp.c).
An attributed variable met here for the first time is none: its cell is neither `isVar` nor `isVarInfo`.
"""
function annotate_unify!(ci::compileInfo{T}, p1::T, p2::T)::Bool where {T}
    vd = is_argument_var(ci, p1)
    vd === nothing && return false
    if (vd.flags & VD_ARGUMENT) == 0 &&                        # !isVarInfo(*p2) && !isVar(*p2)
        (kind(p2) !== VAR || (_is_attvar(ci, p2) && !haskey(ci.vardefs, var_key(p2))))
        vd.flags |= VD_ARGUMENT
        vd.arg_pos = ci.av_unify
        ci.arg_value[vd.index] = p2                            # vd->arg_value = p2
        return true
    end
    return false
end

# PORT: pl-comp.c annotate_unification as annotate_unification!
"The leading goal `f`, a `=/2`: move it into the head, its sides tried both ways (pl-comp.c)."
annotate_unification!(ci::compileInfo{T}, f::T) where {T} =
    annotate_unify!(ci, child(f, 2), child(f, 3)) ||
    annotate_unify!(ci, child(f, 3), child(f, 2))

# PORT: pl-comp.c argUnifiedTo
"Whether argument variable `vd` had a unification moved into the head (pl-comp.c)."
argUnifiedTo(vd::VarDef)::Bool = (vd.flags & VD_ARGUMENT) != 0  # !!v->arg_value: always set

# PORT: pl-comp.c argMoveUnify as argMoveUnify!
"The term moved into argument variable `vd`'s place, the first time it is asked; else `nothing` (pl-comp.c)."
function argMoveUnify!(ci::compileInfo{T}, vd::VarDef)::Union{Nothing, T} where {T}
    if (vd.flags & VD_ARGUMENT) != 0 && (vd.flags & VD_ARGUMENT_DONE) == 0
        vd.flags |= VD_ARGUMENT_DONE
        return ci.arg_value[vd.index]
    end
    return nothing
end

# PORT: pl-comp.c an_slot_sets
# DIVERGES (SYNC 10.1.21): no MEMORY_OVERFLOW (Vectors grow; the `tmp_malloc`ed `start`/`cstart`/`own`/`children` are Vectors, `gather` is a
# Vector reused with `empty!`); upstream's qsort of `an_index` (`an_ref`: term pointer, first, second) is an `IdDict` keyed by the compound: `===` on
# compounds is O(1) (term_interface.jl header), so the lookup stands in for upstream's bsearch on a sorted pointer array. A hash-consed twin of a
# disjunction (the same term object met twice) overwrites the entry: its two copies have the same variables, hence the same slot sets (upstream's
# bsearch also finds an arbitrary one of equal terms). Arrays are 1-based here, upstream's node numbers and the slots 0-based: `start[n]` is `start[n+1]`.
# So the two qsort orders have no code of their own: `compare_slots` is `sort!`'s of integers, `compare_an_refs` orders the array the `IdDict` replaces.
"""
Compute the sorted set of slots used by each alternative node from the recorded occurrences (pl-comp.c; 10.1.21). This must run after the
slots are assigned. Nodes are created depth-first, so a nested alternative has a higher index than the node holding it and the sets are computed
bottom-up from the sets of the nested alternatives.
"""
function an_slot_sets!(ci::compileInfo{T})::Nothing where {T}
    nodes = ci.an_nodes
    disjs = ci.an_disjs
    nn = length(nodes)
    nd = length(disjs)
    occs = ci.an_occs
    no = length(occs)
    nn <= 1 && return nothing
    start = zeros(Int, nn + 1)                                  # [nn+1] occurrences per node
    cstart = zeros(Int, nn + 1)                                 # [nn+1] children per node
    own = zeros(Int, no + 1)                                    # [no] slots, grouped by node
    children = zeros(Int, nn)                                   # [nn] children, grouped by node
    gather = Int[]
    islocal = ci.islocal
    for o in occs                                               # bucket the occurrences
        if !(o.vd.times == 1 && !islocal)                       # vd->address: not a void variable
            start[o.node + 2] += 1
        end
    end
    for i in 1:(nn - 1)
        cstart[disjs[nodes[i + 1].disj + 1].parent + 2] += 1
    end
    for i in 0:(nn - 1)
        start[i + 2] += start[i + 1]
        cstart[i + 2] += cstart[i + 1]
    end
    for o in occs                                               # uses start[n] as fill pointer
        if !(o.vd.times == 1 && !islocal)
            start[o.node + 1] += 1
            own[start[o.node + 1]] = o.vd.offset                # own[start[node]++] (1-based store)
        end
    end
    for i in 1:(nn - 1)
        p = disjs[nodes[i + 1].disj + 1].parent
        cstart[p + 1] += 1
        children[cstart[p + 1]] = i
    end
    for i in nn:-1:1                                            # restore the start positions
        start[i + 1] = start[i]
        cstart[i + 1] = cstart[i]
    end
    start[1] = 0
    cstart[1] = 0

    for i in (nn - 1):-1:1
        n = nodes[i + 1]
        empty!(gather)
        append!(gather, view(own, (start[i + 1] + 1):start[i + 2]))
        for c in cstart[i + 1]:(cstart[i + 2] - 1)
            cn = nodes[children[c + 1] + 1]
            append!(gather, view(ci.an_slots, (cn.slots + 1):(cn.slots + cn.nslots)))
        end
        if length(gather) > 1
            sort!(gather)
            unique!(gather)
        end
        n.slots = length(ci.an_slots)
        n.nslots = length(gather)
        append!(ci.an_slots, gather)
    end

    for i in 0:(nd - 1)
        d = disjs[i + 1]
        ci.an_index[d.term] = (d.first, d.second)
    end
    ci.an_valid = true
    return nothing
end

# PORT: pl-comp.c an_find_slot_sets
# DIVERGES (SYNC 10.1.21): returns the two sets (`nothing` where upstream returns false) instead of filling out-parameters.
"""
The slot sets of the alternatives of the disjunction `term`, or `nothing` if the analysis did not see the disjunction (pl-comp.c;
10.1.21).
"""
function an_find_slot_sets(
    ci::compileInfo{T}, term::T
)::Union{Nothing, Tuple{slot_set, slot_set}} where {T}
    if ci.an_valid
        r = get(ci.an_index, term, nothing)
        if r !== nothing && r[2] > 0
            na = an_node_ptr(ci, r[1])
            nb = an_node_ptr(ci, r[2])
            return (
                slot_set(ci.an_slots, na.slots, na.nslots),
                slot_set(ci.an_slots, nb.slots, nb.nslots)
            )
        end
    end
    return nothing
end

# PORT: pl-comp.c analyse_variables
# DIVERGES: `head` is `nothing` for a goal clause (upstream's NULL head; V9e-2), whose pseudo variables
# `argvars` counts — slot 0 is the goal, the compound and string arguments of its sub-goals follow,
# then its Prolog variables, none a void (every one is shared with the goal and so initialised).
# The variable table is made here, where upstream makes it in compileClause (pl-comp.c:2075-2079); under `islocal`
# upstream has none (NULL) and each use of it stands behind `!ci->islocal`: here it is empty. A warning's variable
# (`vd->address`) is rebuilt from the slot's key. Returns the frame size `nv`, which `compileClause` records as the
# clause's `variables` and `prolog_vars` (upstream sets them here, through `ci->clause`); past
# MAX_VARIABLES it returns `AVARS_MAX`, as upstream. The global data `gd` is passed in
# for the body's control functors (see `analyseVariables2!`).
# DIVERGES (SYNC 10.1.21): upstream splits the function in `analyse_variables` (the branch tree `an_nodes`/`an_disjs`, both
# `tmp_buffer`s discarded at `out:`) and `analyse_variables2` (the slot loop); here one function, the tree Vectors of `ci` are replaced at the
# start and left to the garbage collector (no MEMORY_OVERFLOW). 10.1.21: upstream's `discard_branch_info` (`resetBuffer` of the
# four buffers, `tmp_free(an_index)`, at `exit_fail`, at the finish of `compileClause`, and on the failure paths of `analyse_variables`) is NOT
# ported: the Vectors of `ci` die with the compilation (Julia GC); `an_slot_sets!` runs after the slots are assigned, and `an_occs` is dropped on
# success as upstream's `resetBuffer(&ci->an_occs)`. A clause with a disjunction (`share`: not `islocal`, more than node 0) gives
# its non-branch-local body variables consecutive slots from the arity and its branch-local ones those of `assign_shared_slots!` above
# them, sets `CL_SHARED_SLOTS` in `ci.flags` and `ci.shared_base`; the frame size is then `base` plus the shared slots (the returned `nv`).
"""
Analyse the variables of `head` and `body` (`nothing` for a fact) of a clause of the database
whose global data is `gd`: a variable that occurs once —
counting the branches of a `;` as one — becomes a void (no slot); the others get their frame offset,
walking the slots in order and COMPACTING past every void above the arity — an argument keeps its
slot whatever it holds (pl-comp.c). Returns the frame size, `Int(CHECK_INTERRUPT)` when the
analysis' signal test stopped it (G1-C), or `AVARS_MAX` past `MAX_VARIABLES`.
"""
function analyse_variables!(
    gd::PL_global_data{T}, ci::compileInfo{T}, head::Union{Nothing, T},
    body::Union{Nothing, T}
)::Int where {T}
    arity = ci.arity
    body_voids = 0
    nshared = 0                                                # # branch-local variables
    next_slot = arity                                          # next non-shared body slot
    shared_vds = VarDef[]                                      # the branch-local variables, in slot order
    ci.branch_vars = nothing
    ci.singletons = 0
    ci.an_nodes = an_node[]                                    # initBuffer(&ci->an_nodes), (&ci->an_disjs)
    ci.an_disjs = an_disj{T}[]
    ci.an_occs = an_occ[]                                      # initBuffer(&ci->an_occs), (&ci->an_slots); an_index = NULL
    ci.an_slots = Int[]
    ci.an_index = IdDict{T, Tuple{Int, Int}}()
    ci.an_valid = false
    an_new_node!(ci, -1, -1)                                   # node 0: the clause
    nvars = head === nothing ? 0 : analyseVariables2!(gd, ci, head, 0, -1, false)
    nvars < 0 && return nvars                                  # (c:1333-1334; CHECK_INTERRUPT, AVARS_MAX)
    if body !== nothing
        nvars = analyseVariables2!(gd, ci, body, nvars, arity, true)
        nvars < 0 && return nvars                              # (c:1337-1338)
    end
    argvars = ci.argvars                                       # counted by the analysis
    if ci.warning_list != 0
        get_variable_names(ci)
    end
    # 10.1.21: a clause with a disjunction (more than the clause's own node) shares the slots of its branch-local variables
    share = !ci.islocal && length(ci.an_nodes) > 1
    # upstream walks LD->comp.vardefs[n] for n in slot order; here the records are keyed by
    # `var_key`, so index them by slot first (a slot without a variable is `!vd->address`)
    slot_key = zeros(UInt64, arity + nvars)
    slot_used = falses(arity + nvars)
    for (key, vd) in ci.vardefs
        slot_key[vd.index + 1] = key
        slot_used[vd.index + 1] = true
    end
    for n in 0:(arity + nvars - 1)
        slot_used[n + 1] || continue
        key = slot_key[n + 1]
        vd = ci.vardefs[key]
        name = vd.name
        if name !== nothing && (ci.styleCheck & SEMSINGLETON_CHECK) != 0
            named = atom_is_named_var(codeunits(String(name)))
            if (vd.flags & (VD_MAYBE_SINGLETON | VD_SINGLETON)) != 0 && named > 0
                type = if (vd.flags & VD_MAYBE_SINGLETON) != 0
                    :branch_singleton
                else
                    :negation_singleton
                end
                compiler_warning(ci, type, T[mk_var(T, key)])  # vd->address
            elseif vd.times > 1 && named < 0
                compiler_warning(ci, :multiton, T[mk_var(T, key)])
            end
        end
        if vd.times == 1 && !ci.islocal                        # ISVOID
            delete!(ci.vardefs, key)
            if n >= arity                                      # an argument keeps its slot
                body_voids += 1
            end
        elseif share && n >= arity
            if is_branch_local(vd)
                nshared += 1                                   # see assign_shared_slots!
                push!(shared_vds, vd)
            else
                vd.offset = next_slot
                next_slot += 1
            end
        else
            vd.offset = n + argvars - body_voids
        end
    end
    if share
        base = next_slot
        nv = base
        if nshared > 0
            nv += assign_shared_slots!(ci, shared_vds, base)
            ci.flags |= CL_SHARED_SLOTS                        # ci->clause->flags |= CL_SHARED_SLOTS
            ci.shared_base = base                              # ci->clause->shared_base = base
        end
    else
        nv = nvars + arity + argvars - body_voids
    end
    nv > MAX_VARIABLES && return AVARS_MAX
    an_slot_sets!(ci)                                          # rc = analyse_variables2(...); if rc == true && !an_slot_sets(ci) ...
    ci.an_occs = an_occ[]                                      # resetBuffer(&ci->an_occs) on success
    # DIVERGES (SYNC 10.1.21): upstream's compileClause allocates the clause's var table with `alloca` only when it is small
    # (`VARTABLE_ALLOCA_MAX` 256 bytes; the `mkCopiedVarTable` alloca macro is gone) and otherwise with `tmp_malloc` into `used_var_heap`
    # (NOMEM: `resetVars(); discardBuffer(&ci->codes); PL_error(ERR_NOMEM)`), freed with `tmp_free` at the finish and at `exit_fail`, so that
    # a thread with a small C stack survives a clause with many variables. The kernel's var table is a Julia BitVector owned by the garbage
    # collector: no C stack, no allocation failure, nothing to free; the three upstream sites (start, finish, `exit_fail`) have no counterpart.
    ci.used_var = falses(ci.islocal ? 0 : nv)                  # vartablesize; islocal: NULL (see above)
    return nv
end

# ── compiling an argument (pl-comp.c) ───────────────────────────────────────────────────────────
# PORT: pl-comp.c CA_MIDDLE
"`ca_frame` kind: iterating args[0..N-2] of a compound (pl-comp.c)."
const CA_MIDDLE = 0
# PORT: pl-comp.c CA_LAST_POP
"`ca_frame` kind: emit H_POP/B_POP after the last arg (pl-comp.c)."
const CA_LAST_POP = 1

# PORT: pl-comp.c ca_frame
"A resume point of `compileArgument!` (pl-comp.c `ca_frame`)."
struct ca_frame{T}
    kind::Int           # CA_MIDDLE or CA_LAST_POP
    where_::Int         # args' where flag (A_ARG set)
    isright::Bool       # isright from OLD where
    args_base::T        # for CA_MIDDLE: the compound
    off::Int            # for CA_MIDDLE: child index of args[0] (see `_comp_shape`)
    next_idx::Int       # for CA_MIDDLE: next arg index
    last_idx::Int       # for CA_MIDDLE: arity-1
end

# PORT: pl-comp.c FUNCTOR_dot2
# (the handle itself is generated into pl-funct.ih from src/ATOMS; pl-comp.c uses it)
# (L1d step 4) the handle of SWI-7's list constructor `'[|]'/2` in the functor table: a built-in
# functor, registered in a fixed order in every database (`registerBuiltinFunctors`), so one word
# names it everywhere — `PL_global_data` asserts it is the database's. What `argKey` reads from
# `H_LIST`/`H_RLIST`/`H_LIST_FF` and `indexOfWord` gives every list cell (`is_pair`), as upstream;
# `listSupervisor` takes it and `ATOM_nil` as identity (a value's hashed key is kept off both:
# `_unreserved`, src/pl-index.jl).
"The functor word of `'[|]'/2` (pl-funct.ih `FUNCTOR_dot2`): the same in every database."
const FUNCTOR_dot2 = builtin_functor("dot", 2)

# PORT: pl-comp.c compileListFF
"""
A list cell `[X|Y]` of two distinct first-occurrence clause variables compiles to ONE instruction,
`H_LIST_FF X Y` (pl-comp.c): true when it did.
"""
function compileListFF!(ci::compileInfo, arg)::Bool
    i1 = isFirstVarP(ci, child(arg, 2))
    i1 < 0 && return false
    i2 = isFirstVarP(ci, child(arg, 3))
    (i2 < 0 || i1 == i2) && return false
    isFirstVarSet!(ci.used_var, i1)
    isFirstVarSet!(ci.used_var, i2)
    Output_2!(ci, H_LIST_FF, VAROFFSET(i1), VAROFFSET(i2))
    return true
end

# ── the literal table (V1 L2) ───────────────────────────────────────────────────────────────────
# DIVERGES from upstream's operands (decision 2; user, 2026-10-04: approved). Upstream's head operand
# IS the constant: an atom handle (`H_ATOM`), a functor handle (`H_FUNCTOR`), a tagged integer
# (`H_SMALLINT`), or the number or text itself, inline in the code (`H_MPZ`, `H_MPQ`, `H_FLOAT`,
# `H_STRING`). The kernel has no atom or functor table and its terms are not cells, so a clause keeps
# the terms themselves in a per-clause LITERAL TABLE and the operand is the (1-based) index of one:
#   * `H_SMALLINT`/`B_SMALLINT`/`L_SMALLINT` — since L1d step 4 the operand IS the tagged word, as
#     upstream's (`consInt`): no literal; it decompiles to `mk_gnd(T, valInt(op))`, an `Int64`, and is
#     emitted only for a term type that holds one (`_holds_payload`; else `H_MPZ` with a literal);
#   * `H_ATOM`, `H_MPZ`, `H_MPQ`, `H_FLOAT`, `H_STRING` — `literals[op]` is the very
#     term the clause held there, so decompiling restores its exact kind (`1` and `1.0`, `[]` and
#     `'[]'` never collapse) and the VM compares by identity (`sym_key`, `gnd_equal`);
#   * `H_FUNCTOR`, `H_RFUNCTOR` — ONE packed operand, `functor_operand(i, arity)`: the literal that
#     holds the head symbol, and the arity; literal 0 for `$expr/n` (Q2), which has no head symbol;
#   * a grounded value SWI has no type for (NUM_OTHER) is an `H_ATOM` whose literal is that value —
#     an OPAQUE literal, compared by `gnd_equal`. SWI's nearest case is a blob, an atom compared by
#     handle; this one has no SWI counterpart.
# The index keys are DERIVED from the literal (`argKey` → `indexOfWord`), so they are the keys the
# kernel had before the table. An instruction merge never drops an instruction with a literal (only
# `H_VOID`, `H_VOID_N`, `H_POP` and `I_EXITFACT` merge), so the table needs no rollback.
"Append `t` to the literal table being built; its index, as an operand (V1 L2)."
function addLiteral!(ci::compileInfo{T}, t::T)::code where {T}
    push!(ci.literals, t)
    return code(length(ci.literals))
end

# ── procedure operands (V1) ─────────────────────────────────────────────────────────────────────
# DIVERGES (user, 2026-10-04): upstream's call operand (`CA1_PROC`: `I_CALL`, `I_DEPART`, `I_LCALL`,
# …) is the `Procedure` pointer itself (`ptr2code(proc)`, c:3604-3630). Here it is an index into
# the clause's PROCEDURE TABLE (`clause.procedures`, 1-based), as a literal operand indexes the
# literal table: decoding a clause's code needs nothing outside the clause. Every entry is the
# database's own procedure — the one `lookupBodyProcedure` returns — so two clauses calling `p/1`
# hold the same `Procedure`; a differential compares procedures by name and arity, never by index.
"Append `proc` to the procedure table being built; its index, as an operand (V1)."
function addProcedure!(ci::compileInfo{T}, proc::Procedure{T})::code where {T}
    push!(ci.procedures, proc)
    return code(length(ci.procedures))
end

"""
    CallableTypeError{T}(culprit)

Thrown by `lookupBodyProcedure` for a goal that is not callable, where SWI-Prolog raises
`error(type_error(callable, Culprit), _)`. The clause compiler never meets it: `compileSubClause!`
finds such a goal `NOT_CALLABLE` first, and `compileClause` raises the error with `PL_error`.
"""
struct CallableTypeError{T} <: Exception
    culprit::T
end

"""
The functor `(name, arity)` — the name symbol — of a callable body goal: a text atom, or a compound
whose name is a text atom or `[]`; arity -1 when the goal is not callable (pl-comp.c
`compileSubClause`, c:3464-3559). `T` is the database's term type, given — not the goal's own
type, which an implementation may make a leaf of it (`term_type`).
"""
function _body_functor(::Type{T}, goal::T)::Tuple{T, Int} where {T}
    if kind(goal) === EXPR
        nchildren(goal) >= 1 || return (goal, -1)               # `$expr/0`: no head
        h = child(goal, 1)
        kind(h) === SYM || return (goal, -1)                    # `$expr/n`: the meta-call (V9)
        # !isTextAtom(fdef->name) && fdef->name != ATOM_nil
        (is_reserved_symbol(h) && !is_nil(h) || is_blob(h)) && return (goal, -1)
        return (h, nchildren(goal) - 1)
    elseif kind(goal) === SYM
        (is_reserved_symbol(goal) || is_blob(goal)) && return (goal, -1)  # isTextAtom(*arg): not `[]`, no blob
        return (goal, 0)
    end
    return (goal, -1)                                          # a number, a string, a variable
end

# PORT: pl-comp.c lookupBodyProcedure
# DIVERGES: takes the GOAL, not its functor — a goal whose head is not a symbol (`$expr/n`, Q2)
# has no functor; it is a call through the meta-call (V9), so it is refused here with
# `type_error(callable, Goal)`, as are the other goals compileSubClause finds NOT_CALLABLE (a
# number, a string, `[]`, a compound named by a reserved symbol other than `[]`; probed in swipl
# 10.1.16: `assertz((p :- 1))`, `(p :- "s")`, `(p :- [])` raise it, `(p :- '[]')` does not) (user,
# 2026-10-04). The branch that prefers an ISO system predicate is ported since V5a2, when built-ins
# came to be registered in the `system` module; `GD->bootsession` is `gd.bootsession` (R2 LB2).
"""
    lookupBodyProcedure(gd, goal, tm) -> Procedure{T}

The procedure body goal `goal` calls in module `tm` of the database whose global data is `gd`: the
current one if it is defined or redefined, else the `system` module's if it is an ISO built-in,
else the one `lookupProcedure` finds or creates (pl-comp.c). Throws [`CallableTypeError`](@ref) for a goal that is not callable.
"""
function lookupBodyProcedure(
    gd::PL_global_data{T}, goal::T, tm::module_t{T}
)::Procedure{T} where {T}
    name, arity = _body_functor(T, goal)
    arity < 0 && throw(CallableTypeError{T}(goal))
    return lookupBodyProcedure(gd, name, arity, tm)
end

"""
    lookupBodyProcedure(gd, name, arity, tm) -> Procedure{T}

As the form with a goal, for a functor already taken apart (`get_procedure`'s `GP_CREATE`, src/pl-proc.jl).
"""
function lookupBodyProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, tm::module_t{T}
)::Procedure{T} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, tm)
    if proc !== nothing &&
        (isDefinedProcedure(gd, proc) || (proc.definition.flags & P_REDEFINED) != 0)
        return proc
    end
    if tm !== MODULE_system(gd)
        sp = isCurrentProcedure(sym_key(name), arity, MODULE_system(gd))
        if sp !== nothing && (sp.definition.flags & P_ISO) != 0 && !gd.bootsession   # pl-comp.c:3396
            return sp
        end
    end
    return lookupProcedure(name, arity, tm)
end

const _OPERAND_HALF = code(typemax(UInt32))

# DIVERGES (L1c; user, 2026-10-15): upstream's `H_FUNCTOR`/`B_FUNCTOR` operand IS the functor word
# (`(functor_t) *PC++`). Here ONE packed operand, as `atom_operand`'s: the literal of the head
# symbol (its exact term, for decompiling and the index keys; 0 for `$expr/n`), the arity, and the
# index of the functor in the DATABASE's table (`GD->functors`), from which the word is made by
# shifts (`MK_FUNCTOR`) — 24 | 16 | 24 bits; past them the compiler raises.
const _FOP_LIT_BITS = 24
const _FOP_ARITY_BITS = 16
const _FOP_INDEX_BITS = 24

"The `H_FUNCTOR`/`B_FUNCTOR` operand naming literal `i` (0: `\$expr/n`), `arity` and functor word `f` (L1c)."
function functor_operand(i::code, arity::Int, f::word)::code
    fi = indexFunctor(f)
    (
        i < (code(1) << _FOP_LIT_BITS) && 0 <= arity < (1 << _FOP_ARITY_BITS) &&
        fi < (1 << _FOP_INDEX_BITS)
    ) || throw(
        ArgumentError(
            "functor_operand: literal $i, arity $arity or functor index $fi too large"
        )
    )
    return (i << (_FOP_ARITY_BITS + _FOP_INDEX_BITS)) | (code(arity) << _FOP_INDEX_BITS) |
           code(fi)
end
"The literal index an `H_FUNCTOR` operand names: 0 for `\$expr/n` (V1 L2)."
functor_literal(op::code)::Int = Int(op >> (_FOP_ARITY_BITS + _FOP_INDEX_BITS))
"The arity an `H_FUNCTOR` operand holds (V1 L2)."
functor_arity(op::code)::Int =
    Int((op >> _FOP_INDEX_BITS) & ((code(1) << _FOP_ARITY_BITS) - 1))
"The functor word an `H_FUNCTOR` operand holds (L1c): `code2functor(*PC)`."
@inline function functor_operand_word(op::code)::word
    a = UInt64(functor_arity(op))
    return MK_FUNCTOR(
        op & ((code(1) << _FOP_INDEX_BITS) - 1), a < F_ARITY_MASK ? a : F_ARITY_MASK
    )
end

# DIVERGES (L1b stage C6b; user, 2026-10-15: approved): upstream's `H_ATOM`/`B_ATOM` operand IS the
# atom word (`code2atom(*PC++)`). Here ONE packed operand, as `functor_operand`'s: the literal (its
# exact term, for decompiling and the index keys) and the index of its atom in the DATABASE's table
# (`GD->atoms`) — so the VM compares and stores the word with no lookup. Index 0: no word, the
# opaque literal of a grounded value SWI has no type for (NUM_OTHER), compared as a term.
# `L_ATOM` carries `B_ATOM`'s operand as is (`lco!`).
"The `H_ATOM`/`B_ATOM`/`L_ATOM` operand naming literal `i` and the atom word `w` (0: none) (L1b C6b)."
function atom_operand(i::code, w::word)::code
    a = w == 0 ? 0 : indexAtom(w)
    (i <= _OPERAND_HALF && code(a) <= _OPERAND_HALF) ||
        throw(ArgumentError("atom_operand: literal $i or atom index $a beyond 32 bits"))
    return (i << 32) | code(a)
end
"The literal index an `H_ATOM`/`B_ATOM`/`L_ATOM` operand names (L1b C6b)."
atom_literal(op::code)::Int = Int(op >> 32)
"The atom word an `H_ATOM`/`B_ATOM`/`L_ATOM` operand holds, or 0: an opaque literal (L1b C6b)."
@inline function atom_operand_word(op::code)::word
    a = op & _OPERAND_HALF
    return a == 0 ? word(0) : (a << LMASK_BITS) | TAG_ATOM
end

# From pl-comp.c compileArgument (`TAG_INTEGER`, `TAG_FLOAT`, `TAG_STRING`): the instruction of a
# grounded value, in a head or a body, each choice keyed as upstream keys it (`A_BODY` for SMALLINT
# and FLOAT, `A_HEAD` for MPZ, MPQ and STRING). A number by its SEMANTIC kind (Q1); an integer by its
# STORAGE, as upstream — tagged (`PLMINTAGGEDINT`..`PLMAXTAGGEDINT`, `STG_INLINE`) is SMALLINT, any
# other MPZ (swipl 10.1.16, probed, 7 mask bits: 2^56-1 and -2^56 are h_smallint, 2^56, -2^56-1 and 2^63-1 h_mpz;
# af9e2e7e has 8 mask bits, so the edge is 2^55-1 / -2^55, derived from the range, to be probed). Anything else is STRING for a string (the kind query's NUM_STRING, user 2026-10-04); any
# other grounded value (NUM_OTHER, no SWI type) an ATOM: an opaque literal compared by `gnd_equal`.
# A pointer integer (`isPtrInt(*arg)`) is `B_PTRINT`/`H_PTRINT` (pl-comp.c af9e2e7e:3706-3708).
# `t` is a Julia value, not a cell of a stack: a second thread cannot hand this function a pointer integer and GC has no word here to move.
"The instruction of grounded value `t` in a head or (`where_ & A_BODY`) a body (pl-comp.c `compileArgument`)."
function _gnd_code(t, where_::Int)::code
    nk = number_kind(t)
    body = (where_ & A_BODY) != 0
    head = (where_ & A_HEAD) != 0
    if nk === NUM_INTEGER
        if _holds_payload(typeof(t), Int64) && integer_is_int64(t) &&
            PLMINTAGGEDINT <= int64_value(t) <= PLMAXTAGGEDINT
            is_pointer_integer(t) && return body ? B_PTRINT : H_PTRINT  # isPtrInt(*arg)
            return body ? B_SMALLINT : H_SMALLINT              # storage(*arg) == STG_INLINE
        end
        return head ? H_MPZ : B_MPZ
    elseif nk === NUM_RATIONAL
        return head ? H_MPQ : B_MPQ                            # isMPQNum(*arg)
    elseif nk === NUM_FLOAT
        return body ? B_FLOAT : H_FLOAT
    elseif nk === NUM_STRING
        return head ? H_STRING : B_STRING                      # TAG_STRING
    end
    return body ? B_ATOM : H_ATOM                              # NUM_OTHER: an opaque literal
end

# PORT: pl-comp.c link_local_var as link_local_var!
# DIVERGES: the variable is the goal's export's (`localGoal`), whose cell `_local_cell!` finds,
# where upstream reads `vd->address`. No LOCAL_OVERFLOW: the cells were made room for before the code
# is compiled (`compileGoalClause`).
"Link variable `v`, at slot `iv`, into its cell of the goal clause's frame (pl-comp.c)."
function link_local_var!(ci::compileInfo{T}, v::T, iv::Int)::Bool where {T}
    _local_cell!(ci, Int(VAROFFSET(iv)), v)                    # *k = makeRefG(vd->address)
    return true
end

# ORIGINAL (f3b-3): the cell at variable offset `voffset` of the goal clause's frame
# (`varFrameP(lTop, voffset)`) := what `t` stands for. On the cells (`localGoal`): a variable of the
# goal's export its cell's reference (link_local_var's `*k = makeRefG(vd->address)`,
# pl-comp.c:2947), a compound or string argument's placeholder its argument's word
# (compileArgument's `*k = *arg`, pl-comp.c:3181), an attributed variable's a reference to it (:3179). Anything else is stored as its value
# (`setSlotValue!`).
"Store what `t` stands for (its cell, its word or its value) in the goal clause's cell `voffset`."
function _local_cell!(ci::compileInfo{T}, voffset::Int, t::T)::Nothing where {T}
    ld = ci.local_ld::PL_local_data{T}
    i = varFrameP(ci.local_base, voffset) + 1                  # k = varFrameP(lTop, voffset)
    ex = ci.cell_export
    if ex !== nothing && kind(t) === VAR
        p = get(ex.cells, var_key(t), 0)
        if p != 0
            @assert p > 0 "_local_cell!: a variable on the local stack"    # assert(vd->address < (Word)lBase) (S13LV3)
            ld.slots[i] = makeRefG(p)                          # *k = makeRefG(vd->address)
            return nothing
        end
    end
    lw = ci.local_words
    if lw !== nothing
        for j in eachindex(lw)
            if lw[j].first === t
                ld.slots[i] = lw[j].second                     # *k = *arg
                deleteat!(lw, j)
                return nothing
            end
        end
    end
    setSlotValue!(ld, i, t)                                    # (anything else: its value)
    return nothing
end

# PORT: pl-comp.c compileArgument
# DIVERGES: under `islocal` (a goal clause, V9e-2) a compound or string argument is not compiled but
# stored in the next pseudo variable's cell and loaded by `B_VAR0+n`/`B_VAR` (`argvar`), and a
# variable is linked into its own cell (`link_local_var`) — the cells of the frame at `ci.local_base`,
# each written by `_local_cell!` (its word, or the variable's cell reference; f3b-3); an attributed
# variable argument reaches it as `localGoal`'s compound placeholder, whose cell is a reference to the
# attvar (TAG_ATTVAR's `goto argvar`). `CL_HEAD_TERMS`/`argMoveUnify!` as upstream (the moved head unifications); no
# stack-overflow returns. SWI-7's `[]` compiles to `H_NIL`/`B_NIL` (Q1), any other symbol to
# `H_ATOM`/`B_ATOM`; a grounded value to the SMALLINT/MPZ/MPQ/FLOAT/STRING instruction of its kind
# and storage (`_gnd_code`), anything else to `*_ATOM`; each operand is the index of the constant
# in the clause's LITERAL TABLE (since V1 L2). A list cell (`is_pair`, upstream's `fdef == FUNCTOR_dot2`)
# compiles to `*_LIST`/`*_RLIST`, or in a head `H_LIST_FF` when both its children are fresh clause
# variables; any other compound to `*_FUNCTOR`/`*_RFUNCTOR` with the packed operand of its head
# symbol's literal and its arity, and a compound whose head is not a symbol as `*_FUNCTOR $expr/n`
# (Q2, src/pl-ressymbol.jl) — literal 0 — with every child as an argument. Each head/body choice is
# keyed as upstream keys it (some on `A_BODY`, some on `A_HEAD`).
"""
Emit the code for argument `arg` (pl-comp.c): in a head (`A_HEAD`) the instructions that unify it,
in a body (`A_BODY`) those that build it as the next argument of a call; left to right, a
compound's last argument `A_RIGHT` (`*_RFUNCTOR`, no pop of its own), resume points on an explicit
stack.
"""
function compileArgument!(ci::compileInfo{T}, arg::T, where_::Int)::Bool where {T}
    stack = ca_frame{T}[]
    isright = false
    @label next_arg
    k = kind(arg)
    if k === VAR
        index = isIndexedVarTerm(ci, arg)
        if index < 0                                           # a void
            Output_0!(ci, (where_ & A_BODY) != 0 ? B_VOID : H_VOID)
            @goto resume
        end
        if ci.islocal
            link_local_var!(ci, arg, index)
            if index < 3
                Output_0!(ci, B_VAR0 + code(index))
            else
                Output_1!(ci, B_VAR, VAROFFSET(index))
            end
            @goto resume
        end
        first = isFirstVarSet!(ci.used_var, index)
        if index < ci.arity                                    # variable on its own in the head
            vd = ci.vardefs[var_key(arg)]
            if (where_ & A_BODY) != 0
                argUnifiedTo(vd) && (ci.flags |= CL_HEAD_TERMS)
                if (where_ & A_ARG) != 0
                    Output_0!(ci, B_ARGVAR)
                else
                    if index < 3
                        Output_0!(ci, B_VAR0 + code(index))
                        @goto resume
                    end
                    Output_0!(ci, B_VAR)
                end
            else                                               # head
                if (where_ & A_ARG) == 0
                    p = argMoveUnify!(ci, vd)
                    if p !== nothing
                        ci.flags |= CL_HEAD_TERMS              # set(ci->clause, CL_HEAD_TERMS)
                        arg = p
                        @goto next_arg                         # tail-call
                    end
                    if first
                        Output_0!(ci, H_VOID)
                        @goto resume
                    end
                end
                argUnifiedTo(vd) && (ci.flags |= CL_HEAD_TERMS)
                Output_0!(ci, H_VAR)
            end
            Output_a!(ci, VAROFFSET(index))
            @goto resume
        end
        # normal variable (i.e. not shared in the head and non-void)
        if (where_ & A_BODY) != 0
            if (where_ & A_ARG) != 0
                Output_0!(ci, first ? B_ARGFIRSTVAR : B_ARGVAR)
            else
                if index < 3 && !first
                    Output_0!(ci, B_VAR0 + code(index))
                    @goto resume
                end
                Output_0!(ci, first ? B_FIRSTVAR : B_VAR)
            end
        else
            Output_0!(ci, first ? H_FIRSTVAR : H_VAR)
        end
        Output_a!(ci, VAROFFSET(index))
        @goto resume
    elseif k === SYM
        if _is_nil(ci.gd, arg)                                 # isNil(*arg): SWI-7's reserved []
            Output_0!(ci, (where_ & A_BODY) != 0 ? B_NIL : H_NIL)
        else
            lit = addLiteral!(ci, arg)
            w = _ci_atom_word!(ci, arg)
            Output_1!(                                         # code2atom(*arg)
                ci, (where_ & A_BODY) != 0 ? B_ATOM : H_ATOM,
                atom_operand(lit, w)
            )
        end
        @goto resume
    elseif k === GND
        if ci.islocal && isString(arg) && (where_ & A_NOARGVAR) == 0
            @goto argvar
        end
        gc = _gnd_code(arg, where_)
        if gc == H_SMALLINT || gc == B_SMALLINT    # the operand IS the word (L1d step 4: `consInt`)
            Output_1!(ci, gc, consInt(int64_value(arg)))
            @goto resume
        elseif gc == H_PTRINT || gc == B_PTRINT
            Output_1!(ci, gc, consPtrInt(int64_value(arg)))
            @goto resume
        end
        gl = addLiteral!(ci, arg)
        Output_1!(ci, gc, gc == H_ATOM || gc == B_ATOM ? atom_operand(gl, word(0)) : gl)
        @goto resume
    end
    # a compound
    if ci.islocal && (where_ & A_NOARGVAR) == 0
        @label argvar
        av_off = VAROFFSET(ci.argvar)
        _local_cell!(ci, Int(av_off), arg)                     # *k = *arg, an attvar's makeRefG(arg)
        if ci.argvar < 3
            Output_0!(ci, B_VAR0 + code(ci.argvar))
        else
            Output_1!(ci, B_VAR, av_off)
        end
        ci.argvar += 1
        @goto resume
    end
    isright = (where_ & A_RIGHT) != 0
    off, ar = _comp_shape(arg)
    if _is_pair(ci.gd, arg)                                    # fdef == FUNCTOR_dot2
        if (where_ & A_HEAD) != 0                              # index in array!
            if compileListFF!(ci, arg)
                @goto resume
            end
            Output_0!(ci, isright ? H_RLIST : H_LIST)
        else
            Output_0!(ci, isright ? B_RLIST : B_LIST)
        end
    else
        lit = off == 2 ? addLiteral!(ci, child(arg, 1)) : code(0)    # `$expr/n`: no literal
        fname = if off == 2
            _uncounted_atom_word!(
                ci.gd.atoms, ci.gd.atom_symbols, child(arg, 1), ci.ld
            )
        else
            ci.gd.atom_dexpr
        end
        fdef = functor_operand(lit, ar, _ci_functor!(ci, fname, ar))
        if (where_ & A_HEAD) != 0                              # index in array!
            Output_1!(ci, isright ? H_RFUNCTOR : H_FUNCTOR, fdef)
        else
            Output_1!(ci, isright ? B_RFUNCTOR : B_FUNCTOR, fdef)
        end
    end
    where_ &= ~(A_RIGHT | A_NOARGVAR)
    where_ |= A_ARG
    if ar >= 2
        push!(stack, ca_frame{T}(CA_MIDDLE, where_, isright, arg, off, 1, ar - 1))
        arg = _comp_arg(arg, off, 0)                           # recurse on args[0]
        @goto next_arg
    end
    if ar == 1                                                 # only one arg = last arg
        arg = _comp_arg(arg, off, 0)
        @goto last_arg
    end
    if !isright
        Output_0!(ci, (where_ & A_HEAD) != 0 ? H_POP : B_POP)
    end
    @goto resume
    @label last_arg
    where_ |= A_RIGHT
    if kind(arg) === VAR && (where_ & (A_BODY | A_ARG)) == 0
        if !isright
            Output_0!(ci, H_POP)
        end
        @goto resume
    end
    if isright
        @goto next_arg                                         # tail-jump on last arg
    end
    push!(stack, ca_frame{T}(CA_LAST_POP, where_, false, arg, 0, 0, 0))
    @goto next_arg
    @label resume
    if isempty(stack)
        return true
    end
    frame = pop!(stack)
    if frame.kind == CA_MIDDLE
        idx = frame.next_idx
        arg = _comp_arg(frame.args_base, frame.off, idx)
        where_ = frame.where_
        isright = frame.isright
        if idx < frame.last_idx                                # still a middle arg
            push!(
                stack,
                ca_frame{T}(
                    CA_MIDDLE, frame.where_, frame.isright, frame.args_base, frame.off,
                    idx + 1, frame.last_idx
                )
            )
            @goto next_arg
        end
        @goto last_arg                                         # idx == last_idx
    end
    Output_0!(ci, (frame.where_ & A_HEAD) != 0 ? H_POP : B_POP)    # CA_LAST_POP
    @goto resume
end

# ── the body: plain goals, conjunctions, the last call (pl-comp.c) ──────────────────────────────
# PORT: pl-comp.c reverse_code
# DIVERGES: positions in the code vector (1-based, `z` exclusive) instead of pointers.
"Reverse the code words `codes[a:z-1]` in place (pl-comp.c)."
function reverse_code!(codes::Vector{code}, a::Int, z::Int)::Nothing
    z -= 1
    while a < z
        t = codes[a]
        codes[a] = codes[z]
        a += 1
        codes[z] = t
        z -= 1
    end
    return nothing
end

# PORT: pl-comp.c lco
# DIVERGES: positions in the code vector (1-based) instead of pointers, so no FIX_BUFFER_SHIFT; the
# departing call's operand is an index into the clause's procedure table, and `I_LCALL` carries the
# same index, as `L_ATOM`/`L_SMALLINT` carry the `B_*` instruction's operand (since V1: upstream
# copies the operand word too; `B_ATOM`'s is the packed `atom_operand`, L1b C6b); no `B_SMALLINTW`
# (64-bit words).
"""
Last-call optimisation (pl-comp.c) of the goal whose argument code starts at code position `pc0`
and ends with `I_DEPART`: unless an argument cannot move into place — an instruction without
`VIF_LCO`, or a variable whose slot an earlier argument overwrites — put in front of that code an
`L_NOLCO` block that writes each argument straight into the current frame's argument slot and calls
with `I_TCALL` (the clause's own predicate) or `I_LCALL`.
"""
function lco!(ci::compileInfo, pc0::Int)::Nothing
    pcz = PC(ci)
    s0 = pc0 + 1
    s = s0
    e = pcz + 1
    oarg = 0
    ci.codes[e - 2] == I_DEPART || error("lco: the last goal does not end in I_DEPART")   # assert
    Output_1!(ci, L_NOLCO, code(0))
    while s < e - 2
        c = ci.codes[s]
        s += 1
        if (codeTable(c).flags & VIF_LCO) == 0
            resize!(ci.codes, pcz)                             # no_lco: seekBuffer(pcz)
            return nothing
        end
        if c == B_VAR0 || c == B_VAR1 || c == B_VAR2 || c == B_VAR
            if c == B_VAR
                bv = VARNUM(ci.codes[s])
                s += 1
            else
                bv = Int(c - B_VAR0)
            end
            if bv < oarg                                       # would overwrite
                resize!(ci.codes, pcz)
                return nothing
            end
            if bv != oarg
                Output_2!(ci, L_VAR, VAROFFSET(oarg), VAROFFSET(bv))
            end
        elseif c == B_VOID
            Output_1!(ci, L_VOID, VAROFFSET(oarg))
        elseif c == B_SMALLINT
            a = ci.codes[s]
            s += 1
            Output_2!(ci, L_SMALLINT, VAROFFSET(oarg), a)
        elseif c == B_ATOM
            a = ci.codes[s]
            s += 1
            Output_2!(ci, L_ATOM, VAROFFSET(oarg), a)
        elseif c == B_NIL
            Output_1!(ci, L_NIL, VAROFFSET(oarg))
        else
            error("lco: no case for $(codeTable(c).name)")     # assert(0)
        end
        oarg += 1
    end
    depart = ci.codes[e - 1]                                   # depart_proc, as its table index
    if ci.procedure === ci.procedures[depart]
        Output_0!(ci, I_TCALL)
    else
        Output_1!(ci, I_LCALL, depart)
    end
    z = length(ci.codes) + 1                                   # topBuffer
    ci.codes[e + 1] = code(z - e - 2)                          # fill L_NOLCO argument
    reverse_code!(ci.codes, s0, e)
    reverse_code!(ci.codes, e, z)
    reverse_code!(ci.codes, s0, z)
    return nothing
end

# ── the type tests compiled inline (pl-comp.c, O_COMPILE_IS), V6b ────────────────────────────────
# PORT: pl-comp.c always
# DIVERGES: `val` is a Bool for `ATOM_true`/`ATOM_false`; the warning's value and predicate name
# are made atoms here (see `compiler_warning`), which cannot fail.
"""
    always(ld, ci, val, pred, arg) -> boolex_t

A goal whose outcome is known at compile time (pl-comp.c): warned about (`always(Bool, Pred,
Arg)`, under the `no_effect` style check); under `optimise` `I_TRUE` or `I_FAIL`; otherwise
`BOOLEX_FALSE`, compile it as a call.
"""
function always(
    ld::PL_local_data{T}, ci::compileInfo{T}, val::Bool, pred::String, arg::T
)::boolex_t where {T}
    if (ci.styleCheck & NOEFFECT_CHECK) != 0
        compiler_warning(
            ci, :always,
            T[mk_sym(T, Symbol(val ? "true" : "false")), mk_sym(T, Symbol(pred)), arg]
        )
    end
    if truePrologFlag(ld, PLFLAG_OPTIMISE)
        Output_0!(ci, val ? I_TRUE : I_FAIL)
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE
end

# PORT: pl-comp.c alwaysFirstVar
"""
    alwaysFirstVar(ld, ci, val, pred, arg, i) -> boolex_t

As [`always`](@ref), for a test on the FIRST occurrence of variable `i` (pl-comp.c, since upstream's
27c742f0): if the test is replaced by `I_TRUE` or `I_FAIL` the variable is still initialised
(`C_VAR`) and marked, as code after a disjunction may assume the branch with the test has set it —
notably a test inside `\\+`.
"""
function alwaysFirstVar(
    ld::PL_local_data{T}, ci::compileInfo{T}, val::Bool, pred::String, arg::T, i::Int
)::boolex_t where {T}
    rc = always(ld, ci, val, pred, arg)
    if rc == BOOLEX_TRUE
        isFirstVarSet!(ci.used_var, i)
        Output_1!(ci, C_VAR, VAROFFSET(i))
    end
    return rc
end

# PORT: pl-comp.c compileBodyVar1
"`var/1` in a body (pl-comp.c): `I_VAR` on a variable already seen; otherwise as `always` decides."
function compileBodyVar1(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    a1 = child(arg, 2)                                         # argTermP(*arg, 0)
    i1 = kind(a1) === VAR ? isIndexedVarTerm(ci, a1) : -1
    if _comp_void(ci, a1)                                      # Singleton: always true
        return always(ld, ci, true, "var", a1)
    end
    if i1 >= 0
        f1 = isFirstVar(ci.used_var, i1)
        if f1                                                  # first var
            return alwaysFirstVar(ld, ci, true, "var", a1, i1)
        end
        Output_1!(ci, I_VAR, VAROFFSET(i1))
        return BOOLEX_TRUE
    end
    return always(ld, ci, false, "var", a1)
end

# PORT: pl-comp.c compileBodyNonVar1
"`nonvar/1` in a body (pl-comp.c): `I_NONVAR` on a variable already seen; otherwise as `always` decides."
function compileBodyNonVar1(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    a1 = child(arg, 2)                                         # argTermP(*arg, 0)
    i1 = kind(a1) === VAR ? isIndexedVarTerm(ci, a1) : -1
    if _comp_void(ci, a1)                                      # Singleton: always false
        return always(ld, ci, false, "nonvar", a1)
    end
    if i1 >= 0
        f1 = isFirstVar(ci.used_var, i1)
        if f1
            return alwaysFirstVar(ld, ci, false, "nonvar", a1, i1)
        end
        Output_1!(ci, I_NONVAR, VAROFFSET(i1))
        return BOOLEX_TRUE
    end
    return always(ld, ci, true, "nonvar", a1)
end

# PORT: pl-comp.c type_tests
# DIVERGES: the names are in `SubClauseNames.type_tests` (one key per database, as the other names
# compileSubClause tests); this table holds what goes with each, in the same order, and the test
# is `_type_test(k, w)` — a branch on the entry, where upstream holds a function pointer.
"pl-comp.c's `type_tests[]`: the instruction and the name of each type test compiled inline."
const type_tests = (
    (I_INTEGER, "integer"), (I_RATIONAL, "rational"), (I_FLOAT, "float"),
    (I_NUMBER, "number"),
    (I_ATOMIC, "atomic"), (I_ATOM, "atom"), (I_STRING, "string"), (I_COMPOUND, "compound"),
    (I_CALLABLE, "callable")
)

# PORT: pl-comp.c fisInteger
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `integer/1` test of `type_tests` (pl-comp.c `fisInteger`): `isInteger(w)`."
function fisInteger(w)::Bool
    return isInteger(w)
end

# PORT: pl-comp.c fisRational
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `rational/1` test of `type_tests` (pl-comp.c `fisRational`): `isRational(w)`."
function fisRational(w)::Bool
    return isRational(w)
end

# PORT: pl-comp.c fisFloat
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `float/1` test of `type_tests` (pl-comp.c `fisFloat`): `isFloat(w)`."
function fisFloat(w)::Bool
    return isFloat(w)
end

# PORT: pl-comp.c fisNumber
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `number/1` test of `type_tests` (pl-comp.c `fisNumber`): `isNumber(w)`."
function fisNumber(w)::Bool
    return isNumber(w)
end

# PORT: pl-comp.c fisAtomic
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `atomic/1` test of `type_tests` (pl-comp.c `fisAtomic`): `isAtomic(w)`."
function fisAtomic(w)::Bool
    return isAtomic(w)
end

# PORT: pl-comp.c fisAtom
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `atom/1` test of `type_tests` (pl-comp.c `fisAtom`): `isTextAtom(w)`."
function fisAtom(w)::Bool
    return isTextAtom(w)
end

# PORT: pl-comp.c fisString
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `string/1` test of `type_tests` (pl-comp.c `fisString`): `isString(w)`."
function fisString(w)::Bool
    return isString(w)
end

# PORT: pl-comp.c fisCompound
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `compound/1` test of `type_tests` (pl-comp.c `fisCompound`): `isTerm(w)`."
function fisCompound(w)::Bool
    return isTerm(w)
end

# PORT: pl-comp.c fisCallable
# DIVERGES: the argument is the term (`T`), where upstream passes its word; `type_tests` holds no function pointer (see there), `_type_test` branches to this.
"The `callable/1` test of `type_tests` (pl-comp.c `fisCallable`): `isCallable(w)`."
function fisCallable(w)::Bool
    return isCallable(w)
end

# The test of `type_tests` entry `k` on `w` (upstream's `(*test)(*a1)`: the entry's `fisInteger` … `fisCallable`).
function _type_test(k::Int, w)::Bool
    k == 1 && return fisInteger(w)
    k == 2 && return fisRational(w)
    k == 3 && return fisFloat(w)
    k == 4 && return fisNumber(w)
    k == 5 && return fisAtomic(w)
    k == 6 && return fisAtom(w)
    k == 7 && return fisString(w)
    k == 8 && return fisCompound(w)
    return fisCallable(w)
end

# PORT: pl-comp.c compileTypeTest
# DIVERGES: the test is `type_tests` entry `k` (see there).
"""
A type test in a body (pl-comp.c): its `I_<TEST>` on a variable already seen; a void, a first
occurrence or a non-variable as `always` decides (a call unless `optimise`).
"""
function compileTypeTest(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T, k::Int
)::boolex_t where {T}
    instruction, name = type_tests[k]
    a1 = child(arg, 2)                                         # argTermP(*arg, 0)
    i1 = kind(a1) === VAR ? isIndexedVarTerm(ci, a1) : -1
    if _comp_void(ci, a1)                                      # Singleton: always false
        return always(ld, ci, false, name, a1)
    end
    if i1 >= 0
        f1 = isFirstVar(ci.used_var, i1)
        if f1
            return alwaysFirstVar(ld, ci, false, name, a1, i1)
        end
        Output_1!(ci, instruction, VAROFFSET(i1))
        return BOOLEX_TRUE
    end
    if _type_test(k, a1)                                       # (*test)(*a1)
        return always(ld, ci, true, name, a1)
    else
        return always(ld, ci, false, name, a1)
    end
end

# PORT: pl-comp.c compileBodyTypeTest
# DIVERGES: the goal's functor is its name's key (`name`) — the caller has checked arity 1.
"A type test `name/1` in a body (pl-comp.c): `compileTypeTest` for a `type_tests` name, else `BOOLEX_FALSE`."
function compileBodyTypeTest(
    ld::PL_local_data{T}, names::SubClauseNames, name::UInt64, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    for k in 1:length(type_tests)                              # for(tt = type_tests; …)
        if name == names.type_tests[k]
            return compileTypeTest(ld, ci, arg, k)
        end
    end
    return BOOLEX_FALSE
end

# ── the other goals compiled inline (pl-comp.c, O_COMPILE_IS), V6b2 ─────────────────────────────
# Upstream's own decision, compiler by compiler (the memo's Q-1, (a)). Since V9a the unification
# family is emitted and executed — `I_TRUE`, `I_FAIL`, `C_VAR`, `B_UNIFY_*`, `B_EQ_*`, `B_NEQ_*`;
# since LB4 b2 `I_CALLCONT`, `I_SHIFT` and `I_SHIFTCP` are emitted where upstream emits them (their
# run is the step CONT1's, in the run loop); each `false` is upstream's, and
# compiles as a call. A void variable is
# upstream's `isVar(*a)`: a variable the analysis gave no slot.

# ORIGINAL (S13DIVCOMP4): upstream reads `isAttVar(*p)` off the cell, which the analysis restores for a variable it gives
# no slot (`*vd->address = vd->saved`); a value has no attributes, so the clause's export keeps the keys (`cell_export`).
"Whether variable `a` of the clause is an attributed variable (`isAttVar(*a)`, pl-comp.c)."
function _is_attvar(ci::compileInfo, a)::Bool
    ex = ci.cell_export
    return ex !== nothing && kind(a) === VAR && var_key(a) in ex.attvars
end

"Whether `a` is a variable the analysis gave no slot (`isVar(*a)`, pl-comp.c); an attributed variable is none."
_comp_void(ci::compileInfo, a)::Bool =
    kind(a) === VAR && isIndexedVarTerm(ci, a) < 0 && !_is_attvar(ci, a)

"The slot of `a` if it is a variable that has one, else -1 (`isIndexedVarTerm`, pl-comp.c)."
_comp_ivar(ci::compileInfo, a)::Int = kind(a) === VAR ? isIndexedVarTerm(ci, a) : -1

# PORT: pl-comp.c skippedVar as skippedVar!
# DIVERGES: a compound's arguments are its children from `_comp_shape`'s offset (a `$expr/n`'s head
# is one of them, Q2); the last one is visited by the loop, as upstream's `right_recursion`. In a goal clause
# (`islocal`) no compound is entered, as upstream (pl-comp.c:4189).
"""
`arg` was compiled to no code (a unification or a comparison that cannot change anything): a
`C_VAR` for each of its variables met here for the first time, so the frame's variables are
initialised as if it had run (pl-comp.c).
"""
function skippedVar!(ci::compileInfo{T}, arg::T)::Nothing where {T}
    while true                                                  # right_recursion:
        i = _comp_ivar(ci, arg)
        if i >= 0 && isFirstVarSet!(ci.used_var, i)
            Output_1!(ci, C_VAR, VAROFFSET(i))
        end
        kind(arg) === EXPR && !ci.islocal || return nothing     # isTerm(*arg) && !ci->islocal
        off, ar = _comp_shape(arg)
        ar > 0 || return nothing
        for k in 0:(ar - 2)
            skippedVar!(ci, _comp_arg(arg, off, k))
        end
        arg = _comp_arg(arg, off, ar - 1)
    end
end

# PORT: pl-comp.c isUnifiedArg
# DIVERGES: the goal is identified by its ordinal (`ci.cb_unify`, counted as `annotate_unify!`
# counts), where upstream compares the address of the other side.
"Whether the `=/2` goal being compiled was moved into the head of argument variable `vd` (pl-comp.c)."
isUnifiedArg(ci::compileInfo, vd::VarDef)::Bool =
    (vd.flags & VD_ARGUMENT) != 0 && vd.arg_pos == ci.cb_unify

# PORT: pl-comp.c compileBodyUnify
# DIVERGES: a constant operand is its literal-table index (`addLiteral!`), as every literal operand
# (src/pl-vmi.jl). The compilation holds an atom constant (`_ci_atom_word!`), as upstream before 10.1.21 registered it with
# `PL_register_atom`. The goal's ordinal is counted (`cb_unify`) for `isUnifiedArg`.
"""
`=/2` in a body (pl-comp.c): `I_TRUE` for a void side or `X = X`, after `skippedVar!`;
`B_UNIFY_FF`/`FV`/`VF`/`VV` for two variables; for a variable and a term `B_UNIFY_FC`/`VC` with a
portable constant, else `B_UNIFY_FIRSTVAR` with the term's body code or `B_UNIFY_VAR` with its head
code, then `B_UNIFY_EXIT`; `BOOLEX_FALSE`, a call, for `Term = Term`.
"""
function compileBodyUnify(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    ci.cb_unify += 1
    a1, a2 = child(arg, 2), child(arg, 3)                     # argTermP(*arg, 0), …(1); deRef
    if _comp_void(ci, a1) || _comp_void(ci, a2)                # Singleton = ? --> true
        skippedVar!(ci, a1)
        skippedVar!(ci, a2)
        Output_0!(ci, I_TRUE)
        return BOOLEX_TRUE
    end
    i1, i2 = _comp_ivar(ci, a1), _comp_ivar(ci, a2)
    if i1 >= 0 && i2 >= 0                                      # unify two variables
        if i1 == i2                                            # unify a var with itself?
            skippedVar!(ci, a1)
            Output_0!(ci, I_TRUE)
            return BOOLEX_TRUE
        end
        f1 = isFirstVarSet!(ci.used_var, i1)
        f2 = isFirstVarSet!(ci.used_var, i2)
        if argUnifiedTo(ci.vardefs[var_key(a1)]) || argUnifiedTo(ci.vardefs[var_key(a2)])
            ci.flags |= CL_HEAD_TERMS
        end
        if f1 && f2
            Output_2!(ci, B_UNIFY_FF, VAROFFSET(i1), VAROFFSET(i2))
        elseif f1
            Output_2!(ci, B_UNIFY_FV, VAROFFSET(i1), VAROFFSET(i2))
        elseif f2                                              # same, but args swapped
            Output_2!(ci, B_UNIFY_VF, VAROFFSET(i2), VAROFFSET(i1))
        else
            Output_2!(ci, B_UNIFY_VV, VAROFFSET(i1), VAROFFSET(i2))
        end
        return BOOLEX_TRUE
    end
    # check for unifications moved to the head
    i1 >= 0 && isUnifiedArg(ci, ci.vardefs[var_key(a1)]) && return BOOLEX_TRUE
    i2 >= 0 && isUnifiedArg(ci, ci.vardefs[var_key(a2)]) && return BOOLEX_TRUE
    if i1 < 0 && i2 >= 0                                       # (Term = Var): as (Var = Term)!
        i1, a2 = i2, a1
    end
    if i1 >= 0                                                 # Var = Term
        first = isFirstVarSet!(ci.used_var, i1)
        if is_portable_constant(ld, a2)
            Output_2!(
                ci, first ? B_UNIFY_FC : B_UNIFY_VC, VAROFFSET(i1), addLiteral!(ci, a2)
            )
            kind(a2) === SYM && _ci_atom_word!(ci, a2)            # held until the clause has its references
        else
            Output_1!(ci, first ? B_UNIFY_FIRSTVAR : B_UNIFY_VAR, VAROFFSET(i1))
            compileArgument!(ci, a2, first ? A_BODY : A_HEAD | A_ARG)
            Output_0!(ci, B_UNIFY_EXIT)
        end
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE                                        # Term = Term
end

# PORT: pl-comp.c compileBodyEQ
# DIVERGES: a constant operand is a literal-table index, as
# `compileBodyUnify`'s.
"""
`==/2` in a body (pl-comp.c): `B_EQ_VV` on two variables, `B_EQ_VC` on a variable and a portable
constant (either order), each after a `C_VAR` for a first occurrence, which is then MARKED
(`isFirstVarSet`, since upstream's 7dba157e: code after a disjunction may assume the branch set
it); under `optimise`, `I_FAIL` for a void side, `I_TRUE`/`I_FAIL` for a first occurrence;
`BOOLEX_FALSE`, a call, otherwise.
"""
function compileBodyEQ(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    a1, a2 = child(arg, 2), child(arg, 3)
    if _comp_void(ci, a1) || _comp_void(ci, a2)                # Singleton == ?: always fail
        if (ci.styleCheck & NOEFFECT_CHECK) != 0
            compiler_warning(ci, :eq_singleton, T[a1, a2])
        end
        if truePrologFlag(ld, PLFLAG_OPTIMISE)
            skippedVar!(ci, a1)
            skippedVar!(ci, a2)
            Output_0!(ci, I_FAIL)
            return BOOLEX_TRUE
        end
        return BOOLEX_FALSE                                    # debugging: compile as normal code
    end
    i1, i2 = _comp_ivar(ci, a1), _comp_ivar(ci, a2)
    if i1 >= 0 && i2 >= 0                                      # Var1 == Var2
        f1, f2 = isFirstVar(ci.used_var, i1), isFirstVar(ci.used_var, i2)
        if f1 || f2
            if (ci.styleCheck & NOEFFECT_CHECK) != 0
                compiler_warning(ci, :eq_vv, T[a1, a2])
            end
            if truePrologFlag(ld, PLFLAG_OPTIMISE)
                skippedVar!(ci, a1)
                skippedVar!(ci, a2)
                Output_0!(ci, i1 == i2 ? I_TRUE : I_FAIL)
                return BOOLEX_TRUE
            end
        end
        f1 && isFirstVarSet!(ci.used_var, i1) && Output_1!(ci, C_VAR, VAROFFSET(i1))
        f2 && isFirstVarSet!(ci.used_var, i2) && Output_1!(ci, C_VAR, VAROFFSET(i2))
        Output_2!(ci, B_EQ_VV, VAROFFSET(i1), VAROFFSET(i2))
        return BOOLEX_TRUE
    end
    if i1 >= 0 && is_portable_constant(ld, a2)                # Var == const
        isFirstVar(ci.used_var, i1) && isFirstVarSet!(ci.used_var, i1) &&
            Output_1!(ci, C_VAR, VAROFFSET(i1))
        Output_2!(ci, B_EQ_VC, VAROFFSET(i1), addLiteral!(ci, a2))
        kind(a2) === SYM && _ci_atom_word!(ci, a2)            # held until the clause has its references
        return BOOLEX_TRUE
    end
    if i2 >= 0 && is_portable_constant(ld, a1)                # const == Var
        isFirstVar(ci.used_var, i2) && isFirstVarSet!(ci.used_var, i2) &&
            Output_1!(ci, C_VAR, VAROFFSET(i2))
        Output_2!(ci, B_EQ_VC, VAROFFSET(i2), addLiteral!(ci, a1))
        kind(a1) === SYM && _ci_atom_word!(ci, a1)            # held until the clause has its references
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE
end

# PORT: pl-comp.c compileBodyNEQ
# DIVERGES: as `compileBodyEQ`'s.
"""
`\\==/2` in a body (pl-comp.c): `B_NEQ_VV`, `B_NEQ_VC`, as `compileBodyEQ`; under `optimise`,
`I_TRUE` for a void side, `I_FAIL`/`I_TRUE` for a first occurrence; `BOOLEX_FALSE`, a call,
otherwise.
"""
function compileBodyNEQ(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    a1, a2 = child(arg, 2), child(arg, 3)
    if _comp_void(ci, a1) || _comp_void(ci, a2)                # Singleton \== ?: always true
        if (ci.styleCheck & NOEFFECT_CHECK) != 0
            compiler_warning(ci, :neq_singleton, T[a1, a2])
        end
        if truePrologFlag(ld, PLFLAG_OPTIMISE)
            skippedVar!(ci, a1)
            skippedVar!(ci, a2)
            Output_0!(ci, I_TRUE)
            return BOOLEX_TRUE
        end
        return BOOLEX_FALSE                                    # debugging: compile as normal code
    end
    i1, i2 = _comp_ivar(ci, a1), _comp_ivar(ci, a2)
    if i1 >= 0 && i2 >= 0                                      # Var1 \== Var2
        f1, f2 = isFirstVar(ci.used_var, i1), isFirstVar(ci.used_var, i2)
        if f1 || f2
            if (ci.styleCheck & NOEFFECT_CHECK) != 0
                compiler_warning(ci, :neq_vv, T[a1, a2])
            end
            if truePrologFlag(ld, PLFLAG_OPTIMISE)
                skippedVar!(ci, a1)
                skippedVar!(ci, a2)
                Output_0!(ci, i1 == i2 ? I_FAIL : I_TRUE)
                return BOOLEX_TRUE
            end
        end
        f1 && isFirstVarSet!(ci.used_var, i1) && Output_1!(ci, C_VAR, VAROFFSET(i1))
        f2 && isFirstVarSet!(ci.used_var, i2) && Output_1!(ci, C_VAR, VAROFFSET(i2))
        Output_2!(ci, B_NEQ_VV, VAROFFSET(i1), VAROFFSET(i2))
        return BOOLEX_TRUE
    end
    if i1 >= 0 && is_portable_constant(ld, a2)                # Var \== const
        isFirstVar(ci.used_var, i1) && isFirstVarSet!(ci.used_var, i1) &&
            Output_1!(ci, C_VAR, VAROFFSET(i1))
        Output_2!(ci, B_NEQ_VC, VAROFFSET(i1), addLiteral!(ci, a2))
        kind(a2) === SYM && _ci_atom_word!(ci, a2)            # held until the clause has its references
        return BOOLEX_TRUE
    end
    if i2 >= 0 && is_portable_constant(ld, a1)                # const \== Var
        isFirstVar(ci.used_var, i2) && isFirstVarSet!(ci.used_var, i2) &&
            Output_1!(ci, C_VAR, VAROFFSET(i2))
        Output_2!(ci, B_NEQ_VC, VAROFFSET(i2), addLiteral!(ci, a1))
        kind(a1) === SYM && _ci_atom_word!(ci, a1)            # held until the clause has its references
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE
end

# PORT: pl-comp.c compileBodyArg3
# DIVERGES: see the section header.
"""
`arg/3` in a body (pl-comp.c): inline — `B_ARG_CF` for `arg(Int, Var, FirstVar)` (a tagged integer),
`B_ARG_VF` for `arg(Var, Var, FirstVar)` (both variables already seen); `BOOLEX_FALSE`, a call, for
any other shape. The integer operand of `B_ARG_CF` is the integer itself as a signed code (`scode`),
as `A_ADD_FC`'s: upstream's TBD (negative, overflow) is the run loop's slow route, a call of `arg/3`.
"""
function compileBodyArg3(ci::compileInfo{T}, arg::T)::boolex_t where {T}
    a1, a2, a3 = child(arg, 2), child(arg, 3), child(arg, 4)  # av[0..2], deRef2
    v3 = _comp_ivar(ci, a3)
    if v3 >= 0 && isFirstVar(ci.used_var, v3)
        v2 = _comp_ivar(ci, a2)
        if v2 >= 0 && !isFirstVar(ci.used_var, v2)
            if isTaggedInt(a1)
                i = int64_value(a1)                            # scode i = (scode)valInt(*a1)
                isFirstVarSet!(ci.used_var, v3)
                Output_3!(ci, B_ARG_CF, reinterpret(code, i), VAROFFSET(v2), VAROFFSET(v3))
                return BOOLEX_TRUE
            end
            v1 = _comp_ivar(ci, a1)
            if v1 >= 0 && !isFirstVar(ci.used_var, v1)
                isFirstVarSet!(ci.used_var, v3)
                Output_3!(ci, B_ARG_VF, VAROFFSET(v1), VAROFFSET(v2), VAROFFSET(v3))
                return BOOLEX_TRUE
            end
        end
    end
    return BOOLEX_FALSE
end

# PORT: pl-comp.c compileBodyCallContinuation
# (pl-comp.c:4703-4718 at the pin; since LB4 b2 the instruction is emitted, its run is CONT1's)
"`\$call_continuation/1` in a body (pl-comp.c): `I_CALLCONT` on a variable already seen."
function compileBodyCallContinuation(ci::compileInfo{T}, arg::T)::boolex_t where {T}
    i1 = _comp_ivar(ci, child(arg, 2))                         # a1 = argTermP(*arg, 0); deRef(a1)
    if i1 >= 0 && !isFirstVar(ci.used_var, i1)
        Output_1!(ci, I_CALLCONT, VAROFFSET(i1))
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE
end

# PORT: pl-comp.c compileBodyShift
# (pl-comp.c:4720-4735 at the pin; since LB4 b2 the instruction is emitted, its run is CONT1's)
"""
`\$shift/1` (`for_copy` false) or `\$shift_for_copy/1` (true) in a body (pl-comp.c): `I_SHIFT` or
`I_SHIFTCP` on a variable already seen.
"""
function compileBodyShift(ci::compileInfo{T}, arg::T, for_copy::Bool)::boolex_t where {T}
    i1 = _comp_ivar(ci, child(arg, 2))                         # a1 = argTermP(*arg, 0); deRef(a1)
    if i1 >= 0 && !isFirstVar(ci.used_var, i1)
        Output_1!(ci, for_copy ? I_SHIFTCP : I_SHIFT, VAROFFSET(i1))
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE
end

# PORT: pl-comp.c compileSimpleAddition
# DIVERGES: the integer operand is a literal, as every literal operand is (src/pl-vmi.jl). The
# clause's terms are resolved (no bindings at compile time), so `deRef` has nothing to do.
"""
`NewVar is Var +/- SmallInt` (pl-comp.c): `A_ADD_FC`, the sum's arguments swapped for `+`; false for
any other shape, which then compiles as a call.
"""
function compileSimpleAddition(
    ld::PL_local_data{T}, names::SubClauseNames, sc::T, ci::compileInfo{T}
)::Bool where {T}
    a = child(sc, 2)                                           # argTermP(*sc, 0)
    rvar = isFirstVarP(ci, a)
    if rvar >= 0                                               # NewVar is ?
        e = child(sc, 3)                                       # a++; deRef(a)
        neg = false
        if _has_functor(e, names.atom_plus, 2) ||
            (neg = _has_functor(e, names.atom_minus, 2))
            a1, a2 = child(e, 2), child(e, 3)
            swapped = 0
            while swapped < 2
                swapped += 1
                vi = kind(a1) === VAR ? isIndexedVarTerm(ci, a1) : -1
                if vi >= 0 && !isFirstVar(ci.used_var, vi) &&
                    number_kind(a2) === NUM_INTEGER && integer_is_int64(a2) &&
                    is_portable_smallint(ld, int64_value(a2))
                    i = int64_value(a2)
                    neg && (i = -i)                            # tagged int: cannot overflow
                    isFirstVarSet!(ci.used_var, rvar)
                    Output_3!(
                        ci, A_ADD_FC, VAROFFSET(rvar), VAROFFSET(vi),
                        reinterpret(code, i)                   # the integer itself (L1d step 4)
                    )
                    return true
                end
                neg && break                                   # do not swap X is 10 - Y
                a1, a2 = a2, a1
            end
        end
    end
    return false
end

# ── arithmetic compiled inline, under the `optimise` flag (pl-comp.c, `#if O_COMPILE_ARITH`) ────
# ORIGINAL: the error `type_error(expected, culprit)` the arithmetic compiler raises, with the message `msg`
# (upstream: `PL_error(NULL, 0, msg, ERR_TYPE, ATOM_<expected>, pushWordAsTermRef(arg))`); the culprit is a
# new term reference (`_target_culprit`). Returns false.
"`type_error(expected, culprit)` raised with message `msg` for a term of the clause; false."
function _arith_type_error!(
    ld::PL_local_data{T}, ci::compileInfo{T}, msg::String, expected::Symbol, culprit::T
)::Bool where {T}
    PL_error(
        ld, "", 0, msg, ERR_TYPE, mk_sym(T, expected), _target_culprit(ld, ci, culprit)
    )
    return false
end

# PORT: pl-comp.c arithVarOffset
# DIVERGES: returns `(rc, offset)` where upstream returns `rc` and writes `*offp`: rc is 1 (true: the
# variable's frame offset), 0 (false: not a variable) or -1 (an error raised). The term is not
# dereferenced (a clause's terms are resolved); `resetVars()` has nothing to reset (no marks in the term).
"""
The frame offset of `arg` when it is a clause variable that may be read in arithmetic (a head variable, or
one already seen), as `(1, offset)`; `(0, 0)` for a term that is no variable; `(-1, 0)` after raising
`type_error(evaluable, Var)` for a void or a first-occurrence variable (pl-comp.c).
"""
function arithVarOffset(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::Tuple{Int, Int} where {T}
    if kind(arg) === VAR
        index = isIndexedVarTerm(ci, arg)
        if index >= 0
            first = isFirstVarSet!(ci.used_var, index)
            if index < ci.arity || !first              # shared in the head or not first
                return (1, index)
            end
        end
        if index >= 0 || _comp_void(ci, arg)           # an unseen variable, or a void one
            _arith_type_error!(
                ld, ci, "Unbound variable in arithmetic expression", :evaluable, arg
            )
            return (-1, 0)
        end
    end
    return (0, 0)
end

# Ported from pl-arith.c `arithChar`, as `_arith_char`.
# DIVERGES: on a term (the compiler's), not a word; the culprit is a new term reference.
"The character code `[X]`'s `X` stands for (pl-arith.c `arithChar`); -1 after raising `type_error(character, X)`."
function _arith_char(ld::PL_local_data{T}, ci::compileInfo{T}, x::T)::Int where {T}
    if kind(x) === GND && _gnd_code(x, A_BODY) in (B_SMALLINT, B_PTRINT) # isTaggedInt(*p)
        chr = int64_value(x)
        0 <= chr <= 0x10ffff && return Int(chr)                # VALID_CODE_POINT(chr)
    elseif kind(x) === SYM                                     # isAtom(*p)
        chr = charCode(x)
        chr >= 0 && return chr
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :character), _target_culprit(ld, ci, x))
    return -1                                                  # EOF
end

# Ported from pl-arith.c `getCharExpression`, as `_arith_char_constant`.
# DIVERGES: on a term: a one-character string through `getCharExpression` (pl-arith.jl), `[X]` here
# (`getCharExpression_cells` is the run-time twin on cells).
"The character code of the string or `[X]` that `arg` is (pl-arith.c); -1 after raising."
function _arith_char_constant(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T
)::Int where {T}
    if _is_pair(ci.gd, arg)                                    # TAG_COMPOUND
        chr = _arith_char(ld, ci, child(arg, 2))               # arithChar(argTermP(w, 0))
        chr == -1 && return -1
        if !_is_nil(ci.gd, child(arg, 3))                    # isNil(*a)
            _arith_type_error!(ld, ci, "\"x\" must hold one character", :character, arg)
            return -1
        end
        return chr
    end
    n = number()
    getCharExpression(ld, arg, n) || return -1                 # TAG_STRING
    return Int(n.i)
end

# PORT: pl-comp.c arithCompilable
# DIVERGES: the terms are resolved (no `deRef`) and the stack is a `Vector`, so there is no `outOfCore`; `canBind` is `kind(x) === VAR`.
"""
Whether the arithmetic goal `arg` can be compiled (pl-comp.c): not when it contains a "char" list `[X]` whose
element or tail is unbound at compile time, as in `[C] =:= 0'a`. Such a list is evaluated at run time. As this
must be decided before any code is emitted, the expression is scanned first, iteratively: it may be deep.
"""
function arithCompilable(gd::PL_global_data{T}, arg::T)::Bool where {T}
    stack = T[]
    while true
        if kind(arg) === EXPR                                  # isTerm(*arg)
            if _is_pair(gd, arg)                               # fdef == FUNCTOR_dot2
                if kind(child(arg, 2)) === VAR || kind(child(arg, 3)) === VAR   # canBind(*h) || canBind(*t)
                    return false
                end
            else
                for i in 2:nchildren(arg)
                    push!(stack, child(arg, i))
                end
            end
        end
        isempty(stack) && return true
        arg = pop!(stack)
    end
end

# PORT: pl-comp.c compileArithCmpVar
# DIVERGES: the terms are resolved: no `deRef`; `(scode)i == i` always holds (a code word has 64 bits).
"""
Compile `Var1 <cmp> Var2` and `Var <cmp> SmallInt` as `A_CMP_VV` and `A_CMP_VI` (pl-comp.c): 1 when compiled,
0 when not, -1 on an error.
"""
function compileArithCmpVar!(
    ld::PL_local_data{T}, ci::compileInfo{T}, arg::T, cmp::Int
)::Int where {T}
    a1 = child(arg, 2)
    a2 = child(arg, 3)
    rc, i1 = arithVarOffset(ld, ci, a1)
    rc == 1 || return rc
    rc, i2 = arithVarOffset(ld, ci, a2)
    if rc == 1
        Output_3!(ci, A_CMP_VV, code(cmp), VAROFFSET(i1), VAROFFSET(i2))
        return 1
    end
    rc < 0 && return rc
    if kind(a2) === GND && _gnd_code(a2, A_BODY) in (B_SMALLINT, B_PTRINT) # isTaggedInt(*a2)
        Output_3!(
            ci, A_CMP_VI, code(cmp), VAROFFSET(i1), reinterpret(code, int64_value(a2))
        )
        return 1
    end
    return 0
end

# PORT: pl-comp.c compileArith
# DIVERGES: a clause's terms are resolved: no `deRef`, the arguments are `child`ren after the head. An
# error raised by `PL_error` is `BOOLEX_FALSE`, as upstream's `fail`/`rc`.
"""
Compile the arithmetic comparison or `is/2` goal `arg` inline (pl-comp.c): `A_ENTER`, the operands as
`compileArithArgument!` compiles them, then the comparison's instruction (`compileArithCmpVar!` first: a variable
against a variable or a small integer is one instruction); `is/2` compiles its left side
as an argument and ends in `A_IS`, or in `A_FIRSTVAR_IS` when that side is a first-occurrence variable
(the `B_FIRSTVAR` instruction is taken back). Called under the `optimise` flag, for a goal that is not
local (pl-comp.c `compileSubClause`).
"""
function compileArith!(
    ld::PL_local_data{T}, names::SubClauseNames, ci::compileInfo{T}, arg::T
)::boolex_t where {T}
    name = sym_key(child(arg, 1))
    a_func = code(0)
    cmp = 0
    if name == names.atom_ar_equals
        a_func = A_EQ                                          # =:=
        cmp = EQ
    elseif name == names.atom_ar_not_equal
        a_func = A_NE                                          # =\=
        cmp = NE
    elseif name == names.atom_smaller
        a_func = A_LT                                          # <
        cmp = LT
    elseif name == names.atom_larger
        a_func = A_GT                                          # >
        cmp = GT
    elseif name == names.atom_smaller_equal
        a_func = A_LE                                          # =<
        cmp = LE
    elseif name == names.atom_larger_equal
        a_func = A_GE                                          # >=
        cmp = GE
    elseif name == names.atom_is                               # is
        tc_a1 = PC(ci)
        rc = compileArgument!(ci, child(arg, 2), A_BODY)
        rc || return BOOLEX_FALSE
        if PC(ci) == tc_a1 + 2 && ci.codes[tc_a1 + 1] == B_FIRSTVAR
            isvar = ci.codes[tc_a1 + 2]
            resize!(ci.codes, tc_a1)                           # seekBuffer(&ci->codes, tc_a1, code)
        else
            isvar = code(0)
        end
        Output_0!(ci, A_ENTER)
        compileArithArgument!(ld, names, ci, child(arg, 3)) || return BOOLEX_FALSE
        if isvar != 0
            Output_1!(ci, A_FIRSTVAR_IS, isvar)
        else
            Output_0!(ci, A_IS)
        end
        return BOOLEX_TRUE
    else
        error("compileArith!: not an arithmetic goal")         # assert(0): see registerArithFunctors()
    end

    rc = compileArithCmpVar!(ld, ci, arg, cmp)
    rc != 0 && return rc > 0 ? BOOLEX_TRUE : BOOLEX_FALSE
    Output_0!(ci, A_ENTER)
    if !compileArithArgument!(ld, names, ci, child(arg, 2)) ||
        !compileArithArgument!(ld, names, ci, child(arg, 3))
        return BOOLEX_FALSE
    end
    Output_0!(ci, a_func)
    return BOOLEX_TRUE
end

# PORT: pl-comp.c aa_frame
"A pending function application of `compileArithArgument!` (pl-comp.c `aa_frame`)."
mutable struct aa_frame{T}
    parent::T           # the compound being compiled
    next_idx::Int       # next operand (0-based, decremented: right to left)
    remaining::Int      # operands still to compile, incl. the current one
    is_plus::Bool       # FUNCTOR_plus2: ends in A_ADD
    is_star::Bool       # FUNCTOR_star2: ends in A_MUL
    func_index::Int     # indexArithFunction(fdef)
    ar::Int             # total arity (for the A_FUNCn switch)
    ignore_error::Bool  # true for roundtoward2's lone operand
end

# PORT: pl-comp.c compileArithArgument
# DIVERGES: the operands are terms of the clause, resolved: no `deRef`; an integer that is not inline
# is `A_MPZ` with a literal operand (the value as a term, as `B_MPZ`'s), a float `A_DOUBLE` with a literal,
# a rational `A_MPQ`; `A_INTEGERW` is not emitted (`CODES_PER_WORD` is 1 here: `A_INTEGER` takes the whole
# integer). A function name is looked up by its key and arity (`indexArithFunction`). The stack in pieces
# is a `Vector`. `ignore_error` is kept as upstream has it, but no failed operand reaches it: every failure leaves through `exit`, as upstream's
# (probed at the pin: `roundtoward(nofunc(1), M)` is refused with the error, no clause is added).
"""
Compile the arithmetic expression `arg0` to instructions that push its value on the arithmetic stack
(pl-comp.c): a number its `A_INTEGER`/`A_MPZ`/`A_MPQ`/`A_DOUBLE`, a variable `A_VAR0..2`/`A_VAR`, a
function its operands (right to left) then `A_ADD`, `A_MUL` or `A_FUNC0/1/2/A_FUNC`; `roundtoward(E, Mode)`
emits `A_ROUNDTOWARDS_A`/`A_ROUNDTOWARDS_V` first. False after raising an error.
"""
function compileArithArgument!(
    ld::PL_local_data{T}, names::SubClauseNames, ci::compileInfo{T}, arg0::T
)::Bool where {T}
    stack = aa_frame{T}[]
    arg = arg0
    rc = false
    index = 0
    off = 2
    ar = 0
    frame = aa_frame{T}(arg0, 0, 0, false, false, 0, 0, false)

    @label next_arg
    k = kind(arg)
    if k === GND
        nk = number_kind(arg)
        if nk === NUM_INTEGER || nk === NUM_RATIONAL           # isRational(*arg)
            if _gnd_code(arg, A_BODY) in (B_SMALLINT, B_PTRINT) # isInlineInt(*arg)
                Output_1!(ci, A_INTEGER, reinterpret(code, int64_value(arg)))
            else
                Output_1!(                                     # output_indirect(ci, op, ...)
                    ci, nk === NUM_RATIONAL ? A_MPQ : A_MPZ, addLiteral!(ci, arg)
                )
            end
            rc = true
            @goto resume
        elseif nk === NUM_FLOAT                                # isFloat(*arg)
            Output_1!(ci, A_DOUBLE, addLiteral!(ci, arg))
            rc = true
            @goto resume
        elseif nk === NUM_STRING                               # isString(*arg)
            @goto case_char_constant
        end
        _arith_type_error!(ld, ci, "", :evaluable, arg)        # a value with no arithmetic meaning
        rc = false
        @goto exit
    elseif k === VAR
        vrc, index = arithVarOffset(ld, ci, arg)
        if vrc == 1
            if index < 3
                Output_0!(ci, A_VAR0 + code(index))
            else
                Output_1!(ci, A_VAR, VAROFFSET(index))
            end
            rc = true
            @goto resume
        end
        vrc == 0 && _arith_type_error!(ld, ci, "", :evaluable, arg)    # an attributed variable: no function
        rc = false                                             # vrc < 0: the error is raised
        @goto exit
    end

    # callable (function)
    if k === SYM && !is_reserved_symbol(arg) && !is_blob(arg)  # isTextAtom(*arg)
        fname = sym_key(arg)
        ar = 0
        off = 2
    elseif k === EXPR
        off, ar = _comp_shape(arg)
        if off != 2                                            # `$expr/n`: no function by that name
            _arith_type_error!(ld, ci, "No such arithmetic function", :evaluable, arg)
            rc = false
            @goto exit
        end
        if _is_pair(ci.gd, arg)                                # fdef == FUNCTOR_dot2: "char"
            @goto case_char_constant
        end
        fname = sym_key(child(arg, 1))
    else
        _arith_type_error!(ld, ci, "", :evaluable, arg)
        rc = false
        @goto exit
    end

    index = indexArithFunction(T, fname, ar)
    if index < 0
        _arith_type_error!(ld, ci, "No such arithmetic function", :evaluable, arg)
        rc = false
        @goto exit
    end

    if fname == names.atom_roundtoward && ar == 2              # FUNCTOR_roundtoward2
        m = child(arg, 3)                                      # deRef2(a+1, m)
        mode = kind(m) === SYM ? atom_to_rounding(T, m) : 0
        if mode != 0
            Output_1!(ci, A_ROUNDTOWARDS_A, code(mode))
        else
            vrc, vindex = arithVarOffset(ld, ci, m)
            if vrc == 1
                Output_1!(ci, A_ROUNDTOWARDS_V, VAROFFSET(vindex))
            elseif vrc < 0
                rc = false
                @goto exit
            elseif kind(m) === SYM                             # isAtom(*m)
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :round), _target_culprit(ld, ci, m))
                rc = false
                @goto exit
            else
                PL_error(ld, ERR_TYPE, mk_sym(T, :atom), _target_culprit(ld, ci, m))
                rc = false
                @goto exit
            end
        end
        # recurse on args[0] only
        push!(stack, aa_frame{T}(arg, 0, 1, false, false, index, ar, true))
        arg = child(arg, 2)
        @goto next_arg
    end

    if ar > 0
        push!(                                                 # right-to-left over all args
            stack,
            aa_frame{T}(
                arg, ar - 1, ar, fname == names.atom_plus && ar == 2,
                fname == names.atom_star && ar == 2, index, ar, false
            )
        )
        arg = child(arg, 2 + ar - 1)
        @goto next_arg
    end

    # ar == 0: no operands; emit the nullary function directly.
    Output_1!(ci, A_FUNC0, code(index))
    rc = true
    @goto resume

    @label case_char_constant
    chr = _arith_char_constant(ld, ci, arg)
    if chr == -1
        rc = false
        @goto exit
    end
    Output_1!(ci, A_INTEGER, reinterpret(code, Int64(chr)))
    rc = true
    @goto resume

    @label resume
    isempty(stack) && return rc                                # stack empty: return rc
    frame = pop!(stack)
    if !rc && !frame.ignore_error
        @goto exit
    end
    frame.remaining -= 1
    if frame.remaining > 0
        frame.next_idx -= 1
        push!(stack, frame)
        arg = child(frame.parent, 2 + frame.next_idx)
        @goto next_arg
    end

    # All operands compiled; emit the operator.
    if frame.is_plus
        Output_0!(ci, A_ADD)
    elseif frame.is_star
        Output_0!(ci, A_MUL)
    else
        if frame.ar == 0
            Output_1!(ci, A_FUNC0, code(frame.func_index))
        elseif frame.ar == 1
            Output_1!(ci, A_FUNC1, code(frame.func_index))
        elseif frame.ar == 2
            Output_1!(ci, A_FUNC2, code(frame.func_index))
        else
            Output_2!(ci, A_FUNC, code(frame.func_index), code(frame.ar))
        end
    end
    rc = true
    @goto resume

    @label exit
    return rc
end

# PORT: pl-comp.c compileSubClause
# DIVERGES: plain goals and `!` (`I_CUT`, or a local cut's instruction where `ci.cut` is set; user,
# 2026-10-05: the cut's COMPILE side with the body compiler, its execution since V6a). The meta-call (a
# variable goal → `I_CALL1`, `call/N` → `I_CALL1`/`I_CALLN`) as upstream compiles it, since V9e-1. The
# reserved atoms are compiled inline as upstream compiles them: `true` and `fail` (since V9a), `$catch`
# and `$` (V9f), `$call_cleanup` (V9g), `$reset`, `$cut` and `$yield` (LB4 b2, audit D-0363 item 2;
# their keys are looked up in the branch, as `SubClauseNames` has no field for them). O_COMPILE_IS's
# functors (since V6b2) and is/2 (since V8) are compiled as upstream decides, by upstream's own
# compilers in upstream's order: inline where upstream emits an instruction, and a call wherever
# upstream falls back to one. The names are the global data's (`subclause_names`). The
# call operand indexes the clause's procedure table (since V1). Since MOD3a the COLON CONTEXT
# (pl-comp.c:3443-3465, 3568-3575, 3594-3632 at the pin): a variable goal, and any goal under a
# variable module (`TM_VAR`), is meta-called as `Module:Goal` (`B_FUNCTOR :/2`, the module pushed, the
# goal, `B_POP`, `I_CALL1`); `call/N` is compiled inline only with no context; a goal of another
# module than the clause's is `I_CALLM`/`I_DEPARTM` (no LCO), of the clause's own `I_CALL`/`I_DEPART`.
# Since MOD3b the AT CONTEXT (`Goal@Module`, `O_CALL_AT_MODULE`; the same lines): a meta-called goal is
# wrapped as `Goal@Module` (`B_FUNCTOR @/2` first, the module pushed after the goal, `B_POP`); `call/N`
# is compiled inline only with no at context either; under an at context every goal is
# `I_CALLATM`/`I_DEPARTATM` (a module) or `I_CALLATMV`/`I_DEPARTATMV` (a variable), their first operand
# the goal's module or 0 for the clause's (no LCO).
"""
Compile body goal `arg` as a call with `call` — `I_CALL`, or `I_DEPART` for the clause's last goal,
then last-call-optimised (`lco!`) — after its arguments (pl-comp.c). Returns `BOOLEX_TRUE`, or
`NOT_CALLABLE`/`MAX_ARITY_OVERFLOW` as upstream does.
"""
function compileSubClause!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ci::compileInfo{T}, arg::T, call::code
)::boolex_t where {T}
    names = gd.subclause_names
    k = kind(arg)
    off, ar = 2, 0
    is_call = false                                            # fdef->name == ATOM_call
    if k === VAR
        if isIndexedVarTerm(ci, arg) >= 0                      # a non-void variable: I_CALL1
            @goto metacall
        end
        return NOT_CALLABLE                                    # a void goal
    elseif k === EXPR
        off, ar = _comp_shape(arg)
        ar > MAXARITY && return MAX_ARITY_OVERFLOW
        off == 2 || return NOT_CALLABLE                        # `$expr/n`: no text name
        h = child(arg, 1)
        # !isTextAtom(fdef->name) && fdef->name != ATOM_nil
        (is_reserved_symbol(h) && !is_nil(h) || is_blob(h)) && return NOT_CALLABLE
        name = sym_key(h)
        is_call = name == names.atom_call
        # ison(fdef, ARITH_F) && !ci->islocal (c:3474-3482)
        if !ci.islocal && (name, ar) in names.arith_functors
            if name == names.atom_is && compileSimpleAddition(ld, names, arg, ci)
                return BOOLEX_TRUE
            end
            # O_COMPILE_ARITH: under `optimise` the goal is compiled inline (`compileArith`)
            truePrologFlag(ld, PLFLAG_OPTIMISE) && arithCompilable(ci.gd, arg) &&
                return compileArith!(ld, names, ci, arg)
        end
        # O_COMPILE_IS (c:3484-3519), `!ci->islocal`: upstream's chain, in its order; a `false` falls
        # through to the call below; a goal clause calls them all
        rc = BOOLEX_FALSE
        if ci.islocal
            # (no inline compilation in a goal clause)
        elseif ar == 2 && name == names.atom_equals            # FUNCTOR_equals2
            rc = compileBodyUnify(ld, ci, arg)
        elseif ar == 2 && name == names.atom_strict_equal      # FUNCTOR_strict_equal2
            rc = compileBodyEQ(ld, ci, arg)
        elseif ar == 2 && name == names.atom_not_strict_equal  # FUNCTOR_not_strict_equal2
            rc = compileBodyNEQ(ld, ci, arg)
        elseif ar == 1 && name == names.atom_var               # FUNCTOR_var1
            rc = compileBodyVar1(ld, ci, arg)
        elseif ar == 1 && name == names.atom_nonvar            # FUNCTOR_nonvar1
            rc = compileBodyNonVar1(ld, ci, arg)
        elseif ar == 1 &&
            (rc = compileBodyTypeTest(ld, names, name, ci, arg)) != BOOLEX_FALSE
            return rc
        elseif ar == 1 && name == names.atom_dcall_continuation  # FUNCTOR_dcall_continuation1
            rc = compileBodyCallContinuation(ci, arg)
        elseif ar == 1 && name == names.atom_dshift            # FUNCTOR_dshift1
            rc = compileBodyShift(ci, arg, false)
        elseif ar == 1 && name == names.atom_dshift_for_copy   # FUNCTOR_dshift_for_copy1
            rc = compileBodyShift(ci, arg, true)
        elseif ar == 3 && name == names.atom_arg               # FUNCTOR_arg3
            rc = compileBodyArg3(ci, arg)
        end
        rc == BOOLEX_FALSE || return rc
    elseif k === SYM && !is_reserved_symbol(arg) && !is_blob(arg)  # isTextAtom(*arg)
        if sym_key(arg) == names.atom_cut                      # ATOM_cut
            if ci.cut.var != 0                                 # local cut for \+
                Output_1!(ci, ci.cut.instruction, code(ci.cut.var))
            else
                Output_0!(ci, I_CUT)
            end
            return BOOLEX_TRUE
        end
        if sym_key(arg) == names.atom_true                     # ATOM_true
            Output_0!(ci, I_TRUE)
            return BOOLEX_TRUE
        elseif sym_key(arg) == names.atom_fail                 # ATOM_fail
            Output_0!(ci, I_FAIL)
            return BOOLEX_TRUE
        elseif sym_key(arg) == names.atom_dcatch               # ATOM_dcatch: $catch (since V9f)
            Output_0!(ci, I_CATCH)
            Output_0!(ci, I_EXITCATCH)
            return BOOLEX_TRUE
        elseif sym_key(arg) == names.atom_dollar               # ATOM_dollar: $ (since V9f)
            Output_0!(ci, I_DET)
            return BOOLEX_TRUE
        elseif sym_key(arg) == names.atom_dcall_cleanup        # $call_cleanup (since V9g)
            Output_0!(ci, I_CALLCLEANUP)
            Output_0!(ci, I_EXITCLEANUP)
            return BOOLEX_TRUE
        elseif sym_key(arg) in names.reserved_atoms            # $reset, $cut, $yield (LB4 b2)
            if sym_key(arg) == _name_key(T, "\$reset")         # ATOM_dreset: $reset
                Output_0!(ci, I_RESET)
                Output_0!(ci, I_EXITRESET)
            elseif sym_key(arg) == _name_key(T, "\$cut")       # ATOM_dcut: $cut
                Output_0!(ci, I_CUTCHP)
            else                                               # ATOM_dyield: $yield
                @assert sym_key(arg) == _name_key(T, "\$yield")
                Output_0!(ci, I_YIELD)
            end
            return BOOLEX_TRUE
        end
    else
        return NOT_CALLABLE
    end
    # Var:Goal call. Handle using meta-calls (c:3574-3575)
    ci.colon_context.type == TM_VAR && @goto metacall
    pc0 = PC(ci)
    for i in 0:(ar - 1)                                        # term: there are arguments
        compileArgument!(ci, _comp_arg(arg, off, i), A_BODY)
    end
    if is_call && ci.colon_context.type == TM_NONE && ci.at_context.type == TM_NONE
        if ar == 1
            Output_0!(ci, I_CALL1)
        else
            Output_1!(ci, I_CALLN, (ar - 1) % code)              # (code)(fdef->arity - 1): -1 for call()
        end
        return BOOLEX_TRUE
    end
    # tm = (ci->colon_context.type == TM_MODULE ? ci->colon_context.module : ci->module)
    tm = if ci.colon_context.type == TM_MODULE
        gd.modules[ci.colon_context.module_]
    else
        ci.module_
    end
    if ci.islocal                                              # see release_compile_procs() (SYNC: 11.1.0 ff01f74d8)
        proc = lookupBodyProcedure(gd, arg, tm)
    else
        pname, par = _body_functor(T, arg)
        par < 0 && throw(CallableTypeError{T}(arg))
        proc = lookupBodyProcedureRef(gd, ld, pname, par, tm)
        push!(ci.procs, proc)                                  # addBuffer(&ci->procs, proc, Procedure)
    end
    if ci.at_context.type != TM_NONE                           # (O_CALL_AT_MODULE, MOD3b)
        ctm = tm === ci.module_ ? code(0) : code(tm.index)     # (tm==ci->module) ? (code)0 : ptr2code(tm)
        if ci.at_context.type == TM_MODULE                     # Module cm = ci->at_context.module
            Output_3!(
                ci, callatm(call), ctm, code(ci.at_context.module_), addProcedure!(ci, proc)
            )
        else                                                   # int idx = ci->at_context.var_index
            Output_3!(
                ci, callatmv(call), ctm, VAROFFSET(ci.at_context.var_index),
                addProcedure!(ci, proc)
            )
        end
    elseif tm === ci.module_                                   # if ( tm == ci->module )
        Output_1!(ci, call, addProcedure!(ci, proc))
        if call == I_DEPART && !ci.islocal                     # && ci->procedure (NULL: islocal)
            lco!(ci, pc0)
        end
    else                                                       # Output_2(ci, mcall(call), …)
        Output_2!(ci, mcall(call), code(tm.index), addProcedure!(ci, proc))
    end
    return BOOLEX_TRUE

    # metacall: (c:3443-3465)
    @label metacall
    if ci.at_context.type != TM_NONE                           # (O_CALL_AT_MODULE, MOD3b)
        Output_1!(ci, B_FUNCTOR, _at_functor_operand(ci))      # Output_1(ci, B_FUNCTOR, FUNCTOR_at_sign2)
    end
    if ci.colon_context.type != TM_NONE
        Output_1!(ci, B_FUNCTOR, _colon_functor_operand(ci))   # Output_1(ci, B_FUNCTOR, FUNCTOR_colon2)
        pushTargetModule!(ci, ci.colon_context)
        compileArgument!(ci, arg, A_BODY | A_RIGHT | A_NOARGVAR)
        Output_0!(ci, B_POP)
    else
        compileArgument!(ci, arg, A_BODY | A_NOARGVAR)
    end
    if ci.at_context.type != TM_NONE                           # (O_CALL_AT_MODULE, MOD3b)
        pushTargetModule!(ci, ci.at_context)
        Output_0!(ci, B_POP)
    end
    Output_0!(ci, I_CALL1)
    return BOOLEX_TRUE
end

# PORT: pl-comp.c mcall
"The module-qualified form of call instruction `call`: `I_CALLM` for `I_CALL`, `I_DEPARTM` for `I_DEPART` (pl-comp.c; MOD3a)."
function mcall(call::code)::code
    call == I_CALL && return I_CALLM
    call == I_DEPART && return I_DEPARTM
    @assert false "mcall: $(codeTable(call).name)"              # default: assert(0)
    return code(0)
end

# PORT: pl-comp.c callatm
"The `Goal@Module` form of call instruction `call`: `I_CALLATM` for `I_CALL`, `I_DEPARTATM` for `I_DEPART` (pl-comp.c; MOD3b)."
function callatm(call::code)::code
    call == I_CALL && return I_CALLATM
    call == I_DEPART && return I_DEPARTATM
    @assert false "callatm: $(codeTable(call).name)"            # default: assert(0)
    return code(0)
end

# PORT: pl-comp.c callatmv
"The `Goal@Var` form of call instruction `call`: `I_CALLATMV` for `I_CALL`, `I_DEPARTATMV` for `I_DEPART` (pl-comp.c; MOD3b)."
function callatmv(call::code)::code
    call == I_CALL && return I_CALLATMV
    call == I_DEPART && return I_DEPARTATMV
    @assert false "callatmv: $(codeTable(call).name)"           # default: assert(0)
    return code(0)
end

# ORIGINAL (MOD3a): the `B_FUNCTOR` operand of `FUNCTOR_colon2` — upstream's operand IS the functor
# word; here the packed operand of the literal `:` and the functor's index (`functor_operand`, L1c).
"The packed `B_FUNCTOR` operand of `:/2` for the clause `ci` compiles (MOD3a)."
function _colon_functor_operand(ci::compileInfo{T})::code where {T}
    c = mk_sym(T, :(:))
    lit = addLiteral!(ci, c)
    w = _uncounted_atom_word!(ci.gd.atoms, ci.gd.atom_symbols, c, ci.ld)
    f = lookupFunctorDef(ci.gd.functors, w, 2)
    return functor_operand(lit, 2, f)
end

# ORIGINAL (MOD3b): the `B_FUNCTOR` operand of `FUNCTOR_at_sign2`, as `_colon_functor_operand`'s.
"The packed `B_FUNCTOR` operand of `@/2` for the clause `ci` compiles (MOD3b)."
function _at_functor_operand(ci::compileInfo{T})::code where {T}
    c = mk_sym(T, Symbol("@"))
    lit = addLiteral!(ci, c)
    w = _uncounted_atom_word!(ci.gd.atoms, ci.gd.atom_symbols, c, ci.ld)
    f = lookupFunctorDef(ci.gd.functors, w, 2)
    return functor_operand(lit, 2, f)
end

# PORT: pl-comp.c c_var_state
"The run of `C_VAR`s `balanceVars` is collecting (pl-comp.c): `count` slots from offset `at`."
struct c_var_state
    at::Int
    count::Int
end

# PORT: pl-comp.c c_var
# DIVERGES: returns the new state, where upstream updates it through a pointer.
"""
Add the slot at offset `at` to the run `s`, emitting the run collected so far when `at` does not
continue it (pl-comp.c): `C_VAR` for one slot, `C_VAR_N` for more. As upstream, a slot continues a
run only when it follows the run's FIRST slot, so a run is at most two slots.
"""
function c_var(s::c_var_state, at::Int, ci::compileInfo)::c_var_state
    if s.count == 0
        return c_var_state(at, 1)
    elseif at == s.at + 1
        return c_var_state(s.at, s.count + 1)
    else
        if s.count == 1
            Output_1!(ci, C_VAR, code(s.at))
        else
            Output_2!(ci, C_VAR_N, code(s.at), code(s.count))
        end
        return c_var_state(at, 1)
    end
end

# PORT: pl-comp.c balanceVars
"""
Emit `C_VAR` for every variable that is uninitialised in `valt1` and initialised in `valt2`
(pl-comp.c): after both branches of a disjunction the same slots hold a value. Returns how many.
"""
function balanceVars(valt1::BitVector, valt2::BitVector, ci::compileInfo)::Int
    done = 0
    vstate = c_var_state(0, 0)
    for n in 0:(length(ci.used_var) - 1)                       # vartablesize
        if !valt1[n + 1] && valt2[n + 1]                       # ~(*p1) & *p2
            vstate = c_var(vstate, Int(VAROFFSET(n)), ci)
            done += 1
        end
    end
    if vstate.count != 0
        c_var(vstate, 0, ci)
    end
    return done
end

# PORT: pl-comp.c orVars
"Mark in `valt1` every variable marked in `valt2` (pl-comp.c)."
function orVars(valt1::BitVector, valt2::BitVector)::Nothing
    valt1 .|= valt2
    return nothing
end

# PORT: pl-comp.c setVars
# DIVERGES: the pending arguments are a Vector where upstream uses a segstack.
"Mark in `vt` every clause variable that appears in `t` (pl-comp.c)."
function setVars(ci::compileInfo{T}, t::T, vt::BitVector)::Nothing where {T}
    stack = T[]
    while true
        if kind(t) === VAR
            index = isIndexedVarTerm(ci, t)
            index >= 0 && isFirstVarSet!(vt, index)
        elseif kind(t) === EXPR
            n = nchildren(t)
            if n > 0
                for i in n:-1:2                                # the head is child 1
                    push!(stack, child(t, i))
                end
                t = child(t, 1)
                continue
            end
        end
        isempty(stack) && break
        t = pop!(stack)
    end
    return nothing
end

# PORT: pl-comp.c copyVarTable
"Make `to` a copy of `from` (pl-comp.c)."
function copyVarTable(to::BitVector, from::BitVector)::BitVector
    copyto!(to, from)
    return to
end

# PORT: pl-comp.c cb_kind
"What `compileBody` resumes with when a sub-compilation ends (pl-comp.c)."
@enum cb_kind::UInt8 begin
    CB_COMMA_RHS            # (A, B): compile B after A
    CB_SEMI_A               # (A ; B): resume after A
    CB_SEMI_B               # (A ; B): resume after B
    CB_ITE_COND             # (A -> B ; C): resume after A
    CB_ITE_THEN             # (A -> B ; C): resume after B
    CB_ITE_ELSE             # (A -> B ; C): resume after C
    CB_IT_COND              # (A -> B): resume after A
    CB_IT_THEN              # (A -> B): resume after B
    CB_NOT_INNER            # (\+ A) / ($ A): resume after A
    CB_COLON                # (M:G): restore colon_context (MOD3a)
    CB_ATSIGN               # (G@M): restore at_context (MOD3b)
end

# PORT: pl-comp.c cb_frame
# DIVERGES: the fields of every control construct (`,`, `;`, `->`, `*->`, `\+`, `$`, and
# since MOD3a `:`'s `tmsave`, the LAST field: a frame of another construct gets `TM_NONE` through the
# eleven-field constructor). The three variable tables are ONE tuple of three (`nothing` where upstream
# leaves them unset or NULL; `\+` and `$` use the first, `vsave`, alone), so a frame is a flat value.
# DIVERGES (SYNC 10.1.21): upstream adds `int ntables` ("# var tables allocated on vtstack": 3 for `;`, 1 for `\+`/`$`, 0 when
# `ci->islocal`) and the helpers `push_var_table(vtstack, from)` / `pop_var_tables(vtstack, n)`: the tables of a nested control structure are
# copied onto a stack of chunks and released in LIFO order when the structure completes, where they used to be `alloca`ed and kept until the
# end of the body (C stack growth with the nesting depth). The kernel copies a Julia BitVector (`copy(ci.used_var)`), the frame holds the three
# in `vars`, and the garbage collector frees them when the frame is popped: no `ntables`, no `vtstack`, no MEMORY_OVERFLOW exit.
"A pending step of `compileBody` (pl-comp.c): the state to restore and the step to run."
struct cb_frame{T}
    kind::cb_kind
    call::code                                  # 'call' passed to the pending sub-compilation
    body::T                                     # the enclosing control term (`,`: its B)
    a0::T                                       # the (A -> B) inside (;)
    var::Int                                    # choice-point variable
    tc_or::Int                                  # patch offset of C_OR / C_IFTHENELSE / ...
    tc_jmp::Int                                 # patch offset of forward C_JMP
    vars::Union{Nothing, NTuple{3, BitVector}}  # vsave, valt1, valt2
    cutsave::cutInfo
    hard::Bool                                  # -> vs *->
    isnot::Bool                                 # CB_NOT_INNER: \+ (true) vs $ (false)
    tmsave::target_module                       # CB_COLON/CB_ATSIGN: the saved colon/at context (MOD3a/MOD3b)
    sets::Union{Nothing, Tuple{slot_set, slot_set}}   # (sa, sb) of (A;B), `nothing` when `sets` is false (10.1.21)
end
# DIVERGES (SYNC 10.1.21): upstream adds `slot_set sa, sb` and `bool sets` ("Use sa and sb rather than valt1/2"); here `sets` is the LAST
# field, the pair `(sa, sb)` or `nothing` (= `sets == false`): `compileBody!` then keeps `(vsave, vsave, vsave)` in `vars` (valt1/valt2 are not read).

"A frame of a construct other than `:` (no saved colon context, no slot sets)."
cb_frame{T}(
    kind::cb_kind, call, body, a0, var, tc_or, tc_jmp, vars, cutsave, hard, isnot
) where {T} =
    cb_frame{T}(
        kind, call, body, a0, var, tc_or, tc_jmp, vars, cutsave, hard, isnot,
        TARGET_MODULE_NONE, nothing
    )

"A frame with a saved colon context and no slot sets."
cb_frame{T}(
    kind::cb_kind, call, body, a0, var, tc_or, tc_jmp, vars, cutsave, hard, isnot, tmsave
) where {T} =
    cb_frame{T}(
        kind, call, body, a0, var, tc_or, tc_jmp, vars, cutsave, hard, isnot, tmsave,
        nothing
    )

"`frame` with another `kind` and forward-jump offset: the next step of the same construct."
_cb_next(frame::cb_frame{T}, kind::cb_kind, tc_jmp::Int=frame.tc_jmp) where {T} =
    cb_frame{T}(
        kind, frame.call, frame.body, frame.a0, frame.var, frame.tc_or, tc_jmp, frame.vars,
        frame.cutsave, frame.hard, frame.isnot, frame.tmsave, frame.sets
    )

# PORT: pl-comp.c balanceSlots
"""
`balanceVars` for the slot sets of two alternatives of a disjunction (pl-comp.c; 10.1.21). Emits `C_VAR` for the slots in `need` that
are not in `have` and not in `entry`, the variables initialised before the disjunction. Both sets are sorted: `have` is walked with a cursor.
"""
function balanceSlots!(
    entry::BitVector, have::slot_set, need::slot_set, ci::compileInfo
)::Nothing
    h = 1                                                       # const clsize_t *h = have->slots, *he = h+have->size
    he = have.size
    vstate = c_var_state(0, 0)
    for k in 1:need.size
        n = need.slots[need.off + k]
        while h <= he && have.slots[have.off + h] < n
            h += 1
        end
        if (h <= he && have.slots[have.off + h] == n) || !isFirstVar(entry, n)
            continue
        end
        vstate = c_var(vstate, Int(VAROFFSET(n)), ci)
    end
    if vstate.count != 0
        c_var(vstate, 0, ci)
    end
    return nothing
end

# PORT: pl-comp.c setSlots
"Mark every slot of `set` used in `vt` (pl-comp.c; 10.1.21)."
function setSlots!(vt::BitVector, set::slot_set)::Nothing
    for i in 1:set.size
        isFirstVarSet!(vt, set.slots[set.off + i])
    end
    return nothing
end

# PORT: pl-comp.c balance_after_a
"After A of `(A;B)`: balance A with B, by the slot sets or by the variable tables (pl-comp.c; 10.1.21)."
function balance_after_a(frame::cb_frame, ci::compileInfo)::Nothing
    sets = frame.sets
    vars = frame.vars::NTuple{3, BitVector}                     # vsave, valt1, valt2
    if sets !== nothing                                         # frame->sets
        balanceSlots!(vars[1], sets[1], sets[2], ci)            # vsave, sa, sb
    else
        balanceVars(vars[2], vars[3], ci)                       # valt1, valt2
    end
    return nothing
end

# PORT: pl-comp.c balance_after_b
"After B of `(A;B)`: balance B with A, by the slot sets or by the variable tables (pl-comp.c; 10.1.21)."
function balance_after_b(frame::cb_frame, ci::compileInfo)::Nothing
    sets = frame.sets
    vars = frame.vars::NTuple{3, BitVector}
    if sets !== nothing
        balanceSlots!(vars[1], sets[2], sets[1], ci)            # vsave, sb, sa
    else
        balanceVars(vars[3], vars[2], ci)                       # valt2, valt1
    end
    return nothing
end

# PORT: pl-comp.c join_vars
"After `(A;B)` the variables of both alternatives are initialised (pl-comp.c; 10.1.21)."
function join_vars(frame::cb_frame, ci::compileInfo)::Nothing
    sets = frame.sets
    vars = frame.vars::NTuple{3, BitVector}
    if sets !== nothing
        copyVarTable(ci.used_var, vars[1])                      # vsave
        setSlots!(ci.used_var, sets[1])
        setSlots!(ci.used_var, sets[2])
    else
        orVars(vars[2], vars[3])
        copyVarTable(ci.used_var, vars[2])
    end
    return nothing
end

# PORT: pl-comp.c allocChoiceVar
# DIVERGES: the frame size is `ci.variables` (see `compileInfo`); the error needs the local data.
"""
Reserve a frame slot for a condition's choice-point reference and return its offset (pl-comp.c);
0, with `representation_error(max_frame_size)` raised, when the frame size overflows.
"""
function allocChoiceVar!(ld::PL_local_data{T}, ci::compileInfo{T})::Int where {T}
    var = Int(VAROFFSET(ci.variables))
    ci.variables += 1
    if ci.variables % clsize_t == 0                             # ci->clause->variables == 0
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_frame_size))
        return 0
    end
    return var
end

# PORT: pl-comp.c try_fast_condition
# DIVERGES: positions are indices into `ci.codes`. The type tests, `==`/`\==` and, under `optimise`, the
# comparisons with the arithmetic they compile to: upstream's list, which has no `I_RATIONAL`, `A_ADD_FC`, `A_IS` or `A_FIRSTVAR_IS`.
"""
Make the condition whose code starts at `tc_or` a fast one — `C_IFTHENELSE` becomes `C_FASTCOND` —
when it is only tests that cannot bind or call (pl-comp.c); true when it did.
"""
function try_fast_condition!(ci::compileInfo, tc_or::Int)::Bool
    pc = tc_or + 1                                              # &OpCode(ci, tc_or)
    while pc <= PC(ci)
        op = ci.codes[pc]
        (
            op == I_INTEGER || op == I_FLOAT || op == I_NUMBER || op == I_ATOMIC ||
            op == I_ATOM || op == I_STRING || op == I_COMPOUND || op == I_CALLABLE ||
            op == I_VAR || op == I_NONVAR || op == B_EQ_VV || op == B_EQ_VC ||
            op == B_NEQ_VV || op == B_NEQ_VC || op == A_ENTER || op == A_VAR0 ||
            op == A_VAR1 || op == A_VAR2 || op == A_VAR || op == A_INTEGER ||
            op == A_INTEGERW || op == A_MPZ || op == A_MPQ || op == A_DOUBLE ||
            op == A_ROUNDTOWARDS_A || op == A_ROUNDTOWARDS_V || op == A_FUNC0 ||
            op == A_FUNC1 || op == A_FUNC2 || op == A_FUNC || op == A_ADD || op == A_MUL ||
            op == A_LT || op == A_LE || op == A_GT || op == A_GE || op == A_EQ ||
            op == A_NE ||
            op == A_CMP_VV || op == A_CMP_VI
        ) || return false
        pc += 1 + codeTable(op).arguments                       # stepPC(pc)
    end
    @assert ci.codes[tc_or - 2] == C_IFTHENELSE                 # decode(pc[-3])
    ci.codes[tc_or - 2] = C_FASTCOND
    return true
end

# PORT: pl-comp.c compileBody
# DIVERGES: `,`, `;`, `|`, `->`, `*->`, `\+`, `$/1` (since V9f), `:/2` (since MOD3a) and `@/2`
# (since MOD3b): every control construct, as upstream's; the pending steps (upstream's `cb_frame`s) are a Vector where upstream uses a
# segstack, so there is no MEMORY_OVERFLOW. `islocal` is read from `ci` (a goal clause, since V9e-2), whose
# frames hold no variable tables (`vars` is `nothing`, upstream's NULLs).
"""
Compile clause body `body`, its last goal called with `call` (pl-comp.c): a conjunction left to
right, every goal but the last with `I_CALL`; a disjunction as `C_OR <A> C_JMP <B>`, the
variables each branch leaves unset made fresh (`C_VAR`); `(A -> B ; C)` as
`C_IFTHENELSE <A> C_CUT <B> C_JMP <C>` — `C_FASTCOND`/`C_FASTCUT` when the condition is only
tests — and `(A -> B)` as `C_IFTHEN <A> C_CUT <B> C_END`, a `!` in the condition cutting locally;
`(A *-> B ; C)` as `C_SOFTIF <A> C_SOFTCUT <B> C_JMP <C>` and `(A *-> B)` as
`C_SOFTIFTHEN <A> C_SCUT <B> C_END`;
`\\+ A` as `C_NOT <A> C_CUT C_FAIL`, the variables A first used made fresh after it;
`\$(A)` as `C_DET <A> C_DETTRUE C_JMP <fresh variables> C_DETFALSE`.
Returns `BOOLEX_TRUE` or the first goal's error code.
"""
function compileBody!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ci::compileInfo{T}, body::T, call::code
)::boolex_t where {T}
    cf = gd.functors_control
    stack = cb_frame{T}[]
    # 10.1.21 (DIVERGES, see `cb_frame`): upstream also `initSegStack(&vtstack, ROUND(sizeofVarTable(ci->vartablesize), sizeof(void*)), 0, NULL)`
    # and `frame.ntables = 0`; `pop_var_tables(&vtstack, frame.ntables)` ends CB_SEMI_B, CB_ITE_ELSE and CB_NOT_INNER (right before their
    # `goto resume`) and `clearSegStack(&vtstack)` is at `exit`. The three-table tuple dies with its frame here.
    rc = BOOLEX_TRUE
    @label next_body
    if kind(body) === EXPR && _is_control(body, cf)
        if _has_functor(body, cf.comma, 2)                     # A , B
            push!(
                stack,
                cb_frame{T}(
                    CB_COMMA_RHS, call, child(body, 3), body, 0, 0, 0, nothing, ci.cut,
                    true,
                    true
                )
            )
            body = child(body, 2)
            call = I_CALL
            @goto next_body
        elseif _has_functor(body, cf.semicolon, 2) || _has_functor(body, cf.bar, 2)
            a0 = child(body, 2)                                # A ; B and (A -> B ; C)
            vars = nothing                                     # vsave = valt1 = valt2 = NULL
            sets = ci.islocal ? nothing : an_find_slot_sets(ci, body)
            if sets !== nothing                                # frame.sets = true; frame.ntables = 1
                vsave = copy(ci.used_var)                      # push_var_table(&vtstack, ci->used_var)
                vars = (vsave, vsave, vsave)                   # (valt1 = valt2 = NULL: not read when `sets`)
            elseif !ci.islocal                                 # frame.ntables = 3
                vsave = copy(ci.used_var)                      # push_var_table(&vtstack, ci->used_var)
                valt1 = copy(ci.used_var)
                valt2 = copy(ci.used_var)
                setVars(ci, child(body, 2), valt1)
                setVars(ci, child(body, 3), valt2)
                vars = (vsave, valt1, valt2)
            end
            if _has_functor(a0, cf.ifthen, 2) ||               # A  -> B ; C
                _has_functor(a0, cf.softcut, 2)                 # A *-> B ; C
                hard = _has_functor(a0, cf.ifthen, 2)
                var = allocChoiceVar!(ld, ci)
                if var == 0
                    rc = BOOLEX_FALSE
                    @goto resume
                end
                Output_2!(ci, hard ? C_IFTHENELSE : C_SOFTIF, code(var), code(0))
                push!(
                    stack,
                    cb_frame{T}(
                        CB_ITE_COND, call, body, a0, var, PC(ci), 0, vars, ci.cut, hard,
                        true, TARGET_MODULE_NONE, sets
                    )
                )
                # Cut locally in the condition
                ci.cut = cutInfo(var, ci.cut.nextvar, hard ? C_LCUT : C_LSCUT)
                body = child(a0, 2)
                call = I_CALL
                @goto next_body
            else                                               # A ; B
                Output_1!(ci, C_OR, code(0))
                push!(
                    stack,
                    cb_frame{T}(
                        CB_SEMI_A, call, body, body, 0, PC(ci), 0, vars, ci.cut, true, true,
                        TARGET_MODULE_NONE, sets
                    )
                )
                body = child(body, 2)
                call = I_CALL
                @goto next_body
            end
        elseif _has_functor(body, cf.ifthen, 2) ||             # A -> B
            _has_functor(body, cf.softcut, 2)                   # A *-> B
            hard = _has_functor(body, cf.ifthen, 2)
            var = allocChoiceVar!(ld, ci)
            if var == 0
                rc = BOOLEX_FALSE
                @goto resume
            end
            Output_1!(ci, hard ? C_IFTHEN : C_SOFTIFTHEN, code(var))
            push!(
                stack,
                cb_frame{T}(
                    CB_IT_COND, call, body, body, var, 0, 0, nothing, ci.cut, hard, true
                )
            )
            ci.cut = cutInfo(var, ci.cut.nextvar, C_LCUTIFTHEN) # Cut locally in the condition
            body = child(body, 2)
            call = I_CALL
            @goto next_body
        end
        if _has_functor(body, cf.not_provable, 1) ||           # \+/1
            _has_functor(body, cf.dollar, 1)                    # $/1
            isnot = _has_functor(body, cf.not_provable, 1)
            var = allocChoiceVar!(ld, ci)
            if var == 0
                rc = BOOLEX_FALSE
                @goto resume
            end
            vars = nothing                                     # vsave = NULL
            if !ci.islocal
                vsave = copy(ci.used_var)                      # push_var_table(&vtstack, ci->used_var)
                vars = (vsave, vsave, vsave)
            end
            Output_2!(ci, isnot ? C_NOT : C_DET, code(var), code(0))
            push!(
                stack,
                cb_frame{T}(
                    CB_NOT_INNER, call, body, body, var, PC(ci), 0, vars, ci.cut, true,
                    isnot
                )
            )
            ci.cut = cutInfo(var, ci.cut.nextvar, C_LCUT)
            body = child(body, 2)
            call = I_CALL
            @goto next_body
        end
        # Module:Goal (pl-comp.c:2618-2634 at the pin; MOD3a)
        if _has_functor(body, cf.colon, 2)
            tmsave = ci.colon_context
            if !getTargetModule!(gd, ld, ci, child(body, 2))
                rc = BOOLEX_FALSE
                @goto resume
            end
            push!(                                             # frame.kind = CB_COLON; frame.tmsave = tmsave
                stack,
                cb_frame{T}(
                    CB_COLON, call, body, body, 0, 0, 0, nothing, ci.cut, true, true, tmsave
                )
            )
            body = child(body, 3)
            @goto next_body
        end
        # Goal@Module (pl-comp.c:2635-2653 at the pin; O_CALL_AT_MODULE, MOD3b) — the MODULE is child 3
        # and the GOAL child 2 (`argTermP(*body, 1)`, `argTermP(*body, 0)`), the reverse of `:`
        if _has_functor(body, cf.at_sign, 2)
            atsave = ci.at_context
            if !getTargetModule!(gd, ld, ci, child(body, 3), true)  # getTargetModule(&ci->at_context, …)
                rc = BOOLEX_FALSE
                @goto resume
            end
            push!(                                             # frame.kind = CB_ATSIGN; frame.tmsave = atsave
                stack,
                cb_frame{T}(
                    CB_ATSIGN, call, body, body, 0, 0, 0, nothing, ci.cut, true, true,
                    atsave
                )
            )
            body = child(body, 2)                              # body = argTermP(*body, 0)
            @goto next_body
        end
        @assert false "compileBody: a control construct not handled"  # assert(0)
    end
    rc = compileSubClause!(gd, ld, ci, body, call)
    @label resume
    if rc != BOOLEX_TRUE
        # Restore contexts saved on outer frames so the caller observes consistent state, mirroring
        # the original recursive unwind (pl-comp.c:2663-2671)
        while !isempty(stack)
            uframe = pop!(stack)
            uframe.kind == CB_COLON && (ci.colon_context = uframe.tmsave)
            uframe.kind == CB_ATSIGN && (ci.at_context = uframe.tmsave)    # (c:2668-2671)
        end
        return rc                                              # goto exit
    end
    isempty(stack) && return BOOLEX_TRUE
    frame = pop!(stack)
    if frame.kind == CB_COMMA_RHS
        body = frame.body
        call = frame.call
        @goto next_body
    elseif frame.kind == CB_SEMI_A                             # (A ; B) after A
        ci.islocal || balance_after_a(frame, ci)
        Output_1!(ci, C_JMP, code(0))
        tc_jmp = PC(ci)
        ci.codes[frame.tc_or] = code(PC(ci) - frame.tc_or)     # OpCode(ci, tc_or-1)
        if !ci.islocal
            copyVarTable(ci.used_var, (frame.vars::NTuple{3, BitVector})[1])    # frame.vsave
        end
        push!(stack, _cb_next(frame, CB_SEMI_B, tc_jmp))
        body = child(frame.body, 3)
        call = frame.call
        @goto next_body
    elseif frame.kind == CB_SEMI_B                             # (A ; B) after B
        ci.islocal || balance_after_b(frame, ci)
        ci.codes[frame.tc_jmp] = code(PC(ci) - frame.tc_jmp)   # OpCode(ci, tc_jmp-1)
        ci.islocal || join_vars(frame, ci)
        @goto resume
    elseif frame.kind == CB_ITE_COND                           # (A -> B ; C) after A
        fast = false
        if frame.hard
            fast = try_fast_condition!(ci, frame.tc_or)
        end
        ci.cut = frame.cutsave
        Output_1!(
            ci,
            if fast
                C_FASTCUT
            elseif frame.hard
                C_CUT
            else
                C_SOFTCUT
            end,
            code(frame.var)
        )
        push!(stack, _cb_next(frame, CB_ITE_THEN))
        body = child(frame.a0, 3)
        call = frame.call
        @goto next_body
    elseif frame.kind == CB_ITE_THEN                           # (A -> B ; C) after B
        ci.islocal || balance_after_a(frame, ci)
        Output_1!(ci, C_JMP, code(0))
        tc_jmp = PC(ci)
        ci.codes[frame.tc_or] = code(PC(ci) - frame.tc_or)     # OpCode(ci, tc_or-1)
        if !ci.islocal
            copyVarTable(ci.used_var, (frame.vars::NTuple{3, BitVector})[1])    # frame.vsave
        end
        push!(stack, _cb_next(frame, CB_ITE_ELSE, tc_jmp))
        body = child(frame.body, 3)
        call = frame.call
        @goto next_body
    elseif frame.kind == CB_ITE_ELSE                           # (A -> B ; C) after C
        ci.islocal || balance_after_b(frame, ci)
        ci.codes[frame.tc_jmp] = code(PC(ci) - frame.tc_jmp)   # OpCode(ci, tc_jmp-1)
        ci.islocal || join_vars(frame, ci)
        @goto resume
    elseif frame.kind == CB_IT_COND                            # (A -> B) after A
        ci.cut = frame.cutsave
        if frame.hard
            Output_1!(ci, C_CUT, code(frame.var))
        else
            Output_0!(ci, C_SCUT)
        end
        push!(stack, _cb_next(frame, CB_IT_THEN))
        body = child(frame.body, 3)
        call = frame.call
        @goto next_body
    elseif frame.kind == CB_IT_THEN                            # (A -> B) after B
        Output_0!(ci, C_END)
        @goto resume
    elseif frame.kind == CB_COLON                              # (M:G) after G (c:2833-2835)
        ci.colon_context = frame.tmsave
        @goto resume
    elseif frame.kind == CB_ATSIGN                             # (G@M) after G (c:2837-2840)
        ci.at_context = frame.tmsave
        @goto resume
    else                                                       # CB_NOT_INNER: (\+ A) / ($ A) after A
        tc_det = 0
        ci.cut = frame.cutsave
        if frame.isnot
            Output_1!(ci, C_CUT, code(frame.var))
            Output_0!(ci, C_FAIL)
        else
            Output_1!(ci, C_DETTRUE, code(frame.var))
            Output_1!(ci, C_JMP, code(0))
            tc_det = PC(ci)
        end
        if ci.islocal
            ci.codes[frame.tc_or] = code(PC(ci) - frame.tc_or) # OpCode(ci, tc_or-1)
        elseif frame.isnot
            vsave = (frame.vars::NTuple{3, BitVector})[1]
            Output_1!(ci, C_JMP, code(0))
            tc_jmp = PC(ci)
            ci.codes[frame.tc_or] = code(PC(ci) - frame.tc_or) # OpCode(ci, tc_or-1)
            if balanceVars(vsave, ci.used_var, ci) > 0
                # copyVarTable(ci->used_var, vsave) is commented out upstream: see its comment
                ci.codes[tc_jmp] = code(PC(ci) - tc_jmp)       # OpCode(ci, tc_jmp-1)
            else                                               # delete the jmp
                resize!(ci.codes, tc_jmp - 2)                  # seekBuffer(&ci->codes, tc_jmp-2)
                ci.codes[frame.tc_or] = code(PC(ci) - frame.tc_or)
            end
        else                                                   # $(Goal)
            balanceVars((frame.vars::NTuple{3, BitVector})[1], ci.used_var, ci)
            ci.codes[frame.tc_or] = code(PC(ci) - frame.tc_or)
        end
        if !frame.isnot
            Output_0!(ci, C_DETFALSE)
            ci.codes[tc_det] = code(PC(ci) - tc_det)           # OpCode(ci, tc_det-1)
        end
        @goto resume
    end
end

"Whether `body` makes a rule: present and not the atom `true` (pl-comp.c `body && *body != ATOM_true`)."
_is_rule_body(gd::PL_global_data{T}, body::Union{Nothing, T}) where {T} =
    body !== nothing &&
    !(
        kind(body) === SYM && !is_reserved_symbol(body) && !is_blob(body) &&
        sym_key(body) == gd.subclause_names.atom_true
    )

# From pl-comp.c compileClause (c:2049-2131): what runs before the body is compiled — the variable
# analysis of head AND body, for an SSU clause `I_CHP` (c:2088-2089), the head arguments left to
# right, and for a rule `I_ENTER`, or an SSU rule's `I_SSU_COMMIT`/`I_SSU_CHOICE` (c:2119-2131; a void
# before each merges away, as before `I_EXITFACT`); a module context (`I_CONTEXT`, MOD3a) follows in `compileClause`. A body that is
# `nothing` or the atom `true` makes a fact; an SSU clause's `I_SSU_*` then comes in `compileClause`,
# with its `I_EXIT` (c:2173-2175). `flags` is upstream's (`SSU_COMMIT_CLAUSE`, `SSU_CHOICE_CLAUSE`).
"""
    _compile_clause_head!(gd, ci, head, body) -> nv
    _compile_clause_head!(gd, ci, head, body, flags) -> nv

Analyse the variables of `head` and `body` (`nothing` for a fact) and emit the head code of the
clause into `ci`, ending with `I_ENTER` for a rule (pl-comp.c `compileClause`), for the database
whose global data is `gd`. With an SSU neck in `flags` (since SSU1) the code starts with `I_CHP` and
a rule's head ends with `I_SSU_COMMIT` (`=>`) or `I_SSU_CHOICE` (`?=>`). Returns the frame size: the
clause's `prolog_vars` and `variables`.
"""
function _compile_clause_head!(
    gd::PL_global_data{T}, ci::compileInfo{T}, head::T, body::Union{Nothing, T},
    flags::UInt32=UInt32(0)
)::Int where {T}
    nv = analyse_variables!(gd, ci, head, body)               # prolog_vars = variables = nv
    nv < 0 && return nv                                        # if ( rc < 0 ) (c:2052; the caller's switch)
    ci.variables = nv
    initMerge!(ci)
    if (flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) != 0
        Output_0!(ci, I_CHP)
    end
    if ci.arity > 0
        for n in 0:(ci.arity - 1)                              # a compound in the last argument is a "right" term: no H_POP (10.1.21)
            where_ = n == ci.arity - 1 ? A_HEAD | A_RIGHT : A_HEAD
            compileArgument!(ci, child(head, n + 2), where_)
        end
    end
    if _is_rule_body(gd, body)
        ssu = flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)    # switch(flags & (…))
        if ssu == 0
            Output_0!(ci, I_ENTER)
        elseif ssu == SSU_COMMIT_CLAUSE
            Output_0!(ci, I_SSU_COMMIT)
        elseif ssu == SSU_CHOICE_CLAUSE
            Output_0!(ci, I_SSU_CHOICE)
        else
            @assert false "compileClause: both SSU necks"       # default: assert(0)
        end
    end
    return nv
end

# PORT: pl-comp.c compileClause
# DIVERGES: the body is `nothing` for a fact (upstream's NULL body; a body `true` makes one too, as
# upstream); the body is `compileBody!`'s, every control construct; the module's `code_limit` is
# checked as upstream checks it (`resource_error(program_space)`); `flags` (since SSU1) is upstream's, its SSU necks only (`UNIT_CLAUSE`, which
# `get_head_and_body_clause` passes for a fact, is not read: upstream masks it off); `warnings` (since R1g) is upstream's term reference, 0 for a caller
# that wants none (the six-argument method), and the style checks and `$variable_names` are read
# from `ld` here (see `compileInfo`); since MOD3a a rule whose body module `m` is not its predicate's,
# or of a multifile predicate, sets `P_MFCONTEXT` and starts its body with `I_CONTEXT m`
# (`CL_BODY_CONTEXT`, pl-comp.c:2133-2142); the clause is returned
# where upstream stores it through `cp` — `nothing` for upstream's failure, its error raised with
# `PL_error` as upstream raises it (since V9c) — created at generation 0 (`assertDefinition!` sets
# the rest). `head` and `body` are terms without bindings, so the analysis meets no cycle
# (`CYCLIC_HEAD`, `CYCLIC_BODY`): a caller that holds a clause under bindings checks it and resolves
# it first (`assert_term!`). `pushWordAsTermRef(body)` is a new term reference of the current
# foreign frame, released with it (no `popTermRef`). The
# database's global data `gd` is an argument, where upstream reaches GD — its functor table, the
# `CONTROL_F` flags the analysis reads — as a global (src/pl-global.jl); so is the compiling
# thread's local data `ld` (since V6b), where upstream's `DECL_LD` functions reach LD: its flags
# (`optimise`, `portable_vmi`) decide how a body goal compiles.
# `getProcDefinition(proc)` is `getProcDefinition(gd, ld, proc)` since THR-T15 (the calling thread's instance of a thread-local predicate,
# whose `Clause.predicate` it becomes, as upstream's `clause.predicate = def`); the `P_MFCONTEXT` block reads `proc.definition`, as upstream's
# inner `Definition def = proc->definition`.
"""
    compileClause(gd, ld, head, body, proc, m) -> Clause, or nothing
    compileClause(gd, ld, head, body, proc, m, warnings) -> Clause, or nothing
    compileClause(gd, ld, head, body, proc, m, warnings, flags) -> Clause, or nothing

Compile the clause `head :- body` (`body` `nothing` or `true` for a fact) of procedure `proc` into
module `m`, in the database whose global data is `gd`, under the flags of local data `ld`
(pl-comp.c): analyse its variables, emit the
head code argument by argument, then a fact's `I_EXITFACT`, or a rule's `I_ENTER`, its body and
`I_EXIT`. The clause keeps the code, the literal table its operands index (V1 L2) and the procedure
table its call operands index (V1). A body goal that is not callable raises
`type_error(callable, Body)` — the WHOLE body, as swipl reports it (probed in 10.1.16) — and a
goal past `MAXARITY` `representation_error(max_procedure_arity)`, with `PL_error` in `ld`: the
result is then `nothing`. With a term reference `warnings`, it is set to the list of the
compiler's warnings for the clause (`[]`: none). `flags` `SSU_COMMIT_CLAUSE` or `SSU_CHOICE_CLAUSE`
(since SSU1) compiles `head => body` or `head ?=> body`: `I_CHP` first, the head, `I_SSU_COMMIT` or
`I_SSU_CHOICE` where a rule has `I_ENTER`; such a clause with the body `true` is no fact (no
`UNIT_CLAUSE`): its head is followed by `I_SSU_*` and `I_EXIT`. `CHECK_INTERRUPT` (since G1-C)
when a signal is pending at the analysis' test: the caller serves it and compiles again.
"""
function compileClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, head::T, body::Union{Nothing, T},
    proc::Procedure{T}, m::module_t{T}, warnings::term_t, flags::UInt32=UInt32(0);
    ex::Union{Nothing, cell_export{T}}=nothing
)::Union{Nothing, Clause{T}, boolex_t} where {T}
    def = getProcDefinition(gd, ld, proc)
    ci = compileInfo{T}(gd, def.arity, m, proc)
    ci.ld = ld                                                 # (LD: the analysis' signal test, G1-C)
    ci.styleCheck = ld.debugstatus_styleCheck                  # (debugstatus.styleCheck)
    ci.warning_list = warnings
    ci.warnings = nothing
    ci.cell_export = ex
    ci.local_atoms = (def.flags & P_LOCALISED) != 0            # ison(def, P_LOCALISED)
    if warnings != 0                                            # (ci->warning_list: get_variable_names)
        # gvar_value(ATOM_dvariable_names, &w)
        w = gvar_value(ld, _atom_word!(ld, mk_sym(T, Symbol("\$variable_names"))))
        if w !== nothing
            tmp = PL_new_term_ref(ld)
            ld.slots[tmp + 1] = w                               # Word p = &w
            ci.variable_names = export_cells(                   # (L1f f3a: the clause's export; a
                ld, ex === nothing ? cell_export{T}() : ex,     # caller with terms: one of its own)
                -(tmp + 1)
            )
            PL_reset_term_refs(ld, tmp)
        end
    end
    # ci->head_unify (pl-comp.c:2022-2027): `?=>` always moves, `=>` never; else static code under
    # `optimise_unify`
    ci.head_unify =
        (flags & SSU_CHOICE_CLAUSE) != 0 || (
            (flags & SSU_COMMIT_CLAUSE) == 0 && (def.flags & P_DYNAMIC) == 0 &&
            truePrologFlag(ld, PLFLAG_OPTIMISE_UNIFY)
        )
    cl = _compileClause!(gd, ld, ci, def, head, body, flags)
    _ci_release_symbols!(ci)                                   # the clause has its own references, or there is none
    release_compile_procs(ci)                                  # after registering (SYNC: 11.1.0 ff01f74d8)
    return cl
end

# ORIGINAL: `compileClause` from the analysis on, apart so that each of its exits meets `_ci_release_symbols!`.
"Compile `head :- body` with the compilation `ci`, set up by `compileClause`; the result is `compileClause`'s."
function _compileClause!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ci::compileInfo{T}, def::Definition{T},
    head::T, body::Union{Nothing, T}, flags::UInt32
)::Union{Nothing, Clause{T}, boolex_t} where {T}
    proc = ci.procedure
    m = ci.module_
    ex = ci.cell_export
    ssu = flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)    # clause.flags = flags & (…) (c:2028)
    rule = _is_rule_body(gd, body)
    nv = _compile_clause_head!(gd, ci, head, body, ssu)
    nv == Int(CHECK_INTERRUPT) && return CHECK_INTERRUPT       # case CHECK_INTERRUPT: return rc; (c:2067-2068)
    if nv == AVARS_MAX                                         # case AVARS_MAX (c:2060-2062)
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_frame_size))
        return nothing
    end
    flags = ssu
    if rule
        # ok; all live in the same module (pl-comp.c:2133-2142 at the pin; MOD3a)
        sdef = proc.definition                                 # Definition def = proc->definition (the shared one)
        if (sdef.flags & P_MFCONTEXT) == 0 &&
            (m.index != sdef.module_ || (proc.definition.flags & P_MULTIFILE) != 0)
            set(sdef, P_MFCONTEXT)
        end
        if (sdef.flags & P_MFCONTEXT) != 0
            flags |= CL_BODY_CONTEXT                           # set(&clause, CL_BODY_CONTEXT)
            pinModulePtr(m)                                    # see module GC (SYNC: 11.1.0 77c3148da)
            Output_1!(ci, I_CONTEXT, code(m.index))            # ptr2code(ci->module)
        end
        bi = PC(ci)
        rc = compileBody!(gd, ld, ci, body::T, I_DEPART)
        if rc != BOOLEX_TRUE
            if rc == NOT_CALLABLE
                b = PL_new_term_ref(ld)                        # pushWordAsTermRef(body)
                b == 0 && return nothing
                if ex === nothing                              # (a caller with terms: white box)
                    setSlotValue!(ld, b + 1, body::T)
                else                                           # (f3b-3: the clause's own cells)
                    ld.slots[b + 1] = import_cells!(ld, ex, body::T)
                end
                PL_error(ld, ERR_TYPE, mk_sym(T, :callable), b)
            elseif rc == MAX_ARITY_OVERFLOW
                PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_procedure_arity))
            end
            return nothing                                     # goto exit_fail
        end
        Output_0!(ci, I_EXIT)
        if ci.codes[bi + 1] == I_CUT                           # OpCode(ci, bi) == encode(I_CUT)
            flags |= COMMIT_CLAUSE
        end
    elseif ssu != 0                                            # an SSU clause with body `true` (c:2173-2175)
        Output_0!(ci, (ssu & SSU_COMMIT_CLAUSE) != 0 ? I_SSU_COMMIT : I_SSU_CHOICE)
        Output_0!(ci, I_EXIT)
    else
        flags |= UNIT_CLAUSE
        Output_0!(ci, I_EXITFACT)                              # fact (for decompiler)
    end
    if ci.warning_list != 0 && !push_compiler_warnings(ld, ci)
        return nothing                                         # goto exit_fail
    end
    flags |= ci.flags                                          # CL_HEAD_TERMS, set on ci->clause
    pm = gd.modules[proc.definition.module_]                   # Module m = proc->definition->module
    clsize = 8 * (sizeofClause(length(ci.codes)) + SIZEOF_CREF_CLAUSE)    # bytes: 8 a position
    if pm.code_limit != 0 && (clsize + pm.code_size) % UInt > pm.code_limit % UInt    # size_t
        PL_error(ld, ERR_RESOURCE, mk_sym(T, :program_space))
        return nothing                                         # goto exit_fail
    end
    ATOMIC_ADD(pm, Val(:code_size), clsize)                                     # ATOMIC_ADD(&m->code_size, clsize)
    cl = Clause{T}(
        def, gen_t(0), gen_t(0), clsize_t(ci.variables), clsize_t(nv), flags, ci.codes,
        ci.literals,
        ci.procedures, UInt32(0), UInt32(0), UInt32(0),    # line_no, source_no, owner_no
        clsize_t(ci.shared_base)                           # cl->shared_base (10.1.21)
    )
    register_clause_symbols(gd, cl, ci.local_atoms, ld)
    ATOMIC_ADD(gd, Val(:statistics_codes), length(cl.codes))    # ATOMIC_ADD(&GD->statistics.codes, clause.code_size)
    ATOMIC_ADD(gd, Val(:statistics_clauses), 1)                 # ATOMIC_INC(&GD->statistics.clauses)
    return cl
end

compileClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, head::T, body::Union{Nothing, T},
    proc::Procedure{T}, m::module_t{T}
) where {T} = compileClause(gd, ld, head, body, proc, m, 0)

# ── goal clauses: call/1 of a control construct (pl-comp.c compileClause, head NULL), since V9e-2 ──
# DIVERGES (no upstream function; upstream dereferences each cell as `analyseVariables2`,
# `compileBody` and `compileArgument` walk it): the kernel's compiler takes values, so the parts of
# the meta-call's goal it inspects are read off the cells first (`localGoal`): the children of each
# control construct, recursively, and the arguments of each sub-goal, one level. A compound or
# string argument then becomes a pseudo variable holding its word, and an unbound variable its own
# cell: exactly what upstream's walk sees.

# PORT: pl-comp.c CYCLE_CHECK_AT
# (the default build's; 1000 under `O_TIGHT_CSTACK`, a debug or sanitizer build: pl-incl.h)
"The depth at which the variable analysis tests a compound for a cycle (pl-comp.c)."
const CYCLE_CHECK_AT = 10000

# ORIGINAL (f3b-3): the goal read on the CELLS — upstream's islocal walk (pl-comp.c:2031-2043,
# analyseVariables2's islocal branch :976-1000, compileArgument's `argvar:` :3167-3189) read to the
# value the kernel's compiler takes: a control construct (`CONTROL_F` on
# its functor word) keeps its name and each argument is read again; a sub-goal is read ONE level
# (`_local_subgoal`). An unbound cell is a variable of the clause's export `ci.cell_export`
# (`_export_var!`), which `_local_cell!` links back to its cell. An attributed variable is NOT a
# variable under islocal (pl-comp.c:901): at goal position it stands as the number 0, which
# compileSubClause refuses as upstream refuses the attvar word (NOT_CALLABLE, c:3557-3558; the
# culprit is the goal's own word). No compound is copied. The compiler
# then never meets a cycle: the depth of
# each compound is counted as analyseVariables2 counts it, and at CYCLE_CHECK_AT the compound is
# tested (`is_acyclic_cells`), as upstream's analysis tests it (pl-comp.c:966-968).
"""
    localGoal(gd, ld, ci, loc) -> T, or nothing

The goal at location `loc` (a global position, or `-i` for slot `i`) as the goal clause's compiler
takes it, read off the cells: its control skeleton, each sub-goal one level, a compound or string
argument a placeholder recorded with its word in `ci.local_words`. `nothing` for a cycle (upstream's
`AVARS_CYCLIC`).
"""
function localGoal(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ci::compileInfo{T}, loc::Int
)::Union{Nothing, T} where {T}
    ex = ci.cell_export::cell_export{T}
    stack = Tuple{Int, Vector{T}}[]         # the control constructs read: (functor, children)
    l = loc                                 # the goal's location
    d = _deref_loc(ld, l)
    while true
        k, w, p = d
        g = nothing                         # the goal at `l` (nothing: a control construct, pushed)
        if k == DU_WORD && _is_gcompound(w)
            q = valPtr(w)
            fd = ld.gstack[q]
            depth = length(stack) + 1       # ++depth
            depth == CYCLE_CHECK_AT && !is_acyclic_cells(ld, p != 0 ? p : l) &&
                return nothing
            if (valueFunctor(ld.functors, fd).flags & CONTROL_F) != 0     # ison(fd, CONTROL_F)
                push!(stack, (q, T[_atom_value(ld, nameFunctor(ld.functors, fd))]))
            else
                g = _local_subgoal(ld, ci, q, depth)
                g === nothing && return nothing
            end
        elseif k == DU_CELL
            g = _export_var!(ex, p)         # a variable goal: call/1
        elseif k == DU_ATTVAR               # an attributed variable: not a variable under islocal
            g = mk_gnd(T, Int64(0))         # (c:901), not callable (c:3557: NOT_CALLABLE)
        else
            g = k == DU_VALUE ? _value_term(ld, w) : _atom_value(ld, w)
        end
        while true                          # the next argument of a control construct, or done
            if g !== nothing
                isempty(stack) && return g
                push!(stack[end][2], g)
            end
            f, kids = stack[end]
            i = length(kids)                # its name, then `i - 1` arguments read
            if i <= arityFunctor(ld.functors, ld.gstack[f])
                l = f + i
                d = _deref_loc(ld, l)
                break
            end
            pop!(stack)
            g = mk_expr(T, kids)
        end
    end
end

# ORIGINAL (f3b-3): `localGoal`'s sub-goal, the compound at functor position `q` at depth `depth`,
# read ONE level: its name (none for `$expr/n`, whose children are all arguments) and each argument
# — an unbound cell a variable of the export, an atom its symbol, a number its value, and a compound
# or a string an ARGVAR: the analysis counts it and never enters it (pl-comp.c:976-985), and its
# pseudo variable's cell takes its word (`*k = *arg`, :3181), so it is a placeholder of the right
# kind — the string's value, a compound `name(V1, …, Vn)` of fresh variables that nothing links —
# recorded with the word in `ci.local_words`. An attributed variable is an argvar too (:1116-1119);
# its placeholder is a compound `attvar(V)` of a fresh variable and its cell takes a REFERENCE to it
# (`*k = makeRefG(arg)`, :3178-3179: binding a copy would lose the attributes). A compound argument
# at CYCLE_CHECK_AT is tested as the analysis tests it (:966-968).
"The sub-goal at functor position `q`, one level off the cells; `nothing` for a cycle."
function _local_subgoal(
    ld::PL_local_data{T}, ci::compileInfo{T}, q::Int, depth::Int
)::Union{Nothing, T} where {T}
    ex = ci.cell_export::cell_export{T}
    lw = ci.local_words::Vector{Pair{T, word}}
    fd = ld.gstack[q]
    name = nameFunctor(ld.functors, fd)
    n = arityFunctor(ld.functors, fd)
    kids = name == ld.atom_dexpr ? T[] : T[_atom_value(ld, name)]
    for i in 1:n
        k, w, p = _deref_loc(ld, q + i)
        if k == DU_CELL
            a = _export_var!(ex, p)
        elseif k == DU_VALUE
            a = _value_term(ld, w)
            isString(a) && push!(lw, a => w)        # case TAG_STRING: goto argvar (c:3065-3067)
        elseif k == DU_ATTVAR                       # an attributed variable: an argvar (c:1116)
            a = mk_expr(T, T[mk_sym(T, :attvar), mk_var(T, fresh_var_keys!(1))])
            push!(lw, a => makeRefG(p))             # *k = makeRefG(arg) (c:3178-3179)
        elseif isAtomW(w)
            a = _atom_value(ld, w)
        else                                        # a compound: an argvar
            depth + 1 == CYCLE_CHECK_AT && !is_acyclic_cells(ld, p) && return nothing
            a = _argvar_placeholder(ld, w)
            push!(lw, a => w)
        end
        push!(kids, a)
    end
    return mk_expr(T, kids)
end

# ORIGINAL (f3b-3): an argvar's placeholder (see `_local_subgoal`): the compound word `w`'s name and
# arity, its arguments fresh variables (`fresh_var_keys!`: no cell, never linked).
"A compound of `w`'s functor whose arguments are fresh variables."
function _argvar_placeholder(ld::PL_local_data{T}, w::word)::T where {T}
    fd = ld.gstack[valPtr(w)]
    name = nameFunctor(ld.functors, fd)
    n = arityFunctor(ld.functors, fd)
    kids = name == ld.atom_dexpr ? T[] : T[_atom_value(ld, name)]
    # an argvar of arity 0 (`automaton()`, pl-comp.c:986 and :3167-3191: the word `*arg` is stored whole, no
    # argument is looked at) has no argument to be a variable: no key is reserved (`fresh_var_keys!(0)` is refused)
    k = n == 0 ? UInt64(0) : fresh_var_keys!(n)
    for i in 1:n
        push!(kids, mk_var(T, k + UInt64(i - 1)))
    end
    return mk_expr(T, kids)
end

# PORT: pl-comp.c compileClause as compileGoalClause
# DIVERGES: upstream's `compileClause` with a NULL head (pl-comp.c:2031-2039, 2201-2266), as its own
# function: the goal is `localGoal`'s; the clause is a heap `Clause` (GOAL_CLAUSE, of `$call/1`) that
# no definition holds — upstream builds it on the local stack above the frame — and its frame size
# `variables` grows by what upstream's occupies there (`SIZEOF_CREF_CLAUSE + sizeofClause(code_size)`,
# positions), so `lTop` lands where upstream's does; the cells are made room for after the analysis
# (`ensureLocalSpace`), where upstream checks the total after compiling and retries on
# LOCAL_OVERFLOW. Returns `nothing` with the error raised as `compileClause` raises it.
# The atoms of the code are not registered (`!ci->islocal`): upstream's code is on the local stack, where the atom
# collector reads its words. Here the positions the code occupies upstream receive the atoms it names
# (`make_atoms_reachable`), so `markAtomsOnLocalStack` finds them. A stack collection keeps no cell for them: the goal's
# own cell is read by no instruction, so `sweep_frame` clears it.
# Since f3b-3 the goal is read off the cells from its LOCATION `loc` (a global position, or `-i` for
# slot `i`): `*g = *body` is the location's word, a variable's cell its reference, an argvar's its
# argument's word, and the NOT_CALLABLE culprit the goal itself (`pushWordAsTermRef(body)`).
"""
    compileGoalClause(gd, ld, loc, m, base) -> Clause, nothing, or CHECK_INTERRUPT

Compile the goal at location `loc` to a temporary clause of `'<meta-call>'/1` in module `m` for the
frame at `base` (= `lTop`), writing its pseudo variables' cells as upstream does (pl-comp.c).
`CHECK_INTERRUPT` (G1-C) when a signal is pending at the analysis' test.
"""
function compileGoalClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, loc::Int, m::module_t{T}, base::Int
)::Union{Nothing, Clause{T}, boolex_t} where {T}
    ci = compileInfo{T}(gd, 0, m, gd.procedures_dcall1)
    ci.cell_export = cell_export{T}()
    ci.local_words = Pair{T, word}[]
    body = localGoal(gd, ld, ci, loc)
    if body === nothing                                        # AVARS_CYCLIC: CYCLIC_BODY
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :cyclic_term))
        return nothing
    end
    return _compileGoalClause!(gd, ld, ci, body, base, loc)
end

# ORIGINAL (f3b-3): `compileGoalClause`'s compilation, from `localGoal`'s `body`; `loc` is the goal's
# location.
"Compile the goal clause `body` read by `localGoal` (see `compileGoalClause`)."
function _compileGoalClause!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ci::compileInfo{T}, body::T, base::Int,
    loc::Int
)::Union{Nothing, Clause{T}, boolex_t} where {T}
    def = ci.procedure.definition
    ci.islocal = true
    ci.subclausearg = false
    ci.argvars = 1
    ci.argvar = 1
    ci.local_ld = ld
    ci.local_base = base
    ci.head_unify = false
    ci.ld = ld                                                 # (LD: the analysis' signal test, G1-C)
    nv = analyse_variables!(gd, ci, nothing, body)
    nv == Int(CHECK_INTERRUPT) && return CHECK_INTERRUPT       # case CHECK_INTERRUPT: return rc; (c:2067-2068)
    if nv == AVARS_MAX                                         # case AVARS_MAX (c:2060-2062)
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_frame_size))
        return nothing
    end
    ensureLocalSpace(ld, nv + LOCAL_MARGIN) || return nothing
    g = varFrameP(base, Int(VAROFFSET(1))) + 1                 # g = varFrameP(lTop, VAROFFSET(1))
    _slot_link_loc!(ld, g, _deref_loc(ld, loc))                # *g = *body
    ci.variables = nv
    initMerge!(ci)
    bi = PC(ci)
    rc = compileBody!(gd, ld, ci, body, I_DEPART)
    if rc != BOOLEX_TRUE
        if rc == NOT_CALLABLE
            PL_error(                                          # pushWordAsTermRef(body)
                ld, ERR_TYPE, mk_sym(T, :callable),
                pushWordAsTermRef(ld, _deref_loc(ld, loc))
            )
            popTermRef(ld)
        elseif rc == MAX_ARITY_OVERFLOW
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_procedure_arity))
        end
        return nothing                                         # goto exit_fail
    end
    Output_0!(ci, I_EXIT)
    flags = GOAL_CLAUSE
    if ci.codes[bi + 1] == I_CUT                               # OpCode(ci, bi) == encode(I_CUT)
        flags |= COMMIT_CLAUSE
    end
    @assert ci.argvars == ci.argvar "compileGoalClause: $(ci.argvars) argvars counted, $(ci.argvar) compiled"
    lw = ci.local_words
    lw === nothing ||
        @assert isempty(lw) "compileGoalClause: $(length(lw)) argvars left unstored"
    code_size = length(ci.codes)
    variables = ci.variables + SIZEOF_CREF_CLAUSE + sizeofClause(code_size)  # cl->variables += p-p0
    ensureLocalSpace(ld, variables + LOCAL_MARGIN + SIZEOF_CHOICE) || return nothing
    cl = Clause{T}(
        def, global_generation(gd), GEN_INFINITE, clsize_t(variables), clsize_t(nv), flags,
        ci.codes, ci.literals, ci.procedures, UInt32(0), UInt32(0), UInt32(0),
        clsize_t(0)                                         # a goal clause shares no slots (`share` is false under islocal)
    )
    # the clause reference, memcpy(cl, &clause, …) and memcpy(cl->codes, …) write over what an older call left there; here the words are cleared
    p0 = argFrameP(base, ci.variables)
    for i in (p0 + 1):(p0 + variables - ci.variables)
        ld.slots[i] = word(0)
    end
    # memcpy(cl->codes, baseBuffer(&ci->codes, code), …): the atoms only, each is an operand, so they fit
    codes0 = p0 + SIZEOF_CREF_CLAUSE + sizeofClause(0)
    p = make_atoms_reachable(ld, codes0, Code(cl, 1), code_size)
    @assert p !== nothing && p <= codes0 + code_size "compileGoalClause: the atoms of the code do not fit"
    return cl
end



# PORT: pl-comp.c unify_functor
# DIVERGES: the functor is the definition's name and arity; `PL_unify_term(t, …divide2, PL_ATOM,
# PL_INT)` written out as `PL_unify_functor` and its two arguments (f3b-4).
"Unify term reference `t` with `Name/Arity` of `def` (`GP_NAMEARITY` in `how`), else with its head (pl-comp.c)."
function unify_functor(
    ld::PL_local_data{T}, t::term_t, def::Definition{T}, how::Int
)::Bool where {T}
    if (how & GP_NAMEARITY) != 0
        PL_unify_functor(ld, t, mk_sym(T, :/), 2) || return false
        a = PL_new_term_ref(ld)
        return _PL_get_arg(ld, 1, t, a) && PL_unify_atom(ld, a, def.name) &&
               _PL_get_arg(ld, 2, t, a) && PL_unify_integer(ld, a, def.arity)
    end
    return PL_unify_functor(ld, t, def.name, def.arity)
end

# PORT: pl-comp.c unify_definition
# DIVERGES: on term references (f3b-4); the database `gd` is an argument (a module is an index into its
# table); 0 is upstream's NULL, a definition whose module is gone (`destroyDefinition!`, src/pl-proc.jl).
"""
    unify_definition(gd, ld, ctx, head, def, thehead, how) -> Bool

Unify the term reference `head` with the Prolog reference of `def` as seen from module `ctx` (pl-comp.c):
an unbound `head` is bound to it; a bound one must name `def` (its `Module:` qualifier a module `def`'s
module is a super module of, or equal to). `thehead` (when not 0) gets the plain head.
"""
function unify_definition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ctx::module_t{T}, head::term_t,
    def::Definition{T}, thehead::term_t, how::Int
)::Bool where {T}
    if !PL_is_variable(ld, head)                        # else: the bound head
        h = head
        if PL_is_functor(ld, head, mk_sym(T, :(:)), 2)  # PL_is_functor(head, FUNCTOR_colon2)
            h = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, h)
            if def.module_ != 0                         # if ( def->module )
                m = gd.modules[def.module_]
                if !PL_unify_atom(ld, h, m.atom)        # def->module->name
                    a = PL_get_atom(ld, h)
                    a === nothing && return false       # !PL_get_atom(h, &a)
                    mm = isCurrentModule(gd.modules, a)
                    (mm === nothing || !isSuperModule(gd.modules, m, mm)) && return false
                end
            else
                PL_unify_atom(ld, h, mk_sym(T, Symbol("<garbage_collected>")))    # ATOM_garbage_collected
            end
            _PL_get_arg(ld, 2, head, h)
        end
        unify_functor(ld, h, def, how) || return false
        thehead != 0 && PL_put_term(ld, thehead, h)
        return true
    end
    m = gd.modules[def.module_]
    if (how & GP_QUALIFY) == 0 &&
        (m.index == ctx.index || ((how & GP_HIDESYSTEM) != 0 && (m.flags & M_SYSTEM) != 0))
        unify_functor(ld, head, def, how) || return false
        thehead != 0 && PL_put_term(ld, thehead, head)
    else
        tmp = PL_new_term_ref(ld)
        (
            PL_unify_functor(ld, head, mk_sym(T, :(:)), 2) &&
            _PL_get_arg(ld, 1, head, tmp) &&
            PL_unify_atom(ld, tmp, m.atom) && _PL_get_arg(ld, 2, head, tmp) &&
            unify_functor(ld, tmp, def, how)
        ) || return false
        thehead != 0 && PL_put_term(ld, thehead, tmp)
    end
    return true
end

# ── clause/2, a non-deterministic foreign predicate (pl-comp.c; NF2, docs/architecture.md) ────────────────
# PORT: pl-comp.c unify_atom_compound
# DIVERGES: on the WORDS (`_deref_loc`): an atom word against a compound word whose functor has that name
# and arity 0.
"Unify `t1` and `t2`, an atom also matching the zero-arity compound of its name (pl-comp.c)."
function unify_atom_compound(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Bool where {T}
    if !PL_unify(ld, t1, t2)
        k1, w1, _ = _deref_loc(ld, -(t1 + 1))               # Word p1 = valTermRef(t1); deRef(p1)
        k2, w2, _ = _deref_loc(ld, -(t2 + 1))               # Word p2 = valTermRef(t2); deRef(p2)
        if k1 == DU_WORD && isAtomW(w1) && k2 == DU_WORD && _is_gcompound(w2)
            f = ld.gstack[valPtr(w2)]                       # FunctorDef fd = valueFunctor(functorTerm(*p2))
            nameFunctor(ld.functors, f) == w1 && arityFunctor(ld.functors, f) == 0 &&
                return true
        elseif k2 == DU_WORD && isAtomW(w2) && k1 == DU_WORD && _is_gcompound(w1)
            f = ld.gstack[valPtr(w1)]
            nameFunctor(ld.functors, f) == w2 && arityFunctor(ld.functors, f) == 0 &&
                return true
        end
        return false
    end
    return true
end

# PORT: pl-comp.c unify_head
# DIVERGES: the database `gd` is an argument (`PL_strip_module`'s); the module is an index (0: NULL).
"Unify the head `h` with the decompiled head `d`, ignoring their module qualifiers if need be (pl-comp.c)."
function unify_head(
    gd::PL_global_data{T}, ld::PL_local_data{T}, h::term_t, d::term_t
)::Bool where {T}
    if !unify_atom_compound(ld, h, d)
        h1 = PL_new_term_ref(ld)
        d1 = PL_new_term_ref(ld)
        (h1 == 0 || d1 == 0) && return false
        m = 0                                               # Module m = NULL
        ok, m = PL_strip_module(gd, ld, h, m, h1)
        ok || return false
        ok, m = PL_strip_module(gd, ld, d, m, d1)
        ok || return false
        return unify_atom_compound(ld, h1, d1)
    end
    return true
end

# PORT: pl-comp.c protected_predicate
# DIVERGES: the database `gd` is an argument. The `protect_static_code` and `iso` flags are bits of the
# mask (`truePrologFlag`; set by `set_prolog_flag/2`, R2 F1b): a foreign predicate is always protected, a static one
# while either flag is true.
"Whether `def`'s clauses may not be read; if so `permission_error(access, private_procedure, PI)` is raised (pl-comp.c)."
function protected_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Bool where {T}
    protect_static_code = truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE)
    if (def.flags & P_FOREIGN) != 0 ||
        (
        (def.flags & (P_DYNAMIC | P_CLAUSABLE)) == 0 &&
        (protect_static_code || truePrologFlag(ld, PLFLAG_ISO))
    )
        proc = getDefinitionProc(gd, def)
        PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :access), mk_sym(T, :private_procedure), proc
        )
        return true
    end
    return false
end

# PORT: pl-comp.c clause as clause_ndet
# DIVERGES: named `clause_ndet`: `clause` is the kernel's clause struct (pl-incl.jl). The state is a record of
# `ld.clause_contexts` (a `clause_choice`), its index the `REDO_PTR` context (design D3); `chp_buf`, upstream's
# C-stack buffer, is the local data's scratch `chp_scratch` (as S_STATIC's; no Prolog runs during the call),
# and `k == 0` is upstream's `chp == &chp_buf`. THE CLAUSE IS DECOMPILED INTO ITS TWO SIDES: upstream's
# `decompile(clause, term)` into a fresh `term`, then `get_head_and_body_clause(term, h, b)`, is
# `decompile!(clause, h, b)` into the fresh `h` and `b` (a fact's body `true`), so `term` is not made. Upstream
# puts fresh variables into `h` and `b` after a failed attempt (`PL_put_variable`: they point into `term`, which
# the rewind removes); here they hold variables older than the foreign frame, which the rewind unbinds — and the
# kernel's `PL_put_variable` makes a global cell, which the rewind would free under them — so it is not done.
# `h` and `b` are made after the control switch, where upstream makes `term`, `h` and `b` before it: the
# FRG_CUTTED call (`discardForeignFrame`, its arguments `h0 == 0`) uses none, and makes no global cells here.
# SINCE D1 clause/3, `'$clause'/4` and `'$rule'/3` are served too: `ref` (arity >= 3) is unified with the
# clause's reference (`PL_unify_clref`, the clause blobs of src/pl-dbref.jl) in the loop below, and a `ref` that is
# bound answers BY REFERENCE (first-call branch: `PL_get_clref`, `protected_predicate`, `unify_definition`'s
# bound-head branch, `CLAUSE_TYPE_MASK`, `unify_head`), with no choice point; `bindings` (arity 4) is
# `decompile!`'s list of the clause variables. The by-reference branch computes `hflags` by
# `get_head_and_body_clause` on the clause term built from the two sides (`_rule_term`), as upstream does on
# `decompile`'s term. A `GOAL_CLAUSE` has no reference a program can get, as upstream (pl-trace.c:2620 leaves `$call/1` out).
# `IS_RULE` (`'$rule'/2`, since SSU1) builds upstream's `term` from the
# two sides: `Neck(h, b)`, its functor `clause_functor(clause)`, or `h` alone for a fact (`decompile` of a
# `UNIT_CLAUSE` gives the bare head), and unifies it with `body`; `head` only selects the predicate and the
# clauses (`argv`), as upstream's.
"clause/2's (`flags` `IS_CLAUSE`) or `'\$rule'/2`'s (`IS_RULE`) enumeration (pl-comp.c `clause()`): unify `head` and `body` with each clause in turn, one per answer."
function clause_ndet(
    ld::PL_local_data{T}, head::term_t, body::term_t, ref::term_t, bindings::term_t,
    PL__ac::Int, PL__ctx::control_t{T}, flags::Int
)::foreign_t where {T}
    gd = _query_gd(ld)
    pool = ld.clause_contexts
    fr = ld.environment_frame
    module_ = 0                                             # Module module = NULL
    # term_t term, h, b = PL_new_term_ref(): made after the switch below (FRG_CUTTED uses none)
    rc = false

    PL__ac < 3 && (ref = 0)                                 # if ( CTX_ARITY < 3 ) ref = 0
    PL__ac < 4 && (bindings = 0)                            # if ( CTX_ARITY < 4 ) bindings = 0

    ctl = PL_foreign_control(PL__ctx)
    k = 0                                                   # (the state's index: 0 while it is none or chp_buf)
    if ctl == FRG_FIRST_CALL
        if ref != 0 && !PL_is_variable(ld, ref)             # clause/3 by reference
            rc1, rcl = PL_get_clref(gd, ld, ref)
            if rc1 != 0
                rcl = rcl::Clause{T}
                rc1 < 0 &&                                  # erased clause
                    (PL__ac < 4 || foreignLocalClause(gd, ld, rcl)) &&      # SYNC 11.0.4: 3e6d374f2
                    return FFALSE
                protected_predicate(gd, ld, rcl.predicate) && return FFALSE
                h = PL_new_term_ref(ld)
                b = PL_new_term_ref(ld)
                decompile!(ld, rcl, h, b, bindings) || return FFALSE    # decompile(clause, term, bindings)
                term = _rule_term(ld, rcl, h, b)
                def = rcl.predicate
                if (rcl.flags & GOAL_CLAUSE) != 0
                    tmp = head
                else
                    tmp = PL_new_term_ref(ld)
                    # (swipl-devel 18168e62 pl-comp.c:7386: the head is seen from the caller's context module)
                    unify_definition(
                        gd, ld, gd.modules[contextModule(gd, ld, fr)], head, def, tmp, 0
                    ) ||
                        return FFALSE
                end
                h2 = PL_new_term_ref(ld)
                b2 = PL_new_term_ref(ld)
                ok, _, hflags = get_head_and_body_clause(gd, ld, term, h2, b2, 0)
                ok || return FFALSE
                (rcl.flags & CLAUSE_TYPE_MASK) != hflags && return FFALSE
                unify_head(gd, ld, tmp, h2) || return FFALSE
                PL_unify(ld, body, (flags & IS_CLAUSE) != 0 ? b2 : term) && return FTRUE
            end
            return FFALSE
        end
        proc = get_procedure(gd, ld, head, GP_FIND | GP_REF)    # (SYNC: 11.1.0 ff01f74d8)
        proc === nothing && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        if !isDefinedProcedure(gd, proc) && (def.flags & P_AUTOLOAD) != 0
            def = try
                trapUndefined(gd, ld, def)
            catch                                           # a Julia error of the autoloader (S13HOLD7): the C has no such exit
                releaseProcedureRef(proc)
                rethrow()
            end
        end

        if protected_predicate(gd, ld, def)
            releaseProcedureRef(proc)
            return FFALSE
        end
        dref = pushPredicateAccessObj!(ld, gd, def)
        releaseProcedureRef(proc)                           # def is now accessed (or there is no access: the same release)
        dref.predicate === nothing && return FFALSE         # if ( !(dref=pushPredicateAccessObj(def)) ) return false

        chp_null = true                                     # chp = NULL
        # The frame's generation is the access object's, as upstream stores it (pl-comp.c:7413). It is NOT the generation
        # `setGenerationFrame` took at the call: `trapUndefined` above can load a library (the autoloader) and `pushPredicateAccessObj!`
        # reads the generation after it (audit D-0713 (3): clause/2 on a predicate declared `autoload/2` raised the assert that stood here).
        ld.frames[fr].generation = dref.generation          # setGenerationFrameVal(environment_frame, dref->generation)
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)             # chp = CTX_PTR
        def = ((pool.states[k].cref::ClauseRef{T}).clause::Clause{T}).predicate
        chp_null = false
    elseif ctl == FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)             # chp = CTX_PTR
        def = ((pool.states[k].cref::ClauseRef{T}).clause::Clause{T}).predicate
        popPredicateAccess!(ld, def)
        free_foreign_state!(pool, k)                        # freeForeignState(chp, sizeof(*chp))
        return FTRUE
    else
        @assert false "clause/2: control $ctl"
        return FFALSE
    end
    h = PL_new_term_ref(ld)                                 # term_t h = PL_new_term_ref()
    b = PL_new_term_ref(ld)                                 # term_t b = PL_new_term_ref()

    if def.arity > 0
        ok, module_, mref = PL_strip_module_ref(gd, ld, head, module_, head, 0)    # (SYNC: 11.1.0 77c3148da)
        if !ok
            # upstream returns here without freeing a REDO's `chp` (only a cyclic qualifier fails)
            popPredicateAccess!(ld, def)
            return FFALSE
        end
        releaseModuleRef(mref)                              # only needed the plain head
        argv = _head_argv(ld, def, head)                    # argTermP(*argv, 0)
    else
        argv = argv_cells(ld, 0)                            # argv = NULL
    end

    if chp_null
        chp = ld.chp_scratch                                # chp = &chp_buf
        chp.cref = nothing
        chp.key = word(0)
        cref = firstClause!(ld, argv, generationFrame(ld.frames[fr]), def, chp)
    else
        chp = pool.states[k]
        cref = nextClause!(ld, chp, argv, generationFrame(ld.frames[fr]), def)
    end

    fid = PL_open_foreign_frame(ld)
    if fid != 0                                             # else goto out
        while cref !== nothing
            clause = cref.clause::Clause{T}

            if decompile!(ld, clause, h, b, bindings)       # decompile(clause, term, bindings)
                rc2 = if (flags & IS_CLAUSE) != 0
                    # get_head_and_body_clause(term, h, b, NULL, &hflags), by decompile!
                    unify_head(gd, ld, head, h) && PL_unify(ld, b, body)
                else
                    PL_unify(ld, _rule_term(ld, clause, h, b), body)   # PL_unify(term, body)
                end
                rc2 = rc2 && (ref == 0 || PL_unify_clref(gd, ld, ref, clause))   # if ( rc2 && ref )

                if rc2
                    if chp.cref === nothing
                        rc = true
                        break                               # goto out
                    end
                    if k == 0                               # chp == &chp_buf
                        k = alloc_foreign_state!(pool)      # allocForeignState(sizeof(*chp))
                        heap = pool.states[k]
                        heap.cref = chp.cref                # *chp = chp_buf
                        heap.key = chp.key
                        chp = heap
                    end

                    PL_close_foreign_frame(ld, fid)
                    return PL_retry_address(k)              # ForeignRedoPtr(chp)
                end
                # PL_put_variable(h); PL_put_variable(b): not needed here (above)
            elseif ld.exception_term != 0
                break                                       # goto out
            end

            PL_rewind_foreign_frame(ld, fid)
            if def.arity > 0                                # if ( argv ): "argv may be corrupted in GC"
                argv = _head_argv(ld, def, head)
            end
            cref = nextClause!(ld, chp, argv, generationFrame(ld.frames[fr]), def)
        end
    end

    # out:
    fid != 0 && PL_close_foreign_frame(ld, fid)
    k != 0 && free_foreign_state!(pool, k)                  # if ( chp != &chp_buf ) freeForeignState(chp)
    popPredicateAccess!(ld, def)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-comp.c IS_CLAUSE
"`clause()`'s flag: clause/2 — the clause split into its head and body (pl-comp.c)."
const IS_CLAUSE = Int(0x1)
# PORT: pl-comp.c IS_RULE
"`clause()`'s flag: `'\$rule'/2` — the whole clause term, its neck included (pl-comp.c)."
const IS_RULE = Int(0x2)

# PORT: pl-comp.c clause_functor
# The pin cbf4e189 plus upstream fix ea1b569bd (BP2, a named backport): it takes the flags, not the clause.
# DIVERGES: the functor WORD (`_err_functor`, the kernel's `FUNCTOR_…`), read through `ld`'s functor table.
"The neck for the SSU clause flags `flags`: the functor word of `:-/2`, `=>/2` or `?=>/2` (pl-comp.c)."
function clause_functor(ld::PL_local_data{T}, flags::UInt32)::word where {T}
    ssu = flags & CLAUSE_SSU_FLAGS
    ssu == 0 && return _err_functor(ld, Symbol(":-"), 2)                # FUNCTOR_prove2
    ssu == SSU_COMMIT_CLAUSE && return _err_functor(ld, Symbol("=>"), 2) # FUNCTOR_ssu_commit2
    ssu == SSU_CHOICE_CLAUSE && return _err_functor(ld, Symbol("?=>"), 2) # FUNCTOR_ssu_choice2
    @assert false "clause_functor: both SSU necks"                     # default: assert(0)
    return word(0)
end

# ORIGINAL (SSU1): upstream's `term` of `decompile(clause, term)` for `IS_RULE`, from the two sides
# `decompile!` filled — `Neck(h, b)` (pl-comp.c:6305-6311), or for a fact the bare head (:6287-6291).
"A new term reference holding the clause term `decompile` gives: `clause_functor(clause)(h, b)`, or `h` for a fact."
function _rule_term(
    ld::PL_local_data{T}, clause::Clause{T}, h::term_t, b::term_t
)::term_t where {T}
    term = PL_new_term_ref(ld)
    if (clause.flags & UNIT_CLAUSE) != 0
        PL_put_term(ld, term, h)
    else
        PL_cons_functor(ld, term, clause_functor(ld, clause.flags), h, b)
    end
    return term
end

# PORT: pl-comp.c clause as pl_clauseva_va
# (PRED_IMPL("clause", va, clause, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC); registered for clause/2 by
# PRED_SHARE, pl-comp.c:9267)
# (shared by clause/2, clause/3 and `'$clause'/4`: `A3` and `A4` are read only when `PL__ac` says they are there)
"`clause(:Head, ?Body)`, `clause(:Head, ?Body, ?Ref)`, `'\$clause'(:Head, ?Body, ?Ref, -Bindings)` (pl-comp.c): `Head :- Body` is a clause of a predicate, one per answer."
function pl_clauseva_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return clause_ndet(ld, A1, A2, A3, A4, PL__ac, PL__ctx, IS_CLAUSE)
end

# PORT: pl-comp.c rule as pl_ruleva_va
# (PRED_IMPL("rule", va, rule, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC); registered for `'$rule'/2` by
# PRED_SHARE, pl-comp.c:9270)
# (shared by `'$rule'/2` and `'$rule'/3`, since D1)
"`'\$rule'(:Head, -Rule)`, `'\$rule'(:Head, -Rule, ?Ref)` (pl-comp.c): `Rule` is a whole clause of a predicate — `H :- B`, `H => B`, `?=>(H, B)` or a fact's head — one per answer."
function pl_ruleva_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return clause_ndet(ld, A1, A2, A3, A4, PL__ac, PL__ctx, IS_RULE)
end

# PORT: pl-comp.c nth_clause as pl_nth_clause3_va
# (PRED_IMPL("nth_clause", 3, nth_clause, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC); the table's PRED_DEF flags META|NDET, pl-comp.c:9276, win)
# DIVERGES: the state `Cref` (`clause`, `index`) is a record of `ld.clause_contexts` (clause/2's pool, a `clause_choice`): its
# `cref` is `Cref.clause`, its `key` word holds `Cref.index`, and its pool index is the `REDO_PTR` context (design D3).
# No `acquire_def`/`release_def`: the access `pushPredicateAccessObj` took pins the generation, so clause GC releases no clause the walk hands out. The return values of the two final unifications are IGNORED, as upstream's (so
# `nth_clause(p(_), a, R)` still enumerates and binds `R`).
"`nth_clause(?Pred, ?Index, ?Ref)` (pl-comp.c): `Ref` is the `Index`th visible clause of `Pred`, in either direction, one per answer."
function pl_nth_clause3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pool = ld.clause_contexts
    fr = ld.environment_frame
    p, n, ref = PL__t0, PL__t0 + 1, PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)

    if ctl == FRG_CUTTED                                    # if ( CTX_CNTRL == PL_PRUNED )
        k = PL_foreign_context_address(PL__ctx)             # cr = CTX_PTR
        if k != 0
            def = ((pool.states[k].cref::ClauseRef{T}).clause::Clause{T}).predicate
            popPredicateAccess!(ld, def)
            free_foreign_state!(pool, k)
        end
        return FTRUE
    end

    if !PL_is_variable(ld, ref)
        rc, clause = PL_get_clref(gd, ld, ref)
        if rc == 1                                          # PL_get_clref(ref, &clause) == true
            clause = clause::Clause{T}
            (clause.flags & GOAL_CLAUSE) != 0 && return FFALSE   # I do not belong to a predicate
            def = clause.predicate
            dref = pushPredicateAccessObj!(ld, gd, def)
            dref.predicate === nothing && return FFALSE     # if ( !(dref = pushPredicateAccessObj(def)) ) return false
            generation = dref.generation
            i = 1
            cref = def.impl_clauses.first_clause
            while cref !== nothing
                if cref.clause === clause
                    m = gd.modules[contextModule(gd, ld, fr)]     # Module m = contextModule(LD->environment)
                    ok =
                        PL_unify_integer(ld, n, i) &&
                        unify_definition(gd, ld, m, p, def, 0, 0)
                    popPredicateAccess!(ld, def)
                    return ok ? FTRUE : FFALSE
                end
                visibleClauseCNT(ld, cref.clause::Clause{T}, generation) && (i += 1)
                cref = cref.next
            end
            popPredicateAccess!(ld, def)
        end
        return FFALSE
    end

    if ctl == FRG_FIRST_CALL
        proc = get_procedure_find(gd, ld, p)                # get_procedure(p, &proc, 0, GP_FIND)
        (proc === nothing || (proc.definition.flags & P_FOREIGN) != 0) && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        dref = pushPredicateAccessObj!(ld, gd, def)
        dref.predicate === nothing && return FFALSE         # if ( !(dref = pushPredicateAccessObj(def)) ) return false
        generation = dref.generation
        cref = def.impl_clauses.first_clause
        while cref !== nothing && !visibleClauseCNT(ld, cref.clause::Clause{T}, generation)
            cref = cref.next
        end
        if cref === nothing
            popPredicateAccess!(ld, def)
            return FFALSE
        end

        i = PL_get_integer(ld, n)
        if i !== nothing                                    # proc and n specified
            i -= 1                                          # 0-based
            while i > 0 && cref !== nothing
                cref = cref.next
                while cref !== nothing &&
                      !visibleClauseCNT(ld, cref.clause::Clause{T}, generation)
                    cref = cref.next
                end
                i -= 1
            end
            popPredicateAccess!(ld, def)
            if i == 0 && cref !== nothing
                return PL_unify_clref(gd, ld, ref, cref.clause::Clause{T}) ? FTRUE : FFALSE
            end
            return FFALSE
        end

        k = alloc_foreign_state!(pool)                      # cr = allocForeignState(sizeof(*cr))
        pool.states[k].cref = cref
        pool.states[k].key = word(1)                        # cr->index = 1
        ld.frames[fr].generation = generation               # setGenerationFrameVal(environment_frame, generation)
    else
        k = PL_foreign_context_address(PL__ctx)             # cr = CTX_PTR
        def = ((pool.states[k].cref::ClauseRef{T}).clause::Clause{T}).predicate
        generation = generationFrame(ld.frames[fr])
    end

    cr = pool.states[k]
    PL_unify_integer(ld, n, Int(cr.key))
    PL_unify_clref(gd, ld, ref, (cr.cref::ClauseRef{T}).clause::Clause{T})

    cref = (cr.cref::ClauseRef{T}).next
    while cref !== nothing && !visibleClauseCNT(ld, cref.clause::Clause{T}, generation)
        cref = cref.next
    end
    if cref !== nothing
        cr.cref = cref
        cr.key = word(Int(cr.key) + 1)                      # cr->index++
        return PL_retry_address(k)                          # ForeignRedoPtr(cr)
    end

    free_foreign_state!(pool, k)                            # freeForeignState(cr, sizeof(*cr))
    popPredicateAccess!(ld, def)
    return FTRUE
end

# ── '$clause_term_position'/3 (pl-comp.c, the source level debugger) ────────────────────────────
# PORT: pl-comp.c find_code1
# (pl-comp.c:8492 at the pin 18168e62; `PC`, `fop`, `ctx` as upstream's, `PC[1]` is the operand after the instruction)
# DIVERGES: a position is a `Code` (1-based into the clause's code vector), so `ctx == PC[1]` reads `codes[pc + 1]`.
"The first instruction at or after `PC` that is `fop` with first operand `ctx` (pl-comp.c)."
function find_code1(
    gd::PL_global_data{T}, PC::Code{T}, fop::code, ctx::code
)::Code{T} where {T}
    while true
        op = fetchop(gd, PC)
        (fop == op && ctx == PC.codes[PC.pc + 1]) && return PC
        @assert op != I_EXIT
        PC = stepPC(gd, PC)
    end
end

# PORT: pl-comp.c find_if_then_end
# (pl-comp.c:8507 at the pin 18168e62)
# DIVERGES: `base` is not read (upstream passes it to its debug message only), so it is not an argument; jump operands are
# read as non-negative `Int`s, as the decompiler reads them (the kernel's jumps are forward).
"The position of the `C_END` closing the if-then construct whose condition ends at `PC` (pl-comp.c)."
function find_if_then_end(gd::PL_global_data{T}, PC::Code{T})::Code{T} where {T}
    while true
        op = fetchop(gd, PC)
        nextpc = stepPC(gd, PC)
        op == C_END && return PC
        @assert op != I_EXIT
        if op == C_OR
            jmploc = Code{T}(PC.codes, PC.literals, nextpc.pc + Int(PC.codes[PC.pc + 1]))
            PC = Code{T}(PC.codes, PC.literals, jmploc.pc + Int(PC.codes[jmploc.pc - 1]))
        elseif op == C_NOT
            PC = Code{T}(PC.codes, PC.literals, nextpc.pc + Int(PC.codes[PC.pc + 2]))
        elseif op == C_SOFTIF || op == C_IFTHENELSE || op == C_FASTCOND
            elseloc = Code{T}(PC.codes, PC.literals, nextpc.pc + Int(PC.codes[PC.pc + 2]))
            PC = Code{T}(PC.codes, PC.literals, elseloc.pc + Int(PC.codes[elseloc.pc - 1]))
        elseif op == C_IFTHEN
            cutloc = find_code1(gd, nextpc, C_CUT, PC.codes[PC.pc + 1])
            e = find_if_then_end(gd, Code{T}(PC.codes, PC.literals, cutloc.pc + 2))  # returns the location of C_END
            PC = Code{T}(PC.codes, PC.literals, e.pc + 1)
        else
            PC = nextpc
        end
    end
end

# PORT: pl-comp.c add_node
"Add the argument number `n` to the open list `tail` (pl-comp.c); the term reference `tail` moves to the new tail."
function add_node(ld::PL_local_data{T}, tail::term_t, n::Int)::Bool where {T}
    h = PL_new_term_ref(ld)
    rval = PL_unify_list(ld, tail, h, tail) && PL_unify_integer(ld, h, n)
    PL_reset_term_refs(ld, h)
    return rval
end

# PORT: pl-comp.c add_1_if_not_at_end
"Add argument number 1 to `tail` unless only variable-clearing instructions are left before `endpc` (pl-comp.c)."
function add_1_if_not_at_end(
    ld::PL_local_data{T}, PC::Code{T}, endpc::Int, tail::term_t
)::Nothing where {T}
    gd = _query_gd(ld)
    while PC.pc < endpc && (fetchop(gd, PC) == C_VAR || fetchop(gd, PC) == C_VAR_N)
        PC = stepPC(gd, PC)
    end
    PC.pc != endpc && add_node(ld, tail, 1)
    return nothing
end

# PORT: pl-comp.c $clause_term_position as pl_clause_term_position3_va
# (PRED_IMPL("$clause_term_position", 3, clause_term_position, 0), pl-comp.c:8629 at the pin 18168e62; the table's PRED_DEF flags 0, :9269)
# DIVERGES: positions are 1-based `Code` indexes, so `pcoffset` (0-based, the argument) is `loc = pcoffset + 1`, and `end` is `code_size`
# (upstream `&PC[code_size - 1]`, the final exit), compared as the integers `.pc`; `jmp` operands read as `Int`; the debug
# messages (`DEBUG(MSG_SRCLOC, …)`) are left out. The walk's `I_EXIT*` arm leaves `PC` unchanged when `loc != nextpc`, as upstream's
# `continue` does; see the private register for what that does.
"`'\$clause_term_position'(+ClauseRef, +PCoffset, -TermPos)` (pl-comp.c): the list of argument numbers that leads from the clause term to the subterm whose call has `PCoffset` as its continuation."
function pl_clause_term_position3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    tail = PL_copy_term_ref(ld, A3)

    rc, clause = PL_get_clref(gd, ld, A1)
    rc == 0 && return FFALSE                                # !PL_get_clref(A1, &clause): an erased clause (-1) goes on
    clause = clause::Clause{T}
    pcoffset = PL_get_integer_ex(ld, A2)
    pcoffset === nothing && return FFALSE
    code_size = length(clause.codes)
    if pcoffset < 0 || pcoffset > code_size
        PL_error(
            ld, "", 0, "not in clause executable code", ERR_DOMAIN,
            mk_sym(T, :program_counter), A2
        )
        return FFALSE
    end

    PC = Code(clause, 1)
    loc = 1 + pcoffset                                      # loc = &PC[pcoffset]
    endpc = code_size                                       # end = &PC[clause->code_size - 1]: forget the final I_EXIT
    @assert fetchop(gd, Code(clause, endpc)) in
        (I_EXIT, I_EXITFACT, I_EXITCATCH, I_EXITRESET)

    pcoffset == code_size && return PL_unify_atom(ld, A3, mk_sym(T, :exit)) ? FTRUE : FFALSE

    (clause.flags & GOAL_CLAUSE) != 0 && add_node(ld, tail, 2)       # $call :- <Body>

    codes, literals = clause.codes, clause.literals
    while PC.pc < loc
        op = fetchop(gd, PC)
        nextpc = stepPC(gd, PC)

        if op == I_ENTER || op == I_SSU_CHOICE || op == I_SSU_COMMIT
            if loc == nextpc.pc
                add_node(ld, tail, 1)
                return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
            end
            add_node(ld, tail, 2)
            PC = nextpc
            continue
        elseif op == I_EXIT || op == I_EXITFACT || op == I_EXITCATCH || op == I_EXITRESET ||
            op == I_EXITCLEANUP
            loc == nextpc.pc && return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
            continue
        elseif op == C_OR || op == C_NOT || op == C_SOFTIF || op == C_IFTHENELSE ||
            op == C_FASTCOND || op == C_IFTHEN
            endloc = 0
            if op == C_OR                                   # C_OR <jmp1> <A> C_JMP <jmp2> <B>
                jmploc = Code{T}(codes, literals, nextpc.pc + Int(PC.codes[PC.pc + 1]))
                endloc = jmploc.pc + Int(PC.codes[jmploc.pc - 1])
                PC = nextpc
                if loc <= endloc                            # loc is in the disjunction
                    add_1_if_not_at_end(ld, Code{T}(codes, literals, endloc), endpc, tail)
                    if loc <= jmploc.pc                     # loc is in first branch
                        add_node(ld, tail, 1)
                        endpc = jmploc.pc - 2
                        continue
                    end
                    add_node(ld, tail, 2)                   # loc is in second branch
                    PC = jmploc
                    endpc = endloc
                    continue
                end
            elseif op == C_NOT                              # C_NOT <var> <jmp> <A> C_CUT <var>, C_FAIL, [C_JUMP <N>, C_VAR*]
                endloc = nextpc.pc + Int(PC.codes[PC.pc + 2])
                PC = nextpc
                endnot = endloc - 3
                if PC.codes[endnot] != C_CUT
                    endnot -= 2
                    @assert PC.codes[endnot] == C_CUT
                end
                if loc <= endnot                            # in the \+ argument
                    add_1_if_not_at_end(ld, Code{T}(codes, literals, endloc), endpc, tail)
                    add_node(ld, tail, 1)
                    endpc = endnot                          # C_CUT <var>, C_FAIL
                    continue
                elseif loc <= endloc
                    PL_error(
                        ld, "", 0, "not a possible continuation", ERR_DOMAIN,
                        mk_sym(T, :program_counter), A2
                    )
                    return FFALSE
                end
            elseif op == C_IFTHEN                           # C_IFTHEN <var> <A> C_CUT <var> <B> C_END
                cutloc = find_code1(gd, nextpc, C_CUT, PC.codes[PC.pc + 1])
                endloc =
                    find_if_then_end(gd, Code{T}(codes, literals, cutloc.pc + 2)).pc + 1
                PC = nextpc
                if loc <= endloc
                    add_1_if_not_at_end(ld, Code{T}(codes, literals, endloc), endpc, tail)
                    if loc <= cutloc.pc                     # a
                        add_node(ld, tail, 1)
                        PC = nextpc
                        endpc = cutloc.pc
                    else                                    # b
                        add_node(ld, tail, 2)
                        PC = Code{T}(codes, literals, cutloc.pc + 2)
                        endpc = endloc - 1                  # point at the C_END
                    end
                    continue
                end
            else                                            # C_SOFTIF, C_IFTHENELSE, C_FASTCOND: <IF> C_CUT <THEN> C_JMP <jmp2> <ELSE>
                elseloc = Code{T}(codes, literals, nextpc.pc + Int(PC.codes[PC.pc + 2]))
                cut = if op == C_IFTHENELSE
                    C_CUT
                elseif op == C_FASTCOND
                    C_FASTCUT
                else
                    C_SOFTCUT
                end
                endloc = elseloc.pc + Int(PC.codes[elseloc.pc - 1])
                if loc <= endloc
                    add_1_if_not_at_end(ld, Code{T}(codes, literals, endloc), endpc, tail)
                    if loc <= elseloc.pc                    # a->b
                        cutloc = find_code1(gd, nextpc, cut, PC.codes[PC.pc + 1])
                        add_node(ld, tail, 1)
                        if loc <= cutloc.pc                 # a
                            add_node(ld, tail, 1)
                            endpc = cutloc.pc
                            PC = nextpc
                        else                                # b
                            add_node(ld, tail, 2)
                            PC = Code{T}(codes, literals, cutloc.pc + 2)
                            endpc = elseloc.pc - 2
                        end
                        continue
                    end
                    add_node(ld, tail, 2)                   # c
                    PC = elseloc
                    endpc = endloc
                    continue
                end
            end
            add_node(ld, tail, 2)                           # after_construct: loc is after the construct
            PC = Code{T}(codes, literals, endloc)
            continue
        elseif op == I_CONTEXT                              # used to compile m:head :- body
            PC = nextpc
            add_node(ld, tail, 2)
            continue
        elseif op == B_UNIFY_FIRSTVAR || op == B_UNIFY_VAR  # child frame ptr after B_UNIFY_EXIT; see also '$break_pc'/3
            while true
                PC = nextpc
                op = fetchop(gd, PC)
                nextpc = stepPC(gd, PC)
                op == B_UNIFY_EXIT && break
            end
            if loc == nextpc.pc
                add_1_if_not_at_end(ld, nextpc, endpc, tail)
                return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
            end
            add_node(ld, tail, 2)
            PC = nextpc
            continue
        else
            if loc == nextpc.pc
                add_1_if_not_at_end(ld, nextpc, endpc, tail)
                return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
            end
            (codeTable(op).flags & VIF_BREAK) != 0 && add_node(ld, tail, 2)
            PC = nextpc
            continue
        end
    end

    return FFALSE                                           # fail; /* assert(0) */
end

# ── '$vmi_property'/2 and '$fetch_vm'/4 (pl-comp.c, the VM as Prolog terms) ──────────────────────
# PORT: pl-comp.c ca1_name
# (pl-comp.c:8072 at the pin 18168e62: `const char *ca1_name[]`, entry 0 is NULL)
# DIVERGES: a tuple of `Symbol`s indexed by the operand kind (`CA1_*`, from 1), so the NULL entry 0 is left out and
# `ca1_name[kind]` is upstream's `ca1_name[kind]`.
const ca1_name = (
    :proc,
    :lproc,
    :func,
    :data,
    :integer,
    :int64,
    :float,
    :string,
    :mpz,
    :mpq,
    :module,
    :var,
    :fvar,
    :chp,
    :foreign,
    :clauseref,
    :jump,
    :afunc,
    :trie_node
)

# PORT: pl-comp.c fill_ca1_info
# (pl-comp.c:8097-8104 at the pin 18168e629eab)
# DIVERGES: returns the table, the atom of each operand kind in `ca1_name`'s order (entry `i` for kind `i`), where
# upstream fills the static `ca1_info` once (no module-level mutable state here); its caller, `'$vmi_property'/2`,
# reads `ca1_info[kind]` as this tuple's entry `kind`.
"The atom naming each operand kind, `CA1_PROC` first (pl-comp.c)."
fill_ca1_info(::Type{T}) where {T} = map(n -> mk_sym(T, n), ca1_name)

# PORT: pl-comp.c lookup_vmi
# (pl-comp.c:8216-8236 at the pin 18168e629eab)
# DIVERGES: a scan of the code table by name (the lower-case table name, as pl-codetable.c spells it), where upstream
# fills a static hash table once under `L_MISC`; the opcode is returned (`nothing`: upstream's NULL), not the entry.
"The opcode whose table name is the atom `name`, or `nothing` (pl-comp.c)."
function lookup_vmi(::Type{T}, name::T)::Union{Nothing, code} where {T}
    k = sym_key(name)
    for i in 0:(length(_CODE_TABLE) - 1)                 # for(i=0; i<I_HIGHEST; i++)
        if sym_key(mk_sym(T, Symbol(lowercase(String(codeTable(code(i)).name))))) == k
            return code(i)
        end
    end
    return nothing
end

# PORT: pl-comp.c $vmi_property as pl_vmi_property2_va
# (PRED_IMPL("$vmi_property", 2, vmi_property, 0), pl-comp.c:8096 at the pin 18168e62; the table's PRED_DEF flags 0, :9265)
"`'\$vmi_property'(+VMI, ?Property)` (pl-comp.c): `break(Bool)`, whether the instruction can hold a break-point, or `argv(List)`, the kinds of its operands."
function pl_vmi_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    vname = PL_get_atom_ex(ld, A1)
    vname === nothing && return FFALSE
    op = lookup_vmi(T, vname)
    if op === nothing
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :vmi), A1)    # PL_existence_error("vmi", A1)
        return FFALSE
    end
    ci = codeTable(op)
    na = PL_get_name_arity(ld, A2)
    if na === nothing || na[2] != 1
        PL_error(ld, ERR_TYPE, mk_sym(T, :vmi_property), A2)   # PL_type_error("vmi_property", A2)
        return FFALSE
    end
    prop = _atom_name(na[1])
    arg = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, A2, arg)
    if prop == "break"
        return PL_unify_bool_ex(ld, arg, (ci.flags & VIF_BREAK) != 0) ? FTRUE : FFALSE
    elseif prop == "argv"
        ca1_info = fill_ca1_info(T)
        tail = PL_copy_term_ref(ld, arg)
        head = PL_new_term_ref(ld)
        for k in ci.argtype
            k == 0x00 && break
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_atom(ld, head, ca1_info[Int(k)])
            ) || return FFALSE
        end
        return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
    end
    PL_error(ld, ERR_DOMAIN, mk_sym(T, :vmi_property), A2)  # PL_domain_error("vmi_property", A2)
    return FFALSE
end

# ORIGINAL (S13DIVCOMP2): what an operand word is where upstream has one form (src/pl-vmi.jl § OPERANDS); `unify_vmi`,
# `'\$xr_member'/2` and `vm_compile_instruction` ask these three.
"Whether the `CA1_INTEGER` operand of the instruction `op` is a tagged word (`consInt`), not the plain integer."
_smallint_operand(op::code)::Bool =
    op == H_SMALLINT || op == B_SMALLINT || op == L_SMALLINT || op == T_SMALLINT ||
    op == T_TRY_SMALLINT || _ptrint_operand(op)

# ORIGINAL: the instructions whose tagged-word operand is `consPtrInt`'s (the VMIs of upstream that build it).
"Whether the `CA1_INTEGER` operand of `op` is a pointer-integer word (`consPtrInt`)."
_ptrint_operand(op::code)::Bool =
    op == H_PTRINT || op == B_PTRINT || op == T_PTRINT || op == T_TRY_PTRINT

"Whether the `CA1_DATA` operand `w` of the instruction `op` is the atom word itself: a wrapper's supervisor, or a compiled trie."
_data_word_operand(op::code, w::code)::Bool =
    op == S_CALLWRAPPER || op == S_TABLED ||
    ((op == T_ATOM || op == T_TRY_ATOM) && (w >> 32) == 0)

"The functor word the `CA1_FUNC` operand `w` of the instruction `op` holds: `T_FUNCTOR` and `T_TRY_FUNCTOR` hold it unpacked."
_func_operand_word(op::code, w::code)::word =
    op == T_FUNCTOR || op == T_TRY_FUNCTOR ? word(w) : functor_operand_word(w)

# PORT: pl-comp.c unify_vmi
# (pl-comp.c:7882 at the pin 18168e62)
# DIVERGES: the operands are the kernel's (src/pl-vmi.jl § OPERANDS): a literal operand (`CA1_DATA` of the unifying and
# `*_ATOM` instructions, `CA1_FLOAT`, `CA1_MPZ`, `CA1_MPQ`, `CA1_STRING`) is read through `PC.literals`, a procedure operand through
# `procs` (the clause's procedure table), a clause-reference operand through `crefs` (the supervisor's side table), a module operand is
# an index into the database's table, a functor operand is `functor_operand`'s packed word, an arithmetic function operand the index
# `functorArithFunction` reads; a compiled trie's `T_FUNCTOR` and `T_ATOM` and the atoms of a wrapper's supervisor hold the word
# itself, as upstream's. A pointer is an integer: `clause(P)` of a `CA1_CLAUSEREF` has the address of the clause's record, as `%p`
# elsewhere. `CA1_FOREIGN` takes upstream's arm of a build without `dladdr` (`PL_put_pointer(func)`): Julia has no such query, and the
# operand is the built-in's number in its dispatch table (src/pl-ext.jl). `CA1_TRIE_NODE` (`t_delay`) is upstream's default arm, its
# message included.
# The result is built with `PL_unify_functor` and the arguments' unification (upstream: `PL_unify_term`),
# the functor name being the instruction's lower-cased, as in `lookup_vmi`. An operand index past its table is the default arm too.
"The position after the instruction at `PC`, with term reference `t` unified with it as a term (`i_call(foo/1)`, `i_enter`), or `nothing` (pl-comp.c)."
function unify_vmi(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, PC::Code{T},
    procs::Vector{Procedure{T}}, crefs::Vector{ClauseRef{T}}
)::Union{Nothing, Code{T}} where {T}
    if decode(PC) == D_BREAK                                # a break-point: break(Instruction)
        t2 = PL_new_term_ref(ld)
        PL_unify_functor(ld, t, mk_sym(T, :break), 1) || return nothing
        _PL_get_arg(ld, 1, t, t2) || return nothing
        t = t2
    end
    op = fetchop(gd, PC)                                    # decode(replacedBreak(bp)) at a break-point
    ci = codeTable(op)
    nm = mk_sym(T, Symbol(lowercase(String(ci.name))))
    if ci.arguments == 0
        PL_unify_atom(ld, t, nm) || return nothing
        return stepPC(gd, PC)
    end
    lits = PC.literals
    nargs = count(!=(0x00), ci.argtype)
    av = PL_new_term_refs(ld, nargs)
    tmp = PL_new_term_ref(ld)                               # scratch: an argument of a built `Name/Arity`
    for an in 1:nargs
        kind = ci.argtype[an]
        w = PC.codes[PC.pc + an]
        a = av + an - 1
        if kind == CA1_VAR || kind == CA1_FVAR || kind == CA1_CHP
            PL_put_integer(ld, a, VARNUM(w)) || return nothing
        elseif kind == CA1_INTEGER || kind == CA1_JUMP
            # (scode)*bp++; the operand of a `*_SMALLINT` instruction is the tagged word (`consInt`, L1d step 4) where
            # upstream's is the plain integer (pl-comp.c:3027 `Output_1(ci, .., (scode)i)`), so print its value
            tagged = kind == CA1_INTEGER && _smallint_operand(op)
            PL_put_int64(ld, a, tagged ? valInt(w) : reinterpret(Int64, w)) ||
                return nothing
        elseif kind == CA1_WORD                             # code_get_word(bp, &w): one code word (CODES_PER_WORD is 1)
            PL_put_int64(ld, a, reinterpret(Int64, w)) || return nothing    # (sword)w
        elseif kind == CA1_DATA && _data_word_operand(op, w)
            PL_unify_atomic(ld, a, _atom_value(ld, word(w))) || return nothing    # code2word(*bp++)
        elseif kind == CA1_DATA
            li = if op == B_UNIFY_FC || op == B_UNIFY_VC || op == B_EQ_VC || op == B_NEQ_VC
                Int(w)
            else                                            # H_ATOM, B_ATOM, L_ATOM, a packed T_ATOM or T_TRY_ATOM
                atom_literal(w)
            end
            1 <= li <= length(lits) || return nothing
            PL_unify_atomic(ld, a, lits[li]) || return nothing
        elseif kind == CA1_FLOAT || kind == CA1_MPZ || kind == CA1_MPQ || kind == CA1_STRING
            1 <= w <= length(lits) || return nothing
            PL_unify_atomic(ld, a, lits[Int(w)]) || return nothing
        elseif kind == CA1_FUNC
            if op == T_FUNCTOR || op == T_TRY_FUNCTOR       # the functor word itself: (functor_t) *bp++
                fname = _atom_value(ld, nameFunctor(ld.functors, word(w)))
                fa = arityFunctor(ld.functors, word(w))
            else
                li = functor_literal(w)
                li <= length(lits) || return nothing
                fname = li == 0 ? mk_sym(T, Symbol("\$expr")) : lits[li]
                fa = functor_arity(w)
            end
            PL_unify_functor(ld, a, mk_sym(T, :/), 2) || return nothing
            _PL_get_arg(ld, 1, a, tmp)
            PL_unify_atomic(ld, tmp, fname) || return nothing
            _PL_get_arg(ld, 2, a, tmp)
            PL_unify_integer(ld, tmp, fa) || return nothing
        elseif kind == CA1_MODULE
            w != 0 && (PL_put_atom(ld, a, gd.modules[Int(w)].atom) || return nothing)   # I_DEPARTATM can have a NULL module
        elseif kind == CA1_LPROC
            1 <= w <= length(procs) || return nothing
            unify_functor(ld, a, procs[Int(w)].definition, GP_NAMEARITY) || return nothing
        elseif kind == CA1_PROC
            1 <= w <= length(procs) || return nothing
            unify_definition(
                gd, ld, MODULE_user(gd), a, procs[Int(w)].definition, 0,
                GP_QUALIFY | GP_NAMEARITY
            ) || return nothing
        elseif kind == CA1_CLAUSEREF
            1 <= w <= length(crefs) || return nothing
            cl = crefs[Int(w)].clause::Clause{T}            # cref->value.clause
            PL_unify_clref(gd, ld, a, cl) || return nothing     # SYNC: 10.1.21 68b32a4f5
        elseif kind == CA1_FOREIGN
            PL_put_pointer(ld, a, Int(w)) || return nothing # void *func = code2ptr(void*, *bp++)
        elseif kind == CA1_AFUNC
            fn, far = functorArithFunction(Int(w))
            PL_unify_functor(ld, a, mk_sym(T, :/), 2) || return nothing
            _PL_get_arg(ld, 1, a, tmp)
            PL_unify_atom(ld, tmp, mk_sym(T, fn)) || return nothing
            _PL_get_arg(ld, 2, a, tmp)
            PL_unify_integer(ld, tmp, far) || return nothing
        else                                                # default: CA1_TRIE_NODE
            Sdprintf(
                Serror(ld)::IOSTREAM, "Cannot list %d-th arg of %s (type=%d)\n", an,
                lowercase(String(ci.name)), Int(kind)
            )
            return nothing
        end
    end
    PL_unify_functor(ld, t, nm, nargs) || return nothing
    for an in 1:nargs
        _PL_get_arg(ld, an, t, tmp)
        PL_unify(ld, tmp, av + an - 1) || return nothing
    end
    return stepPC(gd, PC)
end

# PORT: pl-comp.c $fetch_vm as pl_fetch_vm4_va
# (PRED_IMPL("$fetch_vm", 4, fetch_vm, PL_FA_TRANSPARENT), pl-comp.c:8148 at the pin 18168e62; the table's PRED_DEF flags META, :9266)
# DIVERGES: positions are 1-based `Code` indexes, so `pcoffset` (0-based, the argument) is the index `1 + pcoffset` and `NextPC` is
# `next.pc - 1`. The code of a PROCEDURE is `definition.codes`, which has no length word: its length is `length(codes)` where
# upstream's `supervisorLength` walks to the first `I_EXIT` of a shared supervisor (the kernel's shared supervisors
# are `[I, I_EXIT]`, the same two words, except the `exit` block `[I_EXIT, I_EXIT]`, where that walk stops at the first
# word). A supervisor has no literal or procedure table; its clause references are in `definition.codes_crefs`; the two are
# read as one (`installed_supervisor`). An erased clause fails as upstream's (`PL_get_clref` is not `true`).
"`'\$fetch_vm'(+ClauseOrProc, +PC, -NextPC, -Instruction)` (pl-comp.c): the VM instruction at offset `PC` of a clause (or a predicate's supervisor) as a term, and the offset of the next one."
function pl_fetch_vm4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    codes = code[]
    lits = T[]
    procs = Procedure{T}[]
    crefs = ClauseRef{T}[]
    if PL_is_dbref(gd, ld, A1)
        rc, clause = PL_get_clref(gd, ld, A1)
        rc == 1 || return FFALSE                            # PL_get_clref(from, &clause) != true
        clause = clause::Clause{T}
        codes, lits, procs = clause.codes, clause.literals, clause.procedures
    else
        name, arity, mi = get_functor(gd, ld, A1, 0, 0, GF_PROCEDURE)
        arity < 0 && return FFALSE                          # !get_functor(…)
        proc = resolveProcedure(gd, name, arity, gd.modules[mi])
        codes, table = installed_supervisor(proc.definition)
        crefs = table.crefs
        isempty(codes) && return FFALSE                     # !base
    end
    len = length(codes)

    pcoffset = PL_get_intptr_ex(ld, A2)
    pcoffset === nothing && return FFALSE
    if pcoffset < 0 || pcoffset > len
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :program_counter), A2)
        return FFALSE
    end
    pcoffset == len && return FFALSE

    PC = Code{T}(codes, lits, 1 + pcoffset)                 # PC = base + pcoffset
    next = unify_vmi(gd, ld, A4, PC, procs, crefs)
    next === nothing && return FFALSE
    return PL_unify_int64(ld, A3, next.pc - 1) ? FTRUE : FFALSE     # next-base
end

# ── assert/1, assertz/1, asserta/1 (pl-comp.c) ───────────────────────────────────────────────
# PORT: pl-comp.c is_neck
# DIVERGES: returns `(neck, flags)` where upstream returns the Boolean and writes `*flags` through a
# pointer (since SSU1; before it, the SSU necks were refused): `flags` is `SSU_COMMIT_CLAUSE` for
# `=>/2`, `SSU_CHOICE_CLAUSE` for `?=>/2`, else 0 — upstream leaves `*flags` as the caller set it,
# and every caller sets it to 0. On the WORDS (f3b-5a): the compound's functor word compared with
# the necks' functors.
"Whether term reference `t` holds a rule — `Head :- Body`, `Head => Body` or `Head ?=> Body` — and its SSU clause flags (pl-comp.c)."
function is_neck(ld::PL_local_data{T}, t::term_t)::Tuple{Bool, UInt32} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # Word p = valTermRef(t); deRef(p)
    (k == DU_WORD && _is_gcompound(w)) || return (false, UInt32(0))   # isTerm(*p)
    prove, commit = mk_sym(T, Symbol(":-")), mk_sym(T, Symbol("=>"))
    choice = mk_sym(T, Symbol("?=>"))
    f = ld.gstack[valPtr(w)]                                # functor_t f = functorTerm(*p)
    fs = ld.functors
    f == lookupFunctorDef(fs, _atom_word!(ld, prove), 2) && return (true, UInt32(0))   # FUNCTOR_prove2
    f == lookupFunctorDef(fs, _atom_word!(ld, commit), 2) &&                           # FUNCTOR_ssu_commit2
        return (true, SSU_COMMIT_CLAUSE)
    f == lookupFunctorDef(fs, _atom_word!(ld, choice), 2) &&                           # FUNCTOR_ssu_choice2
        return (true, SSU_CHOICE_CLAUSE)
    return (false, UInt32(0))
end

# PORT: pl-comp.c get_head_and_body_clause
# DIVERGES: the module is an index into `gd`'s table, passed in and returned with the result (0 for
# upstream's NULL `m`); `flags` is returned (since SSU1) where upstream writes `*flags`: the SSU neck
# (`is_neck`), or `UNIT_CLAUSE` for a fact; the database `gd` is an argument.
"""
    get_head_and_body_clause(gd, ld, clause, head, body, m) -> (ok, m, flags)

Put the head and the body of the clause in term reference `clause` into `head` and `body` — a fact's
body is `true` — and return the head's module: `m`, or the one its qualifier names, and the clause's
flags: `SSU_COMMIT_CLAUSE` for `=>`, `SSU_CHOICE_CLAUSE` for `?=>`, `UNIT_CLAUSE` for a fact, else 0
(pl-comp.c).
"""
function get_head_and_body_clause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::term_t, head::term_t, body::term_t,
    m::Int
)::Tuple{Bool, Int, UInt32} where {T}
    neck, flags = is_neck(ld, clause)
    if neck
        _PL_get_arg(ld, 1, clause, head)                    # _PL_get_arg(1, clause, head)
        _PL_get_arg(ld, 2, clause, body)                    # _PL_get_arg(2, clause, body)
        ok, m = PL_strip_module_ex(gd, ld, head, m, head)
        ok || return (false, m, flags)
    else
        PL_put_term(ld, head, clause)                       # PL_put_term(head, clause): facts
        PL_put_atom(ld, body, mk_sym(T, Symbol("true")))    # PL_put_atom(body, ATOM_true)
        flags = UNIT_CLAUSE                                 # *flags = UNIT_CLAUSE
    end
    return (true, m, flags)
end

# PORT: pl-incl.h sourceloc
# DIVERGES: the file is its atom, the line an `Int`.
"A source location (pl-incl.h `sourceloc`): a file and a line in it."
struct sourceloc{T}
    file::T                                 # name of the file
    line::Int                               # line number
end

# PORT: pl-comp.c assert_term as assert_term!
# DIVERGES: returns the clause or `nothing`, upstream's NULL, the error raised; the database `gd` is
# an argument (upstream: GD); a module is an index into its table — `module_` 0 is upstream's NULL:
# the source module (`LD->modules.source`) when loading (`loc`), else `user` (`PL_strip_module_ex`).
# The clause is checked for cycles (`is_acyclic_cells`) and EXPORTED off its cells before it is
# compiled (`export_cells`, since L1f f3a: one variable map for head, body and `$variable_names`, no stamp,
# no export memo), because `compileClause` takes values without bindings:
# `representation_error(cyclic_term)` is raised here, where upstream's analysis raises it (after the
# procedure is looked up). A clause the static procedure's error rejects is left to Julia's garbage
# collector (upstream: `freeClause`). The consult path (`loc`, since R1f) is upstream's for a FIRST
# load (pl-srcfile.jl): the clause's file and line, its owner, `overruleImportedProcedure`,
# `redefineProcedure`, the source file's current procedure. `PL_CREATE_INCREMENTAL` (TB6) makes a
# new procedure incremental, `PL_CREATE_THREAD_LOCAL` thread-local (the clause goes to the calling thread's instance). The module's
# assert hook is inside `#ifdef O_PROLOG_HOOK`, which nothing defines at the pin: the C build has none (src/pl-modul.jl). System mode
# locks a new predicate as upstream does (`SYSTEM_MODE`), and a transaction is `assertDefinition!`'s (src/pl-proc.jl), as upstream's.
# THE COMPILER'S WARNINGS (since R1g): asked for when loading (`owner`), and printed after
# the clause is added — `compiler_warnings(Clause, Warnings)`, whose `Clause` is the clause
# reference, as upstream's (since D1: `PL_put_clref`; it was an unbound variable before clause blobs).
# SYNC: 11.1.0 ff01f74d8, 77c3148da, 840a6d0a3: this function finds the procedure, `assert_proc!` adds the clause. Loading a file (`loc`)
# pins the procedure: the source administration keeps it. Otherwise a counted reference is used, such that abolishing the predicate allows
# reclaiming it. See procedure GC in src/pl-proc.jl.
"""
    assert_term!(gd, ld, term, module_, where_, owner, loc, flags, ref) -> Clause, or nothing
    assert_term!(gd, ld, term, where_) -> Clause, or nothing

Compile the clause in term reference `term` and add it to its predicate — in the module its head
names, else `module_` (0: `user`, or the source module when loading) — of the database `gd`
(pl-comp.c). assert/1's path (`loc` nothing): at the start (`CL_START`) or the end (`CL_END`); a
predicate that is not yet defined becomes dynamic; a static one that is raises
`permission_error(modify, static_procedure, PI)`. The consult path (`loc` the clause's file and
line, `owner` the file loading it): the clause goes at the end of a static predicate the file
defines. `nothing` with the error raised when the clause is not callable, cyclic, or past
`MAXARITY`, or the predicate may not be defined.

If `ref` is not 0, assert[az]/2 is asserting a dynamic clause and `ref` is unified with a reference to
the new clause. Once the clause is visible, another thread may retract it and clause GC may reclaim it,
so it must not be accessed after it is added. The clause reference blob keeps the clause alive, so it
is made before the clause is added. The returned clause may only be compared against `nothing`, except
for the source (`owner`) case.
"""
function assert_term!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, term::term_t, module_::Int, where_::Int,
    owner::Union{Nothing, T}, loc::Union{Nothing, sourceloc{T}}, flags::Int, ref::term_t
)::Union{Nothing, Clause{T}} where {T}
    source_module = loc !== nothing ? ld.modules_source : 0
    tmp = PL_new_term_refs(ld, 4)
    tmp == 0 && return nothing
    head = tmp + 1
    body = tmp + 2
    warnings = owner !== nothing ? tmp + 3 : 0

    module_ == 0 && (module_ = source_module)

    ok, module_, mref = PL_strip_module_ex_ref(gd, ld, term, module_, tmp)
    ok || return nothing
    clause::Union{Nothing, Clause{T}} = nothing
    ok, mh, hflags = get_head_and_body_clause(gd, ld, tmp, head, body, module_)
    if ok
        name, arity = get_head_functor(ld, head, 0)
        if arity >= 0                                           # else not callable, arity too high
            mhead = gd.modules[mh]
            proc = _assert_procedure(gd, ld, name, arity, mhead, loc !== nothing)
            if proc !== nothing
                clause = try
                    assert_proc!(
                        gd, ld, proc, mhead, module_, head, body, where_, owner, loc,
                        flags,
                        ref,
                        warnings, hflags
                    )
                catch                                           # a Julia error: see `_held_update_event` (src/pl-proc.jl)
                    loc === nothing && releaseProcedureRef(proc)
                    releaseModuleRef(mref)
                    rethrow()
                end
                loc === nothing && releaseProcedureRef(proc)
            end
        end
    end
    # out:
    releaseModuleRef(mref)                                      # see module GC
    return clause
end

# ORIGINAL: the lookup of `assert_term`, apart: its two arms (`if ( loc )`) differ in the two functions they call.
"The procedure `name/arity` of `mhead` to add a clause to, pinned if `pin`, else with a counted reference; `nothing` with the error raised."
function _assert_procedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, mhead::module_t{T},
    pin::Bool
)::Union{Nothing, Procedure{T}} where {T}
    key = sym_key(name)
    proc = if pin
        isCurrentProcedure(key, arity, mhead)
    else
        isCurrentProcedureRef(ld, key, arity, mhead)
    end
    proc === nothing || return proc
    checkModifySystemProc(gd, ld, key, arity) || return nothing
    pin && return lookupProcedure(name, arity, mhead)
    return lookupProcedureRef(gd, ld, name, arity, mhead)
end

# PORT: pl-comp.c assert_proc as assert_proc!
# SYNC: 11.1.0 ff01f74d8, 840a6d0a3
# DIVERGES: as `assert_term!`.
"""
Compile the clause `head :- body` and add it to `proc` (pl-comp.c); the second half of `assert_term!`, whose arguments it takes. `mhead` is
the module of the head, `module_` the one of the body, and `hflags` tells the kind of the clause.
"""
function assert_proc!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, mhead::module_t{T},
    module_::Int, head::term_t, body::term_t, where_::Int, owner::Union{Nothing, T},
    loc::Union{Nothing, sourceloc{T}}, flags::Int, ref::term_t, warnings::term_t,
    hflags::UInt32
)::Union{Nothing, Clause{T}} where {T}
    if flags != 0 && !isDefinedProcedure(gd, proc)                 # (pl-comp.c:4915-4920 at 18168e629eab; TAB1 TB6)
        if (flags & PL_CREATE_INCREMENTAL) != 0
            tbl_set_incremental_predicate(gd, proc.definition, true)
        end
        if (flags & PL_CREATE_THREAD_LOCAL) != 0
            setAttrDefinition(ld, proc.definition, P_THREAD_LOCAL, true)
        end
    end
    # (*) A clause loaded from a file may define a local version of an imported predicate. This replaces the definition of `proc`, so we must do
    # so before compiling the clause, which records the definition in `clause.predicate` and decides on I_CONTEXT based on it.
    if loc !== nothing && !overruleImportedProcedure(gd, ld, proc, mhead)          # See (*)
        return nothing
    end

    if !is_acyclic_cells(ld, -(head + 1)) || !is_acyclic_cells(ld, -(body + 1))   # CYCLIC_HEAD, CYCLIC_BODY
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :cyclic_term))
        return nothing
    end
    # (pl-comp.c:4953-4969 at the pin; the CHECK_INTERRUPT retry since G1-C)
    #   for(;;)
    #   { h = valTermRef(head); b = valTermRef(body); deRef(h); deRef(b);
    #     rc = compileClause(&clause, h, b, proc, module, warnings, hflags);
    #     if ( rc == CHECK_INTERRUPT )
    #     { if ( PL_handle_signals() < 0 )
    #         return NULL;
    #       assert(!is_signalled());
    #       continue;
    #     }
    #     if ( rc != true )
    #       return NULL;
    #     break;
    #   }
    # The export is redone with each pass, as upstream reads the cells again: a collection moves them.
    local clause::Clause{T}
    while true
        ex = cell_export{T}()                                   # (L1f f3a: off the cells, one map)
        h = export_cells(ld, ex, -(head + 1))
        b = export_cells(ld, ex, -(body + 1))
        rc = compileClause(gd, ld, h, b, proc, gd.modules[module_], warnings, hflags; ex=ex)
        if rc isa boolex_t                                      # if ( rc == CHECK_INTERRUPT )
            @assert rc == CHECK_INTERRUPT
            PL_handle_signals(ld) < 0 && return nothing         # if ( PL_handle_signals() < 0 ) return NULL;
            @assert !is_signalled(ld)
            continue
        end
        rc === nothing && return nothing                        # if ( rc != true ) return NULL;
        clause = rc
        break
    end
    def = getProcDefinition(gd, ld, proc)
    if loc === nothing &&                                       # see releaseDefinition!
        (@atomic proc.flags) & PROC_PINNED == 0 &&
        def === proc.definition &&
        def === clause.predicate &&                             # freeClause! releases this
        LOAD_SEQ_CST(def, Val(:clause_refs)) > 0
        ATOMIC_ADD(def, Val(:clause_refs), 1)
        ATOMIC_OR(clause, Val(:flags), CL_DEF_REF)
    end

    # If loc is defined, we are called from '$record_clause'/2. This code takes care of
    # reconsult, redefinition, etc.
    if loc !== nothing
        sf = lookupSourceFile(gd, loc.file, true)::SourceFile{T}
        clause.line_no = loc.line % UInt32                      # an `int` stored in an `unsigned int`
        clause.source_no = UInt32(sf.index)
        own = owner === nothing ? loc.file : owner              # if ( !loc->file ) …: never
        of = if sym_key(own) == sym_key(loc.file)
            sf
        else
            lookupSourceFile(gd, own, true)::SourceFile{T}
        end
        clause.owner_no = UInt32(of.index)

        if proc !== of.current_procedure
            if _impl_any_defined(def)
                if !redefineProcedure(gd, ld, proc, of, 0)
                    freeClause!(gd, clause, ld)
                    return nothing
                end
            end
            # This `if` locks predicates as system predicates if we are in system mode, the predicate is
            # still undefined and is not dynamic or multifile (pl-comp.c:5015-5025; R2 LB2)
            if !isDefinedProcedure(gd, proc)
                if SYSTEM_MODE(ld)
                    (def.flags & P_LOCKED) == 0 && set(def, HIDE_CHILDS | P_LOCKED)
                elseif truePrologFlag(ld, PLFLAG_DEBUGINFO)
                    clear(def, HIDE_CHILDS)
                else
                    set(def, HIDE_CHILDS)
                end
            end
            addProcedureSourceFile(of, proc)
            of.current_procedure = proc
        end

        cref = assertProcedureSource(gd, ld, of, proc, clause)
        cref === nothing && return nothing                      # else clause = NULL (SSU1)
        clause = cref.clause::Clause{T}

        if warnings != 0 && !PL_get_nil(ld, warnings)
            fid = PL_open_foreign_frame(ld)
            cl = PL_new_term_ref(ld)
            PL_put_clref(gd, ld, cl, clause)
            rc = printMessage(                      # PL_FUNCTOR_CHARS, "compiler_warnings", 2,
                ld, :warning, _message_term(ld, :compiler_warnings, cl, warnings)
            )                                       #   PL_TERM, cl, PL_TERM, warnings
            PL_discard_foreign_frame(ld, fid)
            rc || return nothing
        end
        return clause
    end

    # assert[az]/1
    if (def.flags & P_DYNAMIC) == 0 && !implicitDynamicProcedure(gd, ld, proc)
        freeClause!(gd, clause, ld)                             # derror: freeClause(clause)
        return nothing
    end
    if ref != 0 && !PL_unify_clref(gd, ld, ref, clause)         # the reference before the clause is visible
        freeClause!(gd, clause, ld)                             # goto derror
        return nothing
    end
    cref = assertDynamicProcedure!(gd, ld, proc, clause, where_)
    cref === nothing && return nothing                          # (SSU1: add_ssu_clause refused it)
    return clause                                               # do not access; see above
end

assert_term!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, term::term_t, where_::Int
) where {T} = assert_term!(gd, ld, term, 0, where_, nothing, nothing, 0, 0)

"The database of the running query (`ld.GD`, set by `PL_open_query`): a built-in's GD."
function _query_gd(ld::PL_local_data{T})::PL_global_data{T} where {T}
    gd = ld.GD
    gd === nothing && error("a built-in that needs the database runs outside a query")
    return gd
end

# PORT: pl-comp.c assertz as pl_assertz1_va
# (PRED_IMPL("assertz", 1, assertz1, PL_FA_TRANSPARENT))
"`assertz/1` and `assert/1` (pl-comp.c): add the clause at the end of its predicate."
function pl_assertz1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return assert_term!(_query_gd(ld), ld, A1, CL_END) !== nothing ? FTRUE : FFALSE
end

# PORT: pl-comp.c asserta as pl_asserta1_va
# (PRED_IMPL("asserta", 1, asserta1, PL_FA_TRANSPARENT))
"`asserta/1` (pl-comp.c): add the clause at the start of its predicate."
function pl_asserta1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return assert_term!(_query_gd(ld), ld, A1, CL_START) !== nothing ? FTRUE : FFALSE
end

# PORT: pl-comp.c mustBeVar
"The argument `t` (the second of assert/2) must be unbound, else `uninstantiation_error` (pl-comp.c)."
function mustBeVar(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    if !PL_is_variable(ld, t)
        return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 2, t)
    end
    return true
end

# PORT: pl-comp.c assertz as pl_assertz2_va
# (PRED_IMPL("assertz", 2, assertz2, PL_FA_TRANSPARENT); registered as assert/2 and assertz/2)
"`assertz(+Clause, -Ref)` and `assert/2` (pl-comp.c): add the clause at the end, unify `Ref` with its reference."
function pl_assertz2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    mustBeVar(ld, A2) || return FFALSE
    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, A2) !==
        nothing
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-comp.c asserta as pl_asserta2_va
# (PRED_IMPL("asserta", 2, asserta2, PL_FA_TRANSPARENT))
"`asserta(+Clause, -Ref)` (pl-comp.c): add the clause at the start, unify `Ref` with its reference."
function pl_asserta2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    mustBeVar(ld, A2) || return FFALSE
    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, A2) !==
        nothing
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-comp.c record_clause
# DIVERGES: the database is the running query's (`_query_gd`); `ref` 0 is upstream's NULL. The
# source `-` is the start of the term read last (`LD->read_source`: `source_file_name`,
# `source_line_no`).
"Compile the clause `term` from loading the file `owner`, at the source location `source` (pl-comp.c)."
function record_clause(
    ld::PL_local_data{T}, term::term_t, owner::term_t, source::term_t, ref::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    a_owner = PL_get_atom_ex(ld, owner)
    a_owner === nothing && return false

    a = PL_get_atom(ld, source)
    if a !== nothing && sym_key(a) == sym_key(mk_sym(T, :-))
        f = ld.read_source.file
        line = ld.read_source.position.lineno
        @assert line != -1 && f !== nothing
        loc = sourceloc{T}(f, line)                             # source_file_name, source_line_no
    elseif PL_is_functor(ld, source, mk_sym(T, :(:)), 2)       # PL_is_functor(…, FUNCTOR_colon2)
        arg = PL_new_term_ref(ld)                               # file:line
        _PL_get_arg(ld, 1, source, arg)                         # _PL_get_arg(1, source, arg)
        file = PL_get_atom_ex(ld, arg)
        file === nothing && return false
        _PL_get_arg(ld, 2, source, arg)                         # _PL_get_arg(2, source, arg)
        line = PL_get_integer_ex(ld, arg)
        line === nothing && return false
        loc = sourceloc{T}(file, line)
    else
        return PL_type_error(ld, "source-location", source)
    end

    clause = assert_term!(gd, ld, term, 0, CL_END, a_owner, loc, 0, 0)
    if clause !== nothing
        if ref != 0
            @assert (clause.flags & CL_ERASED) == 0
            return PL_unify_clref(gd, ld, ref, clause)
        else
            return true
        end
    end
    return false
end

# PORT: pl-comp.c $record_clause as pl_record_clause3_va
# (PRED_IMPL("$record_clause", 3, record_clause, 0))
"`'\$record_clause'(+Term, +Owner, +Source)` (pl-comp.c): compile a clause from loading a file."
function pl_record_clause3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return record_clause(ld, A1, A2, A3, 0) ? FTRUE : FFALSE
end

# PORT: pl-comp.c $record_clause as pl_record_clause4_va
# (PRED_IMPL("$record_clause", 4, record_clause, 0))
"`'\$record_clause'(+Term, +Owner, +Source, -Ref)` (pl-comp.c): as the `/3`, and unify `Ref` with the clause's reference."
function pl_record_clause4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return record_clause(ld, A1, A2, A3, A4) ? FTRUE : FFALSE
end

# PORT: pl-comp.c start_aux as pl_start_aux2_va
# (PRED_IMPL("$start_aux", 2, start_aux, 0)) — pl-comp.c:5197-5214
# DIVERGES: `unify_definition(NULL, …)` has no context module, but GP_QUALIFY never consults it, so the kernel passes `user`;
# `unify_definition` wants an unbound head (its assertion), so a caller's bound `CurrentPred` is unified with a fresh
# reference's answer (`PL_unify`), as upstream's own `PL_unify` of the head would.
"`'\$start_aux'(+File, -CurrentPred)` (pl-comp.c): the predicate the loader of `File` is defining now, as `M:Name/Arity`, else `[]`."
function pl_start_aux2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    filename = PL_get_atom_ex(ld, A1)
    filename === nothing && return FFALSE
    sf = lookupSourceFile(gd, filename, true)::SourceFile{T}       # the reference is dropped by `$end_aux`
    proc = sf.current_procedure
    if proc !== nothing && isDefinedProcedure(gd, proc)
        t = PL_new_term_ref(ld)
        unify_definition(
            gd, ld, MODULE_user(gd), t, proc.definition, 0, GP_QUALIFY | GP_NAMEARITY
        ) || return FFALSE
        return PL_unify(ld, A2, t) ? FTRUE : FFALSE
    end
    return PL_unify_nil(ld, A2) ? FTRUE : FFALSE
end

# PORT: pl-comp.c end_aux as pl_end_aux2_va
# (PRED_IMPL("$end_aux", 2, end_aux, 0)) — pl-comp.c:5217-5240
# DIVERGES: `get_procedure(A2, &proc, 0, GP_NAMEARITY)` is `get_procedure_find_namearity` (src/pl-proc.jl); upstream drops two
# references (the lookup's and `$start_aux`'s) even when A2 is no procedure: so does this.
"`'\$end_aux'(+File, +CurrentPred)` (pl-comp.c): restore the predicate the loader of `File` was defining (`[]` for none)."
function pl_end_aux2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    filename = PL_get_atom_ex(ld, A1)
    filename === nothing && return FFALSE
    sf = lookupSourceFile(gd, filename, true)::SourceFile{T}
    rc = true
    if PL_get_nil(ld, A2)
        sf.current_procedure = nothing
    else
        proc = get_procedure_find_namearity(gd, ld, A2, MODULE_system(gd))
        if proc !== nothing
            sf.current_procedure = proc
        else
            rc = false
        end
    end
    releaseSourceFile(gd, ld, sf)
    releaseSourceFile(gd, ld, sf)                                  # for $start_aux/2
    return rc ? FTRUE : FFALSE
end

# PORT: pl-comp.c compile_predicates as pl_compile_predicates1_va
# (PRED_IMPL("compile_predicates", 1, compile_predicates, PL_FA_TRANSPARENT)) — pl-comp.c:5289-5316
# DIVERGES: the unqualified context module (`PL_strip_module_ex(A1, &m, tail)` with `m` NULL: `contextModule`) is
# `PL_strip_module_ex`'s: the running frame's (since MOD2), `user` outside a frame, as upstream's; the existence error's culprit is the `M:Head` it built, as upstream's.
"`compile_predicates(:ListOfPredicateIndicators)` (pl-comp.c): make each listed predicate static again."
function pl_compile_predicates1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1 = PL__t0
    tail = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    desc = PL_new_term_ref(ld)
    modm = PL_new_term_ref(ld)
    ok, mi = PL_strip_module_ex(gd, ld, A1, 0, tail)
    ok || return FFALSE
    PL_put_atom(ld, modm, gd.modules[mi].atom)                 # PL_put_atom(modm, m->name)
    colon2 = _err_functor(ld, :(:), 2)                         # FUNCTOR_colon2
    while PL_get_list(ld, tail, head, tail)
        PL_cons_functor(ld, desc, colon2, modm, head)
        proc = get_procedure_namearity(
            gd, ld, desc, MODULE_user(gd), GP_NAMEARITY | GP_FINDHERE | GP_EXISTENCE_ERROR
        )
        proc === nothing && return FFALSE
        setDynamicDefinition!(gd, proc.definition, false) || return FFALSE
    end
    return PL_get_nil_ex(ld, tail) ? FTRUE : FFALSE
end

# PORT: pl-comp.c $predefine_foreign as pl_predefine_foreign1_va
# (PRED_IMPL("$predefine_foreign", 1, predefine_foreign, PL_FA_TRANSPARENT)) — pl-comp.c:5277-5285
# DIVERGES: `get_procedure(A1, &proc, 0, GP_NAMEARITY|GP_DEFINE)` is `get_procedure` (src/pl-proc.jl), which returns the procedure; the
# unqualified context module is `get_procedure`'s, the running frame's as upstream's. Only
# library/qsave.pl calls it (a saved state's directive): it marks a definition foreign WITHOUT a foreign function and leaves its
# supervisor as it is, so a call reaches the static supervisor of a predicate with no clauses and fails (swipl: `foo(1)` after
# `'$predefine_foreign'(user:foo/1)` fails, `predicate_property(user:foo(_), foreign)` holds).
"`'\$predefine_foreign'(:Name/Arity)` (pl-comp.c): mark a predicate foreign without giving it a function (qsave_program/2's directive)."
function pl_predefine_foreign1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, PL__t0, GP_NAMEARITY | GP_DEFINE)
    proc === nothing && return FFALSE
    set(proc.definition, P_FOREIGN)
    return FTRUE
end

# PORT: pl-comp.c redefine_system_predicate as pl_redefine_system_predicate1_va
# (PRED_IMPL("redefine_system_predicate", 1, redefine_system_predicate, PL_FA_TRANSPARENT)) — pl-comp.c:5244-5265
# DIVERGES: the unqualified context module is `user` when no frame is running, as `PL_strip_module` does; `lookupProcedure`
# makes the procedure, so the `else` arm (upstream's `return false`) is unreachable; `abolishProcedure!`'s answer is dropped as upstream's is.
"`redefine_system_predicate(:Head)` (pl-comp.c): abolish the predicate of `Head`'s module and flag it redefined."
function pl_redefine_system_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred = PL__t0
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, pred, 0, head)
    ok || return FFALSE
    fd = PL_get_functor(ld, head)
    if fd === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :callable), pred)
        return FFALSE
    end
    m = gd.modules[mi]
    proc = lookupProcedure(fd[1], fd[2], m)
    abolishProcedure!(gd, ld, proc, m)
    set(proc.definition, P_REDEFINED)                        # flag as redefined
    return FTRUE
end

# ── '$xr_member'/2 (pl-comp.c, the debugger's reading of a clause's operands; before the registration table that names it) ──
# THE OPERAND OF A `CA1_DATA` KIND (DIVERGES): upstream's operand IS the word (`code2word(PC[an])`); here it is the literal
# of the clause's table that `H_ATOM`, `B_ATOM` and `L_ATOM`'s second operand name (`atom_operand`), or the plain literal index
# of `B_UNIFY_FC`, `B_UNIFY_VC`, `B_EQ_VC` and `B_NEQ_VC`'s second operand (`addLiteral!`). `T_ATOM` and `T_TRY_ATOM`
# hold the packed operand of `H_ATOM` in a clause of `'\$vm_assert'/3` or of a state file, and the atom word itself, as upstream's, in
# a compiled trie. The other instructions with a `CA1_DATA` operand (the supervisors' `S_CALLWRAPPER`, `S_TABLED`) are never in a
# clause and give `nothing`; so does a literal that is no atomic term (a compound literal has no `PL_unify_atomic`).
"The atomic term the `CA1_DATA` operand `an` (1-based) of the instruction `op` at `PC` holds or names, or `nothing` (pl-comp.c `\$xr_member`)."
function _xr_data_literal(
    ld::PL_local_data{T}, PC::Code{T}, op::code, an::Int
)::Union{Nothing, T} where {T}
    x = PC.codes[PC.pc + an]
    (op == T_ATOM || op == T_TRY_ATOM) && _data_word_operand(op, x) &&
        return _atom_value(ld, word(x))                         # code2word(PC[an])
    lit::Union{Nothing, T} = nothing
    if op == H_ATOM || op == B_ATOM || (op == L_ATOM && an == 2) ||
        ((op == T_ATOM || op == T_TRY_ATOM) && (x >> 32) != 0)  # `an` is the data operand: 1, or 2 after the jump
        lit = PC.literals[atom_literal(x)]
    elseif (op == B_UNIFY_FC || op == B_UNIFY_VC || op == B_EQ_VC || op == B_NEQ_VC) &&
        an == 2
        lit = PC.literals[Int(x)]
    end
    (lit !== nothing && (kind(lit) === SYM || kind(lit) === GND)) || return nothing
    return lit
end

# PORT: pl-comp.c $xr_member as pl_xr_member2_va
# (PRED_IMPL("$xr_member", 2, xr_member, PL_FA_NONDETERMINISTIC), pl-comp.c:7703; the table's PRED_DEF flags NDET, :9282, under O_DEBUGGER)
# DIVERGES: (1) the redo context is `((pc - 1) << 3) + an` with `pc` the 1-based position of the instruction and `an` the number of
# operands read (upstream: the byte offset of the code array, the same bit layout, `ForeignRedoInt`); (2) a procedure operand
# is an index into the clause's procedure table, a functor operand a `functor_operand`, a module operand an index into the
# database's table (see the operand paragraph of src/pl-vmi.jl), a `CA1_DATA` operand `_xr_data_literal`'s; (3) an operand that
# names no module (`I_CALLATM`'s 0, "the clause's module": upstream's NULL, which its unbound branch dereferences) and a functor
# whose head is no symbol (`$expr/n`) are skipped; (4) `get_procedure(.., GP_FINDHERE|GP_TYPE_QUIET)` is
# `get_procedure_findhere` with a pending type error cleared and a term without a functor never asked. `acquire_def` is no-op.
"`'\$xr_member'(+ClauseRef, ?Object)` (pl-comp.c): `Object` is an atom, number, module, functor or predicate the clause's code names; one per answer."
function pl_xr_member2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    ctl = PL_foreign_control(PL__ctx)
    ctl == FRG_CUTTED && return FTRUE                       # if ( CTX_CNTRL == FRG_CUTTED ) succeed
    rc, clause = PL_get_clref(gd, ld, A1)
    rc == 1 || return FFALSE                                # PL_get_clref(A1, &clause) != true
    clause = clause::Clause{T}
    codes = clause.codes
    last = length(codes)                                    # end = &PC[clause->code_size]
    term = A2

    if PL_is_variable(ld, term)
        pc = 1
        an = 0
        if ctl != FRG_FIRST_CALL
            i = PL_foreign_context(PL__ctx)                 # size_t i = CTX_INT
            pc += i >> 3
            an = i & 0x7
        end
        while pc <= last
            PC = Code(clause, pc)
            op = fetchop(gd, PC)
            info = codeTable(op)
            while an < 4 && info.argtype[an + 1] != 0       # while(ats[an])
                k = info.argtype[an + 1]
                an += 1
                hit = false
                rc2 = false
                if k == CA1_PROC || k == CA1_LPROC
                    proc = clause.procedures[Int(codes[pc + an])]
                    rc2 = unify_definition(
                        gd, ld, MODULE_user(gd), term, getProcDefinition(gd, ld, proc), 0,
                        0
                    )
                    hit = true
                elseif k == CA1_FUNC
                    f = _func_operand_word(op, codes[pc + an])
                    nw = nameFunctor(ld.functors, f)
                    if nw != ld.atom_dexpr
                        rc2 = PL_unify_functor(
                            ld, term, _atom_value(ld, nw), arityFunctor(ld.functors, f)
                        )
                        hit = true
                    end
                elseif k == CA1_DATA
                    lit = _xr_data_literal(ld, PC, op, an)
                    if lit !== nothing
                        rc2 = PL_unify_atomic(ld, term, lit)
                        hit = true
                    end
                elseif k == CA1_MODULE
                    mi = Int(codes[pc + an])
                    if mi != 0
                        rc2 = PL_unify_atom(ld, term, gd.modules[mi].atom)
                        hit = true
                    end
                end
                if hit
                    rc2 || return FFALSE                    # out of stack
                    return PL_retry(((pc - 1) << 3) + an)   # ForeignRedoInt(i)
                end
            end
            pc += 1 + info.arguments                        # PC = stepPC(PC)
            an = 0
        end
        return FFALSE
    end

    # instantiated
    if PL_is_atomic(ld, term)
        pc = 1
        while pc <= last
            PC = Code(clause, pc)
            op = fetchop(gd, PC)
            info = codeTable(op)
            an = 0
            while an < 4 && info.argtype[an + 1] != 0
                k = info.argtype[an + 1]
                an += 1
                if k == CA1_DATA
                    lit = _xr_data_literal(ld, PC, op, an)
                    lit !== nothing && PL_unify_atomic(ld, term, lit) && return FTRUE
                elseif k == CA1_MODULE
                    mi = Int(codes[pc + an])
                    mi != 0 && PL_unify_atom(ld, term, gd.modules[mi].atom) && return FTRUE
                end
            end
            pc += 1 + info.arguments
        end
    end

    fd = PL_get_functor(ld, term)
    if fd !== nothing && !PL_is_functor(ld, term, mk_sym(T, :(:)), 2)   # fd != FUNCTOR_colon2
        fw = lookupVolatileFunctor(ld, _atom_word!(ld, fd[1]), fd[2])
        pc = 1
        while pc <= last
            PC = Code(clause, pc)
            op = fetchop(gd, PC)
            info = codeTable(op)
            an = 0
            while an < 4 && info.argtype[an + 1] != 0
                k = info.argtype[an + 1]
                an += 1
                k == CA1_FUNC && _func_operand_word(op, codes[pc + an]) == fw &&
                    return FTRUE
            end
            pc += 1 + info.arguments
        end
    end

    if fd !== nothing
        m = gd.modules[contextModule(gd, ld, ld.environment_frame)]
        proc = get_procedure_findhere(gd, ld, term, m)      # GP_FINDHERE|GP_TYPE_QUIET
        PL_clear_exception(ld)                              # (quiet: `m:1` raised a type error above)
        if proc !== nothing
            pd = getProcDefinition(gd, ld, proc)
            pc = 1
            while pc <= last
                PC = Code(clause, pc)
                info = codeTable(fetchop(gd, PC))
                an = 0
                while an < 4 && info.argtype[an + 1] != 0
                    k = info.argtype[an + 1]
                    an += 1
                    if k == CA1_PROC || k == CA1_LPROC
                        pa = clause.procedures[Int(codes[pc + an])]
                        def = getProcDefinition(gd, ld, pa)
                        def === pd && return FTRUE
                        if def.functor_name == pd.functor_name && def.arity == pd.arity &&
                            wouldBindToDefinition(gd, ld, def, pd)
                            return FTRUE
                        end
                    end
                end
                pc += 1 + info.arguments
            end
        end
    end
    return FFALSE
end

# ── break-points (pl-comp.c, the break table of the source level debugger) ───────────────────────
# `setBreak` writes `D_BREAK` over the instruction and records the replaced word in the break table `gd.comp_breakpoints` (upstream:
# `breakTable`, keyed by the address `PC`); `clearBreak` puts it back. The readers of clause code go through `fetchop`. An offset is
# 0-based, as `'$break_pc'/3` hands it out; a position in the code vector is `offset + 1`.

# DIVERGES: upstream's `$current_break` enumerates a hash table without a lock; ours is a vector that `setBreak` and `clearBreak`
# change under `L_BREAK`, so the step takes it.
"The first break-point of the table whose `serial` is `i` or more, or `nothing` when there is none."
function _break_at(gd::PL_global_data{T}, i::Int)::Union{Nothing, break_point{T}} where {T}
    PL_LOCK(gd, L_BREAK)
    try
        for bp in gd.comp_breakpoints
            bp.serial >= i && return bp
        end
        return nothing
    finally
        PL_UNLOCK(gd, L_BREAK)
    end
end

# ORIGINAL: `lookupHTablePP(breakTable, PC)` on the vector table: the index of the break-point at `offset` of `clause`, or `nothing`.
function _lookup_break(
    gd::PL_global_data{T}, clause::Clause{T}, offset::Integer
)::Union{Nothing, Int} where {T}
    tbl = gd.comp_breakpoints
    for i in 1:length(tbl)
        bp = tbl[i]
        bp.clause === clause && bp.offset == offset && return i
    end
    return nothing
end

# PORT: pl-comp.c matching_unify_break
# (pl-comp.c:8952 at the pin 18168e62)
# DIVERGES: the database is an argument; the offsets are Ints (0-based).
"""
The offset of the `B_UNIFY_EXIT` that ends the inlined unification starting at `offset` when `op` is `B_UNIFY_VAR` or
`B_UNIFY_FIRSTVAR`, else 0 — a matching unify can never be at 0 (pl-comp.c `matching_unify_break`).
"""
function matching_unify_break(
    gd::PL_global_data{T}, clause::Clause{T}, offset::Integer, op::code
)::Int where {T}
    if op == B_UNIFY_VAR || op == B_UNIFY_FIRSTVAR
        PC = Code(clause, Int(offset) + 1)
        last = length(clause.codes)                     # clause->codes + clause->code_size
        while PC.pc <= last
            fetchop_unlocked(gd, PC) == B_UNIFY_EXIT && return PC.pc - 1
            PC = stepPC_unlocked(gd, PC)
        end
        @assert false                                   # assert(0)
    end
    return 0                                            # a matching unify can never be at 0
end

# PORT: pl-comp.c free_break_symbol
# (pl-comp.c:8973 at the pin 18168e62)
# DIVERGES: the table's symbol is the break-point itself (its clause and offset give upstream's key, the address `PC`); `freeHeap` is
# the garbage collector's.
"Put back the instruction `bp` saved, as the table frees the break-point (pl-comp.c `free_break_symbol`)."
function free_break_symbol(bp::break_point{T})::Nothing where {T}
    bp.clause.codes[bp.offset + 1] = bp.saved_instruction       # *PC = bp->saved_instruction
    return nothing
end

# PORT: pl-comp.c cleanupBreakPoints
# (pl-comp.c:8983 at the pin 18168e62)
# DIVERGES: the database is an argument; `destroyHTablePP` calls `free_symbol` on each entry, then the table is empty (upstream: NULL).
"Free the break table: every saved instruction is put back (pl-comp.c `cleanupBreakPoints`)."
function cleanupBreakPoints(gd::PL_global_data{T})::Nothing where {T}
    if !isempty(gd.comp_breakpoints)                    # if ( breakTable )
        for bp in gd.comp_breakpoints
            free_break_symbol(bp)
        end
        empty!(gd.comp_breakpoints)
    end
    return nothing
end

# PORT: pl-comp.c rc_brk_t as BRK_NOTSET
"`setBreak`'s answers (pl-comp.c `rc_brk_t`): not set."
const BRK_NOTSET = 0
"`setBreak`'s answers (pl-comp.c `rc_brk_t`): the break-point was set."
const BRK_SET = 1
"`setBreak`'s answers (pl-comp.c `rc_brk_t`): there is a break-point at this place already."
const BRK_EXISTS = 2

# PORT: pl-comp.c setBreak
# (pl-comp.c:8997 at the pin 18168e62; "must hold L_BREAK")
# DIVERGES: the database and the local data are arguments; the table is the vector `gd.comp_breakpoints`; `not_breakable` returns
# its false as `BRK_NOTSET`.
"""
Set a break-point at `offset` of `clause`: `BRK_SET`, `BRK_EXISTS`, or `BRK_NOTSET` after the `permission_error` of an
instruction that cannot hold one; a unification gets a second break-point at its `B_UNIFY_EXIT` (pl-comp.c `setBreak`).
"""
function setBreak(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}, offset0::Integer
)::Int where {T}
    second_bp = false
    offset = Int(offset0)
    while true                                          # set_second:
        op = clause.codes[offset + 1]                   # PC = clause->codes + offset; op = *PC
        dop = op                                        # dop = decode(op)

        dop == D_BREAK && return BRK_EXISTS

        if (codeTable(dop).flags & VIF_BREAK) != 0 || second_bp
            tbl = gd.comp_breakpoints
            serial = isempty(tbl) ? 1 : tbl[end].serial + 1
            push!(tbl, break_point{T}(clause, offset, op, serial))   # addNewHTablePP(breakTable, PC, bp)
            clause.codes[offset + 1] = D_BREAK          # *PC = encode(D_BREAK)
            ATOMIC_OR(clause, Val(:flags), HAS_BREAKPOINTS)

            next = matching_unify_break(gd, clause, offset, dop)
            if next != 0
                offset = next
                second_bp = true
                continue                                # goto set_second
            end

            return BRK_SET
        else
            nb = not_breakable(gd, ld, mk_sym(T, :set), clause, offset)
            return nb ? BRK_SET : BRK_NOTSET
        end
    end
end

# PORT: pl-comp.c clearBreak
# (pl-comp.c:9040 at the pin 18168e62; "must hold L_BREAK")
# DIVERGES: the database and the local data are arguments; the culprit `break(ClauseRef, Offset)` is built as `not_breakable` builds
# it (upstream: `PL_unify_term` with `PL_FUNCTOR`, `PL_TERM`, `PL_INT`); the table is the vector (see above).
"""
Clear the break-point at `offset` of `clause`, and the matching one of an inlined unification; `existence_error(break,
break(Clause, Offset))` when there is none (pl-comp.c `clearBreak`).
"""
function clearBreak(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}, offset0::Integer
)::Bool where {T}
    second_bp = false
    offset = Int(offset0)
    while true                                          # clear_second:
        i = _lookup_break(gd, clause, offset)
        if i === nothing
            second_bp && return true
            brk = PL_new_term_ref(ld)
            cl = PL_new_term_ref(ld)
            tmp = PL_new_term_ref(ld)
            if PL_unify_clref(gd, ld, cl, clause) &&
                PL_unify_functor(ld, brk, mk_sym(T, :break), 2) &&           # PL_FUNCTOR, FUNCTOR_break2
                _PL_get_arg(ld, 1, brk, tmp) && PL_unify(ld, tmp, cl) &&     # PL_TERM, cl
                _PL_get_arg(ld, 2, brk, tmp) && PL_unify_integer(ld, tmp, offset)   # PL_INT, offset
                return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :break), brk)
            end
            return false                                # resource error
        end

        bp = gd.comp_breakpoints[i]
        clause.codes[offset + 1] = bp.saved_instruction         # *PC = bp->saved_instruction
        deleteat!(gd.comp_breakpoints, i)                       # deleteHTablePP(breakTable, PC0)

        next = matching_unify_break(gd, clause, offset, clause.codes[offset + 1])   # decode(*PC)
        if next != 0
            offset = next
            second_bp = true
            continue                                    # goto clear_second
        end

        return true
    end
end

# PORT: pl-comp.c clearBreakPointsClause
# (pl-comp.c:9081 at the pin 18168e62)
# DIVERGES: the database and the local data are arguments; the walk is over a copy of the table, and a break-point `clearBreak` already
# removed (the second of a unification) is not visited, as upstream's `FOR_TABLE` does not see a deleted entry.
"""
Clear every break-point of `clause`, raising `PLEV_RETRACTNOBREAK` for each: -1 when a listener raised, else the number of events
sent (pl-comp.c `clearBreakPointsClause`).
"""
function clearBreakPointsClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}
)::Int where {T}
    if !isempty(gd.comp_breakpoints) && (clause.flags & HAS_BREAKPOINTS) != 0
        rc = true

        delayEvents(ld)
        PL_LOCK(gd, L_BREAK)
        try
            for bp in copy(gd.comp_breakpoints)         # FOR_TABLE(breakTable, name, value)
                if bp.clause === clause && _lookup_break(gd, clause, bp.offset) !== nothing
                    offset = bp.offset
                    clearBreak(gd, ld, clause, bp.offset)
                    rc = callEventHook(gd, ld, PLEV_RETRACTNOBREAK, clause, offset) && rc
                end
            end
        finally
            PL_UNLOCK(gd, L_BREAK)
        end
        ATOMIC_AND(clause, Val(:flags), ~HAS_BREAKPOINTS)
        return sendDelayedEvents(gd, ld, rc)            # returns -1 on error
    end

    return 0
end

# PORT: pl-comp.c dupClause
# SYNC 11.0.4: 389c44ade
# DIVERGES: the database is an argument; the `memcpy` is a new `Clause` with its own code, literal and procedure vectors, held by nobody. The
# lock is given back in a `finally`.
"""
    dupClause(gd, clause) -> Clause

A copy of `clause` without its breakpoints: the copy has the instructions that the breakpoints replaced. We hold `L_BREAK` to stop breakpoints
from being set or cleared while we copy (pl-comp.c).
"""
function dupClause(gd::PL_global_data{T}, clause::Clause{T})::Clause{T} where {T}
    PL_LOCK(gd, L_BREAK)
    try
        dup = Clause{T}(
            clause.predicate, clause.generation_created, clause.generation_erased,
            clause.variables, clause.prolog_vars, clause.flags, copy(clause.codes),
            copy(clause.literals), copy(clause.procedures), clause.line_no,
            clause.source_no, clause.owner_no, clause.shared_base
        )
        if !isempty(gd.comp_breakpoints) && (clause.flags & HAS_BREAKPOINTS) != 0
            for bp in gd.comp_breakpoints               # FOR_TABLE(breakTable, name, value)
                bp.clause === clause && (dup.codes[bp.offset + 1] = bp.saved_instruction)
            end
            dup.flags &= ~HAS_BREAKPOINTS
        end
        return dup
    finally
        PL_UNLOCK(gd, L_BREAK)
    end
end

# PORT: pl-comp.c replacedBreakUnlocked
# (pl-comp.c:9105 at the pin 18168e62)
# DIVERGES: the database is an argument; `PC` is a code vector and a position, or a `Code`; the table is searched by the clause's code
# vector and the offset (see `break_point`).
"The instruction at `PC` before a break-point replaced it (pl-comp.c `replacedBreakUnlocked`)."
function replacedBreakUnlocked(
    gd::PL_global_data{T}, codes::Vector{code}, pc::Int
)::code where {T}
    c = codes[pc]                                       # c = decode(*PC)
    if c == D_BREAK
        for bp in gd.comp_breakpoints                   # bp = lookupHTablePP(breakTable, PC)
            if bp.clause.codes === codes && bp.offset + 1 == pc
                return bp.saved_instruction
            end
        end
        sysError(gd, "No saved instruction for break at $pc")
        return typemax(code)                            # c = (code)-1
    end
    return c
end
replacedBreakUnlocked(gd::PL_global_data{T}, PC::Code{T}) where {T} =
    replacedBreakUnlocked(gd, PC.codes, PC.pc)::code

# PORT: pl-comp.c replacedBreak
# (pl-comp.c:9125 at the pin 18168e62)
# DIVERGES: the database is an argument.
"`replacedBreakUnlocked` with `L_BREAK` held (pl-comp.c `replacedBreak`)."
function replacedBreak(gd::PL_global_data{T}, codes::Vector{code}, pc::Int)::code where {T}
    PL_LOCK(gd, L_BREAK)
    try
        return replacedBreakUnlocked(gd, codes, pc)
    finally
        PL_UNLOCK(gd, L_BREAK)
    end
end
replacedBreak(gd::PL_global_data{T}, PC::Code{T}) where {T} =
    replacedBreak(gd, PC.codes, PC.pc)::code

# PORT: pl-comp.c $break_at as pl_break_at3_va
# (PRED_IMPL("$break_at", 3, break_at, 0), pl-comp.c:9144 at the pin 18168e62; the table's PRED_DEF flags 0, :9280, under O_DEBUGGER)
# DIVERGES: `L_BREAK` is taken with `try`/`finally`.
"`'\$break_at'(+ClauseRef, +PC, +Bool)` (pl-comp.c): set or clear the break-point at offset `PC` of the clause; det."
function pl_break_at3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    rc1, clause = PL_get_clref(gd, ld, A1)
    rc1 == 1 || return FFALSE                           # PL_get_clref(A1, &clause) != true
    clause = clause::Clause{T}
    doit = PL_get_stdbool_ex(ld, A3)
    doit === nothing && return FFALSE
    offset = PL_get_size_ex(ld, A2)
    offset === nothing && return FFALSE
    if offset >= length(clause.codes)                   # offset >= (size_t)clause->code_size
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :program_counter), A2)
        return FFALSE
    end

    et = PLEV_BREAK
    rc = false
    PL_LOCK(gd, L_BREAK)
    try
        if doit
            r = setBreak(gd, ld, clause, offset)
            if r == BRK_NOTSET
                rc = false
            elseif r == BRK_SET
                rc = true
            else                                        # BRK_EXISTS
                rc = true
                et = PLEV_BREAK_EXISTS
            end
        else
            rc = clearBreak(gd, ld, clause, offset)
            et = PLEV_NOBREAK
        end
    finally
        PL_UNLOCK(gd, L_BREAK)
    end

    if rc
        startCritical(ld)                               # Call event handler sig_atomic
        rc = callEventHook(gd, ld, et, clause, offset)
        rc = endCritical(ld) && rc
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-comp.c $current_break as pl_current_break2_va
# (PRED_IMPL("$current_break", 2, current_break, PL_FA_NONDETERMINISTIC), pl-comp.c:9183 at the pin 18168e62; the table's PRED_DEF flags NDET, :9281, under O_DEBUGGER)
# DIVERGES: the enumeration state (`TableEnum`) is the index of the next break-point of the table, an integer `PL_retry` context.
"`'\$current_break'(-ClauseRef, -PC)` (pl-comp.c): enumerate the break-points set; non-deterministic."
function pl_current_break2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    tbl = gd.comp_breakpoints
    isempty(tbl) && return FFALSE                       # if ( !breakTable ) fail

    ctl = PL_foreign_control(PL__ctx)
    ctl == FRG_CUTTED && return FTRUE                   # freeTableEnum(e); succeed
    i = ctl == FRG_FIRST_CALL ? 0 : PL_foreign_context(PL__ctx)

    while true                                          # while( advanceTableEnum(e, NULL, &tv) )
        bp = _break_at(gd, i)
        bp === nothing && break
        i = bp.serial + 1
        cid = PL_open_foreign_frame(ld)
        if PL_unify_clref(gd, ld, A1, bp.clause) && PL_unify_integer(ld, A2, bp.offset)
            return PL_retry(i)                          # ForeignRedoPtr(e)
        end
        PL_discard_foreign_frame(ld, cid)
    end
    return FFALSE
end

# PORT: pl-comp.c $break_pc as pl_break_pc3_va
# (PRED_IMPL("$break_pc", 3, break_pc, PL_FA_NONDETERMINISTIC) — pl-comp.c:8881-8921 at the pin 18168e62)
# DIVERGES: a position is a `Code` (a vector and a 1-based index), so the offsets `PC - clause->codes` that are unified are `pc - 1`; the
# redo context is that offset (`ForeignRedoInt(nextpc - clause->codes)` is `PL_retry(nextpc.pc - 1)`). `PL_get_clref(A1, &clause) != true` is
# `rc != 1` (an erased clause answers -1: the predicate fails, as upstream's does).
"""
    '\$break_pc'(+ClauseRef, -StartPC, -EndPC) is nondet.

Generate, on backtracking, the break-points of the clause: the offsets of the start and of the end of each instruction that carries
`VIF_BREAK`; a `B_UNIFY_FIRSTVAR`/`B_UNIFY_VAR` runs up to its `B_UNIFY_EXIT` (pl-comp.c).
"""
function pl_break_pc3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)
    ctl == FRG_CUTTED && return FTRUE                       # case FRG_CUTTED: succeed
    offset = ctl == FRG_FIRST_CALL ? 0 : PL_foreign_context(PL__ctx)   # FRG_FIRST_CALL: 0; FRG_REDO: CTX_INT

    rc, clause = PL_get_clref(gd, ld, A1)
    rc == 1 || return FFALSE                                # if ( PL_get_clref(A1, &clause) != true ) fail
    clause = clause::Clause{T}
    PC = Code(clause, offset + 1)                           # PC = clause->codes + offset
    last = length(clause.codes)                             # end = clause->codes + clause->code_size

    while PC.pc <= last                                     # while( PC < end )
        op = fetchop(gd, PC)
        nextpc = stepPC(gd, PC)

        if (codeTable(op).flags & VIF_BREAK) != 0
            if op == B_UNIFY_FIRSTVAR || op == B_UNIFY_VAR
                while true                                  # do { ... } while(op != B_UNIFY_EXIT)
                    op = fetchop(gd, nextpc)
                    nextpc = stepPC(gd, nextpc)
                    op == B_UNIFY_EXIT && break
                end
            end
            if PL_unify_integer(ld, A2, PC.pc - 1) &&
                PL_unify_integer(ld, A3, nextpc.pc - 1)
                return PL_retry(nextpc.pc - 1)              # ForeignRedoInt(nextpc - clause->codes)
            end
        end

        PC = nextpc
    end

    return FFALSE
end

# ── the VM assembler: '$vm_assert'/3 (pl-comp.c, CLAUSE <-> PROLOG; COMPV1; `ca1_name`, `fill_ca1_info` and `lookup_vmi` are above) ──
# ORIGINAL: the test `isMPZNum(*ap)` on an exported term.
"Is `v` an integer that is no inline one (`isMPZNum` of its cell)?"
_is_mpz_gnd(v)::Bool =
    kind(v) === GND && number_kind(v) === NUM_INTEGER &&
    !(_gnd_code(v, A_BODY) in (B_SMALLINT, B_PTRINT))

# PORT: pl-comp.c vm_compile_instruction
# (pl-comp.c:8247-8411 at the pin 18168e629eab)
# DIVERGES: operands are emitted in the kernel's encoding (src/pl-vmi.jl OPERANDS), not as upstream's words:
# `CA1_DATA` of `H_ATOM`/`B_ATOM`/`L_ATOM`/`T_TRY_ATOM`/`T_ATOM` is `atom_operand` (the literal and its atom word, 0 for
# a small integer), of any other instruction the literal index; `CA1_INTEGER` of a `*_SMALLINT` instruction
# is the tagged word (`consInt`), as the compilers emit it; `CA1_FLOAT`, `CA1_MPZ`, `CA1_MPQ`, `CA1_STRING` the index of
# a literal holding the value; `CA1_FUNC` `functor_operand`, of `T_FUNCTOR`/`T_TRY_FUNCTOR` the functor word itself, which
# the run loop reads; `CA1_MODULE` the module's index; `CA1_PROC`/`CA1_LPROC` the procedure-table index
# (`addProcedure!`). `ci->clause->prolog_vars` is `pv` (compileInfo holds no clause); `ci->clause->variables` is `ci.variables`. An atom operand is registered with the whole clause (`register_clause_symbols`), as upstream since 10.1.21, no longer by
# `PL_register_atom`. `isMPQNum` is a rational that is not an integer (`NUM_RATIONAL`), `isMPZNum` an integer that is no inline one (`B_SMALLINT`).
"Emit the VM instruction the term `t` describes, `name(Arg, ...)`, into `ci`; false with an error raised (pl-comp.c)."
function vm_compile_instruction(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, ci::compileInfo{T},
    pv::Base.RefValue{Int}
)::Bool where {T}
    na = PL_get_name_arity(ld, t)
    na === nothing && return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :vmi), t)
    name, arity = na
    op = lookup_vmi(T, name)
    op === nothing && return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :vmi), t)
    cinfo = codeTable(op)
    Output_0!(ci, op)                                           # Output_0(ci, cinfo->code)
    if op == I_EXITFACT
        ci.flags |= UNIT_CLAUSE                                 # set(ci->clause, UNIT_CLAUSE)
    end
    if arity == 0
        @assert cinfo.arguments == 0                            # assert(cinfo->arguments == 0)
        return true
    end
    a = PL_new_term_ref(ld)
    for an in 1:4                                               # for(an=0; ats[an]; an++)
        at = cinfo.argtype[an]
        at == 0x00 && break
        _PL_get_arg(ld, an, t, a)
        if at == CA1_VAR || at == CA1_FVAR || at == CA1_CHP
            vn = PL_get_size_ex(ld, a)
            vn === nothing && return false
            Output_a!(ci, VAROFFSET(vn))                        # i = VAROFFSET(vn); Output_a(ci, i)
            vn += 1                                             # var 1 requires 2 vars
            if (at == CA1_VAR || at == CA1_FVAR) && pv[] < vn
                pv[] = vn                                       # ci->clause->prolog_vars = vn
            end
            ci.variables < vn && (ci.variables = vn)            # ci->clause->variables = vn
        elseif at == CA1_INTEGER || at == CA1_JUMP
            val = PL_get_intptr_ex(ld, a)
            val === nothing && return false
            if at == CA1_INTEGER && _smallint_operand(op)
                w = _ptrint_operand(op) ? consPtrInt(Int64(val)) : consInt(Int64(val))
                Output_a!(ci, w)
            else
                Output_a!(ci, reinterpret(code, Int64(val)))    # Output_a(ci, val)
            end
        elseif at == CA1_FLOAT
            d = PL_get_float_ex(ld, a)
            d === nothing && return false
            Output_a!(ci, addLiteral!(ci, mk_gnd(T, d)))        # Output_an(ci, p, WORDS_PER_DOUBLE)
        elseif at == CA1_WORD
            val = PL_get_int64_ex(ld, a)
            val === nothing && return false
            Output_a!(ci, reinterpret(code, Int64(val)))        # Output_an(ci, (Code)&w, CODES_PER_WORD)
        elseif at == CA1_MPZ || at == CA1_MPQ || at == CA1_STRING
            v = export_cells(ld, cell_export{T}(), -(a + 1))    # Word ap = valTermRef(a); deRef(ap)
            if at == CA1_MPZ
                # SYNC: 10.1.21 45a758817. A small integer has no big integer cell: refused, as upstream.
                if !_is_mpz_gnd(v)                                           # !isMPZNum(*ap)
                    return PL_error(
                        ld, "", 0, "must be an mpz", ERR_TYPE, mk_sym(T, :integer), a
                    )
                end
            elseif at == CA1_MPQ
                if !(kind(v) === GND && number_kind(v) === NUM_RATIONAL)     # !isMPQNum(*ap)
                    return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :rational), a)
                end
            else
                if !(kind(v) === GND && isString(v))                         # !isString(*ap)
                    return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :string), a)
                end
            end
            Output_a!(ci, addLiteral!(ci, v))                   # Output_an(ci, p, n+1)
        elseif at == CA1_DATA
            v = export_cells(ld, cell_export{T}(), -(a + 1))    # word val = _PL_get_atomic(a)
            isatom = kind(v) === SYM
            if !(
                isatom ||
                (kind(v) === GND && _gnd_code(v, A_HEAD) in (H_SMALLINT, H_PTRINT))
            )   # !isConst(val)
                return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :atomic), a)
            end
            w = isatom ? _ci_atom_word!(ci, v) : word(0)        # (see register_clause_symbols)
            if op == H_ATOM || op == B_ATOM || op == L_ATOM || op == T_TRY_ATOM ||
                op == T_ATOM
                Output_a!(ci, atom_operand(addLiteral!(ci, v), w))
            else
                Output_a!(ci, addLiteral!(ci, v))               # Output_a(ci, word2code(val))
            end
        elseif at == CA1_FUNC
            fname, far, _ = get_functor(gd, ld, a, 0, 0, GP_NOT_QUALIFIED | GF_NAMEARITY)
            far < 0 && return false
            fw = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, fname, ld)
            f = _ci_functor!(ci, fw, far)
            if op == T_FUNCTOR || op == T_TRY_FUNCTOR
                Output_a!(ci, code(f))                          # Output_a(ci, f)
            else
                # `$expr/n`: no literal (Q2), as the compiler emits it
                lit = fw == gd.atom_dexpr ? code(0) : addLiteral!(ci, fname)
                Output_a!(ci, functor_operand(lit, far, f))
            end
        elseif at == CA1_MODULE
            mname = PL_get_atom_ex(ld, a)
            mname === nothing && return false
            Output_a!(ci, code(lookupModule(gd, mname).index))  # Output_a(ci, (intptr_t)lookupModule(name))
        elseif at == CA1_AFUNC
            fname, far, _ = get_functor(gd, ld, a, 0, 0, GP_NOT_QUALIFIED | GF_NAMEARITY)
            far < 0 && return false
            findex = indexArithFunction(T, sym_key(fname), far)
            Output_a!(ci, reinterpret(code, Int64(findex)))     # Output_a(ci, (code)findex)
        elseif at == CA1_PROC || at == CA1_LPROC
            proc = get_procedure(gd, ld, a, GP_CREATE | GP_NAMEARITY)
            proc === nothing && return false
            Output_a!(ci, addProcedure!(ci, proc))              # Output_a(ci, ptr2code(proc))
        else
            error("vm_compile_instruction: operand kind $(at) (assert(0) upstream)")
        end
    end
    return true
end

# PORT: pl-comp.c vm_compile
# (pl-comp.c:8414-8428 at the pin 18168e629eab)
# DIVERGES: `pv` carries `ci->clause->prolog_vars` (see `vm_compile_instruction`).
"Emit the instructions of the list `t` into `ci`; false with an error raised (pl-comp.c)."
function vm_compile(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, ci::compileInfo{T},
    pv::Base.RefValue{Int}
)::Bool where {T}
    head = PL_new_term_ref(ld)
    while PL_get_list(ld, t, head, t)
        vm_compile_instruction(gd, ld, head, ci, pv) || return false
    end
    PL_get_nil(ld, t) || return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :list), t)
    return true
end

# PORT: pl-comp.c $vm_assert as pl_vm_assert3_va
# (PRED_IMPL("$vm_assert", 3, vm_assert, PL_FA_TRANSPARENT); pl-comp.c:8431-8515 at the pin 18168e629eab)
# DIVERGES: `compileInfo` names its procedure, so a clause reference's predicate is looked up in its module
# (`isCurrentProcedure`); no `acquire_def`/`release_def` around the scan (it compares references only, see `acquire_def`); the clause is made
# from the compilation's code, literals and procedures (`Clause{T}`, as `compileClause`'s);
# `ci->clause->prolog_vars` is `pv`.
# SYNC 11.0.4: 49e6c7c03 b6869c094
"`'\$vm_assert'(+PIorClause, :VM, -Ref)` (pl-comp.c): assert the clause the instruction list `VM` describes."
function pl_vm_assert3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)
    orig = nothing
    where_ = CL_END
    if PL_is_dbref(gd, ld, A1)
        rc, clref = PL_get_clref(gd, ld, A1)
        rc == 1 || return FFALSE                                # not a clause or erased
        orig = clref::Clause{T}
        def = orig.predicate
        cr = def.impl_clauses.first_clause
        while cr !== nothing
            if cr.clause === orig
                where_ = cr
                break
            end
            cr = cr.next
        end
        proc = isCurrentProcedure(sym_key(def.name), def.arity, gd.modules[def.module_])
        proc === nothing && return FFALSE
    else
        proc = get_procedure(gd, ld, A1, GP_DEFINE | GP_NAMEARITY)
        proc === nothing && return FFALSE
        def = getProcDefinition(gd, ld, proc)                   # the calling thread's instance of a thread-local one
    end
    ok, mi = PL_strip_module(gd, ld, A2, 0, A2)                 # body module
    ok || return FFALSE

    ci = compileInfo{T}(gd, def.arity, gd.modules[mi], proc)    # ci.islocal = ci.subclausearg = false; ci.argvars = 0
    ci.variables = def.arity                                    # clause.variables = ci.arity
    pv = Ref(def.arity)                                         # clause.prolog_vars = ci.arity
    ci.ld = ld
    initMerge!(ci)
    if !vm_compile(gd, ld, A2, ci, pv)
        _ci_release_symbols!(ci)
        return FFALSE
    end

    m = gd.modules[def.module_]                                 # m = def->module
    size = sizeofClause(length(ci.codes))
    clsize = 8 * (size + SIZEOF_CREF_CLAUSE)                    # bytes: 8 a position
    if m.code_limit != 0 && (clsize + m.code_size) % UInt > m.code_limit % UInt    # size_t
        PL_error(ld, ERR_RESOURCE, mk_sym(T, :program_space))
        _ci_release_symbols!(ci)
        return FFALSE
    end
    ATOMIC_ADD(m, Val(:code_size), clsize)                                       # ATOMIC_ADD(&m->code_size, clsize)
    cl = Clause{T}(
        def, gen_t(0), gen_t(0), clsize_t(ci.variables), clsize_t(pv[]), ci.flags, ci.codes,
        ci.literals, ci.procedures, UInt32(0), UInt32(0), UInt32(0),
        clsize_t(0)                                             # shared_base: 0, no shared slots
    )
    register_clause_symbols(gd, cl, (def.flags & P_LOCALISED) != 0, ld)
    _ci_release_symbols!(ci)
    if orig !== nothing
        cl.line_no = orig.line_no
        cl.source_no = orig.source_no
        cl.owner_no = orig.owner_no
    end
    countNewClause(gd, cl)
    cref = assertDefinition!(gd, ld, def, cl, where_)           # TBD: make atomic
    cref === nothing && return FFALSE
    if where_ !== CL_END
        retractClauseDefinition!(
            gd, ld, def, (where_::ClauseRef{T}).clause::Clause{T}, true
        )
    end
    return PL_unify_clref(gd, ld, A3, cref.clause::Clause{T}) ? FTRUE : FFALSE
end

# PORT: pl-comp.c BeginPredDefs as PL_predicates_from_comp
# DIVERGES: every entry of upstream's table, `assert` and `clause` in their own form; upstream's order
# (c:9202-9232); `META` is `PL_FA_TRANSPARENT` (c:9199) and `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-comp.c's registration table (`BeginPredDefs(comp)`)."
const PL_predicates_from_comp = (
    PL_extension("\$record_clause", 3, pl_record_clause3_va, PL_FA_VARARGS),
    PL_extension("\$record_clause", 4, pl_record_clause4_va, PL_FA_VARARGS),
    PL_extension("\$start_aux", 2, pl_start_aux2_va, PL_FA_VARARGS),
    PL_extension("\$end_aux", 2, pl_end_aux2_va, PL_FA_VARARGS),
    PL_extension("assert", 1, pl_assertz1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension(
        "assertz", 1, pl_assertz1_va, PL_FA_TRANSPARENT | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "asserta", 1, pl_asserta1_va, PL_FA_TRANSPARENT | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("assert", 2, pl_assertz2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("assertz", 2, pl_assertz2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("asserta", 2, pl_asserta2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension(
        "redefine_system_predicate", 1, pl_redefine_system_predicate1_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(
        "compile_predicates",
        1,
        pl_compile_predicates1_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(
        "\$predefine_foreign", 1, pl_predefine_foreign1_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_SHARE("clause", 2, clause, META|NDET|PL_FA_CREF|PL_FA_ISO)
        "clause", 2, pl_clauseva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_SHARE("clause", 3, clause, META|NDET|PL_FA_CREF) (D1)
        "clause", 3, pl_clauseva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_SHARE("$clause", 4, clause, META|NDET|PL_FA_CREF) (D1)
        "\$clause", 4, pl_clauseva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_SHARE("$rule", 2, rule, META|NDET|PL_FA_CREF) (SSU1)
        "\$rule", 2, pl_ruleva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_SHARE("$rule", 3, rule, META|NDET|PL_FA_CREF) (D1)
        "\$rule", 3, pl_ruleva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("nth_clause", 3, nth_clause, META|NDET)
        "nth_clause", 3, pl_nth_clause3_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$vm_assert", 3, vm_assert, META), under O_DEBUGGER
        "\$vm_assert", 3, pl_vm_assert3_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$break_at", 3, break_at, 0), under O_DEBUGGER
        "\$break_at", 3, pl_break_at3_va, PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$current_break", 2, current_break, NDET), under O_DEBUGGER
        "\$current_break", 2, pl_current_break2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$xr_member", 2, xr_member, NDET), under O_DEBUGGER
        "\$xr_member", 2, pl_xr_member2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$vmi_property", 2, vmi_property, 0) (O_DEBUGGER)
        "\$vmi_property", 2, pl_vmi_property2_va, PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$fetch_vm", 4, fetch_vm, META) (O_DEBUGGER)
        "\$fetch_vm", 4, pl_fetch_vm4_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$break_pc", 3, break_pc, NDET) (pl-comp.c:9278)
        "\$break_pc", 3, pl_break_pc3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(                                   # PRED_DEF("$clause_term_position", 3, clause_term_position, 0) (O_DEBUGGER)
        "\$clause_term_position", 3, pl_clause_term_position3_va, PL_FA_VARARGS
    )
)

# ── decompiling the head (pl-comp.c) ────────────────────────────────────────────────────────────
# PORT: pl-comp.c decompileHead
# DIVERGES: every term reference it makes is freed on return (upstream frees `di.variables` and
# what follows them only when it returns), so a caller's loop over clauses does not grow the local
# stack.
"""
    decompileHead!(ld, clause, head) -> Bool

Unify the term `head` references with the head `clause`'s code describes, with fresh variables,
under the bindings in `ld` (pl-comp.c): the bindings stay on the trail for the caller to undo.
"""
function decompileHead!(
    ld::PL_local_data{T}, clause::Clause{T}, head::term_t
)::Bool where {T}
    top = ld.lTop
    try
        nv = Int(clause.prolog_vars)
        variables = nv == 0 ? 0 : PL_new_term_refs(ld, nv)
        return decompile_head!(ld, clause, head, variables)
    finally
        PL_reset_term_refs(ld, top)                             # PL_reset_term_refs(di.variables)
    end
end

# PORT: pl-comp.c get_arg_ref
# The `argument pointer' is a pair of term references: the current argument and the last one.
"Point the pair `argp` at the first and the last argument of the compound `term` references (pl-comp.c)."
function get_arg_ref!(ld::PL_local_data{T}, term::term_t, argp::term_t)::Nothing where {T}
    k, w, _ = _deref_loc(ld, -(term + 1))                       # word w = valHandle(term)
    @assert k == DU_WORD && _is_gcompound(w) "get_arg_ref: not a compound on the global stack"
    _arg_ref_at!(ld, valPtr(w), argp)                           # Word p = argTermP(w, 0)
    return nothing
end

# ORIGINAL: `get_arg_ref`'s body on the compound's position (Q2's fresh compound has no term reference).
"Point the pair `argp` at the first and the last argument of the compound at global position `p`."
function _arg_ref_at!(ld::PL_local_data{T}, p::Int, argp::term_t)::Nothing where {T}
    ar = arityFunctor(ld.functors, ld.gstack[p])
    if ar > 0
        ld.slots[argp + 1] = makeRefG(p + 1)                    # points to first argument
        ld.slots[argp + 2] = makeRefG(p + ar)                   # points to last argument
    end
    return nothing
end

# ORIGINAL: decompile_head's `PL_unify_compound(argp, f)` with Q2 (user, 2026-10-04): where the
# functors differ and one of them is `$expr`, `$expr/n` matches ANY compound of n children, child by
# child — as the VM's H_FUNCTOR, H_LIST and H_LIST_FF do on their term path, and the cell unifier's
# `_push_compound_pair!`. A fresh compound of `f` is unified with the argument there, and the
# decompiler reads ITS argument cells, each now unified with its counterpart. (Until f3b-2b the head
# was built as a term and unified by the kernel's term unifier, Q2 included.)
"""
Unify the term `argp` references with a compound of functor `f` (`PL_unify_compound`, Q2 included):
the global position of the compound whose argument cells the head code reads next, or 0.
"""
function _head_compound!(ld::PL_local_data{T}, argp::term_t, f::word)::Int where {T}
    if PL_unify_compound(ld, argp, f)
        k, w, _ = _deref_loc(ld, -(argp + 1))
        @assert k == DU_WORD && _is_gcompound(w) "decompile_head: not a compound on the global stack"
        return valPtr(w)
    end
    k, w, _ = _deref_loc(ld, -(argp + 1))
    (k == DU_WORD && _is_gcompound(w)) || return 0             # an atom, a number: no compound
    (
        nameFunctor(ld.functors, f) == ld.atom_dexpr ||
        nameFunctor(ld.functors, ld.gstack[valPtr(w)]) == ld.atom_dexpr
    ) || return 0                                               # f/n against g/m
    a = _alloc_compound!(ld, f, arityFunctor(ld.functors, f))
    tmp = PL_new_term_ref(ld)
    ld.slots[tmp + 1] = consPtr(a, TAG_COMPOUND | STG_GLOBAL)
    ok = unify_ptrs_cells(ld, -(tmp + 1), -(argp + 1))          # child by child (Q2)
    PL_reset_term_refs(ld, tmp)
    return ok ? a : 0
end

# PORT: pl-comp.c next_arg_ref
"Advance the pair `argp` to the next argument, unless it is at the last (pl-comp.c)."
function next_arg_ref!(ld::PL_local_data{T}, argp::term_t)::Nothing where {T}
    if ld.slots[argp + 1] != ld.slots[argp + 2]
        ld.slots[argp + 1] = makeRefG(unRef(ld.slots[argp + 1]) + 1)
    end
    return nothing
end

# PORT: pl-comp.c set_bvar_argp
"A pair of term references at a fresh global cell, also put in `bv`: where a moved argument's term is written (pl-comp.c)."
function set_bvar_argp!(ld::PL_local_data{T}, bv::term_t)::term_t where {T}
    argp = PL_new_term_refs(ld, 2)
    vp = allocGlobalCells!(ld, 1)                               # setVar(*vp)
    w = makeRefG(vp)
    ld.slots[bv + 1] = w                                        # *valTermRef(bv) = w
    ld.slots[argp + 1] = w                                      # ap[1] = ap[0] = w
    ld.slots[argp + 2] = w
    return argp
end

# PORT: pl-comp.c unifyVarGC
"Unify the location `var` with the clause variable `i` (a frame offset) of `variables` (pl-comp.c)."
unifyVarGC(ld::PL_local_data{T}, var::Int, variables::term_t, i::code) where {T} =
    unify_ptrs_cells(ld, var, -(variables + Int(i - VAROFFSET(0)) + 1))

# PORT: pl-comp.c decompile_head
# DIVERGES: the `bindings` list (`'$clause'/4`'s) is `decompile_bindings!`, run once by `decompile!` before it; `bvar_access` (since V9d)
# is a BitVector, `nothing` where upstream's is NULL. The head's first `I_NOP`/`I_CHP` are stepped
# over in the loop (upstream: one `I_CHP` before it), and the moved-argument test skips them and an
# argument whose term is being written. A literal is the clause table's term, unified as an atomic
# (`PL_unify_atomic`: its word made on binding); a compound's functor is the operand's word
# (`functor_operand_word`), `$expr/n` included.
"""
    decompile_head!(ld, clause, head, variables) -> Bool
    decompile_head!(ld, clause, head, variables, bvar_access, bvar_args) -> Bool

Unify the term `head` references with the head of `clause`, top-down as its code reads — clause
variable `i` is term reference `variables + i` (pl-comp.c). With `bvar_access` (`mark_bvar_access`):
an argument the body reads whose head code is not a void holds a unification MOVED into the head —
`head`'s argument is unified with the slot's variable, its term is written to `bvar_args + argn`,
and the bit stays set; every other bit is cleared.
"""
function decompile_head!(
    ld::PL_local_data{T}, clause::Clause{T}, head::term_t, variables::term_t,
    bvar_access::Union{Nothing, BitVector}, bvar_args::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    argp = 0
    argn = 0
    pushed = 0
    write_bvar = false
    rlast = false                                               # in a last-arg H_R* compound (10.1.21)
    if (clause.flags & GOAL_CLAUSE) != 0
        return PL_unify_atom(ld, head, mk_sym(T, Symbol("\$call")))    # ATOM_dcall
    end
    def = clause.predicate
    arity = def.arity                                           # di->arity
    if arity > 0
        f = lookupVolatileFunctor(ld, _atom_word!(ld, def.name), arity)    # def->functor->functor: the head keeps it
        PL_unify_compound(ld, head, f) || return false
        argp = PL_new_term_refs(ld, 2)
        argp == 0 && return false
        get_arg_ref!(ld, head, argp)
    else
        return PL_unify_atom(ld, head, def.name)                # (no instruction: I_EXITFACT)
    end

    PC = Code(clause, 1)
    while true
        c = fetchop(gd, PC)
        if pushed == 0 && bvar_access !== nothing && !write_bvar && argn < arity &&
            bvar_access[argn + 1] && c != I_NOP && c != I_CHP
            if c != H_VOID && c != H_VOID_N && c != I_ENTER && c != I_SSU_COMMIT &&
                c != I_SSU_CHOICE
                # Found moved var for arg: move the output to di->bvar_args
                unifyVarGC(ld, -(argp + 1), variables, VAROFFSET(argn)) || return false
                t2 = set_bvar_argp!(ld, bvar_args + argn)
                @assert t2 == argp + 2
                argp = t2
                write_bvar = true
            else
                bvar_access[argn + 1] = false
            end
        end
        if c == I_NOP || c == I_CHP
            PC = stepPC(gd, PC)
            continue
        elseif c == H_NIL
            PL_unify_nil(ld, argp) || return false
        elseif c == H_ATOM
            PL_unify_atomic(ld, argp, PC.literals[atom_literal(PC.codes[PC.pc + 1])]) ||
                return false
        elseif c == H_PTRINT
            PL_unify_atomic(ld, argp, mk_pointer(T, valInt(PC.codes[PC.pc + 1]))) ||
                return false
        elseif c == H_SMALLINT
            PL_unify_atomic(ld, argp, mk_gnd(T, valInt(PC.codes[PC.pc + 1]))) ||
                return false
        elseif c == H_SMALLINTW                                 # code_get_word(PC, &w); consInt((sword)w)
            PL_unify_atomic(ld, argp, mk_gnd(T, reinterpret(Int64, PC.codes[PC.pc + 1]))) ||
                return false
        elseif c == H_MPZ || c == H_MPQ || c == H_FLOAT || c == H_STRING
            PL_unify_atomic(ld, argp, PC.literals[PC.codes[PC.pc + 1]]) || return false
        elseif c == H_FIRSTVAR || c == H_VAR
            unifyVarGC(ld, -(argp + 1), variables, PC.codes[PC.pc + 1]) || return false
        elseif c == H_VOID
            if pushed == 0                                      # FIRSTVAR in the head
                unifyVarGC(ld, -(argp + 1), variables, VAROFFSET(argn)) || return false
            end
        elseif c == H_VOID_N
            for _ in 1:Int(PC.codes[PC.pc + 1])
                if pushed == 0                                  # FIRSTVAR in the head
                    unifyVarGC(ld, -(argp + 1), variables, VAROFFSET(argn)) || return false
                    if bvar_access !== nothing                  # not moved
                        bvar_access[argn + 1] = false
                    end
                end
                argp, argn, write_bvar = _next_arg!(ld, argp, argn, pushed, write_bvar)
            end
            PC = stepPC(gd, PC)
            continue
        elseif c == H_FUNCTOR || c == H_LIST
            f = c == H_LIST ? ld.functor_dot2 : functor_operand_word(PC.codes[PC.pc + 1])
            t2 = PL_new_term_refs(ld, 2)
            t2 != 0 || return false
            a = _head_compound!(ld, argp, f)                    # PL_unify_compound(argp, f)
            a == 0 && return false
            _arg_ref_at!(ld, a, t2)                             # get_arg_ref(argp, t2)
            @assert t2 == argp + 2
            argp = t2
            pushed += 1
            PC = stepPC(gd, PC)
            continue
        elseif c == H_RFUNCTOR || c == H_RLIST
            f = c == H_RLIST ? ld.functor_dot2 : functor_operand_word(PC.codes[PC.pc + 1])
            if pushed == 0                                      # common_rfunctor: the last head argument
                pushed += 1
                rlast = true
            end
            a = _head_compound!(ld, argp, f)                    # PL_unify_compound(argp, f)
            a == 0 && return false
            _arg_ref_at!(ld, a, argp)                           # get_arg_ref(argp, argp)
            PC = stepPC(gd, PC)
            continue
        elseif c == H_POP || c == B_POP
            PL_reset_term_refs(ld, argp)
            argp -= 2
            pushed -= 1
        elseif c == H_LIST_FF
            p = _head_compound!(ld, argp, ld.functor_dot2)      # PL_unify_compound(argp, FUNCTOR_dot2)
            p == 0 && return false                              # p = argTermP(*p, 0)
            unifyVarGC(ld, p + 1, variables, PC.codes[PC.pc + 1]) || return false
            unifyVarGC(ld, p + 2, variables, PC.codes[PC.pc + 2]) || return false
        elseif c == I_EXITCATCH || c == I_EXITRESET || c == I_EXITFACT || c == I_EXIT ||   # fact
            c == I_ENTER || c == I_SSU_COMMIT || c == I_SSU_CHOICE      # H_VOID, H_VOID, I_ENTER; (SSU1, pl-comp.c:6157-6158)
            if rlast                                            # ended inside the last argument
                pushed -= 1
                argn += 1
            end
            @assert argn <= arity
            @assert pushed == 0
            while argn < arity
                if bvar_access !== nothing
                    bvar_access[argn + 1] = false
                end
                unifyVarGC(ld, -(argp + 1), variables, VAROFFSET(argn)) || return false
                argp, argn, write_bvar = _next_arg!(ld, argp, argn, pushed, write_bvar)
            end
            PL_reset_term_refs(ld, argp)
            return true
        elseif c == T_TRIE_GEN2 || c == T_TRIE_GEN3             # a compiled trie's clause has no head term
            return false
        else
            sysError(ld, "Illegal instruction in clause head: $(Int(c)) = $(Int(c))")
            return false                                        # fail
        end
        argp, argn, write_bvar = _next_arg!(ld, argp, argn, pushed, write_bvar)
        PC = stepPC(gd, PC)
    end
end

decompile_head!(
    ld::PL_local_data{T}, clause::Clause{T}, head::term_t, variables::term_t
) where {T} = decompile_head!(ld, clause, head, variables, nothing, 0)

# PORT: pl-comp.c NEXTARG as _next_arg!
# (and INCARG: decompile_head's two argument-advance macros)
# DIVERGES: a function of the state it changes, returned.
"`NEXTARG`: at the top level the next head argument (a moved one's pair dropped); then the next argument cell."
function _next_arg!(
    ld::PL_local_data{T}, argp::term_t, argn::Int, pushed::Int, write_bvar::Bool
)::Tuple{term_t, Int, Bool} where {T}
    if pushed == 0                                              # INCARG()
        argn += 1
        if write_bvar
            PL_reset_term_refs(ld, argp)
            argp -= 2
            write_bvar = false
        end
    end
    next_arg_ref!(ld, argp)
    return argp, argn, write_bvar
end

# PORT: pl-comp.c add_bvar_access
# DIVERGES: returns the new maximum, where upstream updates it through a pointer.
"Record that the code reads frame slot `index`, if that is a head argument (pl-comp.c)."
function add_bvar_access!(bits::BitVector, index::Int, max::Int)::Int
    if index < length(bits)                                     # index < di->arity
        bits[index + 1] = true
        if index > max
            max = index
        end
    end
    return max
end

# PORT: pl-comp.c mark_bvar_access
# DIVERGES: returns the bits — `nothing` where upstream sets `di->bvar_access` to NULL — and no
# `bvar_args` term references: `decompile!` makes that vector. An operand is one word here, so
# there is no `VM_DYNARGC`, `CA1_FLOAT` or `CA1_WORD` to step over.
"""
The head arguments the clause's code READS (pl-comp.c): by `B_VAR<N>`, by an operand that is a
variable to read, by an inline unification of two variables. One that the head code does not
leave a void holds a unification moved into the head. `nothing` when no argument is read.
"""
function mark_bvar_access(
    gd::PL_global_data{T}, clause::Clause{T}
)::Union{Nothing, BitVector} where {T}
    bits = falses(clause.predicate.arity)
    max = -1
    codes = clause.codes
    pc = 1
    while pc <= length(codes)
        c = fetchop(gd, codes, pc)
        info = codeTable(c)
        if c == B_VAR0 || c == A_VAR0
            max = add_bvar_access!(bits, 0, max)
        elseif c == B_VAR1 || c == A_VAR1
            max = add_bvar_access!(bits, 1, max)
        elseif c == B_VAR2 || c == A_VAR2
            max = add_bvar_access!(bits, 2, max)
        elseif c == B_UNIFY_FF || c == B_UNIFY_FV || c == B_UNIFY_VF
            max = add_bvar_access!(bits, VARNUM(codes[pc + 1]), max)
            max = add_bvar_access!(bits, VARNUM(codes[pc + 2]), max)
        else
            for i in 1:Int(info.arguments)
                if info.argtype[i] == CA1_VAR                   # CA1_FVAR is a write
                    max = add_bvar_access!(bits, VARNUM(codes[pc + i]), max)
                end
            end
        end
        pc += 1 + info.arguments                                # stepPC(pc)
    end
    max < 0 && return nothing                                   # moved, but not used in the body
    return bits
end

# ── decompiling a clause: head and body (pl-comp.c), V9d ────────────────────────────────────────
# PORT: pl-comp.c decompileInfo
# DIVERGES: `pc` is an index into the clause's code. Upstream's ARGP area on the local stack is two
# homes here: at the top level the vector `argp` (its words), inside a compound under construction
# the global position `argpos` (0: the vector) — upstream's `ARGP` pointing into the compound; the
# argument stack `atop` holds the `argpos` a `B_POP` restores (upstream's `aTop`). No `nvars`,
# `arity`, `bindings` (clause/3's variable names) or `bvar_access`/`bvar_args` (see `decompile!`).
"The state of one clause decompilation (pl-comp.c `decompileInfo`)."
mutable struct decompileInfo{T}
    const ld::PL_local_data{T}                  # (upstream's LD: the engine whose cells it makes, L1a)
    const clause::Clause{T}
    pc::Int                                     # pc: pc for decompilation
    const variables::term_t                     # variables: the clause's variables, as term refs
    const argp::Vector{word}                    # argp: the decompilation stack (its top level)
    argpos::Int                                 # (argp inside a compound: a global position; 0: none)
    const atop::Vector{Int}                     # (the argument stack: argpos to restore)
    const shared_base::Int                      # First shared slot (CL_SHARED_SLOTS; 10.1.21)
    const shared_count::Int                     # # shared slots (0: none)
    const touched::Vector{UInt64}               # Last access of shared slots (`shared_count` stamps)
    clock::UInt64                               # Access counter
end

decompileInfo{T}(
    ld::PL_local_data{T}, clause::Clause{T}, pc::Int, variables::term_t,
    shared_base::Int=0, shared_count::Int=0
) where {T} =
    decompileInfo{T}(
        ld, clause, pc, variables, word[], 0, Int[], shared_base, shared_count,
        zeros(UInt64, shared_count), UInt64(0)
    )

# PORT: pl-comp.c unifyVar
# DIVERGES: `var` is a location (a global position, or `-slot`); `v < var` is `_loc_before` (S13LV3): of two unbound cells the
# younger is bound to the older, as `unify_simple_cells`, and a clause variable in a slot, above every cell, to `var`'s cell.
# Asserted: `var` is a cell where both are unbound (upstream: "always (?) a pointer into the global stack"), and (audit D-0100) a
# clause variable that is a cell is the OLDER — every location bound is a cell this decompilation allocated.
# DIVERGES (SYNC 10.1.21): upstream's argument is `decompileInfo *di` now (`vars = di->variables`; moved here, after `decompileInfo`, because
# the method signature names the type), and a variable of a shared slot (`di.shared_base`, `di.shared_count`) is stamped with `++di.clock` in
# `di.touched`: `renew_shared_vars!` finds the slots an alternative used.
"""
Bind the location `var` to the clause variable `i` (a frame offset) of `di.variables`, re-creating the
sharing as the decompiler builds a term (pl-comp.c): two unbound cells, the younger to the older;
an unbound `var`, to the variable's value. A shared slot (`CL_SHARED_SLOTS`) is stamped as touched.
"""
function unifyVar(
    di::decompileInfo{T}, var::Int, i::code
)::Bool where {T}
    ld = di.ld
    variables = di.variables
    i -= VAROFFSET(0)
    slot = Int(i) - di.shared_base                              # (Int: `i` is unsigned, `shared_base` may exceed it)
    if slot >= 0 && slot < di.shared_count
        di.clock += 1
        di.touched[slot + 1] = di.clock                         # di->touched[i-di->shared_base] = ++di->clock
    end
    kv, wv, pv = _deref_loc(ld, -(variables + Int(i) + 1))     # v = valTermRef(vars+i); deRef(v)
    k, w, p = _deref_loc(ld, var)                               # deRef(var)
    if kv == DU_CELL && k == DU_CELL
        @assert p > 0 "unifyVar: an unbound variable outside the global stack"
        if _loc_before(pv, p)                                   # v < var
            _bind_const!(ld, p, makeRefG(pv))                   # Trail(var, makeRefG(v))
        else
            _bind_const!(ld, pv, makeRefG(p))                   # Trail(v, makeRefG(var))
        end
    elseif k == DU_CELL                                         # retract called with bounded var
        _bind_const!(ld, p, _value_word!(ld, wv))               # Trail(var, *v) (a side word: f3-1)
    else
        error("unifyVar: the location is bound")                # assert(0)
    end
    return true
end

# PORT: pl-comp.c makeVarRef
# A reference word of storage `STG_INLINE`: no live reference has it (`makeRefG`, `makeRefLok`).
"The decompilation stack's word for clause variable `i` (a frame offset), resolved by `build_term!` (pl-comp.c)."
makeVarRef(i::code)::word = (word(i) << LMASK_BITS) | TAG_REFERENCE

# PORT: pl-comp.c isVarRef
"The frame offset a `makeVarRef` word holds, or -1 (pl-comp.c)."
isVarRef(w::word)::Int =
    (tag(w) == TAG_REFERENCE && storage(w) == STG_INLINE) ? valPtr(w) : -1

"`*ARGP++ = w`: the next word of the decompilation stack, or of the compound under construction."
function _dpush!(di::decompileInfo{T}, w::word)::Nothing where {T}
    if di.argpos == 0
        push!(di.argp, w)
    else
        di.ld.gstack[di.argpos] = w
        di.argpos += 1
    end
    return nothing
end

# PORT: pl-comp.c var_common as _dvar!
"Clause variable `index` at ARGP: inside a compound unified at once (`unifyVar`), else its `makeVarRef`."
function _dvar!(di::decompileInfo{T}, nested::Int, index::code)::Nothing where {T}
    if nested > 0
        unifyVar(di, di.argpos, index) ||
            error("Decompiler: unifyVar failed")
        di.argpos += 1                                          # ARGP++
    else
        push!(di.argp, makeVarRef(index))
    end
    return nothing
end

# PORT: pl-comp.c put_functor
# DIVERGES: the position `t` of the compound is returned, where upstream stores `consCompound(t)`
# through its argument `p` (the caller of this port makes the word, `consPtr(t, TAG_COMPOUND |
# STG_GLOBAL)`); `GLOBAL_OVERFLOW` is not returned: the global stack grows (`allocGlobalCells!`)
# instead of the `gTop+1+arity > gMax` test.
"Lay out a compound of functor word `f` on the global stack, its arguments unbound; its position (pl-comp.c)."
function put_functor(ld::PL_local_data, f::word)::Int
    return _alloc_compound!(ld, f, arityFunctor(ld.functors, f))
end

# PORT: pl-comp.c common_bfunctor as _dput_functor!
"Put a compound of functor word `f` on the global stack at ARGP; its position."
function _dput_functor!(di::decompileInfo{T}, f::word)::Int where {T}
    a = put_functor(di.ld, f)
    _dpush!(di, consPtr(a, TAG_COMPOUND | STG_GLOBAL))          # *ARGP++ = w
    return a
end

# PORT: pl-comp.c build_term
# DIVERGES: the functor is its name and arity; nothing can overflow.
"""
Build `name/arity` on the global stack from the top `arity` words of the decompilation stack and
push it back (pl-comp.c): the last word is the last argument, or with `dir` 1 the first; a
`makeVarRef` is unified with its cell (`unifyVar`), any other word copied in.
"""
function build_term!(
    di::decompileInfo{T}, name::T, arity::Int, dir::Int=-1
)::Nothing where {T}
    ld = di.ld
    nw = _atom_word!(ld, name)
    if arity == 0
        push!(di.argp, nw)                                      # *ARGP++ = nameFunctor(f)
        return nothing
    end
    a = _alloc_compound!(ld, lookupVolatileFunctor(ld, nw, arity), arity)  # (upstream's `f` is the clause's own word)
    term = consPtr(a, TAG_COMPOUND | STG_GLOBAL)
    a = dir == 1 ? a + 1 : a + arity                            # now a points to last argument
    n = length(di.argp)                                         # ARGP--
    for j in 0:(arity - 1)
        w = di.argp[n - j]
        var = isVarRef(w)
        if var >= 0
            unifyVar(di, a, code(var)) || error("build_term: unifyVar failed")
        else
            ld.gstack[a] = w                                    # *a = *ARGP
        end
        a += dir
    end
    resize!(di.argp, n - arity)
    push!(di.argp, term)                                        # *ARGP++ = term
    return nothing
end

# PORT: pl-comp.c dc_kind
# (10.1.21) What to do after the decompilation of a nested body (`decompileBodyIter!`) is completed.
@enum dc_kind::UInt8 begin
    DC_OR_A                 # (A ; B): after A
    DC_OR_B                 # (A ; B): after B
    DC_NOT                  # \+ A: after A
    DC_DET                  # $ A: after A
    DC_ITE_COND             # (A -> B ; C): after A
    DC_ITE_THEN             # (A -> B ; C): after B
    DC_ITE_ELSE             # (A -> B ; C): after C
    DC_IT_COND              # (A -> B): after A
    DC_IT_THEN              # (A -> B): after B
end

# PORT: pl-comp.c dc_frame
# DIVERGES (SYNC 10.1.21): upstream's `f` is a `functor_t` (FUNCTOR_ifthen2 or FUNCTOR_softcut2); here the Symbol of its name
# (`->` or `*->`, arity 2), as `build_term!` takes it in this file. `until` is an index, 0 for NULL (see `decompileBodyNoShift!`).
"""
Control structures are decompiled with an explicit stack of continuation frames rather than recursion (pl-comp.c): a frame saves the state
of the enclosing level and tells what to do after the decompilation of a nested body is completed.
"""
struct dc_frame
    kind::dc_kind
    end_::code                                  # end and until of the enclosing level
    until::Int
    nested::Int                                 # nested and pushed of the enclosing level
    pushed::Int
    adr1::Int                                   # (A -> B ; C): start of C
    cut::code                                   # cut instruction that ends the condition
    f::Symbol                                   # name of the (soft) if-then functor
    clock::UInt64                               # di.clock when entering a disjunction (10.1.21)
end

"A frame of a construct without the (soft) if-then fields (`adr1`, `cut`, `f` unset)."
dc_frame(kind::dc_kind, end_::code, until::Int, nested::Int, pushed::Int) =
    dc_frame(kind, end_, until, nested, pushed, 0, C_END, :_, UInt64(0))

"The frame a `DC_DESCEND` pushes after `frame` was popped: its `adr1`, `cut` and `f` stay (upstream's `frame` struct keeps them)."
function _dc_next(
    frame::dc_frame, kind::dc_kind, end_::code, until::Int, nested::Int, pushed::Int
)::dc_frame
    return dc_frame(
        kind, end_, until, nested, pushed, frame.adr1, frame.cut, frame.f, frame.clock
    )
end

# PORT: pl-comp.c renew_shared_vars
# DIVERGES (SYNC 10.1.21): upstream `setVar(*valTermRef(...))` resets the term reference's cell in place, "without allocating
# global stack"; here a term reference holds a global cell's reference (`PL_new_term_refs`), so `PL_put_variable` allocates ONE global cell
# per renewed slot. That cell is older than every compound the next alternative builds, so `unifyVar`'s `pv < p` assertion (D-0100) holds.
"""
Called when entering the next alternative of a disjunction (pl-comp.c): the slots from `clause.shared_base` accessed since the clock `since`
(the previous alternative) hold branch-local variables of that alternative; if this alternative uses them they belong to a new variable
(see `assign_shared_slots!`).
"""
function renew_shared_vars!(di::decompileInfo{T}, since::UInt64)::Nothing where {T}
    for i in 0:(di.shared_count - 1)
        if di.touched[i + 1] > since
            PL_put_variable(di.ld, di.variables + di.shared_base + i)
        end
    end
    return nothing
end

# PORT: pl-comp.c decompileBodyNoShift
# DIVERGES: every instruction the kernel's compiler emits in a body — the `H_` ones too, which
# build the other side of an inline `Var = Term` (the others raise, as upstream's
# `sysError` for an unknown instruction); a constant is the clause's literal, exactly; a compound
# under construction is a frame closed at its `B_POP`, with the `B_RFUNCTOR`/`B_RLIST` chain of its
# last argument (as `decompile_head!`); returns nothing — there is no stack to overflow, so no
# `*_OVERFLOW` and no retry loop (`decompileBody`'s). `end_` is an instruction, `code(typemax)` for
# upstream's `(code)-1`; `until` is an index, 0 for NULL. `case D_BREAK` is `fetchop`; the
# arithmetic instructions are the cases of upstream's merged `case` labels (`A_INTEGER` with the
# word forms `H_SMALLINTW`/`B_SMALLINTW`/`A_INTEGERW`, which only `'\$vm_assert'/3` writes: the operand is the
# raw integer, no tagged word; `A_DOUBLE`/`A_MPZ`/`A_MPQ` with `B_FLOAT`/`B_MPZ`: the operand is a literal).
# Since MOD3a `I_CALLM`/`I_DEPARTM` decompile to `M:Goal` (pl-comp.c:6842-6851), since MOD3b `I_CALLATM`/`I_DEPARTATM`/`I_CALLATMV`/`I_DEPARTATMV` to
# `Goal@M` or `PM:Goal@M` (pl-comp.c:6801-6840), and `I_CONTEXT` here "should never happen" (c:6792-6794;
# `decompile!` takes it).
# DIVERGES (SYNC 10.1.21): upstream splits it as `decompileBodyNoShift` (the segstack `stack` of `dc_frame`, `double sbuf[64]`
# in-line, `initSegStack`/`clearSegStack`) around `decompileBodyIter`; the stack is a Julia Vector, so there is no ERR_NOMEM return from
# `DC_DESCEND` (`pushSegStack` cannot fail) and the wrapper just creates the Vector. Upstream's `rc` is an `int`: `true` or an error code.
"""
Decompile body code from `di.pc` up to the instruction `end_` or the position `until` (pl-comp.c):
each goal is built on the decompilation stack from its arguments' instructions, and the goals are
joined by `,/2`, right-nested — one term is left on the stack. A nested control structure is
decompiled by `decompileBodyIter!` on an explicit stack of `dc_frame`s, not by recursion.
"""
function decompileBodyNoShift!(
    di::decompileInfo{T}, end_::code, until::Int
)::Nothing where {T}
    stack = dc_frame[]
    decompileBodyIter!(di, end_, until, stack)
    return nothing
end

# PORT: pl-comp.c decompileBodyIter
"The loop of `decompileBodyNoShift!` over the levels of nested control structures; `stack` holds the frames of the enclosing levels."
function decompileBodyIter!(
    di::decompileInfo{T}, end_::code, until::Int, stack::Vector{dc_frame}
)::Nothing where {T}
    nested = 0                                                  # Nesting level
    pushed = 0                                                  # Subclauses pushed on the stack
    ld = di.ld
    gd = _query_gd(ld)
    codes = di.clause.codes
    lits = di.clause.literals
    @label level_start
    while di.pc != until
        op = fetchop(gd, codes, di.pc)
        di.pc += 1
        if op == end_
            di.pc -= 1
            break
        end
        if op == A_ENTER || op == I_NOP || op == I_CHP
            continue
        elseif op == B_ATOM || op == H_ATOM
            _dpush!(di, _word_of!(ld, lits[atom_literal(codes[di.pc])]))
            di.pc += 1
        elseif op == H_PTRINT || op == B_PTRINT
            _dpush!(di, codes[di.pc])            # the operand is the pointer integer's word
            di.pc += 1
        elseif op == B_SMALLINT || op == H_SMALLINT
            _dpush!(di, _word_of!(ld, mk_gnd(T, valInt(codes[di.pc]))))  # the tagged word's integer (L1d step 4)
            di.pc += 1
        elseif op == A_INTEGER || op == H_SMALLINTW || op == B_SMALLINTW || op == A_INTEGERW
            # `consInt(*PC++)`, `consInt((sword)w)` of the word forms: the operand is the raw integer
            _dpush!(di, _word_of!(ld, mk_gnd(T, reinterpret(Int64, codes[di.pc]))))
            di.pc += 1
        elseif op == B_FLOAT || op == B_MPZ || op == B_MPQ ||
            op == B_STRING || op == H_FLOAT || op == H_MPZ ||
            op == H_MPQ || op == A_DOUBLE || op == A_MPZ || op == A_MPQ ||
            op == H_STRING
            _dpush!(di, _word_of!(ld, lits[codes[di.pc]]))
            di.pc += 1
        elseif op == B_NIL || op == H_NIL
            _dpush!(di, ld.atom_nil_w)
        elseif op == B_ARGVAR || op == B_ARGFIRSTVAR || op == B_FIRSTVAR ||
            op == B_UNIFY_VAR || op == B_UNIFY_FIRSTVAR || op == B_VAR ||
            op == H_FIRSTVAR || op == H_VAR || op == A_VAR || op == A_ROUNDTOWARDS_V
            _dvar!(di, nested, codes[di.pc])
            di.pc += 1
        elseif op == B_VAR0 || op == A_VAR0
            _dvar!(di, nested, VAROFFSET(0))
        elseif op == B_VAR1 || op == A_VAR1
            _dvar!(di, nested, VAROFFSET(1))
        elseif op == B_VAR2 || op == A_VAR2
            _dvar!(di, nested, VAROFFSET(2))
        elseif op == A_ROUNDTOWARDS_A                           # `float_rounding_name(*PC++)`
            _dpush!(di, _atom_word!(ld, float_rounding_name(T, Int(codes[di.pc]))))
            di.pc += 1
        elseif op == A_ADD || op == A_MUL                       # BUILD_TERM_REV(FUNCTOR_plus2/star2)
            build_term!(di, mk_sym(T, op == A_ADD ? Symbol("+") : Symbol("*")), 2, 1)
        elseif op == A_FUNC0 || op == A_FUNC1 || op == A_FUNC2 || op == A_FUNC
            fname, farity = functorArithFunction(Int(codes[di.pc]))
            di.pc += op == A_FUNC ? 2 : 1                       # A_FUNC: the arity operand follows
            build_term!(di, mk_sym(T, fname), farity, 1)        # BUILD_TERM_REV(functorArithFunction(*PC++))
        elseif op == A_CMP_VV || op == A_CMP_VI
            cmp = Int(codes[di.pc])
            push!(di.argp, makeVarRef(codes[di.pc + 1]))
            push!(
                di.argp,
                if op == A_CMP_VV
                    makeVarRef(codes[di.pc + 2])
                else
                    consInt(reinterpret(Int64, codes[di.pc + 2]))
                end
            )
            di.pc += 3
            build_term!(di, mk_sym(T, cmpFunctor(cmp)), 2)      # f_common
            pushed += 1
        elseif A_LT <= op <= A_FIRSTVAR_IS                      # f_common, and A_FIRSTVAR_IS's variable first
            if op == A_FIRSTVAR_IS
                w = pop!(di.argp)                               # ARGP[0] = ARGP[-1]; ARGP[-1] = makeVarRef(index)
                push!(di.argp, makeVarRef(codes[di.pc]))
                push!(di.argp, w)
                di.pc += 1
            end
            build_term!(di, mk_sym(T, _arith_goal_name(op)), 2)
            pushed += 1
        elseif op == B_UNIFY_FF || op == B_UNIFY_FV || op == B_UNIFY_VV
            push!(di.argp, makeVarRef(codes[di.pc]))
            push!(di.argp, makeVarRef(codes[di.pc + 1]))
            di.pc += 2
            build_term!(di, mk_sym(T, Symbol("=")), 2)          # b_unify_exit
            pushed += 1
        elseif op == B_UNIFY_VF
            push!(di.argp, makeVarRef(codes[di.pc + 1]))        # ARGP[0]: the second operand
            push!(di.argp, makeVarRef(codes[di.pc]))            # ARGP[1]: the first
            di.pc += 2
            build_term!(di, mk_sym(T, Symbol("=")), 2)
            pushed += 1
        elseif op == B_UNIFY_FC || op == B_UNIFY_VC || op == B_EQ_VC || op == B_NEQ_VC
            push!(di.argp, makeVarRef(codes[di.pc]))
            push!(di.argp, _word_of!(ld, lits[codes[di.pc + 1]]))
            di.pc += 2
            f = if op == B_EQ_VC
                Symbol("==")
            elseif op == B_NEQ_VC
                Symbol("\\==")
            else
                Symbol("=")
            end
            build_term!(di, mk_sym(T, f), 2)
            pushed += 1
        elseif op == B_EQ_VV || op == B_NEQ_VV
            push!(di.argp, makeVarRef(codes[di.pc]))
            push!(di.argp, makeVarRef(codes[di.pc + 1]))
            di.pc += 2
            build_term!(di, mk_sym(T, op == B_EQ_VV ? Symbol("==") : Symbol("\\==")), 2)
            pushed += 1
        elseif op == B_ARG_CF || op == B_ARG_VF                 # arg_vf_cont
            if op == B_ARG_VF
                push!(di.argp, makeVarRef(codes[di.pc]))
            else
                push!(di.argp, _word_of!(ld, mk_gnd(T, reinterpret(Int64, codes[di.pc]))))  # consInt(i)
            end
            push!(di.argp, makeVarRef(codes[di.pc + 1]))
            push!(di.argp, makeVarRef(codes[di.pc + 2]))
            di.pc += 3
            build_term!(di, mk_sym(T, :arg), 3)
            pushed += 1
        elseif op == B_VOID || op == H_VOID
            _dpush!(di, word(0))                                # setVar(*ARGP++)
        elseif op == H_VOID_N
            for _ in 1:Int(codes[di.pc])
                _dpush!(di, word(0))
            end
            di.pc += 1
        elseif op == B_FUNCTOR || op == H_FUNCTOR || op == B_LIST || op == H_LIST
            f = if op == B_LIST || op == H_LIST
                ld.functor_dot2
            else
                di.pc += 1
                functor_operand_word(codes[di.pc - 1])
            end
            a = _dput_functor!(di, f)
            push!(di.atop, di.argpos)                           # pushArgumentStack(ARGP)
            di.argpos = a + 1                                   # ARGP = argTermP(w, 0)
            nested += 1
        elseif op == H_LIST_FF
            v1 = codes[di.pc]
            v2 = codes[di.pc + 1]
            di.pc += 2
            p = _dput_functor!(di, ld.functor_dot2)
            (
                unifyVar(di, p + 1, v1) &&
                unifyVar(di, p + 2, v2)
            ) ||
                error("Decompiler: unifyVar failed")
        elseif op == B_RFUNCTOR || op == H_RFUNCTOR || op == B_RLIST || op == H_RLIST
            f = if op == B_RLIST || op == H_RLIST
                ld.functor_dot2
            else
                di.pc += 1
                functor_operand_word(codes[di.pc - 1])
            end
            di.argpos = _dput_functor!(di, f) + 1               # ARGP = argTermP(w, 0)
        elseif op == B_POP || op == H_POP
            di.argpos = pop!(di.atop)                           # ARGP = *--aTop
            nested -= 1
        elseif op == B_UNIFY_EXIT
            build_term!(di, mk_sym(T, Symbol("=")), 2)
            pushed += 1
        elseif op == A_ADD_FC
            push!(di.argp, makeVarRef(codes[di.pc]))            # rvar
            push!(di.argp, makeVarRef(codes[di.pc + 1]))        # ivar
            push!(di.argp, _word_of!(ld, mk_gnd(T, reinterpret(Int64, codes[di.pc + 2]))))   # the integer operand (L1d step 4)
            di.pc += 3
            build_term!(di, mk_sym(T, Symbol("+")), 2)          # create B+<n>
            build_term!(di, mk_sym(T, :is), 2)
            pushed += 1
        elseif op == I_FAIL
            push!(di.argp, _atom_word!(ld, mk_sym(T, :fail)))
            pushed += 1
        elseif op == I_TRUE
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("true"))))
            pushed += 1
        elseif op == I_VAR || op == I_NONVAR || op == I_INTEGER || op == I_RATIONAL ||
            op == I_FLOAT || op == I_NUMBER || op == I_ATOMIC || op == I_ATOM ||
            op == I_STRING || op == I_COMPOUND || op == I_CALLABLE ||
            op == I_CALLCONT || op == I_SHIFT || op == I_SHIFTCP    # (LB4 b2, pl-comp.c:6758-6763)
            push!(di.argp, makeVarRef(codes[di.pc]))            # common_type_test
            di.pc += 1
            build_term!(di, mk_sym(T, _type_test_name(op)), 1)
            pushed += 1
        elseif op == I_CUT
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("!"))))
            pushed += 1
        elseif op == I_CUTCHP                                   # (LB4 b2, pl-comp.c:6772-6774)
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\$cut"))))
            pushed += 1
        elseif op == B_THROW                                    # f = FUNCTOR_dthrow1
            build_term!(di, mk_sym(T, Symbol("\$throw")), 1)
            pushed += 1
        elseif op == I_CALL1 || op == I_CALLN
            n = op == I_CALLN ? codes[di.pc] % Int : 0          # BUILD_TERM(FUNCTOR_call1) / callN; (int)*PC++
            op == I_CALLN && (di.pc += 1)
            build_term!(di, mk_sym(T, :call), n + 1)
            pushed += 1
        elseif op == I_DEPART || op == I_CALL
            def = di.clause.procedures[codes[di.pc]].definition
            di.pc += 1
            build_term!(di, def.name, def.arity)
            pushed += 1
        elseif op == I_DEPARTM || op == I_CALLM                 # (MOD3a, c:6842-6851)
            m = (ld.GD::PL_global_data{T}).modules[Int(codes[di.pc])]   # code2ptr(Module, XR(*PC++))
            def = di.clause.procedures[codes[di.pc + 1]].definition
            di.pc += 2
            build_term!(di, def.name, def.arity)                # BUILD_TERM(proc->definition->functor)
            g = pop!(di.argp)                                   # ARGP++; ARGP[-1] = ARGP[-2]
            push!(di.argp, _atom_word!(ld, m.atom))             # ARGP[-2] = m->name
            push!(di.argp, g)                                   # (swap arguments)
            build_term!(di, mk_sym(T, :(:)), 2)                 # BUILD_TERM(FUNCTOR_colon2)
            pushed += 1
        elseif op == I_DEPARTATMV || op == I_CALLATMV ||        # (MOD3b, c:6801-6840)
            op == I_DEPARTATM || op == I_CALLATM
            pm = Int(codes[di.pc])                              # Module pm = code2ptr(Module, *PC++)
            cm = codes[di.pc + 1]                               # cm: a module, or (ATMV) a variable offset
            def = di.clause.procedures[codes[di.pc + 2]].definition    # proc = code2ptr(Procedure, *PC++)
            di.pc += 3
            build_term!(di, def.name, def.arity)                # BUILD_TERM(proc->definition->functor)
            if pm != 0                                          # if ( pm )
                g = pop!(di.argp)                               # ARGP++; ARGP[-1] = ARGP[-2]
                push!(di.argp, _atom_word!(ld, (ld.GD::PL_global_data{T}).modules[pm].atom))  # ARGP[-2] = pm->name
                push!(di.argp, g)
                build_term!(di, mk_sym(T, :(:)), 2)             # BUILD_TERM(FUNCTOR_colon2)
            end
            if op == I_DEPARTATMV || op == I_CALLATMV
                _dvar!(di, nested, cm)                          # nested ? unifyVar(ARGP++, …, cm) : makeVarRef(cm)
            else
                push!(
                    di.argp,
                    _atom_word!(ld, (ld.GD::PL_global_data{T}).modules[Int(cm)].atom)
                )  # *ARGP++ = cm->name
            end
            build_term!(di, mk_sym(T, Symbol("@")), 2)          # BUILD_TERM(FUNCTOR_at_sign2)
            pushed += 1
        elseif op == I_CONTEXT                                  # (MOD3a, c:6792-6794)
            di.pc += 1
            @assert false "decompileBody: I_CONTEXT inside a body"   # should never happen
        elseif op == C_VAR || op == C_JMP || op == C_CUT || op == C_FASTCUT
            di.pc += 1
        elseif op == C_LCUTIFTHEN || op == C_LSCUT || op == C_LCUT      # a `!` in a condition
            di.pc += 1
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("!"))))
            pushed += 1
        elseif op == L_NOLCO
            di.pc += Int(codes[di.pc])
            di.pc += 1
        elseif op == C_VAR_N
            di.pc += 2
        elseif op == C_OR                                       # A ; B
            to_jump = Int(codes[di.pc])
            di.pc += 1
            push!(
                stack,
                dc_frame(DC_OR_A, end_, until, nested, pushed, 0, C_END, :_, di.clock)   # frame.clock = di->clock
            )
            end_ = code(typemax(UInt64))                        # DC_DESCEND(DC_OR_A, (code)-1, PC+to_jump)
            until = di.pc + to_jump
            nested = 0
            pushed = 0
            @goto level_start
        elseif op == C_IFTHENELSE || op == C_FASTCOND || op == C_SOFTIF    # A -> B ; C (ifcommon)
            if op == C_FASTCOND
                cut = C_FASTCUT
                f = Symbol("->")
            elseif op == C_SOFTIF                               # A *-> B ; C
                cut = C_SOFTCUT
                f = Symbol("*->")
            else
                cut = C_CUT
                f = Symbol("->")
            end
            di.pc += 1                                          # skip the 'MARK' variable
            jmp = Int(codes[di.pc])
            di.pc += 1
            adr1 = di.pc + jmp
            push!(
                stack,
                dc_frame(DC_ITE_COND, end_, until, nested, pushed, adr1, cut, f, di.clock)   # frame.clock = di->clock
            )
            end_ = cut                                          # DC_DESCEND(DC_ITE_COND, frame.cut, NULL)
            until = 0
            nested = 0
            pushed = 0
            @goto level_start
        elseif op == C_NOT                                      # \+ A
            di.pc += 2                                          # skip the two arguments
            push!(stack, dc_frame(DC_NOT, end_, until, nested, pushed))
            end_ = C_CUT                                        # DC_DESCEND(DC_NOT, C_CUT, NULL)
            until = 0
            nested = 0
            pushed = 0
            @goto level_start
        elseif op == C_DET                                      # $ A
            di.pc += 2                                          # skip the two arguments
            push!(stack, dc_frame(DC_DET, end_, until, nested, pushed))
            end_ = C_DETTRUE                                    # DC_DESCEND(DC_DET, C_DETTRUE, NULL)
            until = 0
            nested = 0
            pushed = 0
            @goto level_start
        elseif op == C_IFTHEN || op == C_SOFTIFTHEN             # A -> B, A *-> B (c_ifthen)
            cut = op == C_IFTHEN ? C_CUT : C_SCUT               # C_CUT takes 1 arg, C_SCUT 0
            f = op == C_IFTHEN ? Symbol("->") : Symbol("*->")
            di.pc += 1
            push!(
                stack,
                dc_frame(DC_IT_COND, end_, until, nested, pushed, 0, cut, f, UInt64(0))
            )
            end_ = cut                                          # DC_DESCEND(DC_IT_COND, frame.cut, NULL)
            until = 0
            nested = 0
            pushed = 0
            @goto level_start
        elseif op == I_CATCH                                    # (since V9f)
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\$catch"))))
            pushed += 1
        elseif op == I_RESET                                    # (LB4 b2, pl-comp.c:6778-6780)
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\$reset"))))
            pushed += 1
        elseif op == I_YIELD                                    # (LB4 b2, pl-comp.c:6781-6783)
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\$yield"))))
            pushed += 1
        elseif op == I_DET                                      # (since V9f)
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\$"))))
            pushed += 1
        elseif op == I_CALLCLEANUP                              # (since V9g)
            push!(di.argp, _atom_word!(ld, mk_sym(T, Symbol("\$call_cleanup"))))
            pushed += 1
            if codes[di.pc] == I_EXITCLEANUP
                di.pc += 1
            end
        elseif op == I_EXITCATCH || op == I_EXITRESET           # goto exit
            di.pc -= 1
            break
        elseif op == I_EXIT
            # break (out of upstream's switch): nothing
        else
            sysError(
                ld, "Decompiler: unknown instruction in clause body: $(codeTable(op).name)"
            )
            return nothing
        end
    end

    while pushed > 1
        build_term!(di, mk_sym(T, Symbol(",")), 2)
        pushed -= 1
    end

    isempty(stack) && return nothing                            # !popSegStack(stack, &frame, dc_frame)
    frame = pop!(stack)
    end_ = frame.end_
    until = frame.until
    nested = frame.nested
    pushed = frame.pushed

    # What to do after the decompilation of a nested body is completed (`switch( frame.kind )`); each case
    # either descends again (DC_DESCEND: push the frame of this level, `nested = pushed = 0`) or builds its term and goes on at this level.
    if frame.kind == DC_OR_A
        di.pc -= 1                                              # get C_JMP argument
        to_jump = Int(codes[di.pc])
        di.pc += 1
        renew_shared_vars!(di, frame.clock)
        push!(stack, _dc_next(frame, DC_OR_B, end_, until, nested, pushed))
        end_ = code(typemax(UInt64))
        until = di.pc + to_jump
        nested = 0
        pushed = 0
        @goto level_start
    elseif frame.kind == DC_OR_B
        build_term!(di, mk_sym(T, Symbol(";")), 2)
        pushed += 1
        @goto level_start
    elseif frame.kind == DC_NOT
        di.pc += 3                                              # skip C_CUT <n> and C_FAIL
        build_term!(di, mk_sym(T, Symbol("\\+")), 1)
        pushed += 1
        @goto level_start
    elseif frame.kind == DC_DET
        while true                                              # Skip to after C_DETFALSE
            op = fetchop(gd, codes, di.pc)
            di.pc += 1 + codeTable(op).arguments                # stepPC(PC)
            op == C_DETFALSE && break
        end
        build_term!(di, mk_sym(T, Symbol("\$")), 1)
        pushed += 1
        @goto level_start
    elseif frame.kind == DC_ITE_COND
        di.pc += 2                                              # skip the cut
        push!(stack, _dc_next(frame, DC_ITE_THEN, end_, until, nested, pushed))
        end_ = code(typemax(UInt64))
        until = frame.adr1
        nested = 0
        pushed = 0
        @goto level_start
    elseif frame.kind == DC_ITE_THEN
        build_term!(di, mk_sym(T, frame.f), 2)
        di.pc -= 1
        to_jump = Int(codes[di.pc])
        di.pc += 1
        renew_shared_vars!(di, frame.clock)
        push!(stack, _dc_next(frame, DC_ITE_ELSE, end_, until, nested, pushed))
        end_ = code(typemax(UInt64))
        until = di.pc + to_jump
        nested = 0
        pushed = 0
        @goto level_start
    elseif frame.kind == DC_ITE_ELSE
        build_term!(di, mk_sym(T, Symbol(";")), 2)
        pushed += 1
        @goto level_start
    elseif frame.kind == DC_IT_COND
        di.pc += frame.cut == C_CUT ? 2 : 1                     # skip C_(S)CUT
        push!(stack, _dc_next(frame, DC_IT_THEN, end_, until, nested, pushed))
        end_ = C_END
        until = 0
        nested = 0
        pushed = 0
        @goto level_start
    elseif frame.kind == DC_IT_THEN
        di.pc += 1
        build_term!(di, mk_sym(T, frame.f), 2)
        pushed += 1
        @goto level_start
    end
    error("decompileBodyIter!: unknown frame kind")             # default: assert(0); return false
end

"The name of the type test instruction `op` compiles (`type_tests`, and var/1, nonvar/1)."
function _type_test_name(op::code)::Symbol
    op == I_VAR && return :var
    op == I_NONVAR && return :nonvar
    op == I_CALLCONT && return Symbol("\$call_continuation")  # FUNCTOR_dcall_continuation1 (LB4 b2)
    op == I_SHIFT && return Symbol("\$shift")                  # FUNCTOR_dshift1
    op == I_SHIFTCP && return Symbol("\$shift_for_copy")       # FUNCTOR_dshift_for_copy1
    for (instruction, name) in type_tests
        op == instruction && return Symbol(name)
    end
    error("_type_test_name: $(codeTable(op).name) is not a type test")
end

# PORT: pl-comp.c decompileBodyNoShift as _arith_goal_name
# (the `f_common` functors of the arithmetic comparisons)
"The name of the goal the arithmetic instruction `op` (`A_LT` .. `A_FIRSTVAR_IS`) decompiles to (pl-comp.c)."
function _arith_goal_name(op::code)::Symbol
    op == A_LT && return Symbol("<")                           # FUNCTOR_smaller2
    op == A_LE && return Symbol("=<")                          # FUNCTOR_smaller_equal2
    op == A_GT && return Symbol(">")                           # FUNCTOR_larger2
    op == A_GE && return Symbol(">=")                          # FUNCTOR_larger_equal2
    op == A_EQ && return Symbol("=:=")                         # FUNCTOR_ar_equals2
    op == A_NE && return Symbol("=\\=")                        # FUNCTOR_ar_not_equal2
    (op == A_IS || op == A_FIRSTVAR_IS) && return :is          # FUNCTOR_is2
    error("_arith_goal_name: $(codeTable(op).name) is not an arithmetic goal")
end

# PORT: pl-comp.c cmpFunctor
# DIVERGES: answers the functor's name; its arity is 2.
"The comparison functor for the `cmp` operand of `A_CMP_VV` and `A_CMP_VI`, by name (pl-comp.c)."
function cmpFunctor(cmp::Int)::Symbol
    cmp == LT && return Symbol("<")                            # FUNCTOR_smaller2
    cmp == GT && return Symbol(">")                            # FUNCTOR_larger2
    cmp == LE && return Symbol("=<")                           # FUNCTOR_smaller_equal2
    cmp == GE && return Symbol(">=")                           # FUNCTOR_larger_equal2
    cmp == NE && return Symbol("=\\=")                         # FUNCTOR_ar_not_equal2
    cmp == EQ && return Symbol("=:=")                          # FUNCTOR_ar_equals2
    error("cmpFunctor: $cmp is no comparison")                 # assert(0)
end

# PORT: pl-comp.c decompileBody
# DIVERGES: no foreign frame and no retry after a stack shift (see `decompileBodyNoShift!`); the
# decompilation stack is a vector, so its one word is written into `vbody`'s slot at the end, where
# upstream's ARGP is that slot from the start.
"Decompile body code from `di.pc` (see `decompileBodyNoShift!`) and unify the term `body` references with it (pl-comp.c)."
function decompileBody!(
    ld::PL_local_data{T}, di::decompileInfo{T}, body::term_t, end_::code, until::Int
)::Bool where {T}
    vbody = PL_new_term_ref(ld)
    decompileBodyNoShift!(di, end_, until)
    _query_gd(ld).vsysError_active != 0 && return false         # the process end of an unknown instruction returned
    @assert length(di.argp) == 1 && di.argpos == 0 && isempty(di.atop)
    w = pop!(di.argp)
    var = isVarRef(w)                                           # ARGP = valTermRef(vbody), a fresh unbound slot
    if var >= 0                                                 # the body is a variable: a reference to its cell
        slot = var - Int(VAROFFSET(0)) - di.shared_base
        if 0 <= slot < di.shared_count                          # as `unifyVar`: di->touched[..] = ++di->clock
            di.clock += 1
            di.touched[slot + 1] = di.clock
        end
        _slot_link!(ld, vbody + 1, di.variables + var - Int(VAROFFSET(0)) + 1)
    else
        _loc_store!(ld, -(vbody + 1), w)
    end
    return PL_unify(ld, body, vbody)
end

# PORT: pl-comp.c decompile_head as decompile_bindings!
# (the `if ( di->bindings )` block at the top of upstream's `decompile_head`, pl-comp.c:5940-5956; run once
# from `decompile!`, before the head is decompiled — the variables are unbound until then)
"Unify the term reference `bindings` with `[0=V0, 1=V1, …]`, `Vn` the clause's variable `n` (term reference `variables + n`) (pl-comp.c)."
function decompile_bindings!(
    ld::PL_local_data{T}, clause::Clause{T}, bindings::term_t, variables::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, bindings)
    head = PL_new_term_ref(ld)
    (tail == 0 || head == 0) && return false
    a = PL_new_term_ref(ld)
    for n in 0:(Int(clause.prolog_vars) - 1)
        PL_unify_list(ld, tail, head, tail) || return false
        PL_unify_functor(ld, head, mk_sym(T, :(=)), 2) || return false
        _PL_get_arg(ld, 1, head, a)
        PL_unify_integer(ld, a, n) || return false
        _PL_get_arg(ld, 2, head, a)
        PL_unify(ld, a, variables + n) || return false
    end
    return PL_unify_nil(ld, tail)
end

# PORT: pl-comp.c decompile
# DIVERGES: the clause term is its two sides, term references `head` and `body` — upstream takes
# `Head :- Body` or a bare head, and for a fact with a body unifies that with `true` first, as here;
# every term reference it makes is freed on return (see `decompileHead!`). The body's code starts
# after `I_ENTER` (an SSU clause's `I_SSU_COMMIT`/`I_SSU_CHOICE`, since SSU1), found by stepping over
# the head's instructions, where upstream's head decompiler leaves `di->pc` there. The NECK is not
# built: `Head => Body` and `Head ?=> Body` decompile into their two sides as `Head :- Body` does —
# clause/2's split (upstream's `get_head_and_body_clause` of the term); a caller that needs the neck
# reads `clause_functor` (`'$rule'/2`, retract/1). `bindings` (since D1) is `decompile_bindings!`. Since MOD3a a body starting with
# `I_CONTEXT m` is `m:Body` (pl-comp.c:6315-6324, `_decompile_context!`). A clause with
# `CL_HEAD_TERMS` gets its moved unifications back (`mark_bvar_access`, the head decompiler,
# `moved_unifications!`).
# SYNC: 11.1.0. Upstream's `decompile_` is the rest of the function, apart so that `decompile` frees `di->touched` on every return; here one function.
"""
    decompile!(ld, clause, head, body) -> Bool
    decompile!(ld, clause, head, body, bindings) -> Bool

Unify the terms `head` and `body` reference with the clause `clause`'s code describes, with fresh
variables, under the bindings in `ld` (pl-comp.c): a fact's body is `true`. The bindings stay on
the trail for the caller to undo. With a `bindings` term reference (not 0; `'\$clause'/4`'s) it is
unified with the list `[0=V0, 1=V1, …]` of the clause's variables, in clause-variable order.
"""
function decompile!(
    ld::PL_local_data{T}, clause::Clause{T}, head::term_t, body::term_t, bindings::term_t=0
)::Bool where {T}
    top = ld.lTop
    try
        nv = Int(clause.prolog_vars)
        variables = nv == 0 ? 0 : PL_new_term_refs(ld, nv)
        # shared_base/shared_count of the decompileInfo (C `decompile`): only with CL_SHARED_SLOTS and prolog_vars > shared_base
        # (DIVERGES: `touched` is a Vector, upstream's tmp_malloc'd array); decompile_body_range! keeps 0, 0 ("the actual frame variables").
        shared =
            (clause.flags & CL_SHARED_SLOTS) != 0 && clause.prolog_vars > clause.shared_base
        sb = shared ? Int(clause.shared_base) : 0
        sc = shared ? nv - sb : 0
        bindings != 0 &&
            (decompile_bindings!(ld, clause, bindings, variables) || return false)
        bvar_access =
            if (clause.flags & CL_HEAD_TERMS) != 0
                mark_bvar_access(_query_gd(ld), clause)
            else
                nothing
            end
        if bvar_access !== nothing                              # (a rule: a fact moves nothing)
            bvar_args = PL_new_term_refs(ld, findlast(bvar_access)::Int)   # max+1
            decompile_head!(ld, clause, head, variables, bvar_access, bvar_args) ||
                return false
            pc = _body_start(_query_gd(ld), clause)
            b = PL_copy_term_ref(ld, body)
            pc = _decompile_context!(ld, clause, b, pc)
            pc == 0 && return false
            if fetchop(_query_gd(ld), clause.codes, pc) == I_EXIT
                return moved_unifications!(ld, b, variables, bvar_access, bvar_args, false)
            end
            moved_unifications!(ld, b, variables, bvar_access, bvar_args, true) ||
                return false
            di = decompileInfo{T}(ld, clause, pc, variables, sb, sc)
            return decompileBody!(ld, di, b, I_EXIT, 0)
        end
        if (clause.flags & UNIT_CLAUSE) != 0                    # fact; deal with a :- A
            PL_unify_atom(ld, body, mk_sym(T, Symbol("true"))) || return false
            return decompile_head!(ld, clause, head, variables)
        end
        decompile_head!(ld, clause, head, variables) || return false
        pc = _body_start(_query_gd(ld), clause)
        body = PL_copy_term_ref(ld, body)
        pc = _decompile_context!(ld, clause, body, pc)
        pc == 0 && return false
        if fetchop(_query_gd(ld), clause.codes, pc) == I_EXIT
            return PL_unify_atom(ld, body, mk_sym(T, Symbol("true")))
        end
        di = decompileInfo{T}(ld, clause, pc, variables, sb, sc)
        return decompileBody!(ld, di, body, I_EXIT, 0)
    finally
        PL_reset_term_refs(ld, top)
    end
end

# From pl-comp.c decompile (c:6315-6324 at the pin; MOD3a):
#     if ( fetchop(PC) == I_CONTEXT )
#     { Module context = code2ptr(Module, PC[1]);
#       term_t a = PL_new_term_ref();
#       PC += 2;
#       TRY(PL_unify_functor(body, FUNCTOR_colon2));
#       _PL_get_arg(1, body, a);
#       TRY(PL_unify_atom(a, context->name));
#       _PL_get_arg(2, body, body);
#     }
"""
At body code position `pc` of `clause`: an `I_CONTEXT m` makes the term `body` references `m:B` and
`body` then references `B`. Returns the position after it (`pc` itself without one), 0 when `body`
does not unify (pl-comp.c `decompile`).
"""
function _decompile_context!(
    ld::PL_local_data{T}, clause::Clause{T}, body::term_t, pc::Int
)::Int where {T}
    fetchop(_query_gd(ld), clause.codes, pc) == I_CONTEXT || return pc
    context = (ld.GD::PL_global_data{T}).modules[Int(clause.codes[pc + 1])]
    a = PL_new_term_ref(ld)
    PL_unify_functor(ld, body, mk_sym(T, :(:)), 2) || return 0
    _PL_get_arg(ld, 1, body, a)
    PL_unify_atom(ld, a, context.atom) || return 0
    _PL_get_arg(ld, 2, body, body)
    return pc + 2
end

# PORT: pl-comp.c decompile_body_range
# DIVERGES: `start` is an index into the clause's code.
"""
Decompile the body code of `clause` from `start` up to the instruction `end_` into term reference
`goal`, with the variables of the running frame `fr` (pl-comp.c).
"""
function decompile_body_range(
    ld::PL_local_data{T}, goal::term_t, fr::Int, clause::Clause{T}, start::Int, end_::code
)::Bool where {T}
    variables = ld.frames[fr].base + Int(VAROFFSET(0))          # consTermRef(argFrameP(fr, 0))
    di = decompileInfo{T}(ld, clause, start, variables)
    return decompileBody!(ld, di, goal, end_, 0)
end

# PORT: pl-comp.c start_of_cdet
# DIVERGES: positions are indexes into the clause's code.
"""
The `C_DET` that starts the guarded area whose `C_DETTRUE` or `C_DETFALSE` is at `pc_error`
(pl-comp.c): walking the clause's code, a `C_DET` whose `C_DETFALSE` is the error location is it;
for a `C_DETTRUE` it is the one with only `C_JMP` and variable balancing between that and its
`C_DETFALSE`.
"""
function start_of_cdet(gd::PL_global_data{T}, cl::Clause{T}, pc_error::Int)::Int where {T}
    codes = cl.codes
    pc = 1
    while pc <= length(codes)
        c = fetchop(gd, codes, pc)
        if c == C_DET
            pcfalse = pc + Int(codes[pc + 2]) + 3
            @assert fetchop(gd, codes, pcfalse) == C_DETFALSE
            pc_error == pcfalse && return pc

            if fetchop(gd, codes, pc_error) == C_DETTRUE
                pc2 = pc_error
                found = true
                while pc2 < pcfalse
                    c2 = fetchop(gd, codes, pc2)
                    if !(c2 == C_DETTRUE || c2 == C_JMP || c2 == C_VAR_N || c2 == C_VAR)
                        found = false                           # goto continue_outer
                        break
                    end
                    pc2 += 1 + codeTable(c2).arguments          # stepPC(pc2)
                end
                found && return pc
            end
        end
        pc += 1 + codeTable(c).arguments                        # stepPC(pc)
    end
    return error("start_of_cdet: no C_DET for the instruction at $pc_error")    # assert(0)
end

# PORT: pl-comp.c det_goal_error
# DIVERGES: the flag is read through `determinism_error_flag`, as a symbol; `found` is a symbol;
# `pc_error` an index into the frame's clause's code. The `DEBUG(MSG_DETERMINISM)` line prints in a debug build only
# (`DEBUG` is empty in a release build, pl-builtin.h:524).
"""
    det_goal_error(ld, fr, pc_error, found) -> Bool

The goal of a `\$/1` in frame `fr` — its `C_DETTRUE` or `C_DETFALSE` is at `pc_error` — was not
deterministic: `found` is `:nondet` or `:fail` (pl-comp.c). Under the flag `determinism_error`:
`error` raises `determinism_error(Goal, det, Found, goal)` and returns false, `warning` reports it
and returns true, `silent` returns true.
"""
function det_goal_error(
    ld::PL_local_data{T}, fr::Int, pc_error::Int, found::Symbol
)::Bool where {T}
    cl = (ld.frames[fr].clause::ClauseRef{T}).clause::Clause{T}
    pc_det = start_of_cdet(_query_gd(ld), cl, pc_error)
    a = determinism_error_flag(ld)                  # PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)
    a === :silent && return true

    if found === :fail
        clearUninitialisedVarsFrame(ld, fr, cl.codes, pc_det)
    end

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        goal = PL_new_term_ref(ld)
        rc = decompile_body_range(ld, goal, fr, cl, pc_det + 3, C_DETTRUE)
        if rc
            if a === :warning
                rc = printMessage(                  # PL_FUNCTOR, FUNCTOR_error2,
                    ld, :warning,                   #   PL_FUNCTOR, FUNCTOR_determinism_error4,
                    _message_term(                  #     PL_TERM, goal, PL_ATOM ×3,
                        ld, :error,                 #   PL_VARIABLE
                        _message_term(
                            ld, :determinism_error, goal, _err_atom(ld, mk_sym(T, :det)),
                            _err_atom(ld, mk_sym(T, found)), _err_atom(
                                ld, mk_sym(T, :goal)
                            )
                        ),
                        PL_new_term_ref(ld)
                    )
                )
            else
                rc = PL_error(ld, ERR_DET_GOAL, goal, mk_sym(T, :det), mk_sym(T, found))
            end
        end

        PL_close_foreign_frame(ld, fid)

        return rc
    end

    return false
end

# ORIGINAL: upstream's `di->pc` where `decompile_head` leaves it, after the head's last instruction:
# `I_ENTER`, or since SSU1 an SSU clause's `I_SSU_COMMIT`/`I_SSU_CHOICE` (pl-comp.c:6157-6158).
"Where a rule's body code starts: after its `I_ENTER`, `I_SSU_COMMIT` or `I_SSU_CHOICE` (upstream's `di->pc` after `decompile_head`)."
function _body_start(gd::PL_global_data{T}, clause::Clause{T})::Int where {T}
    PC = Code(clause, 1)
    c = fetchop(gd, PC)
    while c != I_ENTER && c != I_SSU_COMMIT && c != I_SSU_CHOICE
        PC = stepPC(gd, PC)
        c = fetchop(gd, PC)
    end
    return PC.pc + 1
end

# PORT: pl-comp.c moved_unification
"Unify `eq` with `Var = Term` for the moved unification of argument `i` (pl-comp.c)."
function moved_unification(
    ld::PL_local_data{T}, i::Int, eq::term_t, a::term_t, variables::term_t,
    bvar_args::term_t
)::Bool where {T}
    if PL_unify_functor(ld, eq, mk_sym(T, Symbol("=")), 2)
        _PL_get_arg(ld, 1, eq, a)
        PL_unify(ld, a, variables + i) || return false
        _PL_get_arg(ld, 2, eq, a)
        PL_unify(ld, a, bvar_args + i) || return false
        return true
    end
    return false
end

# PORT: pl-comp.c moved_unifications
# The pin cbf4e189 plus upstream fix 627ecb5d3 (BP2, a named backport): with no bit left set and no body, `body` is `true`.
# DIVERGES: the arity is the bits' length.
"""
Unify the term `body` references with the moved unifications of the clause — `Var = Term` for each
argument whose bit `decompile_head!` left set, in order, conjunct by conjunct — `body` moved to
the conjunction's rest when the clause `hasbody` (pl-comp.c).
"""
function moved_unifications!(
    ld::PL_local_data{T}, body::term_t, variables::term_t, bvar_access::BitVector,
    bvar_args::term_t, hasbody::Bool
)::Bool where {T}
    tmp = PL_new_term_refs(ld, 2)
    tmp == 0 && return false
    eq = tmp
    a = tmp + 1
    last = -1
    for i in 0:(length(bvar_access) - 1)
        if bvar_access[i + 1]
            last = i
        end
    end
    if last < 0 && !hasbody                                 # all were turned into head unification
        return PL_unify_atom(ld, body, mk_sym(T, Symbol("true")))
    end
    for i in 0:last
        if bvar_access[i + 1]
            if i == last && !hasbody
                moved_unification(ld, i, body, a, variables, bvar_args) || return false
                break
            end
            if PL_unify_functor(ld, body, mk_sym(T, Symbol(",")), 2)
                _PL_get_arg(ld, 1, body, eq)
                moved_unification(ld, i, eq, a, variables, bvar_args) || return false
                _PL_get_arg(ld, 2, body, body)
            end
        end
    end
    PL_reset_term_refs(ld, tmp)
    return true
end

# ── reading code (pl-incl.h, pl-comp.h, pl-comp.c) ──────────────────────────────────────────────
# PORT: pl-incl.h decode
# DIVERGES: takes the position and reads the word there — upstream's `decode(*PC)`; instructions
# are not threaded, so the word IS the instruction, as with upstream's `decode(wam) (wam)`.
"The instruction at `PC` (pl-incl.h)."
decode(PC::Code)::code = PC.codes[PC.pc]

# PORT: pl-comp.h stepPC
"The position of the instruction after the one at `PC` (pl-comp.h)."
stepPC(PC::Code{T}) where {T} =
    Code{T}(PC.codes, PC.literals, PC.pc + 1 + codeTable(decode(PC)).arguments)::Code{T}
# With the database: upstream's `stepPC`, which reads through a break-point. The form above is for code no break-point can be in
# (code under construction, a supervisor).
stepPC(gd::PL_global_data{T}, PC::Code{T}) where {T} =
    Code{T}(
        PC.codes, PC.literals, PC.pc + 1 + codeTable(fetchop(gd, PC)).arguments
    )::Code{T}

# PORT: pl-comp.h fetchop
# DIVERGES: the database is an argument; the position is a code vector and an index, or a `Code`.
"The instruction at `PC`, seen through a break-point (pl-comp.h `fetchop`)."
@inline function fetchop(
    gd::PL_global_data{T}, codes::Vector{code}, pc::Int
)::code where {T}
    op = codes[pc]                                              # op = decode(*PC)
    op == D_BREAK && (op = replacedBreak(gd, codes, pc))        # unlikely
    return op
end
@inline fetchop(gd::PL_global_data{T}, PC::Code{T}) where {T} =
    fetchop(gd, PC.codes, PC.pc)::code

# PORT: pl-comp.h fetchop_unlocked
# DIVERGES: as `fetchop`.
"`fetchop` for a caller that holds `L_BREAK` (pl-comp.h `fetchop_unlocked`)."
@inline function fetchop_unlocked(gd::PL_global_data{T}, PC::Code{T})::code where {T}
    op = decode(PC)
    op == D_BREAK && (op = replacedBreakUnlocked(gd, PC))       # unlikely
    return op
end

# PORT: pl-comp.h stepPC_unlocked
"`stepPC` for a caller that holds `L_BREAK` (pl-comp.h `stepPC_unlocked`)."
stepPC_unlocked(gd::PL_global_data{T}, PC::Code{T}) where {T} =
    Code{T}(
        PC.codes, PC.literals, PC.pc + 1 + codeTable(fetchop_unlocked(gd, PC)).arguments
    )::Code{T}

# PORT: pl-comp.c clauseBodyContext
# (pl-comp.c:5634 at the pin 18168e629eab)
# DIVERGES: the module is returned as its INDEX in `gd.modules` (as `definition.module_` and the `I_CONTEXT` operand,
# `code(m.index)`, hold it); upstream's `assert(0)` at `I_EXIT`/`I_EXITFACT` (a flagged clause with no `I_CONTEXT`) is an `error`.
"""
The module in which the body of `clause` runs, as an index in `gd.modules` (pl-comp.c): the operand of its
first `I_CONTEXT` when the clause carries `CL_BODY_CONTEXT`, else its predicate's module.
"""
function clauseBodyContext(gd::PL_global_data{T}, clause::Clause{T})::Int where {T}
    if (clause.flags & CL_BODY_CONTEXT) != 0                # ison(cl, CL_BODY_CONTEXT)
        PC = Code(clause, 1)                                # Code PC = cl->codes
        while true                                          # for(;; PC = stepPC(PC))
            op = fetchop(gd, PC)                                 # fetchop(PC)
            op == I_CONTEXT && return Int(PC.codes[PC.pc + 1])  # code2ptr(Module, PC[1])
            if op == I_EXIT || op == I_EXITFACT
                error("clauseBodyContext: CL_BODY_CONTEXT clause without I_CONTEXT")  # assert(0)
            end
            PC = stepPC(gd, PC)
        end
    end
    return Int(clause.predicate.module_)                    # cl->predicate->module
end

# PORT: pl-comp.c prevPC
# (pl-comp.c:4852 at the pin 18168e62; unchanged at af9e2e7e)
# DIVERGES: `nothing` is upstream's NULL; the range test `pc >= clause->codes && pc < end` is "`pc` lies in this clause's code vector, at
# an index in `1:length(codes)`" (positions are `Code`: a vector and an index, 1-based; `code_size` is `length(clause.codes)`).
"The instruction before the one at `pc` in the code of `clause`, or `nothing` when `pc` is not in it (pl-comp.c)."
function prevPC(
    gd::PL_global_data{T}, clause::Clause{T}, pc::Code{T}
)::Union{Nothing, Code{T}} where {T}
    last = length(clause.codes)                         # end = &clause->codes[clause->code_size]
    if pc.codes === clause.codes && 1 <= pc.pc <= last
        p = Code(clause, 1)                             # p = clause->codes
        while p.pc <= last                              # p < end
            n = stepPC(gd, p)
            n.pc == pc.pc && return p                   # n == pc
            p = n
        end
    end
    return nothing
end

# ── the atoms a clause's code names (pl-comp.c ATOM-GC) ─────────────────────────────────────────
# ORIGINAL (S13TRIET): the two forms of a `T_ATOM` / `T_TRY_ATOM` operand (upstream has one, the atom word).
# DIVERGES: the form is told by the high half: a packed operand holds its literal index (1 or more) there, an atom word
# nothing while the atom's index is below 2^(32 - LMASK_BITS) = 2^24.
"The atom word the operand `op` of `T_ATOM` / `T_TRY_ATOM` holds, raw or packed (`atom_operand`); 0: an opaque literal."
@inline function _trie_atom_word(op::code)::word
    return (op >> 32) == 0 ? word(op) : atom_operand_word(op)
end

# ORIGINAL (S13COVK): the word `T_ATOM` matches (upstream's operand is it). `'\$vm_assert'/3` also takes a small integer
# there (pl-comp.c `isConst`), which has no atom word: its word is the literal's, as `consInt`.
"The constant word the operand `op` of `T_ATOM` / `T_TRY_ATOM` stands for, `lits` the clause's literal table."
@inline function _trie_const_word(
    ld::PL_local_data{T}, op::code, lits::Vector{T}
)::word where {T}
    w = _trie_atom_word(op)
    return w != 0 ? w : _word_of!(ld, lits[atom_literal(op)])
end

# ORIGINAL: the test `isAtom(w)` on a `CA1_DATA` operand of 10.1.21's `for_atoms_in_codes`, which is the constant's word upstream. Here
# `H_ATOM`, `B_ATOM` and `L_ATOM` hold a packed operand (`atom_operand`, L1b C6b) whose atom word is `atom_operand_word` (0: an opaque literal
# of a grounded value SWI has no type for, no atom). A `T_ATOM` or `T_TRY_ATOM` operand is the atom word in a compiled trie (as upstream's,
# pl-vmi.jl) and the packed operand in a clause of `'\$vm_assert'/3` or of a state file: `_trie_atom_word` reads both. The other
# instructions hold the INDEX of a literal in the clause's table: it is an atom if the literal is a symbol, and its word is looked up.
"The atom word of the operand `v` (of the kind `CA1_DATA`) of the instruction `c`, 0 if the constant is no atom; `lits` the literal table."
function _data_operand_atom(
    gd::PL_global_data{T}, c::code, v::code, lits::Vector{T}, ld::L=nothing
)::word where {T, L}
    (c == H_ATOM || c == B_ATOM || c == L_ATOM) && return atom_operand_word(v)
    (c == T_ATOM || c == T_TRY_ATOM) && return _trie_atom_word(v)
    lit = lits[v]
    return if kind(lit) === SYM
        _uncounted_atom_word!(gd.atoms, gd.atom_symbols, lit, ld)
    else
        word(0)
    end
end

# PORT: pl-comp.c for_atoms_in_codes
# SYNC: 10.1.21
# DIVERGES: upstream's `(size, PC, func, ctx)` is `(func, gd, PC, size)`: `ctx` is whatever `func` closes over,
# `func(a)::Bool` replaces `int func(atom_t, void*)`, and `a` is the atom WORD (`code2atom`), upstream's `atom_t`.
# `gd` is the database whose atom table names a literal's atom; the atom of an operand is `_data_operand_atom`'s. No instruction
# has a variable number of arguments here (`stepDynPC`), so there is no `VM_DYNARGC` to skip. No `#ifdef O_ATOMGC` guard.
# `ld` is the running engine where the caller has one (`_uncounted_atom_word!`). The callbacks upstream passes as
# `func` are pl-proc.c `register_atom_clause` and `unregister_atom_clause` (src/pl-proc.jl) and pl-trie.c `register_trie_clause_atom`.
# `make_atom_reachable` and `make_atoms_reachable`, upstream's third callback of `forAtomsInCodes` and its caller (compiled only
# `#if SIZEOF_CODE < SIZEOF_WORD`, false on LP64, pl-comp.c:2253 call, :2288-:2340 bodies at 18168e62), are written below (COMP1);
# `_compileGoalClause!` calls them, whose code is not on the local stack.
# SYNC: 11.1.0 ff01f74d8, 77c3148da: `pfunc` and `mfunc`. DIVERGES: they come last and get the operand word, an index: the code does not
# know the procedure table of its clause; `forAtomsAndFunctorsInClause` turns the index into the procedure and the module.
"""
    for_atoms_in_codes(func, gd, PC, size, ffunc, ld=nothing, pfunc=nothing, mfunc=nothing) -> Bool

Call `func(atom_word)` for each atom the `size` code words from `PC` name (pl-comp.c); stop at the first call that
returns `false` and return `false`, else `true`. `ffunc(functor_word)`, unless `nothing`, is called for each functor (a
`CA1_FUNC` operand), `pfunc(operand)` for each procedure and `mfunc(operand)` for each module.
"""
function for_atoms_in_codes(
    func::F, gd::PL_global_data{T}, PC::Code{T}, size::Int, ffunc::FF, ld::L=nothing,
    pfunc::PF=nothing, mfunc::MF=nothing
)::Bool where {F, T, FF, L, PF, MF}
    ep = PC.pc + size                                           # ep = PC + size

    while PC.pc < ep
        c = fetchop(gd, PC)

        for (an, at) in enumerate(codeTable(c).argtype)         # for(int an=0; ats[an]; an++)
            at == 0x00 && break
            if at == CA1_DATA
                w = _data_operand_atom(gd, c, PC.codes[PC.pc + an], PC.literals, ld)
                w != 0 && !func(w) && return false              # isAtom(w)
            elseif at == CA1_FUNC
                ffunc === nothing || ffunc(_func_operand_word(c, PC.codes[PC.pc + an]))
            elseif at == CA1_PROC || at == CA1_LPROC            # (SYNC: 11.1.0 ff01f74d8)
                pfunc === nothing || pfunc(PC.codes[PC.pc + an])
            elseif at == CA1_MODULE                             # (SYNC: 11.1.0 77c3148da)
                mfunc === nothing || mfunc(PC.codes[PC.pc + an])
            end
        end

        PC = stepPC(gd, PC)
    end

    return true
end

# PORT: pl-comp.c forAtomsInCodes
"`for_atoms_in_codes` for the atoms alone (pl-comp.c)."
function forAtomsInCodes(
    func::F, gd::PL_global_data{T}, PC::Code{T}, size::Int, ld::L=nothing
)::Bool where {F, T, L}
    return for_atoms_in_codes(func, gd, PC, size, nothing, ld)
end

# PORT: pl-comp.c forAtomsAndFunctorsInClause
# SYNC: 11.1.0 ff01f74d8, 77c3148da
"""
As `forAtomsInClause`, also calling `ffunc(functor_word)` on the functors, `pfunc(procedure)` on the procedures and `mfunc(module)` on the
modules, each unless `nothing` (pl-comp.c).
"""
function forAtomsAndFunctorsInClause(
    func::F, gd::PL_global_data{T}, clause::Clause{T}, ffunc::FF, ld::L=nothing,
    pfunc::PF=nothing, mfunc::MF=nothing
)::Bool where {F, T, FF, L, PF, MF}
    return for_atoms_in_codes(
        func, gd, Code(clause, 1), length(clause.codes), ffunc, ld,
        pfunc === nothing ? nothing : op -> pfunc(clause.procedures[Int(op)]),  # code2ptr(Procedure, PC[an+1])
        # code2ptr(Module, PC[an+1]); 0 is NULL (I_CALLATM and its kind: the clause's own module), which acquireModulePtr and
        # releaseModule ignore
        mfunc === nothing ? nothing : op -> op == 0 || mfunc(gd.modules[Int(op)])
    )
end

# PORT: pl-comp.c forAtomsInClause
# DIVERGES: as `forAtomsInCodes`; `clause->code_size` is `length(clause.codes)`.
"`forAtomsInCodes` over the whole code of `clause` (pl-comp.c)."
function forAtomsInClause(
    func::F, gd::PL_global_data{T}, clause::Clause{T}, ld::L=nothing
)::Bool where {F, T, L}
    return forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes), ld)
end

# PORT: pl-comp.c stepDynPC
# (pl-comp.c:4822-4848 at the pin 18168e629eab)
# DIVERGES: every operand is ONE code word here (src/pl-vmi.jl OPERANDS: a string, big number or float is the index of
# its literal, not an inline block), so each case advances by one where upstream skips `code_get_indirect`'s block,
# CODES_PER_DOUBLE or CODES_PER_WORD; the cases are kept, as upstream's; `PC` is the position after the instruction.
"The position after the operands of the instruction `ci` describes, its operands starting at `PC` (pl-comp.c)."
function stepDynPC(PC::Code{T}, ci::code_info)::Code{T} where {T}
    pc = PC.pc
    for at in ci.argtype                                # for(; *ats; ats++)
        at == 0x00 && break
        if at == CA1_STRING || at == CA1_MPZ || at == CA1_MPQ
            pc += 1                                     # PC = code_get_indirect(PC, &m, &data): the literal index
        elseif at == CA1_FLOAT
            pc += 1                                     # PC += CODES_PER_DOUBLE: the literal index
        elseif at == CA1_WORD
            pc += 1                                     # PC += CODES_PER_WORD (1 on 64 bits)
        else
            pc += 1                                     # PC++
        end
    end
    return Code{T}(PC.codes, PC.literals, pc)
end

# PORT: pl-comp.c vm_list
# (pl-comp.c:7851-7876 at the pin 18168e629eab)
# DIVERGES: the database is an argument; so is the stream (`io`), where upstream's `Sdprintf` writes to `Serror`; `end_` `nothing` is
# upstream's NULL end (list up to the first exit instruction); the offset is `PC.pc - start.pc`, positions being
# 1-based indexes; the name is the table's, lower case, as pl-codetable.c spells it. `portable_vmi` does not update
# the listing (pl-comp.jl `is_portable_smallint`, probed in swipl 10.1.16).
"Print the instructions from `start` to `end_` (or to the first exit when `nothing`) to `io`, one per line (pl-comp.c)."
function vm_list(
    gd::PL_global_data{T}, io::IO, start::Code{T}, end_::Union{Nothing, Code{T}}
)::Nothing where {T}
    PC = start
    while end_ === nothing || PC.pc < end_.pc           # for(PC=start; !end || PC < end; PC=stepPC(PC))
        op = fetchop(gd, PC)                            # code op = fetchop(PC)
        ci = codeTable(op)
        print(io, rpad(string(PC.pc - start.pc), 3), " ", lowercase(String(ci.name)), "\n")
        if end_ === nothing
            if op == I_EXIT || op == I_EXITFACT || op == I_EXITCATCH || op == I_EXITRESET ||
                op == I_EXITQUERY || op == I_FEXITDET || op == I_FEXITNDET ||
                op == I_FCALLDETVA || op == I_FREDO || op == S_TRUSTME || op == S_LIST
                return nothing
            end
        end
        PC = stepPC(gd, PC)
    end
    return nothing
end

# PORT: pl-comp.c skipArgs
# DIVERGES: returns `(position, in_hvoid)` where upstream updates `*in_hvoid` through a pointer; the database is an argument.
# Upstream's `case D_BREAK: c = decode(replacedBreak(PC)); goto again` is `fetchop`, here and in `argKey` and `arg1Key`.
"""
    skipArgs(gd, PC, skip, in_hvoid) -> (Code, in_hvoid)

Skip `skip` arguments of head code, or of a compound in body code, from `PC` (pl-comp.c). Skipping into the middle of an
`H_VOID_N` returns the `H_VOID_N` with `in_hvoid` the voids still to skip, so the next call can
continue in small steps.
"""
function skipArgs(
    gd::PL_global_data{T}, PC::Code{T}, skip::Int, in_hvoid::Int
)::Tuple{Code{T}, Int} where {T}
    nested = 0
    if in_hvoid != 0
        @assert decode(PC) == H_VOID_N
        if skip > in_hvoid
            skip -= in_hvoid
            in_hvoid = 0
        else
            in_hvoid -= skip
            if in_hvoid == 0
                return (stepPC(gd, PC), in_hvoid)
            end
            return (PC, in_hvoid)
        end
    end
    while true
        c = fetchop(gd, PC)                       # case D_BREAK: replacedBreak(PC)
        nextPC = stepPC(gd, PC)
        if c == H_FUNCTOR || c == H_LIST || c == B_FUNCTOR || c == B_LIST
            nested += 1
        elseif c == H_RFUNCTOR || c == H_RLIST || c == B_RFUNCTOR || c == B_RLIST
            # continue
        elseif c == H_POP || c == B_POP
            nested -= 1
            if nested == 0
                skip -= 1
                if skip == 0
                    return (nextPC, in_hvoid)
                end
            end
            if nested < 0
                return (PC, in_hvoid)
            end
        elseif c == H_ATOM || c == H_SMALLINT || c == H_SMALLINTW || c == H_NIL ||
            c == H_FLOAT || c == H_STRING || c == H_MPZ || c == H_MPQ || c == H_FIRSTVAR ||
            c == H_VAR || c == H_VOID || c == H_LIST_FF ||
            c == B_ATOM || c == B_SMALLINT || c == B_SMALLINTW || c == B_NIL ||
            c == B_FLOAT || c == B_STRING || c == B_MPZ || c == B_MPQ || c == B_ARGVAR ||
            c == B_ARGFIRSTVAR || c == B_FIRSTVAR || c == B_VAR0 || c == B_VAR1 ||
            c == B_VAR2 || c == B_VAR || c == B_VOID ||     # the body's: a dict in a body (resortDictsInCodes)
            c == H_PTRINT || c == B_PTRINT
            if nested == 0
                skip -= 1
                if skip == 0
                    return (nextPC, in_hvoid)
                end
            end
        elseif c == H_VOID_N
            if nested == 0
                skip -= Int(PC.codes[PC.pc + 1])
                # inside the run the H_VOID_N is the target; landing exactly at its end, the
                # next instruction is (upstream defect, fixed in 0728e8c: a single `skip <= 0`
                # returned the H_VOID_N there too, and the argument after the voids read as void)
                if skip < 0
                    in_hvoid = -skip
                    return (PC, in_hvoid)
                elseif skip == 0
                    return (nextPC, in_hvoid)
                end
            end
        elseif c == I_EXITFACT || c == I_EXIT || c == I_ENTER ||    # fix H_VOID, H_VOID, I_ENTER
            c == T_TRIE_GEN2 || c == T_TRIE_GEN3 || c == I_SSU_CHOICE || c == I_SSU_COMMIT
            return (PC, in_hvoid)
        elseif c == I_NOP || c == I_CHP
            # continue
        else
            error("skipArgs: unexpected instruction $(codeTable(c).name)")   # assert(0)
        end
        PC = nextPC
    end
end

# ORIGINAL (L1d step 4): the key of an `H_ATOM` at `PC` — upstream's `code2atom(*PC)`, the atom WORD
# the packed operand carries (`atom_operand_word`); an opaque literal (no word: a value SWI has no
# type for) its value's key.
"The index key of the `H_ATOM` operand at `PC`: its atom word, or an opaque literal's value key."
function _code_atom_key(PC::Code{T})::word where {T}
    op = PC.codes[PC.pc]
    w = atom_operand_word(op)
    return w != 0 ? w : _value_index_key(PC.literals[atom_literal(op)])
end

# ORIGINAL (L1d step 4): the key of an `H_SMALLINT` at `PC` — its operand, the tagged word, where the
# term type keys integers by their word (`_int_word_keys`, as the engine's `int_word_keys`); else the
# value's key of the integer it holds, as the call side gives it.
"The index key of the `H_SMALLINT` operand at `PC`: the tagged word, or the integer's value key."
function _code_smallint_key(PC::Code{T})::word where {T}
    op = PC.codes[PC.pc]
    return _int_word_keys(T) ? op : _value_index_key(mk_gnd(T, valInt(op)))
end

# PORT: pl-comp.c argKey
# DIVERGES: returns the key — 0 where upstream returns false — instead of a flag and an
# out-parameter. Since L1d step 4 the keys are upstream's: `H_ATOM` its atom word (`code2atom`),
# `H_SMALLINT` its tagged word, `H_FUNCTOR` its functor word, `H_NIL` `ATOM_nil`, `H_LIST*`
# `FUNCTOR_dot2`; a float, string, big integer or rational literal its value's key
# (`_value_index_key`, the role `murmur_key`/`bignum_index` play) — so a grounded value without a key is
# not indexable. `$expr/n` (literal 0, Q2, src/pl-ressymbol.jl) is a wildcard.
"""
    argKey(gd, PC, skip) -> word

The index key of the head argument at `PC` after skipping `skip` arguments; 0 when it cannot be
indexed (pl-comp.c). Upstream keeps it consistent with `indexOfWord`.
"""
function argKey(gd::PL_global_data{T}, PC::Code{T}, skip::Int)::word where {T}
    if skip > 0
        PC, _ = skipArgs(gd, PC, skip, 0)
    end
    while true
        c = fetchop(gd, PC)                       # case D_BREAK: replacedBreak(PC-1)
        PC = Code{T}(PC.codes, PC.literals, PC.pc + 1)          # PC++
        if c == H_FUNCTOR || c == H_RFUNCTOR
            op = PC.codes[PC.pc]                                # code2functor(*PC)
            i = functor_literal(op)
            i == 0 && return word(0)                            # `$expr/n`: a wildcard
            return functor_operand_word(op)                     # the functor word (L1d step 4)
        elseif c == H_ATOM
            return _code_atom_key(PC)                           # code2atom(*PC)
        elseif c == H_SMALLINT || c == H_PTRINT              # the operand's variant bit keys apart
            return _code_smallint_key(PC)                       # *key = (word)*PC
        elseif c == H_FLOAT || c == H_MPZ || c == H_MPQ || c == H_STRING
            return _value_index_key(PC.literals[PC.codes[PC.pc]])   # murmur_key/bignum_index
        elseif c == H_NIL
            return ATOM_nil                                     # *key = ATOM_nil
        elseif c == H_LIST_FF || c == H_LIST || c == H_RLIST
            return FUNCTOR_dot2                                 # *key = FUNCTOR_dot2
        elseif c == H_FIRSTVAR || c == H_VAR || c == H_VOID || c == H_VOID_N ||
            c == H_POP || c == I_EXITFACT || c == I_EXIT || c == I_ENTER ||
            c == I_EXITCATCH ||
            c == I_EXITRESET ||                                     # (LB4 b2, pl-comp.c:5520)
            c == T_TRIE_GEN2 || c == T_TRIE_GEN3 ||                 # (TR4: a compiled trie's clause, pl-comp.c:5522-5523)
            c == I_SSU_COMMIT || c == I_SSU_CHOICE                  # (SSU1, pl-comp.c:5526-5527)
            return word(0)
        elseif c == I_NOP || c == I_CHP
            # continue
        else
            error("argKey: unexpected instruction $(codeTable(c).name)")     # assert(0)
        end
    end
end

# PORT: pl-comp.c arg1Key
# DIVERGES: returns `(found, key)` where upstream returns a flag and sets an out-parameter, and keys
# a literal as `argKey` does (`indexOfWord` of the literal, since V1 L2). `$expr/n` (literal 0, Q2) has no
# functor: not found. `H_MPQ` is not found, as `H_MPZ` is (upstream defect, fixed in 97370c0e: the
# switch lacked `H_MPQ`, which fell to `assert(0)`; docs/upstream_reports.md #4).
"""
    arg1Key(gd, PC) -> (found, key)

The key of the head argument at `PC`, precisely, or not found (pl-comp.c): `argKey` for the first
argument only and without imprecise keys, for `listSupervisor`.
"""
function arg1Key(gd::PL_global_data{T}, PC::Code{T})::Tuple{Bool, word} where {T}
    while true
        c = fetchop(gd, PC)                       # case D_BREAK: replacedBreak(PC-1)
        PC = Code{T}(PC.codes, PC.literals, PC.pc + 1)          # *PC++
        if c == H_FUNCTOR || c == H_RFUNCTOR
            op = PC.codes[PC.pc]                                # code2functor(*PC)
            i = functor_literal(op)
            i == 0 && return (false, word(0))                   # `$expr/n`: no functor
            return (true, functor_operand_word(op))             # the functor word (L1d step 4)
        elseif c == H_ATOM
            return (true, _code_atom_key(PC))
        elseif c == H_SMALLINT || c == H_PTRINT             # (L1d step 4: the operand is the word)
            return (true, _code_smallint_key(PC))
        elseif c == H_NIL
            return (true, ATOM_nil)
        elseif c == H_LIST_FF || c == H_LIST || c == H_RLIST
            return (true, FUNCTOR_dot2)
        elseif c == H_FLOAT || c == H_STRING || c == H_MPZ || c == H_MPQ ||
            c == H_FIRSTVAR ||
            c == H_VAR || c == H_VOID || c == H_VOID_N || c == I_EXITFACT || c == I_EXIT ||
            c == I_ENTER || c == I_EXITCATCH || c == I_EXITRESET ||    # (I_EXITRESET: LB4 b2, pl-comp.c:5600)
            c == I_SSU_CHOICE || c == I_SSU_COMMIT                  # (SSU1, pl-comp.c:5604-5605)
            return (false, word(0))
        elseif c == I_NOP || c == I_CHP
            # continue
        else
            error("arg1Key: unexpected instruction $(codeTable(c).name)")    # assert(0)
        end
    end
end

# ── clause/2 (pl-comp.c) ────────────────────────────────────────────────────────────────────────
# ORIGINAL: upstream's `argv` for a clause search from a head (pl-proc.c retract, since 11.1.0 its `head_arguments`; pl-comp.c clause:
# `argTermP(*p, 0)` of the dereferenced head) — the argument CELLS of the head's compound.
"The arguments of the head term reference `head` holds, for `firstClause!`/`nextClause!` on `def`."
function _head_argv(
    ld::PL_local_data{T}, def::Definition{T}, head::term_t
)::argv_cells{PL_local_data{T}} where {T}
    k, w, _ = _deref_loc(ld, -(head + 1))
    if k == DU_WORD && _is_gcompound(w)
        return argv_cells(ld, valPtr(w))
    end
    def.arity == 0 ||
        error("clause search: the head of $(def.arity) arguments is no compound")
    return argv_cells(ld, 0)                                    # an atom: no argument is read
end
# PORT: pl-comp.c clause as pl_clause
# DIVERGES: clause/2 with an unbound clause reference only (no clause/3-4 by reference, no module
# context or protected predicates), answering for the body `true` — so only facts, as a rule's body is
# not `true` (rule bodies are V9's `decompile`); the predicate is given. Each
# answer is a call of `sink(clause)::Bool` (false to cut) with the head's bindings in place in
# `ld`: a sink keeps what it needs with `export_cells`, because the bindings are undone when it
# returns — where SWI's backtracking would undo them.
"""
    pl_clause!(gd, ld, def, head, sink)

`clause/2` on predicate `def` with head `head` (pl-comp.c): in the generation it starts in, unify
`head` with each clause in turn (`decompileHead!`) and call `sink(clause)` while the bindings hold;
undo them after each.
"""
function pl_clause!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t, sink::S
)::Nothing where {T, S}
    dref = pushPredicateAccessObj!(ld, gd, def)
    dref.predicate === nothing && return nothing            # return false, with the error pending
    popped = false
    try
        gen = dref.generation                           # setGenerationFrameVal()
        chp = ClauseChoice{T}(nothing, word(0))
        cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
        while cref !== nothing
            clause = cref.clause::Clause{T}
            m = Mark(ld)
            try
                # a rule's body is not `true`: only a fact answers clause(Head, true)
                if (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
                    if chp.cref === nothing             # the last one: out
                        popPredicateAccess!(ld, def)
                        popped = true
                        sink(clause)
                        return nothing
                    end
                    sink(clause) || return nothing      # FRG_CUTTED
                end
                # an occurs-check error from the head's unification does NOT stop the scan: upstream
                # raises it in `unify_head`, after `decompile`, and checks `exception_term` only when
                # `decompile` fails. swipl 10.1.16 answers from the next clause, the error pending
                # (S10, probed 2026-10-06)
            finally
                Undo!(ld, m)                            # backtracking undoes the answer
            end
            cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)    # FRG_REDO
        end
    finally
        popped || popPredicateAccess!(ld, def)
    end
    return nothing
end

# PORT: pl-comp.c clause as pl_clause
# DIVERGES: as the method above, with the body: clause/2 with an unbound clause reference, every
# clause decompiled whole (`decompile!`, since V9d) — a fact's body is `true`.
"""
    pl_clause!(gd, ld, def, head, body, sink)

`clause/2` on predicate `def` (pl-comp.c): in the generation it starts in, unify `head` and `body`
with each clause in turn (`decompile!`) and call `sink(clause)` while the bindings hold; undo them
after each.
"""
function pl_clause!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t,
    body::term_t, sink::S
)::Nothing where {T, S}
    dref = pushPredicateAccessObj!(ld, gd, def)
    dref.predicate === nothing && return nothing            # return false, with the error pending
    popped = false
    try
        gen = dref.generation                           # setGenerationFrameVal()
        chp = ClauseChoice{T}(nothing, word(0))
        cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
        while cref !== nothing
            clause = cref.clause::Clause{T}
            m = Mark(ld)
            try
                if decompile!(ld, clause, head, body)
                    if chp.cref === nothing             # the last one: out
                        popPredicateAccess!(ld, def)
                        popped = true
                        sink(clause)
                        return nothing
                    end
                    sink(clause) || return nothing      # FRG_CUTTED
                end
                # an occurs-check error from the head's unification does NOT stop the scan: upstream
                # raises it in `unify_head`, after `decompile`, and checks `exception_term` only when
                # `decompile` fails. swipl 10.1.16 answers from the next clause, the error pending
                # (S10, probed 2026-10-06)
            finally
                Undo!(ld, m)                            # backtracking undoes the answer
            end
            cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)    # FRG_REDO
        end
    finally
        popped || popPredicateAccess!(ld, def)
    end
    return nothing
end

# ── COMP3: the table set-up, the VMI lister, the merge-table builders and small readers (pl-comp.c) ──
# `I_HIGHEST` ends upstream's `vmi` enum (generated pl-vmi.h): the first number past the declared
# instructions, the sentinel `code` of a merge table's entries and the count `checkCodeTable` checks.
"The first opcode past the declared instructions (the end of upstream's generated `vmi` enum)."
const I_HIGHEST = Int(T_CHECKWAKEUP) + 1

# PORT: pl-comp.c free_compiler_warnings as free_compiler_warnings!
# DIVERGES: the warnings are a Julia vector; freeing the chain is dropping the reference.
"Release the compiler warnings collected in `ci` (pl-comp.c `free_compiler_warnings`)."
function free_compiler_warnings!(ci::compileInfo)::Nothing
    ci.warnings = nothing
    return nothing
end

# PORT: pl-comp.c clearVarTable as clearVarTable!
# DIVERGES: the table is a `BitVector` whose length is `vartablesize` (upstream's `used_var->isize = n`
# is the length already); every entry is cleared.
"Clear the used-variable table of `ci` (pl-comp.c `clearVarTable`): every variable is first again."
function clearVarTable!(ci::compileInfo)::Nothing
    fill!(ci.used_var, false)
    return nothing
end

# ── COMP1: freeVarDefs and make_atom_reachable (pl-comp.c) ──
# PORT: pl-comp.c freeVarDefs
# DIVERGES: upstream takes the thread's local data and frees `ld->comp.vardefs`, the per-thread array of
# records `getVarDef` and `resetVarDefs` fill, then sets its size `nvardefs` and `filledVars` to 0 (pl-setup.c:1774
# calls it when a thread's local data is freed). The kernel keeps the records in the compileInfo's own `vardefs`
# table (see `VarDef`), so this takes the compileInfo and empties its table; there is no `nvardefs` and no
# `filledVars` (the analysis leaves no mark in a term, see `resetVars`). Julia's collector owns the records, so no
# `freeHeap` of each. Nothing calls it: a compileInfo is dropped when its clause is made.
"Release the variable records of `ci` (pl-comp.c `freeVarDefs`): its table is empty afterwards."
function freeVarDefs(ci::compileInfo)::Nothing
    if !isempty(ci.vardefs)                                     # if ( ld->comp.vardefs )
        empty!(ci.vardefs)                                      # vardefs = NULL, nvardefs = 0, free each, free(vardefs)
    end
    return nothing
end

# PORT: pl-comp.c mkatom_reach_t
# DIVERGES: `here` and `max` are positions in the local stack's cells (`ld.slots`, as `lTop` and `lMax` are),
# not pointers.
"Where `make_atom_reachable` pushes the next atom's cell, and the end of the local stack (pl-comp.c `mkatom_reach_t`)."
mutable struct mkatom_reach_t
    here::Int       # Word here: the cell the next atom goes to
    max::Int        # Word max: the end of the local stack (lMax)
end

# PORT: pl-comp.c make_atom_reachable
# DIVERGES: upstream compiles it only `#if SIZEOF_CODE < SIZEOF_WORD`, where the atom collector cannot find the
# atoms in a clause compiled on the local stack, so `make_atoms_reachable` pushes them below the clause. The
# kernel's `code` is as wide as `word`, but a goal clause's code is not on the local stack, so it is needed too: the
# callback of `forAtomsInCodes` (here `a -> make_atom_reachable(ld, a, ctx)`). `atom2word(a)` is `a`;
# `ld` is the local data whose stack and atom table the cells and the test read (upstream: `LD`, `GD`);
# `isBuiltInAtom(a)` (pl-atom.h: `indexAtom(a) < GD->atoms.builtin`) is written out, as `global_atom` does.
"""
Push the atom word `a` on the local stack at `ctx.here`, unless it is a built-in atom (pl-comp.c
`make_atom_reachable`): `true` if it was pushed or needs no push, `false` if the stack is full.
"""
function make_atom_reachable(
    ld::PL_local_data{T}, a::word, ctx::mkatom_reach_t
)::Bool where {T}
    if indexAtom(a) >= ld.atoms.builtin                         # !isBuiltInAtom(a)
        if ctx.here < ctx.max
            ld.slots[ctx.here + 1] = a                          # *r->here++ = atom2word(a)
            ctx.here += 1
            return true
        end
        return false
    end
    return true
end

# PORT: pl-comp.c make_atoms_reachable
# DIVERGES: like `make_atom_reachable` upstream compiles it only `#if SIZEOF_CODE < SIZEOF_WORD`, for a clause
# compiled on the local stack (its one caller, pl-comp.c:2253, is inside `compileClause`'s local-stack arm). Here the
# caller is that arm's port, `_compileGoalClause!`: its code is a heap vector, and the atoms go to the positions the code
# has upstream, not above them, so `lTop` lands where upstream's does. Upstream's
# `(base, size, code)` (`DECL_LD` first) is `(ld, base, PC, size)`, the order of `forAtomsInCodes`; `base` and the
# result are positions in the local stack's cells (`ld.slots`, as `mkatom_reach_t`'s `here` and `max` are), and the
# NULL of "a pushed atom did not fit" is `nothing`. `lMax` is `ld.lMax`; the walk's database is `ld.GD`, which
# upstream names as the global `GD`. The callback is `forAtomsInCodes`'s third parameter, a closure over `ld` and
# the context where upstream passes `(make_atom_reachable, &ctx)`.
# SYNC: 10.1.21: the functors of the code are pushed too. Upstream needs no such line: its code is on the local stack, where
# `markAtomsOnLocalStack` meets the functor words of a clause compiled there.
"""
    make_atoms_reachable(ld, base, PC, size) -> Union{Int, Nothing}

Push every atom the `size` code words from `PC` name, but the built-in ones, and every functor on the local stack from the cell after
`base` (pl-comp.c `make_atoms_reachable`): the position after the last cell written, `base` itself when the code
names no atom to push, `nothing` when the stack is full.
"""
function make_atoms_reachable(
    ld::PL_local_data{T}, base::Int, PC::Code{T}, size::Int
)::Union{Int, Nothing} where {T}
    ctx = mkatom_reach_t(base, ld.lMax)                         # mkatom_reach_t ctx = {.here = base, .max = (Word)lMax}

    gd = ld.GD::PL_global_data{T}
    func = a -> make_atom_reachable(ld, a, ctx)

    full = Ref(false)
    ffunc = f -> begin                                          # the functors too (see below)
        ctx.here < ctx.max || (full[]=true; return nothing)
        ld.slots[ctx.here + 1] = f
        ctx.here += 1
        return nothing
    end

    if for_atoms_in_codes(func, gd, PC, size, ffunc, ld) && !full[]
        return ctx.here                                       # return ctx.here
    end

    return nothing                                              # return NULL
end

# PORT: pl-comp.c checkCodeTable
# DIVERGES: a `code_info` has no `code` field (the table is indexed by opcode + 1), so each entry's
# `name` must be the constant whose value is its place; the count is `I_HIGHEST`; the
# table is checked before there is a database, so `sysError` raises.
"Check the instruction table against the opcode constants (pl-comp.c `checkCodeTable`)."
function checkCodeTable()::Nothing
    n = 0
    for info in _CODE_TABLE
        if getglobal(@__MODULE__, info.name)::code != code(n)
            sysError("Wrong entry in codeTable: $n")
        end
        n += 1
    end
    n != I_HIGHEST && sysError("Mismatch in checkCodeTable()")
    return nothing
end

# PORT: pl-comp.c initWamTable
# DIVERGES: the `VMCODE_IS_ADDRESS == 0` variant of upstream's (instructions are not threaded): the
# table check, the supervisors (returned: one set per database) and the merge table, which here is
# `initVMIMerge`'s constant function, so nothing is built.
"Set up the instruction tables (pl-comp.c `initWamTable`): check the table, make the supervisors."
function initWamTable()::PL_code_data
    checkCodeTable()
    cd = initSupervisors()
    return cd
end

# PORT: pl-comp.c cleanupWamTable
# DIVERGES: `cleanupMerge` has no table of its own to free (`initVMIMerge` is a constant function).
"Release the instruction tables (pl-comp.c `cleanupWamTable`)."
cleanupWamTable()::Nothing = nothing

# PORT: pl-comp.c separate_vmi
# DIVERGES: upstream's is a no-op placed in the threaded variant only (`VMCODE_IS_ADDRESS`), so that
# two instructions of one body do not merge into one label; instructions here are plain words.
"The `SEPARATE_VMI` hook (pl-comp.c `separate_vmi`): does nothing."
separate_vmi(nop::Int)::Nothing = nothing

# A merge table as upstream's `merge_def[I_HIGHEST]` builds it: slot `c1 + 1` holds the entries of
# instruction `c1`, ended by an entry whose `code` is `I_HIGHEST`, or `nothing`.
"One merge table (pl-comp.c `merge_def`): per instruction its entries, ended by an `I_HIGHEST` entry."
const MergeTable = Vector{Union{Nothing, Vector{vmi_merge}}}

"An empty merge table (pl-comp.c `merge_def`, all NULL)."
new_merge_table()::MergeTable = MergeTable(nothing, I_HIGHEST)

# the entry that ends a merge list: `m.code = I_HIGHEST`
_merge_end()::vmi_merge = vmi_merge(code(I_HIGHEST), 0, code(0), 0, code(0))

# PORT: pl-comp.c mergeCount
# DIVERGES: the list is a `Vector{vmi_merge}` ended by the `I_HIGHEST` entry, counted the same way.
"The number of entries of merge list `m`, up to the `I_HIGHEST` entry (pl-comp.c `mergeCount`)."
function mergeCount(m::Vector{vmi_merge})::Int
    count = 0
    while m[count + 1].code != I_HIGHEST
        count += 1
    end
    return count
end

# PORT: pl-comp.c addMerge as addMerge!
# DIVERGES: the table is an argument (upstream's `merge_def` is a file-level array); `realloc` is
# overwriting the end entry and pushing a new one.
"Add merge entry `m` for instruction `c` to `merge_def`, keeping the `I_HIGHEST` end (pl-comp.c `addMerge`)."
function addMerge!(merge_def::MergeTable, c::code, m::vmi_merge)::Nothing
    cur = merge_def[Int(c) + 1]
    if cur !== nothing
        n = mergeCount(cur)
        cur[n + 1] = m
        push!(cur, _merge_end())
    else
        merge_def[Int(c) + 1] = vmi_merge[m, _merge_end()]
    end
    return nothing
end

# PORT: pl-comp.c mergeSeq as mergeSeq!
# DIVERGES: the table is an argument, and the kernel's `vmi_merge` holds ONE operand (`merge_av`), so
# `ac` is 0 or 1 and the operand `av` (upstream's variable arguments) is given when `ac` is 1.
"`c1` followed by `c2` is replaced by `op` with `ac` operand `av` (pl-comp.c `mergeSeq`)."
function mergeSeq!(
    merge_def::MergeTable, c1::code, c2::code, op::code, ac::Int, av::code=code(0)
)::Nothing
    ac in (0, 1) || throw(ArgumentError("mergeSeq!: ac $ac, a vmi_merge holds one operand"))
    m = vmi_merge(c2, VMI_REPLACE, op, ac, ac == 1 ? av : code(0))
    addMerge!(merge_def, c1, m)
    return nothing
end

# PORT: pl-comp.c mergeStep as mergeStep!
# DIVERGES: the table is an argument.
"`c1` followed by `c2` steps the argument of `c1` (pl-comp.c `mergeStep`)."
function mergeStep!(merge_def::MergeTable, c1::code, c2::code)::Nothing
    m = vmi_merge(c2, VMI_STEP_ARGUMENT, code(0), 0, code(0))
    addMerge!(merge_def, c1, m)
    return nothing
end

# PORT: pl-comp.c cleanupMerge as cleanupMerge!
# DIVERGES: the table is an argument; dropping the lists is `nothing` in every slot.
"Empty every slot of `merge_def` (pl-comp.c `cleanupMerge`)."
function cleanupMerge!(merge_def::MergeTable)::Nothing
    for i in 1:I_HIGHEST
        merge_def[i] = nothing
    end
    return nothing
end

# PORT: pl-comp.c wouldBindToDefinition
# DIVERGES: the database `gd` is an argument; a module's first super is the first entry of `m.supers` (an index); the
# functor is the definition's name key and arity.
"""
Whether a call to `from` from its module would end in definition `to`, looking through the super
modules while `from` is undefined (pl-comp.c `wouldBindToDefinition`).
"""
function wouldBindToDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, from::Definition{T}, to::Definition{T}
)::Bool where {T}
    m = gd.modules[from.module_]
    def::Union{Nothing, Definition{T}} = from
    while true
        if def !== nothing
            def === to && return true                           # found it
            if _impl_any_defined(def) || (def.flags & PROC_DEFINED) != 0 ||
                getUnknownModule(gd, gd.modules[def.module_]) == UNKNOWN_FAIL
                return false                                    # defined and not the same
            end
        end
        supers = @atomic :acquire m.supers
        isempty(supers) && break
        m = gd.modules[supers[1]]                               # TBD (upstream): multiple supers
        proc = isCurrentProcedure(from.functor_name, from.arity, m)
        def = proc === nothing ? nothing : getProcDefinition(gd, ld, proc)
    end
    return false
end

# PORT: pl-comp.c PL_unify_predicate
# DIVERGES: the database and the local data are arguments, the predicate is its `Procedure`.
"Unify `head` with the reference of predicate `pred` as seen from `user` (pl-comp.c `PL_unify_predicate`)."
function PL_unify_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, head::term_t, pred::Procedure{T}, how::Int
)::Bool where {T}
    return unify_definition(gd, ld, MODULE_user(gd), head, pred.definition, 0, how)
end

# PORT: pl-comp.c PL_assert
# DIVERGES: the database and the local data are arguments, the module is its id (0: `user`, or the source module).
"""
Assert the clause in `term` into `module_`: `PL_ASSERTA` in `flags` puts it at the start, else at the end;
only `PL_CREATE_THREAD_LOCAL` and `PL_CREATE_INCREMENTAL` pass on to `assert_term!` (pl-comp.c `PL_assert`).
"""
function PL_assert(
    gd::PL_global_data{T}, ld::PL_local_data{T}, term::term_t, module_::Int, flags::Integer
)::Bool where {T}
    f = Int(flags)                                              # the flag constants are UInt16
    where_ = (f & PL_ASSERTA) != 0 ? CL_START : CL_END
    f &= (PL_CREATE_THREAD_LOCAL | PL_CREATE_INCREMENTAL)
    return assert_term!(gd, ld, term, module_, where_, nothing, nothing, f, 0) !== nothing
end

# PORT: pl-comp.c output_indirect as output_indirect!
# DIVERGES: an indirect (a big integer, a rational or a string) is ONE literal of the clause's
# table here: the instruction takes the literal's index as its single operand, where upstream
# copies the data words after the instruction (`Output_an`).
"Emit instruction `op` with the indirect `t` as its literal operand (pl-comp.c `output_indirect`)."
function output_indirect!(ci::compileInfo{T}, op::code, t::T)::Bool where {T}
    Output_1!(ci, op, addLiteral!(ci, t))
    return true
end

# ── not_breakable (pl-comp.c, the debugger's refusal; its table is still to come) ──────
# PORT: pl-comp.c not_breakable
# (pl-comp.c:8621 at the pin 18168e62)
# DIVERGES: the database `gd` is an argument and the offset is an `Integer`; the culprit `break(ClauseRef, Offset)` is built
# by `PL_unify_functor` and two argument unifications (upstream: `PL_unify_term` with `PL_FUNCTOR`, `PL_TERM`, `PL_INT`). The
# caller of upstream's is `setBreak` (below).
"Raise `permission_error(Op, break, break(Clause, Offset))`; always false (pl-comp.c `not_breakable`)."
function not_breakable(
    gd::PL_global_data{T}, ld::PL_local_data{T}, op::T, clause::Clause{T}, offset::Integer
)::Bool where {T}
    av = PL_new_term_refs(ld, 2)
    tmp = PL_new_term_ref(ld)
    PL_put_clref(gd, ld, av + 1, clause)                        # PL_put_clref(av+1, clause)
    if PL_unify_functor(ld, av, mk_sym(T, :break), 2) &&        # PL_FUNCTOR, FUNCTOR_break2
        _PL_get_arg(ld, 1, av, tmp) && PL_unify(ld, tmp, av + 1) &&      # PL_TERM, av+1
        _PL_get_arg(ld, 2, av, tmp) && PL_unify_integer(ld, tmp, Int(offset))   # PL_INT, offset
        return PL_error(ld, "", 0, "", ERR_PERMISSION, op, mk_sym(T, :break), av)
    end
    return false
end
