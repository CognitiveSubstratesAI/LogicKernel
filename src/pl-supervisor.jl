# UPSTREAM: swipl-devel src/pl-supervisor.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# SUPERVISORS (pl-supervisor.c): the code a call of a predicate enters first (`def->codes`). A new
# or changed predicate has `S_VIRGIN`, which installs the real one on the next call
# (`setDefaultSupervisor`): `S_UNDEF` for no clauses, `S_DYNAMIC` or `S_MULTIFILE` by the
# predicate's flags, `S_TRUSTME` for one clause, `S_LIST` for a `[]`/`[_|_]` pair, else `S_STATIC`.
#
# REPRESENTATION (DIVERGES): a supervisor is its code (`codes::Vector{code}`) and a side table of the
# clause references its `CA1_CLAUSEREF` operands index (`codes_crefs`), as a clause's code keeps its
# literals in a table; upstream's operand IS the `ClauseRef` pointer. A shared block (`SUPERVISOR(name)`,
# `PL_code_data`) is known by identity, where upstream reads its length word 0. Memory is Julia's, so
# freeing a supervisor does not exist; lingering one for other threads is recorded on `def.lingering` since STRUCT-C (`freeSupervisor`). The database's global data
# is passed in where upstream reads `global_generation()`.
#
# Since V5a2, the deterministic foreign supervisors (`createForeignSupervisor`). Left out: the
# non-deterministic ones (`I_FOPENNDET` …, V9) (`S_TRIE_GEN`, compiled tries, is in since TR4, `S_THREAD_LOCAL` since S13BRK2 (`setThreadLocalDefinition!`),
# `S_INCR_DYNAMIC` since TB6 (`dynamicSupervisor`)). Since TAB1-min (T3/T4/T5) the wrapper supervisors
# (`S_CALLWRAPPER`, `S_TABLED`; src/pl-wrap.jl) are installed by `'$c_wrap_predicate'/5` and kept by `freeCodesDefinition!`;
# `S_WRAP` and the shared `wrapper` block (`PL_code_data.wrapper`) belong to the closure's copy of the wrapped predicate;
# since WRAP1 the run loop runs `S_WRAP` and `S_CALLWRAPPER`, and since TAB1 TB3 `S_TABLED` too (label `S_TABLED` of `PL_next_solution_guarded`).

# PORT: pl-supervisor.c initSupervisors
# DIVERGES: returns the database's shared blocks (one `PL_code_data` per database). Each is
# upstream's `[I, I_EXIT]` without the length word; `thread_local` is S13BRK2's;
# `wrapper` is TAB1-min's (T3), `trie_gen` TR4's (the supervisor of trie_gen_compiled/2,3), `incr_dynamic` TB6's.
"The shared supervisor code blocks, each `[I, I_EXIT]` (pl-supervisor.c `initSupervisors`)."
function initSupervisors()::PL_code_data
    return PL_code_data(
        code[I_EXIT, I_EXIT],               # MAKE_SV1(exit, I_EXIT)
        code[S_VIRGIN, I_EXIT],             # MAKE_SV1(virgin, S_VIRGIN)
        code[S_UNDEF, I_EXIT],              # MAKE_SV1(undef, S_UNDEF)
        code[S_DYNAMIC, I_EXIT],            # MAKE_SV1(dynamic, S_DYNAMIC)
        code[S_INCR_DYNAMIC, I_EXIT],       # MAKE_SV1(incr_dynamic, S_INCR_DYNAMIC) (TAB1 TB6)
        code[S_THREAD_LOCAL, I_EXIT],       # MAKE_SV1(thread_local, S_THREAD_LOCAL)
        code[S_MULTIFILE, I_EXIT],          # MAKE_SV1(multifile, S_MULTIFILE)
        code[S_STATIC, I_EXIT],             # MAKE_SV1(staticp, S_STATIC)
        code[S_WRAP, I_EXIT],               # MAKE_SV1(wrapper, S_WRAP)
        code[S_TRIE_GEN, I_EXIT]            # MAKE_SV1(trie_gen, S_TRIE_GEN) (TR4)
    )
