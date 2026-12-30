# UPSTREAM: swipl-devel src/pl-proc.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-proc.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-util.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-index.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-tabling.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-proc.c: ported (b94d7de5 commit 3, 38281d6b commit 2, ea1b569b backport).
# pl-util.c here (the third UPSTREAM header, since OPEN-ROWS-1b; its PORT markers since CLAPROC2): `predicateName` (pl-util.c:137) as `_autoload_predicate_name`, `isUserSystemPredicate` (pl-util.c:295), `clauseNo` (pl-util.c:262), `functorName` (pl-util.c:162), `keyName` (pl-util.c:181) `generationName` (pl-util.c:235), `procedureName` (pl-util.c:54), `sourceFileName` (pl-util.c:226) and `setInteger` (pl-util.c:314); the other functions of pl-util.c are not in this file.
# PREDICATES AND THEIR CLAUSE LISTS — SWI-Prolog's pl-proc.c, as far as the clause database goes:
# allocating a predicate (`lookupProcedure`); the checks `assert_term` (src/pl-comp.jl) makes
# before it compiles a clause (`get_head_functor`, `checkModifySystemProc`, since V9c); adding a
# clause (`assertDefinition!`, which stamps it with a new generation of the database); retracting one (`retract_clause!`, which only sets
# its erased generation — the LOGICAL UPDATE VIEW: an enumeration started earlier still sees it);
# clause garbage collection, which unlinks erased clauses once no generation in use can see them
# (`pl_garbage_collect_clauses!`, `cleanDefinition!`, the dirty-definition records `ddi_*`); and
# the predicates `retract/1` and `retractall/1`.
#
# The database is a `PL_global_data` (`gd`, upstream's GD) and a `PL_local_data` (`ld`, LD),
# passed explicitly (src/pl-global.jl).
#
# Where `retract/1` and `retractall/1`
# unify a clause with their argument (`decompile`, `decompileHead`), the caller passes that test
# as a function; their control flow — the enumeration, the generations, the retracting — is
# upstream's. Answers go to a SINK, the kernel's model of nondeterminism: called per answer, it
# returns false to cut. Since NF2, `retract/1` is registered as upstream's NON-DETERMINISTIC foreign
# predicate (`pl_retract1_va`, its state in a pool, docs/architecture.md "Non-deterministic built-ins");
# the sink `pl_retract!` stays for its Julia callers until they are re-pointed (audit D-0136 Q3).
#
# Reload, transactions, update events, the statistics of the clauses and clause GC are ported below; the memory itself is Julia's.

# PORT: pl-proc.c resetProcedure as _userpred
# DIVERGES: only `bool userpred = stringAtom(def->functor->name)[0] != '$'`: the name is a symbol; an empty name text is a user predicate (C reads its terminating NUL); a non-text blob name (`Ref/1`) is a user predicate (C reads the first byte of the blob's data, a blob has no text here).
"Whether a predicate named `name` is a user predicate: its name text does not start with `\$` (pl-proc.c resetProcedure, pl-ext.c registerBuiltins)."
function _userpred(name::T)::Bool where {T}
    return is_blob(name) || sym_first_byte(name) != UInt8('$')
end

# PORT: pl-proc.c newDefinition
# (swipl-devel af9e2e7e, src/pl-proc.c:111-143)
# DIVERGES: the functor is given by its parts, the name symbol `name` and the arity: its word is looked up here (`_definition_functor`), so
# `permanentFunctor` and `acquireFunctor` are part of the lookup; the module `m` is the module itself; `allocHeapOrHalt` and the `memset` are a new `Definition` with flags 0, no clauses, no events or tabling; the
# `__SANITIZE_ADDRESS__` name copy is left out (a `Definition` has no field for it). The supervisor is `S_VIRGIN` (`cd.virgin`): upstream's `resetProcedure`
# gives it after the call, a `Definition` has no field without a value. `impl.any.args` is the per-argument information
# (`clauses.args`), allocated zeroed when the arity is above 0.
"""
    newDefinition(name, arity, m, permanent) -> Definition{T}

A new definition of `name/arity` in `m`, used by one procedure (pl-proc.c). If `permanent` is false, the definition is for a volatile
procedure and holds a counted reference to its functor. See procedure GC.
"""
function newDefinition(
    name::T, arity::Int, m::module_t{T}, permanent::Bool
)::Definition{T} where {T}
    clauses = ClauseList{T}()
    if arity > 0
        @atomic :release clauses.args = [arg_info() for _ in 1:arity]    # impl.any.args, zeroed
    else
        @atomic :release clauses.args = nothing
    end
    cd = m.code_data
    @atomic m.definitions += 1                          # see module GC and unallocDefinition!() (SYNC: 11.1.0 77c3148da)
    @atomic m.code_gc.statistics_predicates += 1        # ATOMIC_INC(&GD->statistics.predicates): every caller does
    def = Definition{T}(
        sym_key(name), arity, clauses, UInt64(0), name, cd.virgin,
        ClauseRef{T}[], cd, 0, m.index, 1               # def->shared = 1
    )
    def.functor = _definition_functor(m, name, arity, permanent)    # def->functor = fd
    def.functor_ref = !permanent && def.functor != 0    # released by unallocDefinition!()
    return def
end

# ORIGINAL (S13HOLD3): the functor `fd` that upstream's callers of `newDefinition` hand in, and the reference `newDefinition` takes on it.
# The lookup of the name takes a reference on its atom, which goes back once the functor has its own.
"The word of the functor `name/arity`, made permanent, or else with one more reference for a new definition; 0 when `m` has no database."
function _definition_functor(
    m::module_t{T}, name::T, arity::Int, permanent::Bool
)::word where {T}
    fa = m.code_gc.functor_atoms::Union{Nothing, functor_atoms{T}}
    fa === nothing && return word(0)
    me = GLOBAL_LD()                                    # GET_LD
    ld = me isa PL_local_data{T} && me.functors === fa.functors ? me : nothing
    a = _atom_word!(fa.atoms, fa.symbols, name, ld)
    f = if permanent
        lookupFunctorDef(fa.functors, a, arity, ld)     # permanentFunctor(fd->functor): see pl-funct.jl
    else
        lookupFunctorRef(fa.functors, a, arity, ld)     # acquireFunctor(fd->functor)
    end
    has_blob_handle(name) || PL_unregister_atom(fa.atoms, a, ld)
    return f
end

# ORIGINAL (S13HOLD3): `permanentFunctor(f)` of the functions that pin a procedure: they have the module, not the functor table.
"Make the functor of `def`, a definition a procedure of `m` has, permanent."
function _permanent_definition_functor(
    m::module_t{T}, def::Definition{T}
)::Nothing where {T}
    fa = m.code_gc.functor_atoms::Union{Nothing, functor_atoms{T}}
    fa === nothing || def.functor == 0 || permanentFunctor(fa.functors, def.functor)
    return nothing
end

# PORT: pl-proc.c SIZEOF_PROC
# DIVERGES: upstream's numbers on a 64-bit build (`struct procedure` 24, `struct definition` 152), not this kernel's struct sizes: the
# accounting reads as SWI-Prolog's.
"Bytes a new procedure and its definition take of a module's program space (pl-proc.c)."
const SIZEOF_PROC = 176                             # (SYNC: 11.1.0 ff01f74d8; 152 before)
# ORIGINAL (S13PSP): upstream writes `sizeof(*def)`, the size of `struct definition` on a 64-bit build.
"Bytes a definition takes of a module's program space (`sizeof(*def)`, pl-proc.c)."
const SIZEOF_DEFINITION = 152

# ── PROCEDURE GC ────────────────────────────────────────────────────────────────────────────────
# SYNC: 11.1.0 ff01f74d8
#=
Procedure garbage collection (pl-proc.c, af9e2e7e)

Calling an undefined predicate through call/N creates a stub procedure in the context module, and abolish/1 leaves an empty procedure.
Without GC, programs that create predicates from data leak procedures, definitions and functors.  This is modelled after atom and functor GC
(see src/pl-funct.jl):

  - Kernel code may keep a procedure it found, as it always could.  Lookups that do not count the reference, such as isCurrentProcedure
    and lookupProcedure, therefore pin the procedure (PROC_PINNED): it is never collected.  Procedures created by lookupProcedure are
    pinned from the start.
  - Code that only needs a procedure for a while uses a counted reference (proc.references): isCurrentProcedureRef, lookupProcedureRef,
    lookupProcedureToDefineRef, get_procedure with GP_REF and the compiler (lookupBodyProcedureRef), and calls releaseProcedureRef when
    done.  Registered clauses hold a reference for each procedure they call.  Code that enumerates a module's procedure table uses
    acquireTableProcedure.  A missed path pins the procedure, i.e., it only stops collection.
  - The meta-call (resolveVolatileProcedure) protects an unpinned procedure by the engine's hazard ld.volatile_procedure until it has
    pushed a frame for it.  The hazard remains until the engine resolves the next procedure.
  - '$destroy_module'/1 drops the pins of the procedures of a temporary module before abolishing them (unpinProcedure). So, a pin only
    protects a procedure that is found in a permanent module (see isPermanentModule). Lookups that do not pin protect a pinned procedure of
    any other module as if it is not pinned (SYNC 11.0.4: 1c713d277).
  - Unpinned procedures that are undefined are volatile (PROC_VOLATILE): new stubs and unpinned procedures that are abolished
    (abolishedProcedure).  Lookups act as if volatile procedures do not exist.  Defining one makes it non-volatile; this is serialized
    with abolish using LOCKDEF().  Volatile procedures are kept in `procedures_candidates` (PROC_CANDIDATE).
  - collectVolatileProcedures runs as part of the clause GC pass, under `clauses_cgc_active` and `procedures_mutex`.  It sets PROC_DESTROY
    on unreferenced volatile candidates with a pristine definition, then, for each engine, clears PROC_DESTROY for the hazard and for
    definitions referenced from frames or by pushPredicateAccess().  It unlinks and frees the remaining ones.
  - Clauses asserted into an unpinned procedure keep their definition alive (CL_DEF_REF, see releaseDefinition!), as clause references may
    keep an erased clause alive after clause GC removed it.

The hazard or reference is set before checking PROC_DESTROY, while the collector sets PROC_DESTROY before checking the hazards and
references.  The hazard of an engine is scanned before its stack.  If the hazard was replaced before the scan, the frame for the old
procedure was pushed before that and is thus found by the stack scan.  A lookup that sees PROC_DESTROY waits for the collector by locking
the mutex and retries.

DIVERGES: a collected procedure is not reused (see `code_gc_sync`); it keeps its definition, where upstream stores NULL.
=#

# PORT: pl-proc.c PROC_GC_MIN_CREATED
"Volatile procedures created before the collector is asked for (pl-proc.c, see `considerProcedureGC`)."
const PROC_GC_MIN_CREATED = 1000

# PORT: pl-proc.h isVolatileProcedure
# Such procedures are undefined. Code that enumerates the table must skip them and must use acquireTableProcedure to access other unpinned
# procedures. See procedure GC.
"Whether `proc`, found by enumerating a module's procedure table, is a volatile procedure that may be collected (pl-proc.h)."
isVolatileProcedure(proc::procedure)::Bool =
    (@atomic proc.flags) & (PROC_VOLATILE | PROC_DESTROY) != 0

# PORT: pl-proc.c waitProcedureGC
"Wait for a running procedure collection (pl-proc.c)."
function waitProcedureGC(sync::code_gc_sync)::Nothing
    lock(sync.procedures_mutex)
    unlock(sync.procedures_mutex)
    return nothing
end

# PORT: pl-proc.c pinProcedure
# DIVERGES: `permanentFunctor` comes after the test: the functor is the one of the definition (`f` is its parts), which a collected
# procedure no longer holds.
"""
    pinProcedure(m, f, proc, create) -> procedure or nothing

Pin `proc`, found as `f` in `m`, such that it is never collected (pl-proc.c). If `proc` is volatile and `create` is false, the answer is
`nothing`: the procedure is undefined, so the caller should act as if it does not exist. Returns the (possibly re-looked-up) procedure.
"""
function pinProcedure(
    m::module_t{T}, f::Tuple{UInt64, Int}, proc::Procedure{T}, create::Bool
)::Union{Nothing, Procedure{T}} where {T}
    while true
        flags = @atomic proc.flags

        if flags & PROC_PINNED != 0
            return proc
        elseif flags & PROC_DESTROY != 0
            waitProcedureGC(m.code_gc)
        elseif flags & PROC_VOLATILE != 0 && !create
            return nothing
        elseif (@atomicreplace proc.flags flags => (flags & ~PROC_VOLATILE) | PROC_PINNED).success
            if get(m.procedures, f, nothing) === proc
                _permanent_definition_functor(m, proc.definition)   # permanentFunctor(f)
                return proc
            end
            # stale; we pinned a collected one
        else
            continue
        end

        p = get(m.procedures, f, nothing)
        p === nothing && return nothing
        proc = p
    end
end

# PORT: pl-proc.c lookupProcTable
"The procedure `f` of `m`, pinned, also if it is volatile, or `nothing` (pl-proc.c)."
function lookupProcTable(
    m::module_t{T}, f::Tuple{UInt64, Int}
)::Union{Nothing, Procedure{T}} where {T}
    proc = get(m.procedures, f, nothing)

    if proc !== nothing && (@atomic proc.flags) & PROC_PINNED == 0
        proc = pinProcedure(m, f, proc, true)
    end

    return proc
end

# PORT: pl-proc.c pushProcedureCandidates
"Push the list from `head` to `tail` onto the candidates (pl-proc.c)."
function pushProcedureCandidates(
    gc::code_gc_lists{T}, head::proc_candidate{T}, tail::proc_candidate{T}
)::Nothing where {T}
    while true
        o = @atomic gc.procedures_candidates
        tail.next = o
        (@atomicreplace gc.procedures_candidates o => head).success && return nothing
    end
end

# PORT: pl-proc.c takeProcedureCandidates
"Take the list of candidates (pl-proc.c)."
takeProcedureCandidates(gc::code_gc_lists{T}) where {T} =
    (@atomicswap gc.procedures_candidates = nothing)::Union{Nothing, proc_candidate{T}}

# PORT: pl-proc.c procedureGCEnabled
# If it is disabled, procedures are created pinned and abolishing a procedure does not make it volatile, i.e., procedures are never collected.
"Whether procedure GC is enabled: the flag `gc_code` is `procedure` or `module` and no profile data disables it (pl-proc.c)."
procedureGCEnabled(sync::code_gc_sync)::Bool =
    gcCodeLevel(sync) >= GC_CODE_PROCEDURE && (@atomic sync.procedures_disabled) == 0

