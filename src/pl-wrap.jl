# UPSTREAM: swipl-devel src/pl-wrap.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-wrap.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2019-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a 1:1 port of swipl-devel src/pl-wrap.c (the upstream file was read at the pin; capability search in evidence/TAB1MIN/handoff.md)
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-wrap.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# WRAPPING PREDICATES (pl-wrap.c), TAB1-min step T4: what `'$wrap_predicate'/5` (boot/syspred.pl:1717-1732) needs while a
# `:- table` directive LOADS. A wrapped predicate P gets a new supervisor that calls a clause of `'$wrap$P'`; the
# clause calls `call(Closure, Arg ...)`, `Closure` being a blob that holds a copy of P's definition. This file holds
# the closure blob type, `skipWrapperPrefix`, `find_wrapper`, `assert_wrapper`, `unify_wrapped`, `wrapper_vmi` and
# `'$c_wrap_predicate'/5`. The supervisor opcodes (`S_CALLWRAPPER`, `S_TABLED`, `S_WRAP`) and the shared `wrapper` block
# are T3's (src/pl-vmi.jl, src/pl-supervisor.jl): this file is written against those names.
#
# REPRESENTATION (DIVERGES, audit D-0388 item 5 Q1 (a), owner WRAP1). Upstream's closure blob holds a COPY of the whole
# `struct definition` (memcpy), with the `impl` union's `wrapped` member (`predicate`, `supervisor`) over the clause list. A
# Julia record (`closure{T}`, src/pl-incl.jl) holds the copy and the `wrapped` member as fields; the blob's payload is the
# record's number in `gd.closure_refs`, as the clause blob's (src/pl-dbref.jl). A wrapper supervisor is the code vector
# `[<prefix>, S_CALLWRAPPER-or-S_TABLED, 1, <closure atom word>, <wrapper name atom word>]` with the side table
# `codes_crefs = [<wrapper clause ref>]` (operand 1 indexes it, as `S_TRUSTME`'s in src/pl-supervisor.jl). The supervisor holds a
# reference on each of the two atoms (`PL_register_atom`), dropped by `unregisterWrappedSupervisor`. The written form
# `<closure>(m:p/1)` is the `write` hook of `closure_blob` (`write_closure`), which finds the closure by `closure_of_word`;
# `writeAtom` (src/pl-write.jl) calls it. The closure's definition (the copy) carries the closure's
# number in `impl_foreign_function` (WRAP1: upstream's `impl.closure` is a member of the `impl` union).
# Since WRAP1 the file also holds `unwrap_predicate/2`, `$wrapped_predicate/2`, `$wrapped_implementation/3` and
# `$closure_predicate/2` (pl-wrap.c:406-556), and the two helpers `supervisor_crefs` and `innermost_supervisor` the
# kernel's side-table representation of supervisor operands needs.

# No upstream twin: the payload of a closure blob (upstream: the bytes of the `struct closure`).
"The 8 bytes of a closure blob: the closure's number in `gd.closure_refs`, little-endian."
_closure_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# ORIGINAL: upstream's `PL_blob_data(aref, NULL, NULL)` of a closure blob, with the type test of its callers
# (`type == &_PL_closure_blob`), as `recref_record` (src/pl-dbref.jl); the atom is the atom WORD a supervisor holds.
"The closure the blob atom word `w` names, or `nothing` when `w` is no closure blob or its closure was released."
function closure_of_word(
    gd::PL_global_data{T}, w::word
)::Union{Nothing, closure{T}} where {T}
    at = atomValue(gd.atoms, w)
    at.type === closure_blob || return nothing
    serial = reinterpret(Int64, at.name[1:8])[1]
    return gd.closure_refs[Int(serial)]
end

# PORT: pl-wrap.c initWrap
# DIVERGES: the database's atom table is the argument; the type's name atom is made by `PL_register_blob_type` (upstream:
# `PL_new_atom(type->name)`). Called by the database's constructor where pl-setup.c:152 calls it, after `initDBRef!`.
"Register the closure blob type of pl-wrap.c in `atoms` (pl-wrap.c)."
function initWrap!(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, closure_blob)
    return nothing
end