end

# Whether `codes` is one of the database's shared blocks (upstream: its length word is 0).
function _shared_supervisor(cd::PL_code_data, codes::Vector{code})::Bool
    return codes === cd.exit || codes === cd.virgin || codes === cd.undef ||
           codes === cd.dynamic || codes === cd.incr_dynamic || codes === cd.thread_local ||
           codes === cd.multifile || codes === cd.staticp ||
           codes === cd.wrapper || codes === cd.trie_gen
end

# PORT: pl-supervisor.c allocCodes
# DIVERGES: a zero filled `Vector{code}` of `n` words; upstream's block has its length in the word in front of the
# code (`codes[-1]`, 0 for a shared block), here the vector knows its length and a shared block is known by identity
# (`_shared_supervisor`).
"A new supervisor code block of `n` words (pl-supervisor.c `allocCodes`)."
allocCodes(n::Integer)::Vector{code} = zeros(code, n)

# PORT: pl-supervisor.c freeCodesMem
# DIVERGES: there is no memory to give back: the block is Julia's and is collected when no supervisor names it. What
# upstream keeps apart from `freeCodes` stays apart: no atom reference is touched here.
"Release the memory of supervisor `codes` without touching atom references (pl-supervisor.c; nothing to release here, see above)."
freeCodesMem(codes::Vector{code})::Nothing = nothing

# PORT: pl-supervisor.c freeCodes
"Release supervisor `codes`: first the atom references of a wrapper supervisor, then its memory (pl-supervisor.c `freeCodes`)."
function freeCodes(codes::Vector{code})::Nothing
    unregisterWrappedSupervisor(codes)  # holds atom_t references
    freeCodesMem(codes)
    return nothing
end

# PORT: pl-supervisor.c free_codes_ptr
# DIVERGES: the argument is the code vector, not a `void*`.
"The `linger()` callback of `freeSupervisor`: `freeCodes` (pl-supervisor.c `free_codes_ptr`)."
free_codes_ptr(ptr::Vector{code})::Nothing = freeCodes(ptr)

# PORT: pl-supervisor.c freeSupervisor
# DIVERGES: a shared block (upstream: length word 0, "built-in, see initSupervisors()") is left alone, as upstream does. A block that
# is lingered (another thread may still run it) is not freed at once upstream and later by `free_codes_ptr`; here the
# memory is Julia's, so the lingering list does not exist and nothing is freed at all: the lingered block is
# only forgotten, as the unlingered one is by `freeCodes` (whose parts release nothing here either).
"Release supervisor `codes` of `def`: a shared block is kept, any other is freed or lingered (pl-supervisor.c)."
function freeSupervisor(def::Definition, codes::Vector{code}, do_linger::Bool)::Nothing
    if !_shared_supervisor(def.code_data, codes)    # size > 0
        if !do_linger
            freeCodes(codes)    # (do_linger: linger(&def->lingering, free_codes_ptr, codes))
        end
    end
    return nothing
end

# PORT: pl-supervisor.c copyCodes
"Copy the first `count` words of `src` to the start of `dest` (pl-supervisor.c `copyCodes`: a memcpy)."
function copyCodes(dest::Vector{code}, src::Vector{code}, count::Integer)::Nothing
    copyto!(dest, 1, src, 1, count)
    return nothing
end

# freeSupervisor, second method (one marker per C name: the marker is the one above).
# This method DIVERGES: it is the one WITH the database (STRUCT-C): a non-shared block (upstream: `size > 0`, the length word) that has to linger
# (`do_linger`) is put on `def.lingering` (`linger_always!`: `linger(&def->lingering, free_codes_ptr, codes)`, upstream's
# `free_codes_ptr` frees it); a block that need not linger is `freeCodes(codes)`, the garbage collector's here. The method without
# `gd` above stays for the callers that have none; it records nothing.
"Release supervisor `codes` of `def`: a block another thread may run lingers on `def.lingering` (pl-supervisor.c)."
function freeSupervisor(
    gd::PL_global_data{T}, def::Definition{T}, codes::Vector{code}, do_linger::Bool
)::Nothing where {T}
    if !_shared_supervisor(def.code_data, codes)        # size > 0: 0 is built-in, see initSupervisors()
        if do_linger
            linger_always!(gd, def, LINGER_FREE_CODES_PTR, codes)
        end                                             # else freeCodes(codes): the GC's
    end
    return nothing