# PORT: pl-proc.c considerProcedureGC
"A volatile procedure was made: ask for the collector when there are many (pl-proc.c)."
function considerProcedureGC(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    sync = gd.modules.gc_sync
    created = @atomic sync.procedures_created += 1

    if created >= PROC_GC_MIN_CREATED &&
        created >= (@atomic sync.statistics_predicates) ÷ 4 &&
        procedureGCEnabled(sync) &&
        !isSignalledGCThread(ld, SIG_CLAUSE_GC)
        signalGCThread(ld, SIG_CLAUSE_GC)
    end
    return nothing
end

# PORT: pl-proc.c moduleProcedureNoPin
# SYNC 11.0.4: 1c713d277
"The visible procedure `name/arity` defined in `m` itself, or `nothing`; see `visibleProcedureNoPin` (pl-proc.c)."
function moduleProcedureNoPin(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    f = (sym_key(name), arity)
    p = get(m.procedures, f, nothing)
    if p !== nothing
        flags = @atomic p.flags

        if flags & (PROC_VOLATILE | PROC_DESTROY) == 0 &&
            !(flags & PROC_PINNED != 0 && isPermanentModule(m))
            @atomic ld.volatile_procedure = p
            flags = @atomic p.flags
            if get(m.procedures, f, nothing) !== p
                flags |= PROC_DESTROY
            end
        end
        flags & (PROC_VOLATILE | PROC_DESTROY) == 0 &&
            isDefinedOrAutoloadProcedure(gd, p) &&
            return p
    end

    return nothing
end

# PORT: pl-proc.c visibleProcedureNoPin
"""
`visibleProcedure` for the meta-call (pl-proc.c). A procedure that is not pinned or whose pin may be dropped (see `protectProcedure`) is
protected by the engine's hazard, which remains until the engine resolves the next procedure, after it pushed a frame for this one. If it
was abolished concurrently we act as if it is not visible.
"""
function visibleProcedureNoPin(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    while true
        p = moduleProcedureNoPin(gd, ld, name, arity, m)
        p === nothing || return p
        supers = @atomic :acquire m.supers
        isempty(supers) && return nothing
        for i in 1:(length(supers) - 1)
            q = visibleProcedureNoPin(gd, ld, name, arity, gd.modules[supers[i]])
            q === nothing || return q
        end
        m = gd.modules[supers[end]]                 # goto next
    end
end

# PORT: pl-proc.c VP_HAZARD
"`protectProcedure`: publish the procedure in the engine's hazard (pl-proc.c)."
const VP_HAZARD = 0
# PORT: pl-proc.c VP_REF
"`protectProcedure`: add a reference (pl-proc.c)."
const VP_REF = 1

# PORT: pl-proc.c protectProcedure
# SYNC 11.0.4: 1c713d277: a pinned procedure needs no protection if `m` is permanent. Otherwise '$destroy_module'/1 may drop the pin after we
# tested it, after which the procedure may be collected. As a module never stops being permanent, the order of the two tests is irrelevant.
"""
    protectProcedure(ld, m, f, how) -> procedure or nothing

Find `f` in `m` and protect it against procedure GC without pinning it (pl-proc.c). `VP_HAZARD`: publish it in `ld.volatile_procedure`; the
caller must push a frame for it before calling us again. `VP_REF`: add a reference; the caller must call `releaseProcedureRef`. Pinned
procedures also get a reference in this case.
"""
function protectProcedure(
    ld::PL_local_data{T}, m::module_t{T}, f::Tuple{UInt64, Int}, how::Int
)::Union{Nothing, Procedure{T}} where {T}
    while true
        proc = get(m.procedures, f, nothing)
        proc === nothing && return nothing
        if (@atomic proc.flags) & PROC_PINNED != 0 && isPermanentModule(m)
            how == VP_REF && acquireProcedureRef(proc)
            return proc
        end
        if how == VP_HAZARD
            @atomic ld.volatile_procedure = proc
        else
            @atomic proc.references += UInt32(1)    # seq_cst; see collector
        end
        (@atomic proc.flags) & PROC_DESTROY == 0 &&
            get(m.procedures, f, nothing) === proc &&
            return proc
        how == VP_REF && (@atomic proc.references -= UInt32(1))
        waitProcedureGC(m.code_gc)
    end
end

# PORT: pl-proc.c volatileProcedure
# DIVERGES: `resetProcedure`'s effect on a new procedure is written inline, as in `lookupProcedure`; `freeUnpublishedProcedure` (another
# thread added one first) only takes back the counts: the procedure is Julia's collector's.
# For the same reason `allocProcedure`, which takes a record from the list of collected ones before it allocates, is the constructor here.
"Find or create a procedure `name/arity` in `m`, protected as described with `protectProcedure`. New procedures are volatile (pl-proc.c)."
function volatileProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T},
    how::Int
)::Procedure{T} where {T}
    f = (sym_key(name), arity)
    while true
        proc = protectProcedure(ld, m, f, how)
        proc === nothing || return proc

        if !procedureGCEnabled(m.code_gc)
            proc = lookupProcedure(name, arity, m)
            how == VP_REF && acquireProcedureRef(proc)
            return proc
        end

        def = newDefinition(name, arity, m, false)
        _userpred(name) && set(def, TRACE_ME)       # resetProcedure(proc, true)
        proc = Procedure{T}(
            def, PROC_VOLATILE | PROC_CANDIDATE, UInt32(how == VP_REF ? 1 : 0), UInt32(0)
        )
        ATOMIC_ADD(m, Val(:code_size), SIZEOF_PROC)
        how == VP_HAZARD && (@atomic ld.volatile_procedure = proc)

        if addHTable(m.procedures, f, proc) === proc
            cell = proc_candidate{T}(proc, m, nothing)
            pushProcedureCandidates(gd.modules.gc, cell, cell)
            considerProcedureGC(gd, ld)
            return proc
        end

        ATOMIC_SUB(m, Val(:code_size), SIZEOF_PROC) # freeUnpublishedProcedure(proc)
        unallocDefinition!(gd, def, ld)
    end
end

# PORT: pl-proc.c acquireTableProcedure
"""
    acquireTableProcedure(m, f, proc) -> Bool

Code that enumerates a module's procedure table uses this to access `proc`, found as `f` in `m`, if it is not pinned (pl-proc.c). False if
the procedure is being collected. Otherwise the caller must call `releaseProcedureRef` when done.
"""
function acquireTableProcedure(
    m::module_t{T}, f::Tuple{UInt64, Int}, proc::Procedure{T}
)::Bool where {T}
    @atomic proc.references += UInt32(1)            # seq_cst; see collector
    (@atomic proc.flags) & PROC_DESTROY == 0 && get(m.procedures, f, nothing) === proc &&
        return true
    @atomic proc.references -= UInt32(1)

    return false
end

# PORT: pl-proc.c pinProcedureRef
"Pin `proc`, for which the caller has a counted reference (pl-proc.c)."
function pinProcedureRef(gd::PL_global_data{T}, proc::Procedure{T})::Nothing where {T}
    while true
        flags = @atomic proc.flags
        flags & PROC_PINNED != 0 && return nothing
        (@atomicreplace proc.flags flags => (flags & ~PROC_VOLATILE) | PROC_PINNED).success &&
            break
    end
    def = proc.definition
    def.functor == 0 || permanentFunctor(gd.functors, def.functor)
    return nothing
end

# PORT: pl-proc.c unpinProcedure
"""
    unpinProcedure(gd, proc, m)

Drop the pin of `proc` in `m` (pl-proc.c). Called by `'\$destroy_module'/1` for the procedures of a temporary module before abolishing them,
such that procedure GC can collect them (see `destroyTemporaryModule`). An unpinned procedure must not have clauses that do not keep its
definition alive (see CL_DEF_REF and `releaseDefinition!`).
"""
function unpinProcedure(
    gd::PL_global_data{T}, proc::Procedure{T}, m::module_t{T}
)::Nothing where {T}
    def = proc.definition

    (@atomic proc.flags) & PROC_PINNED == 0 && return nothing

    PL_LOCK(gd, L_PREDICATE)                        # LOCKDEF(def)
    try
        if def.module_ == m.index && (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0 &&
            LOAD_SEQ_CST(def, Val(:clause_refs)) > 0
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::Clause{T}

                if (cl.flags & CL_DEF_REF) == 0 && cl.predicate === def     # freeClause() releases this
                    ATOMIC_ADD(def, Val(:clause_refs), 1)
                    ATOMIC_OR(cl, Val(:flags), CL_DEF_REF)
                end
                c = c.next
            end
        end
        @atomic proc.flags &= ~PROC_PINNED
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    return nothing
end

# PORT: pl-proc.c abolishedProcedure
"""
    abolishedProcedure(gd, proc) -> Bool

Called while abolishing `proc` (pl-proc.c). If it is not pinned, nobody keeps an uncounted reference to it, so we may collect it after clause
GC has removed its clauses. We make it volatile, which makes it invisible to `isCurrentProcedure`, and add it to the candidates. Called with
LOCKDEF() held, which serializes with the assert that makes the procedure non-volatile. True if the procedure is a new candidate.
"""
function abolishedProcedure(gd::PL_global_data{T}, proc::Procedure{T})::Bool where {T}
    procedureGCEnabled(gd.modules.gc_sync) || return false

    flags = @atomic proc.flags
    while true
        flags & (PROC_PINNED | PROC_VOLATILE) != 0 && return false
        (@atomicreplace proc.flags flags => flags | PROC_VOLATILE | PROC_CANDIDATE).success &&
            break
        flags = @atomic proc.flags
    end

    if flags & PROC_CANDIDATE == 0
        cell = proc_candidate{T}(proc, gd.modules[proc.definition.module_], nothing)
        pushProcedureCandidates(gd.modules.gc, cell, cell)
    end

    return true
end

# PORT: pl-proc.c resolveVolatileProcedure
"""
`resolveProcedure` for the meta-call (pl-proc.c). If the predicate does not exist, it creates a volatile procedure. The caller must push a
frame for the returned procedure before calling us again.
"""
function resolveVolatileProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Procedure{T} where {T}
    proc = visibleProcedureNoPin(gd, ld, name, arity, m)
    proc === nothing || return proc
    return volatileProcedure(gd, ld, name, arity, m, VP_HAZARD)
end

# PORT: pl-proc.c lookupBodyProcedureRef
"""
`lookupBodyProcedure` for the compiler (pl-proc.c). It returns the procedure with a reference that the compiler releases after the clause is
registered, which adds a reference for each call in the clause. Undefined procedures are created as volatile procedures that are collected
when no clause refers to them.
"""
function lookupBodyProcedureRef(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, tm::module_t{T}
)::Procedure{T} where {T}
    proc = protectProcedure(ld, tm, (sym_key(name), arity), VP_REF)
    if proc !== nothing
        (@atomic proc.flags) & PROC_VOLATILE == 0 &&
            (isDefinedProcedure(gd, proc) || (proc.definition.flags & P_REDEFINED) != 0) &&
            return proc
        releaseProcedureRef(proc)
    end

    if tm !== MODULE_system(gd)
        sp = isCurrentProcedure(sym_key(name), arity, MODULE_system(gd))
        if sp !== nothing && (sp.definition.flags & P_ISO) != 0 && !gd.bootsession
            acquireProcedureRef(sp)
            return sp
        end
    end

    return volatileProcedure(gd, ld, name, arity, tm, VP_REF)
end

# PORT: pl-proc.c isCurrentProcedureRef
"As `isCurrentProcedure`, but a counted reference that does not pin the procedure; the caller calls `releaseProcedureRef` (pl-proc.c)."
function isCurrentProcedureRef(
    ld::PL_local_data{T}, name::UInt64, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    proc = protectProcedure(ld, m, (name, arity), VP_REF)
    if proc !== nothing && (@atomic proc.flags) & PROC_VOLATILE != 0
        releaseProcedureRef(proc)
        return nothing
    end

    return proc
end

# PORT: pl-proc.c unvolatileProcedure
"`proc` is about to be defined: it is no longer volatile (pl-proc.c)."
function unvolatileProcedure(proc::procedure)::Nothing
    while true
        flags = @atomic proc.flags
        flags & PROC_VOLATILE == 0 && return nothing
        (@atomicreplace proc.flags flags => flags & ~PROC_VOLATILE).success &&
            return nothing
    end
end

# PORT: pl-proc.c lookupProcedureRef
"""
As `lookupProcedure`, but a counted reference that does not pin the procedure (pl-proc.c). The caller is about to define the procedure, so it
is no longer volatile. The caller must call `releaseProcedureRef`.
"""
function lookupProcedureRef(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Procedure{T} where {T}
    proc = volatileProcedure(gd, ld, name, arity, m, VP_REF)

    unvolatileProcedure(proc)

    return proc
end

# PORT: pl-proc.c lookupProcedureToDefineRef
"As `lookupProcedureToDefine`, using counted references; `nothing` with the error raised (pl-proc.c)."
function lookupProcedureToDefineRef(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    proc = isCurrentProcedureRef(ld, sym_key(name), arity, m)
    if proc !== nothing
        if !overruleImportedProcedure(gd, ld, proc, m)
            releaseProcedureRef(proc)
            return nothing
        end

        return proc
    end

    checkModifySystemProc(gd, ld, sym_key(name), arity) &&
        return lookupProcedureRef(gd, ld, name, arity, m)

    return nothing
end

# PORT: pl-proc.c visibleProcedureRef
"As `visibleProcedure`, using counted references (pl-proc.c)."
function visibleProcedureRef(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    while true
        p = isCurrentProcedureRef(ld, sym_key(name), arity, m)
        if p !== nothing
            isDefinedOrAutoloadProcedure(gd, p) && return p
            releaseProcedureRef(p)
        end
        supers = @atomic :acquire m.supers
        isempty(supers) && return nothing
        for i in 1:(length(supers) - 1)
            q = visibleProcedureRef(gd, ld, name, arity, gd.modules[supers[i]])
            q === nothing || return q
        end
        m = gd.modules[supers[end]]                 # goto next
    end
end

# PORT: pl-proc.c hasVisibleProcedure
"Whether `name/arity` is visible in `m`, without pinning it (pl-proc.c)."
function hasVisibleProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Bool where {T}
    proc = visibleProcedureRef(gd, ld, name, arity, m)
    proc === nothing && return false
    releaseProcedureRef(proc)
    return true
end

# PORT: pl-proc.c acquireProcedureRef
"Count a reference from a clause or from code that does not pin `proc`; the caller has a reference or it is pinned (pl-proc.c)."
function acquireProcedureRef(proc::procedure)::Nothing
    @atomic proc.references += UInt32(1)
    return nothing
end

# PORT: pl-proc.c releaseProcedureRef
"Release a counted reference (pl-proc.c)."
function releaseProcedureRef(proc::procedure)::Nothing
    (@atomic proc.references -= UInt32(1)) == 0 &&
        (@atomic proc.flags) & PROC_ORPHAN != 0 &&
        freeOrphanProcedure(proc)
    return nothing
end

# PORT: pl-proc.c freeOrphanProcedure
# DIVERGES: the memory is Julia's collector's; PROC_FREED is set as upstream does, once. Effect: a procedure whose module is gone stays
# readable for whoever still has it. Pinned in test/core_lang/test_s13ruled1_wb.jl.
"Free an orphaned procedure: `unallocProcedure!` was called while clauses still referred to it (pl-proc.c)."
function freeOrphanProcedure(proc::procedure)::Nothing
    flags = @atomic proc.flags
    flags & PROC_FREED == 0 && (@atomicreplace proc.flags flags => flags | PROC_FREED)
    return nothing
end

# PORT: pl-proc.c lookupProcedure
# DIVERGES: the functor is its parts: the name symbol `name` and the arity (`newDefinition` finds its word);
# the procedure table is keyed by the name's `sym_key`. No `resetProcedure` call: its effect on a NEW
# procedure is written inline: the debugger's `TRACE_ME` for a predicate whose name does not start with `$` (`_userpred`),
# and `SUPERVISOR(virgin)`, which the new definition starts with. No
# program-space limit or statistics. THREAD: as upstream, the search takes no lock and `addHTable` answers the procedure another thread
# added first (S13PTAB: `procedure_table`, src/pl-incl.jl). MEMORY/GC: the new procedure is then left to the garbage collector, where
# upstream calls `unallocProcedure`: no other thread has seen it, and it has no clauses.
"""
    lookupProcedure(name, arity, m) -> Procedure{T}

The procedure `name/arity` (`name` a symbol) of module `m`: the one in its procedure table, or a new
one with a new predicate — no clauses, flags 0, its per-argument information allocated (zeroed) when
it has arguments, its supervisor `S_VIRGIN` — added to the table (pl-proc.c).
"""
function lookupProcedure(name::T, arity::Int, m::module_t{T})::Procedure{T} where {T}
    key = sym_key(name)
    proc = lookupProcTable(m, (key, arity))             # SYNC: 11.1.0 ff01f74d8
    proc === nothing || return proc
    def = newDefinition(name, arity, m, true)
    _userpred(name) && set(def, TRACE_ME)                # resetProcedure(proc, true)
    proc = Procedure{T}(def, PROC_PINNED, UInt32(0))
    ATOMIC_ADD(m, Val(:code_size), SIZEOF_PROC)          # ATOMIC_ADD (no limit check: O_PROGLIMIT_INCL_PRED is 0, pl-proc.c:93)
    return _lookup_procedure_add!(m, key, arity, proc)
end

# ORIGINAL: the loop that ends `lookupProcedure` (pl-proc.c:872-880 at af9e2e7e), a function of its own so that a test can call it with a
# procedure in the table already.
# DIVERGES: `m.definitions` goes down with the procedure that was not added. The C releases that one with `def->module` cleared
# (`unallocProcedure`, pl-proc.c:1047), so its count is not lowered (`unallocDefinition`, pl-proc.c:1034). Effect: here a temporary module
# is still given to module GC after two threads made the same procedure of it. Pinned in test/core_lang/test_s13ruled1_wb.jl.
"Add the new procedure `proc` as `key/arity` to `m`; `proc`, or the procedure another thread added first (pl-proc.c)."
function _lookup_procedure_add!(
    m::module_t{T}, key::UInt64, arity::Int, proc::Procedure{T}
)::Procedure{T} where {T}
    while true
        oproc = addHTable(m.procedures, (key, arity), proc)
        oproc === proc && return proc
        oproc = pinProcedure(m, (key, arity), oproc, true)
        if oproc !== nothing
            @atomic m.definitions -= 1                   # unallocProcedure(proc): `m` is in use, so no candidate
            @atomic m.code_gc.statistics_predicates -= 1
            return oproc
        end
    end                                                  # collected; try again
end

# PORT: pl-proc.c isCurrentProcedure
# DIVERGES: the functor is its name's `sym_key` and its arity.
# SYNC: 11.1.0 ff01f74d8
"""
The procedure `name/arity` of module `m`, or `nothing` if `m` has none (pl-proc.c). As the caller may keep the procedure, we pin it. Volatile
procedures are undefined, so we act as if they do not exist. See procedure GC.
"""
function isCurrentProcedure(
    name::UInt64, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    proc = get(m.procedures, (name, arity), nothing)

    if proc !== nothing && (@atomic proc.flags) & PROC_PINNED == 0
        proc = pinProcedure(m, (name, arity), proc, false)
    end

    return proc
end

# PORT: pl-proc.c pinCurrentProcedure
# SYNC: 11.1.0 ff01f74d8
"""
As `isCurrentProcedure`, but if the procedure is a volatile stub, make it permanent (pl-proc.c). For callers that add procedures to the table
if the lookup fails.
"""
pinCurrentProcedure(name::UInt64, arity::Int, m::module_t{T}) where {T} =
    lookupProcTable(m, (name, arity))

# PORT: pl-proc.c isStaticSystemProcedure
# DIVERGES: the functor is its name's `sym_key` and its arity, the `system` module is `gd`'s and `ld` an argument
# (`SYSTEM_MODE`, R2 LB2); the `system` module always exists (`MODULE_system`).
"""
The `system` module's procedure `name/arity` in the database `gd` if it is static and locked — a
built-in — or `nothing` (pl-proc.c).
"""
function isStaticSystemProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::UInt64, arity::Int
)::Union{Nothing, Procedure{T}} where {T}
    SYSTEM_MODE(ld) && return nothing                   # !SYSTEM_MODE && …
    proc = isCurrentProcedure(name, arity, MODULE_system(gd))
    if proc !== nothing && (proc.definition.flags & P_LOCKED) != 0 &&
        (proc.definition.flags & P_DYNAMIC) == 0
        return proc
    end
    return nothing
end

# PORT: pl-proc.c checkModifySystemProc
# DIVERGES: the functor is its name's `sym_key` and its arity; the database `gd` and the local data
# `ld` are arguments (upstream: GD and LD).
"""
    checkModifySystemProc(gd, ld, name, arity) -> Bool

False, with `permission_error(modify, static_procedure, Name/Arity)` raised, when `name/arity` is
an ISO built-in of the database `gd`; true otherwise (pl-proc.c).
"""
function checkModifySystemProc(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::UInt64, arity::Int
)::Bool where {T}
    proc = isStaticSystemProcedure(gd, ld, name, arity)
    if proc !== nothing && (proc.definition.flags & P_ISO) != 0
        return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
    end
    return true
end

# PORT: pl-proc.c getDefinitionProc
# DIVERGES: the database `gd` is an argument; the functor is the definition's name key and arity, its module
# an index into `gd`'s table.
"The procedure of `def`'s functor in `def`'s module (pl-proc.c); asserted to exist."
function getDefinitionProc(
    gd::PL_global_data{T}, def::Definition{T}
)::Procedure{T} where {T}
    # may be volatile; def is alive (SYNC: 11.1.0 ff01f74d8)
    proc = get(gd.modules[def.module_].procedures, (def.functor_name, def.arity), nothing)
    @assert proc !== nothing "getDefinitionProc: no procedure"
    return proc
end

# PORT: pl-proc.c get_head_functor
# DIVERGES: the functor is returned as its parts — the name and the arity, arity -1 (name `[]`) for
# upstream's false — where upstream writes a `functor_t` (as `PL_get_functor` gives it). A compound
# named by a term that is no symbol (`$expr/n`, the kernel's) has no functor (`PL_get_functor`).
"""
    get_head_functor(ld, head, how) -> (name, arity)

The functor of the clause head in term reference `head` — arity -1 when it has none, the arity is
past `MAXARITY`, or the name is no callable atom: then `type_error(callable, Head)` or
`representation_error(max_procedure_arity)` is raised, unless `how` has `GP_TYPE_QUIET` (pl-proc.c).
"""
function get_head_functor(
    ld::PL_local_data{T}, head::term_t, how::Int
)::Tuple{T, Int} where {T}
    fd = PL_get_functor(ld, head)
    if fd === nothing                                           # !PL_get_functor(head, fdef)
        if (how & GP_TYPE_QUIET) == 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :callable), head)
        end
        return (mk_nil(T), -1)
    end
    name, arity = fd                                            # fd = valueFunctor(*fdef)
    if arity > MAXARITY
        if (how & GP_TYPE_QUIET) == 0
            PL_error(
                ld, "", 0, "limit is $MAXARITY, request = $arity", ERR_REPRESENTATION,
                mk_sym(T, :max_procedure_arity)
            )
        end
        return (mk_nil(T), -1)
    end
    if !isCallableAtom(name)
        if (how & GP_TYPE_QUIET) == 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :callable), head)
        end
        return (mk_nil(T), -1)
    end
    return (name, arity)
end

# PORT: pl-proc.c hasClausesDefinition
# DIVERGES: no `acquire_def`/`release_def` around the walk: the walk reads flags and generations of clauses, which Julia keeps while clause GC in
# another thread releases what they refer to (see `acquire_def`). `LD->reload.generation` is the calling thread's (`_reload_generation`: the function has the database
# only). The `P_FOREIGN|P_THREAD_LOCAL` test is upstream's: a built-in is foreign since V5a2, so
# it has no clauses here, as upstream; the shared definition of a thread-local predicate answers `nothing`: its clauses are
# the thread's instance's (since THR-T15 a caller that wants them passes `getProcDefinition(gd, ld, proc)`).
"""
The first clause reference of `def` whose clause is visible in the current generation of the
database `gd` — the first clause at all for a static predicate not registered as dirty — or
`nothing` (pl-proc.c).
"""
function hasClausesDefinition(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0 &&
        def.impl_clauses.first_clause !== nothing
        if (def.flags & P_DIRTYREG) == 0 && (def.flags & P_DYNAMIC) == 0 &&
            def.impl_clauses.erased_clauses == 0 &&      # SYNC: 11.1.0 71f17cb9c: erased, not yet registered as dirty
            _reload_generation(gd) == GEN_INVALID
            return def.impl_clauses.first_clause
        else
            generation = global_generation(gd)
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::Clause{T}
                visibleClauseCNT(cl, generation, _reload_generation(gd)) && break
                c = c.next
            end
            return c
        end
    end
    return nothing
end

# PORT: pl-proc.c isDefinedProcedure
"""
Whether `proc` is defined in the database `gd`: a flag in `PROC_DEFINED` (dynamic, multifile, …)
or a visible clause (pl-proc.c).
"""
function isDefinedProcedure(gd::PL_global_data{T}, proc::Procedure{T})::Bool where {T}
    def = proc.definition
    (def.flags & PROC_DEFINED) != 0 && return true
    return hasClausesDefinition(gd, def) !== nothing
end

# From pl-incl.h `impl.any.defined`: the second word of the definition's implementation union — the
# clause list's first clause, the foreign function, or the vector of a thread-local predicate's instances
# (`impl_local.local`: `S_VIRGIN` meets it when `dynamic` was cleared on the shared definition) — upstream's test "has a body at all".
"Whether `def` has an implementation: a clause, a foreign function, or thread-local instances (pl-incl.h `impl.any.defined`)."
_impl_any_defined(def::Definition)::Bool =
    def.impl_foreign_function != 0 || def.impl_clauses.first_clause !== nothing ||
    def.local_ !== nothing

# PORT: pl-proc.c isDefinedOrAutoloadProcedure
"Whether `proc` is defined, or marked for autoloading, in the database `gd` (pl-proc.c)."
function isDefinedOrAutoloadProcedure(
    gd::PL_global_data{T}, proc::Procedure{T}
)::Bool where {T}
    def = proc.definition
    (def.flags & (PROC_DEFINED | P_AUTOLOAD)) != 0 && return true
    return hasClausesDefinition(gd, def) !== nothing
end

# PORT: pl-proc.c visibleProcedure
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument and the super
# modules are indices into its module table.
"The defined procedure `name/arity` visible in module `m`: its own, else the first its super modules see (pl-proc.c)."
function visibleProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    while true
        p = isCurrentProcedure(sym_key(name), arity, m)
        p !== nothing && isDefinedOrAutoloadProcedure(gd, p) && return p
        supers = @atomic :acquire m.supers
        isempty(supers) && return nothing
        last = length(supers)
        for i in 1:(last - 1)
            r = visibleProcedure(gd, name, arity, gd.modules[supers[i]])
            r !== nothing && return r
        end
        m = gd.modules[supers[last]]                    # goto next: the last super in the loop
    end
end

# PORT: pl-proc.c resolveProcedure
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument.
"""
    resolveProcedure(gd, name, arity, m) -> Procedure

The procedure a dynamic call to `name/arity` in `m` runs: the visible one, else an undefined one
created in `m` (pl-proc.c).
"""
function resolveProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Procedure{T} where {T}
    proc = visibleProcedure(gd, name, arity, m)
    proc !== nothing && return proc
    return lookupProcedure(name, arity, m)
end

# PORT: pl-proc.c shareDefinition
"One more procedure shares the definition `def` (pl-proc.c)."
function shareDefinition(def::Definition)::Nothing
    shared = ATOMIC_ADD(def, Val(:shared), 1)           # ATOMIC_INC(&def->shared)
    @assert shared > 0
    return nothing
end

# PORT: pl-proc.c unshareDefinition
# The caller's `lingerDefinition` of a definition nothing shares any more is
# below; `destroyDefinition!` is reached from `unallocProcedure!`.
"One procedure less shares the definition `def`; the number still sharing it (pl-proc.c)."
function unshareDefinition(def::Definition)::Int
    return ATOMIC_SUB(def, Val(:shared), 1)             # ATOMIC_DEC(&def->shared)
end

# PORT: pl-proc.c importDefinitionModule
# (pl-proc.c:344-380; used by pl-qlf.c `loadImport`)
# DIVERGES: the database `gd` and the local data `ld` are arguments; the functor is the definition's name key and arity, the module
# `m` a `module_t`; a procedure made here has `source_no` 0 and the flags `flags`; a definition nothing shares any more goes
# on its module's lingering list (`lingerDefinition`). THREAD: a procedure `lookupProcedure` adds (it takes no module
# lock) between the search and the add is treated as one the search found; the warning is printed after `UNLOCKMODULE`: it runs Prolog,
# which may import into `m`, and a relock is an error here. `predicateName(def)` is `_autoload_predicate_name`.
"""
Import the definition `def` into the module `m` with the procedure flags `flags` (pl-proc.c): a procedure of `m` that has no
definition yet takes `def`; one that is defined is left, with a warning unless the import is weak; none makes a new procedure.
"""
function importDefinitionModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, def::Definition{T},
    flags::Int
)::Bool where {T}
    key = (def.functor_name, def.arity)
    defined = false
    LOCKMODULE(m)                                      # pl-proc.c:351-377
    try
        while true                                     # (again: `lookupProcedure` added one between the search and the add)
            proc = lookupProcTable(m, key)             # SYNC: 11.1.0 ff01f74d8

            if proc === nothing
                shareDefinition(def)
                nproc = Procedure{T}(def, UInt32(flags) | PROC_PINNED, UInt32(0))
                addHTable(m.procedures, key, nproc) === nproc && break
                unshareDefinition(def)                 # another thread added one first
                continue
            end

            if proc.definition !== def
                if !isDefinedProcedure(gd, proc)
                    odef = proc.definition

                    shareDefinition(def)
                    proc.definition = def
                    unshareDefinition(odef) == 0 && lingerDefinition(gd, odef)
                else
                    defined = true
                end
            end
            break
        end
    finally
        UNLOCKMODULE(m)
    end

    if defined && (UInt32(flags) & PROC_WEAK) == 0
        return warning(
            gd, ld,
            "Failed to import $(_autoload_predicate_name(gd, def)) into $(_message_text(m.atom))"
        )
    end
    return true
end

# PORT: pl-proc.c lingerDefinition
# DIVERGES: THREAD: the cell is linked under `L_MISC` (a lock nothing is taken in) where upstream loops on a compare-and-swap of
# `m->lingering`, as `ensure_wait_area_module` does. Its readers take no lock, as upstream's: the module they read is being destroyed. The database `gd` is an
# argument: `def->module` is an index into its module table. MEMORY/GC: the cell holds the definition (the garbage collector keeps it
# until `freeLingeringDefinitions` drops the list), which is what upstream's list is for: other threads may still run it. The lock is
# pinned in test/core_lang/test_s13ruled1_wb.jl.
"Put the definition `def`, replaced by importing, on the lingering list of its module (pl-proc.c)."
function lingerDefinition(gd::PL_global_data{T}, def::Definition{T})::Nothing where {T}
    m = gd.modules[def.module_]                         # Module m = def->module
    PL_LOCK(gd, L_MISC)
    try
        m.lingering = list_cell{Definition{T}}(def, m.lingering)    # c->value = def; c->next = o; m->lingering = c
    finally
        PL_UNLOCK(gd, L_MISC)
    end
    ATOMIC_SUB(m, Val(:code_size), SIZEOF_DEFINITION)                    # ATOMIC_SUB(&m->code_size, sizeof(*def))
    # not counted; see module GC (SYNC: 11.1.0 77c3148da)
    (def.flags & P_LOCALISED) == 0 && (@atomic m.definitions -= 1) == 0 &&
        moduleGCCandidate(gd, m)
    return nothing
end

# ORIGINAL: `def->module`; `nothing` for NULL (0), and when the module table was emptied at halt.
function _definition_module(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, module_t{T}} where {T}
    i = def.module_
    return 0 < i <= length(gd.modules) ? gd.modules[i] : nothing
end

# PORT: pl-proc.c releaseDefinition as releaseDefinition!
# SYNC: 11.1.0 ff01f74d8
"""
    releaseDefinition!(gd, def, ld)

The definition `def` is destroyed (pl-proc.c). Clauses asserted into an unpinned procedure keep their definition alive (CL_DEF_REF): clause
references may keep an erased clause alive after it is removed from the definition, and these still access its predicate. `def.clause_refs` is 1
plus the number of such clauses. This drops the 1; the last of these frees the definition. The same applies to the clauses of a local
definition of a thread-local predicate, which is destroyed if its thread ends (SYNC 11.0.4: 3e6d374f2).
"""
function releaseDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if LOAD_SEQ_CST(def, Val(:clause_refs)) <= 1 ||
        ATOMIC_SUB(def, Val(:clause_refs), 1) == 0
        unallocDefinition!(gd, def, ld)
    end
    return nothing
end

# PORT: pl-proc.c releaseDefinitionClause as releaseDefinitionClause!
# SYNC: 11.1.0 ff01f74d8
"A clause of `def` with CL_DEF_REF is freed (pl-proc.c)."
function releaseDefinitionClause!(
    gd::PL_global_data{T}, def::Definition{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    ATOMIC_SUB(def, Val(:clause_refs), 1) == 0 && unallocDefinition!(gd, def, ld)
    return nothing
end

# PORT: pl-proc.c unallocDefinition
# DIVERGES: MEMORY: `freeHeap` of `def->tabling`, `def->impl.any.args`, `def->erased_args` (11.1.0) and `def` are the garbage
# collector's; the definition stays a
# valid object. Second thread: one still running it reads the supervisor as the shared virgin block (`freeCodesDefinition!`).
# The database is an argument (a wrapped predicate's reset needs the closure table); `ld` is the running engine (`GET_LD`), trailing
# and `nothing` without one: the atom references of the event callbacks and of a wrapper supervisor go back in it.
# SYNC 11.0.4: 1afc5c213: a thread's copy of a thread-local definition shares its tabling attributes and events with the global one.
"Release what the definition `def` owns: its tabling attributes, update listeners, supervisor and lingering objects (pl-proc.c)."
function unallocDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if (def.flags & P_LOCALISED) == 0                   # bool owner = isoff(def, P_LOCALISED);
        def.tabling = nothing                           # if ( def->tabling && owner ) tbl_free_table_props(def);
        destroy_event_list!(ld === nothing ? gd : ld, def)  # if ( def->events && owner ) destroy_event_list(&def->events)
    end
    freeCodesDefinition!(gd, def, false, ld)
    free_lingering!(def, GEN_MAX, gd, ld)               # free_lingering(&def->lingering, GEN_MAX)
    def.functor_ref && releaseFunctor(gd.functors, def.functor)     # releaseFunctor(def->functor->functor)
    @atomic gd.modules.gc_sync.statistics_predicates -= 1       # ATOMIC_DEC(&GD->statistics.predicates)
    # SYNC: 11.1.0 77c3148da: see newDefinition() and module GC
    m = (def.flags & P_LOCALISED) != 0 ? nothing : _definition_module(gd, def)
    m !== nothing && (@atomic m.definitions -= 1) == 0 && moduleGCCandidate(gd, m)
    return nothing
end

# PORT: pl-proc.c autoImport
# DIVERGES: the functor is its parts; the database `gd` is an argument and the super modules are
# indices into its module table. The definition replaced in `m`'s procedure is unshared (MOD5a), and, where nothing shares it
# any more, unallocated (this thread alone) or lingered (a second thread exists), under L_THREAD as upstream.
# (*) SYNC: 11.1.0 d5c983a55. Another thread may define the procedure concurrently, e.g., assert/1 makes it dynamic using
# implicitDynamicProcedure() and adds a clause. Both happen under LOCKDEF() of its definition. We therefore check that the procedure is still
# undefined while holding LOCKDEF() of the old definition. If it was defined, we leave it alone. See also assertDefinition_!. We do not call
# Prolog while holding the locks.
"""
    autoImport(gd, name, arity, m, ld=nothing) -> Definition, or nothing

The definition of `name/arity` visible in module `m`: `m`'s own if it is defined, else a super
module's — LINKED into `m`'s procedure, created if needed — or `nothing` (pl-proc.c).
"""
function autoImport(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Union{Nothing, Definition{T}} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, m)
    if proc !== nothing                                 # Defined: no problem
        isDefinedProcedure(gd, proc) && return proc.definition
        (proc.definition.flags & P_AUTOLOAD) != 0 && return nothing
    end
    def::Union{Nothing, Definition{T}} = nothing
    for s in (@atomic :acquire m.supers)
        def = autoImport(gd, name, arity, gd.modules[s], ld)
        def !== nothing && break                        # goto found
    end
    def === nothing && return nothing
    if proc === nothing                                 # Create header if not there
        proc = lookupProcedure(name, arity, m)
    end
    LOCKMODULE(m)                                       # another thread may have done the job for us (pl-proc.c:2903-2929)
    try
        if proc.definition !== def                          # Nope, we must link the def
            odef = proc.definition
            PL_LOCK(gd, L_PREDICATE)                        # LOCKDEF(odef): See (*)
            try
                if proc.definition !== odef || isDefinedProcedure(gd, proc)
                    return proc.definition                  # defined concurrently
                end
                shareDefinition(def)
                proc.definition = def
            finally
                PL_UNLOCK(gd, L_PREDICATE)
            end

            if unshareDefinition(odef) == 0
                PL_LOCK(gd, L_THREAD)
                try
                    if gd.statistics_threads_created - gd.statistics_threads_finished == 1
                        unregisterDirtyDefinition!(gd, odef)    # no other thread can be running odef
                        unallocDefinition!(gd, odef, ld)
                    else
                        lingerDefinition(gd, odef)              # a thread may be running it: leave it to the module
                    end
                finally
                    PL_UNLOCK(gd, L_THREAD)
                end
            end
        end
    finally
        UNLOCKMODULE(m)
    end
    return def
end

# PORT: pl-util.c isUserSystemPredicate
# (pl-util.c:295 at the pin 18168e62: `static bool isUserSystemPredicate(Definition def)`)
# DIVERGES: the database `gd` is an argument (upstream's `GD`), and `def->functor->functor` is the pair (name, arity) of the definition.
"True when `def` is a system predicate exported to the public module `user` (pl-util.c): locked, and not during the final data cleanup."
function isUserSystemPredicate(gd::PL_global_data{T}, def::Definition{T})::Bool where {T}
    return (def.flags & P_LOCKED) != 0 &&                               # ison(def, P_LOCKED)
           gd.halt_cleaning != CLN_DATA &&                               # GD->halt.cleaning != CLN_DATA
           isCurrentProcedure(sym_key(def.name), def.arity, MODULE_user(gd)) !== nothing
end

# PORT: pl-util.c predicateName as _autoload_predicate_name
# (AUTOLOAD1 A3; pl-util.c:137 at the pin 18168e62; pl-util.c is the third of this file's UPSTREAM headers)
# DIVERGES: the name is `_autoload_predicate_name` (a Julia name for a C name that returns a `char *` from `buffer_string`) and the
# result a `String`. The text of a predicate in a message, `name/arity`, prefixed by `module:` unless the module is `user` or the
# predicate is a user-visible system predicate (`isUserSystemPredicate`); the names are summarised by `atom_summary(.., 50)` as upstream
# (src/pl-modul.jl), and the prefix is `(nil):` when the module is NULL (`def.module_ == 0`) or `GD->halt.cleaning == CLN_DATA`. Upstream's
# `!def` answer `"(nil)"` is not written (a `Definition` here is never missing). Used by `test_autoload_loop` and `trapUndefined`.
# MEMORY: the text is a fresh `String`, upstream's is a `BUF_STACK` buffer that the next call may reuse (and a `char tmp[650]` of 50
# characters of up to 6 bytes each, which the `String` has no limit to); under a second thread each call has its own, and no GC moves it.
"The text `[module:]name/arity` of `def` in a message (pl-util.c `predicateName`)."
function _autoload_predicate_name(
    gd::PL_global_data{T}, def::Definition{T}
)::String where {T}
    user = MODULE_user(gd)
    prefix = ""
    if def.module_ != user.index && !isUserSystemPredicate(gd, def)
        if def.module_ != 0 && gd.halt_cleaning != CLN_DATA     # if ( def->module && GD->halt.cleaning != CLN_DATA )
            prefix = string(atom_summary(gd.modules[def.module_].atom, 50), ":")
        else
            prefix = "(nil):"                                   # strcpy(e, "(nil)"); *e++ = ':'
        end
    end
    return string(prefix, atom_summary(def.name, 50), "/", def.arity)
end

# PORT: pl-util.c clauseNo
# (pl-util.c:262 at the pin 18168e62: "the clause index of the given clause at the given generation; the current generation if `gen` is 0")
# DIVERGES: no `acquire_def`/`release_def` (see `acquire_def`). Under GC: no term or stack is touched. The local data `ld` is an
# argument (upstream's `GET_LD`); `visibleClause(ld, ..)` reads the reload generation and the transaction from it.
"The 1-based index of clause `cl` in its predicate's clause list, counting the clauses visible in generation `gen` (the current one for 0); -1 if it is not among them (pl-util.c)."
function clauseNo(ld::PL_local_data{T}, cl::Clause{T}, gen::gen_t)::Int where {T}
    def = cl.predicate::Definition{T}
    if gen == 0
        gen = global_generation(ld.GD::PL_global_data{T})       # gen = global_generation()
    end
    i = 1
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        c = cref.clause::Clause{T}
        if visibleClause(ld, c, gen)
            if c === cl
                return i
            end
        end
        i += 1
        cref = cref.next
    end
    return -1
end

# PORT: pl-util.c procedureName
# (pl-util.c:54 at the pin 18168e62; LEFTROWS22; the fourth of this file's pl-util.c headers)
# DIVERGES: `gd` is an argument (upstream's `GD`); the result a `String` (upstream's `char *` into a `BUF_STACK` buffer): see `_autoload_predicate_name`,
# which is upstream's `predicateName` and which this calls. MEMORY: a fresh `String` per call; under a second thread each call has its own
# and no GC moves it.
"The text `[module:]name/arity` of procedure `proc` in a message (pl-util.c `procedureName`)."
function procedureName(gd::PL_global_data{T}, proc::Procedure{T})::String where {T}
    return _autoload_predicate_name(gd, proc.definition)        # predicateName(proc->definition)
end

# ORIGINAL: the summary (`atom_summary`, at most `maxlen` characters) of the atom WORD `w`, for `functorName` and `keyName`. Upstream's `atom_t`
# is both the word and the atom; here `atom_summary` takes the interface symbol, which the atom table records by index (`atomSymbol`). An atom with
# no recorded symbol (a name no Prolog term can hold) has no text to summarise: `<blob>`, as upstream's
# `get_atom_text` failing on a non-text atom that is not `[]`.
"The summary of atom word `w`, at most about `maxlen` characters: `<blob>` when the atom has no text (see `atom_summary`)."
function _atom_word_summary(ld::PL_local_data{T}, w::word, maxlen::Int)::String where {T}
    sym = atomSymbol(ld.atom_symbols, indexAtom(w))
    sym === nothing && return "<blob>"
    return atom_summary(sym, maxlen)
end

# PORT: pl-util.c functorName
# (pl-util.c:162 at the pin 18168e62)
# DIVERGES: `ld` is an argument (the functor table and the atom symbols live in the local data); `f` is the functor word and the result a
# `String` (upstream's `char *` into a `BUF_STACK` buffer, built in a `char tmp[650]`, which the `String` has no limit to). MEMORY: a fresh
# `String` per call; under a second thread each call has its own and no GC moves it.
"The text `name/arity` of functor word `f` in a message; `<not-a-functor>` if `f` is not a functor (pl-util.c)."
function functorName(ld::PL_local_data{T}, f::word)::String where {T}
    isFunctor(f) || return "<not-a-functor>"
    fd = valueFunctor(ld.functors, f)
    return string(_atom_word_summary(ld, fd.name, 50), "/", fd.arity)
end

# PORT: pl-util.c keyName
# (pl-util.c:181 at the pin 18168e62)
# DIVERGES: `ld` is an argument; the result a `String`. A key here is a `word` of the clause index (src/pl-index.jl): the functor word, an atom,
# a tagged integer, or, for an indirect value (a float, a string, a big integer), a hash (pl-index.c:218-240), so there is no value to print.
# Every word that is not 0, a functor, an inline integer or an atom with a symbol is answered as its bits, `<0x...>`, and nothing is raised.
# MEMORY: a fresh `String` per call; under a second thread each call has its own and no GC moves it.
"The text of clause-index key `key` in a message: `<nil>` for 0, `name/arity`, the integer, the atom summarised to 30 characters, else `<0x...>`."
function keyName(ld::PL_local_data{T}, key::word)::String where {T}
    key == 0 && return "<nil>"
    isFunctor(key) && return functorName(ld, key)
    isTaggedIntW(key) && return string(valInt(key))             # Ssprintf(tmp, "%" PRIi64, n.value.i)
    if isAtomW(key)
        i = indexAtom(key)                                      # (a hashed key with an atom's tag has no symbol)
        sym = i > 0 ? atomSymbol(ld.atom_symbols, i) : nothing
        sym === nothing || return atom_summary(sym, 30)         # atom_summary(word2atom(key), 30)
    end
    return string("<0x", string(key; base=16), ">")
end

# PORT: pl-util.c sourceFileName
# (pl-util.c:226 at the pin 18168e62)
# DIVERGES: the result a `String` (upstream's `char *` into a `BUF_STACK` buffer); `sf.name` is the file's atom as the interface symbol, so
# `atom_summary` takes it as it is. MEMORY: a fresh `String` per call; under a second thread each call has its own and no GC moves it.
"The name of source file `sf` in a message, summarised to 50 characters (pl-util.c)."
function sourceFileName(sf::SourceFile{T})::String where {T}
    return atom_summary(sf.name, 50)
end

# PORT: pl-util.c generationName
# (pl-util.c:235 at the pin 18168e62)
# DIVERGES: the result a `String` (upstream's `char *` into a `BUF_STACK` buffer, or a literal for the two limits). `GEN_TRANSACTION_BASE` itself is
# printed as upstream's `(int64_t)gen` prints it, the negative number (`reinterpret`, not a checked conversion). MEMORY: a fresh `String` per call;
# under a second thread each call has its own and no GC moves it.
"The text of generation `gen` in a message: `GEN_MAX`, `GEN_INFINITE`, `tid@generation` for a transaction's, else the number (pl-util.c)."
function generationName(gen::gen_t)::String
    gen == GEN_MAX && return "GEN_MAX"
    gen == GEN_INFINITE && return "GEN_INFINITE"
    if gen > GEN_TRANSACTION_BASE
        tid = Int((gen - GEN_TRANSACTION_BASE) ÷ GEN_TRANSACTION_SIZE)           # (int)((gen-BASE)/SIZE)
        g2 = reinterpret(Int64, (gen - GEN_TRANSACTION_BASE) % GEN_TRANSACTION_SIZE)    # (gen-BASE)%SIZE
        return string(tid, "@", g2)
    else
        return string(reinterpret(Int64, gen))                  # (int64_t)gen
    end
end

# PORT: pl-util.c setInteger
# (pl-util.c:314 at the pin 18168e62)
# DIVERGES: the C `int *flag` is a `Ref{Int}` (the new value is stored through it); the result is a `foreign_t`, `FTRUE` / `FFALSE`. `old` is
# unified first with the current value; the flag is only assigned when `new` is an integer in the C `int` range (`PL_get_integer_ex`: otherwise
# the error is raised and the flag is not touched).
"Unify `old` with the integer in `flag`, then set `flag` from the integer `new` (pl-util.c, the helper of `debuglevel/2`-style predicates)."
function setInteger(
    ld::PL_local_data{T}, flag::Base.RefValue{Int}, old::term_t, new::term_t
)::foreign_t where {T}
    PL_unify_integer(ld, old, flag[]) || return FFALSE
    v = PL_get_integer_ex(ld, new)
    v === nothing && return FFALSE
    flag[] = v
    return FTRUE
end

# PORT: pl-proc.c test_autoload_loop
# DIVERGES: the chain `LD->autoload.nesting` is a vector, the innermost LAST (A2 of AUTOLOAD1), so the walks go from its end;
# `gd` is an argument (for the names in the messages). `Sdprintf` is `_qlf_Sdprintf!` (src/pl-qlf.jl): the text goes to the error stream and
# is kept on `ld.messages`. As upstream, `LD->autoload.loop` is only set here, never cleared here (upstream clears it in `resetProlog`; since R2 TOP1 src/pl-pro.jl `resetProlog` does).
"""
    test_autoload_loop(gd, ld, def) -> Bool

False, with the loop reported, if the autoloader is already loading `def` (pl-proc.c); true otherwise.
"""
function test_autoload_loop(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Bool where {T}
    nesting = ld.autoload_nesting
    for i in length(nesting):-1:1
        if nesting[i] === def
            ld.autoload_loop = def
            _qlf_Sdprintf!(ld, "ERROR: autoload loop:\n")
            _qlf_Sdprintf!(ld, string("ERROR:   ", _autoload_predicate_name(gd, def), "\n"))
            for j in length(nesting):-1:1
                _qlf_Sdprintf!(
                    ld, string("ERROR:   ", _autoload_predicate_name(gd, nesting[j]), "\n")
                )
                nesting[j] === def && break
            end
            return false
        end
    end
    return true
end

# PORT: pl-proc.c autoLoader
# `GD->procedures.undefinterc4` is not cached: the table is searched on each call.
# DIVERGES: `gd`, `ld` are arguments; the chain is a vector (A2); the answer is `nothing` for `ATOM_nil`.
"""
    autoLoader(gd, ld, def) -> atom, or nothing

Call `system:'\$undefined_procedure'(Module, Name, Arity, Action)` for `def` in a query of its own, with the autoloader's
input context and `def` on the nesting; the atom `Action` it answers, or `nothing` (upstream's `ATOM_nil`) (pl-proc.c).
"""
function autoLoader(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Union{Nothing, T} where {T}
    answer::Union{Nothing, T} = nothing
    hook = lookupProcedure(mk_sym(T, Symbol("\$undefined_procedure")), 4, MODULE_system(gd))

    cid = PL_open_foreign_frame(ld)
    cid == 0 && return answer
    argv = PL_new_term_refs(ld, 4)
    PL_put_atom(ld, argv, gd.modules[def.module_].atom)
    PL_put_atom(ld, argv + 1, def.name)
    PL_put_integer(ld, argv + 2, def.arity)

    push_input_context(ld, mk_sym(T, :autoload))
    push!(ld.autoload_nesting, def)
    try
        qid = PL_open_query(
            gd, ld, MODULE_system(gd), PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, hook, argv
        )
        if qid != 0
            if PL_next_solution(gd, ld, qid) != 0
                answer = PL_get_atom(ld, argv + 3)
            end
            PL_close_query(ld, qid)
        elseif PL_exception(ld, 0) != 0
            PL_clear_exception(ld)
        end
    finally                                             # also after a Julia error (S13HOLD7): else `def` is an autoload loop for good
        pop!(ld.autoload_nesting)
        pop_input_context(ld)
    end
    PL_discard_foreign_frame(ld, cid)
    return answer
end

# PORT: pl-proc.c trapUndefined
# DIVERGES: the database `gd` is an argument; the module is the definition's index into its table. The
# local data `ld` is an argument as upstream's `DECL_LD` (A1 of AUTOLOAD1): the autoloader's query runs on it.
# DIVERGES: the code after `retry:` is a `while true` loop (Julia has no `goto`): `goto retry` is the next round, `goto error` a
# `break`. The module and the functor of `def` are fixed through the retries, as upstream's `module` and `functor`.
# The autoloader branch is `test_autoload_loop` and `autoLoader` above.
# An undefined predicate during `gd.bootsession` is `sysError("Undefined predicate: ...")` (pl-proc.c:3051-3053, swipl-devel cbf4e189; :3027 skips the
# autoloader in the boot session).
# SYNC 11.0.4: 888c722f7 (V11.0.4:src/pl-proc.c:4848-4858, 4882-4883): an exception of the autoloader, e.g. a signal of another thread
# that arrives while the library loads, must not make the predicate undefined in all threads for good.
"""
    trapUndefined(gd, ld, def) -> Definition

Resolve the undefined `def`: a definition `autoImport` finds through its module's supers; else, with the `autoload`
flag and outside the boot session, the autoloader's `'\$undefined_procedure'/4` (`autoLoader`: `fail` returns `def`,
`error` goes to the supervisor, `retry` goes round again once, a second `retry` is reported by `warning`; if it
raised, `def` as it is, with the exception pending for the caller: the next call traps again); else `def` itself, its supervisor `S_UNDEF` unless it is defined otherwise or its module's `unknown`
flag is `fail` (pl-proc.c).
"""
function trapUndefined(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    m = gd.modules[def.module_]
    name = def.name
    arity = def.arity
    retry_times = 0
    while true                                          # retry:
        newdef = autoImport(gd, name, arity, m, ld)     # Auto import
        newdef !== nothing && return newdef
        if (def.flags & PROC_DEFINED) != 0 || getUnknownModule(gd, m) == UNKNOWN_FAIL
            return def                                  # Pred/Module does not want to trap
        end
        if truePrologFlag(ld, PLFLAG_AUTOLOAD) && !gd.bootsession   # Trap via exception/3
            test_autoload_loop(gd, ld, def) || return def
            answer = autoLoader(gd, ld, def)
            proc = get(m.procedures, (sym_key(name), arity), nothing)   # SYNC: 11.1.0 ff01f74d8
            if proc === nothing || proc.definition !== def ||
                !isVolatileProcedure(proc)              # else still our volatile stub
                def = lookupProcedure(name, arity, m).definition    # lookupDefinition(functor, module)
            end
            if answer === nothing
                ld.exception_term != 0 && return def    # the autoloader raised
            else
                key = sym_key(answer)
                key == sym_key(mk_sym(T, :fail)) && return def
                key == sym_key(mk_sym(T, :error)) && break          # goto error
                if key == sym_key(mk_sym(T, :retry))
                    if retry_times != 0                 # retry_times++
                        text = string(
                            "[Thread ", PL_thread_self(ld),
                            "]: exception handler failed to define ",
                            _autoload_predicate_name(gd, def), "\n"
                        )
                        warning(gd, ld, text)           # pl-init.c warning()
                        return def
                    end
                    retry_times += 1
                    continue                            # goto retry
                end
            end
        end
        break
    end
    # error:
    if gd.bootsession                                   # pl-proc.c:3051: sysError("Undefined predicate: %s", ...)
        sysError(gd, ld, string("Undefined predicate: ", _autoload_predicate_name(gd, def)))
        return def
    end
    createUndefSupervisor(def)                          # No one wants to intercept
    return def
end

# PORT: pl-proc.c setDynamicDefinition
# DIVERGES: this method has no database and so takes no `LOCKDEF`: for the tests' database builders only, src calls the method with `gd`; and the form without `ld` is `_setDynamicDefinition!` (below): it does not read `protect_static_code`
# (it has no flags to read), so making a static predicate with clauses dynamic is allowed, as in a default swipl.
# `setDynamicDefinition_unlocked!` is the form with `ld` that reads the flag.
"""
    setDynamicDefinition!(def, isdyn) -> Bool

Make `def` dynamic (`:- dynamic`) or static: set or clear `P_DYNAMIC` and `P_TRANSACT`
(pl-proc.c). Returns true.
"""
function setDynamicDefinition!(def::Definition, isdyn::Bool)::Bool
    return _setDynamicDefinition!(nothing, def, isdyn)
end

# PORT: pl-proc.c setDynamicDefinition
# DIVERGES: the method with the database (TAB1 TB5): a wrapped (tabled) predicate keeps its wrapper and resets the wrapped supervisor
# (`freeCodesDefinition!` with `gd`); the method without it raises a named error for a wrapped predicate. The callers that have the
# database use this one. `ld` is the local data `setDynamicDefinition_unlocked` finds with `GET_LD`, which is the default; without
# one (a task attached to no engine) there is no flag `protect_static_code` to read.
"Make `def` dynamic or static under `LOCKDEF`; false with the error raised where `protect_static_code` refuses it (pl-proc.c)."
function setDynamicDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, isdyn::Bool,
    ld::Union{Nothing, PL_local_data{T}}=GET_LD(gd)
)::Bool where {T}
    PL_LOCK(gd, L_PREDICATE)
    try
        ld === nothing && return _setDynamicDefinition!(gd, def, isdyn)
        return setDynamicDefinition_unlocked!(gd, ld, def, isdyn)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
end

# PORT: pl-proc.c implicitDynamicProcedure
# SYNC: 11.1.0 6a0388936
"""
    implicitDynamicProcedure(gd, ld, proc) -> Bool

assert/1, retract/1 and retractall/1 make an undefined predicate dynamic and raise a permission error on a static one (pl-proc.c). We decide
holding the lock that abolish/1 and assert/1 use. Otherwise, a concurrent assert/1 may make the predicate dynamic after we found it static,
after which `isDefinedProcedure` is true and we would raise the permission error for a dynamic predicate.
"""
function implicitDynamicProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}
)::Bool where {T}
    def = proc.definition
    rc = true

    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)
    try
        if (def.flags & P_DYNAMIC) == 0
            if isDefinedProcedure(gd, proc)
                rc = false
            elseif !setDynamicDefinition_unlocked!(gd, ld, def, true)
                return false
            end
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end

    rc || return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)

    return true
end

# PORT: pl-proc.c setDynamicDefinition_unlocked as setDynamicDefinition_unlocked!
# DIVERGES: `GET_LD` is the argument `ld` and the database `gd` is one too; the caller holds `L_PREDICATE`, as
# upstream. The `protect_static_code` branch is upstream's (pl-proc.c:3770-3773), the error
# `PL_error(NULL, 0, NULL, ERR_MODIFY_STATIC_PREDICATE, def)` is `PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")` (src/pl-error.jl);
# the flags and the supervisor are set by `_setDynamicDefinition!` below, the one body of all the forms.
"""
    setDynamicDefinition_unlocked!(gd, ld, def, isdyn) -> Bool

Make `def` dynamic (`isdyn`) or static: set or clear `P_DYNAMIC` and `P_TRANSACT`, then reset the supervisor. Making a static
predicate that has clauses dynamic is a `permission_error(modify, static_procedure, PI)` while the flag `protect_static_code` is
true (pl-proc.c).
"""
function setDynamicDefinition_unlocked!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, isdyn::Bool
)::Bool where {T}
    if (isdyn && (def.flags & P_DYNAMIC) != 0) || (!isdyn && (def.flags & P_DYNAMIC) == 0)
        return true
    end
    if isdyn                                            # static --> dynamic
        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&
            hasClausesDefinition(gd, def) !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
    end
    return _setDynamicDefinition!(gd, def, isdyn, ld)
end

# ORIGINAL (TAB1 TB5): the body of both `setDynamicDefinition!` methods; `gd === nothing` selects the 2-argument `freeCodesDefinition!`.
# SYNC 11.0.4: 7f5d4082f
# (*) Goals skip the generation test for a static predicate that is not registered as dirty (see is_clean_definition()). So, a static predicate
# with erased clauses must be registered. For a dynamic predicate, the thread that erases a clause registers it after releasing the predicate
# lock (see retract_clause()). If we make the predicate static in between, e.g., abolish/1 on a predicate whose last clause is being retracted,
# a running goal may use the erased clause while clause GC reclaims it. We hold the predicate lock, so erased_clauses is up-to-date. We register
# before clearing P_DYNAMIC such that a goal sees at least one of the two.
function _setDynamicDefinition!(
    gd::Union{Nothing, PL_global_data{T}}, def::Definition{T}, isdyn::Bool,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    if (isdyn && (def.flags & P_DYNAMIC) != 0) || (!isdyn && (def.flags & P_DYNAMIC) == 0)
        return true
    end
    if isdyn                                            # static --> dynamic
        set(def, P_DYNAMIC | P_TRANSACT)
    else                                                # dynamic --> static
        if gd !== nothing && def.impl_clauses.erased_clauses != 0
            registerDirtyDefinition!(gd, ld, def)       # see (*)
        end
        clear(def, P_DYNAMIC | P_TRANSACT)
    end
    if gd === nothing
        freeCodesDefinition!(def, true)                 # reset to S_VIRGIN
    else
        freeCodesDefinition!(gd, def, true)             # reset to S_VIRGIN
    end
    return true
end

# PORT: pl-proc.c acquire_clause
"Hold `cl`: clause GC does not release what it refers to before `release_clause!` (pl-proc.c)."
function acquire_clause(cl::Clause)::Nothing
    ATOMIC_ADD(cl, Val(:references), 1)                 # ATOMIC_INC(&cl->references)
    return nothing
end

# PORT: pl-proc.c release_clause as release_clause!
# DIVERGES: the database is an argument, and the engine `ld` (see `freeClause!`).
"Give back a hold on `cl`; the last one frees it (pl-proc.c)."
function release_clause!(
    gd::PL_global_data{T}, cl::Clause{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if ATOMIC_SUB(cl, Val(:references), 1) == 0
        size = 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)

        ATOMIC_SUB(gd, Val(:clauses_erased_size), size)
        ATOMIC_SUB(gd, Val(:clauses_erased), 1)         # ATOMIC_DEC(&GD->clauses.erased)
        freeClause!(gd, cl, ld)
    end
    return nothing
end

# PORT: pl-incl.h acquire_def
# DIVERGES: a function; the local data is an argument (`LD`). Upstream brackets every walk of a clause list or a clause index with the pair, as
# the memory of an unlinked reference may be freed. That memory is Julia's here: only a walk that reads what the clauses refer to (atoms,
# functors, procedures) without a pinned generation needs the pair, and those that hand out a clause. The others, the searches
# of the VM (`first_clause_search!`, `next_clause_search!`) among them, have none: evidence/S13HOLD/holds.tsv lists them with the reason.
# As upstream, the pair does not nest: the end of an inner walk ends the outer one's hold.
# SYNC 11.0.4: 6e18e3242: the announcement is a hazard pointer: it must be visible to clause GC before we read the clause list. We read the
# list using plain loads, so a full memory barrier stands between the store and these loads (`ANNOUNCE_DEF`); a seq_cst store is one on x86,
# but not on processors with weak memory ordering such as ARM. `acquire_def_lookup`, the plain store of the VM's clause lookup, has no
# counterpart: the lookup announces nothing here (above).
"Tell clause GC that the thread of `ld` walks the clauses of `def`: those it unlinks are not freed before `release_def` (pl-incl.h)."
@inline function acquire_def(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    @atomic ld.thread_info.access_predicate = def       # LD->thread.info->access.predicate = def
    Threads.atomic_fence()                              # MEMORY_BARRIER()
    return nothing
end

# PORT: pl-incl.h release_def
"The thread of `ld` walks no clause list any more (pl-incl.h)."
@inline function release_def(ld::PL_local_data)::Nothing
    @atomic :release ld.thread_info.access_predicate = nothing
    return nothing
end

# ORIGINAL (S13HOLD5): a listener may raise a Julia error (a function of the program, an interrupt), which leaves through the functions
# below; the C has no such exit. The program goes on after it, so what they hold goes back first.
"`predicate_update_event` for the new clause `clause`, which the caller holds: a Julia error retracts it, as a Prolog one, and gives the hold back."
function _held_update_event(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, action::T,
    clause::Clause{T}, flags::UInt32
)::Bool where {T}
    try
        return predicate_update_event(gd, ld, def, action, clause, flags)
    catch
        try
            retractClauseDefinition!(gd, ld, def, clause, false)
        finally
            release_clause!(gd, clause, ld)
        end
        rethrow()
    end
end

# PORT: pl-proc.c newClauseRef
"A clause reference to `clause` with index key `key`, which holds the clause (pl-proc.c)."
function newClauseRef(clause::Clause{T}, key::word)::ClauseRef{T} where {T}
    acquire_clause(clause)
    return ClauseRef{T}(nothing, key, clause, nothing)
end

# ORIGINAL (S13HOLD, S13HOLD4): `newClauseRef` for the cells of a clause index, which hold their clause in an index inside a list only (see the
# DIVERGES of `clause`, src/pl-incl.jl).
# DIVERGES (declared, audit D-1707 item 1; seven places, IR1 to IR7, counted on their own and listed in docs/divergence_audit.md): upstream's
# reference holds the clause in every index. In the predicate's own indexes the clause list's reference does so here (`newClauseRef` in
# `assertDefinition_!`), which goes back after `cleanDefinition!` took the clause, seen by no generation in use (`ddi_is_garbage`), out of the
# list and out of these indexes (`lingerClauseRef!`, then `gcClauseRefs`); the cell keeps the memory. An index inside a list of a list index
# (`deep`) is not cleaned, here as upstream: its cell points at the clause until that index goes, and holds it as upstream's does.
"A clause reference of a clause index to `clause` with key `key`; it holds the clause if `deep`."
_index_clause_ref(clause::Clause{T}, key::word, deep::Bool) where {T} =
    deep ? newClauseRef(clause, key) : ClauseRef{T}(nothing, key, clause, nothing)

# ORIGINAL (S13HOLD4): see (***) of `fill_erased_clause!`, src/pl-index.jl.
"Hold `cl` as `acquire_clause` does, unless its last hold is gone; whether it is held."
function _acquire_held_clause(cl::Clause)::Bool
    while true
        n = cl.references
        n == 0 && return false
        COMPARE_AND_SWAP_UINT(cl, Val(:references), n, n + 0x00000001) && return true
    end
end

# PORT: pl-proc.c freeClauseRef as freeClauseRef!
# DIVERGES: the database and the engine are arguments; the reference itself is Julia's memory, and keeps its `next`.
"Release the clause of `cref`, a reference that is no longer used (pl-proc.c)."
function freeClauseRef!(
    gd::PL_global_data{T}, cref::ClauseRef{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    return release_clause!(gd, cref.clause::Clause{T}, ld)
end

# PORT: pl-proc.c lingerClauseRef as lingerClauseRef!
# DIVERGES: the two lists are vectors. A lock guards `GD->clauses.lingering` where upstream compares and swaps its head: an index that is dropped
# gives its clauses back from any thread. Nothing is called with the lock held.
"Keep the unlinked `cref` until no thread walks its predicate: someone may be traversing the clause list (pl-proc.c)."
function lingerClauseRef!(
    gd::PL_global_data{T}, cref::ClauseRef{T}, ld::Union{Nothing, PL_local_data{T}}
)::Nothing where {T}
    if ld !== nothing && ld.clauses_local.active        # see localClauseGC()
        push!(ld.clauses_local.lingering, cref)
        return nothing
    end

    if gd.halt_cleaning != CLN_DATA
        lock(gd.clauses_lingering_lock)
        try
            push!(gd.clauses_lingering, cref)
        finally
            unlock(gd.clauses_lingering_lock)
        end
    else
        freeClauseRef!(gd, cref, ld)
    end
    return nothing
end

# PORT: pl-proc.c gcClauseRefs
# DIVERGES: engines the host made may share one thread record, where the end of one's walk hides the other's; then everything is kept for the
# next collection, as the atom collector does (`_host_engines_share_bucket`, src/pl-thread.jl).
# SYNC 11.0.4: 6e18e3242: `clauseGCGrace`, the wait of 50 usec before the announcements are read, is for a lookup of the VM that announced its
# predicate with a plain store; such a lookup announces nothing here (see `acquire_def`), so there is no store to wait for.
"Free the lingering clause references whose predicate no thread is walking; the others linger on (pl-proc.c)."
function gcClauseRefs(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}
)::Nothing where {T}
    isempty(gd.clauses_lingering) && return nothing     # no work
    if _host_engines_share_bucket(gd) && gd.halt_cleaning != CLN_DATA
        return nothing
    end

    lock(gd.clauses_lingering_lock)
    crefs = try
        taken = copy(gd.clauses_lingering)
        empty!(gd.clauses_lingering)
        taken
    finally
        unlock(gd.clauses_lingering_lock)
    end
    # The unlinking arrives before the walkers' marks are read: a walk that started later does not meet the clause.
    gd.thread_enabled && _membarrier()
    active_defs = predicates_in_use(gd)

    for cref in crefs
        def = (cref.clause::Clause{T}).predicate
        if !activePredicate(active_defs, def)
            freeClauseRef!(gd, cref, ld)
        else
            lingerClauseRef!(gd, cref, ld)
        end
    end
    return nothing
end

# PORT: pl-proc.c setLastModifiedPredicate as setLastModifiedPredicate!
# (pl-proc.c:1336-1355 at the pin) DIVERGES: the form with `ld` and `flags` is upstream's: a generation of the transaction's space
# (`>= GEN_TRANSACTION_BASE`) is recorded in the transaction (`transaction_set_last_modified`); the form without them is for a
# generation of the global space only, and wakes no waiting thread (it has no `ld`: its callers are the tests' database builders,
# where no thread waits). The wakeup of the form with `ld`
# is upstream's `wakeupThreads(def, flags)` for a dynamic predicate (THR-A29).
"Record that a clause of `def` was added or erased at generation `gen`: `def.last_modified` is `gen` and the module's `last_modified` rises to it (pl-proc.c)."
function setLastModifiedPredicate!(
    gd::PL_global_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    m = gd.modules[def.module_]
    def.last_modified = gen                             # def->last_modified = gen
    while true                                          # do { ... } while ( lmm < gen && !COMPARE_AND_SWAP_UINT64(...) )
        lmm = m.last_modified
        lmm < gen && !COMPARE_AND_SWAP_UINT64(m, Val(:last_modified), lmm, gen) || break
    end
    return nothing
end
function setLastModifiedPredicate!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, gen::gen_t,
    flags::UInt32
)::Nothing where {T}
    if gen < GEN_TRANSACTION_BASE
        setLastModifiedPredicate!(gd, def, gen)
        if (def.flags & P_DYNAMIC) != 0                 # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)
            wakeupThreads(gd, ld, def, flags)
        end
    else
        transaction_set_last_modified(ld, def, gen, flags)
    end
    return nothing
end

# PORT: pl-proc.c add_ssu_clause
# DIVERGES: `ld` is an argument, where upstream's `PL_error` reaches LD (since SSU1).
"""
    add_ssu_clause(ld, def, clause) -> Bool

The first clause of `def` decides whether it is an SSU predicate (`P_SSU_DET`): `clause`, an SSU
clause (`=>`, `?=>`) or not, may be added only to a predicate of its kind, or to one without
clauses, whose kind it then sets; otherwise `permission_error(assert, procedure, PI)` is raised
and false returned (pl-proc.c:1351-1369).
"""
function add_ssu_clause(
    ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T}
)::Bool where {T}
    if (clause.flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) != 0
        if (def.flags & P_SSU_DET) == 0
            if def.impl_clauses.number_of_clauses == 0
                set(def, P_SSU_DET)
            else
                return PL_error(ld, ERR_PERMISSION_SSU_DEF, def)
            end
        end
    else
        if (def.flags & P_SSU_DET) != 0
            if def.impl_clauses.number_of_clauses == 0
                clear(def, P_SSU_DET)
            else
                return PL_error(ld, ERR_PERMISSION_SSU_DEF, def)
            end
        end
    end
    return true
end

# PORT: pl-proc.c freeClause
# (swipl-devel cbf4e189, src/pl-proc.c:1760-1769, with `unallocClause`, :1727-1743)
# DIVERGES: the RELEASE part only. A clause's memory is Julia's. What stays is the source-file references `assert_term!` took
# (`source_no`, `owner_no`), given back by `unallocClause!` so that the acquire/release pairs of the reload
# (`copy_clause_source`, `keep_clause`) stay balanced. `ld` is the running engine (upstream's `GET_LD` in
# `unregister_atom`), trailing and `nothing` where the caller has none: `cleanupLocalDefinitions` holds only the engine that ends, not
# the one that runs. No caller reads an atom of the clause after this, so without `ld` no word is left for a collection to lose.
"Release the references of a clause that is not used: atoms, functors, procedures, modules, source files (pl-proc.c `freeClause`)."
function freeClause!(
    gd::PL_global_data{T}, c::Clause{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    forAtomsAndFunctorsInClause(                # SYNC: 10.1.21; 11.1.0 ff01f74d8, 77c3148da
        a -> unregister_atom_clause(a, gd, ld), gd, c, f -> releaseFunctor(gd.functors, f),
        ld,
        releaseProcedureRef, m -> releaseModuleCodeRef(gd, m)
    )

    # SYNC: 10.1.21: a compare and swap, against `release_clause_blob`
    while true
        flags = c.flags
        if (flags & DBREF_CLAUSE) == 0
            unallocClause!(gd, c, ld)
            return nothing
        end
        COMPARE_AND_SWAP_UINT(c, Val(:flags), flags, flags | DBREF_ERASED_CLAUSE) &&
            return nothing
    end
end

# PORT: pl-proc.c assertDefinition
# DIVERGES: the predicate's update event is raised (EV1); `nothing` is upstream's NULL (since SSU1: `add_ssu_clause`
# refused the clause, its error raised, or, since EV1, a listener of the predicate raised), and `ld` is an argument, where upstream's `PL_error` reaches LD. A caller that
# selects clauses outside the VM (clause/2, retract/1, the index tests) runs `reconsiderIndexes!` and
# `update_primary_index!` itself before the next call of a static predicate, as the VM's `S_VIRGIN`
# does through `setDefaultSupervisor`.
"""
    assertDefinition!(gd, ld, def, clause, where_) -> ClauseRef, or nothing

Add `clause` to predicate `def` — at its start (`CL_START`), its end (`CL_END`) or before the
clause reference `where_` — keyed on the primary index, add it to the predicate's indexes, and
make it visible from a new generation of the database on (pl-proc.c). `nothing`, with
`permission_error(assert, procedure, PI)` raised in `ld` and nothing changed, when the clause would
mix SSU and normal clauses in `def` (`add_ssu_clause`).
"""
function assertDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    return assertDefinition_!(gd, ld, def, clause, where_, 0, nothing)
end

# PORT: pl-proc.c AD_DYNAMIC
# SYNC: 11.1.0 840a6d0a3
"Flag of `assertDefinition_!`: assert/1: make dynamic (pl-proc.c)."
const AD_DYNAMIC = 0x1

# PORT: pl-proc.c assertDefinition_ as assertDefinition_!
# SYNC: 11.1.0 840a6d0a3 d5c983a55 ff01f74d8
# DIVERGES: the function is in two parts, `add_ssu_clause` here and the rest in `_assertDefinition!`, which a caller without local data shares.
"""
`assertDefinition!` with `flags` (`AD_DYNAMIC`) and the procedure the clause is added to, or `nothing` (pl-proc.c). If `proc` is given and not
pinned, it is no longer volatile after adding the clause. We change this while holding the lock, which serializes with `abolishedProcedure`.
"""
function assertDefinition_!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}, flags::Integer, proc::Union{Nothing, Procedure{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    if !add_ssu_clause(ld, def, clause)
        freeClause!(gd, clause, ld)                           # freeClause(clause);
        return nothing                                        # return NULL;
    end
    return _assertDefinition!(gd, ld, def, clause, where_, flags, proc)
end

# DIVERGES (no upstream function): a caller without local data — the tests' database builders —
# adds a clause that is not SSU to a predicate that is not SSU (asserted), where `add_ssu_clause`
# cannot raise; the rest is `assertDefinition`'s.
"""
    assertDefinition!(gd, def, clause, where_) -> ClauseRef

`assertDefinition!` for a normal clause of a predicate that holds no SSU clauses (asserted), with
no local data to raise an error in.
"""
function assertDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::ClauseRef{T} where {T}
    @assert (clause.flags & CLAUSE_SSU_FLAGS) == 0 && (def.flags & P_SSU_DET) == 0
    return _assertDefinition!(gd, def, clause, where_)
end

# DIVERGES (no upstream function): without local data no listener of the predicate is called (the tests' database builders).
function _assertDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::ClauseRef{T} where {T}
    return _assertDefinition!(gd, nothing, def, clause, where_)::ClauseRef{T}
end

# PORT: pl-proc.c localiseClause
# SYNC 11.0.4: e9b707454 3e6d374f2
# DIVERGES: the database and the engine `ld` (`nothing` without one) are arguments, for `releaseDefinitionClause!`.
"""
Make `clause`, which is not yet part of a predicate and was created for the global definition of a thread-local predicate, a clause of our
local definition `local_def` (pl-proc.c). The clauses of a local definition keep it alive (see `releaseDefinition!`).
"""
function localiseClause(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, clause::Clause{T},
    local_def::Definition{T}
)::Nothing where {T}
    odef = clause.predicate
    counted = (clause.flags & CL_DEF_REF) != 0

    clause.predicate = local_def
    ATOMIC_ADD(local_def, Val(:clause_refs), 1)         # ATOMIC_INC(&local->clause_refs)
    set(clause, CL_DEF_REF)
    counted && releaseDefinitionClause!(gd, odef, ld)
    return nothing
end

# From pl-proc.c assertDefinition (pl-proc.c:1409-1489): everything after `add_ssu_clause`.
# The update event (pl-proc.c:1472-1478) is raised when `ld` is given and `def` has listeners: a veto (a listener that
# raised) takes the clause out again and returns `nothing`.
# (**) SYNC: 11.1.0 840a6d0a3. Once the clause is linked, another thread may erase it, e.g., using abolish/1, and clause GC may reclaim the
# clause and `cref`. We hold a reference to the clause until we are done with it. Note that the caller may not access the returned `cref` if the
# clause may be retracted concurrently.
# (***) Once the clause is linked, removeClausesPredicate!, e.g., from abolish/1, may erase it before we set its generations. It does so holding
# L_GENERATION. If we would overwrite the erased generation, the clause is erased (CL_ERASED), but remains visible and is never reclaimed.
# (****) assert/1 makes the predicate dynamic before compiling the clause. If abolish/1 made it static in the meanwhile, we would add the clause
# to a static predicate. As if abolish/1 came first, we make it dynamic again while holding the lock that abolish/1 uses.
# (*****) The definition of `proc` may have been replaced since the caller fetched `def`, e.g., by autoImport() importing the predicate. Adding
# the clause would add it to a definition that is no longer used or, if `def` was fetched after the replacement, to the imported definition. As
# if the import came first, we raise a permission error. See autoImport().
# (******) SYNC 11.0.4: e9b707454. The clauses of a thread-local predicate are in the local definitions of the threads. The clause may have
# been created for the global definition, e.g., if it is loaded from a .qlf file. We make it a clause of our local definition. See
# localiseClause().
# (*******) SYNC 11.0.4: 3e6d374f2. The clauses of a local definition of a thread-local predicate keep it alive (CL_DEF_REF): the local
# definition is destroyed if its thread ends, while a clause reference may keep the clause. See releaseDefinition!().
# (********) SYNC 11.0.4: 48e33cb0f. We got `def` before thread_local/1 made it thread-local (see setThreadLocalDefinition!()). Its clause list
# is no longer valid. As thread_local/1 raises an error if the predicate is in use, so do we.
"`assertDefinition`'s body after `add_ssu_clause`: link `clause` into `def` at `where_` (pl-proc.c)."
function _assertDefinition!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T},
    clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}, flags::Integer=0,
    proc::Union{Nothing, Procedure{T}}=nothing
)::Union{Nothing, ClauseRef{T}} where {T}
    key = argKey(gd, Code(clause, 1), Int(def.impl_clauses.primary_index))
    cref = newClauseRef(clause, key)
    acquire_clause(clause)                              # See (**)
    clause.generation_created =
        ld === nothing ? max_generation(def) : max_generation(ld, def)   # invisible while it is linked in
    clause.generation_erased = gen_t(1)
    if (def.flags & P_LOCALISED) != 0
        if clause.predicate !== def                     # See (******)
            localiseClause(gd, ld, clause, def)
        elseif (clause.flags & CL_DEF_REF) == 0         # See (*******)
            ATOMIC_ADD(def, Val(:clause_refs), 1)
            set(clause, CL_DEF_REF)
        end
    end
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1426-1463)
    if ld !== nothing && (def.flags & P_THREAD_LOCAL) != 0                  # See (********)
        PL_UNLOCK(gd, L_PREDICATE)
        freeClause!(gd, clause, ld)
        PL_error(
            ld, ERR_MODIFY_THREAD_LOCAL_PROC, def, "predicate became thread-local"
        )
        return nothing
    end
    if ld !== nothing && proc !== nothing && def !== proc.definition &&     # See (*****)
        (def.flags & P_LOCALISED) == 0
        PL_UNLOCK(gd, L_PREDICATE)
        freeClause!(gd, clause, ld)
        PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure),
            proc
        )
        return nothing
    end
    try
        cl = def.impl_clauses
        if ld !== nothing && (flags & AD_DYNAMIC) != 0 && (def.flags & P_DYNAMIC) == 0 &&
            cl.number_of_clauses == 0                   # See (****)
            setDynamicDefinition_unlocked!(gd, ld, def, true)
        end
        proc !== nothing && (@atomic proc.flags) & PROC_PINNED == 0 &&
            unvolatileProcedure(proc)
        waitIndexFills(gd, def)
        if cl.last_clause === nothing
            cl.last_clause = cref
            STORE_RELEASE(cl, Val(:first_clause), cref)     # SYNC: 11.1.0 128d85acd
        elseif where_ === CL_START || where_ === cl.first_clause
            cref.next = cl.first_clause
            STORE_RELEASE(cl, Val(:first_clause), cref)
        elseif where_ === CL_END
            last = cl.last_clause::ClauseRef{T}
            STORE_RELEASE(last, Val(:next), cref)
            cl.last_clause = cref
        else                                # insert before
            cr = cl.first_clause
            while cr !== nothing
                if cr.next === where_
                    cref.next = where_::ClauseRef{T}
                    STORE_RELEASE(cr, Val(:next), cref)
                    break
                end
                cr = cr.next
            end
            @assert cr !== nothing
        end
        cl.number_of_clauses += 1
        if (clause.flags & UNIT_CLAUSE) == 0
            cl.number_of_rules += 1
        end
        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC(&GD->clauses.dirty)
        if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0     # see (*) above
            freeCodesDefinition!(gd, def, true)
        end
        addClauseToIndexes!(gd, def, clause, where_)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    if ld !== nothing && ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        tr = ld.transaction
        if tr.generation < tr.gen_max
            tr.generation += 1
            created = tr.generation
            clause.generation_created = created         # clause->generation.created = created = ++LD->transaction.generation
            if (clause.flags & CL_ERASED) == 0          # See (***)
                clause.generation_erased = max_generation(ld, def)
            end
        else
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))   # PL_representation_error("transaction_generations")
            retractClauseDefinition!(gd, ld, def, clause, false)      # goto error
            release_clause!(gd, clause, ld)
            return nothing
        end
    else
        PL_LOCK(gd, L_GENERATION)                       # as retract_clause!: stamp, then publish the generation
        created = (@atomic :monotonic gd._generation) + gen_t(1)
        clause.generation_created = created
        if (clause.flags & CL_ERASED) == 0              # See (***)
            clause.generation_erased =
                ld === nothing ? max_generation(def) : max_generation(ld, def)
        end
        @atomic :release gd._generation = created       # STORE_RELEASE(GD->_generation, created)
        PL_UNLOCK(gd, L_GENERATION)
    end
    if ld === nothing
        setLastModifiedPredicate!(gd, def, created)     # setLastModifiedPredicate(def, created, TWF_ASSERT)
        release_clause!(gd, clause)
        return cref
    end
    # clause is visible; see (**)
    if def.events !== nothing && (ld.transaction.flags & TR_BULK) == 0 &&   # def->events && !(LD->transaction.flags&TR_BULK)
        !_held_update_event(
            gd,
            ld,
            def,
            mk_sym(T, where_ === CL_START ? :asserta : :assertz),
            clause,
            UInt32(0)
        )
        retractClauseDefinition!(gd, ld, def, clause, false)          # error: retractClauseDefinition(def, clause, false)
        release_clause!(gd, clause, ld)
        return nothing
    end
    setLastModifiedPredicate!(gd, ld, def, created, TWF_ASSERT)
    if ld.transaction.generation != 0 &&
        created >= ld.transaction.gen_base
        transaction_assert_clause(ld, clause, where_)   # only visible to us
    end
    release_clause!(gd, clause, ld)                     # out:
    return cref