# PORT: pl-wrap.c unify_closure
# DIVERGES: the closure is a record (see the file header): the copy of `def` has an empty clause list (carrying the
# argument masks), the wrapper block as its supervisor and `def` and `supervisor` as its `wrapped` member; the database and
# the local data are arguments. The copy keeps `tabling` and `events` of `def` (the struct copy of upstream does).
"Unify `t` with a new closure blob holding a copy of `def`, wrapping `supervisor` (pl-wrap.c)."
function unify_closure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, def::Definition{T},
    supervisor::Vector{code}, supervisor_crefs::AbstractVector{ClauseRef{T}}
)::Bool where {T}
    cl = ClauseList{T}()                                        # c.def.lingering = NULL; the union's clause list is not read
    @atomic :release cl.args = @atomic :acquire def.impl_clauses.args
    cdef = definition{T}(                                       # c.def = *def
        def.functor_name, def.arity, cl, def.flags, def.name,
        def.code_data.wrapper,                                  # c.def.codes = SUPERVISOR(wrapper)
        ClauseRef{T}[], def.code_data, def.impl_foreign_function, def.module_, def.shared
    )
    cdef.functor = def.functor                                  # (held by `def`: a closure's copy is never given to `unallocDefinition!`)
    cdef.tabling = def.tabling
    cdef.events = def.events
    cdef.last_modified = def.last_modified                      # c.def = *def copies it
    cdef.last_erased = def.last_erased                          # and these two (SYNC: 11.1.0 bc07dc370)
    @atomic cdef.erased_args = @atomic def.erased_args
    clear(cdef, P_THREAD_LOCAL)                                 # impl is not impl.local: S_WRAP gets the thread's copy through def (SYNC 11.0.4: b78a4ab42)
    refs = supervisor_table(supervisor, supervisor_crefs)
    c = closure{T}(cdef, def, supervisor, refs, nothing)        # impl.wrapped.predicate / .supervisor
    number = registry_add!(gd.closure_refs, c)                  # two threads that wrap get two numbers
    # DIVERGES (WRAP1, docs/architecture.md): upstream's `impl` union holds `impl.closure` (the `wrapped` member) in the
    # copy, so `impl.any.defined` is true for a closure definition; here the copy's `impl_foreign_function` is the closure's
    # number in `gd.closure_refs`, which `_impl_any_defined` reads (`!= 0`) and `S_WRAP` uses to find the closure.
    cdef.impl_foreign_function = number
    bytes = _closure_bytes(number)
    w, _ = lookupBlob(gd.atoms, bytes, length(bytes), closure_blob, c, ld)   # PL_unify_blob(t, &c, sizeof(c), &_PL_closure_blob)
    a = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
    rval = PL_unify_atomic(ld, t, a)
    PL_unregister_atom(gd.atoms, w, ld)                      # PL_unify_blob: PL_unregister_atom(a), lookupBlob's reference
    return rval
end

# PORT: pl-wrap.c get_closure_predicate
# DIVERGES: the database and the local data are arguments; returns the predicate or `nothing` (upstream: a Bool and `*def`).
"The predicate the closure in `t` wraps, or `nothing` when `t` is no closure (pl-wrap.c)."
function get_closure_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Definition{T}} where {T}
    a = PL_get_atom(ld, t)
    a === nothing && return nothing
    is_blob(a) || return nothing
    c = closure_of_word(gd, blob_handle(a))
    return c === nothing ? nothing : c.predicate                # c->def.impl.wrapped.predicate
end

# PORT: pl-wrap.h isCallWrapper
# DIVERGES: a function of the opcode (upstream: a macro).
"Whether the opcode `c` starts a wrapper supervisor: `S_CALLWRAPPER` or `S_TABLED` (pl-wrap.h)."
isCallWrapper(c::code)::Bool = c == S_CALLWRAPPER || c == S_TABLED

# PORT: pl-wrap.c skipWrapperPrefix
# DIVERGES: `codes` and the index of the first instruction (1-based) replace the program counter; the result is the index of
# the first instruction that is no prefix. `gd`, whose break table `fetchop` reads, is an argument; it is `nothing` where the caller
# has no database (`freeCodesDefinition!` without one), and the word is then read plain.
"The index in `codes` of the first instruction after the prefix `chainPredicateSupervisor` prepends (pl-wrap.c)."
function skipWrapperPrefix(
    gd::Union{Nothing, PL_global_data}, codes::Vector{code}, pc::Int=1
)::Int
    while true
        op = gd === nothing ? codes[pc] : fetchop(gd, codes, pc)    # fetchop(PC)
        if op == S_MQUAL || op == S_LMQUAL
            pc += 2                                             # stepPC(PC): the opcode and the argument offset
        elseif op == S_SSU_DET || op == S_DET
            pc += 1                                             # stepPC(PC): the opcode
        else
            return pc
        end
    end
end

# PORT: pl-wrap.c free_wrapper_cref
# SYNC: 10.1.21
# DIVERGES: the argument is the clause, not a `void*` to its reference; the database and the engine are arguments, as in `free_codes_ptr`.
"The `linger()` callback of `\$c_wrap_predicate`: release the clause of a replaced wrapper (pl-wrap.c)."
function free_wrapper_cref(
    ptr::Clause{T}, gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}
)::Nothing where {T}
    return release_clause!(gd, ptr, ld)                 # freeClauseRef(ptr)
end