end

# PORT: pl-supervisor.c freeCodesDefinition as freeCodesDefinition!
# DIVERGES: the side table is left as it is: `S_VIRGIN` has no operand to read it. The WRAPPER branch needs the closure a
# wrapper supervisor names, which is found in the database's table (`gd.closure_refs`): the method with `gd` is the whole
# function, and the method without `gd` raises a named error for a wrapped predicate. It is reached only through the
# database-less methods of `setDynamicDefinition!` and `resetProcedure!` (src/pl-proc.jl), which no call in `src/` uses
# (S13TRIET); tests call them.
"Reset `def`'s supervisor to the shared `S_VIRGIN`; a wrapped predicate keeps its wrapper and resets the wrapped supervisor (pl-supervisor.c `freeCodesDefinition`)."
function freeCodesDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, do_linger::Bool
)::Nothing where {T}
    virgin = def.code_data.virgin
    if (codes = def.codes) !== virgin
        if isCallWrapper(codes[skipWrapperPrefix(gd, codes)])   # unlikely(isCallWrapper(skipWrapperPrefix(codes)[0]))
            resetWrappedSupervisor(gd, def, do_linger)
            if !do_linger
                codes = def.codes
                def.codes = virgin
                freeSupervisor(gd, def, codes, do_linger)
            end
        else
            def.codes = virgin
            freeSupervisor(gd, def, codes, do_linger)
        end
    end
    return nothing
end

# PORT: pl-supervisor.c freeCodesDefinition as freeCodesDefinition!
# DIVERGES: see above: a definition with a wrapper supervisor is refused by name, never reset silently.
"Reset `def`'s supervisor to the shared `S_VIRGIN`; the method without the database refuses a wrapped predicate (pl-supervisor.c)."
function freeCodesDefinition!(def::Definition{T}, do_linger::Bool)::Nothing where {T}
    virgin = def.code_data.virgin
    if (codes = def.codes) !== virgin
        if isCallWrapper(codes[skipWrapperPrefix(nothing, codes)])
            throw(
                NotPortedError{T}(
                    def.name,
                    "freeCodesDefinition! of a wrapped predicate needs the database", "TAB1"
                )
            )
        end
        def.codes = virgin
        freeSupervisor(def, codes, do_linger)
    end
    return nothing
end

# PORT: pl-supervisor.c equalSupervisors
# DIVERGES: compares the code AND the clause references of the side table, where upstream's
# `memcmp` compares the reference pointers inside the code; a shared block equals only itself.
"Whether supervisor (`c1`, `r1`) is the same code as (`c2`, `r2`) (pl-supervisor.c)."
function equalSupervisors(
    cd::PL_code_data, c1::Vector{code}, r1::Vector{R}, c2::Vector{code}, r2::Vector{R}
)::Bool where {R}
    if c1 !== c2
        if !_shared_supervisor(cd, c1) && !_shared_supervisor(cd, c2) && c1 == c2 &&
            length(r1) == length(r2) && all(i -> r1[i] === r2[i], eachindex(r1))
            return true
        end
        return false
    end
    return true
end