end

# PORT: pl-proc.c assertProcedure as assertProcedure!
# DIVERGES: the database `gd` is an argument (upstream: GD), and the local data `ld` (since SSU1:
# `assertDefinition!` may raise); `getProcDefinition(proc)` since THR-T15 (the calling thread's instance of a thread-local predicate).
"Add `clause` to procedure `proc` at `where_` (pl-proc.c): see [`assertDefinition!`](@ref); `nothing` when refused."
assertProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
) where {T} =
    assertDefinition_!(gd, ld, getProcDefinition(gd, ld, proc), clause, where_, 0, proc)

# PORT: pl-proc.c assertDynamicProcedure as assertDynamicProcedure!
# SYNC: 11.1.0 840a6d0a3
"As `assertProcedure!`, for assert/1: the predicate is dynamic (pl-proc.c)."
assertDynamicProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
) where {T} = assertDefinition_!(
    gd, ld, getProcDefinition(gd, ld, proc), clause, where_, AD_DYNAMIC, proc
)

# PORT: pl-proc.c retract_clause
# The counts are kept as `considerClauseGC!` says; upstream notifies no incremental table here (`setLastModifiedPredicate` does).
# DIVERGES: the database and the local data are arguments. The break-points of the clause are cleared with
# `clearBreakPointsClause` (pl-proc.c:1704, BRK1) when there is local data to run the listeners in. `ld` is `nothing` where there is
# no local data (the tests' database builders, `retractClauseDefinition!` without `ld`): then no transaction runs, no break-point is
# cleared and `setLastModifiedPredicate!` takes the global generation. The transaction branch (pl-proc.c:1652-1664) gives the clause its erase generation from the transaction's
# space for a predicate with P_TRANSACT; `GEN_TR_DISCARD_ASSERT` (a discarded transaction's clause) does not set the last-modified
# mark (pl-proc.c:1701).
# (*) SYNC: 11.1.0 840a6d0a3. If the clause was erased at the current generation, e.g., by a concurrent abolish/1, it is already invisible. Moving
# its erased generation to the next generation would make it visible again until we update the global generation.
"""
    retract_clause!(gd, ld, clause, generation) -> Bool

Retract `clause`: it becomes invisible from `generation` on — or, given 0, from a new generation
of the database (the transaction's, inside one). False when it was already retracted (pl-proc.c).
"""
function retract_clause!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, clause::Clause{T},
    generation::gen_t
)::Bool where {T}
    def = clause.predicate
    if generation != 0
        if clause.generation_erased > generation
            clause.generation_erased = generation
        end
    elseif ld !== nothing && ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        tr = ld.transaction
        if tr.generation < tr.gen_max
            if clause.generation_erased >= tr.generation
                tr.generation += 1
                clause.generation_erased = tr.generation
            end
        else
            return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))
        end
    else
        PL_LOCK(gd, L_GENERATION)                       # See (*)
        gen = @atomic :monotonic gd._generation
        if clause.generation_erased > gen
            egen = gen + gen_t(1)
            clause.generation_erased = egen
            @atomic :release gd._generation = egen      # MEMORY_RELEASE(); GD->_generation = egen
        end
        PL_UNLOCK(gd, L_GENERATION)
    end
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1673-1687)
    try
        if (clause.flags & CL_ERASED) != 0
            return false
        end
        waitIndexFills(gd, def)
        ATOMIC_OR(clause, Val(:flags), CL_ERASED)
        setLastErased(def, clause.generation_erased)
        deleteActiveClauseFromIndexes!(gd, def, clause)        # just updates "dirtyness"
        def.impl_clauses.erased_clauses += 1
        MEMORY_RELEASE()                                # see setLastErased()
        def.impl_clauses.number_of_clauses -= 0x00000001
        if (clause.flags & UNIT_CLAUSE) == 0
            def.impl_clauses.number_of_rules -= 0x00000001
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    size = 8 * (sizeofClause(length(clause.codes)) + SIZEOF_CREF_CLAUSE)    # bytes
    ATOMIC_ADD(gd, Val(:clauses_erased), 1)             # ATOMIC_INC(&GD->clauses.erased)
    ATOMIC_ADD(gd, Val(:clauses_erased_size), size)     # ATOMIC_ADD(&GD->clauses.erased_size, size)
    (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), 1)     # ATOMIC_DEC(&GD->clauses.dirty)
    registerErasedClauses(gd, ld, def, 1)               # SYNC: 10.1.21
    ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), size)              # ATOMIC_SUB(&def->module->code_size, size)
    if generation != GEN_TR_DISCARD_ASSERT
        if ld === nothing
            setLastModifiedPredicate!(gd, def, clause.generation_erased)      # …, TWF_RETRACT
        else
            setLastModifiedPredicate!(gd, ld, def, clause.generation_erased, TWF_RETRACT)
        end
    end
    ld === nothing && return true                       # DIVERGES: no local data, no listener to run (see above)
    return clearBreakPointsClause(gd, ld, clause) >= 0  # -1: a listener of the event `retract` raised
end
"`retract_clause!` without local data: no transaction (pl-proc.c)."
function retract_clause!(
    gd::PL_global_data{T}, clause::Clause{T}, generation::gen_t
)::Bool where {T}
    return retract_clause!(gd, nothing, clause, generation)
end

# PORT: pl-proc.c retractClauseDefinition
# DIVERGES: the database and the local data are arguments (the break-points are cleared in `retract_clause!`). The method without `ld` raises no
# update event (`notify` is kept for the signature: the tests' database builders, which have no local data).
"Retract `clause` of `def` (pl-proc.c) without telling the listeners of `def`."
retractClauseDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T}, notify::Bool
) where {T} = retract_clause!(gd, nothing, clause, gen_t(0))

# PORT: pl-proc.c retractClauseDefinition
# DIVERGES: as above; the update event (pl-proc.c:1706-1712) is raised, with `ld` to run the listeners in, unless the transaction is
# a bulk one (TR_BULK); inside a transaction (P_TRANSACT) the retract is first offered to `transaction_retract_clause` (pl-proc.c:1714-1721).
"Retract `clause` of `def` (pl-proc.c): erase/1, retract/1 and retractall/1 come through here; false when a listener raised."
function retractClauseDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    notify::Bool
)::Bool where {T}
    if def.events !== nothing && notify && (ld.transaction.flags & TR_BULK) == 0 &&
        !predicate_update_event(gd, ld, def, mk_sym(T, :retract), clause, UInt32(0))
        return false
    end

    if ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        rc = transaction_retract_clause(gd, ld, clause)
        if rc == 1
            return true
        end
        if rc < 0
            return false
        end
    end
    return retract_clause!(gd, ld, clause, gen_t(0))
end

# PORT: pl-proc.c find_prev
"The clause reference before `cref` in `def`'s clause list; `prev` is the likely one (pl-proc.c)."
function find_prev(
    def::Definition{T}, prev::Union{Nothing, ClauseRef{T}}, cref::ClauseRef{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if (prev === nothing && def.impl_clauses.first_clause === cref) ||
        (prev !== nothing && prev.next === cref)
        return prev
    end
    p = def.impl_clauses.first_clause
    while p !== nothing
        if p.next === cref
            return p
        end
        p = p.next
    end
    @assert false "find_prev: clause reference not in the clause list"
    return nothing
end

# PORT: pl-proc.c announceErasedClause
"Tell the listeners of the `erase` event that `clause` is going (pl-proc.c): false when a listener raised."
function announceErasedClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}
)::Bool where {T}
    return callEventHook(gd, ld, PLEV_ERASED_CLAUSE, clause)
end

# PORT: pl-proc.c cleanDefinition
# DIVERGES: the `erase` event (`announceErasedClause`) is raised when `gd` and `ld` are
# given (EV1), `rcp` (upstream's `bool *`) a `Ref`; the method without them is the tests' (no listeners, and nothing is released). An
# unlinked reference keeps its `next`, so an enumeration standing on it continues. The DEFINITION's own list is ported (STRUCT-C):
# `free_lingering!(def, active)` closes the block as upstream does (pl-proc.c:1909); what lingers on it is put there by
# `linger_always!` (the wrapper reference of pl-wrap.c, the clause-list references of `gcClauseBucket!` (STRUCT-D, given `gd`), the replaced
# indexes; the single clause references of the predicate's own indexes do not linger, they hold no clause, see src/pl-index.jl). `LOCKDEF` as upstream (try/finally: forced, a Julia exception must not leave it held); the caller sets `cgc_active`, which
# upstream asserts.
# SYNC 11.0.4: 4695c0cc6
# (*) A clause that is removed from its definition may exist longer than the definition: it lingers and a clause reference keeps it (see
# freeClause()). The clauses of a pinned procedure do not keep their definition alive. If the procedure is unpinned later, unpinProcedure() only
# finds the clauses that are still listed. Therefore a clause we remove keeps its definition alive from now (CL_DEF_REF). We hold the lock of the
# definition, as unpinProcedure() does.
"""
Unlink from `def`'s clause list every erased clause no generation in use can see, then clean its
indexes; the number removed (pl-proc.c).
"""
function cleanDefinition!(
    gd::Union{Nothing, PL_global_data{T}}, ld::Union{Nothing, PL_local_data{T}},
    def::Definition{T},
    ddi::dirty_def_info{T}, start::gen_t, tr_starts::Union{Nothing, Vector{gen_t}},
    rcp::Base.RefValue{Bool}
)::Int where {T}
    removed = 0
    if mustCleanDefinition(def) && (ddi.flags & DDI_MARKING) != 0
        prev::Union{Nothing, ClauseRef{T}} = nothing
        cref = def.impl_clauses.first_clause
        while cref !== nothing && def.impl_clauses.erased_clauses != 0
            cl = cref.clause::Clause{T}
            if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, tr_starts, cl)
                if gd !== nothing && ld !== nothing && !announceErasedClause(gd, ld, cl)
                    rcp[] = false                       # *rcp = false
                end
                gd === nothing || PL_LOCK(gd, L_PREDICATE)
                try
                    prev = find_prev(def, prev, cref)
                    if prev === nothing
                        def.impl_clauses.first_clause = cref.next
                        if cref.next === nothing
                            def.impl_clauses.last_clause = nothing
                        end
                    else
                        prev.next = cref.next
                        if cref.next === nothing
                            def.impl_clauses.last_clause = prev
                        end
                    end
                    removed += 1
                    def.impl_clauses.erased_clauses -= 1
                    if (cl.flags & CL_DEF_REF) == 0 &&  # see (*)
                        cl.predicate === def &&
                        (def.flags & P_LOCALISED) == 0 &&
                        LOAD_SEQ_CST(def, Val(:clause_refs)) > 0
                        ATOMIC_ADD(def, Val(:clause_refs), 1)
                        ATOMIC_OR(cl, Val(:flags), CL_DEF_REF)
                    end
                finally
                    gd === nothing || PL_UNLOCK(gd, L_PREDICATE)
                end
                gd === nothing || lingerClauseRef!(gd, cref, ld)
            else
                prev = cref
            end
            cref = cref.next
        end
        if removed != 0
            gd === nothing || PL_LOCK(gd, L_PREDICATE)
            try
                gd === nothing || waitIndexFills(gd, def)                     # SYNC: 11.1.0 bc07dc370
                cleanClauseIndexes!(gd, def, def.impl_clauses, ddi, start, tr_starts, ld)
            finally
                gd === nothing || PL_UNLOCK(gd, L_PREDICATE)
            end
        end
        active = ddi_oldest_generation(ddi)             # gen_t active = ddi_oldest_generation(ddi)
        if start < active
            active = start
        end
        # SYNC: 10.1.21: other threads may walk the clause indexes
        if gd !== nothing && (def.flags & P_LOCALISED) != 0 && def.lingering !== nothing
            sync_local_definitions(gd)
        end
        free_lingering!(def, active, gd, ld)            # free_lingering(&def->lingering, active)
    end
    return removed
end

# DIVERGES (no upstream function): the tests' call: no `erase` event and no result.
function cleanDefinition!(
    def::Definition{T}, ddi::dirty_def_info{T}, start::gen_t
)::Int where {T}
    return cleanDefinition!(nothing, nothing, def, ddi, start, nothing, Ref(true))
end

# PORT: pl-proc.c mustCleanDefinition
"True when `def` has erased clauses to collect (pl-proc.c)."
mustCleanDefinition(def::definition)::Bool = def.impl_clauses.erased_clauses > 0

# ── dirty definition info (pl-proc.c) ───────────────────────────────────────────────────────────
# A clause can be collected if it is invisible in all registered access generations. Up to
# PROC_DIRTY_GENS generations are kept one by one; beyond, the record keeps their interval.

# PORT: pl-proc.c ddi_new
"A dirty-definition record for `def`, not yet marking (pl-proc.c)."
ddi_new(def::Definition{T}) where {T} =
    dirty_def_info{T}(0x0000, 0x0000, def, zeros(gen_t, PROC_DIRTY_GENS))

# PORT: pl-proc.c ddi_reset
"Start marking: no access generations recorded (pl-proc.c)."
function ddi_reset!(ddi::dirty_def_info)::Nothing
    ddi.count = 0x0000
    ddi.flags = DDI_MARKING
    return nothing
end

# PORT: pl-proc.c ddi_generation_name
# DIVERGES: upstream's body is under `O_DEBUG` (its only callers are `DEBUG(MSG_CGC_...)` calls); a String in place of the
# `buffer_string(s, BUF_DISCARDABLE)` of a 1024-byte stack buffer.
"The text `{g1 g2 ...}` (or `{f-t f-t ...}` once intervals) of a dirty definition's access generations (pl-proc.c)."
function ddi_generation_name(ddi::dirty_def_info)::String
    io = IOBuffer()
    write(io, '{')
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            write(io, i == 1 ? "" : " ", generationName(ddi.access[i]))
        end
    else
        # upstream's index, 0-based, advanced twice per pair
        i = 0
        while i < Int(ddi.count)
            f = ddi.access[i + 1]
            t = ddi.access[i + 2]
            i += 2
            write(io, i == 2 ? "" : " ", generationName(f), "-", generationName(t))
        end
    end
    write(io, '}')
    return String(take!(io))
end

# PORT: pl-proc.c ddi_contains_gen
"True when access generation `access` is already recorded (pl-proc.c)."
function ddi_contains_gen(ddi::dirty_def_info, access::gen_t)::Bool
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if ddi.access[i] == access
                return true
            end
        end
    else
        i = 1
        while i <= Int(ddi.count)
            f = ddi.access[i]
            t = ddi.access[i + 1]
            i += 2
            if access >= f && access <= t
                return true
            end
        end
    end
    return false
end

# PORT: pl-proc.c ddi_to_intervals
"Collapse the recorded generations and `access` into one interval (pl-proc.c)."
function ddi_to_intervals!(ddi::dirty_def_info, access::gen_t)::Nothing
    min = access
    max = access
    for i in 1:Int(ddi.count)
        a = ddi.access[i]
        if a < min
            min = a
        end
        if a > max
            max = a
        end
    end
    ddi.access[1] = min
    ddi.access[2] = max
    ddi.count = 0x0002
    ddi.flags |= DDI_INTERVALS
    return nothing
end

# PORT: pl-proc.c ddi_interval_add_access_gen
"Widen the recorded interval to include `access` (pl-proc.c)."
function ddi_interval_add_access_gen!(ddi::dirty_def_info, access::gen_t)::Nothing
    if access < ddi.access[1]
        ddi.access[1] = access
    end
    if access > ddi.access[2]
        ddi.access[2] = access
    end
    return nothing
end

# PORT: pl-proc.c ddi_add_access_gen
"Record that the predicate is accessed in generation `access`, while marking (pl-proc.c)."
function ddi_add_access_gen!(
    gd::PL_global_data{T}, ddi::dirty_def_info{T}, access::gen_t
)::Nothing where {T}
    if (ddi.flags & DDI_MARKING) != 0
        PL_LOCK(gd, L_CGCGEN)                       # the collector and each thread that enters the predicate add
        try
            ddi_add_access_gen!(ddi, access)
        finally
            PL_UNLOCK(gd, L_CGCGEN)
        end
    end
    return nothing
end

# ORIGINAL (S13PKLOCK4): the body of `ddi_add_access_gen`, apart from its lock: for a record one thread has (`local_add_access_gen`).
"As `ddi_add_access_gen!(gd, ddi, access)`; no other thread may use `ddi`."
function ddi_add_access_gen!(ddi::dirty_def_info, access::gen_t)::Nothing
    if (ddi.flags & DDI_MARKING) != 0
        if !ddi_contains_gen(ddi, access)
            if (ddi.flags & DDI_INTERVALS) == 0
                if ddi.count < PROC_DIRTY_GENS
                    ddi.count += 0x0001
                    ddi.access[ddi.count] = access
                else
                    ddi_to_intervals!(ddi, access)
                end
            else
                ddi_interval_add_access_gen!(ddi, access)
            end
        end
    end
    return nothing