# PORT: pl-wrap.c unregisterWrappedSupervisor
# SYNC: 10.1.21
# DIVERGES: `codes[1]` indexes a side table the caller does not have, so the clause the supervisor holds is found through its closure
# (`closure.wrapper`), which the supervisor's atom reference keeps: it is released first, as upstream.
# DIVERGES: the database is an argument (its atom table holds the counts); without one nothing is counted. `ld` is the engine upstream's
# `PL_unregister_atom` finds in its thread (`GET_LD`).
"Drop the references a wrapper supervisor `codes` holds on its clause, its closure atom and its wrapper name (pl-wrap.c)."
function unregisterWrappedSupervisor(
    gd::Union{Nothing, PL_global_data}, codes::Vector{code}, ld::L=nothing
)::Nothing where {L}
    gd === nothing && return nothing
    i = skipWrapperPrefix(gd, codes)

    if isCallWrapper(codes[i])
        aref = codes[i + 2]
        wname = codes[i + 3]
        c = closure_of_word(gd, aref)
        cl = c === nothing ? nothing : c.wrapper
        if c !== nothing && cl !== nothing
            c.wrapper = nothing
            release_clause!(gd, cl, ld)                      # freeClauseRef(code2ptr(ClauseRef, codes[1]))
        end
        PL_unregister_atom(gd.atoms, aref, ld)               # taken by `$c_wrap_predicate`
        PL_unregister_atom(gd.atoms, wname, ld)              # taken by `$c_wrap_predicate`
    end
    return nothing
end