# PORT: pl-supervisor.c getClauses
# DIVERGES: fills `refp` (emptied first) with up to `max` clause references; no reference count on
# the predicate (`acquire_def`) — that serves clause GC across threads. DIVERGES (representation): global field standing in for
# LD->reload.generation, owner TH1 (`gd.reload_generation`: the function has the database only).
"Collect up to `max` clauses of `def` visible now into `refp`; the number visible (pl-supervisor.c)."
function getClauses(
    gd::PL_global_data{T}, def::Definition{T}, refp::Vector{ClauseRef{T}}, max::Int
)::Int where {T}
    found = 0
    empty!(refp)
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        if visibleClause(
            cref.clause::Clause{T}, global_generation(gd), gd.reload_generation
        )
            if found < max
                push!(refp, cref)
            end
            found += 1
        end
        cref = cref.next
    end
    return found
end

# The result of a supervisor selector: a supervisor's code and its side table, or `nothing`.
const _SV{T} = Union{Nothing, Tuple{Vector{code}, Vector{ClauseRef{T}}}}

# PORT: pl-supervisor.c undefSupervisor
"`S_UNDEF` for a predicate with no clauses that is not defined otherwise (pl-supervisor.c)."
function undefSupervisor(def::Definition{T})::_SV{T} where {T}
    if def.impl_clauses.number_of_clauses == 0 && (def.flags & PROC_DEFINED) == 0
        return (def.code_data.undef, ClauseRef{T}[])
    end
    return nothing
end

# PORT: pl-supervisor.c createUndefSupervisor
"Install `S_UNDEF` as `def`'s supervisor, if it has no clauses and is not defined otherwise (pl-supervisor.c)."
function createUndefSupervisor(def::Definition{T})::Bool where {T}
    sv = undefSupervisor(def)
    if sv !== nothing
        def.codes, def.codes_crefs = sv
        return true
    end
    return false
end

# PORT: pl-supervisor.c singleClauseSupervisor
"`S_TRUSTME <cref>` for a predicate with exactly one visible clause (pl-supervisor.c)."
function singleClauseSupervisor(gd::PL_global_data{T}, def::Definition{T})::_SV{T} where {T}
    if def.impl_clauses.number_of_clauses == 1
        cref = ClauseRef{T}[]
        found = getClauses(gd, def, cref, 1)

        if found == 1
            codes = code[S_TRUSTME, code(1)]        # codes[1] = ptr2code(cref): table entry 1
            return (codes, cref)
        end
    end
    return nothing
end

# PORT: pl-supervisor.c listSupervisor
"`S_LIST <arg> <nil clause> <list clause>` for a `[]`/`[_|_]` pair of clauses (pl-supervisor.c)."
function listSupervisor(gd::PL_global_data{T}, def::Definition{T})::_SV{T} where {T}
    arity = def.arity

    if def.impl_clauses.number_of_clauses == 2 && arity > 0
        cref = ClauseRef{T}[]
        found = getClauses(gd, def, cref, 2)

        if found == 2
            pc1 = Code(cref[1].clause::Clause{T}, 1)
            pc2 = Code(cref[2].clause::Clause{T}, 1)
            h_void1 = 0
            h_void2 = 0

            for arg in 0:(arity - 1)
                if !mode_arg_is_unbound(def, arg)
                    ok1, c1 = arg1Key(gd, pc1)
                    ok2, c2 = arg1Key(gd, pc2)
                    if ok1 && ok2 &&
                        (
                            (c1 == ATOM_nil && c2 == FUNCTOR_dot2) ||
                            (c2 == ATOM_nil && c1 == FUNCTOR_dot2)
                        )
                        codes = code[S_LIST, code(arg), code(1), code(2)]
                        if c1 == ATOM_nil
                            return (codes, ClauseRef{T}[cref[1], cref[2]])
                        else
                            return (codes, ClauseRef{T}[cref[2], cref[1]])
                        end
                    end
                end
                pc1, h_void1 = skipArgs(gd, pc1, 1, h_void1)
                pc2, h_void2 = skipArgs(gd, pc2, 1, h_void2)
            end
        end
    end
    return nothing
end