end

# PORT: pl-incl.h GEN_TRMAX
"The last generation of the transaction whose generations contain `g0` (pl-incl.h)."
GEN_TRMAX(g0::gen_t)::gen_t = g0 | (GEN_TRANSACTION_SIZE - gen_t(1))

# PORT: pl-proc.c ddi_is_garbage
# (pl-proc.c:2487-2524 at the pin) `tr_starts` holds the current generation of every transaction that runs (`markPredicatesInEnvironments`).
# DIVERGES: the buffer is a vector, `nothing` upstream's NULL. The method without it is the tests'.
"""
True when erased clause `cl` can be collected: erased at or before the generation clause GC started at, or by a transaction at a generation none of the
running ones (`tr_starts`) is at or before, and invisible in every generation the predicate is accessed in (pl-proc.c).
"""
function ddi_is_garbage(
    ddi::dirty_def_info, start::gen_t, tr_starts::Union{Nothing, Vector{gen_t}}, cl::clause
)::Bool
    @assert (ddi.flags & DDI_MARKING) != 0
    erased = cl.generation_erased
    # SYNC: 10.1.21: a clause erased at `start` is invisible at `start` (GLOBALLY_VISIBLE_CLAUSE())
    if erased > start
        if erased >= GEN_TRANSACTION_BASE && tr_starts !== nothing && !isempty(tr_starts)
            for g0 in tr_starts
                if erased >= g0 && erased < GEN_TRMAX(g0)
                    return false
                end
            end
        else
            return false
        end
    end
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])
                return false
            end
        end
    else
        @assert ddi.count == 2
        f = ddi.access[1]
        t = ddi.access[2]
        if !(cl.generation_erased < f || cl.generation_created > t)
            return false
        end
    end
    return true
end

"`ddi_is_garbage` with no transaction running (pl-proc.c)."
ddi_is_garbage(ddi::dirty_def_info, start::gen_t, cl::clause)::Bool =
    ddi_is_garbage(ddi, start, nothing, cl)

# PORT: pl-proc.c ddi_oldest_generation
"The oldest generation the predicate is accessed in; `GEN_MAX` when none (pl-proc.c)."
function ddi_oldest_generation(ddi::dirty_def_info)::gen_t
    oldest = GEN_MAX
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if ddi.access[i] < oldest
                oldest = ddi.access[i]
            end
        end
    else
        i = 1
        while i <= Int(ddi.count)
            f = ddi.access[i]
            if f < oldest
                oldest = f
            end
            i += 2
        end
    end
    return oldest
end

# PORT: pl-proc.c considerClauseGC
# DIVERGES: (1) `GD->clauses.erased_size`, `GD->clauses.dirty` and `GD->statistics.codes` are kept as upstream keeps them (`ATOMIC_ADD` and
# `ATOMIC_SUB` where a clause is compiled, listed, erased and freed). No line of upstream sets `GD->clauses.dirty` to `(size_t)-1`
# ("already kicked in"); its test is kept: the sum can be there for a moment while two threads add and subtract.
# (2) No `DEBUG(MSG_CGC_CONSIDER, ...)` messages. (3) `cgc_stats` and `cgc_thread_stats` are in src/pl-thread.jl (pl-thread.c).
"""
    considerClauseGC!(gd, ld) -> Bool

Whether clause GC should be started now: too much erased-clause space since the last run, or (at most once every 500 inferences) the
erased clauses a search skipped cost more than marking the stacks and scanning the dirty predicates (pl-proc.c).
"""
function considerClauseGC!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    if gd.clauses_cgc_space_factor > 0
        pending = (gd.clauses_erased_size % UInt) - (gd.clauses_erased_size_last % UInt)   # size_t: wraps
        codesize = (gd.statistics_codes % UInt) * UInt(sizeof(code))
        if pending > codesize ÷ UInt(gd.clauses_cgc_space_factor) &&
            gd.halt_cleaning == CLN_NORMAL
            return true
        end
    end

    if ld.statistics.inferences > ld.clauses_cgc_inferences
        ld.clauses_cgc_inferences = ld.statistics.inferences + 500
        stats = cgc_stats()
        stats.dirty_pred_clauses = gd.clauses_dirty
        stats.dirty_pred_clauses == -1 && return false  # already kicked in
        cgc_thread_stats(ld, stats) || return false
        rgc =
            Float64(stats.erased_skipped) >
            Float64(stats.local_size) * gd.clauses_cgc_stack_factor +
            Float64(stats.dirty_pred_clauses) * gd.clauses_cgc_clause_factor
        return rgc && gd.halt_cleaning == CLN_NORMAL
    end

    return false
end

# PORT: pl-proc.c registerDirtyDefinition
# DIVERGES: the database and the local data are arguments. A caller that has no engine (`nothing`: the tests' database builders, and the
# destruction of a definition by its last owner, which gets none) registers and asks for no collection: the next caller with one does. So does
# a caller whose engine is attached to no database (`ld.GD === nothing`): the signal functions read the collector's record from there.
"Register `def` as having erased clauses, and ask for clause GC when there is enough to collect (pl-proc.c)."
function registerDirtyDefinition!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T}
)::Nothing where {T}
    gd.halt_cleaning == CLN_DATA && return nothing

    if (def.flags & P_DIRTYREG) == 0
        ddi = ddi_new(def)
        PL_LOCK(gd, L_TABLE)
        try
            if get!(gd.procedures_dirty, def, ddi) === ddi
                set(def, P_DIRTYREG)
                ATOMIC_ADD(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))
            end
        finally
            PL_UNLOCK(gd, L_TABLE)
        end
    end
    (ld === nothing || ld.GD === nothing) && return nothing
    if !isSignalledGCThread(ld, SIG_CLAUSE_GC) &&       # already asked for
        !(@atomic gd.clauses_cgc_active) &&             # currently running
        considerClauseGC!(gd, ld)
        signalGCThread(ld, SIG_CLAUSE_GC)
    end
    return nothing
end

"`registerDirtyDefinition!` for a caller without an engine (pl-proc.c)."
registerDirtyDefinition!(gd::PL_global_data{T}, def::Definition{T}) where {T} =
    registerDirtyDefinition!(gd, nothing, def)

# PORT: pl-proc.c unregisterDirtyDefinition
# DIVERGES (here and in `registerDirtyDefinition!`): `GD->procedures.dirty` is a `Dict` under `L_TABLE` where upstream's table is lock-free.
# `L_PREDICATE` may be held by the caller (`abolishProcedure!`, `maybeUnregisterDirtyDefinition!`) and is not recursive, so it cannot serve;
# `L_TABLE` is a leaf: nothing is locked while it is held.
"Forget that `def` has erased clauses (pl-proc.c)."
function unregisterDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}
)::Nothing where {T}
    PL_LOCK(gd, L_TABLE)
    try
        if haskey(gd.procedures_dirty, def)
            delete!(gd.procedures_dirty, def)
            clear(def, P_DIRTYREG)
            ATOMIC_SUB(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))
        end
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    return nothing
end

# PORT: pl-proc.c no_older_goal
# SYNC: 11.1.0 3992b97ba
"Whether no goal `ddi` marked runs at a generation before `def` was last modified (pl-proc.c)."
no_older_goal(def::Definition{T}, ddi::dirty_def_info{T}) where {T} =
    (ddi.flags & DDI_MARKING) != 0 && ddi_oldest_generation(ddi) > def.last_modified

# PORT: pl-proc.c maybeUnregisterDirtyDefinition
# SYNC: 11.1.0 3992b97ba. The generation test is repeated under the lock for the same reason (see (*)): a reload of a static predicate sets
# last_modified and registers the predicate under the lock after it published the new clauses, so we either see the new last_modified, or we
# unregister before the reload registers it again, while it is still reloading. Unregistering it after the reload while a goal runs at an older
# generation would let that goal skip the generation tests and see the new clauses (see is_clean_definition()). A predicate that was registered
# after we reset the marks (ddi_reset!) is not marked in this run: its goals are not known, so it stays registered until the next run.
# A predicate is erased (`P_ERASED`) only by `destroyDefinition!` (PROC6), which nothing calls yet.
"Unregister `def` when clause GC left it no erased clauses; finish destroying an erased predicate (pl-proc.c)."
function maybeUnregisterDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, ddi::dirty_def_info{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0 &&
        ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))
        PL_LOCK(gd, L_PREDICATE)                        # see (*): a race with removeClausesPredicate
        try
            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0 &&
                ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))
                unregisterDirtyDefinition!(gd, def)
            end
        finally
            PL_UNLOCK(gd, L_PREDICATE)
        end
    end
    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)
    return nothing
end

# ── Local clause GC (pl-proc.c, SYNC: 10.1.21) ──────────────────────────────────────────────────────────────
# Only the owner can access the clauses of its thread-local predicates (see `foreignLocalClause`). So, rather than registering such a definition as
# dirty for the global clause GC, which marks the stacks of all threads, the owner reclaims its erased clauses itself: it marks the generations at
# which its own frames and foreign iterations access these definitions and calls `cleanDefinition!` for them.
#
# `registerErasedClauses` counts the erased clauses. If the count reaches the threshold, we signal SIG_CLAUSE_GC, which calls `localClauseGC` at the
# next safe point. As `localClauseGC` walks the clause lists of the dirty definitions and scans the local stack, the next threshold depends on the
# clauses left and the size of the stack. Definitions that are registered globally (P_DIRTYREG), e.g. destroyed ones, are left to the global clause
# GC. So are clauses erased in a transaction: we do not run while a transaction is active.

# PORT: pl-proc.c LOCAL_CGC_MIN
"Erased clauses in thread-local predicates before the first local clause GC, and the least growth before the next (pl-proc.c)."
const LOCAL_CGC_MIN = 1024
# PORT: pl-proc.c LOCAL_CGC_SCAN_RATIO
"Stack words scanned per erased clause (pl-proc.c)."
const LOCAL_CGC_SCAN_RATIO = 16

# PORT: pl-proc.c registerErasedClauses
# DIVERGES: the database and the local data are arguments. A caller without an engine (`nothing`, the tests' database builders) has no count of its
# own: the definition is registered for the global clause GC.
"`n` clauses of `def` were erased: count them for the local clause GC of `ld` or register `def` as dirty (pl-proc.c)."
function registerErasedClauses(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T}, n::Int
)::Nothing where {T}
    if ld !== nothing && (def.flags & P_LOCALISED) != 0 && (def.flags & P_DIRTYREG) == 0
        cl = ld.clauses_local
        cl.threshold == 0 && (cl.threshold = LOCAL_CGC_MIN)
        cl.erased += n
        cl.erased >= cl.threshold && raiseSignal(ld, SIG_CLAUSE_GC)  # handled by cgc_handler()
    else
        registerDirtyDefinition!(gd, ld, def)
    end
    return nothing
end

# PORT: pl-proc.c localClauseGCDue
"Whether the clauses erased in the thread-local predicates of `ld` reached the threshold (pl-proc.c)."
localClauseGCDue(ld::PL_local_data)::Bool =
    ld.clauses_local.threshold != 0 && ld.clauses_local.erased >= ld.clauses_local.threshold

# PORT: pl-proc.c postponeLocalClauseGC
"Postpone local clause GC until as many more clauses are erased as there are now (pl-proc.c)."
function postponeLocalClauseGC(ld::PL_local_data)::Nothing
    ld.clauses_local.threshold = ld.clauses_local.erased * 2
    return nothing
end

# PORT: pl-proc.c local_add_access_gen
# DIVERGES: `is_pointer_like_def` is `is_pointer_like` (src/pl-gc.jl): a Julia reference has no alignment, only the NULL arm remains.
"Record that `def` is accessed at generation `gen` if it is one of `ddis` (pl-proc.c)."
function local_add_access_gen(
    ddis::Dict{Definition{T}, dirty_def_info{T}}, def::Union{Nothing, Definition{T}},
    gen::gen_t
)::Nothing where {T}
    is_pointer_like(def) || return nothing
    ddi = get(ddis, def::Definition{T}, nothing)
    ddi === nothing || ddi_add_access_gen!(ddi, gen)
    return nothing
end

# PORT: pl-proc.c markLocalPredicateAccess
# DIVERGES: walks the live frame records where upstream scans every word of the local stack for a frame, as `markPredicatesInEnvironments!` does.
"Record the generations the frames and the predicate references of `ld` access the definitions of `ddis` at (pl-proc.c)."
function markLocalPredicateAccess(
    ld::PL_local_data{T}, ddis::Dict{Definition{T}, dirty_def_info{T}}
)::Nothing where {T}
    for i in 1:ld.nframes
        fr = ld.frames[i]
        isFrame(fr) && local_add_access_gen(ddis, fr.predicate, generationFrame(fr))
    end

    refs = ld.predicate_references
    for i in 1:(@atomic :monotonic refs.top)
        dref = def_ref(refs, i)
        local_add_access_gen(ddis, dref.predicate, dref.generation)
    end
    return nothing
end

# PORT: pl-proc.c localClauseGC
# DIVERGES: the database is an argument. `active` is cleared by a `finally` (forced, as `cgc_active` of `pl_garbage_collect_clauses!`).
"""
Reclaim the erased clauses of the thread-local predicates of `ld` (pl-proc.c); the number of clauses removed. A definition this thread is walking
(`access.predicate` of its record) is skipped.
"""
function localClauseGC(gd::PL_global_data{T}, ld::PL_local_data{T})::Int where {T}
    cl = ld.clauses_local
    removed = 0
    left = 0
    live = 0
    rcp = Ref(true)

    if ld.transaction.generation != 0 || cl.active
        postponeLocalClauseGC(ld)
        return 0
    end

    ddis = Dict{Definition{T}, dirty_def_info{T}}()     # newHTablePP(16)
    walking = @atomic ld.thread_info.access_predicate
    tid = ld.thread_info.pl_tid
    start = global_generation(gd)

    ch = ld.thread_local_definitions
    while ch !== nothing
        master = ch.definition
        def = master === nothing ? nothing : getProcDefinitionForThread(master, tid)
        if def !== nothing &&
            (def.flags & (P_DIRTYREG | P_ERASED)) == 0 &&
            def.impl_clauses.erased_clauses > 0
            if def === walking
                left += Int(def.impl_clauses.erased_clauses)
            else
                ddi = ddi_new(def)
                ddi_reset!(ddi)
                ddis[def] = ddi
            end
        end
        ch = ch.next
    end

    if !isempty(ddis)
        cl.active = true
        try
            markLocalPredicateAccess(ld, ddis)

            for (def, ddi) in ddis
                removed += cleanDefinition!(gd, ld, def, ddi, start, nothing, rcp)
                left += Int(def.impl_clauses.erased_clauses)
                live += Int(def.impl_clauses.number_of_clauses)
            end
        finally
            cl.active = false
        end

        isempty(cl.lingering) || sync_local_definitions(gd)     # wait for remote walkers
        crefs = copy(cl.lingering)
        empty!(cl.lingering)
        for cref in crefs
            freeClauseRef!(gd, cref, ld)
        end
    end

    words = _usedStackP(ld, :local)                     # usedStack(local)/sizeof(word)
    threshold = max(left * 2, live ÷ 2, words ÷ LOCAL_CGC_SCAN_RATIO, LOCAL_CGC_MIN)
    cl.erased = left
    cl.threshold = left + threshold
    cl.collections += 1
    cl.reclaimed += removed
    return removed                                      # (void)rc: the event hook raised an exception
end

# ORIGINAL: `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, "cgc", 1, PL_CHARS, "start")` of `pl_garbage_collect_clauses`.
"Print the message `cgc(start)`; false when that raised."
function _cgc_message_start(ld::PL_local_data{T})::Bool where {T}
    msg = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    return PL_unify_functor(ld, msg, mk_sym(T, :cgc), 1) && _PL_get_arg(ld, 1, msg, a) &&
           PL_unify_atom(ld, a, mk_sym(T, :start)) &&
           printMessage(ld, :informational, msg)
end

# ORIGINAL: `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, "cgc", 1, PL_FUNCTOR_CHARS, "done", 4, ...)` of `pl_garbage_collect_clauses`.
"Print the message `cgc(done(Removed, Bytes, Pending, Time))`; false when that raised."
function _cgc_message_done(
    ld::PL_local_data{T}, removed::Int, reclaimed::Int, pending::Int, t::Float64
)::Bool where {T}
    msg = PL_new_term_ref(ld)
    done = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    return PL_unify_functor(ld, msg, mk_sym(T, :cgc), 1) &&
           _PL_get_arg(ld, 1, msg, done) &&
           PL_unify_functor(ld, done, mk_sym(T, :done), 4) &&
           _PL_get_arg(ld, 1, done, a) && PL_unify_int64(ld, a, removed) &&
           _PL_get_arg(ld, 2, done, a) && PL_unify_int64(ld, a, reclaimed) &&
           _PL_get_arg(ld, 3, done, a) && PL_unify_int64(ld, a, pending) &&
           _PL_get_arg(ld, 4, done, a) && PL_unify_float(ld, a, t) &&
           printMessage(ld, :informational, msg)
end

# ── Collection of volatile procedures. See "PROCEDURE GC" above ─────────────────────────────────
# SYNC: 11.1.0 ff01f74d8

# PORT: pl-proc.c isPristineStub
# The definition of an abolished procedure may still have lingering data, e.g., old clause indexes. This is normally freed by clause GC, but
# clause GC no longer considers the definition after its clauses are gone. As the collector verifies that no thread references the
# definition, unallocDefinition! may free it.
"Whether `def` is that of a new or abolished procedure (pl-proc.c)."
function isPristineStub(def::Definition)::Bool
    return !_impl_any_defined(def) &&
           (def.flags & ~TRACE_ME) == 0 &&
           def.shared == 1 &&
           LOAD_SEQ_CST(def, Val(:clause_refs)) <= 1 &&
           (def.events === nothing || isempty(def.events.callbacks)) &&
           def.tabling === nothing
end

# ORIGINAL: the walk of upstream's collectors over `ld->predicate_references`.
"Call `f(def)` for the predicates `ld` references by `pushPredicateAccess`."
function for_predicate_references(f::F, ld::PL_local_data{T})::Nothing where {F, T}
    refs = ld.predicate_references
    for i in 1:(@atomic :acquire refs.top)
        block = refs.blocks[MSB(i) + 1]
        block === nothing && continue                   # freed by `free_predicate_references!` meanwhile
        pred = block[i - (1 << MSB(i)) + 1].predicate
        is_pointer_like(pred) && f(pred::Definition{T})
    end
    return nothing
end

# PORT: pl-proc.c keepVolatileProcedure
"Clear PROC_DESTROY of the candidate `c` (pl-proc.c)."
function keepVolatileProcedure(c::Union{Nothing, proc_candidate})::Nothing
    c === nothing || (@atomic c.procedure_.flags &= ~PROC_DESTROY)
    return nothing
end

# PORT: pl-proc.c markVolatileProcedures
# DIVERGES: walks the live frame records where upstream scans every word of the local stack for a frame, as `markPredicatesInEnvironments!`;
# `marking` has the definitions only: the hazard's procedure is a candidate itself, found by its definition.
"Clear PROC_DESTROY for the hazard and for the definitions referenced from the frames of `ld`. The hazard must be scanned first (pl-proc.c)."
function markVolatileProcedures(
    ld::PL_local_data{T}, marking::IdDict{Definition{T}, proc_candidate{T}}
)::Nothing where {T}
    (@atomic ld.magic) == 0 && return nothing           # thread is exiting

    hazard = @atomic ld.volatile_procedure
    hazard === nothing || keepVolatileProcedure(get(marking, hazard.definition, nothing))

    for i in 1:ld.nframes
        fr = ld.frames[i]
        if isFrame(fr)
            def = fr.predicate
            is_pointer_like(def) &&
                keepVolatileProcedure(get(marking, def::Definition{T}, nothing))
        end
    end

    for_predicate_references(ld) do def
        keepVolatileProcedure(get(marking, def, nothing))
    end
    return nothing
end

# PORT: pl-proc.c destroyVolatileProcedure
# DIVERGES: the procedure is not put on a list for reuse (see `code_gc_sync`), as `allocProcedure` of the C takes one from (pl-proc.c:341-353
# at af9e2e7e). Effect: the next procedure of the name is another object. Pinned in test/core_lang/test_s13ruled1_wb.jl.
"Unlink `proc` and release its definition (pl-proc.c)."
function destroyVolatileProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}
)::Nothing where {T}
    def = proc.definition
    m = gd.modules[def.module_]
    f = (def.functor_name, def.arity)

    @assert get(m.procedures, f, nothing) === proc
    delete!(m.procedures, f)                            # deleteHTableWP(m->procedures, f)
    ATOMIC_SUB(m, Val(:code_size), SIZEOF_PROC)
    releaseDefinition!(gd, def, ld)
    return nothing
end

# PORT: pl-proc.c keepReferencedProcedure
"""
After setting PROC_DESTROY, check that no clause refers to `proc` (pl-proc.c). This pairs with `volatileProcedure`, which increments the
references before checking PROC_DESTROY. If we keep it, clear PROC_DESTROY.
"""
function keepReferencedProcedure(proc::procedure)::Bool
    if (@atomic proc.references) > 0
        @atomic proc.flags &= ~PROC_DESTROY
        return true
    end

    return false
end

# PORT: pl-proc.c collectVolatileProcedures
# DIVERGES: the database and the local data are arguments. The engines the host made share a thread record, so they are asked too
# (`_host_engines`, as in `collectFunctors`). No debug message.
"""
    collectVolatileProcedures(gd, ld) -> Int

Collect the volatile procedures nothing refers to (pl-proc.c). Called from `pl_garbage_collect_clauses!` while holding `clauses_cgc_active`, so
procedure GC is part of the clause GC pass. Returns the number of collected procedures.
"""
function collectVolatileProcedures(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Int where {T}
    sync = gd.modules.gc_sync
    gc = gd.modules.gc
    collected = 0
    keep = nothing
    keep_tail = nothing
    marked = proc_candidate{T}[]
    srcfiles = UInt32[]                                 # source files to release

    ((@atomic gc.procedures_candidates) === nothing || !procedureGCEnabled(sync)) &&
        return 0

    lock(sync.procedures_mutex)
    try
        @atomic sync.procedures_created = 0

        marking = IdDict{Definition{T}, proc_candidate{T}}()
        c = takeProcedureCandidates(gc)
        while c !== nothing
            proc = c.procedure_
            flags = @atomic proc.flags
            next = c.next

            if flags & PROC_VOLATILE != 0 &&
                (@atomic proc.references) == 0 &&
                isPristineStub(proc.definition) &&
                (@atomicreplace proc.flags flags => flags | PROC_DESTROY).success &&
                !keepReferencedProcedure(proc)
                marking[proc.definition] = c
                push!(marked, c)
            else
                flags = @atomic proc.flags
                if !(
                    flags & PROC_VOLATILE == 0 &&       # defined or pinned: the candidate goes
                    (@atomicreplace proc.flags flags => flags & ~PROC_CANDIDATE).success
                )
                    keep_tail === nothing && (keep_tail = c)
                    c.next = keep
                    keep = c
                end
            end
            c = next
        end

        if !isempty(marked)
            Threads.atomic_fence()                      # MEMORY_BARRIER()
            markVolatileProcedures(ld, marking)
            forThreadLocalDataUnsuspended(ld, markVolatileProcedures, marking)
            for e in _host_engines(gd)                  # see DIVERGES
                markVolatileProcedures(e, marking)
            end

            for c in Iterators.reverse(marked)          # upstream's list has the last one first
                proc = c.procedure_

                if (@atomic proc.flags) & PROC_DESTROY != 0
                    proc.source_no != 0 && push!(srcfiles, proc.source_no)  # see destroyTemporaryModule()
                    destroyVolatileProcedure(gd, ld, proc)
                    collected += 1
                else
                    keep_tail === nothing && (keep_tail = c)
                    c.next = keep
                    keep = c
                end
            end
        end

        keep === nothing || pushProcedureCandidates(gc, keep, keep_tail::proc_candidate{T})

        sync.procedures_collected += collected
    finally
        unlock(sync.procedures_mutex)
    end
    # may call Prolog; see clearSourceAdmin()
    for no in srcfiles
        releaseSourceFileNo(gd, no)
    end

    return collected
end

# PORT: pl-proc.c purgeProcedureCandidates
"Called by `unallocModule` before it frees the procedures of `m`: remove the candidates of `m` (pl-proc.c)."
function purgeProcedureCandidates(gd::PL_global_data{T}, m::module_t{T})::Nothing where {T}
    gc = gd.modules.gc
    keep = nothing
    keep_tail = nothing

    (@atomic gc.procedures_candidates) === nothing && return nothing

    lock(gd.modules.gc_sync.procedures_mutex)
    try
        c = takeProcedureCandidates(gc)
        while c !== nothing
            next = c.next
            if c.module_ !== m
                keep_tail === nothing && (keep_tail = c)
                c.next = keep
                keep = c
            end
            c = next
        end
        keep === nothing || pushProcedureCandidates(gc, keep, keep_tail::proc_candidate{T})
    finally
        unlock(gd.modules.gc_sync.procedures_mutex)
    end
    return nothing
end

# PORT: pl-proc.c disableProcedureGC
# SYNC 11.0.4: 79a3eb92a
"""
The profile data of a thread refers to definitions. As we cannot see these, procedure GC is disabled while any thread has profile data.
Procedures created or abolished meanwhile are pinned and are never collected (pl-proc.c).
"""
function disableProcedureGC(gd::PL_global_data)::Nothing
    sync = gd.modules.gc_sync
    lock(sync.procedures_mutex)                         # wait for running GC
    @atomic sync.procedures_disabled += 1
    unlock(sync.procedures_mutex)
    return nothing
end

# PORT: pl-proc.c enableProcedureGC
# SYNC 11.0.4: 79a3eb92a
"Take back one `disableProcedureGC` (pl-proc.c)."
function enableProcedureGC(gd::PL_global_data)::Nothing
    sync = gd.modules.gc_sync
    @atomic sync.procedures_disabled -= 1
    return nothing
end

# ORIGINAL (S13JETPKG): the run of `pl_garbage_collect_clauses` between the claim of `cgc_active` and the label `out:`, a function of its own.
"The body of `pl_garbage_collect_clauses!`: false when a message or a listener raised."
function _cgc_run!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    removed = 0
    erased_pending = gd.clauses_erased_size
    t0 = ThreadCPUTime(CPU_USER)
    start_gen = global_generation(gd)
    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0
    tr_starts = gen_t[]                             # initBuffer(&tr_starts)

    # SYNC: 11.1.0 54b16a287; `_membarrier` below comes after this load too, but it does nothing on some systems
    Threads.atomic_fence()                          # MEMORY_BARRIER(): see setTransactionStart()

    if verbose && !_cgc_message_start(ld)
        return false                                # goto out: the caller clears cgc_active
    end

    PL_LOCK(gd, L_TABLE)
    try
        for ddi in values(gd.procedures_dirty)
            ddi_reset!(ddi)                         # see (*)
        end
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    gd.thread_enabled && _membarrier()              # the running engines' stores arrive before they are read
    markPredicatesInEnvironments!(ld, gd, tr_starts)
    forThreadLocalDataUnsuspended(
        ld, (e, starts) -> markPredicatesInEnvironments!(e, gd, starts), tr_starts
    )
    markPredicatesHostEngines(gd, ld, tr_starts)    # DIVERGES: the engines no thread record names (see there)
    rcp = Ref(true)                                 # `&rc` of cleanDefinition()
    PL_LOCK(gd, L_TABLE)
    dirty = try
        collect(gd.procedures_dirty)                # maybeUnregister… deletes entries
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    for (def, ddi) in dirty
        if (def.flags & P_FOREIGN) == 0 && def.impl_clauses.erased_clauses > 0
            removed += cleanDefinition!(gd, ld, def, ddi, start_gen, tr_starts, rcp)
        end
        maybeUnregisterDirtyDefinition!(gd, def, ddi, ld)
    end
    rc = rcp[]
    gcClauseRefs(gd, ld)
    gd.clauses_cgc_count += 1                       # GD->clauses.cgc_count++
    gd.clauses_cgc_reclaimed += removed             # cgc_reclaimed += removed
    gct = ThreadCPUTime(CPU_USER) - t0
    gd.clauses_cgc_time += gct                      # cgc_time += (gct=ThreadCPUTime(CPU_USER) - t0)
    gd.clauses_erased_size_last = gd.clauses_erased_size     # GD->clauses.erased_size_last = GD->clauses.erased_size
    if verbose
        rc = _cgc_message_done(
            ld, removed, erased_pending - gd.clauses_erased_size,
            gd.clauses_erased_size, gct
        )
    end
    return rc
end

# PORT: pl-proc.c pl_garbage_collect_clauses
# (pl-proc.c:2684-2778 at the pin) The label `out:`, where upstream clears `cgc_active`, is a `finally` (DIVERGES, forced: a Julia
# exception in the run would leave it true, and no clause GC would ever run again).
# False when a message or a listener of the `erase` event raised (`cleanDefinition`'s `rcp`); with the messages on, the last one's
# result replaces the listener's, as upstream. `trace_gc` prints `cgc(start)` and `cgc(done(Removed, Bytes, Pending, Time))`.
# DIVERGES: (the counts `cgc_count`, `cgc_reclaimed`, `cgc_time` are kept: `statistics(cgc|cgc_gained|cgc_time, V)`, MISC3; `GD->clauses.erased_size_last` is set from `gd.clauses_erased_size`); the predicates a
# running enumeration accesses are those it registered with `pushPredicateAccessObj!`.
"""
    pl_garbage_collect_clauses!(gd, ld) -> Bool

`garbage_collect_clauses/0`: collect every erased clause no generation in use can see — erased
at or before the generation clause GC started at, and invisible to every enumeration still running (pl-proc.c).
"""
function pl_garbage_collect_clauses!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    rc = true
    gcCodeLevel(gd.modules.gc_sync) == GC_CODE_FALSE && return true     # flag gc_code (SYNC: 11.1.0 ff01f74d8)
    ld.clauses_local.erased != 0 && localClauseGC(gd, ld)   # SYNC: 10.1.21: if ( HAS_LD && LD->clauses.local.erased )
    # DIVERGES: the size of `GD->procedures.dirty` is read under L_TABLE (upstream: without a lock; ours is a `Dict`, DK-8)
    PL_LOCK(gd, L_TABLE)
    ndirty = length(gd.procedures_dirty)
    PL_UNLOCK(gd, L_TABLE)
    if ndirty > 0 &&
        (@atomicreplace gd.clauses_cgc_active false => true).success    # COMPARE_AND_SWAP_INT(&…cgc_active, false, true)
        rc = try
            _cgc_run!(gd, ld)
        finally                                         # out: every way out of the run, as upstream
            try
                collectVolatileProcedures(gd, ld)       # SYNC: 11.1.0 ff01f74d8 77c3148da
                collectVolatileModules(gd, ld)
            finally
                @atomic gd.clauses_cgc_active = false
            end
        end
    elseif (
        (@atomic gd.modules.gc.procedures_candidates) !== nothing ||
        (@atomic gd.modules.gc.modules_candidates) !== nothing
    ) && (@atomicreplace gd.clauses_cgc_active false => true).success
        try
            collectVolatileProcedures(gd, ld)
            collectVolatileModules(gd, ld)
        finally
            @atomic gd.clauses_cgc_active = false
        end
    end
    return rc
end

# PORT: pl-proc.c resetProcedure
# SYNC 11.0.4: 969ea5d59
# (*) A thread may be calling the listeners of the predicate, which may be us if a listener abolishes the predicate. So, we cannot
# destroy the event list here and can only remove its listeners. This requires the lock of the list, which we cannot take while holding
# L_PREDICATE: a listener is called holding the lock of the list. So, we return true and our caller calls `clearEventsProcedure` after
# unlocking the definition. The list is freed with the definition.
# DIVERGES: the method without the database drops the list (no atom table at hand). Upstream's
# `def->impl.any.defined` (the union member overlaying the first clause or the foreign function) is the first clause or
# the foreign function index.
"Reset `proc`'s definition to a pristine one but for `SPY_ME` and `P_DIRTYREG`; `isnew`: drop the indexes at once (pl-proc.c)."
function resetProcedure!(proc::Procedure{T}, isnew::Bool)::Bool where {T}
    return _resetProcedure!(nothing, proc, isnew)
end

# PORT: pl-proc.c resetProcedure
# DIVERGES: the method with the database (TAB1 TB5), see `setDynamicDefinition!`: a wrapped (tabled) predicate is reset by
# `freeCodesDefinition!(gd, ...)`; the method without it asserts that there is none.
"As `resetProcedure!(proc, isnew)`, for a database; true if the caller must call `clearEventsProcedure` (pl-proc.c)."
function resetProcedure!(
    gd::PL_global_data{T}, proc::Procedure{T}, isnew::Bool
)::Bool where {T}
    return _resetProcedure!(gd, proc, isnew)
end

# ORIGINAL (TAB1 TB5): the body of both `resetProcedure!` methods; `gd === nothing` selects the 2-argument `freeCodesDefinition!`.
function _resetProcedure!(
    gd::Union{Nothing, PL_global_data{T}}, proc::Procedure{T}, isnew::Bool
)::Bool where {T}
    def = proc.definition
    events = false
    if (def.flags & P_DYNAMIC) != 0 || !_impl_any_defined(def)
        isnew = true
    end
    if gd !== nothing && (def.flags & P_DIRTYREG) != 0
        ATOMIC_SUB(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))
    end
    userpred = _userpred(def.name)
    flags0 = def.flags
    while true
        flags0 = def.flags
        flags = flags0 ⊻ (flags0 & ~(SPY_ME | P_DIRTYREG))
        if userpred
            flags |= TRACE_ME
        end
        COMPARE_AND_SWAP_UINT64(def, Val(:flags), flags0, flags) && break
    end
    # SYNC 11.0.4: 31c3195e9
    if (flags0 & P_META) != 0
        args = @atomic :acquire def.impl_clauses.args   # see mode_arg_is_unbound()
        if args !== nothing
            for arg in args
                arg.meta = 0x00
            end
        end
    end
    def.impl_clauses.number_of_clauses = 0x00000000
    if gd === nothing                                   # (no atom table at hand: the names' and closures' atoms stay registered)
        def.events = nothing
    elseif def.events !== nothing                       # see (*)
        events = true
    end
    def.tabling === nothing || tbl_reset_tabling_attributes!(def)   # if ( def->tabling ) tbl_reset_tabling_attributes(def)
    deleteIndexes!(def, def.impl_clauses, isnew, gd)
    if gd === nothing
        freeCodesDefinition!(def, !isnew)
    else
        freeCodesDefinition!(gd, def, !isnew)
    end
    return events
end

# PORT: pl-proc.c clearEventsProcedure
# SYNC 11.0.4: 969ea5d59
"Remove the listeners of `def` that `resetProcedure!` left. Called after unlocking `def` (pl-proc.c)."
function clearEventsProcedure(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    list = def.events
    list === nothing || clear_event_list(ld, list)

    return nothing
end

# PORT: pl-proc.c setLastErased
# SYNC: 11.1.0 bc07dc370
"""
    setLastErased(def, egen)

`def.last_erased` is the latest generation at which a clause of `def` was erased (pl-proc.c). A goal of this generation or later sees no erased
clause. A goal that finds no clauses that are not erased uses this to decide that it has no clauses at all, see `no_visible_clause`. Therefore
the functions that erase a clause call `setLastErased` while they hold the predicate lock and before they update the clause counts of the
predicate and its indexes. They increment the number of erased clauses before they decrement the number of clauses, with a release barrier in
between, so a goal that reads the decremented number of clauses also reads the erased clauses and `def.last_erased`. A clause that is erased
inside a transaction is not included: it was created in this transaction and goals outside the transaction cannot see it.
"""
@inline function setLastErased(def::Definition, egen::gen_t)::Nothing
    egen < GEN_MAX && egen > def.last_erased && (def.last_erased = egen)
    return nothing
end

# PORT: pl-proc.c removeClausesPredicate
# MT: Caller must hold L_PREDICATE
# (*) SYNC: 11.1.0 5f35f036a. The supervisors of static predicates with one or two clauses (S_TRUSTME, S_LIST) embed their clauses and run them
# without checking whether they are visible. A goal of a generation in which one of these clauses is erased must not run it. Therefore, the
# supervisor is reset to S_VIRGIN before the generation that erases them is published: a goal in that generation, which reads its predicate's
# codes after reading the generation (see setGenerationFrame()), finds S_VIRGIN and creates a supervisor without them.
# (pl-proc.c:1568-1633 at the pin) The marking runs under `L_GENERATION` as upstream's; the region is a try/finally (DIVERGES,
# forced: a Julia exception inside it would leave the C lock held; path to close: none needed, the C cannot raise there).
# At the final cleanup (`CLN_DATA`) the clauses are released at once and the list is emptied; the answer is 0, as upstream.
# DIVERGES: `registerRetracted` is empty in a release build; the database `gd` is an argument.
"Mark every clause of `def` that comes from source file `sfindex` (0: any) erased; the number marked (pl-proc.c)."
function removeClausesPredicate!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T},
    sfindex::Integer, fromfile::Bool
)::Int where {T}
    (def.flags & P_THREAD_LOCAL) != 0 && return 0
    # before goals can see the erasure (SYNC: 11.1.0 3992b97ba)
    if (def.flags & P_DYNAMIC) == 0 && def.impl_clauses.number_of_clauses != 0
        registerDirtyDefinition!(gd, ld, def)
    end
    deleted = 0
    memory = 0
    if gd.halt_cleaning == CLN_DATA                     # final cleanup (pl-proc.c:1620-1630)
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            next = c.next
            ATOMIC_OR(cl, Val(:flags), CL_ERASED)
            freeClauseRef!(gd, c, ld)
            c = next
        end
        def.impl_clauses.first_clause = nothing
        def.impl_clauses.last_clause = nothing
        return deleted
    end
    waitIndexFills(gd, def)
    PL_LOCK(gd, L_GENERATION)
    try
        update = global_generation(gd) + 1
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            next = c.next
            if (sfindex == 0 || sfindex == cl.owner_no) &&
                (!fromfile || cl.line_no > 0) &&
                (cl.flags & CL_ERASED) == 0
                ATOMIC_OR(cl, Val(:flags), CL_ERASED)
                cl.generation_erased = update
                setLastErased(def, update)
                deleted += 1
                memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
                def.impl_clauses.erased_clauses += 1
                MEMORY_RELEASE()                        # see setLastErased()
                def.impl_clauses.number_of_clauses -= 0x00000001
                if (cl.flags & UNIT_CLAUSE) == 0
                    def.impl_clauses.number_of_rules -= 0x00000001
                end
                deleteActiveClauseFromIndexes!(gd, def, cl)
            end
            c = next
        end
        if deleted > 0 && (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0
            freeCodesDefinition!(gd, def, true)         # see (*)
        end
        @atomic :release gd._generation = update        # MEMORY_RELEASE(); GD->_generation = update
    finally
        PL_UNLOCK(gd, L_GENERATION)
    end
    if deleted > 0
        def.module_ == 0 || ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), memory)    # if ( def->module )
        ATOMIC_ADD(gd, Val(:clauses_erased), deleted)
        ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)
        (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), deleted)
        registerErasedClauses(gd, ld, def, deleted)     # SYNC: 10.1.21
    end
    return deleted