# PORT: pl-wrap.c resetWrappedSupervisor
# DIVERGES: the database is an argument (the closures are found from their atom words); the innermost closure's `wrapped`
# supervisor is replaced by the shared `S_VIRGIN` and an empty side table (upstream: `impl.wrapped.supervisor =
# SUPERVISOR(virgin)`).
"""
Called from `freeCodesDefinition!` to reset the eventually wrapped supervisor to `S_VIRGIN` after a change to the wrapped
predicate. `S_WRAP` will eventually trap this and re-create an appropriate new supervisor (pl-wrap.c).
"""
function resetWrappedSupervisor(
    gd::PL_global_data{T}, def0::Definition{T}, do_linger::Bool,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    codes = def0.codes
    cw = skipWrapperPrefix(gd, codes)
    c = nothing
    while isCallWrapper(codes[cw])
        c = closure_of_word(gd, codes[cw + 2])::closure{T}      # PL_blob_data(cw[2], NULL, NULL)
        codes = c.supervisor                                    # c->def.impl.wrapped.supervisor
        cw = skipWrapperPrefix(gd, codes)
    end
    @assert c !== nothing                                       # assert(def != def0): def is the definition inside the closure
    lock(def0.code_data.supervisor_lock)
    try
        codes, crefs = _supervisor_fields(c)                    # what is installed now (`_create_wrapped_supervisor!` of another thread)
        c.supervisor = def0.code_data.virgin                    # def->impl.wrapped.supervisor = SUPERVISOR(virgin)
        c.supervisor_crefs = supervisor_table(c.supervisor, ClauseRef{T}[])
        freeSupervisor(gd, c.def, codes, do_linger, ld, crefs)
    finally
        unlock(def0.code_data.supervisor_lock)
    end
    return nothing
end

# PORT: pl-wrap.c find_wrapper
# DIVERGES: the database is an argument (the closure is found from its atom word); returns the supervisor holding the
# wrapper (its code, its side table) and the index of the wrapper instruction in the code, or `nothing` (upstream: the `Code`
# pointer of the instruction).
"The wrapper of `def` named by the atom word `name`: `(codes, crefs, index)`, or `nothing` (pl-wrap.c)."
function find_wrapper(
    gd::PL_global_data{T}, def::Definition{T}, name::word
)::Union{Nothing, Tuple{Vector{code}, supervisor_table{ClauseRef{T}}, Int}} where {T}
    codes, crefs = installed_supervisor(def)
    i = skipWrapperPrefix(gd, codes)
    while isCallWrapper(codes[i])
        codes[i + 3] == name && return (codes, crefs, i)        # codes[3] == (code)name
        c = closure_of_word(gd, codes[i + 2])::closure{T}       # PL_blob_data(codes[2], NULL, NULL)
        codes, crefs = installed_supervisor(c)                  # c->def.impl.wrapped.supervisor
        i = skipWrapperPrefix(gd, codes)
    end
    return nothing
end

# ORIGINAL (WRAP1; upstream's supervisor operands hold the clause reference itself, `code2ptr(ClauseRef, *PC)`)
# DIVERGES: a supervisor operand here indexes a side table (`definition.codes_crefs`, `closure.supervisor_crefs`), and after
# `S_WRAP` the frame's predicate is the wrapped one while the supervisor that runs is the closure's, not `def.codes`; and another thread
# may have replaced the supervisor that runs. This finds the side table of the running supervisor `codes`: `def.codes_crefs` when it is
# of `codes` (the hot path: no wrapper), else a lingering one of `def`, else the same two of each member of the wrapper chain (from
# `def.codes` inward), else those of the wrappers that were removed: their supervisors linger on `def` and hold their closures, as in the C.
# A thread that finds none may have looked while one is being replaced: it looks again under `supervisor_lock`.
"The clause-reference side table of the supervisor `codes` running for `def` (a wrapped predicate: the closure's)."
function supervisor_crefs(
    gd::PL_global_data{T}, def::Definition{T}, codes::Vector{code}
)::supervisor_table{ClauseRef{T}} where {T}
    table = def.codes_crefs
    table.codes === codes && return table
    found = _find_supervisor_table(gd, def, codes)
    if found === nothing
        lock(def.code_data.supervisor_lock)
        try
            found = _find_supervisor_table(gd, def, codes)
        finally
            unlock(def.code_data.supervisor_lock)
        end
    end
    found === nothing || return found
    error(
        "supervisor_crefs: the running supervisor of ",
        def.name,
        " is not in its wrapper chain"
    )
end

# ORIGINAL (S13PIN10): see `supervisor_crefs`.
"The side table of the supervisor `codes` of `def`: installed, lingering or a wrapper's; `nothing` when none is found."
function _find_supervisor_table(
    gd::PL_global_data{T}, def::Definition{T}, codes::Vector{code}
)::Union{Nothing, supervisor_table{ClauseRef{T}}} where {T}
    table = def.codes_crefs
    table.codes === codes && return table
    found = _lingering_supervisor_table(def, codes)
    found === nothing || return found
    found = _wrapped_supervisor_table(gd, def.codes, codes)
    found === nothing || return found
    cell = @atomic def.lingering
    while cell !== nothing                                      # a removed wrapper
        object = cell.object
        if object isa supervisor_table{ClauseRef{T}}
            found = _wrapped_supervisor_table(gd, object.codes, codes)
            found === nothing || return found
        end
        cell = @atomic cell.next
    end
    return nothing
end

# ORIGINAL (S13PIN10): see `supervisor_crefs`.
"The side table of the supervisor `codes` in the wrapper chain that begins with the supervisor `cur`: a closure's or lingering on one; else `nothing`."
function _wrapped_supervisor_table(
    gd::PL_global_data{T}, cur::Vector{code}, codes::Vector{code}
)::Union{Nothing, supervisor_table{ClauseRef{T}}} where {T}
    i = skipWrapperPrefix(gd, cur)
    while isCallWrapper(cur[i])
        c = closure_of_word(gd, cur[i + 2])
        c === nothing && return nothing                         # a lingering wrapper freed just now
        table = c.supervisor_crefs
        table.codes === codes && return table
        found = _lingering_supervisor_table(c.def, codes)
        found === nothing || return found
        cur = c.supervisor
        i = skipWrapperPrefix(gd, cur)
    end
    return nothing
end

# ORIGINAL (S13PIN10): see `supervisor_crefs`.
"The side table of the replaced supervisor `codes` on the lingering list of `def`, or `nothing`."
function _lingering_supervisor_table(
    def::Definition{T}, codes::Vector{code}
)::Union{Nothing, supervisor_table{ClauseRef{T}}} where {T}
    cell = @atomic def.lingering
    while cell !== nothing
        object = cell.object
        object isa supervisor_table{ClauseRef{T}} && object.codes === codes && return object
        cell = @atomic cell.next
    end
    return nothing
end

# ORIGINAL (WRAP1; upstream's choice point holds the code pointer itself, `ch->value.PC`)
# DIVERGES: the kernel re-derives the code of a `P_FOREIGN` frame's retry as `DEF.codes` (src/pl-wam.jl, `shallow_backtrack`
# and `deep_backtrack`); for a wrapped foreign predicate `DEF.codes` is the wrapper supervisor, so this returns the innermost
# supervisor (the one `S_WRAP` ran, holding the foreign call) and its crefs.
"The innermost supervisor of `def` under its wrapper chain: `(codes, crefs)`; `def`'s own when it has no wrapper."
function innermost_supervisor(
    gd::PL_global_data{T}, def::Definition{T}
)::Tuple{Vector{code}, supervisor_table{ClauseRef{T}}} where {T}
    codes, crefs = installed_supervisor(def)
    i = skipWrapperPrefix(gd, codes)
    while isCallWrapper(codes[i])
        c = closure_of_word(gd, codes[i + 2])::closure{T}
        codes, crefs = installed_supervisor(c)
        i = skipWrapperPrefix(gd, codes)
    end
    return codes, crefs
end

# PORT: pl-wrap.c assert_wrapper
# DIVERGES: the database and the local data are arguments; no `acquire_def`/`release_def`: the walk compares references only, whose memory is
# Julia's (see `acquire_def`, src/pl-proc.jl).
"Assert the clause in `clause` at the end of its predicate; its clause reference, `nothing` when it is refused (pl-wrap.c)."
function assert_wrapper(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::term_t
)::Union{Nothing, ClauseRef{T}} where {T}
    cl = assert_term!(gd, ld, clause, 0, CL_END, nothing, nothing, 0, 0)   # assert_term(clause, NULL, CL_END, NULL_ATOM, NULL, 0, 0)
    cl === nothing && return nothing
    def = cl.predicate
    dref = pushPredicateAccessObj!(ld, gd, def)
    if dref.predicate === nothing                               # if ( !dref )
        retractClauseDefinition!(gd, ld, def, cl, false)
        return nothing
    end
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        cref.clause === cl && break
        cref = cref.next
    end
    popPredicateAccess!(ld, def)
    @assert cref !== nothing                                    # assert(cref && cref->value.clause == cl)
    return cref
end

# PORT: pl-wrap.c unify_wrapped
# DIVERGES: built through the FLI (`PL_unify_functor` of the closure blob as the functor's name, then the arguments
# linked one by one), where upstream allocates the compound on the global stack directly; no `ensureGlobalSpace` retry.
"Unify `wrapped` with `<closure>(Args...)`: the compound of the same arguments as `head`, named by the closure blob (pl-wrap.c)."
function unify_wrapped(
    ld::PL_local_data{T}, wrapped::term_t, clo::T, head::term_t
)::Bool where {T}
    if PL_is_compound(ld, head)                                 # isTerm(*from)
        na = PL_get_name_arity(ld, head)
        na === nothing && return false
        arity = na[2]
        t = PL_new_term_ref(ld)
        PL_unify_functor(ld, t, clo, arity) || return false  # *to++ = PL_new_functor(closure, arity)
        a = PL_new_term_ref(ld)
        for i in 1:arity
            _PL_get_arg(ld, i, head, a)                         # *to++ = linkValI(f++)
            PL_unify_arg(ld, i, t, a) || return false
        end
        return PL_unify(ld, wrapped, t)                         # PL_unify_atomic(wrapped, w)
    end
    return PL_unify_atom(ld, wrapped, clo)
end

# PORT: pl-wrap.c wrapper_vmi
# DIVERGES: `wname` is the wrapper name's symbol; `ATOM_table` is the symbol `table`.
"The opcode of a wrapper named `wname` for `def`: `S_TABLED` for the `table` wrapper of a variant tabled predicate, else `S_CALLWRAPPER` (pl-wrap.c)."
function wrapper_vmi(def::Definition{T}, wname::T)::code where {T}
    if sym_key(wname) == sym_key(mk_sym(T, :table)) &&
        def.tabling !== nothing && (def.tabling.flags & TP_VARIANT) != 0
        return S_TABLED                                         # encode(S_TABLED)
    end
    return S_CALLWRAPPER                                        # encode(S_CALLWRAPPER)
end

# PORT: pl-wrap.c $c_wrap_predicate as pl_c_wrap_predicate5_va
# SYNC: 10.1.21
# The supervisor holds a private clause reference to the wrapper clause in '$wrap$P'. As this clause belongs to '$wrap$P' rather than P,
# changes to '$wrap$P' such as redefining or retracting it do not reset P's supervisor.
# (PRED_IMPL("$c_wrap_predicate", 5, c_wrap_predicate, PL_FA_TRANSPARENT))
# DIVERGES: the wrapper supervisor is the code vector and side table of the file header, installed by assigning
# `def.codes`/`def.codes_crefs` where upstream calls `allocCodes` and `chainPredicateSupervisor`; the closure's supervisor is
# the definition's current one (`def.codes`, `def.codes_crefs`), taken before the install. The install itself is upstream's:
# `def.codes` is the shared virgin block, then `setSupervisor!` (so `reconsiderIndexes!` runs, as upstream's does).
# Replacing a wrapper's
# body puts the replaced clause reference on `def.lingering` (STRUCT-C; `linger_always!`, pl-wrap.c:379), where
# `free_wrapper_cref` later releases it.
"`'\$c_wrap_predicate'(:Head, +Name, -Closure, -Wrapped, +Body)`: install a wrapper named `Name` for the predicate `Head` (pl-wrap.c)."
function pl_c_wrap_predicate5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3, A4, A5 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    head = PL_new_term_ref(ld)
    clo = A3

    wname = PL_get_atom_ex(ld, A2)
    wname === nothing && return FFALSE
    proc = get_procedure(gd, ld, A1, GP_DEFINE, head)
    proc === nothing && return FFALSE
    def = proc.definition
    wnamew = _atom_word!(ld, wname)

    found = find_wrapper(gd, def, wnamew)
    if found !== nothing
        codes, crefs, i = found
        aref = _atom_value(ld, codes[i + 2])                    # atom_t aref = (atom_t)codes[2]
        PL_unify_atom(ld, clo, aref) || return FFALSE
        unify_wrapped(ld, A4, aref, head) || return FFALSE

        cref = assert_wrapper(gd, ld, A5)
        if cref !== nothing
            oldref = crefs[Int(codes[i + 1])]                   # ClauseRef old = code2ptr(ClauseRef, codes[1])
            old = oldref.clause::Clause{T}                      # old->value.clause
            crefs[Int(codes[i + 1])] = newClauseRef(cref.clause::Clause{T}, word(0))   # codes[1] = ptr2code(newClauseRef(cref->value.clause, 0))
            (closure_of_word(gd, codes[i + 2])::closure{T}).wrapper = cref.clause   # the hold on `old` goes to the lingering cell
            codes[i] = wrapper_vmi(def, wname)
            retractClauseDefinition!(gd, old.predicate, old, false)
            linger_always!(gd, def, LINGER_FREE_WRAPPER_CREF, oldref)   # linger(&def->lingering, free_wrapper_cref, old)
            return FTRUE
        end
    else
        wrapped, wrapped_crefs = installed_supervisor(def)
        if unify_closure(gd, ld, clo, def, wrapped, wrapped_crefs)
            aref = PL_get_atom_ex(ld, clo)
            aref === nothing && return FFALSE
            unify_wrapped(ld, A4, aref, head) || return FFALSE  # something really wrong

            cref = assert_wrapper(gd, ld, A5)
            if cref !== nothing
                arefw = _atom_word!(ld, aref)
                PL_register_atom(gd.atoms, arefw, ld)            # PL_register_atom(aref)
                PL_register_atom(gd.atoms, wnamew, ld)           # PL_register_atom(wname)
                (closure_of_word(gd, arefw)::closure{T}).wrapper = cref.clause
                codes = code[
                    wrapper_vmi(def, wname), code(1), arefw, wnamew
                ]                                               # allocCodes(4): the operand 1 indexes the side table
                crefs = ClauseRef{T}[newClauseRef(cref.clause::Clause{T}, word(0))]   # the supervisor's own reference
                codes, crefs = chainPredicateSupervisor(def, (codes, crefs))

                # DIVERGES: the first call of another thread may have installed a supervisor since the closure took `wrapped`. Upstream drops it
                # and never frees it, so its thread runs on; here it lingers, where that thread finds its table.
                lock(def.code_data.supervisor_lock)
                try
                    now, now_crefs = _supervisor_fields(def)
                    def.codes = def.code_data.virgin            # def->codes = SUPERVISOR(virgin); the old side table stays for a thread that runs it
                    now === wrapped || freeSupervisor(gd, def, now, true, ld, now_crefs)
                finally
                    unlock(def.code_data.supervisor_lock)
                end
                setSupervisor!(gd, def, codes, crefs)               # setSupervisor(def, codes): virgin never equals `codes`
                return FTRUE
            end
        end
    end
    return FFALSE
end

# ORIGINAL (WRAP1): the `get_procedure(descr, &proc, h, GP_RESOLVE)` of pl-proc.c:741-790 WITHOUT `GP_NAMEARITY` (the term is a
# HEAD: `strip module`, `get_head_functor`), as `get_procedure` (src/pl-proc.jl) does for `GP_DEFINE`; the file's two callers
# (`$wrapped_predicate/2`, `$wrapped_implementation/3`) need `GP_RESOLVE`, the kernel has it only with `GP_NAMEARITY`
# (`get_procedure_resolve_namearity`). `h` (when not 0) receives the stripped head; an undefined procedure is created.
"The procedure a dynamic call to the head in `descr` runs (created undefined when none is visible), or `nothing`; the stripped head into `h`."
function get_procedure_resolve_head(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, h::term_t
)::Union{Nothing, Procedure{T}} where {T}
    head = h == 0 ? PL_new_term_ref(ld) : h
    ok, mi = PL_strip_module(gd, ld, descr, 0, head)
    ok || return nothing
    name, arity = get_head_functor(ld, head, 0)
    arity < 0 && return nothing
    return resolveProcedure(gd, name, arity, gd.modules[mi])
end

# PORT: pl-wrap.c unwrap_predicate as pl_unwrap_predicate2_va
# (PRED_IMPL("unwrap_predicate", 2, uwrap_predicate, PL_FA_TRANSPARENT))
# DIVERGES: the code pointer `cp` is the pair (`holder`, `codes`/`crefs`): `holder === nothing` is `&def->codes`, else the
# closure whose `supervisor` (`&cls->def.impl.wrapped.supervisor`) it is; the splice assigns code AND side table, so it is done under
# `supervisor_lock`, where the C stores one pointer (pl-wrap.c:538 at af9e2e7e). The order is otherwise the C's: neither takes a
# lock over a whole wrap or unwrap. Pinned in test/core_lang/test_s13ruled1_wb.jl.
"`unwrap_predicate(:PI, ?Name)`: remove the wrapper named `Name` (an unbound `Name`: the outermost) from the predicate (pl-wrap.c)."
function pl_unwrap_predicate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    proc = get_procedure_resolve_namearity(gd, ld, A1)          # GP_NAMEARITY|GP_RESOLVE
    proc === nothing && return FFALSE
    def = proc.definition
    holder = nothing                                            # Code *cp = &def->codes
    codes, crefs = installed_supervisor(def)
    cw = skipWrapperPrefix(gd, codes)
    while isCallWrapper(codes[cw])
        cref = crefs[Int(codes[cw + 1])]                        # code2ptr(ClauseRef, cw[1])
        cl = cref.clause::Clause{T}
        c = closure_of_word(gd, codes[cw + 2])::closure{T}      # PL_blob_data(aref, NULL, NULL)
        wname = _atom_value(ld, codes[cw + 3])
        if !PL_unify_atom(ld, A2, wname)
            holder = c                                          # cp = &cls->def.impl.wrapped.supervisor
            codes, crefs = installed_supervisor(c)
            cw = skipWrapperPrefix(gd, codes)
            continue
        end

        retractClauseDefinition!(gd, cl.predicate, cl, false)
        lock(def.code_data.supervisor_lock)
        try
            inner, inner_crefs = _supervisor_fields(c)
            if holder === nothing                               # *cp = cls->def.impl.wrapped.supervisor
                def.codes_crefs = inner_crefs
                Threads.atomic_fence()                          # a thread that sees the code sees its table
                def.codes = inner
            else
                holder.supervisor_crefs = inner_crefs
                Threads.atomic_fence()
                holder.supervisor = inner
            end

            freeSupervisor(gd, def, codes, true, nothing, crefs)
        finally
            unlock(def.code_data.supervisor_lock)
        end

        return FTRUE
    end

    return FFALSE
end

# PORT: pl-wrap.c wrapped_predicate as pl_wrapped_predicate2_va
# (PRED_IMPL("wrapped_predicate", 2, wrapped_predicate, PL_FA_TRANSPARENT); PRED_DEF name `$wrapped_predicate`)
# DIVERGES: the `Name-ClauseRef` pairs are unified through `PL_unify_functor`/`PL_unify_arg` where upstream uses `PL_unify_term`.
"`'\$wrapped_predicate'(:Head, -Wrappers)`: the list `[Name-ClauseRef ...]` of the wrappers of `Head`, the outermost first (pl-wrap.c)."
function pl_wrapped_predicate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    proc = get_procedure_resolve_head(gd, ld, A1, 0)            # get_procedure(A1, &proc, 0, GP_RESOLVE)
    proc === nothing && return FFALSE
    def = proc.definition
    codes, crefs = installed_supervisor(def)
    cw = skipWrapperPrefix(gd, codes)

    if isCallWrapper(codes[cw])
        tail = PL_copy_term_ref(ld, A2)
        head = PL_new_term_ref(ld)
        ct = PL_new_term_ref(ld)
        nt = PL_new_term_ref(ld)

        while true
            c = closure_of_word(gd, codes[cw + 2])::closure{T}  # PL_blob_data(codes[2], NULL, NULL)
            cref = crefs[Int(codes[cw + 1])]                    # code2ptr(ClauseRef, codes[1])

            PL_put_clref(gd, ld, ct, cref.clause::Clause{T}) || return FFALSE
            PL_unify_list(ld, tail, head, tail) || return FFALSE
            PL_put_atom(ld, nt, _atom_value(ld, codes[cw + 3]))
            PL_unify_functor(ld, head, mk_sym(T, :-), 2) || return FFALSE   # PL_FUNCTOR, FUNCTOR_minus2
            PL_unify_arg(ld, 1, head, nt) || return FFALSE      # PL_ATOM, code2atom(codes[3])
            PL_unify_arg(ld, 2, head, ct) || return FFALSE      # PL_TERM, ct

            codes, crefs = installed_supervisor(c)              # c->def.impl.wrapped.supervisor
            cw = skipWrapperPrefix(gd, codes)
            isCallWrapper(codes[cw]) || return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
        end
    end

    return FFALSE
end

# PORT: pl-wrap.c $wrapped_implementation as pl_wrapped_implementation3_va
# (PRED_IMPL("$wrapped_implementation", 3, wrapped_implementation, PL_FA_TRANSPARENT))
# DIVERGES: the goal `Closure(Args...)` (or the atom `Closure` of arity 0) is `unify_wrapped`'s (the FLI-built compound),
# where upstream allocates it on the global stack and unifies `A3` with it.
"`'\$wrapped_implementation'(:Goal, +Name, -Wrapped)`: calling `Wrapped` calls the predicate of `Goal` as seen from the wrapper `Name` (pl-wrap.c)."
function pl_wrapped_implementation3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    head = PL_new_term_ref(ld)

    wname = PL_get_atom_ex(ld, A2)
    wname === nothing && return FFALSE
    proc = get_procedure_resolve_head(gd, ld, A1, head)
    proc === nothing && return FFALSE
    def = proc.definition

    found = find_wrapper(gd, def, _atom_word!(ld, wname))
    if found !== nothing
        codes, _, i = found
        aref = _atom_value(ld, codes[i + 2])                    # atom_t aref = codes[2]
        # arity > 0: p[0] = lookupFunctorDef(aref, arity), the head's arguments linked; else PL_unify_atom(A3, aref)
        return unify_wrapped(ld, A3, aref, head) ? FTRUE : FFALSE
    end

    return FFALSE
end

# ORIGINAL: `predicateName(&c->def)` inside the text `write_closure` and its tests share; the database is an argument.
"The text a closure blob is written as: `<closure>(m:p/1)`."
write_closure(gd::PL_global_data{T}, c::closure{T}) where {T} =
    "<closure>(" * _autoload_predicate_name(gd, c.def) * ")"       # Sfprintf(s, "<closure>(%s)", predicateName(&c->def))

# PORT: pl-wrap.c write_closure
# DIVERGES: the slot takes the local data first, and the closure is found by the atom word (`PL_blob_data`). Raw, as upstream's
# `Sfprintf`: no token break.
"Write a closure blob as `<closure>(m:p/1)` (pl-wrap.c `write_closure`)."
function write_closure(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    Sfputs(write_closure(gd, closure_of_word(gd, aref)::closure{T}), s)
    return true
end

# PORT: pl-wrap.c acquire_closure
# DIVERGES: the closure is the argument (`PL_blob_data`); the C body only
# reads the pointer (`(void)c`): nothing happens.
"A closure blob was created: nothing to do (pl-wrap.c `acquire_closure`)."
function acquire_closure(c::closure)::Nothing
    return nothing                                              # closure *c = PL_blob_data(aref, NULL, NULL); (void)c
end

"The `acquire` slot of `closure_blob`: `acquire_closure` of the closure (`PL_blob_data`)."
acquire_closure(c::closure, aref::UInt64) = acquire_closure(c)

# PORT: pl-wrap.c release_closure
# DIVERGES: the closure is found by the atom word (`PL_blob_data`), and its slot of `gd.closure_refs` is emptied where upstream's bytes go with the
# atom; the number is not given out again. No running frame needs the slot: a frame has the copy as its predicate only until `S_WRAP`, the
# copy's one instruction (pl-vmi.c:3571), and until then the caller's slot or clause names the atom. A wrapped predicate's supervisor counts one
# (`$c_wrap_predicate`). The wrapped supervisor is not freed, as upstream: the predicate or another closure owns it.
"The `release` hook of the closure blob: free what its copy of the definition owns and forget the closure (pl-wrap.c `release_closure`); true."
function release_closure(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    c = closure_of_word(gd, aref)                               # closure *c = PL_blob_data(aref, NULL, NULL)
    c === nothing && return true                                # released before
    def = c.def                                                 # Definition def = &c->def
    freeCodesDefinition!(gd, def, false, ld)                    # freeCodesDefinition(def, false)
    free_lingering!(def, GEN_MAX, gd, ld)                       # free_lingering(&def->lingering, GEN_MAX)
    gd.closure_refs[def.impl_foreign_function] = nothing        # the blob's bytes are freed with the atom
    return true
end

# PORT: pl-wrap.c save_closure
# DIVERGES: `fd` is unused and left out, as upstream; the closure is the
# argument and its predicate's text is `write_closure`'s (`predicateName(&c->def)`).
"Refuse to save the closure `c`: a warning, and false (pl-wrap.c `save_closure`)."
function save_closure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, c::closure{T}
)::Bool where {T}
    return PL_warningX(
        gd, ld, "Cannot save closure <closure>(" * _autoload_predicate_name(gd, c.def) * ")"
    )
end

# PORT: pl-wrap.c load_closure
# DIVERGES: the local data is an argument (`PL_new_atom` needs the table); `fd` is not read. No qlf reader calls the slot yet.
"The atom a loaded closure blob becomes: `<saved-closure>` (pl-wrap.c `load_closure`)."
function load_closure(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-closure>")))   # PL_new_atom
end

# ORIGINAL: `save_closure` in the form of the `save` slot of `PL_blob_t`: upstream's C function has that signature itself.
"The `save` slot of `closure_blob`: `save_closure` of the closure the atom word `aref` names."
function save_closure(ld::PL_local_data{T}, aref::word, fd::IOSTREAM)::Bool where {T}
    gd = _query_gd(ld)
    return save_closure(gd, ld, closure_of_word(gd, aref)::closure{T})
end

# PORT: pl-wrap.c _PL_closure_blob as closure_blob
# DIVERGES: the `write`, `release`, `acquire`, `save` and `load` hooks take the local data first where they need the database (`PL_blob_t`).
"The blob type of a closure (pl-wrap.c `_PL_closure_blob`): unique by payload, non-text, named `closure`."
const closure_blob = PL_blob_t(
    PL_BLOB_UNIQUE,
    "closure",
    release_closure,
    nothing,
    write_closure,
    acquire_closure,
    save_closure,
    load_closure
)

# PORT: pl-wrap.c $closure_predicate as pl_closure_predicate2_va
# (PRED_IMPL("$closure_predicate", 2, closure_predicate, 0))
# DIVERGES: the blob test is `closure_of_word` of the atom's handle (upstream: `PL_get_blob` and the type pointer).
"`'\$closure_predicate'(+Closure, -PI)`: the predicate `Closure` (a closure blob) calls, as `Module:Name/Arity` (pl-wrap.c)."
function pl_closure_predicate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_get_atom(ld, A1)
    if a !== nothing && is_blob(a)
        c = closure_of_word(gd, blob_handle(a))
        if c !== nothing
            return if unify_definition(
                gd, ld, MODULE_user(gd), A2, c.def, 0, GP_QUALIFY | GP_NAMEARITY
            )
                FTRUE
            else
                FFALSE
            end
        end
    end

    return PL_type_error(ld, "closure", A1) ? FTRUE : FFALSE
end

# PORT: pl-wrap.c BeginPredDefs as PL_predicates_from_wrap
# DIVERGES: none in the table (upstream's order: `META` is PL_FA_TRANSPARENT; `$closure_predicate/2` has no flags).
"pl-wrap.c's registration table (`BeginPredDefs(wrap)`)."
const PL_predicates_from_wrap = (
    PL_extension(
        "\$c_wrap_predicate", 5, pl_c_wrap_predicate5_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(
        "unwrap_predicate", 2, pl_unwrap_predicate2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(
        "\$wrapped_predicate", 2, pl_wrapped_predicate2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(
        "\$wrapped_implementation", 3, pl_wrapped_implementation3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$closure_predicate", 2, pl_closure_predicate2_va, PL_FA_VARARGS)
)