# PORT: pl-supervisor.c dynamicSupervisor
# (pl-supervisor.c:330-339 at 18168e629eab; `SUPERVISOR(incr_dynamic)` since TAB1 TB6)
"`S_INCR_DYNAMIC` for an incremental dynamic predicate, `S_DYNAMIC` for another dynamic one (pl-supervisor.c)."
function dynamicSupervisor(def::Definition{T})::_SV{T} where {T}
    if (def.flags & P_DYNAMIC) != 0
        if def.tabling !== nothing && (def.tabling.flags & TP_INCREMENTAL) != 0
            return (def.code_data.incr_dynamic, ClauseRef{T}[])
        else
            return (def.code_data.dynamic, ClauseRef{T}[])
        end
    end
    return nothing
end

# PORT: pl-supervisor.c multifileSupervisor
"`S_MULTIFILE` for a multifile predicate (pl-supervisor.c)."
function multifileSupervisor(def::Definition{T})::_SV{T} where {T}
    if (def.flags & P_MULTIFILE) != 0
        return (def.code_data.multifile, ClauseRef{T}[])
    end
    return nothing
end

# PORT: pl-supervisor.c staticSupervisor
"`S_STATIC`, the general supervisor (pl-supervisor.c)."
function staticSupervisor(
    def::Definition{T}
)::Tuple{Vector{code}, Vector{ClauseRef{T}}} where {T}
    return (def.code_data.staticp, ClauseRef{T}[])
end

# PORT: pl-supervisor.c copySuperVisorCode as copySuperVisorCode!
# DIVERGES: a supervisor is its code vector without upstream's length word `base[-1]`, and a shared block is exactly its
# `[I, I_EXIT]` pair, so `supervisorLength(add)` (the length word, or the walk to `I_EXIT` for a shared block) is
# `length(add)` for every supervisor the kernel builds.
"Append the code of supervisor `add` to the code buffer `buf` (pl-supervisor.c)."
function copySuperVisorCode!(buf::Vector{code}, add::Vector{code})::Nothing
    append!(buf, add)                                   # addMultipleBuffer(buf, add, len, code)
    return nothing
end

# PORT: pl-supervisor.c chainPredicateSupervisor
# (pl-supervisor.c:379-418 at the pin; the meta-argument branch since MOD4, `S_DET` since SSU1b)
# DIVERGES: the chained supervisor is a new code vector (the shared block `post` is not changed, nor freed: `freeCodesMem` is Julia's); the
# side table is `post`'s, as the `CA1_CLAUSEREF` operands index it by entry, not by position. The
# argument masks are `def.impl_clauses.args` (upstream's `def->impl.any.args`, the union's common field).
"Prepend `post` with the checks the predicate's declarations need — `S_SSU_DET` for an SSU predicate, `S_DET` for a `det/1` one (SSU1b), `S_MQUAL`/`S_LMQUAL` for a transparent meta-predicate (pl-supervisor.c)."
function chainPredicateSupervisor(
    def::Definition{T}, post::Tuple{Vector{code}, Vector{ClauseRef{T}}}
)::Tuple{Vector{code}, Vector{ClauseRef{T}}} where {T}
    meta = (def.flags & P_META) != 0 && (def.flags & P_TRANSPARENT) != 0
    if meta || (def.flags & (P_SSU_DET | P_DET)) != 0   # ison(def, P_SSU_DET|P_DET)
        codes = code[]                              # initBuffer(&buf)
        if (def.flags & P_SSU_DET) != 0
            push!(codes, S_SSU_DET)                 # addBuffer(&buf, encode(S_SSU_DET), code)
        end
        if (def.flags & P_DET) != 0
            push!(codes, S_DET)                     # addBuffer(&buf, encode(S_DET), code)
        end
        if meta && def.arity > 0                    # ison(def, P_META) && ison(def, P_TRANSPARENT)
            # (`def.arity > 0`: an arity-0 predicate has no masks, `impl_clauses.args === nothing`;
            # upstream's loop runs zero times there)
            loffset = -1
            args = def.impl_clauses.args::Vector{arg_info}
            for i in 0:(def.arity - 1)
                ma = args[i + 1].meta               # def->impl.any.args[i].meta
                if MA_NEEDS_TRANSPARENT(ma)
                    loffset = length(codes)         # entriesBuffer(&buf, code)
                    push!(codes, S_MQUAL)           # addBuffer(&buf, encode(S_MQUAL), code)
                    push!(codes, VAROFFSET(i))      # addBuffer(&buf, VAROFFSET(i), code)
                end
            end
            if loffset >= 0
                codes[loffset + 1] = S_LMQUAL       # baseBuffer(&buf, code)[loffset] = encode(S_LMQUAL)
            end
        end
        if !isempty(codes)                          # !isEmptyBuffer(&buf)
            copySuperVisorCode!(codes, post[1])     # copySuperVisorCode(&buf, post)
            return (codes, post[2])
        end
    end
    return post