end

"`removeClausesPredicate!` for a caller without an engine: no collection is asked for (pl-proc.c)."
removeClausesPredicate!(
    gd::PL_global_data{T}, def::Definition{T}, sfindex::Integer, fromfile::Bool
) where {T} = removeClausesPredicate!(gd, nothing, def, sfindex, fromfile)

# PORT: pl-proc.c reconsultFinalizePredicate
# (swipl-devel 18168e62, src/pl-proc.c:1914-1976)
# SYNC: 11.1.0 5f35f036a 3992b97ba bc07dc370 fa69b38e5
# SYNC 11.0.4: 62bb4a49b
# The marking runs under `L_PREDICATE` and `L_GENERATION`, a try/finally as `removeClausesPredicate!` (DIVERGES, forced, named there).
# The break-points of an erased clause are cleared (pl-proc.c:1938). DIVERGES: the events of that are delayed here until both locks are
# free, where upstream relies on its caller (`endReconsult` delays, `flush_procedure` does not): a listener that changes the database takes
# the same lock, which is not recursive. The result is ignored, as upstream.
# DIVERGES: no `acquire_def`/`release_def` (see `acquire_def`), no debug messages; `registerRetracted` is empty in a release build; the database
# and the local data are arguments (`setLastModifiedPredicate!` takes `ld`).
"Finalize a reloaded predicate: the clauses the reload left at its magic generation are erased and the new ones created, at one new generation (pl-proc.c)."
function reconsultFinalizePredicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, rl::sf_reload{T}, def::Definition{T},
    r::p_reload{T}
)::Nothing where {T}
    if (r.flags & P_MODIFIED) != 0
        deleted = 0
        memory = 0
        added = 0
        was_dirty = false

        delayEvents(ld)
        PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)
        update = gen_t(0)
        try
            waitIndexFills(gd, def)
            PL_LOCK(gd, L_GENERATION)
            try
                update = global_generation(gd) + gen_t(1)
                cref = def.impl_clauses.first_clause
                while cref !== nothing
                    cl = cref.clause::Clause{T}

                    if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0
                        ATOMIC_OR(cl, Val(:flags), CL_ERASED)
                        cl.generation_erased = update
                        setLastErased(def, update)
                        deleted += 1
                        memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
                        def.impl_clauses.erased_clauses += 1
                        MEMORY_RELEASE()                    # see setLastErased()
                        def.impl_clauses.number_of_clauses -= 0x00000001
                        if (cl.flags & UNIT_CLAUSE) == 0
                            def.impl_clauses.number_of_rules -= 0x00000001
                        end
                        deleteActiveClauseFromIndexes!(gd, def, cl)
                        clearBreakPointsClause(gd, ld, cl)  # (void)rc
                    elseif cl.generation_created == rl.reload_gen
                        cl.generation_created = update
                        added += 1
                    end
                    cref = cref.next
                end
                if deleted != 0 && (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0
                    freeCodesDefinition!(gd, def, true)     # see removeClausesPredicate!
                end
                @atomic :release gd._generation = update    # MEMORY_RELEASE(); GD->_generation = update
            finally
                PL_UNLOCK(gd, L_GENERATION)
            end
            was_dirty = (def.flags & P_DIRTYREG) != 0
            if added != 0 || deleted != 0                   # see maybeUnregisterDirtyDefinition!
                def.last_modified = update
                registerDirtyDefinition!(gd, ld, def)
            end
        finally
            PL_UNLOCK(gd, L_PREDICATE)                      # UNLOCKDEF(def)
            sendDelayedEvents(gd, ld, true)
        end

        if added != 0 || deleted != 0
            flags = UInt32(0)
            added != 0 && (flags |= TWF_ASSERT)
            deleted != 0 && (flags |= TWF_RETRACT)
            setLastModifiedPredicate!(gd, ld, def, update, flags)
        end

        if deleted != 0
            ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), memory)    # ATOMIC_SUB(&def->module->code_size, memory)
            ATOMIC_ADD(gd, Val(:clauses_erased), deleted)
            ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)
            was_dirty && ATOMIC_SUB(gd, Val(:clauses_dirty), deleted)
        end
        if added != 0 && deleted == 0 && !isSignalledGCThread(ld, SIG_CLAUSE_GC)
            signalGCThread(ld, SIG_CLAUSE_GC)               # to unregister it soon
        end
    end
    clear(def, P_RELOADING)                                 # also if nothing changed
    return nothing
end

# PORT: pl-proc.c abolishProcedure
# DIVERGES: `LOCKDEF` is a try/finally; the fresh
# definition of an imported link has `shared` 1, as upstream's `newDefinition` (b94d7de5; it was 0, a definition another
# module imported then lost its sharer's count); `proc`'s module is given as `m`.
"Abolish `proc` of module `m`: an imported link is removed, a foreign predicate made normal, else its clauses erased (pl-proc.c)."
function abolishProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, m::module_t{T}
)::Bool where {T}
    def = proc.definition
    thread_local_ = candidate = events = false
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1523-1551)
    try
        def = proc.definition                               # another thread may have changed it (SYNC 11.0.4: 4c32dfac5)
        if def.module_ != m.index                           # imported predicate; remove link
            ndef = newDefinition(def.name, def.arity, m, true)
            proc.definition = ndef
            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))
            resetProcedure!(gd, proc, true)
            if unshareDefinition(def) == 0                  # odef: nothing shares the link's old definition any more
                lingerDefinition(gd, def)
            end
        elseif (def.flags & P_FOREIGN) != 0                 # foreign: make normal
            def.impl_clauses.first_clause = nothing
            def.impl_clauses.last_clause = nothing
            def.impl_foreign_function = 0                   # (the union member of `first_clause`)
            events = resetProcedure!(gd, proc, true)
        elseif (def.flags & P_THREAD_LOCAL) != 0
            thread_local_ = true                        # UNLOCKDEF(def), then the error (below)
        else                                                # normal Prolog procedure
            removeClausesPredicate!(gd, ld, def, 0, false)
            _setDynamicDefinition!(gd, def, false, ld) # setDynamicDefinition_unlocked(def, false): the lock is held
            events = resetProcedure!(gd, proc, false)
        end
        thread_local_ || (candidate = abolishedProcedure(gd, proc))     # serialized by LOCKDEF() (SYNC: 11.1.0 ff01f74d8)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    thread_local_ && return PL_error(
        ld, ERR_PERMISSION_PROC, mk_sym(T, :modify), mk_sym(T, :thread_local_procedure),
        proc
    )
    events && clearEventsProcedure(ld, def)             # SYNC 11.0.4: 969ea5d59
    candidate && considerProcedureGC(gd, ld)            # may start the gc thread
    return true
end

# PORT: pl-proc.c abolishThreadLocalProcedure
# SYNC 11.0.4: 029dff8fd
# DIVERGES: the database is an argument; `LOCKDEF` is a try/finally; the
# vector of local definitions does not linger (see `destroyOwnLocalDefinition`).
"""
`'\$destroy_module'/1` for a thread-local predicate defined in a temporary module (pl-proc.c). Its clauses are in the local definitions of the
threads that used it. A thread uses its local definition without locking, so only the owner can destroy it. We therefore only abolish the
predicate if no other thread or engine has a local definition and return false otherwise. The predicate then remains and so does the module.

We destroy our own local definition as when our thread exits: clause GC reclaims its clauses, and a reference to one of them acts as a
reference to an erased clause. The global definition becomes a normal undefined predicate, which procedure and module GC reclaim. A thread
that is about to use the predicate either comes before, in which case we find its local definition, or after, in which case it uses the global
definition (see `localDefinition`).

If `unpin` is true, we also drop the pin of the procedure. As it has no clauses, this is simpler than `unpinProcedure`, which we cannot call as
it takes the lock of the definition.
"""
function abolishThreadLocalProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, m::module_t{T},
    unpin::Bool
)::Bool where {T}
    def = proc.definition
    tid = ld.thread_info.pl_tid
    local_def = nothing
    events = candidate = false

    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)
    try
        if def.module_ != m.index ||
            (def.flags & P_THREAD_LOCAL) == 0 ||
            !onlyOwnLocalDefinition(def, tid)
            return false
        end

        ldefs = def.local_::local_definitions{definition{T}}
        local_def = getProcDefinitionForThread(def, tid)
        if local_def !== nothing
            idx = MSB(tid)
            block = (@atomic :acquire ldefs.blocks[idx + 1].v)::Vector{
                Union{Nothing, definition{T}}
            }
            block[tid - (1 << idx) + 1] = nothing       # ldefs->blocks[MSB(tid)][tid] = NULL
        end
        freeCodesDefinition!(gd, def, true, ld)
        clear(def, P_THREAD_LOCAL)
        MEMORY_RELEASE()                                # see localDefinition()
        def.local_ = nothing                            # is impl.clauses.first_clause
        events = resetProcedure!(gd, proc, true)
        unpin && (@atomic proc.flags &= ~PROC_PINNED)   # no clauses: see unpinProcedure()
        candidate = abolishedProcedure(gd, proc)        # serialized by LOCKDEF()
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end

    local_def === nothing || destroyOwnLocalDefinition(gd, ld, def, local_def)
    events && clearEventsProcedure(ld, def)             # SYNC 11.0.4: 969ea5d59
    candidate && considerProcedureGC(gd, ld)            # may start the gc thread

    return true
end

# PORT: pl-proc.c retract as pl_retract
# DIVERGES: the predicate is given (no module lookup); `retract(Head)` only — its body is `true`, so
# only facts answer (a rule's body is V9's `decompile`); an SSU clause is no fact, so it never answers
# (upstream's `CLAUSE_SSU_FLAGS` test, a bare head's flags being `UNIT_CLAUSE`; since SSU1) — so the clause is
# unified by its head (`decompileHead!`; upstream `decompile`, whose body side is `true` here). Each
# answer — the retracted clause — is a call of `sink(clause)::Bool` (false to cut) with the bindings
# in place in `ld`, undone when it returns: SWI's foreign frame is rewound after a failed attempt and
# its bindings are undone by backtracking after an answer.
"""
    pl_retract!(gd, ld, def, head, sink)

`retract/1` on dynamic predicate `def` with argument head `head` (pl-proc.c). In the generation
it starts in, unify `head` with each clause in turn; retract each that unifies and call
`sink(clause)` while the bindings hold. A clause someone else retracted first is skipped, and the
enumeration moves to the current generation.
"""
function pl_retract!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t, sink::S
)::Nothing where {T, S}
    if (def.flags & P_FOREIGN) != 0
        error("retract/1: permission_error(modify, static_procedure)")
    end
    if (def.flags & P_DYNAMIC) == 0
        if def.impl_clauses.number_of_clauses > 0       # isDefinedProcedure(proc)
            error("retract/1: permission_error(modify, static_procedure)")
        end
        set(def, P_DYNAMIC)                          # setDynamicDefinition(def, true)
        return nothing                                  # no clauses
    end
    dref = pushPredicateAccessObj!(ld, gd, def)
    dref.predicate === nothing && return nothing            # return false, with the error pending
    popped = false
    try
        gen = dref.generation                           # setGenerationFrameVal()
        chp = ClauseChoice{T}(nothing, word(0))
        cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
        first_call = true                               # CTX_CNTRL == FRG_FIRST_CALL
        while cref !== nothing
            clause = cref.clause::Clause{T}
            m = Mark(ld)                                # PL_open_foreign_frame()
            try
                # retract(Head) is retract((Head :- true)): a rule's body is not `true`
                if (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
                    if retractClauseDefinition!(gd, ld, def, clause, true) || !first_call
                        if chp.cref === nothing         # deterministic last one
                            popPredicateAccess!(ld, def)
                            popped = true
                            sink(clause)
                            return nothing
                        end
                        sink(clause) || return nothing  # FRG_CUTTED
                        first_call = false              # FRG_REDO
                    else
                        gen = setGenerationFrame(gd, ld, def)
                    end
                end
                ld.exception_term != 0 && return nothing   # if ( PL_exception(0) ) break
            finally
                Undo!(ld, m)                            # PL_rewind_foreign_frame(fid)
            end
            cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)
        end
    finally
        popped || popPredicateAccess!(ld, def)
    end
    return nothing
end

# PORT: pl-proc.c allVars
# DIVERGES: on the cells — distinct unbound argument cells after `_deref_loc`, a set of positions
# where upstream marks each variable and unmarks them after; a head that is not a compound (an
# atom) has no argument, so `true`.
"True when every argument of the head term reference `head` is a distinct unbound variable (pl-proc.c)."
function allVars(ld::PL_local_data{T}, head::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(head + 1))
    (k == DU_WORD && _is_gcompound(w)) || return true
    q = valPtr(w)
    seen = Set{Int}()
    for i in 1:arityFunctor(ld.functors, ld.gstack[q])
        ka, _, p = _deref_loc(ld, q + i)
        if ka != DU_CELL || p in seen
            return false
        end
        push!(seen, p)
    end
    return true
end

# PORT: pl-proc.c retractall as pl_retractall
# SYNC 11.0.4: 62c659eb8
# DIVERGES: the predicate is given (no module lookup). The update events are upstream's: `start` before, `end` after, unless an exception
# stopped it, before the predicate is released. A clause is unified by its
# head (`decompileHead!`) and the bindings are undone before the next (`PL_rewind_foreign_frame`; a foreign frame since the constraints of the
# head's variables run Prolog, SYNC: 11.1.0 bf84a5eca). `proc` is the procedure `retractall/1` holds a counted reference to, released where
# upstream releases it (SYNC: 11.1.0 ff01f74d8); `nothing` for a caller that has none.
"""
    pl_retractall!(gd, ld, def, head, proc=nothing) -> Bool

`retractall/1` on predicate `def` (pl-proc.c): retract every clause visible in the generation it
starts in whose head unifies with `head` — all of them, without unifying, when every argument of
`head` is a distinct variable. Leaves no binding behind when it succeeds. `false` when an exception is
pending (an occurs-check error from a head), which stops it: the bindings of that head are then still in
place, as in the C, and the caller undoes them.
"""
function pl_retractall!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t,
    proc::Union{Nothing, Procedure{T}}=nothing
)::Bool where {T}
    if (def.flags & P_FOREIGN) != 0
        error("retractall/1: permission_error(modify, static_procedure)")
    end
    if (def.flags & P_DYNAMIC) == 0
        if def.impl_clauses.number_of_clauses > 0       # isDefinedProcedure(proc)
            error("retractall/1: permission_error(modify, static_procedure)")
        end
        set(def, P_DYNAMIC)                          # setDynamicDefinition(def, true)
        return true                                     # nothing to retract
    end
    started = try
        def.events === nothing || retractall_event(gd, ld, def, head, :start)
    catch                                               # a Julia error: see `_held_update_event`
        proc === nothing || releaseProcedureRef(proc)
        rethrow()
    end
    if !started   # retractall_event(def, thehead, FUNCTOR_start1)
        proc === nothing || releaseProcedureRef(proc)
        return false
    end
    dref = pushPredicateAccessObj!(ld, gd, def)
    proc === nothing || releaseProcedureRef(proc)       # def is now accessed (or there is no access: the same release)
    dref.predicate === nothing && return false              # if ( !(dref=pushPredicateAccessObj(def)) ) return false
    allvars = allVars(ld, head)
    rc = true
    try
        gen = dref.generation
        if allvars
            cref = def.impl_clauses.first_clause
            while cref !== nothing
                cl = cref.clause::Clause{T}
                if visibleClauseCNT(ld, cl, gen)
                    if !retractClauseDefinition!(gd, ld, def, cl, true)
                        ld.exception_term != 0 && break    # if ( PL_exception(0) ) break
                    end
                end
                cref = cref.next
            end
            rc = ld.exception_term == 0                 # ignore plain failures, keep an exception
        else
            chp = ClauseChoice{T}(nothing, word(0))
            cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
            fid = PL_open_foreign_frame(ld)
            fid == 0 && return false
            while cref !== nothing
                cl = cref.clause::Clause{T}
                if decompileHead!(ld, cl, head) && CONSTRAINTS_HOLD(ld)
                    if !retractClauseDefinition!(gd, ld, def, cl, true) &&
                        ld.exception_term != 0
                        rc = false                      # rc = retractClauseDefinition(...); if ( PL_exception(0) ) break
                        break
                    end
                elseif ld.exception_term != 0
                    rc = false                          # rc = false; break
                    break
                end

                PL_rewind_foreign_frame(ld, fid)
                chp.cref === nothing && break           # this was the last candidate
                cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)
            end
            PL_close_foreign_frame(ld, fid)
        end
        if rc && def.events !== nothing                 # before we release `def` (SYNC 11.0.4: 488b4c5be)
            rc = retractall_event(gd, ld, def, head, :end)  # rc = retractall_event(def, thehead, FUNCTOR_end1)
        end
    finally
        popPredicateAccess!(ld, def)
    end
    return rc
end

# PORT: pl-proc.h mode_arg_is_unbound
"True when argument `arg0` (0-based) of `def` has mode `-` (pl-proc.h)."
mode_arg_is_unbound(def::definition, arg0::Int)::Bool =
    ((@atomic :acquire def.impl_clauses.args)::Vector{arg_info})[arg0 + 1].meta == MA_VAR

# ── defining a predicate from a file (pl-proc.c), since R1f ─────────────────────────────────────

# PORT: pl-proc.c overruleImportedProcedure
# DIVERGES: the database `gd` is an argument; a module is an index into its table. A weak (implicit) import is overruled as
# upstream does (pl-proc.c:515-529): the `ignored_weak_import` warning under the flag `warn_override_implicit_import`, then
# `abolishProcedure!` of the link in `target`; `'$import'(PI, weak)` (MOD5a, pl-modul.jl `import_`) makes a weak import and reaches it.
"""
May `target` define `proc` — its own, or an import it may overrule (pl-proc.c)? Raises
`permission_error(redefine, built_in_procedure | imported_procedure, PI)` when not.
"""
function overruleImportedProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, target::module_t{T}
)::Bool where {T}
    def = proc.definition                   # we do *not* want a thread-local version
    if (def.flags & P_AUTOLOAD) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure),
            proc
        )
    end
    def.module_ == target.index && return true
    if (gd.modules[def.module_].flags & M_SYSTEM) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :built_in_procedure),
            proc
        )
    elseif (@atomic proc.flags) & PROC_WEAK != 0
        if truePrologFlag(ld, PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)
            pi = PL_new_term_ref(ld)
            pi == 0 && return false
            unify_definition(gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY) ||
                return false                        # PL_unify_predicate(pi, proc, GP_NAMEARITY)
            printMessage(
                ld, :warning,
                _message_term(ld, :ignored_weak_import, _err_atom(ld, target.atom), pi)
            ) || return false
        end
        return abolishProcedure!(gd, ld, proc, target)
    end
    return PL_error(
        ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure), proc
    )
end

# `Name/Arity` of `def` in a new term reference, as `PL_unify_term`'s `_PL_PREDICATE_INDICATOR` makes it
# (`unify_definition`, GP_HIDESYSTEM; on the cells since f3b-4).
function _redefine_indicator(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::term_t where {T}
    t = PL_new_term_ref(ld)
    t == 0 && return 0
    unify_definition(gd, ld, MODULE_user(gd), t, def, 0, GP_HIDESYSTEM | GP_NAMEARITY)
    return t
end


# PORT: pl-proc.c redefineProcedure
# DIVERGES: the database `gd` is an argument; the warnings go to `printMessage`. A definition another file — or C — made is abolished (`abolishProcedure!`: a second file defining a
# predicate, a foreign predicate redefined) after its warning; for a thread-local predicate that is the
# `thread_local_procedure` permission error of abolishProcedure (since LB2, now by `abolishProcedure!` itself).
"""
`proc` is about to get a clause from the source file `sf`, which owns the definition: warn of a
discontiguous predicate or a redefinition, as the style checks ask (pl-proc.c). True to go on.
"""
function redefineProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, sf::SourceFile{T},
    suppress::Int
)::Bool where {T}
    def = proc.definition

    if (def.flags & P_FOREIGN) != 0
        # first call printMessage() so we can provide info about the old definition
        printMessage(                               # PL_FUNCTOR_CHARS, "redefined_procedure", 2,
            ld, :warning,                           #   PL_CHARS, "foreign", _PL_PREDICATE_INDICATOR
            _message_term(
                ld, :redefined_procedure, _err_atom(ld, mk_sym(T, :foreign)),
                _redefine_indicator(gd, ld, def)
            )
        ) || return false
        # ... then abolish
        return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])
    elseif (def.flags & P_MULTIFILE) == 0
        def = getLocalProcDefinition(gd, ld, def)   # the calling thread's instance (THR-T15): its definition has P_THREAD_LOCAL cleared (pl-proc.c:8102)
        first = hasClausesDefinition(gd, def)
        first === nothing && return true            # (*) see above

        cl = first.clause::Clause{T}
        if cl.owner_no == sf.index
            sf.reload !== nothing && !reloadHasClauses(sf, proc) && return true      # (**) see above
            if ((ld.debugstatus_styleCheck & ~suppress) & DISCONTIGUOUS_STYLE) != 0 &&
                (def.flags & P_DISCONTIGUOUS) == 0 && sf.current_procedure !== nothing
                cur = (sf.current_procedure::Procedure{T}).definition
                printMessage(                       # PL_FUNCTOR_CHARS, "discontiguous", 2,
                    ld, :warning,                   #   _PL_PREDICATE_INDICATOR ×2
                    _message_term(
                        ld, :discontiguous, _redefine_indicator(gd, ld, def),
                        _redefine_indicator(gd, ld, cur)
                    )
                ) || return false
            end
        elseif !hasProcedureSourceFile(sf, proc)
            printMessage(                           # PL_FUNCTOR_CHARS, "redefined_procedure", 2,
                ld, :warning,                       #   PL_CHARS, "static", _PL_PREDICATE_INDICATOR
                _message_term(
                    ld, :redefined_procedure, _err_atom(ld, mk_sym(T, :static)),
                    _redefine_indicator(gd, ld, def)
                )
            ) || return false
            # again, _after_ the printMessage()
            # pl-proc.c:4014 (`ison(def, P_THREAD_LOCAL)` -> ERR_MODIFY_THREAD_LOCAL_PROC) is dead upstream: `def` is the local
            # definition there, which has P_THREAD_LOCAL cleared (pl-proc.c:8102); measured on swipl 10.1.19: the warning
            # `Redefined static procedure`, then abolishProcedure()'s permission_error (pl-proc.c:1537), here `abolishProcedure!`'s.
            return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])
        end
    end
    return true
end

# PORT: pl-proc.c remoduleClause as remoduleClause!
# (pl-proc.c:4081-4122 at the pin 18168e62)
# DIVERGES: the database `gd` is an argument and the modules are `module_t`s. A procedure operand is the index of the procedure in
# `clause.procedures` (not the pointer), so the entry at that index is replaced; two operands that share an index are then both
# the procedure of the new module, as each of upstream's two words is. A module operand is the module's index.
"""
    remoduleClause!(gd, clause, old, new)

Move the body of `clause` from module `old` to `new` (pl-proc.c): every procedure called after `I_ENTER` whose predicate is not
`system`'s is looked up again, by its functor, in `new`, and every module operand naming `old` names `new`.
"""
function remoduleClause!(
    gd::PL_global_data{T}, clause::Clause{T}, old::module_t{T}, new::module_t{T}
)::Nothing where {T}
    (clause.flags & UNIT_CLAUSE) != 0 && return nothing
    system = MODULE_system(gd).index
    codes = clause.codes
    in_body = false
    pc = 1
    while pc <= length(codes)                           # for( ; PC < end; PC = stepPC(PC) )
        PC = Code(clause, pc)
        op = fetchop(gd, PC)                     # fetchop(PC)
        if in_body
            info = codeTable(op)
            an = 0
            while an < 4 && info.argtype[an + 1] != 0   # for(an=0; ats[an]; an++)
                k = info.argtype[an + 1]
                an += 1
                if k == CA1_PROC || k == CA1_LPROC
                    i = Int(codes[pc + an])
                    def = clause.procedures[i].definition
                    if def.module_ != system
                        clause.procedures[i] = lookupProcedure(def.name, def.arity, new)
                    end
                elseif k == CA1_MODULE
                    Int(codes[pc + an]) == old.index && (codes[pc + an] = code(new.index))
                end
            end
        elseif op == I_ENTER
            in_body = true
        end
        pc = stepPC(gd, PC).pc
    end
    return nothing
end

# PORT: pl-proc.c copy_predicate_clauses as pl_copy_predicate_clauses2_va
# (PRED_IMPL("copy_predicate_clauses", 2, copy_predicate_clauses, PL_FA_TRANSPARENT), pl-proc.c:4124-4184 at the pin 18168e62)
# SYNC 11.0.4: 1c573f218 389c44ade
# DIVERGES: the database is `_query_gd(ld)`. No `enterDefinition` (a no-op upstream); no `tr_erased_no` (see `clause`). The statements follow
# upstream's one by one.
"`copy_predicate_clauses(:From, :To)` (pl-proc.c): add a copy of every visible clause of From to the dynamic predicate To; det."
function pl_copy_predicate_clauses2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1

    from = get_procedure(gd, ld, A1, GP_NAMEARITY | GP_RESOLVE)
    from === nothing && return FFALSE
    if !isDefinedProcedure(gd, from)
        # may link From to an imported definition
        trapUndefined(gd, ld, getProcDefinition(gd, ld, from))
    end
    def = getProcDefinition(gd, ld, from)
    generation = global_generation(gd)                  # take a consistent snapshot

    if (def.flags & P_FOREIGN) != 0
        PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :access), mk_sym(T, :private_procedure), from
        )
        return FFALSE
    end

    to = get_procedure(gd, ld, A2, GP_NAMEARITY | GP_CREATE)
    to === nothing && return FFALSE

    copy_def = getProcDefinition(gd, ld, to)
    if (copy_def.flags & P_FOREIGN) != 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, to)
        return FFALSE
    end
    if (copy_def.flags & P_DYNAMIC) == 0
        if isDefinedProcedure(gd, to)
            PL_error(ld, ERR_MODIFY_STATIC_PROC, to)
            return FFALSE
        end
        setDynamicDefinition!(gd, copy_def, true) || return FFALSE
    end

    # (*) We must not add the copy while we walk the clauses of `def`: assertDefinition_() announces that it accesses the target predicate, after
    # which we no longer announce `def`. So we first copy the clauses and add the copies after we are done with `def`. A copy is not (yet) erased,
    # referenced or counted in its predicate.
    copies = Clause{T}[]
    acquire_def(ld, def)
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        cl = cref.clause::Clause{T}

        if visibleClause(ld, cl, generation)
            copy_cl = dupClause(gd, cl)

            copy_cl.flags &= ~(CL_DEF_REF | CL_ERASED | DBREF_CLAUSE | DBREF_ERASED_CLAUSE)
            copy_cl.references = 0
            countNewClause(gd, copy_cl)
            copy_cl.predicate = copy_def
            if def.module_ != copy_def.module_
                remoduleClause!(
                    gd, copy_cl, gd.modules[def.module_], gd.modules[copy_def.module_]
                )
            end
            forAtomsAndFunctorsInClause(                # SYNC: 10.1.21; 11.1.0 ff01f74d8, 77c3148da
                a -> if (copy_def.flags & P_LOCALISED) != 0
                    register_local_atom_clause(a, gd)
                else
                    register_atom_clause(a, gd, ld)
                end, gd, copy_cl,
                f -> acquireFunctor(gd.functors, f), ld, acquireProcedureRef,
                m -> acquireModulePtr(gd, m)
            )
            push!(copies, copy_cl)                      # see (*)
        end
        cref = cref.next
    end
    release_def(ld)

    rc = true
    for copy_cl in copies
        if rc
            ATOMIC_ADD(                                 # see retract_clause()
                gd.modules[copy_def.module_], Val(:code_size),
                8 * (sizeofClause(length(copy_cl.codes)) + SIZEOF_CREF_CLAUSE)
            )
            rc = assertProcedure!(gd, ld, to, copy_cl, CL_END) !== nothing
        else
            freeClause!(gd, copy_cl, ld)
        end
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-proc.c lookupProcedureToDefine
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument.
"The procedure `name/arity` of `m` to give a definition, or `nothing` with the error raised (pl-proc.c)."
function lookupProcedureToDefine(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, m)
    if proc !== nothing
        overruleImportedProcedure(gd, ld, proc, m) || return nothing
        return proc
    end
    checkModifySystemProc(gd, ld, sym_key(name), arity) &&
        return lookupProcedure(name, arity, m)
    return nothing
end

# PORT: pl-proc.c patt_masks
"The predicate attributes `'\$set_predicate_attribute'/3` sets, by name (pl-proc.c)."
const patt_masks = (
    (:dynamic, P_DYNAMIC), (:transact, P_TRANSACT), (:multifile, P_MULTIFILE),
    (:locked, P_LOCKED), (:system, P_LOCKED), (:spy, SPY_ME), (:trace, TRACE_ME),
    (:hide_childs, HIDE_CHILDS), (:transparent, P_TRANSPARENT),
    (:discontiguous, P_DISCONTIGUOUS), (:volatile, P_VOLATILE),
    (:thread_local, P_THREAD_LOCAL),
    (:noprofile, P_NOPROFILE), (:iso, P_ISO), (:public, P_PUBLIC),
    (:non_terminal, P_NON_TERMINAL), (:quasi_quotation_syntax, P_QUASI_QUOTATION_SYNTAX),
    (:clausable, P_CLAUSABLE), (:autoload, P_AUTOLOAD), (:ssu, P_SSU_DET), (:det, P_DET),
    (:sig_atomic, P_SIG_ATOMIC),
    (:shift_barrier, P_SHIFT_BARRIER)                   # SYNC 11.0.4: 0434f6498
)

# PORT: pl-proc.c attribute_mask
# DIVERGES: the key is an atom term; the domain error's culprit is put in a new term reference.
"The mask of the predicate attribute `key`, or 0 with `domain_error(predicate_property, Key)` (pl-proc.c)."
function attribute_mask(ld::PL_local_data{T}, key::T)::UInt64 where {T}
    for (k, mask) in patt_masks
        sym_key(key) == sym_key(mk_sym(T, k)) && return mask
    end
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, key)
    PL_domain_error(ld, "predicate_property", t)
    return UInt64(0)
end

# PORT: pl-proc.c get_bool_or_int_ex
# DIVERGES: returns the value, or `nothing` with the error raised, where upstream writes it
# through `val`.
"`true`/`on`/1 → 1, `false`/`off`/0 → 0; else `nothing` with `type_error(bool, T)` (pl-proc.c)."
function get_bool_or_int_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    b = PL_get_bool(ld, t)
    b === nothing || return Int(b)                  # if ( PL_get_bool(t, val) ) return true
    v = PL_get_integer(ld, t)
    v !== nothing && (v & ~1) == 0 && return v      # accept 0 and 1
    b = PL_get_bool_ex(ld, t)                       # generate an error
    return b === nothing ? nothing : Int(b)
end

# PORT: pl-proc.c get_module as get_module_how
# DIVERGES: the database and the local data are arguments; `mname` is the qualifier's atom WORD (0: none, as
# `stripModuleName_cells` gives it); the module is returned, `contextModule(environment_frame)` an index into
# `gd`'s table. `lookupModule` (a `GP_CREATE`/`GP_DEFINE` qualifier) creates the module, `isCurrentModule` (the
# others) never does.
"The module `get_procedure` looks in: the qualifier `mname` names (created for `GP_CREATE`/`GP_DEFINE`), else the context module (pl-proc.c)."
function get_module_how(
    gd::PL_global_data{T}, ld::PL_local_data{T}, mname::word, how::Int
)::module_t{T} where {T}
    if mname != 0
        hm = how & GP_HOW_MASK
        if hm == GP_CREATE || hm == GP_DEFINE
            return lookupModule(gd, _atom_value(ld, mname))
        elseif hm == GP_FIND || hm == GP_FINDHERE || hm == GP_RESOLVE
            m = isCurrentModule(gd.modules, _atom_value(ld, mname))
            return m === nothing ? MODULE_user(gd) : m
        end
    end
    if ld.environment_frame != 0                        # environment_frame ? contextModule(…) : MODULE_user
        return gd.modules[contextModule(gd, ld, ld.environment_frame)]
    end
    return MODULE_user(gd)
end

# PORT: pl-proc.c get_module as get_module_how_ref
# SYNC: 11.1.0 ff01f74d8
# DIVERGES: the `GP_REF` case of `get_module` is a function of its own (one return type each); `*ref` is the second value.
"""
As `get_module_how` with `GP_REF` in `how` (pl-proc.c): the module is not pinned. The second value is the module if it is not pinned and the
caller must release it (`releaseModuleRef`), else `nothing`.
"""
function get_module_how_ref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, mname::word, how::Int
)::Tuple{module_t{T}, Union{Nothing, module_t{T}}} where {T}
    if mname != 0
        hm = how & GP_HOW_MASK
        if hm == GP_CREATE || hm == GP_DEFINE
            m, ref = lookupModuleRef(gd, ld, _atom_value(ld, mname))
            return (m, ref)
        elseif hm == GP_FIND || hm == GP_FINDHERE || hm == GP_RESOLVE
            cm, ref = acquireModuleRef(gd, _atom_value(ld, mname))
            cm === nothing || return (cm, ref)
            return (MODULE_user(gd), nothing)
        end
    end
    if ld.environment_frame != 0                        # environment_frame ? contextModule(…) : MODULE_user
        return (gd.modules[contextModule(gd, ld, ld.environment_frame)], nothing)
    end
    return (MODULE_user(gd), nothing)
end

# PORT: pl-proc.c get_procedure
# DIVERGES: the procedure is returned (`nothing`: false, with the error raised where upstream raises one), where upstream
# writes it through `proc`; the functor is its parts (`get_head_functor`, `get_functor`: `(name, arity)`); `h` (upstream's
# `term_t h`, since MOD4; 0: none) receives the plain term. The `get_procedure_*` functions below are this one with `how` fixed (two of
# them take the context module as an argument, until their callers use this one); this is every mode of the C function: `GP_FIND`,
# `GP_FINDHERE`, `GP_CREATE`, `GP_DEFINE`, `GP_RESOLVE`, with or without `GP_NAMEARITY`, `GP_TYPE_QUIET`, `GP_EXISTENCE_ERROR`.
# With `GP_REF` the procedure is returned with a counted reference and the module is not pinned: `get_procedure_ref` (SYNC: 11.1.0 ff01f74d8).
"The procedure the term `descr` (`M:Head` or, with `GP_NAMEARITY`, `M:Name/Arity`) names, found or made as `how` says; the plain term into `h` (pl-proc.c)."
function get_procedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, how::Int, h::term_t=0
)::Union{Nothing, Procedure{T}} where {T}
    (how & GP_REF) != 0 && return get_procedure_ref(gd, ld, descr, h, how)

    if (how & GP_NAMEARITY) != 0
        name, arity, mi = get_functor(
            gd, ld, descr, 0, h, GF_PROCEDURE | (how & GP_TYPE_QUIET)
        )
        arity < 0 && return nothing
        m = gd.modules[mi]
    else
        head = PL_new_term_ref(ld)
        ok, loc, mname = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
        ok || return nothing
        _slot_link_loc!(ld, head + 1, loc)                          # *valTermRef(head) = linkValNoG(p)
        m = get_module_how(gd, ld, mname, how)
        h != 0 && PL_put_term(ld, h, head)                          # if ( h ) PL_put_term(h, head)
        name, arity = get_head_functor(ld, head, how)
        arity < 0 && return nothing
    end

    hm = how & GP_HOW_MASK
    if hm == GP_CREATE
        return lookupBodyProcedure(gd, name, arity, m)
    elseif hm == GP_DEFINE
        return lookupProcedureToDefine(gd, ld, name, arity, m)      # nothing: the permission error is raised
    elseif hm == GP_RESOLVE
        return resolveProcedure(gd, name, arity, m)                 # creates an undefined one: no notfound
    end
    p = if hm == GP_FINDHERE
        isCurrentProcedure(sym_key(name), arity, m)
    elseif hm == GP_FIND
        visibleProcedure(gd, name, arity, m)
    else
        error("get_procedure: unknown mode $hm (assert(0) upstream)")
    end
    p !== nothing && return p
    if (how & GP_EXISTENCE_ERROR) != 0                              # notfound:
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return nothing
end

# PORT: pl-proc.c get_procedure_ref
# SYNC: 11.1.0 ff01f74d8
# DIVERGES: as `get_procedure`.
"""
`get_procedure` with `GP_REF` in `how` (pl-proc.c): the procedure is returned with a counted reference, which the caller releases
(`releaseProcedureRef`), and the module is not pinned (see procedure and module GC).
"""
function get_procedure_ref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, h::term_t, how::Int
)::Union{Nothing, Procedure{T}} where {T}
    if (how & GP_NAMEARITY) != 0
        plain = PL_new_term_ref(ld)

        ok, mi, mref = PL_strip_module_ref(gd, ld, descr, 0, plain, 0)
        ok || return nothing
        name, arity, mi = get_functor(
            gd, ld, plain, mi, h, GF_PROCEDURE | GP_NOT_QUALIFIED | (how & GP_TYPE_QUIET)
        )
        m = gd.modules[mi]
    else
        head = PL_new_term_ref(ld)

        ok, loc, mname = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
        ok || return nothing
        _slot_link_loc!(ld, head + 1, loc)                          # *valTermRef(head) = linkValNoG(p)
        m, mref = get_module_how_ref(gd, ld, mname, how)
        h != 0 && PL_put_term(ld, h, head)
        name, arity = get_head_functor(ld, head, how)
    end
    if arity < 0                                                    # goto failed
        releaseModuleRef(mref)
        return nothing
    end

    hm = how & GP_HOW_MASK
    p = if hm == GP_CREATE
        bp = lookupBodyProcedureRef(gd, ld, name, arity, m)
        unvolatileProcedure(bp)                                     # caller will define it
        bp
    elseif hm == GP_FINDHERE
        isCurrentProcedureRef(ld, sym_key(name), arity, m)
    elseif hm == GP_FIND
        visibleProcedureRef(gd, ld, name, arity, m)
    elseif hm == GP_DEFINE
        dp = lookupProcedureToDefineRef(gd, ld, name, arity, m)
        if dp === nothing                                           # permission error: goto failed
            releaseModuleRef(mref)
            return nothing
        end
        dp
    elseif hm == GP_RESOLVE
        rp = resolveProcedure(gd, name, arity, m)
        acquireProcedureRef(rp)                                     # pinned
        rp
    else
        error("get_procedure: unknown mode $hm (assert(0) upstream)")
    end
    releaseModuleRef(mref)
    p === nothing || return p

    if (how & GP_EXISTENCE_ERROR) != 0                              # notfound:
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return nothing
end