end

# PORT: pl-supervisor.c createSupervisor
"The supervisor `def` needs now: its code and its side table (pl-supervisor.c)."
function createSupervisor(
    gd::PL_global_data{T}, def::Definition{T}
)::Tuple{Vector{code}, Vector{ClauseRef{T}}} where {T}
    codes = undefSupervisor(def)
    codes === nothing && (codes = dynamicSupervisor(def))
    codes === nothing && (codes = multifileSupervisor(def))
    codes === nothing && (codes = singleClauseSupervisor(gd, def))
    codes === nothing && (codes = listSupervisor(gd, def))
    sv = codes === nothing ? staticSupervisor(def) : codes
    return chainPredicateSupervisor(def, sv)
end

# PORT: pl-supervisor.c setSupervisor as setSupervisor!
# DIVERGES: no `PL_LOCK(L_PREDICATE)` and no `MEMORY_BARRIER()` (no threads, as `setDefaultSupervisor`); the supervisor is
# its code and its side table (`codes`, `crefs`), as `createSupervisor` returns it. Called by pl-wrap.jl's
# `$c_wrap_predicate`, as upstream's pl-wrap.c is its only caller.
"Install supervisor (`codes`, `crefs`) as `def`'s: the old one is kept when it is the same code, else the indexes are re-decided (pl-supervisor.c)."
function setSupervisor!(
    def::Definition{T}, codes::Vector{code}, crefs::Vector{ClauseRef{T}}
)::Nothing where {T}
    old, oldrefs = def.codes, def.codes_crefs

    if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)
        freeSupervisor(def, codes, false)
    else
        reconsiderIndexes!(def)
        def.codes = codes
        def.codes_crefs = crefs
        freeSupervisor(def, old, true)
    end

    return nothing
end

# PORT: pl-supervisor.c setDefaultSupervisor
# DIVERGES: no memory barrier; the table `codes_crefs` is stored BEFORE `codes` (a reader that sees the new code sees its table). Since THR-T14FIX
# the body runs under `PL_LOCK(L_PREDICATE)` as upstream's (pl-supervisor.c:494-507): two threads that first call the same predicate each ran
# `createSupervisor` from the shared `S_VIRGIN` and the later store replaced the code the earlier thread was already running, so its `S_TRUSTME`
# found no table (`supervisor_crefs`, src/pl-wrap.jl: "the running supervisor of $thread_init is not in its wrapper chain"). DIVERGES
# (representation): global field standing in for LD->reload.generation, owner TH1 (`gd.reload_generation`, read by `update_primary_index!`).
"""
    setDefaultSupervisor(gd, def) -> Bool

Install the supervisor `def` needs now, re-deciding its indexes when it changed; keep the old one
when it is the same code (pl-supervisor.c). A locked supervisor (`P_LOCKED_SUPERVISOR`) is kept.
"""
function setDefaultSupervisor(gd::PL_global_data{T}, def::Definition{T})::Bool where {T}
    if (def.flags & P_LOCKED_SUPERVISOR) == 0
        PL_LOCK(gd, L_PREDICATE)
        try
            old, oldrefs = def.codes, def.codes_crefs
            codes, crefs = createSupervisor(gd, def)
            if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)
                freeSupervisor(gd, def, codes, false)
                update_primary_index!(gd, def, gd.reload_generation, gd.clause_index)
            else
                reconsiderIndexes!(def)             # clause shape changed; re-decide
                update_primary_index!(gd, def, gd.reload_generation, gd.clause_index)
                def.codes_crefs = crefs
                def.codes = codes
                freeSupervisor(gd, def, old, true)
            end
        finally
            PL_UNLOCK(gd, L_PREDICATE)
        end
    end

    return true