# PORT: pl-proc.c get_procedure as get_procedure_findhere
# (the `GP_FINDHERE` path, without `GP_NAMEARITY`, and get_module)
# DIVERGES: `contextModule(environment_frame)`, the module an unqualified term is looked up in, is the
# argument `context` of the one caller (src/pl-comp.jl). A `Module:` qualifier names an existing module, else `user` (get_module's
# `GP_FINDHERE` case: no module is created). The procedure is returned, or `nothing` (a failure, or
# an error raised in `ld`); `h` is not returned.
"The procedure the head `M:Head` in `descr` names, looked up in that module only (pl-proc.c `GP_FINDHERE`)."
function get_procedure_findhere(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    ok, rc, nm = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
    ok || return nothing
    head = PL_new_term_ref(ld)
    _slot_link_loc!(ld, head + 1, rc)                       # *valTermRef(head) = linkValNoG(p)
    if nm != 0                                              # get_module(mname, GP_FINDHERE)
        m = isCurrentModule(gd.modules, _atom_value(ld, nm))
        m === nothing && (m = MODULE_user(gd))
    else
        m = context
    end
    name, arity = get_head_functor(ld, head, 0)
    arity < 0 && return nothing
    return isCurrentProcedure(sym_key(name), arity, m)      # isCurrentProcedure(fdef, m)
end

# PORT: pl-proc.c $set_predicate_attribute as pl_set_predicate_attribute3_va
# (PRED_IMPL("$set_predicate_attribute", 3, set_predicate_attribute, PL_FA_TRANSPARENT))
# DIVERGES: `ReadingSource` is `LD->read_source`'s file and line (src/pl-modul.jl), `MODULE_parse` the source
# module while reading, else the typein module.
"`'\$set_predicate_attribute'(:Head, +Key, +Value)` (pl-proc.c): set a predicate attribute."
function pl_set_predicate_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred, what, value = PL__t0, PL__t0 + 1, PL__t0 + 2

    key = PL_get_atom_ex(ld, what)
    key === nothing && return FFALSE
    if _tbl_is_predicate_attribute(T, sym_key(key))     # if ( tbl_is_predicate_attribute(key) )
        proc = get_procedure(gd, ld, pred, GP_DEFINE | GP_NAMEARITY)
        proc === nothing && return FFALSE
        return tbl_set_predicate_attribute(ld, proc.definition, key, value) ? FTRUE : FFALSE
    end
    val = get_bool_or_int_ex(ld, value)
    val === nothing && return FFALSE
    att = attribute_mask(ld, key)
    att == 0 && return FFALSE

    proc = get_procedure(
        gd, ld, pred,
        ((att & SPY_ME) != 0 ? GP_RESOLVE : GP_DEFINE | GP_NAMEARITY) | GP_REF  # SYNC: 11.1.0 ff01f74d8
    )
    proc === nothing && return FFALSE
    def = proc.definition

    reading = ReadingSource(ld)
    mparse = MODULE_parse(ld)
    if reading && mparse == def.module_
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}
        pinProcedureRef(gd, proc)                       # source administration keeps it
        rc = setAttrProcedureSource(gd, ld, sf, proc, att, val == 1)
        releaseSourceFile(gd, ld, sf)
    else
        rc = setAttrDefinition(ld, def, att, val == 1)
    end
    releaseProcedureRef(proc)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-proc.c $default_predicate as pl_default_predicate2_va
# (PRED_IMPL("$default_predicate", 2, default_predicate, PL_FA_TRANSPARENT); pl-proc.c:3937-3949 at
# the pin 18168e62)
# DIVERGES: the database is the query's (`_query_gd`); `get_procedure` returns the procedure, or `nothing`.
"`'\$default_predicate'(:P1, :P2)` (pl-proc.c): `P1` and `P2` share a definition, or `P1` is not defined."
function pl_default_predicate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)

    p1 = get_procedure(gd, ld, PL__t0, GP_FIND)
    p1 === nothing && return FFALSE
    p2 = get_procedure(gd, ld, PL__t0 + 1, GP_FIND)
    p2 === nothing && return FFALSE
    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FTRUE

    return FFALSE
end

# PORT: pl-proc.c $get_clause_attribute as pl_get_clause_attribute3_va
# (PRED_IMPL("$get_clause_attribute", 3, get_clause_attribute, 0))
# DIVERGES: `size` is `8 * sizeofClause(length(codes))` bytes — upstream's `offsetof(struct clause, codes[n])` formula over the
# KERNEL's code words (pl-incl.jl: 64 bytes of fields + 8 per word), so the number differs from swipl's whenever the kernel
# compiles a clause to a different number of words. An erased reference is NOT refused (`PL_get_clref` rc -1), only a
# non-reference is (`type_error(db_reference, T)`); `erased` asks the visibility in the environment frame's generation. A clause whose
# definition is destroyed (its thread or its module is gone) has no `module` and no `predicate_indicator`: the goal fails (S13LDEF;
# test/thread/test_s13ldef_swipl.jl pins it).
"`'\$get_clause_attribute'(+Ref, +Attribute, -Value)` (pl-proc.c): `line_count`, `file`, `owner`, `size`, `fact`, `erased`, `predicate_indicator` or `module` of a clause."
function pl_get_clause_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    ref, att, value = PL__t0, PL__t0 + 1, PL__t0 + 2

    rc, clause = PL_get_clref(gd, ld, ref)
    rc == 0 && return FFALSE                                # !PL_get_clref(ref, &clause): the error is raised
    clause = clause::Clause{T}
    a = PL_get_atom_ex(ld, att)
    a === nothing && return FFALSE
    k = sym_key(a)

    if rc < 0 &&                                            # erased; predicate may be destroyed (SYNC 11.0.4: 3e6d374f2)
        (
            k == sym_key(mk_sym(T, :predicate_indicator)) ||
            k == sym_key(mk_sym(T, :module))
        ) &&
        foreignLocalClause(gd, ld, clause)
        return FFALSE
    end

    if k == sym_key(mk_sym(T, :line_count))
        clause.line_no != 0 &&
            return PL_unify_integer(ld, value, Int(clause.line_no)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :file))
        sf = indexToSourceFile(gd, clause.source_no)
        sf !== nothing && return PL_unify_atom(ld, value, sf.name) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :owner))
        sf = indexToSourceFile(gd, clause.owner_no)
        sf !== nothing && return PL_unify_atom(ld, value, sf.name) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :size))
        return if PL_unify_integer(ld, value, 8 * sizeofClause(length(clause.codes)))
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :fact))
        fact = (clause.flags & UNIT_CLAUSE) != 0            # PL_unify_atom, not PL_unify_bool: `on` is no answer
        return PL_unify_atom(ld, value, mk_sym(T, Symbol(fact))) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :erased))
        gen = generationFrame(ld.frames[ld.environment_frame])
        erased = !visibleClause(ld, clause, gen)
        return PL_unify_atom(ld, value, mk_sym(T, Symbol(erased))) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :predicate_indicator))
        clause.predicate.module_ == 0 && return FFALSE      # S13LDEF: see DIVERGES above
        unify_definition(
            gd, ld, MODULE_user(gd), value, clause.predicate, 0, GP_QUALIFY | GP_NAMEARITY
        ) && return FTRUE
    elseif k == sym_key(mk_sym(T, :module))
        module_ = clauseBodyContext(gd, clause)
        module_ == 0 && return FFALSE                       # S13LDEF: see DIVERGES above
        return if PL_unify_atom(ld, value, gd.modules[module_].atom)
            FTRUE
        else
            FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c setThreadLocalDefinition
# (pl-proc.c:3797-3838 at the pin, the `O_ENGINES` branch; THR-T15, audit D-1271 decision R12 (a): per-thread definitions are always on.
#     LOCKDEF(def);
#     if ( (val && ison(def, P_THREAD_LOCAL)) || (!val && isoff(def, P_THREAD_LOCAL)) )
#     { UNLOCKDEF(def); return true; }
#     if ( val )                                 /* static --> local */
#     { if ( def->impl.clauses.first_clause )
#       { UNLOCKDEF(def); return PL_error(NULL, 0, NULL, ERR_MODIFY_STATIC_PREDICATE, def); }   (SYNC 11.0.4: only with number_of_clauses > 0)
#       if ( def->impl.clauses.first_clause ||    /* see (**) */                                (SYNC 11.0.4: 48e33cb0f)
#            def->codes != SUPERVISOR(virgin) )   /* see (*) */
#       { UNLOCKDEF(def); return PL_error(NULL, 0, "predicate is in use", ERR_PERMISSION_DEF, ATOM_modify, ATOM_procedure, def); }
#       def->impl.local.local = new_ldef_vector();
#       MEMORY_RELEASE();
#       set(def, P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL);
#       def->codes = SUPERVISOR(thread_local);
#       UNLOCKDEF(def); return true;
#     } else                                     /* local --> static */
#     { UNLOCKDEF(def);
#       return PL_error(NULL, 0, "predicate is thread-local", ERR_MODIFY_STATIC_PREDICATE, def); }  )
# DIVERGES: `ld` stays an argument (the refusal raises through it), `LOCKDEF` is a try/finally, the error raised after it.
# `def->impl.local.local` is the field `local_` (its own field, the union of upstream's `impl`
# is not kept), so the first-clause test precedes the vector as upstream's does. The new supervisor is the
# shared block, which has no operand, so the side table `codes_crefs` is emptied with it. The ENGINES=OFF branch (`setDynamicDefinition(def, val)`, then `P_VOLATILE|P_THREAD_LOCAL`) and the shared
# clause list as the thread's own are gone (THR-T14's DIVERGES lists replaced: the rows `tl13`-`tl19` of test/db/test_thread_local_off_swipl.jl
# answer as swipl 10.1.20 does).
# SYNC 11.0.4: 48e33cb0f. It changes `def` in place, so no thread may use `def` as a normal predicate at this moment:
#   - (*) If `def` has a supervisor, it was called and other threads may be running it or walking its clauses. We raise a permission error.
#     Declaring a predicate dynamic resets its supervisor to S_VIRGIN.
#   - (**) If `def` only has erased clauses, e.g., after abolish/1, these may still be running and clause GC unlinks them from the clause list.
#     This is the same situation, so we raise the same error until clause GC has reclaimed them.
#   - A thread that got `def` before we made it thread-local and adds a clause finds P_THREAD_LOCAL holding LOCKDEF() and raises a permission
#     error (see _assertDefinition!()).
#   - A thread that calls `def` for the first time runs S_VIRGIN. If it finds `def` defined, but not (yet) P_THREAD_LOCAL, it continues in
#     setDefaultSupervisor(), which creates the supervisor holding the lock we hold here. createSupervisor() then finds P_THREAD_LOCAL.
#     Otherwise it runs `def.codes`, which is S_VIRGIN or S_THREAD_LOCAL.
"Make `def` thread-local (`val`: refused with clauses or in use) or refuse to make a thread-local predicate static; the per-thread vector is `new_ldef_vector` (pl-proc.c, the `O_ENGINES` branch)."
function setThreadLocalDefinition!(
    ld::PL_local_data{T}, def::Definition{T}, val::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    message = ""
    in_use = false
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:3800-3821)
    try
        if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
            (!val && (def.flags & P_THREAD_LOCAL) == 0)
            return true
        end
        if !val                                         # local --> static
            message = "predicate is thread-local"
        elseif def.impl_clauses.first_clause !== nothing && # static --> local
            def.impl_clauses.number_of_clauses > 0
            # ERR_MODIFY_STATIC_PREDICATE, below
        elseif def.impl_clauses.first_clause !== nothing || # see (**)
            def.codes !== def.code_data.virgin              # see (*)
            in_use = true
        else
            def.local_ = new_ldef_vector(T)
            MEMORY_RELEASE()
            set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)
            def.codes = def.code_data.thread_local      # def->codes = SUPERVISOR(thread_local)
            def.codes_crefs = supervisor_table(def.codes, ClauseRef{T}[])
            return true
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    in_use && return PL_error(
        ld, ERR_PERMISSION_DEF, mk_sym(T, :modify), mk_sym(T, :procedure), def,
        "predicate is in use"
    )
    return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, message)   # after UNLOCKDEF(def), as upstream
end

# PORT: pl-proc.c setClausableDefinition
# DIVERGES: `ld` and the database `gd` are arguments (upstream reads `LD`); the refusal is `PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")`
# (upstream's `ERR_MODIFY_STATIC_PREDICATE` carries no message).
"Set (`val`) or clear `P_CLAUSABLE` on `def`; setting it on a predicate with clauses is refused under `protect_static_code` (pl-proc.c)."
function setClausableDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, val::Bool
)::Bool where {T}
    if val
        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&
            hasClausesDefinition(gd, def) !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
        set(def, P_CLAUSABLE)
    else
        clear(def, P_CLAUSABLE)
    end
    return true
end

# PORT: pl-proc.c setDetDefinition
# DIVERGES: the database `gd` is an argument (`freeCodesDefinition!` resets a wrapped predicate through its closure).
"Set (`isdet`) or clear `P_DET` on `def`; either way the supervisor is reset to `S_VIRGIN`, so the next call chains `S_DET` in or out (pl-proc.c)."
function setDetDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, isdet::Bool
)::Bool where {T}
    if (isdet && (def.flags & P_DET) != 0) || (!isdet && (def.flags & P_DET) == 0)
        return true
    end
    if isdet                                        # nondet --> det
        set(def, P_DET)
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    else                                            # det --> nondet
        clear(def, P_DET)
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    end
    return true
end

# PORT: pl-proc.c setAttrDefinition
# DIVERGES: `ld` is an argument (the thread-local setter raises).
"Set (or clear) attribute `attr` of `def` (pl-proc.c)."
function setAttrDefinition(
    ld::PL_local_data{T}, def::Definition{T}, attr::UInt64, val::Bool
)::Bool where {T}
    attr == P_DYNAMIC && return setDynamicDefinition!(_query_gd(ld), def, val, ld)
    attr == P_THREAD_LOCAL && return setThreadLocalDefinition!(ld, def, val)
    attr == P_CLAUSABLE && return setClausableDefinition!(_query_gd(ld), ld, def, val)
    attr == P_DET && return setDetDefinition!(_query_gd(ld), def, val)
    if val
        set(def, attr)
    else
        clear(def, attr)
    end
    return true
end

# ── meta-predicate declarations (pl-proc.c:1992-2122 at the pin), since MOD4 ─────────────────────
# PORT: pl-proc.c isTransparentMetamask
"Whether the argument masks `args` make `def` transparent — an argument `0..9`, `:`, `^` or `//` (pl-proc.c)."
function isTransparentMetamask(def::Definition{T}, args::Vector{arg_info})::Bool where {T}
    arity = def.arity                               # size_t i, arity = def->functor->arity
    transparent = false
    for i in 0:(arity - 1)
        transparent && break                        # i<arity && !transparent
        ma = args[i + 1].meta
        if MA_NEEDS_TRANSPARENT(ma)
            transparent = true
            break
        end
    end
    return transparent
end

# PORT: pl-proc.c setMetapredicateMask
# DIVERGES: the masks are `def.impl_clauses.args` (upstream's `def->impl.any.args`, the union's common
# field: `lookupProcedure` allocates it for every predicate with arguments); the database `gd` is an argument (`freeCodesDefinition!`).
# SYNC 11.0.4: f633c8335 (V11.0.4:src/pl-proc.c:3338-3365). If the declaration changes which arguments have mode `-`, the supervisor is reset and the
# indexes are reconsidered: both ignore such arguments (`mode_arg_is_unbound`).
"Give `def` the argument masks `args`: `P_META`, and `P_TRANSPARENT` as `isTransparentMetamask` says (pl-proc.c)."
function setMetapredicateMask(
    gd::PL_global_data{T}, def::Definition{T}, args::Vector{arg_info}
)::Nothing where {T}
    arity = def.arity
    unbound_changed = false
    if arity > 0
        dargs = (@atomic :acquire def.impl_clauses.args)::Vector{arg_info}
        for i in 0:(arity - 1)
            if (dargs[i + 1].meta == MA_VAR) != (args[i + 1].meta == MA_VAR)
                unbound_changed = true
            end
            dargs[i + 1].meta = args[i + 1].meta    # def->impl.any.args[i].meta = args[i].meta
        end
    end
    if isTransparentMetamask(def, args)
        set(def, P_TRANSPARENT)
    else
        clear(def, P_TRANSPARENT)
    end
    set(def, P_META)

    if unbound_changed
        reconsiderIndexes!(def)
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    end
    return nothing
end

# PORT: pl-proc.c clear_meta_declaration
# (swipl-devel cbf4e189, src/pl-proc.c:2235-2242)
# DIVERGES: the masks are `def.impl_clauses.args` (see `setMetapredicateMask`).
"Remove the meta-predicate declaration of `def`: every argument `MA_ANY`, `P_META` and `P_TRANSPARENT` cleared (pl-proc.c)."
function clear_meta_declaration(def::Definition{T})::Nothing where {T}
    if def.arity > 0
        dargs = (@atomic :acquire def.impl_clauses.args)::Vector{arg_info}
        for i in 1:def.arity
            dargs[i].meta = MA_ANY
        end
    end
    clear(def, P_META | P_TRANSPARENT)
    return nothing
end

# PORT: pl-proc.c meta_declaration
# (swipl-devel cbf4e189, src/pl-proc.c:2025-2089; since R2 LB4 b2 the `ReadingSource` branch is upstream's,
# `setMetapredicateSource` of src/pl-srcfile.jl: the first boot runs init.pl's `:- meta_predicate` directives)
# DIVERGES: the masks are a vector, where upstream's are on the C stack.
"Declare the meta-argument (`ismeta`) or mode masks of the predicate `spec` names (pl-proc.c)."
function meta_declaration(
    gd::PL_global_data{T}, ld::PL_local_data{T}, spec::term_t, ismeta::Bool
)::Bool where {T}
    head = PL_new_term_ref(ld)
    arg = PL_new_term_ref(ld)
    proc = get_procedure(gd, ld, spec, GP_DEFINE, head)
    proc === nothing && return false
    na = PL_get_name_arity(ld, head)
    na === nothing && return false
    name, arity = na
    args = [arg_info() for _ in 1:arity]            # arg_info args[arity]
    for i in 0:(arity - 1)
        _PL_get_arg(ld, i + 1, head, arg)
        if ismeta && PL_is_integer(ld, arg)
            e = PL_cvt_i_uint(ld, arg)
            e === nothing && return false
            e > 9 && return PL_domain_error(ld, "meta_argument_specifier", arg)
            args[i + 1].meta = UInt8(e & 0xf)       # args[i].meta = e&0xf
        elseif (ma = PL_get_atom(ld, arg)) !== nothing
            mk = sym_key(ma)
            m = if mk == sym_key(mk_sym(T, :+))
                MA_NONVAR
            elseif mk == sym_key(mk_sym(T, :-))
                MA_VAR
            elseif mk == sym_key(mk_sym(T, :?))
                MA_ANY
            elseif !ismeta
                return PL_domain_error(ld, "mode", arg)
            elseif mk == sym_key(mk_sym(T, :*))
                MA_ANY                              # `*` mapped to ?
            elseif mk == sym_key(mk_sym(T, :(:)))
                MA_META
            elseif mk == sym_key(mk_sym(T, :^))
                MA_HAT
            elseif mk == sym_key(mk_sym(T, Symbol("//")))
                MA_DCG
            else
                return PL_domain_error(ld, "meta_argument_specifier", arg)
            end
            args[i + 1].meta = m & 0x0f             # args[i].meta = m&0xf
        elseif ismeta
            return PL_type_error(ld, "meta_argument_specifier", arg)
        else
            return PL_type_error(ld, "mode", arg)
        end
    end

    rc = if ReadingSource(ld)
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}   # lookupSourceFile(source_file_name, true)
        r = setMetapredicateSource(gd, ld, sf, proc, args)
        releaseSourceFile(gd, ld, sf)
        r
    else
        setMetapredicateMask(gd, proc.definition, args)
        true
    end
    PL_reset_term_refs(ld, head)
    return rc
end

# PORT: pl-proc.c meta_predicate
"Declare each `,`-separated specification of `spec` (pl-proc.c)."
function meta_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, spec::term_t, ismeta::Bool
)::Bool where {T}
    tail = PL_copy_term_ref(ld, spec)
    head = PL_new_term_ref(ld)
    while PL_is_functor(ld, tail, mk_sym(T, Symbol(",")), 2)    # PL_is_functor(tail, FUNCTOR_comma2)
        _PL_get_arg(ld, 1, tail, head)
        meta_declaration(gd, ld, head, ismeta) || return false
        _PL_get_arg(ld, 2, tail, tail)
    end
    meta_declaration(gd, ld, tail, ismeta) || return false
    return true
end

# PORT: pl-proc.c meta_predicate as pl_meta_predicate1_va
# (PRED_IMPL("meta_predicate", 1, meta_predicate, PL_FA_TRANSPARENT))
"`meta_predicate(:Spec)` (pl-proc.c): declare meta-predicates."
function pl_meta_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return meta_predicate(_query_gd(ld), ld, PL__t0, true) ? FTRUE : FFALSE
end

# PORT: pl-proc.c mode as pl_mode1_va
# (PRED_IMPL("mode", 1, mode, PL_FA_TRANSPARENT))
"`mode(:Spec)` (pl-proc.c): declare argument modes (`+`, `-`, `?`)."
function pl_mode1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return meta_predicate(_query_gd(ld), ld, PL__t0, false) ? FTRUE : FFALSE
end

# PORT: pl-proc.c PL_meta_predicate
# (pl-proc.c:2173-2231 at the pin, since MOD4)
# DIVERGES: `ld` is an argument, nothing at boot before the calling task has an engine (upstream's `fatalError` finds it itself); the spec is
# a `String` read by byte, as upstream's `const unsigned char *`.
"Declare the meta-argument masks of `proc` from the C spec string `spec_s` (`\"+0\"`, `\":?\"`, …) (pl-proc.c)."
function PL_meta_predicate(
    ld::Union{Nothing, PL_local_data{T}}, proc::Procedure{T}, spec_s::String
)::Bool where {T}
    def = proc.definition
    arity = def.arity
    transparent = false
    s = codeunits(spec_s)
    j = 1                                           # const unsigned char *s = spec_s
    for i in 0:(arity - 1)
        spec_c = j <= length(s) ? s[j] : 0x00       # int spec_c = *s
        spec = if spec_c == UInt8('+')
            MA_NONVAR
        elseif spec_c == UInt8('-')
            MA_VAR
        elseif spec_c == UInt8('?')
            MA_ANY
        elseif spec_c == UInt8(':')
            MA_META
        elseif spec_c == UInt8('^')
            MA_HAT
        elseif spec_c == UInt8('/') && j + 1 <= length(s) && s[j + 1] == UInt8('/')
            j += 1                                  # s++
            MA_DCG
        elseif UInt8('0') <= spec_c <= UInt8('9')
            UInt8(spec_c - UInt8('0'))
        else                                        # invalid:
            pname =
                if ld === nothing
                    "$(def.name)/$(arity)"
                else
                    procedureName(_query_gd(ld), proc)
                end
            fatalError(ld, "Invalid meta-argument for $(pname): $(spec_s)\n")
            return false
        end
        ((@atomic :acquire def.impl_clauses.args)::Vector{arg_info})[i + 1].meta =
            spec & 0x0f   # def->impl.any.args[i].meta
        MA_NEEDS_TRANSPARENT(spec) && (transparent = true)
        j += 1                                      # i++, s++
    end
    if transparent
        set(def, P_TRANSPARENT)
    else
        clear(def, P_TRANSPARENT)
    end
    set(def, P_META)
    return true
end

# PORT: pl-proc.c get_procedure as get_procedure_create
"`get_procedure(descr, &proc, h, GP_CREATE)`: the procedure the head term `descr` (`M:Head`) names, found or created for a body to call (pl-proc.c)."
get_procedure_create(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, h::term_t
) where {T} = get_procedure(gd, ld, descr, GP_CREATE, h)

# PORT: pl-proc.c get_procedure as get_procedure_find
"`get_procedure(descr, &proc, 0, GP_FIND)`: the defined procedure the head term `descr` (`M:Head`) names, as seen from its module, or `nothing` (pl-proc.c)."
get_procedure_find(gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t) where {T} =
    get_procedure(gd, ld, descr, GP_FIND)

# PORT: pl-proc.c get_procedure as get_procedure_resolve
"`get_procedure(descr, &proc, 0, GP_RESOLVE)`: the procedure a dynamic call to the head term `descr` (`M:Head`) runs, created undefined when none is visible (pl-proc.c)."
get_procedure_resolve(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
) where {T} =
    get_procedure(gd, ld, descr, GP_RESOLVE)

# PORT: pl-proc.c get_functor as get_functor_procedure
# (the body of `get_functor` after the module is stripped; `how` as upstream's: `GF_PROCEDURE`, `GF_NAMEARITY`)
# DIVERGES: returns `(name, arity)`, arity -1 with the error raised where upstream returns false and writes `fdef`; no `h`.
# `GP_TYPE_QUIET` in `how` (since W1-SRC2: `get_procedure` passes it on) raises no `type_error(predicate_indicator, Head)`.
"The `(name, arity)` of `Name/Arity`, `Name//Arity` (+2) or, without `GF_NAMEARITY`, a head in `head`, else arity -1 with an error raised (pl-proc.c)."
function get_functor_procedure(
    ld::PL_local_data{T}, head::term_t, how::Int=GF_PROCEDURE
)::Tuple{T, Int} where {T}
    dcgpi = false
    if PL_is_functor(ld, head, mk_sym(T, :/), 2) ||
        (dcgpi = PL_is_functor(ld, head, mk_sym(T, :(//)), 2))
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, head, a)
        name = PL_get_atom_ex(ld, a)                    # PL_get_atom_ex(a, &name)
        name === nothing && return (mk_nil(T), -1)
        _PL_get_arg(ld, 2, head, a)
        arity = get_arity(
            ld, a, dcgpi ? 2 : 0, (how & GF_PROCEDURE) != 0 ? MAXARITY : -1
        )
        arity === nothing && return (mk_nil(T), -1)
        return (name, arity)
    end
    fd = (how & GF_NAMEARITY) == 0 ? PL_get_functor(ld, head) : nothing   # !(how&GF_NAMEARITY) && PL_get_functor(head, fdef)
    if fd === nothing
        (how & GP_TYPE_QUIET) == 0 &&           # if ( how & GP_TYPE_QUIET ) return false
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), head)
        return (mk_nil(T), -1)
    end
    return (fd[1], fd[2])
end

# PORT: pl-proc.c get_functor
# DIVERGES: returns `(name, arity, m)` - arity -1 with the error raised for upstream's false; the module is an
# index into `gd`'s table, passed in (0 for upstream's NULL: the context module, `PL_strip_module`'s rule) and
# returned; `h` (0: none) receives the plain term as upstream's. `GP_TYPE_QUIET` in `how` is `get_functor_procedure`'s.
"The `(name, arity, m)` of the `M:Name/Arity` (or head) in `descr`; `GP_NOT_QUALIFIED` leaves `m` and the term as given (pl-proc.c)."
function get_functor(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, m::Int, h::term_t, how::Int
)::Tuple{T, Int, Int} where {T}
    head = descr
    if (how & GP_NOT_QUALIFIED) == 0
        head = PL_new_term_ref(ld)
        ok, m = PL_strip_module(gd, ld, descr, m, head)     # PL_strip_module(descr, m, head)
        ok || return (mk_nil(T), -1, m)
    end
    name, arity = get_functor_procedure(ld, head, how)
    arity < 0 && return (name, -1, m)
    h != 0 && PL_put_term(ld, h, head)                  # if ( h ) PL_put_term(h, head)
    return (name, arity, m)
end

# PORT: pl-proc.c get_procedure as get_procedure_namearity
# (the `GP_NAMEARITY` case with `GP_FIND` or `GP_FINDHERE`, optionally `GP_EXISTENCE_ERROR`: `'$end_aux'/2` and compile_predicates/1)
# DIVERGES: `contextModule` is an argument (`context`, an unqualified term's module; both callers: `system` for the non-transparent
# `'$end_aux'/2`, for compile_predicates/1 any, as it always qualifies `descr`); `get_functor`'s
# `PL_strip_module` is the kernel's (a qualifier names its module, which `lookupModule` creates, as upstream: measured). The procedure
# is returned, or `nothing` (a failure or an error raised in `ld`). The existence error's culprit is `descr` itself.
"The procedure the `M:Name/Arity` (or head) in `descr` names, per `how` (`GP_FIND`/`GP_FINDHERE`, `GP_EXISTENCE_ERROR`), or `nothing` (pl-proc.c)."
function get_procedure_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T},
    how::Int
)::Union{Nothing, Procedure{T}} where {T}
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, descr, context.index, head)   # PL_strip_module(descr, m, head)
    ok || return nothing
    name, arity = get_functor_procedure(ld, head)
    arity < 0 && return nothing
    m = gd.modules[mi]
    p = if (how & GP_HOW_MASK) == GP_FINDHERE
        isCurrentProcedure(sym_key(name), arity, m)
    else
        visibleProcedure(gd, name, arity, m)
    end
    if p === nothing && (how & GP_EXISTENCE_ERROR) != 0
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return p
end

# PORT: pl-proc.c get_procedure as get_procedure_find_namearity
# (`get_procedure(A2, &proc, 0, GP_NAMEARITY)`, GP_FIND being 0, as `'$end_aux'/2` asks it)
"The procedure the `M:Name/Arity` (or head) in `descr` names, as visible from its module, or `nothing` (pl-proc.c)."
get_procedure_find_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T}
) where {T} = get_procedure_namearity(gd, ld, descr, context, GP_FIND | GP_NAMEARITY)

# PORT: pl-proc.c get_procedure as get_procedure_resolve_namearity
"`get_procedure(descr, &proc, 0, GP_RESOLVE|GP_NAMEARITY)`: as `get_procedure_resolve` for the `M:Name/Arity` (or head) in `descr` (pl-proc.c)."
get_procedure_resolve_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
) where {T} = get_procedure(gd, ld, descr, GP_RESOLVE | GP_NAMEARITY)

# ── retract/1, a non-deterministic foreign predicate (pl-proc.c; NF2, docs/architecture.md) ─────────────
# PORT: pl-proc.c alloc_retract_context as alloc_retract_context!
# DIVERGES: the heap copy is a record of the local data's pool (`ld.retract_contexts`, design D3) and the
# result is its index — the `REDO_PTR` context `PL_retry_address` encodes — where upstream's is the address.
# `*ctx = *ctx0` copies field by field (the record's `chp` is its own).
"Copy the first call's context `ctx0` into a record of retract/1's pool; the record's index (pl-proc.c)."
function alloc_retract_context!(
    ld::PL_local_data{T}, ctx0::retract_context{T}
)::Int where {T}
    k = alloc_foreign_state!(ld.retract_contexts)      # allocForeignState(sizeof(*ctx))
    ctx = ld.retract_contexts.states[k]
    ctx.def = ctx0.def                                  # *ctx = *ctx0
    ctx.chp.cref = ctx0.chp.cref
    ctx.chp.key = ctx0.chp.key
    ctx.flags = ctx0.flags | RETRACT_ALLOCATED
    return k
end

# PORT: pl-proc.c free_retract_context as free_retract_context!
# DIVERGES: the context is its record and its pool index `k` (0 for the first call's buffer, which is not
# `RETRACT_ALLOCATED`). `leaveDefinition` is a no-op upstream (pl-incl.h:1348).
"Release retract/1's context `ctx` (index `k`): pop its predicate access, free its record if it is one (pl-proc.c)."
function free_retract_context!(
    ld::PL_local_data{T}, ctx::retract_context{T}, k::Int
)::Nothing where {T}
    popPredicateAccess!(ld, ctx.def::Definition{T})
    # leaveDefinition(ctx->def): (void)0 upstream
    if ctx.flags != 0
        (ctx.flags & RETRACT_MOVED) != 0 && popPredicateAccess!(ld, ctx.def::Definition{T})
        if (ctx.flags & RETRACT_ALLOCATED) != 0
            free_foreign_state!(ld.retract_contexts, k) # freeForeignState(ctx, sizeof(*ctx))
        end
    end
    return nothing
end

#=
SYNC: 11.1.0 bf84a5eca (pl-proc.c)

Unifying a clause with a pattern whose variables carry constraints only schedules the constraint goals. A clause is removed only if it
unifies with the pattern, constraints included.

retract/1 does not run these goals itself: they are normal goals that may leave choicepoints. Instead, retract_after_wakeup() appends
'$retract'(ClauseRef, false) to the scheduled goals. The clause is erased by uhook/3 in boot/attvar.pl, after the constraint goals succeeded.
Backtracking into these goals finds the clause erased by us and succeeds again. If they fail, the clause is not erased and retract/1 continues
with the next clause. This is compatible with SICStus Prolog.

retractall/1 is deterministic and uses the constraints as a filter. CONSTRAINTS_HOLD() runs the goals with the implicit cut of
foreignWakeup() before the clause is erased. Without pending goals it is a single test. clause_constraints_run() fails if the goals fail or
raise; an exception is left pending. The goals may shift the stacks, as decompile() may already, so the head arguments are taken again
afterwards (`_head_argv`).
=#

# PORT: pl-proc.c WAKEUP_PENDING
"Whether goals of attributed variables wait to run (pl-proc.c)."
@inline WAKEUP_PENDING(ld::PL_local_data)::Bool =
    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 &&
    ld.gstack[_attvar_head_cell(ld)] != 0               # *valTermRef(LD->attvar.head)

# PORT: pl-proc.c retract_after_wakeup
# DIVERGES: the term is made by `PL_cons_functor`, where upstream unifies the new variable with `PL_unify_term`.
"Schedule the erasure of `clause` after the pending goals; false with the exception raised (pl-proc.c)."
function retract_after_wakeup(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}
)::Bool where {T}
    ref = PL_new_term_ref(ld)
    state = PL_new_term_ref(ld)
    erased = PL_new_term_ref(ld)
    dretract = mk_sym(T, Symbol("\$retract"))

    PL_unify_clref(gd, ld, ref, clause) || return false
    PL_put_atom(ld, erased, mk_sym(T, Symbol("false")))
    fd = lookupFunctorDef(ld.functors, _atom_word!(ld, dretract), 2)    # FUNCTOR_dretract2
    return PL_cons_functor(ld, state, fd, ref, erased) &&
           appendWakeupHook(ld, dretract, state)
end

# PORT: pl-proc.c clause_constraints_run
"Run the pending goals as a filter; false if they fail or raise, the exception pending (pl-proc.c)."
function clause_constraints_run(ld::PL_local_data)::Bool
    ex = PL_new_term_ref(ld)
    rc = foreignWakeup(ld, ex)

    !rc && !PL_is_variable(ld, ex) && PL_raise_exception(ld, ex)

    return rc && PL_exception(ld, 0) == 0
end

# PORT: pl-proc.c CONSTRAINTS_HOLD
"Whether the constraints of the pattern accept the clause just unified (pl-proc.c)."
@inline CONSTRAINTS_HOLD(ld::PL_local_data)::Bool =
    !WAKEUP_PENDING(ld) || clause_constraints_run(ld)

#=
(*) SYNC: 11.1.0 cdaee93dc 2fbf7f01d ce21e374f (pl-proc.c)

Clause GC keeps what is visible at the generations it marks: those of the frames running a predicate and those of the predicate access objects
(pushPredicateAccessObj()). The frame of retract/1 runs retract/1, so only its access objects protect what retract/1 uses: the clause it
erases, and ctx->chp, the next candidate, which it keeps until it is called again. ctx->chp may point into a clause index that a resize
replaced since; the old index is freed once every generation clause GC marks is after its replacement (free_lingering() in
cleanDefinition()). `dref` therefore keeps the generation at which firstClause() chose the index until retract/1 is done.

If another thread erased the first candidate (or an update event refused to erase it), retract/1 continues at the current generation. The
clauses that nextClause() then selects are known to be visible only at that generation, so a second access object publishes it first and stays
until retract/1 is done. If this happens again, a third access object publishes the newer generation, the second takes it and the third goes.
Clause GC marks the access objects of another thread under that thread's scan_lock, so this last step holds it: a scan sees the newer
generation in one of the two.

At the current generation, the candidates are the clauses after the one retract/1 lost, and ctx->chp does not suffice to find them: it was
chosen at the older generation, so it skips a clause that only the current generation sees, is NULL if the lost clause was the last candidate,
and may be in a clause index that was replaced or deleted since, which lacks the clauses added after that. retract/1 therefore walks again from
firstClause() to the lost clause, at the generation at which it found it, and continues from that clause at the current generation.
firstClause() only uses the current indexes, which receive every new clause. If this walk does not reach the lost clause (the index it chose was
filled after the clause was erased, or the predicate has no clauses left that are not erased), retract/1 continues in the clause list, which has
every clause. The lost clause is visible at a generation that an access object publishes, so its clause reference stays linked until
nextClause() has moved on.
=#

# PORT: pl-proc.c retract_find_lost
# DIVERGES: `argv` is the head's argument cells, `argv.p` 0 for an atom (upstream's NULL).
"""
Position `ctx.chp` at `lost`, which is visible at the generation of the environment frame, in a walk that has every clause added since
(pl-proc.c).
"""
function retract_find_lost(
    ld::PL_local_data{T}, ctx::retract_context{T}, lost::Clause{T}, argv::argv_cells
)::Nothing where {T}
    def = ctx.def::Definition{T}
    gen = generationFrame(ld.frames[ld.environment_frame])
    chp = ClauseChoice{T}(nothing, word(0))

    c = firstClause!(ld, argv, gen, def, chp)
    while c !== nothing
        if c.clause === lost
            ctx.chp.cref = c
            ctx.chp.key = chp.key
            return nothing
        end
        c = nextClause!(ld, chp, argv, gen, def)
    end

    acquire_def(ld, def)
    c = def.impl_clauses.first_clause
    while c !== nothing
        if c.clause === lost
            ctx.chp.cref = c
            ctx.chp.key = if argv.p != 0
                _argv_key(argv, Int(def.impl_clauses.primary_index))    # index_of_word(argv[primary_index])
            else
                word(0)
            end
            break
        end
        c = c.next
    end
    release_def(ld)
    return nothing
end

# PORT: pl-proc.c retract_move_generation
# DIVERGES: an access object is found by its index (`findPredicateAccessObj`) and stored again as a whole.
"`lost` was not erased by us: go to the current generation; the next candidate after it, or `nothing` (pl-proc.c). See (*) above."
@noinline function retract_move_generation(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ctx::retract_context{T}, lost::Clause{T},
    head::term_t, fid::Int
)::Union{Nothing, ClauseRef{T}} where {T}
    def = ctx.def::Definition{T}
    fr = ld.environment_frame
    moved = (ctx.flags & RETRACT_MOVED) != 0 ? findPredicateAccessObj(ld, def) : 0
    now = pushPredicateAccessObj!(ld, gd, def)

    now.predicate === nothing && return nothing         # exception ends retract/1
    PL_rewind_foreign_frame(ld, fid)
    argv = _head_argv(ld, def, head)                    # decompile() may have shifted
    retract_find_lost(ld, ctx, lost, argv)
    ld.frames[fr].generation = now.generation           # setGenerationFrameVal(environment_frame, now->generation)
    cref = nextClause!(ld, ctx.chp, argv, generationFrame(ld.frames[fr]), def)
    if cref !== nothing && cref.clause === lost         # an event refused to erase
        cref = nextClause!(ld, ctx.chp, argv, generationFrame(ld.frames[fr]), def)
    end
    if moved != 0
        lock(ld.scan_lock)
        try
            _set_def_ref!(
                ld.predicate_references, moved, definition_ref{T}(def, now.generation)
            )
            popPredicateAccess!(ld, def)
        finally
            unlock(ld.scan_lock)
        end
    else
        ctx.flags |= RETRACT_MOVED
    end

    return cref
end

# PORT: pl-proc.c retract as pl_retract1_va
# The pin cbf4e189 plus upstream fix ea1b569bd (BP2, a named backport): `cl` takes the SSU neck of the flags.
# (PRED_IMPL("retract", 1, retract, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the context is a record of `ld.retract_contexts`, its index the `REDO_PTR` context (design D3);
# `ctxbuf`, upstream's C-stack buffer, is the local data's scratch record `ld.retract_ctxbuf`,
# and `ctx === ctxbuf` is upstream's `ctx == &ctxbuf`. Only `retractClauseDefinition!` can run Prolog here (an event hook, a change of an
# incremental table), whose `retract/1` uses the same record: its fields are kept over that call.
# THE CLAUSE TERM IS ITS TWO SIDES (`decompile!`'s convention): upstream builds `cl` — the head when the
# body is `true`, else `Head :- Body` — and `decompile(clause, cl)`; a bare head matches a FACT only
# (`decompile` fails a rule against a term that is no `:-/2`, pl-comp.c:6308), so it is
# `UNIT_CLAUSE && decompileHead!`, and `Head :- Body` is `decompile!(clause, head, body)` (a fact's body
# unifies with `true`, pl-comp.c:6293-6302) of a fact or of a clause whose neck is `:-` (upstream's
# `PL_unify_functor(term, clause_functor(clause))`, pl-comp.c:6308, against the neck of the call's flags — the
# rebuilt `:-/2` until upstream's fix ea1b569bd, which gives `cl` the neck its SSU flags name:
# `retract((H => B))` removes an SSU clause); `cl` itself is not built. Upstream's `CLAUSE_SSU_FLAGS` test
# (pl-proc.c) is written as is (since SSU1). The functor and its
# `type_error(callable, Head)` are `get_head_functor`'s (the kernel's `PL_get_functor` takes any word;
# the callable test is upstream's `PL_get_functor`'s). `argv` is the head's argument cells
# (`_head_argv`), read where a search reads it. `protectCRef`/`unprotectCRef` are `(void)0` upstream
# without `O_DEBUG` (pl-proc.c:83-88); no `DEBUG` lines.
"`retract(+Clause)` (pl-proc.c): retract a clause that unifies with `Clause`, one per answer, on backtracking the next."
function pl_retract1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    term = PL__t0
    ctxbuf = ld.retract_ctxbuf
    pool = ld.retract_contexts

    if PL_foreign_control(PL__ctx) == FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)          # ctx = CTX_PTR
        ctx = pool.states[k]
        # unprotectCRef(ctx->chp.cref): (void)0
        free_retract_context!(ld, ctx, k)
        return FTRUE
    end

    gd = _query_gd(ld)
    fr = ld.environment_frame
    m = 0                                               # Module m = NULL
    cl = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    body = PL_new_term_ref(ld)

    ok, m, mref = PL_strip_module_ex_ref(gd, ld, term, m, cl)   # SYNC: 11.1.0 77c3148da
    ok || return FFALSE
    ok, m, flags = get_head_and_body_clause(gd, ld, cl, head, body, m)
    if !ok
        releaseModuleRef(mref)
        return FFALSE
    end
    PL_foreign_control(PL__ctx) != FRG_FIRST_CALL && releaseModuleRef(mref) # only needed to find proc
    bk, bw, _ = _deref_loc(ld, -(body + 1))
    # !(flags&CLAUSE_SSU_FLAGS) && PL_get_atom(body, &b) && b == ATOM_true: `cl` is the head, else `Neck(Head, Body)`
    cl_is_head =
        (flags & CLAUSE_SSU_FLAGS) == 0 && bk == DU_WORD &&
        bw == _atom_word!(ld, mk_sym(T, Symbol("true")))

    if PL_foreign_control(PL__ctx) == FRG_FIRST_CALL
        name, arity = get_head_functor(ld, head, 0)     # PL_get_functor(head, &fd), else ERR_TYPE callable
        if arity < 0
            releaseModuleRef(mref)
            return FFALSE
        end
        fd = sym_key(name)
        proc = isCurrentProcedureRef(ld, fd, arity, gd.modules[m])
        releaseModuleRef(mref)                          # see module GC
        if proc === nothing
            checkModifySystemProc(gd, ld, fd, arity)
            return FFALSE
        end

        def = getProcDefinition(gd, ld, proc)

        if (def.flags & P_FOREIGN) != 0
            rc = PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
            releaseProcedureRef(proc)
            return rc ? FTRUE : FFALSE
        end
        if (def.flags & P_DYNAMIC) == 0
            implicitDynamicProcedure(gd, ld, proc)      # fails or raises error (SYNC: 11.1.0 6a0388936)
            releaseProcedureRef(proc)
            return FFALSE                               # no clauses
        end

        # enterDefinition(def): (void)0 upstream
        dref = pushPredicateAccessObj!(ld, gd, def)
        releaseProcedureRef(proc)                       # def is now accessed
        dref.predicate === nothing && return FFALSE     # the error is pending
        # The frame's generation is the access object's, as upstream stores it (pl-proc.c:3179-3180), whatever generation the
        # frame took at the call (audit D-0713 (3): no assert that the two are equal).
        ld.frames[fr].generation = dref.generation      # setGenerationFrameVal(environment_frame, dref->generation)
        ctxbuf.chp.cref = nothing
        ctxbuf.chp.key = word(0)
        cref = firstClause!(
            ld, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def, ctxbuf.chp
        )
        if cref === nothing
            popPredicateAccess!(ld, def)
            # leaveDefinition(def): (void)0
            return FFALSE
        end

        ctx = ctxbuf
        ctx.def = def
        ctx.flags = 0
        k = 0
    else
        k = PL_foreign_context_address(PL__ctx)          # ctx = CTX_PTR
        ctx = pool.states[k]
        def = ctx.def::Definition{T}
        # unprotectCRef(ctx->chp.cref): (void)0
        cref = nextClause!(
            ld, ctx.chp, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def
        )
    end

    fid = PL_open_foreign_frame(ld)
    if fid == 0
        free_retract_context!(ld, ctx, k)
        return FFALSE
    end

    while cref !== nothing
        clause = cref.clause::Clause{T}

        # (clause->flags&CLAUSE_SSU_FLAGS) == (flags&CLAUSE_SSU_FLAGS) && decompile(clause, cl, 0)
        # decompile's PL_unify_functor(term, clause_functor(clause)) against the neck of the call's flags; a fact
        # (UNIT_CLAUSE) matches only `Head :- true`
        neck_ok =
            if (clause.flags & UNIT_CLAUSE) != 0
                (flags & CLAUSE_SSU_FLAGS) == 0
            else
                clause_functor(ld, clause.flags) == clause_functor(ld, flags)
            end
        matched =
            (clause.flags & CLAUSE_SSU_FLAGS) == (flags & CLAUSE_SSU_FLAGS) && if cl_is_head
                (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
            else
                neck_ok && decompile!(ld, clause, head, body)
            end
        if matched
            erased = if WAKEUP_PENDING(ld)              # erase after the constraints (SYNC: 11.1.0 bf84a5eca)
                retract_after_wakeup(gd, ld, clause) || break   # exception
                true
            else
                cref0, key0, flags0 = ctx.chp.cref, ctx.chp.key, ctx.flags
                done = try
                    retractClauseDefinition!(gd, ld, def, clause, true)
                catch                                   # a Julia error: see `_held_update_event`
                    ctx.def = def
                    ctx.flags = flags0
                    free_retract_context!(ld, ctx, k)
                    rethrow()
                end
                ctx.def = def                           # a nested retract/1 used `ctxbuf` too
                ctx.chp.cref = cref0
                ctx.chp.key = key0
                ctx.flags = flags0
                done
            end

            if erased || PL_foreign_control(PL__ctx) != FRG_FIRST_CALL
                if ctx.chp.cref === nothing             # deterministic last one
                    free_retract_context!(ld, ctx, k)
                    PL_close_foreign_frame(ld, fid)
                    return FTRUE
                end

                if ctx === ctxbuf                       # non-determinisic; save state
                    k = alloc_retract_context!(ld, ctx)
                    ctx = pool.states[k]
                end

                # protectCRef(ctx->chp.cref): (void)0
                PL_close_foreign_frame(ld, fid)
                return PL_retry_address(k)              # ForeignRedoPtr(ctx)
            elseif PL_exception(ld, 0) == 0
                # The clause was not erased, usually because another thread erased it first: continue at the current
                # generation. See (*) above.
                cref = retract_move_generation(gd, ld, ctx, clause, head, fid)
                continue
            end
        end

        PL_exception(ld, 0) != 0 && break

        PL_rewind_foreign_frame(ld, fid)
        cref = nextClause!(
            ld, ctx.chp, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def
        )
    end

    PL_close_foreign_frame(ld, fid)
    free_retract_context!(ld, ctx, k)
    return FFALSE
end

# PORT: pl-proc.c retractall as pl_retractall1_va
# (PRED_IMPL("retractall", 1, retractall, PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the work is `pl_retractall!` below (its permission checks are the ones here, done first with the Prolog error); the update
# events are `pl_retractall!`'s. Registered non-deterministic, as upstream, though the body never leaves a choice point:
# `vm_list(system:retractall(_))` shows it.
"`retractall(+Head)`: retract every clause whose head unifies with `Head`, creating the predicate dynamic if it is new (pl-proc.c)."
function pl_retractall1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    head = PL__t0
    thehead = PL_new_term_ref(ld)
    proc = get_procedure(gd, ld, head, GP_CREATE | GP_REF, thehead) # SYNC: 11.1.0 ff01f74d8
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)                           # THR-T15: the calling thread's instance
    if (def.flags & P_FOREIGN) != 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
        releaseProcedureRef(proc)
        return FFALSE
    end
    if (def.flags & P_DYNAMIC) == 0
        rc = implicitDynamicProcedure(gd, ld, proc)                 # nothing to retract (SYNC: 11.1.0 6a0388936)
        releaseProcedureRef(proc)
        return rc ? FTRUE : FFALSE
    end
    return pl_retractall!(gd, ld, def, thehead, proc) ? FTRUE : FFALSE  # releases `proc` once `def` is accessed
end

# PORT: pl-proc.c get_arity
# DIVERGES: returns the arity, or `nothing` with the error raised, where upstream writes it through `arity`.
"The arity in `t` plus `extra` (an integer not below 0, at most `maxarity` unless that is negative), or `nothing` with an error raised (pl-proc.c)."
function get_arity(
    ld::PL_local_data{T}, t::term_t, extra::Int, maxarity::Int
)::Union{Nothing, Int} where {T}
    a = PL_get_integer_ex(ld, t)
    a === nothing && return nothing
    if a < 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        return nothing
    end
    a += extra
    if maxarity >= 0 && a > maxarity
        PL_error(
            ld, "", 0, "limit is $maxarity, request = $a", ERR_REPRESENTATION,
            mk_sym(T, :max_procedure_arity)
        )
        return nothing
    end
    return a
end

# PORT: pl-proc.c do_abolish
# DIVERGES: the functor is its parts; `isCurrentFunctor` (no functor, so no procedure: success) is the lookup of the
# procedure itself, `checkModifySystemProc` of a name that has no functor having nothing to refuse.
"Abolish the procedure `atom`/`arity` of module `m` (pl-proc.c)."
function do_abolish(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, atom::term_t, arity::term_t
)::foreign_t where {T}
    name = PL_get_atom_ex(ld, atom)
    name === nothing && return FFALSE
    a = get_arity(ld, arity, 0, MAXARITY)
    a === nothing && return FFALSE

    checkModifySystemProc(gd, ld, sym_key(name), a) || return FFALSE
    proc = isCurrentProcedureRef(ld, sym_key(name), a, m)           # SYNC: 11.1.0 ff01f74d8
    proc === nothing && return FTRUE

    rc = try
        if truePrologFlag(ld, PLFLAG_ISO) && (proc.definition.flags & P_DYNAMIC) == 0
            PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
        else
            abolishProcedure!(gd, ld, proc, m)
        end
    finally                                             # (a Julia error too)
        releaseProcedureRef(proc)
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-proc.c pl_abolish
# (FRG("abolish", 2, pl_abolish, META), pl-ext.c:126)
# DIVERGES: the database is the query's (`_query_gd`); the module an index into its table.
"`abolish(:Name, +Arity)`: abolish the predicate `Name/Arity` (pl-proc.c)."
function pl_abolish(
    ld::PL_local_data{T}, name::term_t, arity::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    plain = PL_new_term_ref(ld)
    ok, m, mref = PL_strip_module_ref(gd, ld, name, 0, plain, 0)    # PL_strip_module_ref(name, &m, name, &mref, 0)
    ok || return FFALSE
    rc = try
        do_abolish(gd, ld, gd.modules[m], plain, arity)
    finally                                             # (a Julia error too)
        releaseModuleRef(mref)                          # see module GC (SYNC: 11.1.0 77c3148da)
    end

    return rc
end

# PORT: pl-proc.c pl_abolish1
# (FRG("abolish", 1, pl_abolish1, META|ISO), pl-ext.c:125)
# DIVERGES: as pl_abolish.
"`abolish(:PredicateIndicator)`: abolish the predicate `Name/Arity` (pl-proc.c)."
function pl_abolish1(ld::PL_local_data{T}, spec::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_new_term_ref(ld)
    arity = PL_new_term_ref(ld)
    plain = PL_new_term_ref(ld)

    ok, m, mref = PL_strip_module_ref(gd, ld, spec, 0, plain, 0)    # PL_strip_module_ref(spec, &m, spec, &mref, 0)
    ok || return FFALSE

    if !PL_is_functor(ld, plain, mk_sym(T, :/), 2)
        PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), plain)
        rc = FFALSE
    else
        _PL_get_arg(ld, 1, plain, name)
        _PL_get_arg(ld, 2, plain, arity)
        rc = try
            do_abolish(gd, ld, gd.modules[m], name, arity)
        catch                                           # a Julia error: see `_held_update_event`
            releaseModuleRef(mref)
            rethrow()
        end
    end
    releaseModuleRef(mref)                              # see module GC (SYNC: 11.1.0 77c3148da)

    return rc
end

# PORT: pl-proc.c pl_require
# (FRG("$require", 1, pl_require, META), pl-ext.c:133; pl-proc.c:3070-3077 at the pin 18168e62)
# DIVERGES: the database is the query's (`_query_gd`); `get_procedure` returns the procedure, or `nothing` with the error
# raised.
"`'\$require'(:Head)`: the procedure `Head` runs, made (undefined) where none is visible (pl-proc.c)."
function pl_require(ld::PL_local_data{T}, pred::term_t)::foreign_t where {T}
    gd = _query_gd(ld)

    if get_procedure(gd, ld, pred, GP_RESOLVE) === nothing
        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FFALSE : FTRUE
    end

    return FTRUE
end

# PORT: pl-proc.c pl_garbage_collect_clauses as pl_garbage_collect_clauses0
# (FRG("garbage_collect_clauses", 0, pl_garbage_collect_clauses, 0), pl-ext.c:171)
# DIVERGES: the database is the query's (`_query_gd`); `pl_garbage_collect_clauses!` is the Julia function.
"`garbage_collect_clauses`: collect the erased clauses nothing can see (pl-proc.c)."
pl_garbage_collect_clauses0(ld::PL_local_data{T}) where {T} =
    pl_garbage_collect_clauses!(_query_gd(ld), ld) ? FTRUE : FFALSE

# Upstream: pl-fli.c PL_strip_module_flags, as PL_strip_module_nocreate
# DIVERGES: `PL_strip_module_flags` with `SM_NOCREATE`; as `PL_strip_module` (the module an index into `gd`'s table, returned; `m` is NULL on entry) with the flag fixed to
# `SM_NOCREATE` (src/pl-modul.jl `stripModule_cells`): a qualifier naming no existing module makes the strip FAIL.
"""
    PL_strip_module_nocreate(gd, ld, raw, plain) -> (ok, m)

Put the term in `raw`, stripped of its atom `Module:` qualifiers, into `plain`, and return the module they name, which must
exist; with no qualifier the context module (pl-fli.c, pl-modul.c).
"""
function PL_strip_module_nocreate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, plain::term_t
)::Tuple{Bool, Int} where {T}
    k, w, q = _deref_loc(ld, -(raw + 1))                    # p = valTermRef(raw); deRef(p)
    if _is_colon2_word(ld, k, w)                            # hasFunctor(*p, FUNCTOR_colon2)
        ok, rc, m = stripModule_cells(gd, ld, -(raw + 1), SM_NOCREATE)
        ok || return (false, 0)
        _slot_link_loc!(ld, plain + 1, rc)                  # setHandle(plain, linkValI(p))
        return (true, m)
    end
    # *m = pinnedContextModule(environment_frame) (SYNC: 11.1.0 77c3148da)
    m = pinnedContextModule(gd, ld, ld.environment_frame).index
    raw != plain && _slot_link_loc!(ld, plain + 1, (k, w, q))
    return (true, m)
end

# ORIGINAL: PL_get_functor of a term that is a compound or a text atom; a number or a string has no functor (upstream's
# `PL_get_functor` fails for them: its `isTerm` and `isTextAtom` tests; the kernel's reads an atom word of any non-compound word).
"The `(name, arity)` of the compound or text atom `t` holds, else `nothing` (pl-fli.c `PL_get_functor`)."
function _cp_get_functor(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    (PL_is_compound(ld, t) || PL_is_atom(ld, t)) || return nothing
    return PL_get_functor(ld, t)
end

# PORT: pl-proc.c pl_current_predicate
# (FRG("\$c_current_predicate", 2, pl_current_predicate, NDET|META), pl-ext.c:132)
# DIVERGES: the state is a record of the local data's pool (`ld.cur_pred_enums`), its index the `REDO_PTR` context; the
# procedures are the keys of the module's table at the first call, in its order (upstream's hash order), each looked up again
# when its turn comes (one removed meanwhile is skipped). The database is the query's (`_query_gd`).
"`\$c_current_predicate(?Name, :Head)`: the predicates of a module, one per answer (pl-proc.c)."
function pl_current_predicate(
    ld::PL_local_data{T}, name::term_t, spec::term_t, ctx::control_t{T}
)::foreign_t where {T}
    pool = ld.cur_pred_enums
    ctl = PL_foreign_control(ctx)
    if ctl == FRG_CUTTED                                    # e = ForeignContextPtr(h); freeTableEnum(e)
        free_foreign_state!(pool, PL_foreign_context_address(ctx))
        return FTRUE
    end

    gd = _query_gd(ld)
    functor = PL_new_term_ref(ld)
    ok, mi = PL_strip_module_nocreate(gd, ld, spec, functor)
    ok || return FFALSE
    m = gd.modules[mi]

    n = PL_get_atom(ld, name)
    if n === nothing
        PL_is_variable(ld, name) || return FFALSE           # n = NULL_ATOM
    end
    f = _cp_get_functor(ld, functor)
    if f === nothing
        PL_is_variable(ld, functor) || return FFALSE        # f = 0
    end

    if ctl == FRG_FIRST_CALL
        if f !== nothing
            proc = get(m.procedures, (sym_key(f[1]), f[2]), nothing)    # SYNC: 11.1.0 ff01f74d8
            (
                proc !== nothing &&
                (!isVolatileProcedure(proc) || (@atomic proc.references) > 0)
            ) || return FFALSE
            return PL_unify_atom(ld, name, f[1]) ? FTRUE : FFALSE   # PL_unify_atom(name, nameFunctor(f))
        end
        idx = alloc_foreign_state!(pool)                    # e = newTableEnumWP(m->procedures)
        e = pool.states[idx]
        resize!(e.keys, 0)
        append!(e.keys, keys(m.procedures))
        e.next = 1
    else                                                    # FRG_REDO: e = ForeignContextPtr(h)
        idx = PL_foreign_context_address(ctx)
        e = pool.states[idx]
    end

    while e.next <= length(e.keys)                          # advanceTableEnum(e, NULL, &tv)
        key = e.keys[e.next]
        e.next += 1
        proc = get(m.procedures, key, nothing)
        proc === nothing && continue
        # report if called from code for undefined property (SYNC: 11.1.0 ff01f74d8)
        isVolatileProcedure(proc) && (@atomic proc.references) == 0 && continue
        fname = proc.definition.name                        # fdef->name
        (n !== nothing && sym_key(n) != sym_key(fname)) && continue
        PL_unify_atom(ld, name, fname) || continue
        PL_unify_functor(ld, functor, fname, proc.definition.arity) || continue
        return PL_retry_address(idx)                        # ForeignRedoPtr(e)
    end

    free_foreign_state!(pool, idx)                          # freeTableEnum(e)
    return FFALSE
end

# ORIGINAL (PR1): the `clean:` label of pl-proc.c `current_predicate`, on a pool record: the table and module enumerations,
# the module's counted reference, and the state itself. Every exit of the kernel's function after the record is made passes here.
"Free what the `cur_enum` at index `idx` of `ld.cur_enums` holds, and the record itself."
function _cur_enum_clean!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, idx::Int
)::Nothing where {T}
    pool = ld.cur_enums
    e = pool.states[idx]
    e.emod != 0 && freeModuleEnum(gd, ld, e.emod)           # if ( e->emod ) freeModuleEnum(e->emod)
    releaseModuleRef(e.mref)                                # releaseModuleRef(e->mref) (SYNC: 11.1.0 77c3148da)
    e.mref = nothing                                        # the record is reused
    free_foreign_state!(pool, idx)                          # freeForeignState(e, sizeof(*e))
    return nothing
end

# PORT: pl-proc.c current_predicate as pl_current_predicate1_va
# (PRED_IMPL("current_predicate", 1, current_predicate, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the state is a record of the local data's pool (`ld.cur_enums`), its index the `REDO_PTR` context, made at the
# start of the module set-up (upstream builds `e0` on the C stack and copies it at the end) and freed at every exit that follows
# (upstream's `return false` after a first `advanceModuleEnum` or `acquireModule` that finds no module returns before its
# `clean:`; here the module enumeration is freed); the procedure table is the keys at the moment a module's turn comes, in its
# order (upstream's hash order), each looked up again when its turn comes. The database is the query's (`_query_gd`); the
# modules are indices into its table.
"`current_predicate(:PredicateIndicator)`: the predicates that are defined and visible, one per answer (pl-proc.c)."
function pl_current_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pool = ld.cur_enums
    ctl = PL_foreign_control(PL__ctx)
    gd = _query_gd(ld)
    spec = PL__t0
    mt = 0                                                  # term_t mt = 0: module-term
    nt = 0                                                  # name-term
    at = 0                                                  # arity-term
    aextra = 0

    if ctl != FRG_CUTTED
        pi = PL_copy_term_ref(ld, spec)
        nt = PL_new_term_ref(ld)
        at = PL_new_term_ref(ld)

        colon = mk_sym(T, :(:))
        while PL_is_functor(ld, pi, colon, 2)
            mt == 0 && (mt = PL_new_term_ref(ld))
            _PL_get_arg(ld, 1, pi, mt)
            _PL_get_arg(ld, 2, pi, pi)
        end

        if PL_is_functor(ld, pi, mk_sym(T, :/), 2)
            _PL_get_arg(ld, 1, pi, nt)
            _PL_get_arg(ld, 2, pi, at)
        elseif PL_is_functor(ld, pi, mk_sym(T, Symbol("//")), 2)
            _PL_get_arg(ld, 1, pi, nt)
            _PL_get_arg(ld, 2, pi, at)
            aextra = 2
        elseif PL_is_variable(ld, pi)
            a = PL_new_term_ref(ld)
            fdiv = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :/)), 2)
            (a != 0 && PL_cons_functor(ld, a, fdiv, nt, at) && PL_unify(ld, pi, a)) ||
                return FFALSE
        else
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
            return FFALSE
        end
    end

    if ctl == FRG_FIRST_CALL
        ename = PL_get_atom(ld, nt)
        if ename === nothing && !PL_is_variable(ld, nt)
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
            return FFALSE
        end
        earity = PL_get_integer(ld, at)
        if earity !== nothing
            if earity < 0
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), at)
                return FFALSE
            end
            earity += aextra
        else
            if !PL_is_variable(ld, at)
                PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
                return FFALSE
            end
            earity = -1
        end

        idx = alloc_foreign_state!(pool)                    # e = allocForeignState; every field is set again
        e = pool.states[idx]
        e.name = ename
        e.arity = earity
        e.has_functor = ename !== nothing && earity >= 0    # if ( e->name && e->arity >= 0 )
        e.has_functor && PL_new_functor_sz(ld, ename::T, earity)    # e->functor = PL_new_functor(...): made, and permanent
        e.mref = nothing
        e.module_ = 0
        e.super = 0
        e.has_epred = false
        resize!(e.epred_keys, 0)
        e.epred_next = 1
        e.emod = 0

        if mt != 0
            if PL_is_variable(ld, mt)
                e.emod = newModuleEnum(ld, 0)
                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
                if mm === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                e.module_ = mm.index
            else
                mname = PL_get_atom_ex(ld, mt)
                if mname === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                mm, e.mref = acquireModuleRef(gd, mname)
                if mm === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                e.module_ = mm.index
            end
        else
            e.module_ = if ld.environment_frame != 0
                contextModule(gd, ld, ld.environment_frame)
            else
                MODULE_user(gd).index
            end
            e.super = e.module_
        end

        if e.has_functor
            if e.emod == 0                                  # fully specified
                rval = hasVisibleProcedure(
                    gd, ld, e.name::T, e.arity, gd.modules[e.module_]
                )
                _cur_enum_clean!(gd, ld, idx)
                return rval ? FTRUE : FFALSE
            end
        else
            e.has_epred = true                              # e->epred = newTableEnumWP(e->module->procedures)
            append!(e.epred_keys, keys(gd.modules[e.module_].procedures))
        end
    elseif ctl == FRG_REDO
        idx = PL_foreign_context_address(PL__ctx)           # e = CTX_PTR
        e = pool.states[idx]
    else                                                    # FRG_CUTTED
        _cur_enum_clean!(gd, ld, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    system = sym_key(mk_sym(T, :system))
    while true
        mod = gd.modules[e.module_]
        if e.has_functor                                    # _M:foo/2
            if hasVisibleProcedure(gd, ld, e.name::T, e.arity, mod)
                PL_unify_atom(ld, mt, mod.atom)

                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
                if mm !== nothing
                    e.module_ = mm.index
                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                else
                    _cur_enum_clean!(gd, ld, idx)
                    return FTRUE
                end
            end
        else
            # e->epred enumerates the table of `e->super` once the walk moved to a super module (else of `e->module`)
            tmod = e.super != 0 ? gd.modules[e.super] : mod
            while e.epred_next <= length(e.epred_keys)      # advanceTableEnum(e->epred, &tk, &tv)
                f = e.epred_keys[e.epred_next]
                proc = get(tmod.procedures, f, nothing)
                e.epred_next += 1
                proc === nothing && continue
                fdname = proc.definition.name               # fd = valueFunctor(f)
                fdarity = proc.definition.arity

                if (e.name === nothing || sym_key(e.name::T) == sym_key(fdname)) &&
                    (e.arity < 0 || e.arity == fdarity) &&
                    fdarity >= aextra &&
                    !isVolatileProcedure(proc) &&
                    acquireTableProcedure(tmod, f, proc)    # (SYNC: 11.1.0 ff01f74d8)
                    defined = isDefinedProcedure(gd, proc)

                    releaseProcedureRef(proc)
                    defined || continue
                    mt != 0 && PL_unify_atom(ld, mt, mod.atom)
                    e.name === nothing && PL_unify_atom(ld, nt, fdname)
                    e.arity < 0 && PL_unify_integer(ld, at, fdarity - aextra)

                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                end
            end
        end

        if e.emod != 0                                      # enumerate all modules
            mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
            while mm !== nothing                            # skip hidden modules
                (SYSTEM_MODE(ld) || mm.name == system || sym_key(mm.class) != system) &&
                    break
                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
            end
            if mm !== nothing
                e.super = e.module_ = mm.index
            else
                break
            end
        elseif !e.has_functor && e.super != 0
            supers = @atomic :acquire gd.modules[e.super].supers    # read once: another thread may give the module new ones
            isempty(supers) && break                        # finished all modules
            e.super = supers[1]                             # advance to user-modules
        # TBD upstream: handle multiple supers
        else
            break                                           # finished all modules
        end

        if !e.has_functor
            resize!(e.epred_keys, 0)                        # freeTableEnum; newTableEnumWP(e->super->procedures)
            append!(e.epred_keys, keys(gd.modules[e.super].procedures))
            e.epred_next = 1
        end
    end

    _cur_enum_clean!(gd, ld, idx)
    return FFALSE
end

# PORT: pl-proc.c unify_meta_argument
# DIVERGES: the database's atoms are terms of the type `T` (`mk_sym`); `ld` is an argument.
"Unify argument `i` (from 0) of the term `head` with the meta-argument specifier of `def`'s argument `i` (pl-proc.c)."
function unify_meta_argument(
    ld::PL_local_data{T}, head::term_t, def::Definition{T}, i::Int
)::Bool where {T}
    arg = PL_new_term_ref(ld)
    m = ((@atomic :acquire def.impl_clauses.args)::Vector{arg_info})[i + 1].meta

    _PL_get_arg(ld, i + 1, head, arg)
    if m < 10
        return PL_unify_integer(ld, arg, Int(m))
    else
        a = if m == MA_META
            Symbol(":")
        elseif m == MA_VAR
            Symbol("-")
        elseif m == MA_ANY
            Symbol("?")
        elseif m == MA_NONVAR
            Symbol("+")
        elseif m == MA_HAT
            Symbol("^")
        elseif m == MA_DCG
            Symbol("//")
        else
            error("unify_meta_argument: meta specifier $m")      # assert(0)
        end
        return PL_unify_atom(ld, arg, mk_sym(T, a))
    end
end

# PORT: pl-proc.c unify_meta_pattern
"Unify `head` with the meta-predicate pattern of `proc`, e.g. `maplist(2, ?, ?)` (pl-proc.c)."
function unify_meta_pattern(
    ld::PL_local_data{T}, proc::Procedure{T}, head::term_t
)::Bool where {T}
    def = proc.definition
    if PL_unify_functor(ld, head, def.name, def.arity)
        for i in 0:(def.arity - 1)
            unify_meta_argument(ld, head, def, i) || return false
        end
        return true
    end
    return false
end

# PORT: pl-proc.c num_visible_clauses
# DIVERGES: the database is an argument and `rules` is `key == ATOM_number_of_rules`. `LD->reload.generation` is the
# calling thread's: `_reload_generation` in the method that has the database only, `ld.reload_generation` in the other.
"The number of clauses (or of rules) of `def` the current generation sees (pl-proc.c)."
function num_visible_clauses(
    gd::PL_global_data{T}, def::Definition{T}, rules::Bool
)::Int where {T}
    count = Int(
        rules ? def.impl_clauses.number_of_rules : def.impl_clauses.number_of_clauses
    )

    if count > 0 && (_reload_generation(gd) != GEN_INVALID || (def.flags & P_DYNAMIC) != 0)
        gen = current_generation(gd, def)

        count = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) &&
                visibleClause(cl, gen, _reload_generation(gd))
                count += 1
            end
            c = c.next
        end
    end

    return count
end
"`num_visible_clauses` for the local data `ld`: the transaction's generation inside a transaction (pl-proc.c)."
function num_visible_clauses(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, rules::Bool
)::Int where {T}
    count = Int(
        rules ? def.impl_clauses.number_of_rules : def.impl_clauses.number_of_clauses
    )

    if count > 0 && (ld.reload_generation != GEN_INVALID || (def.flags & P_DYNAMIC) != 0)
        gen = current_generation(gd, ld, def)

        count = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) && visibleClause(ld, cl, gen)
                count += 1
            end
            c = c.next
        end
    end

    return count
end

# PORT: pl-proc.c sizeof_predicate
# DIVERGES: the numbers are upstream's `sizeof`s on a 64-bit build, not this kernel's struct sizes (as `SIZEOF_PROC`); a word is 8 bytes.
# No `acquire_def`: the walk reads only what Julia keeps, see `acquire_def`.
"The size in bytes of `def`, its supervisor, its clauses and its clause indexes (pl-proc.c)."
function sizeof_predicate(def::Definition{T})::Int where {T}
    size = SIZEOF_DEFINITION                                # sizeof(*def)

    size += sizeof_supervisor(def.code_data, def.codes)     # sizeof_supervisor(def->codes): 0 for a shared block

    if (def.flags & P_FOREIGN) == 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
            c = c.next
        end

        size += sizeofClauseIndexes(def)
    end

    return size
end

# PORT: pl-proc.c sizeof_erased_clauses
# DIVERGES (PIN1, D-0447 item 4): upstream's function is this sum (the erased clauses still in the definition's list, `sizeofClause(code_size)`
# plus `SIZEOF_CREF_CLAUSE` each) between `acquire_def` and `release_def` (none here: the walk reads only what Julia keeps, see `acquire_def`); `GD->clauses.erased_size`
# is the running total of the same sizes (`considerClauseGC!`), and this per-definition sum answers `erased_clause_space` of one predicate. The size is in the kernel's bytes: 8 a word of `sizeofClause`, over the kernel's own code words.
"The size in bytes of the erased clauses `def` still lists, those clause GC has not yet unlinked (pl-proc.c)."
function sizeof_erased_clauses(def::Definition{T})::Int where {T}
    size = 0
    c = def.impl_clauses.first_clause
    while c !== nothing
        cl = c.clause::Clause{T}
        if (cl.flags & CL_ERASED) != 0
            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
        end
        c = c.next
    end
    return size
end

# PORT: pl-proc.c $get_predicate_attribute as pl_get_predicate_attribute3_va
# (PRED_IMPL("$get_predicate_attribute", 3, get_predicate_attribute, PL_FA_TRANSPARENT))
# DIVERGES: `last_modified_generation` is `def.last_modified` (pl-proc.c:3690-3699; since THR-A29, `setLastModifiedPredicate!` writes it);
# the tabling keys (`tbl_is_predicate_attribute`) are `tbl_get_predicate_attribute`'s (src/pl-tabling.jl), which fails for a
# definition without `tabling` properties, as upstream does.
# Since THR-T15 `number_of_clauses`, `last_modified_generation`, `number_of_rules`, `size` and `erased_clauses`/`erased_clause_space` read
# `getProcDefinition(proc)` (the thread's instance of a thread-local predicate), as upstream does; the other keys read the shared definition.
# SYNC: 11.1.0 ff01f74d8 77c3148da: used by the autoloader, the error handling of undefined predicates and predicate_property/2, so we do not
# pin the module or, if the module is not pinned, the procedure (see procedure and module GC).
"`'\$get_predicate_attribute'(:Head, +Key, -Value)`: a property of the predicate `Head` names (pl-proc.c)."
function pl_get_predicate_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred, what, value = PL__t0, PL__t0 + 1, PL__t0 + 2
    head = PL_new_term_ref(ld)

    ok, mi, ref = PL_strip_module_ref(gd, ld, pred, 0, head, 0)
    ok || return FFALSE
    module_ = gd.modules[mi]
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE

    if ref === nothing                                  # pinned module: avoid refs
        proc = visibleProcedure(gd, fd[1], fd[2], module_)
        if proc === nothing
            proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)
            proc === nothing && return FFALSE
        end
        return get_predicate_attribute(gd, ld, module_, proc, what, value)
    end

    proc = visibleProcedureRef(gd, ld, fd[1], fd[2], module_)
    if proc === nothing
        proc = isCurrentProcedureRef(ld, sym_key(fd[1]), fd[2], module_)
    end
    rc = FFALSE
    if proc !== nothing
        rc = get_predicate_attribute(gd, ld, module_, proc, what, value)
        releaseProcedureRef(proc)
    end
    releaseModuleRef(ref)

    return rc
end