end

# PORT: pl-supervisor.c sizeof_supervisor
# DIVERGES: a supervisor is its code vector without upstream's length word `base[-1]`: the shared blocks of the database
# (`_shared_supervisor`: upstream's length word 0) are 0 bytes, any other block is its length in code words. Called by
# `sizeof_predicate` (src/pl-proc.jl).
"The bytes of the supervisor `base` itself; 0 for a shared block (pl-supervisor.c)."
function sizeof_supervisor(cd::PL_code_data, base::Vector{code})::Int
    _shared_supervisor(cd, base) && return 0            # returns 0 for shared static supervisors
    return length(base) * sizeof(code)                  # size_t size = base[-1]; return size*sizeof(code)
end

# PORT: pl-supervisor.c MAX_FLI_ARGS
"The most arguments a foreign predicate with the `a1, a2, …` convention takes (pl-supervisor.c)."
const MAX_FLI_ARGS = 10

# PORT: pl-supervisor.c createForeignSupervisor as createForeignSupervisor!
# DIVERGES: `f` is the built-in's index in its dispatch table (decision 5; src/pl-ext.jl), where
# upstream's operand is the function's address (`ptr2code`). Since NF1 the non-deterministic
# supervisor is built as upstream's; since NF4 its `I_FCALLNDET<N>` (the `a1, a2, …` convention) runs
# too (`_fcall_ndet`, src/pl-ext.jl).
"Give foreign predicate `def` its supervisor calling built-in `f` (pl-supervisor.c)."
function createForeignSupervisor!(def::Definition{T}, f::Int)::Bool where {T}
    @assert (def.flags & P_FOREIGN) != 0
    if (def.flags & P_VARARG) == 0 && def.arity > MAX_FLI_ARGS
        error(
            "Too many arguments to foreign function $(repr(def.name))/$(def.arity) (>$MAX_FLI_ARGS)"
        )
    end
    if (def.flags & P_NONDET) == 0
        if (def.flags & P_VARARG) != 0
            def.codes = code[I_FCALLDETVA, code(f)]
        else
            def.codes = code[I_FCALLDET0 + code(def.arity), code(f), I_FEXITDET]
        end
    else
        if (def.flags & P_VARARG) != 0
            def.codes = code[I_FOPENNDET, I_FCALLNDETVA, code(f), I_FEXITNDET, I_FREDO]
        else
            def.codes = code[
                I_FOPENNDET, I_FCALLNDET0 + code(def.arity), code(f), I_FEXITNDET, I_FREDO
            ]
        end
    end
    return true
end

# PORT: pl-supervisor.c supervisorLength
# DIVERGES: a supervisor is its code vector without upstream's length word `base[-1]`: a block that is not one of the database's
# shared ones (`_shared_supervisor`: upstream's length word 0) is as long as its vector; a shared block is walked to its `I_EXIT`.
# The end test is upstream's plain `decode`; the step is `stepPC`, which reads through `fetchop`, so the database is an argument.
"The number of code words of the supervisor `base`, `I_EXIT` included (pl-supervisor.c)."
function supervisorLength(
    gd::PL_global_data, cd::PL_code_data, base::Vector{code}
)::Int
    _shared_supervisor(cd, base) || return length(base)         # size_t len = base[-1]; if ( len != 0 ) return len
    pc = 1
    while base[pc] != I_EXIT                                    # decode(*PC) != I_EXIT
        pc += 1 + codeTable(fetchop(gd, base, pc)).arguments    # PC = stepPC(PC)
    end
    return pc                                                   # PC++; return PC-base
end