# PORT: pl-proc.c get_predicate_attribute
# SYNC: 11.1.0 ff01f74d8
"The property `what` of `proc`, as seen from `module_`, unified with `value` (pl-proc.c)."
function get_predicate_attribute(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::module_t{T}, proc::Procedure{T},
    what::term_t, value::term_t
)::foreign_t where {T}
    def = proc.definition

    key = PL_get_atom(ld, what)
    if key === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :atom), what)
        return FFALSE
    end
    k = sym_key(key)
    clist = def.impl_clauses

    if k == sym_key(mk_sym(T, :imported))
        module_.index == def.module_ && return FFALSE
        return PL_unify_atom(ld, value, gd.modules[def.module_].atom) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :indexed))
        idef = getProcDefinition(gd, ld, proc)     # unify_index_pattern(proc, value)
        return unify_index_pattern(ld, idef, value) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :meta_predicate))
        (def.flags & P_META) == 0 && return FFALSE
        return unify_meta_pattern(ld, proc, value) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :exported))
        return if PL_unify_integer(ld, value, isPublicModule(module_, proc) ? 1 : 0)
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :defined))
        d = isDefinedProcedure(gd, proc) ? 1 : 0
        return PL_unify_integer(ld, value, d) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :line_count)) || k == sym_key(mk_sym(T, :file))
        rc = false
        if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
            if clist.first_clause !== nothing
                clause = clist.first_clause.clause::Clause{T}
                line = Int(clause.line_no % Int32)          # int line
                if line != 0
                    if k == sym_key(mk_sym(T, :line_count))
                        rc = PL_unify_integer(ld, value, line)
                    else
                        sf = indexToSourceFile(gd, clause.source_no)
                        sf === nothing || (rc = PL_unify_atom(ld, value, sf.name))
                    end
                end
            end
        end
        return rc ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :foreign))
        return if PL_unify_integer(ld, value, (def.flags & P_FOREIGN) != 0 ? 1 : 0)
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :number_of_clauses))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance
        num_clauses = num_visible_clauses(gd, ld, def, false)
        num_clauses == 0 && (def.flags & P_DYNAMIC) == 0 && return FFALSE
        return PL_unify_int64(ld, value, num_clauses) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :last_modified_generation))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        g = if (def.flags & P_TRANSACT) != 0 && ld.transaction.generation != 0     # pl-proc.c:3696-3697
            Int(
                transaction_last_modified_predicate(ld, def, def.last_modified)
            )
        else
            Int(def.last_modified)
        end
        return PL_unify_int64(ld, value, g) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :number_of_rules))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) == 0 &&
            return FFALSE
        return if PL_unify_integer(ld, value, num_visible_clauses(gd, ld, def, true))
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :size))
        def = getProcDefinition(gd, ld, proc)
        return PL_unify_integer(ld, value, sizeof_predicate(def)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :erased_clauses)) ||
        k == sym_key(mk_sym(T, :erased_clause_space))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        clist = def.impl_clauses
        clist.erased_clauses == 0 && return FFALSE
        if k == sym_key(mk_sym(T, :erased_clauses))
            return PL_unify_int64(ld, value, Int(clist.erased_clauses)) ? FTRUE : FFALSE
        end
        return PL_unify_int64(ld, value, sizeof_erased_clauses(def)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :primary_index))
        if !clist.pindex_verified
            PL_LOCK(gd, L_PREDICATE)                    # LOCKDEF(def) (pl-proc.c:3726-3728)
            try
                update_primary_index!(gd, def, ld.reload_generation, gd.clause_index)
            finally
                PL_UNLOCK(gd, L_PREDICATE)
            end
        end
        if !clist.unindexed
            return if PL_unify_integer(ld, value, Int(clist.primary_index) + 1)
                FTRUE
            else
                FFALSE
            end
        end
        return FFALSE
    elseif _tbl_is_predicate_attribute(T, k)
        return tbl_get_predicate_attribute(ld, def, key, value) ? FTRUE : FFALSE
    else
        att = attribute_mask(ld, key)
        att == 0 && return FFALSE
        return PL_unify_integer(ld, value, (def.flags & att) != 0 ? 1 : 0) ? FTRUE : FFALSE
    end
end

# PORT: pl-tabling.c tbl_is_predicate_attribute as _tbl_is_predicate_attribute
# (pl-tabling.c:11494-11508 at the pin, declared in pl-tabling.h)
# DIVERGES: the key is the atom's `sym_key` (a `UInt64`) and the term type comes first, `mk_sym` interns the eleven names; the
# eleven attributes and the answer are those of upstream's `||` chain.
"Whether `k` (an atom's `sym_key`) is a tabling attribute of a predicate (pl-tabling.c)."
function _tbl_is_predicate_attribute(::Type{T}, k::UInt64)::Bool where {T}
    return k in (
        sym_key(mk_sym(T, :abstract)), sym_key(mk_sym(T, :subgoal_abstract)),
        sym_key(mk_sym(T, :answer_abstract)), sym_key(mk_sym(T, :max_answers)),
        sym_key(mk_sym(T, :monotonic)), sym_key(mk_sym(T, :incremental)),
        sym_key(mk_sym(T, :tshared)), sym_key(mk_sym(T, :opaque)),
        sym_key(mk_sym(T, :lazy)),
        sym_key(mk_sym(T, :tabled)), sym_key(mk_sym(T, :tabled_variant))
    )
end

# PORT: pl-proc.c get_predicate_attribute as _predicate_number_of_clauses
# (swipl-devel cbf4e189, src/pl-proc.c:3648-3657, the ATOM_number_of_clauses branch of PRED_IMPL
# `'$get_predicate_attribute'`/3 :3577)
# DIVERGES: that one key, as a function of the definition (the T1 reader of src/boot_image.jl calls it); the predicate
# itself is not registered here.
"The `number_of_clauses` attribute of `def`, or `nothing` where upstream's attribute fails (pl-proc.c:3648-3658)."
function _predicate_number_of_clauses(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, Int} where {T}
    (def.flags & P_FOREIGN) != 0 && return nothing
    n = num_visible_clauses(gd, def, false)
    (n == 0 && (def.flags & P_DYNAMIC) == 0) && return nothing
    return n
end

# PORT: pl-index.c $set_candidate_indexes as pl_set_candidate_indexes2_va
# (PRED_IMPL("$set_candidate_indexes", 2, set_candidate_indexes, PL_FA_TRANSPARENT); pl-index.c:3538-3553 at the pin)
# Here and not in src/pl-index.jl because `PL_local_data` is defined after that file. `set_candidate_indexes!` takes `L_PREDICATE`, as upstream (`lock` is true).
# DIVERGES: when `Max` is negative upstream names `A3` in `PL_domain_error` — a term reference past the two arguments of
# this predicate (swipl 10.1.20 raises an API error there); the culprit here is `A2`, the `Max` given.
# DIVERGES: a foreign definition's clause list is its (empty) `impl_clauses` here; upstream reads the `impl` union of such a
# definition as a clause list (swipl 10.1.20 stops with a fatal error on `'$set_candidate_indexes'(write/1, 10)`).
"`'\$set_candidate_indexes'(:PI, +Max)` (pl-index.c): set at most `Max` candidate indexes of the predicate, realised on first use."
function pl_set_candidate_indexes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    proc = get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)     # get_procedure(A1, &proc, 0, GP_RESOLVE|GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = proc.definition
    maxn = PL_get_integer_ex(ld, A2)
    maxn === nothing && return FFALSE
    if maxn < 0
        PL_domain_error(ld, "not_less_than_zero", A2)       # (A3 upstream: see the DIVERGES above)
        return FFALSE
    end
    made = set_candidate_indexes!(gd, def, def.impl_clauses, maxn, true, gd.clause_index)
    return made ? FTRUE : FFALSE
end

# PORT: pl-index.c init_dict_keys
# DIVERGES: upstream fills the static atom globals `i_keys[4]`, `i_tag_hash_info` and `i_tag_arg_info` once (`if ( !i_tag_arg_info )`); the
# atoms are terms of the term type here (`mk_sym(T, name)`, interned by name), so they are made on each call and returned, the keys
# `speedup, ln_buckets, list, arguments` in `keys` as `i_keys[0..3]`. Under a second thread: nothing is shared, each call builds its own
# values (upstream's one-time fill is a benign race on equal atoms). Under GC: the atoms' lifetime belongs to the term layer; upstream's
# atoms are never unregistered, here nothing is registered until PL_put_dict's `_atom_word!`.
"The atoms `\$candidate_indexes/3` builds its dicts with: `(keys, hash_info, arg_info)` (pl-index.c)."
function init_dict_keys(::Type{T}) where {T}
    keys = T[
        mk_sym(T, :speedup), mk_sym(T, :ln_buckets), mk_sym(T, :list), mk_sym(T, :arguments)
    ]
    return (keys=keys, hash_info=mk_sym(T, :hash_info), arg_info=mk_sym(T, :arg_info))
end

# PORT: pl-index.c put_args
"Make term reference `t` hold the list of the leading non-zero arguments in `args` (pl-index.c)."
function put_args(
    ld::PL_local_data{T}, t::term_t, args::NTuple{MAX_MULTI_INDEX, iarg_t}
)::Bool where {T}
    n = 0                                                   # for(ep=args; ep-args < MAX_MULTI_INDEX && *ep; ep++)
    while n < MAX_MULTI_INDEX && args[n + 1] != 0
        n += 1
    end
    PL_put_nil(ld, t)
    el = PL_new_term_ref(ld)
    el == 0 && return false
    while n > 0                                             # while( ep > args ) { ep--; ...
        (PL_put_integer(ld, el, Int(args[n])) && PL_cons_list(ld, t, el, t)) || return false
        n -= 1
    end
    PL_reset_term_refs(ld, el)

    return true
end

# PORT: pl-index.c put_hints
# DIVERGES: `hints->speedup` is a `Float32` here, widened by `Float64(..)` as the C `float` is to `double` in PL_put_float.
"Make term reference `t` hold `hash_info{speedup:S, ln_buckets:L, list:B, arguments:Args}` for `hints` (pl-index.c)."
function put_hints(ld::PL_local_data{T}, t::term_t, hints::hash_hints)::Bool where {T}
    ks = init_dict_keys(T)
    values = PL_new_term_refs(ld, 4)
    rc = (
        values != 0 &&
        PL_put_float(ld, values + 0, Float64(hints.speedup)) &&
        PL_put_integer(ld, values + 1, Int(hints.ln_buckets)) &&
        PL_put_bool(ld, values + 2, hints.list) &&
        put_args(ld, values + 3, hints.args) &&
        PL_put_dict(ld, t, ks.hash_info, 4, ks.keys, values)
    )
    if rc
        PL_reset_term_refs(ld, values)
    end

    return rc
end

# PORT: pl-index.c $candidate_indexes as pl_candidate_indexes3_va
# (PRED_IMPL("$candidate_indexes", 3, candidate_indexes, PL_FA_TRANSPARENT); pl-index.c:3608-3655 at the pin)
# Here, as `pl_set_candidate_indexes2_va`, because `PL_local_data` is defined after src/pl-index.jl.
# DIVERGES: upstream `malloc`s the `max` hints and `free`s them on every path (`PL_no_memory()` when `malloc` fails); here a Julia
# vector, no allocation failure. Under a second thread: the vector is local to the call, nothing is shared; the predicate takes no lock, as upstream's does not. Under GC: the vector's lifetime belongs to the GC; nothing is freed by hand.
# DIVERGES: a foreign definition's clause list is its (empty) `impl_clauses` here; upstream reads the `impl` union of such a
# definition as a clause list (as for `$set_candidate_indexes`).
"`'\$candidate_indexes'(:PI, -Indexes, +Max)` (pl-index.c): the list of at most `Max` `hash_info` dicts `candidate_indexes!` would pick, best first."
function pl_candidate_indexes3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    proc = get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)     # get_procedure(A1, &proc, 0, GP_RESOLVE|GP_NAMEARITY)
    proc === nothing && return FFALSE
    maxn = PL_get_integer_ex(ld, A3)
    maxn === nothing && return FFALSE
    if maxn < 0
        PL_domain_error(ld, "not_less_than_zero", A3)
        return FFALSE
    end

    hints = hash_hints[]                                    # malloc(sizeof(*hints)*max): grows, see `_hint_at!`
    def = proc.definition
    ac = def.arity > MAXINDEXARG ? MAXINDEXARG : def.arity
    ctx = index_context{T}(
        global_generation(gd), def, nothing, 0, _TOP_POSITION, false, GEN_INVALID, nothing,
        gd.clause_index
    )   # as in set_candidate_indexes! (the generation: SYNC: 11.1.0 bc07dc370)
    _, n = candidate_indexes!(gd, ac, def.impl_clauses, hints, maxn, ctx)

    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    rc = true
    for i in 1:n
        if !put_hints(ld, tmp, hints[i]) ||
            !PL_unify_list(ld, tail, head, tail) ||
            !PL_unify(ld, head, tmp)
            rc = false
            break
        end
    end
    rc = rc && PL_unify_nil(ld, tail)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-index.c BeginPredDefs as PL_predicates_from_index
# DIVERGES: the table is here and not in src/pl-index.jl (see its functions above); every entry takes the variable-argument
# convention; `META` is `PL_FA_TRANSPARENT`.
"pl-index.c's registration table (`BeginPredDefs(index)`, pl-index.c:4136-4139)."
const PL_predicates_from_index = (
    PL_extension(
        "\$candidate_indexes", 3, pl_candidate_indexes3_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT
    ),
    PL_extension(
        "\$set_candidate_indexes", 2, pl_set_candidate_indexes2_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT
    )
)

# PORT: pl-proc.c activePredicate
# DIVERGES: the NULL-terminated array is a vector (its end is its length), `nothing` for a
# NULL array.
"Whether `def` is one of `defs`, the definitions an operation is active on (pl-proc.c)."
function activePredicate(
    defs::Union{Nothing, Vector{Definition{T}}}, def::Definition{T}
)::Bool where {T}
    if defs !== nothing
        for d in defs
            d === def && return true
        end
    end
    return false
end

# PORT: pl-proc.c $local_definitions as pl_local_definitions2_va
# (PRED_IMPL("$local_definitions", 2, local_definitions, PL_FA_TRANSPARENT), pl-proc.c:4232-4290 at the pin; O_ENGINES; THR-T14)
# DIVERGES: the block walk reads the atomic slots of `local_definitions` (src/pl-incl.jl); `PL_unify_term(pair, PL_FUNCTOR, FUNCTOR_minus2, ...)` is
# `_message_term` and `PL_unify`; a predicate that has no `local_` vector (every predicate until THR-T15) answers `[]`.
"`'\$local_definitions'(:Head, -List)`: `ThreadId-ClauseCount` for every thread that has a localised instance of the thread-local predicate `Head` with clauses (pl-proc.c)."
function pl_local_definitions2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, A1, 0, head)
    ok || return FFALSE
    module_ = gd.modules[mi]
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], module_)
    if proc === nothing
        proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)
        proc === nothing && return FFALSE
    end
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE

    tit = PL_new_term_ref(ld)
    pair = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, A2)

    ldefs = def.local_
    if ldefs !== nothing
        for b in 0:(MAX_BLOCKS - 1)
            d0 = @atomic :acquire ldefs.blocks[b + 1].v
            d0 === nothing && continue
            bs = 1 << b
            for tid in bs:(2 * bs - 1)
                d0[tid - bs + 1] === nothing && continue
                rc = true
                PL_LOCK(gd, L_THREAD)
                try
                    ldef = d0[tid - bs + 1]
                    if ldef !== nothing
                        cc = Int(ldef.impl_clauses.number_of_clauses)
                        if cc != 0 && (rc = PL_unify_list(ld, list, pair, list))
                            info = gd.thread.infos[tid]::PL_thread_info{T}
                            rc =
                                PL_put_variable(ld, tit) &&
                                unify_thread_id(ld, tit, info) &&
                                PL_unify(
                                    ld, pair, _message_term(ld, :-, tit, _err_int(ld, cc))
                                )
                        end
                    end
                finally
                    PL_UNLOCK(gd, L_THREAD)
                end
                rc || return FFALSE
            end
        end
    end
    return PL_unify_nil(ld, list) ? FTRUE : FFALSE
end

# PORT: pl-proc.c $cgc_params as pl_cgc_params6_va
# (PRED_IMPL("$cgc_params", 6, cgc_params, 0); pl-proc.c:2333-2343 at the pin 18168e62)
# DIVERGES: the three factors are `gd.clauses_cgc_space_factor` / `_stack_factor` / `_clause_factor` (upstream: `GD->clauses.cgc_*`,
# set by pl-setup.c:180-182), which `considerClauseGC!` reads. As upstream the new values are stored one by one as they are read: a type error in A5 leaves A4's
# value stored. `PL_get_integer_ex` raises `representation_error(int)` beyond 32 bits, as upstream's `int *`.
"`'\$cgc_params'(-OldSpace, -OldStack, -OldClause, +NewSpace, +NewStack, +NewClause)` (pl-proc.c): query and set the clause GC parameters."
function pl_cgc_params6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_unify_integer(ld, PL__t0, gd.clauses_cgc_space_factor) || return FFALSE
    PL_unify_float(ld, PL__t0 + 1, gd.clauses_cgc_stack_factor) || return FFALSE
    PL_unify_float(ld, PL__t0 + 2, gd.clauses_cgc_clause_factor) || return FFALSE
    v = PL_get_integer_ex(ld, PL__t0 + 3)
    v === nothing && return FFALSE
    gd.clauses_cgc_space_factor = v
    f = PL_get_float_ex(ld, PL__t0 + 4)
    f === nothing && return FFALSE
    gd.clauses_cgc_stack_factor = f
    f = PL_get_float_ex(ld, PL__t0 + 5)
    f === nothing && return FFALSE
    gd.clauses_cgc_clause_factor = f
    return FTRUE
end

# PORT: pl-proc.c $foreign_predicate_source as pl_foreign_predicate_source2_va
# (PRED_IMPL("\$foreign_predicate_source", 2, foreign_predicate_source, PL_FA_TRANSPARENT))
# DIVERGES: a foreign function of the kernel is a Julia function, `impl_foreign_function`
# its index in the dispatch table; `addr2line` (src/os/pl-cstack.jl) has no C symbol to
# describe and answers `nothing`, which is upstream's silent failure
# ("there is no support to fetch the description"), so the predicate fails for every
# predicate.
"`'\$foreign_predicate_source'(:Pred, -Text)`: the `addr2line` text of `Pred` (pl-proc.c)."
function pl_foreign_predicate_source2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, PL__t0, 0, head)
    ok || return FFALSE
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], gd.modules[mi])
    proc === nothing && return FFALSE

    def = getProcDefinition(gd, ld, proc)
    if (def.flags & P_FOREIGN) != 0
        buf = addr2line(def.impl_foreign_function)
        if buf !== nothing
            return PL_unify_atomic(ld, PL__t0 + 1, mk_gnd(T, buf)) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c $addr2line as pl_addr2line2_va
# (PRED_IMPL("\$addr2line", 2, addr2line, 0))
# DIVERGES: as `pl_foreign_predicate_source2_va`: `addr2line` has no C address to describe,
# so a valid size fails; `PL_get_size_ex` raises `type_error(integer, X)` or
# `domain_error(not_less_than_zero, X)` as upstream does.
"`'\$addr2line'(+Address, -Text)`: the `addr2line` text of `Address` (pl-proc.c)."
function pl_addr2line2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    addr = PL_get_size_ex(ld, PL__t0)
    if addr !== nothing
        buf = addr2line(addr)
        if buf !== nothing
            return PL_unify_atomic(ld, PL__t0 + 1, mk_gnd(T, buf)) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c checkDefinition
# DIVERGES: upstream's body is under `O_MAINTENANCE`/`O_DEBUG` (not in a release oracle) and
# the predicate that calls it is not registered; no `acquire_def`; the caller holds `L_PREDICATE`;
# `@assert` is the C `assert`; `ld` is an argument.
"Check the live and erased clause counts of `def` against its clause list, and its clause indexes (pl-proc.c)."
function checkDefinition(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    nc = UInt32(0)
    erased = UInt32(0)
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        clause = cref.clause::Clause{T}
        if (clause.flags & CL_ERASED) == 0
            nc += 0x00000001
        else
            erased += 0x00000001
        end
        cref = cref.next
    end

    @assert nc == def.impl_clauses.number_of_clauses
    @assert erased == def.impl_clauses.erased_clauses
    checkClauseIndexes(ld, def)
    return nothing
end

# PORT: pl-proc.c pl_check_procedure
# (pl-proc.c:4359-4378 at the pin) DIVERGES: as `checkDefinition`: not registered (`O_MAINTENANCE`); `gd` is the query's;
# `LOCKDEF` is a try/finally (forced: `@assert` raises where the C `assert` ends the process).
"`\$check_procedure(:PI)`: check the clause counts, failing if foreign (pl-proc.c)."
function pl_check_procedure(ld::PL_local_data{T}, desc::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, desc, GP_FIND | GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)
    (def.flags & P_FOREIGN) != 0 && return FFALSE

    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)
    try
        checkDefinition(ld, def)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    return FTRUE
end

# PORT: pl-proc.c pl_check_definition
# DIVERGES: upstream's body is under `O_DEBUG` and is not registered; its mismatch messages
# (`Sdprintf`) are collected on `ld.messages` (`_qlf_Sdprintf!`); a definition it cannot
# find answers `Sdprintf`'s nonzero count, true.
"`\$check_definition(:Head)`: report an inconsistent clause or erased count (pl-proc.c)."
function pl_check_definition(ld::PL_local_data{T}, spec::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, spec, GP_FIND)
    if proc === nothing
        _qlf_Sdprintf!(ld, "\$check_definition/1: can't find definition")
        return FTRUE
    end
    def = getProcDefinition(gd, ld, proc)
    (def.flags & P_FOREIGN) != 0 && return FTRUE

    nclauses = 0
    nerased = 0
    nindexable = 0
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        clause = cref.clause::Clause{T}
        cref.key == 0 && (nindexable += 1)
        if (clause.flags & CL_ERASED) == 0
            nclauses += 1
        else
            nerased += 1
        end
        cref = cref.next
    end

    if nerased != def.impl_clauses.erased_clauses
        _qlf_Sdprintf!(
            ld,
            string(
                _autoload_predicate_name(gd, def), " has ", nerased,
                " erased clauses, claims ", def.impl_clauses.erased_clauses, "\n"
            )
        )
    end

    checkClauseIndexSizes(ld, def, nindexable)
    if def.impl_clauses.number_of_clauses != nclauses
        _qlf_Sdprintf!(
            ld,
            string(
                _autoload_predicate_name(gd, def), " has inconsistent number_of_clauses (",
                def.impl_clauses.number_of_clauses, ", should be ", nclauses, ")"
            )
        )
    end
    return FTRUE
end

# PORT: pl-proc.c registerRetracted
# DIVERGES: the release form only, `#define registerRetracted(cl) (void)0` (pl-proc.c:1179); the `O_DEBUG` form keeps a table of the
# retracted clauses for `MSG_CGC_CREF_TRACK`. Nothing calls it (the call sites of retract carry a comment).
"Register a retracted clause for debugging: nothing in a release build (pl-proc.c)."
registerRetracted(::Clause)::Nothing = nothing

# PORT: pl-proc.c reclaimRetracted
# DIVERGES: the release form only, `#define reclaimRetracted(cl) (void)0` (pl-proc.c:1180); see `registerRetracted`.
"Forget a reclaimed clause for debugging: nothing in a release build (pl-proc.c)."
reclaimRetracted(::Clause)::Nothing = nothing

# PORT: pl-proc.c protectCRef
# DIVERGES: the release form only, `(void)0` (the `O_DEBUG` form counts protections in a table, pl-proc.c:2557); the choice point
# search of `firstClause!`/`nextClause!` carries the comment where upstream calls it.
"Protect a clause reference from reclamation, for debugging: nothing in a release build (pl-proc.c)."
protectCRef(::ClauseRef)::Nothing = nothing

# PORT: pl-proc.c unprotectCRef
# DIVERGES: the release form only, `(void)0`; see `protectCRef`.
"Lift the protection of a clause reference, for debugging: nothing in a release build (pl-proc.c)."
unprotectCRef(::ClauseRef)::Nothing = nothing

# PORT: pl-proc.c isProtectedCRef
# DIVERGES: upstream defines it only under `O_DEBUG` (a release build declares it, `static int isProtectedCRef(ClauseRef)`,
# pl-proc.c:84, and never calls it outside `DEBUG(0, ...)`); with no table of protected references the answer is false.
"Whether a clause reference is protected: never, with no protection table (pl-proc.c)."
isProtectedCRef(::ClauseRef)::Bool = false

# PORT: pl-proc.c countNewClause
# SYNC 11.0.4: 1c573f218
"""
`countNewClause` accounts for a new clause that is not created by the compiler: the counterpart of `unallocClause!`. The caller must have set
`c.source_no` and `c.owner_no` (pl-proc.c).
"""
function countNewClause(gd::PL_global_data{T}, c::Clause{T})::Nothing where {T}
    ATOMIC_ADD(gd, Val(:statistics_codes), length(c.codes))     # ATOMIC_ADD(&GD->statistics.codes, c->code_size)
    ATOMIC_ADD(gd, Val(:statistics_clauses), 1)                 # ATOMIC_INC(&GD->statistics.clauses)
    if c.source_no != 0
        acquireSourceFileNo(gd, c.source_no)
        c.owner_no != c.source_no && acquireSourceFileNo(gd, c.owner_no)
    end
    return nothing
end

# PORT: pl-proc.c unallocClause
# (swipl-devel 18168e629eab, src/pl-proc.c:1731-1748)
# DIVERGES: `PL_free(c)` and the `ALLOC_DEBUG` fill are Julia's garbage collector. `freeClause!` calls it.
# SYNC: 11.1.0 ff01f74d8: a clause of an unpinned procedure gives back its reference to its definition.
"Count the clause `c` no more and give back its references to its definition and its source files (pl-proc.c `unallocClause`)."
function unallocClause!(
    gd::PL_global_data{T}, c::Clause{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    (c.flags & CL_DEF_REF) != 0 && releaseDefinitionClause!(gd, c.predicate, ld)
    ATOMIC_SUB(gd, Val(:statistics_codes), length(c.codes))     # ATOMIC_SUB(&GD->statistics.codes, c->code_size)
    ATOMIC_SUB(gd, Val(:statistics_clauses), 1)                 # ATOMIC_DEC(&GD->statistics.clauses)
    if c.source_no != 0                             # set by assert_term()
        c.owner_no != c.source_no && releaseSourceFileNo(gd, c.owner_no)
        releaseSourceFileNo(gd, c.source_no)
    end
    return nothing
end

# PORT: pl-proc.c unregister_atom_clause
# DIVERGES: `ctx` (upstream's unused `void *`) is the database, whose atom table holds the counts; `ld` is the running engine
# (`GET_LD` in `unregister_atom`), an argument, `nothing` without one: its `atoms_unregistering` takes a word whose count reaches 0.
"The callback of `freeClause` that unregisters an atom of a clause: true (pl-proc.c)."
function unregister_atom_clause(a::word, ctx::PL_global_data, ld::L=nothing)::Bool where {L}
    PL_unregister_atom(ctx.atoms, a, ld)
    return true
end

# PORT: pl-proc.c register_local_atom_clause
# SYNC: 10.1.21
"Register the atom `a` of a clause of a thread-local predicate, which leaves a local atom local (pl-proc.c); true."
function register_local_atom_clause(a::word, ctx::PL_global_data)::Bool
    registerAtomLocally(ctx.atoms, a)
    return true
end

# PORT: pl-proc.c register_atom_clause
# DIVERGES: as `unregister_atom_clause`, with `PL_register_atom`.
"The callback that registers an atom of a clause: true (pl-proc.c)."
function register_atom_clause(a::word, ctx::PL_global_data, ld::L=nothing)::Bool where {L}
    PL_register_atom(ctx.atoms, a, ld)
    return true
end

# PORT: pl-proc.c destroyDefinition
# (pl-proc.c:203-248 at the pin) DIVERGES: `LOCKDEF` is a try/finally. Without a running engine the instances of a thread-local predicate are left to the garbage
# collector (`destroyLocalDefinitions` needs `ld`).
"""
    destroyDefinition!(gd, def, ld=nothing)

Destroy the predicate `def`: reset its supervisor and drop its indexes, then erase its clauses and leave the definition to
clause GC (`P_ERASED`, module NULL), or free it at once when the clauses cannot be collected (foreign, thread-local, or
final cleanup) (pl-proc.c). `ld` is the running engine, `nothing` without one.
"""
function destroyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    def.module_ == 0 ||
        ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), SIZEOF_DEFINITION)    # if ( def->module )
    freeCodesDefinition!(gd, def, false, ld)
    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0     # normal Prolog predicate
        PL_LOCK(gd, L_PREDICATE)
        try
            deleteIndexesDefinition!(def, gd, ld)
            removeClausesPredicate!(gd, ld, def, 0, false)
        finally
            PL_UNLOCK(gd, L_PREDICATE)
        end
        if gd.halt_cleaning != CLN_DATA
            registerDirtyDefinition!(gd, ld, def)
            def.module_ = 0                                # def->module = NULL
            set(def, P_ERASED)
            return nothing
        else
            free_lingering!(def, GEN_MAX, gd, ld)          # free_lingering(&def->lingering, GEN_MAX)
        end
    elseif (def.flags & P_THREAD_LOCAL) != 0 && ld !== nothing     # foreign and thread-local
        destroyLocalDefinitions(gd, ld, def)
    end
    (def.flags & P_DIRTYREG) != 0 && unregisterDirtyDefinition!(gd, def)
    releaseDefinition!(gd, def, ld)                     # SYNC: 11.1.0 ff01f74d8
    return nothing
end

# PORT: pl-proc.c delayedDestroyDefinition
# DIVERGES: no debug message; the assert is upstream's. Its callers are `free_ddi_symbol!` and
# `maybeUnregisterDirtyDefinition!`.
# SYNC 11.0.4: 3fed55ab2
"Finish `destroyDefinition!` once clause GC left `def` no clauses (or at final cleanup), when `P_ERASED` is set (pl-proc.c)."
function delayedDestroyDefinition!(
    gd::PL_global_data{T}, def::Definition{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    MEMORY_ACQUIRE()                                    # sync with destroyDefinition()
    @assert def.module_ == 0
    if def.impl_clauses.first_clause === nothing || gd.halt_cleaning == CLN_DATA
        gd.halt_cleaning == CLN_DATA && removeClausesPredicate!(gd, ld, def, 0, false)
        unregisterDirtyDefinition!(gd, def)
        deleteIndexes!(def, def.impl_clauses, true, gd, ld)
        releaseDefinition!(gd, def, ld)                 # SYNC: 11.1.0 ff01f74d8
    end
    return nothing
end

# PORT: pl-proc.c unallocProcedure
# DIVERGES: the procedure's memory (`freeHeap(proc)`) is Julia's garbage collector; the database `gd` is an argument (the
# source-file table).
"Release the procedure `proc`: destroy its definition when no other procedure shares it, give back its source file (pl-proc.c)."
function unallocProcedure!(
    gd::PL_global_data{T}, proc::Procedure{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    def = proc.definition
    if unshareDefinition(def) == 0
        def.module_ = 0                             # def->module = NULL
        destroyDefinition!(gd, def, ld)
    end
    proc.source_no != 0 && releaseSourceFileNo(gd, proc.source_no)
    @atomic proc.flags |= PROC_ORPHAN                   # clauses may refer to it (SYNC: 11.1.0 ff01f74d8)
    (@atomic proc.references) == 0 && freeOrphanProcedure(proc)
    return nothing
end

# PORT: pl-proc.c free_ddi_symbol
# DIVERGES: `PL_free(ddi)` is Julia's garbage collector; the database `gd` is an argument, and the entry's key and value are the
# definition and its record (upstream's `table_key_t`, `table_value_t`). The kernel's table is a `Dict` with no `free_symbol` hook:
# `cleanupProcedures!` calls this for each entry.
"The `free_symbol` of the dirty-definition table: finish destroying an erased predicate when its entry goes (pl-proc.c)."
function free_ddi_symbol!(
    gd::PL_global_data{T}, def::Definition{T}, ddi::dirty_def_info{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)
    return nothing
end

# PORT: pl-proc.c initProcedures
# DIVERGES: a database is made with its (empty) dirty table; this replaces it by a new empty one, as upstream's call makes the
# table. The `free_symbol` hook is `free_ddi_symbol!`, called by `cleanupProcedures!`.
# SYNC: 11.1.0. `initProcedureGC` only initialises the two mutexes of procedure GC, which here the constructor of the database's record makes.
"Make the table of dirty definitions, empty (pl-proc.c)."
function initProcedures!(gd::PL_global_data{T})::Nothing where {T}
    gd.procedures_dirty = Dict{Definition{T}, dirty_def_info{T}}()
    return nothing
end

# PORT: pl-proc.c cleanupProcedures
# DIVERGES: the table is emptied, not set to NULL (the field is a `Dict`). The entries are taken in a copy,
# as `free_ddi_symbol!` may delete one from the table.
# SYNC: 11.1.0. `cleanupProcedureGC` frees the candidates and, with `free_proc_list`, the lists of records kept for reuse: only the
# candidates exist here (see `volatileProcedure`), and dropping their list is all of it.
"Free the dirty-definition table during halt: each erased predicate is finished, then the table is emptied (pl-proc.c)."
function cleanupProcedures!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    for (def, ddi) in collect(gd.procedures_dirty)
        free_ddi_symbol!(gd, def, ddi, ld)
    end
    empty!(gd.procedures_dirty)
    takeProcedureCandidates(gd.modules.gc)              # cleanupProcedureGC() (SYNC: 11.1.0 ff01f74d8)

    gcClauseRefs(gd, ld)
    return nothing
end

# PORT: pl-proc.c listGenerations
# DIVERGES: upstream's body is under `O_MAINTENANCE`/`O_DEBUG`, and `$list_generations`/1 is not registered (as `checkDefinition`); the
# `Sdprintf` lines are collected on `ld.messages` (`_qlf_Sdprintf!`); the generation is a parameter, the method below takes
# it from `environment_frame`; `%p` of the clause is the address of its Julia object; the key is `keyName`'s; `%ld` of the
# generation is its signed reading, as upstream's `long`.
"Report the clauses of `def` with their generations and their visibility at generation `gen` (pl-proc.c)."
function listGenerations!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    _qlf_Sdprintf!(
        ld,
        string(
            _autoload_predicate_name(gd, def), " has ", def.impl_clauses.number_of_clauses,
            " clauses at generation ", reinterpret(Int64, gen), "\n"
        )
    )
    acquire_def(ld, def)
    cref = def.impl_clauses.first_clause
    i = 1
    while cref !== nothing
        clause = cref.clause::Clause{T}
        _qlf_Sdprintf!(
            ld,
            string(
                "0x", string(UInt(pointer_from_objref(clause)); base=16),
                ": [", lpad(i, 2), "] ",
                lpad(generationName(clause.generation_created), 8), "-",
                lpad(generationName(clause.generation_erased), 10),
                (clause.flags & CL_ERASED) != 0 ? " erased" : "",
                visibleClause(ld, clause, gen) ? " v " : " X ",
                keyName(ld, cref.key), "\n"
            )
        )
        cref = cref.next
        i += 1
    end
    release_def(ld)
    listIndexGenerations(ld, def, gen)
    return nothing
end

# listGenerations!, second method (one marker per C name: the marker is the one above).
# This method DIVERGES: as the method above; `generationFrame(environment_frame)` is the generation of the frame the call runs in, or the
# generation of the database when the call has no frame (`ld.environment_frame` is 0, a direct call from Julia).
function listGenerations!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Nothing where {T}
    fr = ld.environment_frame
    gen = fr != 0 ? generationFrame(ld.frames[fr]) : global_generation(gd)
    return listGenerations!(gd, ld, def, gen)
end

# PORT: pl-proc.c pl_list_generations
# DIVERGES: as `pl_check_procedure`: not registered (`O_MAINTENANCE`); `gd` is the query's.
"`\$list_generations(:PI)`: report the clauses of a predicate with their generations, failing if foreign (pl-proc.c)."
function pl_list_generations(ld::PL_local_data{T}, desc::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, desc, GP_FIND | GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)
    (def.flags & P_FOREIGN) != 0 && return FFALSE         # permission error

    listGenerations!(gd, ld, def)
    return FTRUE
end

# PORT: pl-proc.c $local_clauses as pl_local_clauses2_va
# (PRED_IMPL("$local_clauses", 2, local_clauses, 0))
# SYNC: 10.1.21
"""
`'\$local_clauses'(+Key, -Value)` (pl-proc.c): statistics on the local clause GC of this thread (see `localClauseGC`), for testing: `erased`,
`threshold`, `collections` or `reclaimed`.
"""
function pl_local_clauses2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    s = PL_get_chars(ld, A1, CVT_ATOM | CVT_EXCEPTION)
    s === nothing && return FFALSE
    key = String(copy(s))
    cl = ld.clauses_local
    v = if key == "erased"
        cl.erased
    elseif key == "threshold"
        cl.threshold
    elseif key == "collections"
        cl.collections
    elseif key == "reclaimed"
        cl.reclaimed
    else
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :local_clauses_key), A1) # PL_domain_error("local_clauses_key", A1)
        return FFALSE
    end

    return PL_unify_int64(ld, A2, v) ? FTRUE : FFALSE
end

# PORT: pl-proc.c BeginPredDefs as PL_predicates_from_proc
# (every entry, in upstream's order, pl-proc.c:4407-4429 at the pin; `PRED_DEF` ors in `PL_FA_VARARGS`)
"pl-proc.c's registration table (`BeginPredDefs(proc)`)."
const PL_predicates_from_proc = (
    PL_extension("\$local_clauses", 2, pl_local_clauses2_va, PL_FA_VARARGS),     # SYNC: 10.1.21
    PL_extension(
        "retractall", 1, pl_retractall1_va,
        PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "\$set_predicate_attribute", 3, pl_set_predicate_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4369, since PR1)
        "\$get_predicate_attribute", 3, pl_get_predicate_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4413, since S13BH)
        "\$default_predicate", 2, pl_default_predicate2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4372, since MOD4)
        "meta_predicate", 1, pl_meta_predicate1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("mode", 1, pl_mode1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),  # (pl-proc.c:4373)
    PL_extension("\$get_clause_attribute", 3, pl_get_clause_attribute3_va, PL_FA_VARARGS),
    PL_extension(
        "retract", 1, pl_retract1_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "current_predicate", 1, pl_current_predicate1_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4421)
        "copy_predicate_clauses", 2, pl_copy_predicate_clauses2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$cgc_params", 6, pl_cgc_params6_va, PL_FA_VARARGS),  # (pl-proc.c:4422)
    PL_extension(                                   # (pl-proc.c:4423, since S13BH)
        "\$foreign_predicate_source", 2, pl_foreign_predicate_source2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$addr2line", 2, pl_addr2line2_va, PL_FA_VARARGS),    # (pl-proc.c:4425, PROC2)
    PL_extension(                                   # (pl-proc.c:4427, O_ENGINES; since THR-T14)
        "\$local_definitions", 2, pl_local_definitions2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    )
)
