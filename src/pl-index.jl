# UPSTREAM: swipl-devel src/pl-index.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-index.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-index.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# JUST-IN-TIME CLAUSE INDEXING — SWI-Prolog's pl-index.c, transliterated function by function under
# upstream's names (`!` appended where a function mutates an argument), in upstream's order, with
# upstream's control flow, constants and `float` arithmetic (Float32 here, so every speedup and
# every decision is the one SWI computes). Upstream's quirks are kept and marked "verbatim".
#
# THE CONTRACT: indexing never changes answers. An index only selects which clauses are TRIED, in
# clause order; the caller unifies each one. `firstClause!` returns the first candidate and leaves
# in the `clause_choice` where `nextClause!` resumes.
#
# SYNC: 11.1.0 af9e2e7e (pl-index.c and pl-index.h; each changed function names its upstream commit)
# PORTED: lookup (`firstClause!`, `first_clause_guarded!`, `nextClause!`, the bucket, list and
# primary-index scans), index creation (`createIndex!`, `bestHash!`, `find_multi_argument_hash!`,
# `hashDefinition!`, `fill_clause_index!`), the assessment, the candidate indexes of static
# predicates (`set_candidate_indexes!`), the primary index (`update_primary_index!`), adding clauses
# to indexes (`addClauseToIndexes!`), deep indexes (list indexes and their sub-indexes), the
# index array (`insertIndex!`, `replaceIndex!`, …) and the `indexed` predicate property
# (`unify_index_pattern`).
#
# Also ported: what retract and clause garbage collection need — deleteActiveClauseFromIndexes and
# what it calls, cleanClauseIndexes and what it calls, shrunkpow2.
#
# Also ported (LEFTROWS9, no caller here, as upstream: nothing calls delClauseFromIndex): deleteClauseList,
# deleteClauseBucket and delClauseFromIndex.
#
# Also written (INDEXGAP1, nothing calls them: the garbage collector is the lingering list): the memory release
# (`freeClauseListRef!`, `vfree_clause_list_ref`, `lingerClauseListRef`, `unallocClauseIndexTableEntries!`,
# `unallocClauseIndexTable!`, `unalloc_index_array`, `unalloc_ci`, `deleteIndexesDefinition!`), the memory report
# `sizeofClauseIndexes` (it needs `sizeofClauseIndex`, written in this file, SMALL6) and the debug checks
# `checkClauseIndexSizes`, `checkClauseIndexes`, `listIndexGenerations`.
#
# The predicates `$candidate_indexes` and `$set_candidate_indexes` are in src/pl-proc.jl (`pl_candidate_indexes3_va`,
# `pl_set_candidate_indexes2_va`): PL_local_data is defined after this file.
#
# REPRESENTATION (each a DIVERGES at the function it touches):
#   * `argv` — SWI passes a call's arguments as a `Word` vector; here it is a VIEW of them
#     (`argv_frame`: the frame's argument slots; `argv_cells`: a compound's argument cells on the
#     global stack), read DEREFERENCED on the words as upstream's readers follow references. A deep
#     index descends into an argument compound through its argument cells (`argTermP(*argv, 0)`).
#   * A clause's keys are read from its head CODE (src/pl-comp.jl), exactly as upstream reads
#     them (`skipArgs`'s H_VOID_N defect: upstream defect, fixed in 0728e8c).
#   * Keys are words in SWI's layout (`indexOfWord`).

# ── PARAMETERS ──────────────────────────────────────────────────────────────────────────────────
# The five macros over `GD->clause_index` (pl-index.c:78-82); `conf` is that struct (`ctx.conf` in a search, `gd.clause_index`
# elsewhere). The `ci_*` flags write it (`ci_set_flag`, src/os/pl-prologflag.jl), `initClauseIndexing!` sets the defaults.
# PORT: pl-index.c MIN_SPEEDUP
"Do not create an index if the speedup is less (pl-index.c)."
MIN_SPEEDUP(conf::clause_index_conf)::Float32 = conf.min_speedup
# PORT: pl-index.c MAX_VAR_FRAC
"Do not create an index if the fraction of clauses with a variable in the position exceeds this."
MAX_VAR_FRAC(conf::clause_index_conf)::Float32 = conf.max_var_fraction
# PORT: pl-index.c MIN_SPEEDUP_RATIO
"Need at least this ratio of #clauses/speedup for creating an index (pl-index.c)."
MIN_SPEEDUP_RATIO(conf::clause_index_conf)::Float32 = conf.min_speedup_ratio
# PORT: pl-index.c MAX_LOOKAHEAD
"Most clauses looked ahead for an alternative on indexed clauses (pl-index.c)."
MAX_LOOKAHEAD(conf::clause_index_conf)::Int = conf.max_lookahead
# PORT: pl-index.c MIN_CLAUSES_FOR_INDEX
"Create an index if there are more than this number of clauses (pl-index.c)."
MIN_CLAUSES_FOR_INDEX(conf::clause_index_conf)::Int = conf.min_clauses

# ── TYPES ───────────────────────────────────────────────────────────────────────────────────────
# PORT: pl-index.c index_context
# DIVERGES: `conf` has no upstream field: it is the database's `GD->clause_index`, which upstream's macros reach through `GD`.
# DIVERGES: `active` has no upstream field. One context is SHARED per local data (see
# `_index_context!`), which is safe only while first_clause_search/next_clause_search are never re-entered mid-call;
# `active` is set on entry, cleared on exit and asserted clear on entry, so a violation — the VM,
# nested queries, deeper indexing may one day cause one — fails loudly, never corrupting a search.
# `reload_generation` (R2 LB6a) is upstream's `LD->reload.generation`, which `visibleClause` and `STATIC_RELOADING` read for every
# clause: representation only, it is copied from the local data (`ld.reload_generation`) at EVERY entry into a search (`_index_context!`: the first call and
# each redo/resume, as a choice point resumes the search), not at every clause.
# `transaction` (TX1c) is upstream's `LD->transaction`, which `visibleClause` reads (pl-inline.h:673-675): the thread's transaction state,
# `nothing` where a search has no local data. Inside a transaction a clause of the global generations is visible to the transaction's
# generation (above GEN_MAX) only through `transaction_visible_clause`, which needs it.
# `erased_skipped` has no upstream field: `visibleClauseCNT` adds to `LD->clauses.erased_skipped` itself; a search counts here, and its
# entry point adds the count to the local data's when it returns (`_index_context_done!`).
"The state of one clause search (pl-index.c `index_context`)."
mutable struct index_context{T}
    generation::gen_t                               # Current generation
    predicate::Definition{T}                        # Current predicate
    chp::Union{Nothing, ClauseChoice{T}}            # Clause choice point
    depth::Int                                      # current depth (0..)
    position::NTuple{MAXINDEXDEPTH + 1, iarg_t}     # Keep track of argument position
    active::Bool                                    # a search is using it (re-entrance guard)
    reload_generation::gen_t                        # LD->reload.generation, read at every entry into a search (R2 LB6a)
    transaction::Union{Nothing, ld_transaction{T}}  # LD->transaction, read at every entry into a search (TX1c)
    const conf::clause_index_conf                   # GD->clause_index of the context's database, by reference
    erased_skipped::Int64                           # the misses `visibleClauseCNT` has counted and the local data has not

    index_context{T}(
        generation, predicate, chp, depth, position, active, reload_generation, transaction,
        conf
    ) where {T} = new{T}(
        generation, predicate, chp, depth, position, active, reload_generation,
        transaction,
        conf, 0
    )
end

# ORIGINAL: the form of `visibleClauseCNT` (src/pl-inline.jl) a clause search calls, which has its context and no local data.
"`visibleClauseCNT` for the search `ctx`: a clause that is not visible is counted in the context (pl-inline.h)."
function visibleClauseCNT(ctx::index_context{T}, cl::Clause{T})::Bool where {T}
    visibleClause(cl, ctx.generation, ctx.reload_generation, ctx.transaction) && return true
    ctx.erased_skipped += 1                         # LD->clauses.erased_skipped++
    return false
end

"A position path holding only `END_INDEX_POS` — upstream's `.position[0] = END_INDEX_POS`."
const _TOP_POSITION = (END_INDEX_POS, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00)

# PORT: pl-index.c DEAD_INDEX
"A deleted slot in a clause-index array (pl-index.c `DEAD_INDEX`)."
const DEAD_INDEX = nothing
# PORT: pl-index.c ISDEADCI
"True for a deleted slot of a clause-index array (pl-index.c)."
ISDEADCI(ci) = ci === DEAD_INDEX     # no return annotation: inference narrows `ci` through it

# `ci.good_from` replaces the `good` flag of an index. A goal uses the index without any further test if its generation is not older.
# It is GOOD_NEVER until the index is complete and if we should look for a better one, GOOD_ALWAYS if no clause was skipped and
# otherwise the generation from which no goal sees a skipped clause. Generations are compared as signed integers, which makes goals
# in a transaction older than any generation except for GOOD_ALWAYS.
# PORT: pl-index.c GOOD_ALWAYS
# SYNC: 11.1.0 bc07dc370
"`good_from` of an index that skipped no clause (pl-index.c)."
const GOOD_ALWAYS = typemin(Int64)
# PORT: pl-index.c GOOD_NEVER
# SYNC: 11.1.0 bc07dc370
"`good_from` of an index that is not complete, or for which a better one is looked for (pl-index.c)."
const GOOD_NEVER = typemax(Int64)

# An index is published before it is filled, and goals that take the fast path do not test `incomplete`. `fill_clause_index!`
# therefore sets `good_from` last, with release semantics, and goals read it with acquire semantics before they read the index.
# PORT: pl-index.c index_good_from
# SYNC: 11.1.0 bc07dc370
"The generation from which goals may use `ci` without any further test (pl-index.c)."
@inline index_good_from(ci::clause_index)::Int64 = @atomic :acquire ci.good_from

# PORT: pl-index.c set_index_good_from
# SYNC: 11.1.0 bc07dc370
"Let goals from generation `good_from` on use `ci` without any further test (pl-index.c)."
@inline function set_index_good_from!(ci::clause_index, good_from::Int64)::Nothing
    @atomic :release ci.good_from = good_from
    return nothing
end

# PORT: pl-index.c UNUSABLECI
# SYNC: 11.1.0 fa69b38e5
"Dead, or invalid and waiting for `retireIndex!` (pl-index.c). Callers narrow `ci` with `ISDEADCI` first."
UNUSABLECI(ci::clause_index)::Bool = ci.invalid
UNUSABLECI(::Nothing)::Bool = true

# PORT: pl-index.c hash_hints
"What `bestHash!` decided an index should be (pl-index.c `hash_hints`)."
mutable struct hash_hints
    speedup::Float32                        # Expected speedup
    list::Bool                              # Use a list per key
    ln_buckets::UInt8                       # Lg2 of #buckets to use — a 5-bit field upstream
    args::NTuple{MAX_MULTI_INDEX, iarg_t}   # Hash these arguments
end
hash_hints() = hash_hints(0.0f0, false, 0x00, (0x00, 0x00, 0x00, 0x00))

# ORIGINAL: `&hints[n-1]` of the array upstream allocates for the maximum the caller asks for, which may be any `int`: here the
# array has the hints there are.
"The `n`-th of `hints`, which grows by what is missing."
function _hint_at!(hints::Vector{hash_hints}, n::Int)::hash_hints
    while length(hints) < n
        push!(hints, hash_hints())
    end
    return hints[n]
end

# PORT: pl-index.c STATIC_RELOADING
# DIVERGES: `rgen` is `LD->reload.generation` (see `index_context`): the search's `ctx.reload_generation`, or the database's.
"True while a static predicate is being reloaded: a reload is running (`rgen`) and `def` is not dynamic (pl-index.c)."
STATIC_RELOADING(rgen::gen_t, def::definition)::Bool =
    rgen != GEN_INVALID && (def.flags & P_DYNAMIC) == 0

# PORT: pl-index.h cref_matches
"Same as `!cref->d.key || cref->d.key == k` (pl-index.h)."
cref_matches(cref::clause_ref, k::word)::Bool = (cref.key == 0) | (cref.key == k)

# PORT: pl-index.h is_clean_definition
# SYNC: 11.1.0 bb8a1f1b6
"True if we do not need to check the generation (pl-index.h)."
is_clean_definition(def::definition)::Bool =
    (def.flags & (P_DYNAMIC | P_DIRTYREG | P_RELOADING)) == 0

# PORT: pl-index.c is_clean_predicate
"True if we do not need to check the generation; see also `cref_matches` (pl-index.c)."
is_clean_predicate(def::definition)::Bool = is_clean_definition(def)

# PORT: pl-index.c hashIndex
# SYNC: 10.1.21 bb4ccf710
# (TAG1 C2, swipl-devel bb4ccf71: `key >>= CELL_VAL_SHIFT` first, the 8 mask bits of a cell carry no value; the key is a kernel word, so
# consecutive integers and atom numbers step by 1 as upstream's. No divergence: no thread, memory or GC state is read.)
"Map a key to a bucket of `buckets` (a power of two) by Fibonacci hashing, on the key without its cell mask bits (pl-index.c)."
function hashIndex(key::word, buckets::UInt32)::UInt32
    key_bits = 64
    fib64 = 0x9E3779B97F4A7C15
    shift = key_bits - MSB(buckets)
    key >>= CELL_VAL_SHIFT                                  # consecutive values step by 1
    key ⊻= (key >> shift)
    return ((fib64 * key) >> shift) % UInt32
end

"""
    argv_frame(ld, base)
    argv_cells(ld, p)

The arguments a clause search keys on — upstream's `Word argv` (pl-index.c) — in two forms: the
frame's argument slots from position `base` (the VM's `ARGP = argFrameP(FR, 0)`); since L1c
sub-commit 5 the argument CELLS of the compound at global position `p` (a deep index's descent from
the first, upstream's `argTermP(*argv, 0)`; also a goal put on the global stack). Both are read on
the WORDS (`_argv_key`, `_argv_is_var`). Built per call; neither allocates. (The third form, a goal
TERM's children — `argv_term` — was deleted with the term `indexOfWord` once no caller held a goal
term, 2026-10-23.)
"""
struct argv_frame{L}
    ld::L
    base::Int
end
struct argv_cells{L}
    ld::L
    p::Int
end

# ORIGINAL: argument `i` of a frame or cell argv as a LOCATION for `_deref_loc` (src/pl-prims.jl):
# a slot (`-i`) or a global position (L1c sub-commit 5).
"The location of argument `i` (0-based) of `argv`."
@inline _argv_loc(v::argv_frame, i::Int)::Int = -(v.base + i + 1)
@inline _argv_loc(v::argv_cells, i::Int)::Int = v.p + 1 + i

# PORT: pl-index.c indexOfWord as _index_key_loc
# (L1d step 4; user, 2026-10-16: ported faithfully — the key IS the word: `case TAG_ATOM: break;`, an
# inline TAG_INTEGER the word, TAG_COMPOUND its functor word `*valPtr(w)`; no table, no name hash)
# DIVERGES: on a dereferenced LOCATION; an attributed variable (AV1) keys 0 as upstream's TAG_ATTVAR,
# never its word (a variable: no clause may be excluded); `$expr/n` (Q2, kernel-only) keys 0, a wildcard; a value-table
# word (upstream's indirect: a float, a string, a big integer or a rational) its value's key
# (`_value_index_key`, the role `murmur_key`/`bignum_index` play upstream); a tagged integer its word
# only where the term type keys integers apart from every other value (`ld.int_word_keys`), else its
# value's key.
"The index key of the term at a dereferenced location (pl-index.c `indexOfWord`, on the words)."
function _index_key_loc(ld, k::UInt8, w::word, p::Int)::word   # (`ld` untyped: this file loads before pl-global.jl)
    k == DU_CELL && return word(0)                          # TAG_VAR: 0
    k == DU_ATTVAR && return word(0)                        # TAG_ATTVAR: 0, a wildcard (AV1)
    if k == DU_WORD
        isAtomW(w) && return w                              # TAG_ATOM: break — the atom_t
        f = ld.gstack[valPtr(w)]                            # TAG_COMPOUND: w = *valPtr(w)
        nameFunctor(ld.functors, f) == ld.atom_dexpr && return word(0)   # `$expr/n`, a wildcard
        return f
    end
    if k == DU_VALUE
        (isTaggedIntW(w) && ld.int_word_keys) && return w  # TAG_INTEGER, STG_INLINE: break
        return _value_index_key(_value_term(ld, w))        # an indirect: murmur_key/bignum_index
    end
    error("_index_key_loc: no location kind $k")           # (unreachable: four kinds)
end

# ORIGINAL: `indexOfWord(argv[i])` for both argv forms, on the words (L1c sub-commit 5).
"The index key of argument `i` (0-based) of `argv`."
function _argv_key(v::Union{argv_frame, argv_cells}, i::Int)::word
    k, w, p = _deref_loc(v.ld, _argv_loc(v, i))
    return _index_key_loc(v.ld, k, w, p)
end

# PORT: pl-index.c index_of_word
# DIVERGES: takes the dereferenced location `_deref_loc` returns, as `_index_key_loc` does (`indexOfWord(w)`
# follows `TAG_REFERENCE` itself); `ld` is untyped as in the rest of this file. Upstream's is the
# non-inlined `indexOfWord`, for tabling (pl-index.c:254-257); the kernel has one function, so this is its name.
"The index key of the term at a dereferenced location: the non-inlined `indexOfWord` (pl-index.c `index_of_word`)."
function index_of_word(ld, k::UInt8, w::word, p::Int)::word
    return _index_key_loc(ld, k, w, p)
end

# PORT: pl-index.c getIndexOfTerm
# (pl-index.c:259-263 at the pin: `word w = *valTermRef(t); return indexOfWord(w);`)
# DIVERGES: the key is `_index_key_loc` at the location the term reference dereferences to (upstream's
# `indexOfWord` follows `TAG_REFERENCE` itself, `w = *unRef(w); continue`), so it has `_index_key_loc`'s
# differences; `ld` is untyped as in the rest of this file (it loads before pl-global.jl).
"The index key of the term the term reference `t` holds (pl-index.c `getIndexOfTerm`)."
function getIndexOfTerm(ld, t::Int)::word
    k, w, p = _deref_loc(ld, -(t + 1))                      # w = *valTermRef(t), then the references
    return _index_key_loc(ld, k, w, p)
end

# PORT: pl-index.c is_var as _argv_is_var
# DIVERGES: takes an argv view and a position (`is_var(&argv[i])`); the location is dereferenced on
# the words (`_deref_loc`, L1c sub-commit 5) and an unbound cell is a variable — or, since AV1, an
# attributed variable (upstream's test is `canBind(*p)`). (The term `is_var` went with the term path,
# 2026-10-23.)
"Whether argument `i` (0-based) of `argv` is an unbound variable, attributed or not (pl-index.c `is_var`)."
function _argv_is_var(v::Union{argv_frame, argv_cells}, i::Int)::Bool
    k, _, _ = _deref_loc(v.ld, _argv_loc(v, i))
    return k == DU_CELL || k == DU_ATTVAR                  # canBind(*p)
end

# PORT: pl-index.c canIndex
# DIVERGES: takes an argv view and a position, as `_argv_is_var`, and is its negation: upstream's loop
# (`TAG_VAR` and `TAG_ATTVAR` false, `TAG_REFERENCE` followed, anything else true) is `_deref_loc` plus the
# test of `_argv_is_var`. Upstream's only caller is `bestHash` (pl-index.c:3066), which here tests
# `_argv_key(av, i) != 0` instead (see there), so nothing calls this one.
"Whether argument `i` (0-based) of `argv` can be indexed: it is not a variable, attributed or not (pl-index.c `canIndex`)."
function canIndex(v::Union{argv_frame, argv_cells}, i::Int)::Bool
    return !_argv_is_var(v, i)
end

# DIVERGES (the divergence audit, S05; user, 2026-10-06; narrowed in L1d step 4): `listSupervisor`
# takes the keys `ATOM_nil` and `FUNCTOR_dot2` as identity. Since L1d step 4 an atom's and a
# functor's key is its WORD, a handle that cannot collide — but a VALUE's key is a HASH
# (`_value_index_key`), so one that comes out equal to either reserved word is moved off it, BY
# CONSTRUCTION. Flipping the lowest bit of a functor's number field keeps every tag bit, and a
# functor's arity. Every other use of key equality only narrows an index: on a collision it gives
# more candidates, which unification rejects.
"A hashed key moved off the reserved words `ATOM_nil` and `FUNCTOR_dot2` (see above)."
function _unreserved(w::word)::word
    (w == ATOM_nil || w == FUNCTOR_dot2) || return w
    return w ⊻ (word(1) << (LMASK_BITS + F_ARITY_BITS))
end

"The index key of a grounded value whose `gnd_key` is `g`: never 0, a functor or a reserved word."
_gnd_index_key(g::word)::word = _unreserved(clean_index_key(g))

# PORT: pl-index.c indexOfWord as _value_index_key
# (its INDIRECT cases: TAG_STRING and TAG_FLOAT through `murmur_key`, a big integer through `bignum_index`)
# DIVERGES: the term type's `gnd_key` (a key that follows its `gnd_equal`, src/term_interface.jl)
# cleaned, in place of a hash of the indirect's words; 0, a WILDCARD, when the term type gives no
# key (CLAUDE.md: a key follows equality, or there is none).
"The index key of the grounded value `t` (an indirect upstream): its `gnd_key` cleaned, or 0."
function _value_index_key(t)::word
    g = gnd_key(t)
    g === nothing && return word(0)
    return _gnd_index_key(g)
end

# ORIGINAL: the location form of `index_of_word` (above)
# (pl-index.c: "non-inlined version used in tabling": `return indexOfWord(w);`)
# DIVERGES: the key is `_index_key_loc` at the location `loc` dereferences to (upstream's `indexOfWord` follows
# `TAG_REFERENCE` itself, `w = *unRef(w); continue`), so it has `_index_key_loc`'s differences; `loc` is a location as
# `_deref_loc` takes it (a slot `-(t+1)` of a term reference, or a global position); `ld` is untyped as in the rest of
# this file (it loads before pl-global.jl).
"The index key of the term at the location `loc` (pl-index.c `index_of_word`)."
function index_of_word(ld, loc::Int)::word
    k, w, p = _deref_loc(ld, loc)
    return _index_key_loc(ld, k, w, p)
end

# PORT: pl-index.c next_clause_unindexed
"The next clause from `ctx.chp.cref`, without keys (pl-index.c)."
function next_clause_unindexed!(
    ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    chp = ctx.chp::ClauseChoice{T}
    if is_clean_predicate(ctx.predicate)                                # O_INDEX_STATIC
        cref = chp.cref
        if cref !== nothing
            chp.key = 0
            chp.cref = cref.next
        end
        return cref
    else
        cref = chp.cref
        while cref !== nothing
            if visibleClauseCNT(ctx, cref.clause::Clause{T})
                chp.key = 0
                setClauseChoice!(cref.next, ctx)
                return cref
            end
            cref = cref.next
        end
        return nothing
    end
end

# PORT: pl-index.c next_clause_primary_index
"""
The next clause from `ctx.chp.cref` whose key matches `ctx.chp.key`, looking up to
`MAX_LOOKAHEAD` clauses ahead for the one after it (pl-index.c).
"""
function next_clause_primary_index!(
    ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    chp = ctx.chp::ClauseChoice{T}
    key = chp.key
    if is_clean_predicate(ctx.predicate)                                # O_INDEX_STATIC
        cref, next = matching_clause(chp.cref, key, ctx.conf)
        if cref !== nothing
            chp.cref = next
        end
        return cref
    else
        cref = chp.cref
        while cref !== nothing
            if cref_matches(cref, key) && visibleClauseCNT(ctx, cref.clause::Clause{T})
                result = cref
                maxsearch = MAX_LOOKAHEAD(ctx.conf)
                cref = cref.next
                while cref !== nothing
                    if cref_matches(cref, key)
                        if visibleClauseCNT(ctx, cref.clause::Clause{T})
                            chp.cref = cref
                            return result
                        end
                    end
                    if (maxsearch -= 1) == 0
                        setClauseChoice!(cref, ctx)
                        return result
                    end
                    cref = cref.next
                end
                chp.cref = nothing
                return result
            end
            cref = cref.next
        end
    end
    return nothing
end

# PORT: pl-index.c nextClauseFromList
# `gd`, here and in the functions below, is the database whose break table `fetchop` reads (upstream's `GD`); it has no type
# because this file loads before pl-global.jl, which defines `PL_global_data`.
"""
The next clause from a list index: the clause list of the matching key — descending into a deeper
index when the key is a functor — or, when no list has the key, the list of variable clauses
(pl-index.c).
"""
function nextClauseFromList!(
    gd, ci::ClauseIndex{T}, argv::A, ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    chp = ctx.chp::ClauseChoice{T}
    key = chp.key
    cref = chp.cref
    while cref !== nothing
        if cref.key == key
            cl = cref.clauses::ClauseList{T}
            if isFunctor(cref.key) && ctx.depth < MAXINDEXDEPTH
                an = Int(ci.args[1]) - 1
                ctx.position = Base.setindex(ctx.position, an % iarg_t, ctx.depth + 1)
                ctx.depth += 1
                ctx.position = Base.setindex(ctx.position, END_INDEX_POS, ctx.depth + 1)
                return _descend_first_clause!(gd, argv, an, cl, ctx)
            end
            chp.key = 0                         # See (*)
            chp.cref = cl.first_clause
            return next_clause_unindexed!(ctx)
        end
        cref = cref.next
    end
    if key != 0
        chp.key = 0
        cref = chp.cref
        while cref !== nothing
            if cref.key == 0
                cl = cref.clauses::ClauseList{T}
                chp.cref = cl.first_clause
                return next_clause_unindexed!(ctx)
            end
            cref = cref.next
        end
    end
    return nothing
end

# PORT: pl-index.c nextClauseFromBucket
"The next clause from a bucket: a list index's lists, or a clause chain (pl-index.c)."
function nextClauseFromBucket!(
    gd, ci::ClauseIndex{T}, argv::A, ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    if ci.is_list
        return nextClauseFromList!(gd, ci, argv, ctx)
    end
    return next_clause_primary_index!(ctx)
end

# PORT: pl-index.c setClauseChoice
"Point the choice at the first clause from `cref` visible in the search's generation (pl-index.c)."
function setClauseChoice!(
    cref::Union{Nothing, ClauseRef{T}}, ctx::index_context{T}
)::Nothing where {T}
    if !is_clean_predicate(ctx.predicate)                               # O_INDEX_STATIC
        while cref !== nothing && !visibleClauseCNT(ctx, cref.clause::Clause{T})
            cref = cref.next
        end
    end
    (ctx.chp::ClauseChoice{T}).cref = cref
    return nothing
end

# PORT: pl-index.c join_multi_arg_keys
"One key from the keys of a multi-argument index's arguments (pl-index.c)."
function join_multi_arg_keys(key::NTuple{MAX_MULTI_INDEX, word}, len::Int)::word
    k = word(MurmurHashAligned2(key, 8 * len, MURMUR_SEED))
    return clean_index_key(k)
end

# ORIGINAL: the deep descent of `nextClauseFromList` (pl-index.c: `argv = argTermP(*argv, 0)` of the
# indexed argument, its arity the new `argc`), for both argv forms (L1c sub-commit 5): a compound
# WORD descends into its argument CELLS (`argv_cells`). The search reads keys by argument POSITION,
# level by level (the deep walk is `first_clause_guarded!` again, over an argv), and nothing unifies
# or binds them — the VM unifies the frame's own argument with the clause chosen. (The term argv's
# descent, a term's child as a term, went with `argv_term`, 2026-10-23.)
"Search `cl` with the arguments of argument `an` (a compound) of `argv`: the deep index's descent."
function _descend_first_clause!(
    gd, argv::Union{argv_frame, argv_cells}, an::Int, cl::ClauseList{T},
    ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    ld = argv.ld
    _, w, _ = _deref_loc(ld, _argv_loc(argv, an))
    q = valPtr(w)                                           # argv = argTermP(*argv, 0)
    return first_clause_guarded!(
        gd, argv_cells(ld, q), arityFunctor(ld.functors, ld.gstack[q]), cl, ctx
    )
end

# PORT: pl-index.c indexKeyFromArgv
"The key of the call `argv` for index `ci`; 0 when an indexed argument is unbound (pl-index.c)."
function indexKeyFromArgv(ci::ClauseIndex{T}, argv::A)::word where {T, A}
    if ci.args[2] == 0
        return _argv_key(argv, Int(ci.args[1]) - 1)
    else
        key = (word(0), word(0), word(0), word(0))
        harg = 0
        while harg < MAX_MULTI_INDEX && ci.args[harg + 1] != 0          # bounded: see below
            k = _argv_key(argv, Int(ci.args[harg + 1]) - 1)
            k == 0 && return word(0)
            key = Base.setindex(key, k, harg + 1)
            harg += 1
        end
        return join_multi_arg_keys(key, harg)
    end
end
# (Upstream's loops over `args` stop at the first 0 without a bound; all MAX_MULTI_INDEX slots in
# use would read past the array. The bound changes nothing for the at most two arguments in use.)

# PORT: pl-index.c is_satifies_index
"Quick test whether a not-yet-realised index can be used for the call `argv` (pl-index.c)."
function is_satifies_index(ci::ClauseIndex{T}, argv::A)::Bool where {T, A}
    a0 = ci.args[1]
    if a0 == 0 || _argv_is_var(argv, Int(a0) - 1)
        return false                    # DEAD_INDEX and var first arg
    end
    i = 2
    while i <= MAX_MULTI_INDEX && (a0 = ci.args[i]) != 0
        if _argv_is_var(argv, Int(a0) - 1)
            return false
        end
        i += 1
    end
    return true
end

# PORT: pl-index.c iargsName
# DIVERGES: MEMORY — the text is returned as a String, where upstream writes into the caller's `buf` or a `static char sbuf[64]`
# (and exists only under O_DEBUG/O_MAINTENANCE); with the C's one static buffer there is no second-thread or GC case here.
# The loop is bounded by MAX_MULTI_INDEX as `join_multi_arg_keys`'s callers are (upstream stops at the first 0 unbounded).
"The text `[1,2]` of the arguments `args` an index hashes, up to the first 0 (pl-index.c, a debug aid)."
function iargsName(args::NTuple{MAX_MULTI_INDEX, iarg_t})::String
    io = IOBuffer()
    print(io, '[')
    i = 1
    while i <= MAX_MULTI_INDEX && args[i] != 0
        i > 1 && print(io, ',')
        print(io, Int(args[i]))
        i += 1
    end
    print(io, ']')
    return String(take!(io))
end

# PORT: pl-index.c consider_better_index
"Given an index with `speedup` for `nclauses`, should we look for a better one? (pl-index.c)"
consider_better_index(speedup::Float32, nclauses::UInt32, conf::clause_index_conf)::Bool =
    nclauses > MIN_CLAUSES_FOR_INDEX(conf) % UInt32 &&
    Float32(nclauses) / speedup > MIN_SPEEDUP_RATIO(conf)

# PORT: pl-index.c existing_hash
# DIVERGES: returns the key with the index instead of writing it through `keyp`; `cip` is the array and the position `from` in it.
"The first index the call `argv` has a key for, and that key (pl-index.c)."
function existing_hash(
    cip::Vector{C}, argv::A, from::Int=1
)::Tuple{C, word} where {C <: Union{Nothing, ClauseIndex}, A}
    for i in from:length(cip)
        ci = cip[i]
        ISDEADCI(ci) && continue        # upstream reads the zeroed DEAD_INDEX and skips it
        if ci.entries !== nothing || is_satifies_index(ci, argv)
            k = indexKeyFromArgv(ci, argv)
            if k != 0
                return (ci, k)
            end
        end
    end
    return (nothing, word(0))
end

"The type of `CI_RETRY`."
struct ci_retry_t end
# PORT: pl-index.c CI_RETRY
"`createIndex!`'s result when the index was invalidated while being built (pl-index.c)."
const CI_RETRY = ci_retry_t()

# PORT: pl-index.c createIndex
"""
Add a new index to the clause list if it provides a speedup of at least `MIN_SPEEDUP` — better
than `better_than` when given. Returns the index, `nothing` when no better index is possible, or
`CI_RETRY` (pl-index.c).
"""
function createIndex!(
    gd, argv::A, argc::Int, clist::ClauseList{T},
    better_than::Union{Nothing, ClauseIndex{T}}, ctx::index_context{T}
)::Union{Nothing, ClauseIndex{T}, ci_retry_t} where {T, A}
    hints = hash_hints()
    if bestHash!(gd, argv, argc, clist, better_than, hints, ctx)
        ci = hashDefinition!(gd, clist, hints, ctx)
        if ci !== nothing
            while ci.incomplete
                wait_for_index!(gd, ci, clist, ctx)
            end
            MEMORY_ACQUIRE()                            # sync with completed_index!
            if ci.invalid
                return CI_RETRY
            end
            return ci
        end
        return CI_RETRY
    end
    return nothing
end

# An erased clause that is still in the clause list is visible to goals of an older generation: a goal that started before the clause was
# erased and all goals of a transaction or snapshot that started before. We call this an old goal. An old goal finds the clause if it
# scans the clause list or uses an index that was created before the clause was erased. An index that is created later is filled from
# the clauses that are not erased and thus misses clauses the old goal must see. The same holds for concluding that a predicate has no
# clauses from the number of clauses that are not erased.
#
#   - `sees_erased` tells whether a goal may see an erased clause of the predicate. It compares the generation of the goal to
#     `def.last_erased`, see `setLastErased` (pl-proc.c).
#   - An index that is created for a goal that does not see erased clauses is filled as before. If erased clauses are skipped, the index
#     records `def.last_erased` in `ci.skipped_erased`. An old goal only uses such an index if `index_covers`.
#   - If the old goal cannot use the index, the index is replaced by one that also holds the erased clauses (`ci.keeps_erased`). This is
#     the index we would have if it was created before these clauses were erased. It is assessed and dimensioned for all clauses in the
#     clause list. This is only done for a plain index at the outermost level of a dynamic predicate, see `fill_erased_clause!`. In all
#     other cases the old goal scans the clause list.
#   - Old goals keep their assessments of the arguments apart from those of the other goals, see `erased_arg_info!`. They are reset where
#     the assessments of the other goals are. If they show that the argument of an index cannot be indexed when the erased clauses are
#     included, the index is left to the other goals and the old goal tries the next index, or creates one on another argument.
#
# A clause that is both created and erased inside a running transaction has generations that are local to this transaction. It is only
# visible to goals of this transaction that are older than the erase, i.e., goals that started before the erase and search for their
# first clause after it. `ci.skipped_tr` tells that such a clause is not in the index. We do not know when it was erased and thus only
# use the index for goals of the current transaction generation. (`ci.good_from`: see `GOOD_ALWAYS`.)

# PORT: pl-index.c sees_erased
# SYNC: 11.1.0 bc07dc370
# DIVERGES (representation only): `LD->transaction` is `ctx.transaction`, here and in `index_covers`; a generation above
# GEN_TRANSACTION_BASE is only made inside a transaction, where it is set.
"Whether the goal of `ctx` may see an erased clause of its predicate (pl-index.c)."
@inline function sees_erased(ctx::index_context{T})::Bool where {T}
    gen = ctx.generation
    if gen >= GEN_TRANSACTION_BASE
        tr = ctx.transaction::ld_transaction{T}
        if gen < tr.generation                          # older than our last change
            return true
        end
        gen = tr.gen_start
    end
    return gen < ctx.predicate.last_erased
end

# PORT: pl-index.c index_keeps_erased
# SYNC: 11.1.0 bc07dc370
"True if an index that is created for this goal must hold the erased clauses that are still in the clause list (pl-index.c)."
@inline index_keeps_erased(ctx::index_context)::Bool =
    ctx.depth == 0 && (ctx.predicate.flags & P_DYNAMIC) != 0 && sees_erased(ctx)

# PORT: pl-index.c assessed_clauses
# SYNC: 11.1.0 bc07dc370
"The number of clauses arguments are assessed for (pl-index.c)."
@inline function assessed_clauses(clist::clause_list, keep_erased::Bool)::UInt
    if keep_erased
        return UInt(clist.number_of_clauses) + clist.erased_clauses
    end
    return UInt(clist.number_of_clauses)
end

# PORT: pl-index.c erased_arg_info
# SYNC: 11.1.0 bc07dc370
"""
The assessments of the old goals of `def` (pl-index.c). Old goals that see erased clauses assess arguments for an index that holds all
clauses in the clause list. They keep these assessments in `def.erased_args`, apart from those of the other goals, so neither kind of
goal uses or replaces the assessments of the other. The array is allocated when an old goal first assesses an argument.
"""
function erased_arg_info!(def::definition)::Vector{arg_info}
    ea = @atomic def.erased_args
    if ea === nothing
        ai = [arg_info() for _ in 1:(def.arity)]
        r = @atomicreplace def.erased_args nothing => ai    # COMPARE_AND_SWAP_PTR; the loser's array is the collector's
        return r.success ? ai : r.old::Vector{arg_info}
    end
    return ea
end

# PORT: pl-index.c clear_erased_assessments
# SYNC: 11.1.0 bc07dc370
"Forget the assessments of the old goals of `def` (pl-index.c)."
function clear_erased_assessments!(def::definition)::Nothing
    ea = @atomic def.erased_args
    if ea !== nothing
        for i in 1:(def.arity)
            ea[i].assessed = false
        end
    end
    return nothing
end

# PORT: pl-index.c indexed_clauses
# SYNC: 11.1.0 bc07dc370
"The number of clauses `ci` was assessed for (pl-index.c)."
@inline function indexed_clauses(ci::clause_index, clist::clause_list)::UInt
    if ci.keeps_erased
        return UInt(clist.number_of_clauses) + clist.erased_clauses
    end
    return UInt(clist.number_of_clauses)
end

# PORT: pl-index.c no_visible_clause
# SYNC: 11.1.0 bc07dc370
"""
True if the goal sees no clause of a clause list in which all clauses are erased (pl-index.c). The functions that erase a clause update
`def.last_erased` and the number of erased clauses before they decrement the number of clauses.
"""
@inline function no_visible_clause(clist::clause_list, ctx::index_context)::Bool
    MEMORY_ACQUIRE()                                    # sync with setLastErased()
    return clist.erased_clauses == 0 || !sees_erased(ctx)
end

# PORT: pl-index.c index_covers
# SYNC: 11.1.0 bc07dc370
"True if no clause that was skipped when filling `ci` is visible to the goal (pl-index.c)."
@inline function index_covers(ci::clause_index, ctx::index_context{T})::Bool where {T}
    if ci.skipped_erased == 0 && !ci.skipped_tr
        return true
    else
        gen = ctx.generation
        if gen >= GEN_TRANSACTION_BASE
            tr = ctx.transaction::ld_transaction{T}
            if ci.skipped_tr && gen < tr.generation
                return false
            end
            gen = tr.gen_start
        end
        return gen >= ci.skipped_erased
    end
end

# For a goal that cannot use the index it found, see `index_covers`. Kept apart so that the common path does not pay for them.

# PORT: pl-index.c index_after
# SYNC: 11.1.0 bc07dc370
# DIVERGES (representation only): the place after `ci` is the array and a position in it, where upstream's is a pointer into the array.
"The current array of indexes of `clist` and the position after `ci` in it; position 0 if `ci` is not in this array (pl-index.c)."
@noinline function index_after(
    clist::ClauseList{T}, ci::ClauseIndex{T}
)::Tuple{Union{Nothing, Vector{Union{Nothing, ClauseIndex{T}}}}, Int} where {T}
    cip = clist.clause_indexes
    if cip !== nothing
        for i in eachindex(cip)
            if cip[i] === ci
                return (cip, i + 1)
            end
        end
    end
    return (cip, 0)
end

# PORT: pl-index.c first_clause_scan
# SYNC: 11.1.0 bc07dc370
"Scan the clause list, as `first_clause_guarded!` does at its end (pl-index.c)."
@noinline function first_clause_scan!(
    argv::A, clist::ClauseList{T}, ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    chp = ctx.chp::ClauseChoice{T}
    chp.key = _argv_key(argv, Int(clist.primary_index))
    chp.cref = clist.first_clause
    if chp.key != 0
        return next_clause_primary_index!(ctx)
    else
        return next_clause_unindexed!(ctx)
    end
end

# PORT: pl-index.c first_clause_guarded
"""
Find the first clause of `clist` that may match the call `argv` (with `argc` arguments) and leave
in `ctx.chp` where the search resumes (pl-index.c).
"""
function first_clause_guarded!(
    gd, argv::A, argc::Int, clist::ClauseList{T}, ctx::index_context{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    chp = ctx.chp::ClauseChoice{T}
    cref::Union{Nothing, ClauseRef{T}} = nothing
    # If `clist->unindexed`, no primary index is possible.
    if clist.unindexed || argc == 0
        chp.cref = clist.first_clause
        return next_clause_unindexed!(ctx)
    end
    @label retry
    cref = nothing
    if clist.number_of_clauses == 0
        if no_visible_clause(clist, ctx)
            return nothing
        end
        # an old goal and only erased clauses: do not scan them all in the fast path
        pkey = _argv_key(argv, Int(clist.primary_index))
        @goto hashes
    end
    pindex = Int(clist.primary_index)
    pkey = _argv_key(argv, pindex)
    # Fast path (#1386): at the outermost call, if the primary-index argument is bound and the
    # predicate is small, try the primary index before probing candidate hash indexes.
    if pkey != 0 && ctx.depth == 0 &&
        (
            clist.number_of_clauses <= MIN_CLAUSES_FOR_INDEX(ctx.conf) % UInt32 ||
            STATIC_RELOADING(ctx.reload_generation, ctx.predicate)
        )
        chp.key = pkey
        chp.cref = clist.first_clause
        cref = next_clause_primary_index!(ctx)
        if cref === nothing ||
            !(
            chp.cref !== nothing && (chp.cref::ClauseRef{T}).key == pkey && cref.key == pkey
        )
            return cref
        end
        # else duplicate primary key: fall through to try hash
    end
    @label hashes
    # Deal with possible hashes
    cip = clist.clause_indexes
    if cip !== nothing
        from = 1                        # `cip` is a pointer into the array upstream: the array and a position
        @label next_index
        best_index, k = existing_hash(cip, argv, from)
        if best_index !== nothing
            chp.key = k
            good_from = index_good_from(best_index)
            if (ctx.generation % Int64) < good_from
                if good_from == GOOD_NEVER
                    if !clist.fixed_indexes &&
                        !STATIC_RELOADING(ctx.reload_generation, ctx.predicate) &&
                        consider_better_index(
                            best_index.speedup, indexed_clauses(best_index, clist) % UInt32,
                            ctx.conf
                        )
                        ci = createIndex!(gd, argv, argc, clist, best_index, ctx)
                        if ci !== nothing
                            if ci === CI_RETRY
                                @goto retry
                            end
                            ci = ci::ClauseIndex{T}
                            chp.key = indexKeyFromArgv(ci, argv)
                            @assert chp.key != 0
                            best_index = ci
                        end
                    end
                    if best_index.incomplete || best_index.invalid
                        wait_for_index!(gd, best_index, clist, ctx)     # see retireIndex!
                        @goto retry
                    end
                    MEMORY_ACQUIRE()                    # sync with completed_index!
                end
                if !index_covers(best_index, ctx)
                    if !best_index.keeps_erased && !best_index.is_list &&
                        index_keeps_erased(ctx)
                        if !erased_args_unindexable!(gd, argc, clist, best_index, ctx)
                            retireIndex!(gd, ctx.predicate, clist, best_index)
                            @goto retry                 # create one that has them
                        end
                        cip2, from = index_after(clist, best_index)
                        if from != 0 && cip2 !== nothing
                            cip = cip2
                            @goto next_index            # try the next one
                        end
                    end
                    return first_clause_scan!(argv, clist, ctx)
                end
            end
            hi = hashIndex(chp.key, best_index.buckets)
            bkt = (best_index.entries::Vector{ClauseBucket{T}})[hi + 1]
            bkey = @atomic :monotonic bkt.key   # volatile: read once, an assert may reset it to 0 (SYNC: 10.1.21 b111a21f0)
            if bkey != 0 && chp.key != bkey
                return nothing
            end
            chp.cref = bkt.head
            return nextClauseFromBucket!(gd, best_index, argv, ctx)
        end
    end
    chp.key = pkey                      # existing_hash may have overwritten it
    if clist.fixed_indexes              # set_candidate_indexes() has been run
        chp.cref = clist.first_clause
        if chp.key != 0
            return next_clause_primary_index!(ctx)
        else
            return next_clause_unindexed!(ctx)
        end
    end
    if (ctx.predicate.flags & (P_DYNAMIC | P_MULTIFILE | P_THREAD_LOCAL | P_FOREIGN)) ==
       0 &&
        ctx.depth == 0
        set_candidate_indexes!(gd, ctx.predicate, clist, 10, true, ctx.conf)
        @goto retry
    end
    if !STATIC_RELOADING(ctx.reload_generation, ctx.predicate)
        ci = createIndex!(gd, argv, argc, clist, nothing, ctx)
        if ci !== nothing
            if ci === CI_RETRY
                @goto retry
            end
            ci = ci::ClauseIndex{T}
            chp.key = indexKeyFromArgv(ci, argv)
            @assert chp.key != 0
            if index_covers(ci, ctx)
                hi = hashIndex(chp.key, ci.buckets)
                chp.cref = (ci.entries::Vector{ClauseBucket{T}})[hi + 1].head
                return nextClauseFromBucket!(gd, ci, argv, ctx)
            end
            chp.key = pkey              # filled for another goal
        end
    end
    if cref !== nothing                 # from primary-first fast-path fallthrough
        return cref
    end
    chp.cref = clist.first_clause
    if chp.key != 0
        return next_clause_primary_index!(ctx)
    else
        return next_clause_unindexed!(ctx)
    end
end

"""
The search context for one call of `first_clause_search!`/`next_clause_search!`: the local data's scratch
`index_ctx`, reset — upstream declares a fresh `index_context` on the C stack. One per local data
is enough: neither function is entered again before it returns (a caller's nested enumeration runs
BETWEEN calls, and resets it in turn), and nothing keeps the context past the call. A context per
call was a heap allocation on every `next_clause_search!` — every step of every enumeration.
"""
function _index_context!(
    ctx::index_context{T}, generation::gen_t, def::Definition{T}, chp::ClauseChoice{T},
    rgen::gen_t, tr::Union{Nothing, ld_transaction{T}}
)::index_context{T} where {T}
    @assert !ctx.active "first_clause_search!/next_clause_search! re-entered: the shared index_context is in use"
    ctx.active = true
    ctx.reload_generation = rgen
    ctx.transaction = tr
    ctx.generation = generation
    ctx.predicate = def
    ctx.chp = chp
    ctx.depth = 0
    ctx.position = _TOP_POSITION
    return ctx
end

# ORIGINAL: the end of a search on the shared context (see `index_context`); also after a search that threw.
"Release the search context `ctx` of `ld` and add the erased clauses the search skipped to the thread's count."
function _index_context_done!(ld, ctx::index_context{T})::Nothing where {T}
    ld.clauses_erased_skipped += ctx.erased_skipped
    ctx.erased_skipped = 0
    ctx.active = false
    return nothing
end

# `first_clause_search!` finds the first applicable clause and leaves information for finding the next clause in `chp`. The common cases
# for a clean static predicate are handled by `first_clause_static!` (below, pl-index.h); callers use `firstClause!`, which tries that
# path first.
# PORT: pl-index.c first_clause_search
# SYNC: 11.1.0 bb8a1f1b6 (`firstClause` before it)
# DIVERGES: takes the search's generation where upstream takes a frame (`generationFrame(fr)`), and
# the local data `ld` explicitly (its scratch context, see `_index_context!`; untyped only because
# `PL_local_data` is defined after this file, which defines the context it holds); there is no
# definition reference counting (acquire_def/release_def) — that serves clause GC.
"""
    first_clause_search!(ld, argv, generation, def, chp) -> Union{Nothing, ClauseRef}

The first clause of `def` that may match the call whose arguments `argv` views, by the general algorithm (pl-index.c).
"""
function first_clause_search!(
    ld, argv::A, generation::gen_t, def::Definition{T}, chp::ClauseChoice{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    (def.flags & P_DYNAMIC) != 0 && MEMORY_ACQUIRE()        # sync with retract_clause()
    ctx = _index_context!(
        ld.index_ctx::index_context{T},
        generation,
        def,
        chp,
        ld.reload_generation::gen_t,
        ld.transaction::ld_transaction{T}
    )
    try
        return first_clause_guarded!(
            ld.GD::PL_global_data{T}, argv, def.arity, def.impl_clauses, ctx
        )
    finally
        _index_context_done!(ld, ctx)
    end
end

# PORT: pl-index.c next_clause_search
# SYNC: 11.1.0 bb8a1f1b6 (`nextClause` before it)
# DIVERGES: as `first_clause_search!` — a generation instead of a frame, `ld` explicit, no definition
# reference counting. Allocation-free (AllocCheck gate): every step of an enumeration takes it.
"""
    next_clause_search!(ld, chp, argv, generation, def) -> Union{Nothing, ClauseRef}

The next candidate clause after the ones `chp` has produced, by the general algorithm (pl-index.c).
"""
function next_clause_search!(
    ld, chp::ClauseChoice{T}, argv::A, generation::gen_t, def::Definition{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    MEMORY_ACQUIRE()
    ctx = _index_context!(
        ld.index_ctx::index_context{T},
        generation,
        def,
        chp,
        ld.reload_generation::gen_t,
        ld.transaction::ld_transaction{T}
    )
    try
        if chp.key == 0                 # not indexed
            return next_clause_unindexed!(ctx)
        else
            return next_clause_primary_index!(ctx)
        end
    finally
        _index_context_done!(ld, ctx)
    end
end

# ── CLAUSE SELECTION (pl-index.h) ───────────────────────────────────────────────────────────────
# PORT: pl-index.h matching_clause
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES (representation only): the clause and the alternative are returned together, where upstream writes the second through `nextp`.
"""
The first clause at or after `start` whose key matches `key`, and a later alternative within `MAX_LOOKAHEAD` (or `nothing`); both
`nothing` if there is no match (pl-index.h).
"""
@inline function matching_clause(
    start::ClauseRef{T}, key::word, conf::clause_index_conf
)::Tuple{Union{Nothing, ClauseRef{T}}, Union{Nothing, ClauseRef{T}}} where {T}
    cref::Union{Nothing, ClauseRef{T}} = start
    while cref !== nothing
        if cref_matches(cref, key)
            maxsearch = MAX_LOOKAHEAD(conf)
            next = cref.next
            while next !== nothing
                if cref_matches(next, key) || (maxsearch -= 1) == 0
                    break
                end
                next = next.next
            end
            return (cref, next)
        end
        cref = cref.next
    end
    return (nothing, nothing)
end
matching_clause(::Nothing, ::word, ::clause_index_conf)::Tuple{Nothing, Nothing} =
    (nothing, nothing)     # an empty list

# PORT: pl-index.h static_clause_key
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES: the argument is read by `_deref_loc` as in `_argv_key`; the answer and the key are returned together. A small integer is a
# key here only where the term type keys integers by their word (`ld.int_word_keys`), and `$expr/n` is a wildcard, so it takes the arm of
# an unbound argument (see `_index_key_loc`): otherwise the general search decides.
"""
Compute the primary-index key for the common cases of a clean static predicate: whether there is one, and the key (pl-index.h). False when
`first_clause_search!` must be used. This covers the same cases as `first_clause_guarded!` for:

  - A predicate with few clauses that is called with an atom, small integer or compound as primary index argument.
  - A predicate that cannot be indexed.
  - A call with unbound primary index argument if the candidate indexes are fixed and there is no hash index.
"""
@inline function static_clause_key(
    ld, clist::ClauseList{T}, arity::Int, argv::Union{argv_frame, argv_cells},
    conf::clause_index_conf
)::Tuple{Bool, word} where {T}
    if clist.unindexed || arity == 0
        return (true, word(0))
    else
        k, w, p = _deref_loc(ld, _argv_loc(argv, Int(clist.primary_index)))
        pkey = word(0)
        if k == DU_WORD || (k == DU_VALUE && isTaggedIntW(w) && ld.int_word_keys)
            pkey = _index_key_loc(ld, k, w, p)          # the functor_t, or the word
        elseif k == DU_VALUE
            return (false, word(0))
        end
        if pkey == 0                                    # canBind(w)
            return (clist.fixed_indexes && clist.clause_indexes === nothing, word(0))
        end
        return (clist.number_of_clauses <= MIN_CLAUSES_FOR_INDEX(conf) % UInt32, pkey)
    end
end

# `first_clause_static!` and `next_clause_static!` handle the common cases for a clean static predicate without building an index
# context. They return whether they did and the clause (which may be `nothing`). They return false when `first_clause_search!` or
# `next_clause_search!` must be used.
# PORT: pl-index.h first_clause_static
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES: no definition reference counting (see `first_clause_search!`); `O_INDEX_STATIC` is 1.
"The first clause of the clean static predicate `def`, if this is a common case (pl-index.h)."
@inline function first_clause_static!(
    ld, argv::A, def::Definition{T}, chp::ClauseChoice{T}
)::Tuple{Bool, Union{Nothing, ClauseRef{T}}} where {T, A}
    clist = def.impl_clauses
    if is_clean_definition(def)
        conf = (ld.GD::PL_global_data{T}).clause_index
        found, pkey = static_clause_key(ld, clist, def.arity, argv, conf)
        if found
            next::Union{Nothing, ClauseRef{T}} = nothing
            if pkey != 0
                cref, next = matching_clause(clist.first_clause, pkey, conf)
            else
                cref = clist.first_clause
                if cref !== nothing
                    next = cref.next
                end
            end
            # Duplicate primary key: use the general algorithm.
            if !(
                cref !== nothing && pkey != 0 && next !== nothing && next.key == pkey &&
                cref.key == pkey
            )
                if cref !== nothing
                    chp.key = pkey
                    chp.cref = next
                end
                return (true, cref)
            end
        end
    end
    return (false, nothing)
end

# PORT: pl-index.h next_clause_static
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES: as `first_clause_static!`.
"The next clause of the predicate `def` if it is clean and static (pl-index.h)."
@inline function next_clause_static!(
    ld, chp::ClauseChoice{T}, def::Definition{T}
)::Tuple{Bool, Union{Nothing, ClauseRef{T}}} where {T}
    if is_clean_definition(def)
        MEMORY_ACQUIRE()
        if chp.key == 0                                 # not indexed
            cref = chp.cref
            if cref !== nothing
                chp.cref = cref.next
            end
            return (true, cref)
        else
            conf = (ld.GD::PL_global_data{T}).clause_index
            cref, next = matching_clause(chp.cref, chp.key, conf)
            chp.cref = next
            return (true, cref)
        end
    end
    return (false, nothing)
end

# PORT: pl-index.h first_clause_general
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES (representation only): upstream searches with a local `clause_choice` it copies to `chp` after, to keep the caller's in
# registers; here `chp` is a record on the heap, so it is cleared and searched with. The same holds for `nextClause!`.
"`first_clause_search!` with a cleared `chp` (pl-index.h)."
@inline function first_clause_general!(
    ld, argv::A, generation::gen_t, def::Definition{T}, chp::ClauseChoice{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    chp.cref = nothing                                  # struct clause_choice gchp = {0}
    chp.key = word(0)
    return first_clause_search!(ld, argv, generation, def, chp)
end

# PORT: pl-index.h firstClause
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES: the generation and `ld` as in `first_clause_search!`.
"""
    firstClause!(ld, argv, generation, def, chp) -> Union{Nothing, ClauseRef}

The first clause of `def` that may match the call whose arguments `argv` views (`argv_frame` or
`argv_cells`), visible in `generation`; `chp` records where `nextClause!` resumes (pl-index.h). It tries the static fast path and falls
back to `first_clause_search!`.
"""
function firstClause!(
    ld, argv::A, generation::gen_t, def::Definition{T}, chp::ClauseChoice{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    found, cref = first_clause_static!(ld, argv, def, chp)
    if found
        return cref
    end
    return first_clause_general!(ld, argv, generation, def, chp)
end

# PORT: pl-index.h firstClauseVM
# SYNC: 11.1.0 c2d5bf21c
# DIVERGES: the generation and `ld` as in `first_clause_search!`.
"""
    firstClauseVM!(ld, argv, generation, def, chp) -> Union{Nothing, ClauseRef}

`firstClause!` for S_STATIC, where the frame sits above `lTop` (pl-index.h). The common cases need no `lTop`; it is set only before
`first_clause_search!`.
"""
function firstClauseVM!(
    ld, argv::argv_frame, generation::gen_t, def::Definition{T}, chp::ClauseChoice{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    found, cref = first_clause_static!(ld, argv, def, chp)
    if found
        return cref
    end
    setLTop!(ld, argv.base + def.arity)                 # lTop = (LocalFrame)(argv + def->functor->arity)
    return first_clause_general!(ld, argv, generation, def, chp)
end

# PORT: pl-index.h nextClause
# SYNC: 11.1.0 bb8a1f1b6
# DIVERGES: the generation and `ld` as in `next_clause_search!`. Allocation-free (AllocCheck gate).
"""
    nextClause!(ld, chp, argv, generation, def) -> Union{Nothing, ClauseRef}

The next candidate clause after the ones `chp` has produced (pl-index.h). It tries the static fast path and falls back to
`next_clause_search!`.
"""
function nextClause!(
    ld, chp::ClauseChoice{T}, argv::A, generation::gen_t, def::Definition{T}
)::Union{Nothing, ClauseRef{T}} where {T, A}
    found, cref = next_clause_static!(ld, chp, def)
    if found
        return cref
    end
    return next_clause_search!(ld, chp, argv, generation, def)
end

# ── HASH SUPPORT ────────────────────────────────────────────────────────────────────────────────
# PORT: pl-index.c cmp_iarg
"Order of index arguments (pl-index.c)."
cmp_iarg(u1::iarg_t, u2::iarg_t)::Int =
    if u1 < u2
        -1
    elseif u1 > u2
        1
    else
        0
    end

# PORT: pl-index.c canonicalHap
# DIVERGES: returns the canonical tuple instead of sorting an array in place.
"Index arguments in canonical form: zeros after the first zero, the rest ascending (pl-index.c)."
function canonicalHap(hap::NTuple{MAX_MULTI_INDEX, iarg_t})::NTuple{MAX_MULTI_INDEX, iarg_t}
    i = 0
    while i < MAX_MULTI_INDEX
        if hap[i + 1] == 0
            for j in (i + 1):MAX_MULTI_INDEX
                hap = Base.setindex(hap, 0x00, j)
            end
            break
        end
        i += 1
    end
    for a in 2:i                        # qsort(hap, i, sizeof(*hap), cmp_iarg)
        b = a
        while b > 1 && cmp_iarg(hap[b - 1], hap[b]) > 0
            x = hap[b]
            hap = Base.setindex(hap, hap[b - 1], b)
            hap = Base.setindex(hap, x, b - 1)
            b -= 1
        end
    end
    return hap
end

# PORT: pl-index.c copytpos
# DIVERGES: returns the copy (zero after `END_INDEX_POS`, as the memset target upstream) instead of
# writing through a pointer.
"A copy of a position path up to and including `END_INDEX_POS` (pl-index.c)."
function copytpos(
    from::NTuple{MAXINDEXDEPTH + 1, iarg_t}
)::NTuple{MAXINDEXDEPTH + 1, iarg_t}
    to = (0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00)
    k = 1
    while true
        p = from[k]
        to = Base.setindex(to, p, k)
        p == END_INDEX_POS && break
        k += 1
    end
    return to
end

# PORT: pl-index.c realize_clause_index
# DIVERGES: `ATOMIC_INC(&GD->statistics.indexes.created)` is made by the two callers that hold the database (`gd`).
"Allocate the buckets of a not yet realised index; true if this call did it (pl-index.c)."
function realize_clause_index!(ci::ClauseIndex{T})::Bool where {T}
    if ci.entries === nothing
        ci.entries = [ClauseBucket{T}() for _ in 1:ci.buckets]
        return true
    end
    return false
end

# PORT: pl-index.c newClauseIndexTable
"A new, incomplete index as `hints` describe it, realised or not (pl-index.c)."
function newClauseIndexTable(
    hints::hash_hints, realised::Bool, ctx::index_context{T}
)::ClauseIndex{T} where {T}
    ci = ClauseIndex{T}(
        UInt32(2) << hints.ln_buckets, UInt32(0), UInt32(0), UInt32(0), UInt32(0),
        hints.list, true, false, false, false, hints.args, copytpos(ctx.position),
        hints.speedup, gen_t(0), GOOD_NEVER, nothing
    )
    if realised
        realize_clause_index!(ci)
    end
    return ci
end

# The release of memory (pl-index.c `freeClauseListRef` … `unallocClauseIndexTable`). Upstream reclaims what a
# retracted clause, a replaced index or a dropped predicate left behind by hand: the cells are LINGERED (`linger_always`,
# `lingerClauseRef`) until no thread can still stand on them, and freed then. Julia's garbage collector is that rule:
# a cell nothing reaches is reclaimed, a cell an enumeration stands on stays. What a clause refers to is another matter. The cells of an
# index inside a list hold their clause, as upstream's (`_is_deep_index`), so these functions give those back; the cells of the predicate's own
# indexes do not (`_index_clause_ref`, src/pl-proc.jl) and are left alone, as the `lingerClauseRef` comments say. A replaced index of clause
# lists and an unlinked clause list wait on the lingering list of the definition (`linger_always!`) and come here from `free_lingering!`.

# ORIGINAL (S13HOLD4): upstream counts the references of every index alike; here those of an index inside a list only (audit D-1707 item 1).
"Whether `ci` is an index inside a list of a list index: it has a deep position, and its cells hold their clauses."
_is_deep_index(ci::clause_index)::Bool = ci.position[1] != END_INDEX_POS

# PORT: pl-index.c freeClauseListRef
# DIVERGES: MEMORY — the `lingerClauseRef` of each clause reference and the `freeHeap` of `cl->args` and of the cell are the
# garbage collector's; a reference gives its clause back if it holds it (`deep`: the clause list is in an index inside a list). The sub-indexes are
# deleted (`deleteIndexes(NULL, cl, true)`) and the meta information dropped. The `assert(isFunctor(cref->d.key))` for
# `cl->args` is kept.
"Release the clause list cell `cref` of a list index: its sub-indexes, its clause references and its meta information (pl-index.c)."
function freeClauseListRef!(
    cref::ClauseRef{T}, gd=nothing, ld=nothing, deep::Bool=false
)::Nothing where {T}
    cl = cref.clauses::ClauseList{T}
    deleteIndexes!(nothing, cl, true, gd, ld)

    cr = cl.first_clause
    while cr !== nothing
        next = cr.next
        # DIVERGES (IR3, pl-index.c:1206): in a list of the predicate's own index the cell holds no clause
        deep && gd !== nothing && lingerClauseRef!(gd, cr, ld)
        cr = next
    end

    if (@atomic :acquire cl.args) !== nothing
        @assert isFunctor(cref.key)
        @atomic :release cl.args = nothing          # freeHeap(cl->args, ...)
    end
    # freeHeap(cref, SIZEOF_CREF_LIST)
    return nothing
end

# PORT: pl-index.c vfree_clause_list_ref
# DIVERGES: the `void *` of a `linger_always` callback is the cell, typed. A list lingers when it is empty (`gcClauseBucket!`): only its indexes
# have cells that hold a clause.
"The `linger_always` callback for `freeClauseListRef!` (pl-index.c)."
function vfree_clause_list_ref(
    cref::ClauseRef{T}, gd=nothing, ld=nothing
)::Nothing where {T}
    return freeClauseListRef!(cref, gd, ld)
end

# PORT: pl-index.c unallocClauseIndexTableEntries
# DIVERGES: MEMORY — the cells and the `freeHeap` of the buckets are the garbage collector's; the buckets are
# dropped (`entries = nothing`) after the list cells of a list index are released, as upstream frees the array last.
"Release every cell of the buckets of `ci`, then the buckets (pl-index.c)."
function unallocClauseIndexTableEntries!(
    ci::ClauseIndex{T}, gd=nothing, ld=nothing
)::Nothing where {T}
    entries = ci.entries
    if entries !== nothing
        deep = _is_deep_index(ci)
        for cb in entries
            cr = cb.head
            while cr !== nothing
                next = cr.next
                if ci.is_list
                    freeClauseListRef!(cr, gd, ld, deep)
                elseif deep                         # DIVERGES (IR4, pl-index.c:1243): the cell of the predicate's own index holds no clause
                    gd === nothing || lingerClauseRef!(gd, cr, ld)
                end
                cr = next
            end
        end
    end
    ci.entries = nothing                            # freeHeap(ci->entries, ...)
    return nothing
end

# PORT: pl-index.c unallocClauseIndexTable
# DIVERGES: MEMORY — the `freeHeap` of `ci` is the garbage collector's. `gd` (here and in the functions that pass it on) is `nothing`
# where the caller has no database: nothing is counted or given back then; `ld` is the running engine (`GET_LD` of `lingerClauseRef`).
"Release the index `ci`: its buckets and, for a list index, the cells in them (pl-index.c)."
function unallocClauseIndexTable!(
    ci::ClauseIndex{T}, gd=nothing, ld=nothing
)::Nothing where {T}
    if ci.entries !== nothing
        unallocClauseIndexTableEntries!(ci, gd, ld)
        gd === nothing || (@atomic gd.statistics_indexes_destroyed += 1)    # ATOMIC_INC(&GD->statistics.indexes.destroyed)
    end
    # freeHeap(ci, sizeof(struct clause_index))
    return nothing
end

# PORT: pl-index.c newClauseListRef
"A list cell for `key` in a list index, holding an empty clause list (pl-index.c)."
newClauseListRef(::Type{T}, key::word) where {T} =
    ClauseRef{T}(nothing, key, nothing, ClauseList{T}())

# PORT: pl-index.c addToClauseList
# DIVERGES: `deep` says whether the list is in an index inside a list, whose cells hold their clause (`_index_clause_ref`).
"Add `clause` with key `key` to the clause list of the list cell `cref` (pl-index.c)."
function addToClauseList!(
    gd, cref::ClauseRef{T}, clause::Clause{T}, key::word, where_::Union{Int, ClauseRef{T}},
    deep::Bool=false
)::Nothing where {T}
    def = clause.predicate
    cl = cref.clauses::ClauseList{T}
    cr = _index_clause_ref(clause, key, deep)       # DIVERGES (IR1, pl-index.c:1276): counted if `deep` only, see `_index_clause_ref`
    if cl.first_clause !== nothing
        if where_ === CL_END
            (cl.last_clause::ClauseRef{T}).next = cr
            cl.last_clause = cr
        elseif where_ === CL_START
            cr.next = cl.first_clause
            cl.first_clause = cr
        else
            head, tail = insertIntoSparseList!(cr, cl.first_clause, cl.last_clause, where_)
            cl.last_clause = tail
            STORE_RELEASE(cl, Val(:first_clause), head)
        end
        cl.number_of_clauses += 1
    else
        cl.first_clause = cl.last_clause = cr
        cl.number_of_clauses = 1
    end
    addClauseToListIndexes!(gd, def, cl, clause, where_)
    return nothing
end

# PORT: pl-index.c addClauseToListIndexes
"Add `clause` to every realised index of `cl`, dropping an index that cannot take it (pl-index.c)."
function addClauseToListIndexes!(
    gd, def::Definition{T}, cl::ClauseList{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::Nothing where {T}
    cip = cl.clause_indexes
    if cip !== nothing
        for i in eachindex(cip)
            ci = cip[i]
            if ISDEADCI(ci) || UNUSABLECI(ci) || ci.entries === nothing
                continue
            end
            while ci.incomplete
                wait_for_index!(gd, ci, cl, nothing)
            end
            if ci.invalid
                continue
            end
            if ci.size >= ci.resize_above || !addClauseToIndex!(gd, ci, clause, where_)
                deleteIndexP!(def, cl, cip, i, gd)
            end
        end
    end
    return nothing
end

# PORT: pl-index.c insertIntoSparseList
# SYNC: 11.1.0 128d85acd
# DIVERGES: takes the list's head and tail and returns them updated, where upstream writes through
# `ClauseRef *headp, *tailp`: the caller stores the tail, then the head with STORE_RELEASE (readers walk buckets unlocked).
"""
Insert `cref` into the sparse (filtered) clause list `head`…`tail` — at its end, its start, or
before the clause reference `where_` of the predicate's clause list (pl-index.c).
"""
function insertIntoSparseList!(
    cref::ClauseRef{T}, head::Union{Nothing, ClauseRef{T}},
    tail::Union{Nothing, ClauseRef{T}},
    where_::Union{Int, ClauseRef{T}}
)::Tuple{ClauseRef{T}, ClauseRef{T}} where {T}
    if head === nothing
        return (cref, cref)
    end
    # Upstream's invariant, made explicit: a list with a head has a tail. A bare `tail::ClauseRef{T}`
    # left JET, which splits the two unions independently, a head-without-tail case it could not rule
    # out — reported as an invalid `typeassert` once the precompile workload gave JET a concrete call
    # path here (2026-10-03).
    tail === nothing &&
        error("insertIntoSparseList!: a sparse clause list has a head but no tail")
    if where_ === CL_END
        STORE_RELEASE(tail, Val(:next), cref)
        return (head, cref)
    elseif where_ === CL_START
        cref.next = head
        return (cref, tail)
    else
        clause = cref.clause::Clause{T}
        pred_cref = clause.predicate.impl_clauses.first_clause
        ci_cref::Union{Nothing, ClauseRef{T}} = head
        ci_prev::Union{Nothing, ClauseRef{T}} = nothing
        while pred_cref !== nothing
            if pred_cref === where_ || ci_prev === tail
                if ci_cref === head
                    cref.next = head
                    return (cref, tail)
                elseif ci_prev === tail
                    STORE_RELEASE(tail, Val(:next), cref)
                    return (head, cref)
                else
                    cref.next = ci_cref
                    # Upstream's invariant, made explicit as above: `ci_cref !== head` means the walk has
                    # advanced at least once, so `ci_prev` is set; JET (given the concrete call path of the
                    # reload arm of assertProcedureSource, LB6a) infers it `Nothing` here and reports the
                    # `typeassert` it used to carry.
                    ci_prev === nothing &&
                        error(
                            "insertIntoSparseList!: the walk has no predecessor of the insertion point"
                        )
                    STORE_RELEASE(ci_prev, Val(:next), cref)
                    return (head, tail)
                end
            end
            if pred_cref.clause === (ci_cref::ClauseRef{T}).clause
                ci_prev = ci_cref
                ci_cref = (ci_cref::ClauseRef{T}).next
            end
            pred_cref = pred_cref.next
        end
        return (head, tail)
    end
end

# PORT: pl-index.c addClauseBucket
# DIVERGES: `deep` as in `addToClauseList!`.
"""
Add a clause to a bucket; returns how many indexable entries were added (pl-index.c). In a list
index a key denotes a clause list; a variable clause (key 0) goes into EVERY clause list of the
bucket, and a new clause list starts with the variable clauses already there.
"""
function addClauseBucket!(
    gd, ch::ClauseBucket{T}, cl::Clause{T}, key::word, arg1key::word,
    where_::Union{Int, ClauseRef{T}}, is_list::Bool, deep::Bool=false
)::Int where {T}
    local cr::ClauseRef{T}
    if is_list
        vars::Union{Nothing, ClauseList{T}} = nothing
        if key != 0
            cref = ch.head
            while cref !== nothing
                if cref.key == key
                    addToClauseList!(gd, cref, cl, arg1key, where_, deep)
                    return 0
                elseif cref.key == 0
                    vars = cref.clauses::ClauseList{T}
                end
                cref = cref.next
            end
        else
            cref = ch.head
            while cref !== nothing
                if cref.key == 0
                    vars = cref.clauses::ClauseList{T}
                end
                addToClauseList!(gd, cref, cl, arg1key, where_, deep)
                cref = cref.next
            end
            if vars !== nothing
                return 0
            end
        end
        cr = newClauseListRef(T, key)
        if vars !== nothing                                             # (**)
            crl = cr.clauses::ClauseList{T}
            vref = vars.first_clause
            while vref !== nothing
                vcl = vref.clause::Clause{T}
                addToClauseList!(gd, cr, vcl, arg1key, CL_END, deep)
                if (vcl.flags & CL_ERASED) != 0                         # or do not add?
                    crl.number_of_clauses -= 1
                    crl.erased_clauses += 1
                end
                vref = vref.next
            end
            if crl.erased_clauses != 0
                ch.dirty += 1
            end
        end
        addToClauseList!(gd, cr, cl, arg1key, where_, deep)
    else
        cr = _index_clause_ref(cl, key, deep)       # DIVERGES (IR2, pl-index.c:1441): counted if `deep` only, see `_index_clause_ref`
        if ch.head === nothing
            @atomic :monotonic ch.key = key
        elseif (@atomic :monotonic ch.key) != key
            @atomic :monotonic ch.key = word(0)     # collision
        end
    end
    if is_list
        where_ = CL_START               # doesn't matter where we insert
    end
    head, tail = insertIntoSparseList!(cr, ch.head, ch.tail, where_)
    ch.tail = tail
    STORE_RELEASE(ch, Val(:head), head)
    return key != 0 ? 1 : 0
end

# ── reconsidering indexes (pl-index.c) ──────────────────────────────────────────────────────────
# PORT: pl-index.c clearTriedIndexes
"Forget the per-argument assessments of `def` (pl-index.c)."
function clearTriedIndexes!(def::Definition{T})::Nothing where {T}
    arity = def.arity
    for i in 0:(arity - 1)                          # (no `args` at arity 0: upstream's are NULL)
        ainfo = ((@atomic :acquire def.impl_clauses.args)::Vector{arg_info})[i + 1]
        ainfo.assessed = false
    end
    clear_erased_assessments!(def)
    def.impl_clauses.jiti_tried = 0
    return nothing
end

# PORT: pl-index.c reconsiderIndexes
"""
Reset the JIT indexing decisions cached on `def` — called when the predicate's supervisor changes,
i.e. its clause shape changed (pl-index.c). The index tables themselves are kept.
"""
function reconsiderIndexes!(def::Definition{T})::Nothing where {T}
    if (def.flags & P_FOREIGN) != 0
        return nothing
    end
    clist = def.impl_clauses
    args = @atomic :acquire clist.args
    if args !== nothing
        arity = def.arity
        for i in 0:(arity - 1)
            args[i + 1].assessed = false
        end
    end
    clear_erased_assessments!(def)
    clist.jiti_tried = 0
    clist.pindex_verified = false
    clist.fixed_indexes = false
    clist.unindexed = false
    return nothing
end

# PORT: pl-index.c has_pow2_clauses
"True when the number of clauses of `def` is a power of two (pl-index.c)."
function has_pow2_clauses(def::definition)::Bool
    nc = def.impl_clauses.number_of_clauses
    return nc > 0 && (UInt32(1) << MSB(nc)) == nc
end

# PORT: pl-index.c reconsider_index
"For a dynamic predicate at a power-of-two clause count, forget the assessments (pl-index.c)."
function reconsider_index!(def::Definition{T})::Nothing where {T}
    if (def.flags & P_DYNAMIC) != 0
        if has_pow2_clauses(def)
            if (def.flags & P_SHRUNKPOW2) != 0
                clear(def, P_SHRUNKPOW2)
            else
                clearTriedIndexes!(def)
            end
        end
    end
    return nothing
end

# PORT: pl-index.c shrunkpow2
"A dynamic predicate at a power-of-two clause count while shrinking: mark it (pl-index.c)."
function shrunkpow2!(def::Definition{T})::Nothing where {T}
    if (def.flags & P_DYNAMIC) != 0
        if (def.flags & P_SHRUNKPOW2) == 0 && has_pow2_clauses(def)
            set(def, P_SHRUNKPOW2)
        end
    end
    return nothing
end

# ── removing clauses from indexes (pl-index.c) ──────────────────────────────────────────────────
# A retracted clause cannot leave an index at once: an enumeration of an older generation may
# still need it. Retract only counts it as DIRTY (`deleteActiveClauseFromIndexes!`); clause GC
# unlinks it once no generation in use can see it (`cleanClauseIndexes!`).
# `lingerClauseRef` (the release of an unlinked single-clause reference) is called for a cell of an index inside a list, which holds its clause; a
# cell of the predicate's own index does not (`_index_clause_ref`, src/pl-proc.jl). The memory is the garbage collector's;
# an unlinked reference keeps its `next`, as upstream's lingering one does, so an enumeration standing on it continues.
# PORTED (STRUCT-D): `lingerClauseListRef` (gcClauseBucket, pl-index.c:1379; `gd` threaded through `gcClauseBucket!`,
# `cleanClauseIndex!`, `cleanClauseIndexes!` and their one caller `cleanDefinition!`).
# PORTED (S13DIVPRIMS7): `replaceIndex` (`unalloc_ci`, :2169), `gd` threaded through `deleteIndexP!`, `deleteIndex!` and `deleteIndexes!`.
# Still without code: `setIndexes` (`unalloc_index_array`, :2134), which has no database; its release has no effect a program can see.
# The list's consumer is `free_lingering!` (src/pl-alloc.jl), called by `cleanDefinition!`.

# PORT: pl-index.c gcClauseList
# `tr_starts` (here and in the three functions below) is `ddi_is_garbage`'s, `nothing` where the caller has none; `ld` is the running engine and
# `deep` as in `addToClauseList!` (false from clause GC, which cleans the predicate's own indexes only, as upstream).
"Unlink the clauses of a list index's clause list that are garbage (pl-index.c)."
function gcClauseList!(
    clist::ClauseList{T}, ddi::dirty_def_info{T}, start::gen_t,
    tr_starts::Union{Nothing, Vector{gen_t}}=nothing, gd=nothing, ld=nothing,
    deep::Bool=false
)::Nothing where {T}
    cref = clist.first_clause
    prev::Union{Nothing, ClauseRef{T}} = nothing
    left = 0
    while cref !== nothing && clist.erased_clauses != 0
        cl = cref.clause::Clause{T}
        if (cl.flags & CL_ERASED) != 0
            if ddi_is_garbage(ddi, start, tr_starts, cl)
                c = cref
                clist.erased_clauses -= 1
                cref = cref.next
                if prev === nothing
                    clist.first_clause = c.next
                    if c.next === nothing
                        clist.last_clause = nothing
                    end
                else
                    prev.next = c.next
                    if c.next === nothing
                        clist.last_clause = prev
                    end
                end
                deep && gd !== nothing && lingerClauseRef!(gd, c, ld)   # DIVERGES (IR6, pl-index.c:1601): else the cell holds no clause
                continue
            else
                left += 1
            end
        end
        prev = cref
        cref = cref.next
    end
    clist.erased_clauses = left                     # see (*)
    return nothing
end

# PORT: pl-index.c lingerClauseListRef
# `gd` (here and in the three functions below) is `Union{Nothing, PL_global_data{T}}`, a type of src/pl-global.jl, which is included later.
# DIVERGES: the unallocation function is the number `LINGER_VFREE_CLAUSE_LIST_REF` (see `linger_list`); `gd` is nothing for the
# method of `cleanDefinition!` without a database (the tests'): nothing lingers there, as `freeSupervisor`'s method without one.
"Let the unlinked clause-list reference `cref` linger on `def` until no reader can hold it (pl-index.c)."
function lingerClauseListRef(
    gd, def::Definition{T}, cref::ClauseRef{T}
)::Nothing where {T}
    gd === nothing || linger_always!(gd, def, LINGER_VFREE_CLAUSE_LIST_REF, cref)
    return nothing
end

# PORT: pl-index.c gcClauseBucket
# DIVERGES: the database `gd` is an argument (STRUCT-D: `lingerClauseListRef` lingers the
# unlinked list reference on `def.lingering`, `linger_always!` reads `gd._generation`). The unlinked single-clause reference
# (`lingerClauseRef`) is put on `gd.clauses_lingering` if it holds its clause (`deep`, see `gcClauseList!`).
"""
Unlink the garbage clauses (or emptied clause lists) of a bucket; the number of indexable entries
removed (pl-index.c).
"""
function gcClauseBucket!(
    gd, def::Definition{T}, ch::ClauseBucket{T},
    dirty::UInt32, is_list::Bool,
    ddi::dirty_def_info{T}, start::gen_t,
    tr_starts::Union{Nothing, Vector{gen_t}}=nothing, ld=nothing, deep::Bool=false,
    agenda::Union{Nothing, Vector{ClauseList{T}}}=nothing
)::Int where {T}
    cref = ch.head
    prev::Union{Nothing, ClauseRef{T}} = nothing
    deleted = 0
    while cref !== nothing && dirty != 0
        delete = false
        if is_list
            cl = cref.clauses::ClauseList{T}
            if cl.erased_clauses != 0
                gcClauseList!(cl, ddi, start, tr_starts, gd, ld, deep)
                if cl.erased_clauses == 0
                    dirty -= 0x00000001
                end
                if cl.first_clause === nothing
                    delete = true                   # goto delete
                elseif cl.clause_indexes !== nothing && agenda !== nothing
                    push!(agenda, cl)               # SYNC: 11.1.3 cbac036f6: deep indexes
                end
            end
        else
            cl = cref.clause::Clause{T}
            if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, tr_starts, cl)
                dirty -= 0x00000001
                delete = true
            end
        end
        if delete
            c = cref
            if cref.key != 0
                deleted += 1                        # only reduce size by indexed
            end
            cref = cref.next
            if prev === nothing
                ch.head = c.next
                if c.next === nothing
                    ch.tail = nothing
                end
            else
                prev.next = c.next
                if c.next === nothing
                    ch.tail = prev
                end
            end
            if is_list
                lingerClauseListRef(gd, def, c)
            elseif deep                             # DIVERGES (IR7, pl-index.c:1667): the cell of the predicate's own index holds no clause
                gd === nothing || lingerClauseRef!(gd, c, ld)
            end
            continue
        end
        prev = cref
        cref = cref.next
    end
    ch.dirty = dirty
    return deleted
end

# PORT: pl-index.c cleanClauseIndex
"Drop an index the predicate has shrunk below, or clean its dirty buckets (pl-index.c)."
function cleanClauseIndex!(
    gd, def::Definition{T}, cl::ClauseList{T},
    ci::ClauseIndex{T},
    ddi::dirty_def_info{T}, start::gen_t,
    tr_starts::Union{Nothing, Vector{gen_t}}=nothing, ld=nothing,
    agenda::Union{Nothing, Vector{ClauseList{T}}}=nothing
)::Nothing where {T}
    if cl.number_of_clauses < ci.resize_below ||
        (
        ci.keeps_erased &&                          # dimensioned for erased clauses
        ci.buckets > 64 &&
        cl.number_of_clauses + cl.erased_clauses < ci.buckets ÷ 0x00000008
    )
        deleteIndex!(def, cl, ci, gd)
    else
        if ci.dirty != 0
            entries = ci.entries::Vector{ClauseBucket{T}}
            deep = _is_deep_index(ci)
            for ch in entries
                if ch.dirty != 0
                    ci.size -= gcClauseBucket!(
                        gd, def, ch, ch.dirty, ci.is_list, ddi, start, tr_starts, ld, deep,
                        agenda
                    )
                    if ch.dirty == 0 && (ci.dirty -= 0x00000001) == 0
                        break
                    end
                end
            end
        end
    end
    return nothing
end

# PORT: pl-index.c cleanClauseIndexes
"""
Clean every index of `cl` after clause GC removed clauses from it, and the indexes of the clause lists of its list
indexes (deep indexing), from an agenda (pl-index.c).
"""
function cleanClauseIndexes!(
    gd, def::Definition{T}, cl::ClauseList{T},
    ddi::dirty_def_info{T},
    start::gen_t,
    tr_starts::Union{Nothing, Vector{gen_t}}=nothing, ld=nothing
)::Nothing where {T}
    if cl === def.impl_clauses                          # old goals counted the removed clauses
        clear_erased_assessments!(def)
    end
    agenda = ClauseList{T}[]                        # SYNC: 11.1.3 cbac036f6
    while true
        cip = cl.clause_indexes
        if cip !== nothing
            for ci in cip
                if ISDEADCI(ci) || UNUSABLECI(ci)
                    continue
                end
                cleanClauseIndex!(gd, def, cl, ci, ddi, start, tr_starts, ld, agenda)
            end
        end
        isempty(agenda) && break
        cl = pop!(agenda)
    end
    return nothing
end

# PORT: pl-index.c deleteClauseList
# DIVERGES: MEMORY/THREAD: the list is unlinked in place as upstream (nothing is freed: the removed `ClauseRef` keeps its `next`,
# as `gcClauseList!`'s unlinked one does), and without a lock, as upstream (the caller, `delClauseFromIndex`, holds none; a second
# thread walking the list sees the cell as it was before or after, and the garbage collector keeps the cell alive while it is read).
# upstream's `assert(0)` for a clause that is not in the list is `@assert false`.
"Unlink the reference to `clause` from the clause list `cl` of a list index (pl-index.c); the clause must be in it."
function deleteClauseList!(cl::ClauseList{T}, clause::Clause{T})::Nothing where {T}
    cr = cl.first_clause
    prev::Union{Nothing, ClauseRef{T}} = nothing
    while cr !== nothing
        if cr.clause === clause
            if prev === nothing
                cl.first_clause = cr.next
                if cr.next === nothing
                    cl.last_clause = nothing
                end
            else
                prev.next = cr.next
                if cr.next === nothing
                    cl.last_clause = prev
                end
            end
            cl.number_of_clauses -= 0x00000001
            return nothing
        end
        prev = cr
        cr = cr.next
    end
    @assert false "deleteClauseList!: clause not in the list"
    return nothing
end

# PORT: pl-index.c deleteClauseBucket
# DIVERGES: MEMORY/THREAD: as `deleteClauseList!`: the unlinked cells are left to the garbage
# collector and keep their `next`; `gd`, `ld` and `deep` as in `gcClauseBucket!`: what holds a clause gives it back; no lock is held, as upstream. The `goto delete` of the keyed list branch is the same unlinking
# written there (the label is shared with the single-clause branch in the C). `assert(0)` is `@assert false`.
"""
Remove `clause` from a bucket of an index, for the clause's key `key`; the number of indexable entries
that went (pl-index.c). In a list index a key names a clause list, which is left when it empties; key 0
deletes the clause from every list (a list that empties goes).
"""
function deleteClauseBucket!(
    ch::ClauseBucket{T}, clause::Clause{T}, key::word, is_list::Bool, gd=nothing,
    ld=nothing, deep::Bool=false
)::Int where {T}
    prev::Union{Nothing, ClauseRef{T}} = nothing
    c = ch.head
    if is_list
        if key != 0
            while c !== nothing
                if c.key == key
                    cl = c.clauses::ClauseList{T}
                    deleteClauseList!(cl, clause)
                    if cl.first_clause === nothing
                        if prev === nothing                 # goto delete
                            ch.head = c.next
                            if c.next === nothing
                                ch.tail = nothing
                            end
                        else
                            prev.next = c.next
                            if c.next === nothing
                                ch.tail = prev
                            end
                        end
                        gd === nothing || freeClauseListRef!(c, gd, ld, deep)
                        return 1
                    end
                end
                prev = c
                c = c.next
            end
            return 0
        else
            deleted = 0
            while c !== nothing
                cl = c.clauses::ClauseList{T}
                deleteClauseList!(cl, clause)
                if cl.first_clause === nothing
                    d = c
                    c = c.next
                    if prev === nothing
                        ch.head = d.next
                        if d.next === nothing
                            ch.tail = nothing
                        end
                    else
                        prev.next = d.next
                        if d.next === nothing
                            ch.tail = prev
                        end
                    end
                    if d.key != 0
                        deleted += 1
                    end
                    gd === nothing || freeClauseListRef!(d, gd, ld, deep)
                    continue
                end
                prev = c
                c = c.next
            end
            return deleted
        end
    else
        while c !== nothing
            if c.clause === clause
                if prev === nothing                         # delete:
                    ch.head = c.next
                    if c.next === nothing
                        ch.tail = nothing
                    end
                else
                    prev.next = c.next
                    if c.next === nothing
                        ch.tail = prev
                    end
                end
                deep && gd !== nothing && lingerClauseRef!(gd, c, ld)   # DIVERGES (IR5, pl-index.c:1558): else the cell holds no clause
                return 1
            end
            prev = c
            c = c.next
        end
        @assert false "deleteClauseBucket!: clause not in the bucket"
        return 0
    end
end

# PORT: pl-index.c delClauseFromIndex
# DIVERGES: nothing calls it upstream (`unlinkClause` does not), and nothing here; written for the row. An index that is not
# realised (no entries yet) is skipped: upstream reads its NULL `entries` (never reached there), and filling it later reads the
# predicate's clause list, from which the clause is gone. A predicate without an index array has nothing to do (upstream's
# `*cip` would read a NULL array); `ci.size` is a `UInt32` taken down by the count of entries removed. A second thread and GC as in
# `deleteClauseBucket!`.
"Unlink clause `cl` of `def` from every index of the predicate, at once (pl-index.c)."
function delClauseFromIndex!(gd, def::Definition{T}, cl::Clause{T})::Nothing where {T}
    shrunkpow2!(def)
    cip = def.impl_clauses.clause_indexes
    if cip !== nothing
        for ci in cip
            if ISDEADCI(ci) || UNUSABLECI(ci) || ci.entries === nothing
                continue
            end
            entries = ci.entries::Vector{ClauseBucket{T}}
            key, _ = indexKeyFromClause(gd, ci, cl)
            if key == 0                                     # a non-indexable field
                for ch in entries
                    deleteClauseBucket!(ch, cl, key, ci.is_list, gd)
                end
            else
                hi = hashIndex(key, ci.buckets)
                ci.size -= UInt32(
                    deleteClauseBucket!(entries[hi + 1], cl, key, ci.is_list, gd)
                )
            end
        end
    end
    return nothing
end

# ORIGINAL: upstream's `addBuffer(agenda, cl, ClauseList)`; the vector is made by the first list with deep indexes,
# so that a retract without one allocates nothing.
"Put `cl` on the agenda of clause lists whose indexes are still to be updated."
function _agenda_push(
    agenda::Union{Nothing, Vector{ClauseList{T}}}, cl::ClauseList{T}
)::Vector{ClauseList{T}} where {T}
    agenda === nothing && return ClauseList{T}[cl]
    push!(agenda, cl)
    return agenda
end

# PORT: pl-index.c deleteActiveClauseFromBucket
"""
Count a retracted clause in the clause lists of a list-index bucket — every list for a clause
without a key, the list of its key otherwise (pl-index.c).
"""
function deleteActiveClauseFromBucket!(
    cb::ClauseBucket{T}, key::word, agenda::Union{Nothing, Vector{ClauseList{T}}}=nothing
)::Union{Nothing, Vector{ClauseList{T}}} where {T}
    if key == 0
        cref = cb.head
        while cref !== nothing
            cl = cref.clauses::ClauseList{T}
            if (cl.erased_clauses += 1) - 1 == 0       # cl->erased_clauses++ == 0
                cb.dirty += 0x00000001
            end
            MEMORY_RELEASE()                            # see no_visible_clause
            cl.number_of_clauses -= 0x00000001
            if cl.clause_indexes !== nothing        # SYNC: 11.1.3 cbac036f6: deep indexes
                agenda = _agenda_push(agenda, cl)
            end
            cref = cref.next
        end
    else
        cref = cb.head
        while cref !== nothing
            if cref.key == key
                cl = cref.clauses::ClauseList{T}
                if (cl.erased_clauses += 1) - 1 == 0
                    cb.dirty += 0x00000001
                end
                MEMORY_RELEASE()                        # see no_visible_clause
                cl.number_of_clauses -= 0x00000001
                if cl.clause_indexes !== nothing    # SYNC: 11.1.3 cbac036f6
                    agenda = _agenda_push(agenda, cl)
                end
                return agenda
            end
            cref = cref.next
        end
        @assert false "deleteActiveClauseFromBucket!: key not in bucket"
    end
    return agenda
end

# PORT: pl-index.c deleteActiveClauseFromIndex
"Mark the buckets that hold a retracted clause dirty, for clause GC (pl-index.c)."
function deleteActiveClauseFromIndex!(
    gd, ci::ClauseIndex{T}, cl::Clause{T},
    agenda::Union{Nothing, Vector{ClauseList{T}}}=nothing
)::Union{Nothing, Vector{ClauseList{T}}} where {T}
    key, _ = indexKeyFromClause(gd, ci, cl)
    entries = ci.entries::Vector{ClauseBucket{T}}
    if key == 0                                     # not indexed
        for cb in entries
            if cb.dirty == 0
                ci.dirty += 0x00000001
            end
            if ci.is_list
                agenda = deleteActiveClauseFromBucket!(cb, key, agenda)
            else
                cb.dirty += 0x00000001
            end
        end
        @assert ci.dirty == ci.buckets
    else
        hi = hashIndex(key, ci.buckets)
        cb = entries[hi + 1]
        if cb.dirty == 0
            ci.dirty += 0x00000001
        end
        if ci.is_list
            agenda = deleteActiveClauseFromBucket!(cb, key, agenda)
        else
            cb.dirty += 0x00000001
        end
        @assert cb.dirty > 0
    end
    return agenda
end

# ORIGINAL: upstream's own function of this name in pl-index.c after our target (11.1.3, cbac036f6), taken with the repair it belongs to.
# SYNC: 11.1.3 cbac036f6
"Update the indexes of the clause list `clist` for the retract of `cl`; returns the agenda (pl-index.c)."
function deleteActiveClauseFromListIndexes!(
    gd, def::Definition{T}, clist::ClauseList{T}, cl::Clause{T},
    agenda::Union{Nothing, Vector{ClauseList{T}}}
)::Union{Nothing, Vector{ClauseList{T}}} where {T}
    cip = clist.clause_indexes
    if cip !== nothing
        for i in eachindex(cip)
            ci = cip[i]
            if ISDEADCI(ci) || UNUSABLECI(ci) || ci.entries === nothing
                continue
            end
            while ci.incomplete
                wait_for_index!(gd, ci, clist, nothing)
            end
            if ci.invalid
                continue
            end
            if (def.flags & P_DYNAMIC) != 0
                if clist.number_of_clauses < ci.resize_below
                    deleteIndexP!(def, clist, cip, i, gd)
                else
                    agenda = deleteActiveClauseFromIndex!(gd, ci, cl, agenda)
                end
            else
                deleteIndexP!(def, clist, cip, i, gd)
            end
        end
    end
    return agenda
end

# PORT: pl-index.c deleteActiveClauseFromIndexes
"""
A clause of `def` was retracted: drop an index the predicate has shrunk below (any index of a
static predicate), or mark the clause dirty in it; also in the indexes of the clause lists of its
list indexes, from an agenda (pl-index.c).
"""
function deleteActiveClauseFromIndexes!(
    gd, def::Definition{T}, cl::Clause{T}
)::Nothing where {T}
    shrunkpow2!(def)
    clist = def.impl_clauses
    agenda::Union{Nothing, Vector{ClauseList{T}}} = nothing
    while true
        agenda = deleteActiveClauseFromListIndexes!(gd, def, clist, cl, agenda)
        (agenda === nothing || isempty(agenda)) && break
        clist = pop!(agenda)                        # SYNC: 11.1.3 cbac036f6
    end
    return nothing
end

# ── adding clauses to indexes (pl-index.c) ──────────────────────────────────────────────────────
# PORT: pl-index.c indexKeyFromClause
# DIVERGES: returns the key with the code position of the indexed argument, where upstream writes
# the position through `end` (left unset in the multi-argument case — it is never read there).
"The key of clause `cl` for index `ci`, and the position of the indexed argument (pl-index.c)."
function indexKeyFromClause(
    gd, ci::ClauseIndex{T}, cl::Clause{T}
)::Tuple{word, Code} where {T}
    h_void = 0
    PC, h_void = skipToTerm(gd, cl, ci.position, h_void)
    if ci.args[2] == 0
        arg = Int(ci.args[1]) - 1
        if arg > 0
            PC, h_void = skipArgs(gd, PC, arg, h_void)
        end
        return (argKey(gd, PC, 0), PC)
    else
        key = (word(0), word(0), word(0), word(0))
        pcarg = 1
        harg = 0
        while harg < MAX_MULTI_INDEX && ci.args[harg + 1] != 0
            if Int(ci.args[harg + 1]) > pcarg
                PC, h_void = skipArgs(gd, PC, Int(ci.args[harg + 1]) - pcarg, h_void)
            end
            pcarg = Int(ci.args[harg + 1])
            k = argKey(gd, PC, 0)
            if k == 0
                return (word(0), PC)
            end
            key = Base.setindex(key, k, harg + 1)
            harg += 1
        end
        return (join_multi_arg_keys(key, harg), PC)
    end
end

# PORT: pl-index.c addClauseToIndex
"""
Add clause `cl` to index `ci`: a non-indexable clause (key 0) goes into every bucket. False when a
list index cannot take the clause (pl-index.c).
"""
function addClauseToIndex!(
    gd, ci::ClauseIndex{T}, cl::Clause{T}, where_::Union{Int, ClauseRef{T}}
)::Bool where {T}
    ch = ci.entries
    deep = _is_deep_index(ci)
    arg1key = word(0)
    if ch === nothing
        return true
    end
    key, pc = indexKeyFromClause(gd, ci, cl)
    if ci.is_list                       # find first argument key for term
        if key == 0
            return false
        end
        c = decode(pc)
        if c == H_FUNCTOR || c == H_LIST || c == H_RFUNCTOR || c == H_RLIST
            pc = stepPC(gd, pc)
            arg1key = argKey(gd, pc, 0)
        end
    end
    if key == 0                         # a non-indexable field
        for n in 1:ci.buckets
            addClauseBucket!(gd, ch[n], cl, key, arg1key, where_, ci.is_list, deep)
        end
    else
        hi = hashIndex(key, ci.buckets)
        ci.size += addClauseBucket!(
            gd, ch[hi + 1], cl, key, arg1key, where_, ci.is_list, deep
        )
    end
    return true
end

# PORT: pl-index.c addClauseToIndexes
"Add a newly asserted clause to the predicate's indexes — called only by `assertDefinition!`."
function addClauseToIndexes!(
    gd, def::Definition{T}, clause::Clause{T}, where_::Union{Int, ClauseRef{T}}
)::Bool where {T}
    addClauseToListIndexes!(gd, def, def.impl_clauses, clause, where_)
    reconsider_index!(def)
    return true
end

# PORT: pl-index.c index_in_clist
# SYNC: 11.1.0 fa69b38e5
"Whether the index `ci` is still in the array of indexes of `clist` (pl-index.c)."
function index_in_clist(clist::ClauseList{T}, ci::ClauseIndex{T})::Bool where {T}
    cip = clist.clause_indexes
    if cip !== nothing
        for c in cip
            c === ci && return true
        end
    end
    return false
end

# PORT: pl-index.c wait_for_index
# SYNC: 11.1.0 fa69b38e5
# DIVERGES (representation only): `realize_clause_index!` has no compare-and-swap on `ci->entries`: this is the one place where two threads
# can realise the same index (the index of `newClauseIndexTable` is not yet published), and it holds the predicate lock, upstream too.
# `pthread_cond_wait` is `wait` on `index_cond`.
"""
Realise and fill index `ci` if no one has yet; then wait until the thread that fills it calls `completed_index!` (pl-index.c). As
upstream it may return with `ci.incomplete` still set, so the callers loop; they test `ci.invalid` after the loop.
"""
function wait_for_index!(
    gd, ci::ClauseIndex{T}, clist::ClauseList{T}, ctx::Union{Nothing, index_context{T}}
)::Nothing where {T}
    if ci.entries === nothing && !ci.invalid && ctx !== nothing
        def = ctx.predicate
        mine = false
        PL_LOCK(gd, L_PREDICATE)                        # LOCKDEF(def): as hashDefinition!
        try
            if ci.entries === nothing && !ci.invalid
                if !index_in_clist(clist, ci)
                    ci.invalid = true                   # deleted: nobody will fill it
                    completed_index!(gd, ci)
                elseif realize_clause_index!(ci)
                    @atomic gd.statistics_indexes_created += 1  # ATOMIC_INC(&GD->statistics.indexes.created)
                    start_index_fill!(def)
                    mine = true
                end
            end
        finally
            PL_UNLOCK(gd, L_PREDICATE)
        end
        if mine
            _fill_or_retire!(gd, ci, clist, ctx)
            return nothing
        end
    end
    ts = gd.thread
    lock(ts.index_mutex)
    try
        if ci.incomplete
            wait(ts.index_cond)
        end
    finally
        unlock(ts.index_mutex)
    end
    return nothing
end

# `hashDefinition!` fills a new index from the clause list without holding the predicate lock. If a clause is added or erased while
# the list is being scanned, the thread doing so cannot know whether the scan has seen its change:
#
#   - A clause that is linked while the scan runs and that is seen by the scan is added to the index by the scan and again by the
#     thread that asserts it.
#   - A clause that is marked erased while the scan runs and that is skipped by the scan is not in the index when the erasing thread
#     updates the index for it.
#
# Therefore `def.filling` counts the indexes of `def` that are being filled and threads that add or erase a clause call
# `waitIndexFills` before they change the clause list or the erased flag. These are `assertDefinition_`, `retract_clause`,
# `removeClausesPredicate` and `reconsultFinalizePredicate`. They hold the predicate lock, which is also needed to start filling a
# new index, so `def.filling` remains zero until they are done. A thread that reads zero must also see what the filling thread wrote
# into the index: the decrement in `done_index_fill!` is a full barrier and `waitIndexFills` reads `def.filling` with acquire
# semantics.

# PORT: pl-index.c start_index_fill
# SYNC: 11.1.0 fa69b38e5
"Count one more index of `def` that is being filled; `def` is locked (pl-index.c)."
function start_index_fill!(def::definition)::Nothing
    @atomic def.filling += UInt32(1)                    # ATOMIC_INC(&def->filling)
    return nothing
end

# PORT: pl-index.c done_index_fill
# SYNC: 11.1.0 fa69b38e5
"An index of `def` is no longer being filled: wake the threads that wait for it (pl-index.c)."
function done_index_fill!(gd, def::definition)::Nothing
    ts = gd.thread
    lock(ts.index_mutex)
    try
        @atomic def.filling -= UInt32(1)                # ATOMIC_DEC(&def->filling)
        notify(ts.index_cond)                           # pthread_cond_broadcast()
    finally
        unlock(ts.index_mutex)
    end
    return nothing
end

# PORT: pl-index.c waitForIndexFills
# SYNC: 11.1.0 fa69b38e5
"Wait until no index of `def` is being filled: the slow part of `waitIndexFills` (pl-index.c)."
function waitForIndexFills(gd, def::definition)::Nothing
    ts = gd.thread
    lock(ts.index_mutex)
    try
        while (@atomic def.filling) != 0
            wait(ts.index_cond)
        end
    finally
        unlock(ts.index_mutex)
    end
    return nothing
end

# PORT: pl-index.h waitIndexFills
# SYNC: 11.1.0 fa69b38e5
# DIVERGES: the database is an argument (`gd`), as for every function that reads upstream's `GD`.
"""
Wait until no index of `def` is being filled (pl-index.h). Called with `def` locked before changing its clause list or marking a clause
erased; see the comment above `start_index_fill!`.
"""
@inline function waitIndexFills(gd, def::definition)::Nothing
    filling = @atomic :acquire def.filling
    if filling != 0
        waitForIndexFills(gd, def)
    end
    return nothing
end

# PORT: pl-index.c completed_index
"Mark index `ci` complete and wake every thread that waits for an index (pl-index.c)."
function completed_index!(gd, ci::clause_index)::Nothing
    ts = gd.thread
    lock(ts.index_mutex)
    try
        MEMORY_RELEASE()                                # publish the index and `invalid`
        ci.incomplete = false
        notify(ts.index_cond)                           # pthread_cond_broadcast()
    finally
        unlock(ts.index_mutex)
    end
    return nothing
end

# PORT: pl-index.c erased_fill
# SYNC: 11.1.0 bc07dc370
"What `fill_erased_clause!` met (pl-index.c `erased_fill`)."
mutable struct erased_fill
    skipped::Bool                                       # skipped an erased clause
    skipped_tr::Bool                                    # idem, erased in a transaction
    kept::UInt32                                        # # indexable clauses added
end

# PORT: pl-index.c fill_erased_clause
# SYNC: 11.1.0 bc07dc370
"""
Called by `fill_clause_index!` for a clause that is erased (pl-index.c).

(*) The goal we fill the index for may see erased clauses. We add the clause and leave the index as if the clause was erased after the
index was created: the clause is in its bucket and the bucket is dirty. A clause without a key is in all buckets. This is only done for a
plain index on a dynamic predicate, where clause GC cleans the index and all threads that erase a clause wait for us, see
`waitIndexFills`. If clause GC removes most of these clauses, `cleanClauseIndex!` deletes the index.

(**) Otherwise the clause is skipped. It was erased no later than `def.last_erased`: this is set when a clause is marked erased and no
clause is marked while we fill. See `index_covers`. Goals that do not see erased clauses use the index as they use any other index, see
`ci.good_from`.

(***) Not upstream. The list we fill an index inside a list from may be one of a replaced index. Its references do not hold their clauses, see
`_index_clause_ref`: a clause that was released since is seen by no generation, and must not be held again.
"""
@noinline function fill_erased_clause!(
    gd, ci::ClauseIndex{T}, cl::Clause{T}, keep::Bool, ef::erased_fill
)::Nothing where {T}
    if keep                                             # (*)
        entries = ci.entries::Vector{ClauseBucket{T}}
        deep = _is_deep_index(ci)
        deep && !_acquire_held_clause(cl) && return nothing     # (***)
        key, _ = indexKeyFromClause(gd, ci, cl)
        if key != 0
            cb = entries[hashIndex(key, ci.buckets) + 1]
            added = addClauseBucket!(gd, cb, cl, key, word(0), CL_END, false, deep) % UInt32
            ci.size += added
            ef.kept += added
            if (cb.dirty += 0x00000001) == 0x00000001   # cb->dirty++ == 0
                ci.dirty += 0x00000001
            end
        else
            for cb in entries
                addClauseBucket!(gd, cb, cl, key, word(0), CL_END, false, deep)
                if (cb.dirty += 0x00000001) == 0x00000001
                    ci.dirty += 0x00000001
                end
            end
        end
        deep && release_clause!(gd, cl)                 # the cells hold it now
    elseif cl.generation_erased >= GEN_TRANSACTION_BASE
        ef.skipped_tr = true                            # (**)
    else
        ef.skipped = true
    end
    return nothing
end

# PORT: pl-index.c fill_clause_index
# SYNC: 11.1.0 fa69b38e5, bc07dc370
"""
Add the clauses of `clist` to the new index `ci`: every live one, and the erased ones if the goal of `ctx` may see them (pl-index.c).
`nothing` if a clause cannot be added: `ci` is then invalid, and the caller retires, then completes it.
"""
function fill_clause_index!(
    gd, ci::ClauseIndex{T}, clist::ClauseList{T}, ctx::index_context{T}
)::Union{Nothing, ClauseIndex{T}} where {T}
    erased = erased_fill(false, false, UInt32(0))
    keep_erased = !ci.is_list && index_keeps_erased(ctx)
    cref = clist.first_clause
    while cref !== nothing
        cl = cref.clause::Clause{T}
        if (cl.flags & CL_ERASED) == 0
            if !addClauseToIndex!(gd, ci, cl, CL_END)
                ci.invalid = true                       # caller retires, then completes
                return nothing
            end
        else
            fill_erased_clause!(gd, ci, cl, keep_erased, erased)
        end
        cref = cref.next
    end
    ci.keeps_erased = keep_erased
    ci.skipped_erased = erased.skipped ? ctx.predicate.last_erased : gen_t(0)
    ci.skipped_tr = erased.skipped_tr
    ci.resize_above = ci.size * 2
    ci.resize_below = (ci.size - erased.kept) ÷ 4
    completed_index!(gd, ci)
    if !consider_better_index(ci.speedup, indexed_clauses(ci, clist) % UInt32, ctx.conf)
        if ci.skipped_erased != 0
            set_index_good_from!(ci, ci.skipped_erased % Int64)
        elseif erased.skipped_tr
            set_index_good_from!(ci, Int64(1))          # not for goals in a transaction
        else
            set_index_good_from!(ci, GOOD_ALWAYS)
        end
    end
    return ci
end

# PORT: pl-index.c retireIndex
# SYNC: 11.1.0 fa69b38e5
"""
Remove the index `ci` from the clause list `clist` of `def`; nothing if it was already removed (pl-index.c).

`fill_clause_index!` fails if a clause cannot be added to the index. The index is then `invalid` and must be removed from the predicate.
As for any change to the array of indexes, this requires the predicate lock. The thread that filled the index can only take this lock
after it called `done_index_fill!`, as a thread that holds the lock may be waiting for us in `waitIndexFills`. The index is marked
complete only after it is removed. A goal that finds it incomplete waits and looks again. A goal that finds it complete and invalid looked
at the old array of indexes and looks again. Threads that update the indexes hold the predicate lock and skip an invalid index without
waiting for it, as completing it needs their lock.
"""
function retireIndex!(
    gd, def::Definition{T}, clist::ClauseList{T}, ci::ClauseIndex{T}
)::Nothing where {T}
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)
    try
        cip = clist.clause_indexes
        if cip !== nothing
            for i in eachindex(cip)
                if cip[i] === ci
                    deleteIndexP!(def, clist, cip, i, gd)
                    break
                end
            end
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    return nothing
end

# ORIGINAL: the steps `wait_for_index` and `hashDefinition` both take around `fill_clause_index` (pl-index.c): done_index_fill, and after a
# failure retireIndex and completed_index, in this order. C code cannot leave the fill by an exception; Julia code can (memory, an
# interrupt). The index is then given up as one that cannot take a clause, else the threads waiting for it wait for ever.
"Fill `ci`, whose fill is counted (`start_index_fill!`), and count it off; whether it was filled: an index that was not is retired."
function _fill_or_retire!(
    gd, ci::ClauseIndex{T}, clist::ClauseList{T}, ctx::index_context{T}
)::Bool where {T}
    def = ctx.predicate
    filled = false
    try
        filled = fill_clause_index!(gd, ci, clist, ctx) !== nothing
    finally
        filled || (ci.invalid = true)
        done_index_fill!(gd, def)
        if !filled
            retireIndex!(gd, def, clist, ci)
            completed_index!(gd, ci)
        end
    end
    return filled
end

# PORT: pl-index.c hashDefinition
# SYNC: 11.1.0 fa69b38e5
"The index `hints` describe: an existing one with the same arguments, or a new filled one."
function hashDefinition!(
    gd, clist::ClauseList{T}, hints::hash_hints, ctx::index_context{T}
)::Union{Nothing, ClauseIndex{T}} where {T}
    hints.args = canonicalHap(hints.args)
    ci::Union{Nothing, ClauseIndex{T}} = nothing        # (`try` has a scope of its own)
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(ctx->predicate) (pl-index.c:1989-2006)
    try
        cip = clist.clause_indexes
        if cip !== nothing
            for cio in cip
                if ISDEADCI(cio)
                    continue
                end
                if cio.args == hints.args
                    return cio              # already created
                end
            end
        end
        ci = newClauseIndexTable(hints, true, ctx)
        @atomic gd.statistics_indexes_created += 1  # ATOMIC_INC(&GD->statistics.indexes.created)
        insertIndex!(ctx.predicate, clist, ci)
        start_index_fill!(ctx.predicate)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    # A pause here used to create a window where other threads could mark clauses as erased (CL_ERASED), such that they were not added to
    # the just-created index while `retract_clause` updated this index for them. This window is closed by `waitIndexFills`, which is
    # called by all functions that erase a clause.
    if !_fill_or_retire!(gd, ci::ClauseIndex{T}, clist, ctx)
        return nothing
    end
    return ci
end

# PORT: pl-index.c copyIndex
# DIVERGES: `org` is never NULL at upstream's two call sites, and is typed so here.
"A copy of an index array without its dead slots, with `add` inserted by speedup (pl-index.c)."
function copyIndex(org::Vector{S}, add)::Union{Nothing, Vector{S}} where {S}
    size = add !== nothing ? 1 : 0
    for ci in org
        if !ISDEADCI(ci)
            size += 1
        end
    end
    if size != 0
        ncip = S[]
        for ci in org
            if !ISDEADCI(ci)
                if add !== nothing && add.speedup >= ci.speedup
                    push!(ncip, add)
                    add = nothing
                end
                push!(ncip, ci)
            end
        end
        if add !== nothing
            push!(ncip, add)
        end
        @assert length(ncip) == size
        return ncip
    end
    return nothing
end

# PORT: pl-index.c cmp_indexes
"Order of an index array: live before dead, then by decreasing speedup (pl-index.c)."
function cmp_indexes(ci1, ci2)::Int
    if ISDEADCI(ci1)
        if ISDEADCI(ci2)
            return 0
        end
        return 1
    elseif ISDEADCI(ci2)
        return -1
    end
    return if ci1.speedup < ci2.speedup
        1
    elseif ci1.speedup > ci2.speedup
        -1
    else
        0
    end
end

# PORT: pl-index.c sortIndexes
"Sort an index array by `cmp_indexes` (pl-index.c)."
function sortIndexes!(cip)::Nothing
    if cip !== nothing
        sort!(cip; lt=(a, b) -> cmp_indexes(a, b) < 0)
    end
    return nothing
end

# PORT: pl-index.c isSortedIndexes
"True when the live indexes of the array are in decreasing speedup (pl-index.c)."
function isSortedIndexes(cip)::Bool
    if cip !== nothing
        speedup = Float32(typemax(Int64))                              # (float)PLMAXINT
        for ci in cip
            if ISDEADCI(ci)
                continue
            end
            if speedup < ci.speedup
                return false
            end
            speedup = ci.speedup
        end
    end
    return true
end

# PORT: pl-index.c unalloc_index_array
# DIVERGES: MEMORY — upstream's `freeHeap(p, 0)` of a replaced index array, the `linger_always` callback of `setIndexes`; the array is
# the garbage collector's, so there is nothing to free. Candidate for a declared equivalent.
"The `linger_always` callback of `setIndexes!`: free a replaced index array (pl-index.c); the garbage collector's here."
function unalloc_index_array(p::Vector{S})::Nothing where {S}
    return nothing
end

# PORT: pl-index.c setIndexes
# DIVERGES: the old array is left to the garbage collector (upstream lingers it).
"Install `cip` as the index array of `cl` (pl-index.c)."
function setIndexes!(
    def::Definition{T}, cl::ClauseList{T},
    cip::Union{Nothing, Vector{Union{Nothing, ClauseIndex{T}}}}
)::Nothing where {T}
    Threads.atomic_fence()                              # MEMORY_BARRIER()
    cl.clause_indexes = cip
    return nothing
end

# PORT: pl-index.c unalloc_ci
# DIVERGES: the `DEBUG(MSG_JIT, Sdprintf("unallocClauseIndexTable(%p)\n", p))` message is not written (this file writes no `DEBUG`
# messages); the callback is the typed index, as `vfree_clause_list_ref`'s.
"The `linger_always` callback of `replaceIndex!`: release a replaced index (pl-index.c)."
function unalloc_ci(ci::ClauseIndex{T}, gd=nothing, ld=nothing)::Nothing where {T}
    return unallocClauseIndexTable!(ci, gd, ld)
end

# PORT: pl-index.c replaceIndex
# DIVERGES: the slot is `cip[i]` where upstream passes a pointer to it; without a database (`gd` is `nothing`) the old index does
# not linger, it is the garbage collector's.
"Put `ci` (or `DEAD_INDEX`) in slot `i` of `cip`, forgetting the old index's assessments."
function replaceIndex!(
    def::Definition{T}, cl::ClauseList{T}, cip::Vector{Union{Nothing, ClauseIndex{T}}},
    i::Int,
    ci::Union{Nothing, ClauseIndex{T}}, gd=nothing
)::Nothing where {T}
    old = cip[i]
    cip[i] = ci
    if !ISDEADCI(old)
        # delete corresponding assessments
        for k in 1:MAX_MULTI_INDEX
            a = old.args[k]
            if a != 0
                ai = ((@atomic :acquire cl.args)::Vector{arg_info})[a]
                ai.assessed = false
                if cl === def.impl_clauses
                    ea = @atomic def.erased_args
                    if ea !== nothing
                        ea[a].assessed = false
                    end
                end
            end
        end
        gd === nothing || linger_always!(gd, def, LINGER_UNALLOC_CI, old)
    end
    if !isSortedIndexes(cl.clause_indexes)
        ncip = copyIndex(cl.clause_indexes::Vector{Union{Nothing, ClauseIndex{T}}}, nothing)
        sortIndexes!(ncip)
        setIndexes!(def, cl, ncip)
    end
    return nothing
end

# PORT: pl-index.c deleteIndexP
"Mark slot `i` of `cip` dead (pl-index.c)."
deleteIndexP!(
    def::Definition{T}, cl::ClauseList{T}, cip::Vector{Union{Nothing, ClauseIndex{T}}},
    i::Int, gd=nothing
) where {T} = replaceIndex!(def, cl, cip, i, DEAD_INDEX, gd)

# PORT: pl-index.c deleteIndex
"Mark index `ci` of `clist` dead (pl-index.c)."
function deleteIndex!(
    def::Definition{T}, clist::ClauseList{T}, ci::ClauseIndex{T}, gd=nothing
)::Nothing where {T}
    cip = clist.clause_indexes
    if cip !== nothing
        for i in eachindex(cip)
            if cip[i] === ci
                deleteIndexP!(def, clist, cip, i, gd)
                return nothing
            end
        end
    end
    @assert false "deleteIndex!: index not in the clause list"
    return nothing
end

# PORT: pl-index.c deleteIndexes
# DIVERGES: `unalloc_index_array` (the release of the array) is Julia's garbage collector's: with `isnew` the array is dropped. `gd` and `ld` as in
# `unallocClauseIndexTable!`.
"Drop the indexes of `clist` (`isnew`: all at once; else each marked dead, as in a predicate that may be running) (pl-index.c)."
function deleteIndexes!(
    def::Definition{T}, clist::ClauseList{T}, isnew::Bool, gd=nothing, ld=nothing
)::Nothing where {T}
    cip = clist.clause_indexes
    if cip !== nothing
        if isnew
            deleteIndexes!(nothing, clist, true, gd, ld)
        else
            for i in eachindex(cip)
                ISDEADCI(cip[i]) && continue
                deleteIndexP!(def, clist, cip, i, gd)
            end
        end
    end
    return nothing
end

# The second method of `deleteIndexes!` above (pl-index.c deleteIndexes; one marker, above the first method).
# DIVERGES: the `def == NULL` call of `freeClauseListRef` (`deleteIndexes(NULL, cl, true)`): `def` is `nothing`, and it is read
# only by the not-`isnew` walk (`deleteIndexP!`), which a NULL `def` cannot take upstream either (it dereferences `def`), so
# `isnew` must be true.
"Drop all the indexes of `clist` at once; the list of a cell nothing reaches (`def` is `nothing`) (pl-index.c)."
function deleteIndexes!(
    ::Nothing, clist::ClauseList{T}, isnew::Bool, gd=nothing, ld=nothing
)::Nothing where {T}
    @assert isnew "deleteIndexes!: a NULL definition is only for `isnew`"
    cip0 = clist.clause_indexes
    if cip0 !== nothing
        for ci in cip0
            ISDEADCI(ci) && continue
            unallocClauseIndexTable!(ci, gd, ld)
        end
        clist.clause_indexes = nothing              # unalloc_index_array(cip0)
    end
    return nothing
end

# PORT: pl-index.c deleteIndexesDefinition
# DIVERGES: MEMORY — the `freeHeap` of the index array is the garbage collector's; each live index is released
# (`unallocClauseIndexTable!`). The `assert(GD->halt.cleaning != CLN_NORMAL || ison(def, P_LOCALISED) || !def->module ||
# def->module->class == ATOM_temporary)` is not written: it is debug-only upstream. The list loses its array before the first index is
# released, so that who looks at the predicate meanwhile (clause GC, a property) finds no index rather than one without buckets.
"Release all indexes of `def` when it is safe to reclaim them: halt cleanup, a thread-local definition, a temporary module (pl-index.c)."
function deleteIndexesDefinition!(
    def::Definition{T}, gd=nothing, ld=nothing
)::Nothing where {T}
    clist = def.impl_clauses
    cip0 = clist.clause_indexes
    if cip0 !== nothing
        clist.clause_indexes = nothing
        for ci in cip0
            if ISDEADCI(ci)
                continue
            end
            unallocClauseIndexTable!(ci, gd, ld)
        end
        # freeHeap(cip0, 0)
    end
    return nothing
end

# PORT: pl-index.c next_clause_index
"The first live index in `cip` from slot `i` (pl-index.c)."
function next_clause_index(cip::Vector{S}, i::Int) where {S}
    while i <= length(cip)
        ci = cip[i]
        if !ISDEADCI(ci)
            return ci
        end
        i += 1
    end
    return nothing
end

# PORT: pl-index.c insertIndex
"Insert `add` into the index array of `clist`, reusing a dead slot where the order allows."
function insertIndex!(
    def::Definition{T}, clist::ClauseList{T}, add::ClauseIndex{T}
)::Nothing where {T}
    ocip = clist.clause_indexes
    if ocip !== nothing
        prev::Union{Nothing, ClauseIndex{T}} = nothing
        for i in eachindex(ocip)
            ci = ocip[i]
            if ISDEADCI(ci)
                next = next_clause_index(ocip, i + 1)
                if (prev === nothing || prev.speedup >= add.speedup) &&
                    (next === nothing || next.speedup <= add.speedup)
                    ocip[i] = add
                    return nothing
                end
            else
                prev = ci
            end
        end
        ncip = copyIndex(ocip, add)
        setIndexes!(def, clist, ncip)
    else
        clist.clause_indexes = Union{Nothing, ClauseIndex{T}}[add]
    end
    return nothing
end

# ── CHECKING (pl-index.c, `#if defined(O_MAINTENANCE) || defined(O_DEBUG)`) ────────────────────
# Upstream compiles these only into a debug or maintenance build; here they are always present (their callers are
# `checkDefinition`, `pl_check_definition` and `listGenerations!` of src/pl-proc.jl). Each takes the local data `ld`
# (upstream's `GET_LD`, which `visibleClause`, `clauseNo` and the messages need) first. `Sdprintf` is collected on
# `ld.messages` (`_qlf_Sdprintf!`, src/pl-qlf.jl), one message per call, as `test_autoload_loop` does; `predicateName` is
# `_autoload_predicate_name`; `keyName` and `generationName` are the pl-util.c functions (src/pl-proc.jl). `acquire_def`
# and `release_def` (src/pl-proc.jl) stand around no walk here: it reads the clauses' flags, keys and numbers, which Julia keeps. Upstream's `assert` is `@assert`.

# PORT: pl-index.c checkClauseIndexSizes
"False, with a message, for every live index of `def` whose `size` is not `nindexable` (pl-index.c, a debug check)."
function checkClauseIndexSizes(ld, def::Definition{T}, nindexable::Integer)::Bool where {T}
    rc = true
    cip = def.impl_clauses.clause_indexes
    if cip !== nothing
        for ci in cip
            if ISDEADCI(ci) || UNUSABLECI(ci) || ci.incomplete
                continue
            end
            if ci.size != nindexable
                _qlf_Sdprintf!(
                    ld,
                    string(
                        _autoload_predicate_name(ld.GD, def),
                        " has inconsistent clause index->size"
                    )
                )
                rc = false
            end
        end
    end
    return rc
end

# PORT: pl-index.c checkClauseIndexes
# DIVERGES: an index whose buckets are not realised (`entries === nothing`) is skipped with the `incomplete` ones: upstream
# skips only the incomplete, and a not realised index is always incomplete there too, but here `entries` is `nothing`, not a
# NULL the loop's `ci->buckets` count would walk.
"Assert that the `size`, `dirty` and erased counts of every complete index of `def` agree with its buckets (pl-index.c, a debug check)."
function checkClauseIndexes(ld, def::Definition{T})::Nothing where {T}
    cip = def.impl_clauses.clause_indexes
    if cip !== nothing
        for ci in cip
            ci_dirty = 0                            # # dirty buckets
            ci_size = 0                             # # indexable values in table
            if ISDEADCI(ci) || UNUSABLECI(ci)
                continue
            end
            if ci.incomplete                        # building async; stats may be wrong
                continue
            end
            entries = ci.entries
            if entries === nothing
                continue
            end
            for cb in entries
                dirty = 0
                cref = cb.head
                while cref !== nothing
                    if cref.key != 0
                        ci_size += 1
                    end
                    if ci.is_list
                        cl = cref.clauses::ClauseList{T}
                        erased = 0
                        count = 0
                        cr = cl.first_clause
                        while cr !== nothing
                            if ((cr.clause::Clause{T}).flags & CL_ERASED) != 0
                                erased += 1
                            else
                                count += 1
                            end
                            cr = cr.next
                        end
                        @assert erased == cl.erased_clauses
                        @assert count == cl.number_of_clauses
                        if erased != 0
                            dirty += 1
                        end
                    else
                        clause = cref.clause::Clause{T}
                        if (clause.flags & CL_ERASED) != 0
                            dirty += 1
                        end
                    end
                    cref = cref.next
                end
                @assert cb.dirty == dirty
                if cb.dirty != 0
                    ci_dirty += 1
                end
            end
            @assert ci.dirty == ci_dirty
            @assert ci.size == ci_size
        end
    end
    return nothing
end

# PORT: pl-index.c listIndexGenerations
# DIVERGES: `%p` of a clause is `0x` and the hexadecimal address of the Julia object (`pointer_from_objref`, as the clause's `hash`),
# so the column is the clause's identity, not a C address; the bucket index `i` is 0-based as upstream's.
"Write, for every live index of `def`, its buckets and the clauses in them, with their generations and their visibility in `gen` (pl-index.c, a debug aid)."
function listIndexGenerations(ld, def::Definition{T}, gen::gen_t)::Nothing where {T}
    cip = def.impl_clauses.clause_indexes
    if cip !== nothing
        for ci in cip
            if ISDEADCI(ci)
                continue
            end
            _qlf_Sdprintf!(
                ld,
                string(
                    "\nHash ", ci.is_list ? "list-" : "", "index for ", iargsName(ci.args),
                    " (",
                    Int(ci.dirty), " dirty)\n"
                )
            )
            entries = ci.entries::Vector{ClauseBucket{T}}
            for i in 0:(Int(ci.buckets) - 1)
                bkt = entries[i + 1]
                if bkt.head === nothing && bkt.dirty == 0
                    continue
                end
                _qlf_Sdprintf!(
                    ld, string("\nEntries at i = ", i, ", dirty = ", Int(bkt.dirty), ":\n")
                )
                cref = bkt.head
                while cref !== nothing
                    if ci.is_list
                        cl = cref.clauses::ClauseList{T}
                        _qlf_Sdprintf!(
                            ld,
                            string(
                                "List count=", Int(cl.number_of_clauses), ", erased=",
                                Int(cl.erased_clauses), " (",
                                keyName(ld, cref.key), ")\n"
                            )
                        )
                        cr = cl.first_clause
                        while cr !== nothing
                            clause = cr.clause::Clause{T}
                            _qlf_Sdprintf!(
                                ld,
                                string(
                                    "  ",
                                    _index_clause_line(ld, clause, gen, " v", " X"),
                                    "\n"
                                )
                            )
                            cr = cr.next
                        end
                    else
                        clause = cref.clause::Clause{T}
                        _qlf_Sdprintf!(
                            ld,
                            string(
                                _index_clause_line(ld, clause, gen, " v ", " X "),
                                keyName(ld, cref.key), "\n"
                            )
                        )
                    end
                    cref = cref.next
                end
            end
        end
    end
    return nothing
end

# ORIGINAL: the part `listIndexGenerations` prints of a clause in one `Sdprintf` format, written once: `%p: [%2d] %8s-%10s%s%s`
# where the visibility text is `" v"`/`" X"` in a list and `" v "`/`" X "` in a bucket (`vis`, `invis`).
function _index_clause_line(
    ld, clause::Clause{T}, gen::gen_t, vis::String, invis::String
)::String where {T}
    return string(
        "0x", string(UInt(pointer_from_objref(clause)); base=16), ": [",
        lpad(string(clauseNo(ld, clause, gen_t(0))), 2), "] ",
        lpad(generationName(clause.generation_created), 8), "-",
        lpad(generationName(clause.generation_erased), 10),
        (clause.flags & CL_ERASED) != 0 ? " erased" : "",
        visibleClause(ld, clause, gen) ? vis : invis
    )
end

# ── ASSESSMENT ──────────────────────────────────────────────────────────────────────────────────
# PORT: pl-index.c key_asm
"One key of an assessment and how often it occurs (pl-index.c `key_asm`)."
struct key_asm
    key::word
    count::UInt32
    nvcomp::UInt32          # compound with arguments
end

# PORT: pl-index.c hash_assessment
# DIVERGES: upstream's `space` field is computed but never read; it is not kept.
"The assessment of one candidate index (pl-index.c `hash_assessment`)."
mutable struct hash_assessment
    args::NTuple{MAX_MULTI_INDEX, iarg_t}   # arg for which to assess
    allocated::Int                          # allocated size of array
    size::Int                               # keys in array
    var_count::Int                          # # non-indexable cases
    funct_count::Int                        # # functor cases
    stdev::Float32                          # Standard deviation
    speedup::Float32                        # Expected speedup
    list::Bool                              # Put lists in the buckets
    keys::Union{Nothing, Vector{key_asm}}   # tmp key-set
end

# PORT: pl-index.c assessment_set
"A set of assessments (pl-index.c `assessment_set`); its count is the vector's length."
struct assessment_set
    assessments::Vector{hash_assessment}
end

# PORT: pl-index.c init_assessment_set
"An empty assessment set (pl-index.c)."
init_assessment_set()::assessment_set = assessment_set(hash_assessment[])

# PORT: pl-index.c free_keys_in_assessment_set
# DIVERGES: upstream frees each assessment's `keys` array; here the references are dropped (garbage
# collected: `keys` is `nothing`, as after `alloc_assessment!`). `candidate_indexes!` does not call it.
"Drop the temporary key sets of the assessments of `as` (pl-index.c)."
function free_keys_in_assessment_set!(as::assessment_set)::Nothing
    for a in as.assessments
        a.keys = nothing
    end
    return nothing
end

# PORT: pl-index.c free_assessment_set
# MEMORY: upstream frees the heap array when it is not the inline `buf`; here `empty!` drops the
# assessments (garbage collected) and the set is an empty one again (its count is the vector's length).
"Release the assessments of `as` (pl-index.c)."
function free_assessment_set!(as::assessment_set)::Nothing
    empty!(as.assessments)
    return nothing
end

# PORT: pl-index.c alloc_assessment
"Add a zeroed assessment of the arguments `ia` (in canonical form) to `as` (pl-index.c)."
function alloc_assessment!(
    as::assessment_set, ia::NTuple{MAX_MULTI_INDEX, iarg_t}
)::hash_assessment
    a = hash_assessment(canonicalHap(ia), 0, 0, 0, 0, 0.0f0, 0.0f0, false, nothing)
    push!(as.assessments, a)
    return a
end

# PORT: pl-index.c best_hash_assessment
# SYNC: 11.1.0 bc07dc370
"Order of argument positions by decreasing assessed speedup in `args` (pl-index.c)."
function best_hash_assessment(a1::iarg_t, a2::iarg_t, args::Vector{arg_info})::Int
    i1 = args[Int(a1) + 1]
    i2 = args[Int(a2) + 1]
    return if i1.speedup - i2.speedup > 0.0f0
        -1
    elseif i1.speedup - i2.speedup < 0.0f0
        1
    else
        0
    end
end

# PORT: pl-index.c sort_assessments
# DIVERGES: a stable sort; upstream's sort_r (qsort_r) leaves equal speedups in unspecified order.
# SYNC: 11.1.0 bc07dc370
"Sort the first `ninstantiated` argument positions in `args` by decreasing speedup — best first."
function sort_assessments!(
    args::Vector{arg_info}, instantiated::Vector{iarg_t}, ninstantiated::Int
)::Nothing
    sort!(
        view(instantiated, 1:ninstantiated);
        lt=(x, y) -> best_hash_assessment(x, y, args) < 0
    )
    return nothing
end

# PORT: pl-index.c compar_keys
"Order of assessment keys (pl-index.c)."
compar_keys(k1::key_asm, k2::key_asm)::Int = (k1.key > k2.key) - (k1.key < k2.key)

# PORT: pl-index.c perfect_size
"The lg2 of the smallest bucket count (up to 32) giving the keys a hash without collisions."
function perfect_size(a::hash_assessment)::Int
    keys = a.keys::Vector{key_asm}
    ln_buckets = MSB(a.size) & 0x1f
    buckets = 2 << ln_buckets
    while buckets <= 32
        filled = UInt64(0)                                  # local_bitvector(filled, buckets)
        kp = 1
        while kp <= a.size
            i = hashIndex(keys[kp].key, UInt32(buckets))
            bit = UInt64(1) << i
            if (filled & bit) != 0                          # !set_bit(filled, i)
                break
            end
            filled |= bit
            kp += 1
        end
        if kp > a.size
            return ln_buckets
        end
        buckets *= 2
        ln_buckets += 1
    end
    return ln_buckets
end

# PORT: pl-index.c assess_remove_duplicates
# SYNC: 10.1.21 7f2b203ef
# DIVERGES: a stable sort of the keys; upstream's qsort leaves equal keys in unspecified order.
"""
Merge duplicate keys of `a`. Given a `clause_count`, also finish the assessment — speedup,
standard deviation, whether to use a list index — and return false when it is not an index.
"""
function assess_remove_duplicates!(
    a::hash_assessment, clause_count::Int, conf::clause_index_conf
)::Bool
    a.speedup = 0.0f0
    a.list = false
    if a.keys === nothing
        return false
    end
    keys = a.keys::Vector{key_asm}
    o = 0                               # a->keys-1
    c = word(0)                         # invalid key
    fc = 0                              # #indexable compounds
    i = 0                               # #unique keys
    A = 0.0f0
    Q = 0.0f0
    sort!(view(keys, 1:a.size); lt=(x, y) -> compar_keys(x, y) < 0)
    for s in 1:a.size
        ks = keys[s]
        if ks.key != c
            i0 = i
            i += 1
            if i0 > 0 && clause_count != 0
                ko = keys[o]
                A0 = A
                A = A + (Float32(ko.count) - A) / Float32(i - 1)
                Q = Q + (Float32(ko.count) - A0) * (Float32(ko.count) - A)
                if ko.nvcomp != 0
                    fc += Int(ko.nvcomp) - 1        # no point if there is just one
                end
            end
            c = ks.key
            o += 1
            keys[o] = ks
        else
            ko = keys[o]
            # SYNC: 11.1.3 a4af178d8: the indexable compounds of equal keys are summed
            keys[o] = key_asm(ko.key, ko.count + ks.count, ko.nvcomp + ks.nvcomp)
        end
    end
    if i > 0 && clause_count != 0
        ko = keys[o]
        A0 = A
        A = A + (Float32(ko.count) - A) / Float32(i)
        Q = Q + (Float32(ko.count) - A0) * (Float32(ko.count) - A)
        if ko.nvcomp != 0
            fc += Int(ko.nvcomp) - 1
        end
        a.funct_count = fc
    end
    a.size = i
    # assess quality
    if clause_count != 0
        a.stdev = Float32(sqrt(Float64(Q / Float32(i))))
        a.list = false
        if a.size == 1                  # Single value that is not compound
            if !isFunctor(keys[1].key)
                return false
            end
        end
        a.speedup =
            Float32(clause_count * a.size) /
            Float32(clause_count - a.var_count + a.var_count * a.size)
        # punish bad distributions
        a.speedup /= 1.0f0 + a.stdev * Float32(a.size) / Float32(clause_count)
        if a.speedup < Float32(clause_count) / MIN_SPEEDUP(conf) && a.funct_count > 0 &&
            a.var_count == 0             # See (*)
            a.list = true
        end
        # Each clause with a variable is added to every bucket. Avoid this if they are too many, unless the space this
        # takes is at most that of the clauses, e.g., a catch-all clause at the end of a small table. The speedup
        # computed above includes their cost.
        if Float32(a.var_count) / Float32(a.size) > MAX_VAR_FRAC(conf) &&
            Int(a.var_count) * a.size > clause_count
            a.speedup = 0.0f0
            return false                # not indexable
        end
    end
    return true
end

# PORT: pl-index.c assessAddKey
"Count one occurrence of `key` (`nvcomp`: a compound with non-variable arguments) in `a`."
function assessAddKey!(
    a::hash_assessment, key::word, nvcomp::Bool, conf::clause_index_conf
)::Bool
    if a.size > 0 && (a.keys::Vector{key_asm})[a.size].key == key
        keys = a.keys::Vector{key_asm}
        k = keys[a.size]
        keys[a.size] = key_asm(k.key, k.count + 1, nvcomp ? k.nvcomp + 1 : k.nvcomp)
    elseif a.size < a.allocated
        _put_key!(a, key, nvcomp)
    else
        if a.allocated == 0
            a.allocated = 512
            a.keys = Vector{key_asm}(undef, a.allocated)
        else
            assess_remove_duplicates!(a, 0, conf)
            if a.size * 2 > a.allocated
                resize!(a.keys::Vector{key_asm}, a.allocated * 2)
                a.allocated *= 2
            end
        end
        _put_key!(a, key, nvcomp)
    end
    return true
end

"`assessAddKey!`'s `put_key:` block."
function _put_key!(a::hash_assessment, key::word, nvcomp::Bool)::Nothing
    keys = a.keys::Vector{key_asm}
    keys[a.size + 1] = key_asm(key, UInt32(1), UInt32(nvcomp))
    a.size += 1
    return nothing
end

# From pl-index.c `skipToTerm` (its `static code var[2]`): the code a deep position inside an
# `H_LIST_FF` reads — both arguments of the list cell are fresh variables, so two voids. Read-only.
const H_LIST_FF_VOIDS = code[H_VOID, H_VOID]

# PORT: pl-index.c skipToTerm
# DIVERGES: returns `(position, in_hvoid)` where upstream updates `*in_hvoid` through a pointer.
"""
The code of the arguments of the compound at deep-index `position` in the head of `clause`; where
the path meets something other than a compound, the code found there (pl-index.c).
"""
function skipToTerm(
    gd, clause::Clause{T}, position::NTuple{MAXINDEXDEPTH + 1, iarg_t}, in_hvoid::Int
)::Tuple{Code{T}, Int} where {T}
    pc = Code(clause, 1)
    for k in 1:(MAXINDEXDEPTH + 1)
        an = Int(position[k])
        an == END_INDEX_POS && break
        if an > 0
            pc, in_hvoid = skipArgs(gd, pc, an, in_hvoid)
        end
        c = decode(pc)
        while c == I_CHP                                    # again:
            pc = stepPC(gd, pc)
            c = decode(pc)
        end
        if c == H_LIST_FF                                   # FF1, FF2
            return (Code{T}(H_LIST_FF_VOIDS, pc.literals, 1), in_hvoid)   # the dummy: two voids
        end
        if !(c == H_FUNCTOR || c == H_LIST || c == H_RFUNCTOR || c == H_RLIST)
            return (pc, in_hvoid)                           # default: return pc
        end
        pc = stepPC(gd, pc)
    end
    return (pc, in_hvoid)
end

# PORT: pl-index.c indexableCompound
# SYNC: 10.1.21 110adeab9
"""
True if the compound at `pc` can be indexed: one of its arguments is not a variable. As we
consider a compound indexable, we never go into nested compounds (pl-index.c).
"""
function indexableCompound(gd, pc::Code{T})::Bool where {T}
    while true
        c = decode(pc)
        if c == H_LIST_FF
            return false
        elseif c == I_CHP
            pc = stepPC(gd, pc)
        elseif c == H_FUNCTOR || c == H_RFUNCTOR || c == H_LIST || c == H_RLIST
            pc = stepPC(gd, pc)                                 # skip functor
            while true
                c2 = decode(pc)
                if c2 == H_FIRSTVAR || c2 == H_VAR || c2 == H_VOID || c2 == H_VOID_N
                    pc = stepPC(gd, pc)                         # Try next argument
                elseif c2 == H_POP ||                       # End of argument list
                    c2 == I_EXITCATCH || c2 == I_EXITRESET ||   # idem for an H_R* last argument
                    c2 == I_EXITFACT || c2 == I_EXIT || c2 == I_ENTER ||
                    c2 == I_SSU_COMMIT || c2 == I_SSU_CHOICE
                    return false
                else
                    return true                             # Indexable
                end
            end
        else
            @assert false "indexableCompound: not a compound"
            return false
        end
    end
end

# PORT: pl-index.c assess_scan_clauses
# SYNC: 11.1.0 bc07dc370
"Add the keys of every live clause of `clist` (`keep_erased`: every clause) to the first `assess_count` assessments."
function assess_scan_clauses!(
    gd, clist::ClauseList{T}, ac::Int, assessments::Vector{hash_assessment},
    assess_count::Int, keep_erased::Bool, ctx::index_context{T}
)::Nothing where {T}
    ai = zeros(Bool, ac)
    # Find the arguments we must check. Assessments may be for multiple arguments.
    for i in 1:assess_count
        a = assessments[i]
        j = 1
        while j <= MAX_MULTI_INDEX && a.args[j] != 0
            ai[a.args[j]] = true                            # set_bit(ai, a->args[j]-1)
            j += 1
        end
    end
    # kp[] is an array of arguments we must check
    kp = Int[]
    for i in 0:(ac - 1)
        if ai[i + 1]
            push!(kp, i)
        end
    end
    keys = zeros(word, ac)
    nvcomp = zeros(Bool, ac)
    # Step through the clause list
    cref = clist.first_clause
    while cref !== nothing
        cl = cref.clause::Clause{T}
        if (cl.flags & CL_ERASED) == 0 || keep_erased
            carg = 0
            h_void = 0
            pc, h_void = skipToTerm(gd, cl, ctx.position, h_void)
            # fill keys[i] with the value of arg kp[i]
            for p in kp
                if p > carg
                    pc, h_void = skipArgs(gd, pc, p - carg, h_void)
                end
                carg = p
                keys[p + 1] = argKey(gd, pc, 0)
                nvcomp[p + 1] = false
                # see whether this a compound with nonvar args
                if isFunctor(keys[p + 1])
                    if indexableCompound(gd, pc)
                        nvcomp[p + 1] = true
                    end
                end
            end
            for i in 1:assess_count
                a = assessments[i]
                if a.args[2] == 0                           # single argument index
                    an = Int(a.args[1]) - 1
                    key = keys[an + 1]
                    if key != 0
                        assessAddKey!(a, key, nvcomp[an + 1], ctx.conf)
                    else
                        a.var_count += 1
                    end
                else                                        # multi-argument index
                    key = (word(0), word(0), word(0), word(0))
                    harg = 0
                    isvar = false
                    while harg < MAX_MULTI_INDEX && a.args[harg + 1] != 0
                        k = keys[a.args[harg + 1]]
                        if k == 0
                            isvar = true
                            break
                        end
                        key = Base.setindex(key, k, harg + 1)
                        harg += 1
                    end
                    if isvar
                        a.var_count += 1
                    else
                        assessAddKey!(a, join_multi_arg_keys(key, harg), false, ctx.conf)
                    end
                end
            end
        end
        cref = cref.next
    end
    return nothing
end

# PORT: pl-index.c best_assessment
"Finish the assessments; the best one above `MIN_SPEEDUP`, or `nothing` (pl-index.c)."
function best_assessment!(
    assessments::Vector{hash_assessment}, count::Int, clause_count::Int,
    conf::clause_index_conf
)::Union{Nothing, hash_assessment}
    best::Union{Nothing, hash_assessment} = nothing
    minbest = MIN_SPEEDUP(conf)
    for i in 1:count
        a = assessments[i]
        assess_remove_duplicates!(a, clause_count, conf)
        if a.speedup > minbest
            best = a
            minbest = a.speedup
        end
    end
    return best
end

# PORT: pl-index.c assess_candidate_indexes
# SYNC: 11.1.0 bc07dc370
"""
Record each assessment of `aset` in `args`: speedup, list, bucket count (pl-index.c). `args` is `clist.args` or, if `keep_erased`, the
assessments of old goals.
"""
function assess_candidate_indexes!(
    gd, ac::Int, clist::ClauseList{T}, args::Vector{arg_info}, keep_erased::Bool,
    aset::assessment_set, ctx::index_context{T}
)::Nothing where {T}
    assess_scan_clauses!(
        gd, clist, ac, aset.assessments, length(aset.assessments), keep_erased, ctx
    )
    for a in aset.assessments
        ainfo = args[a.args[1]]
        if assess_remove_duplicates!(a, Int(assessed_clauses(clist, keep_erased)), ctx.conf)
            ainfo.speedup = a.speedup
            ainfo.list = a.list
            ainfo.ln_buckets = (perfect_size(a) & 0x1f) % UInt8
        else
            ainfo.speedup = 0.0f0
            ainfo.list = false
            ainfo.ln_buckets = 0
        end
        ainfo.assessed = true
        a.keys = nothing
    end
    return nothing
end

# PORT: pl-index.c ensure_arg_info
"The per-argument information of `clist`, allocated for `ac` arguments if absent; two threads that find none get one array (pl-index.c)."
function ensure_arg_info!(clist::ClauseList{T}, ac::Int)::Vector{arg_info} where {T}
    args = @atomic :acquire clist.args
    if args === nothing
        ai = [arg_info() for _ in 1:ac]
        r = @atomicreplace clist.args nothing => ai     # COMPARE_AND_SWAP_PTR; the loser's array is the collector's
        return r.success ? ai : r.old::Vector{arg_info}
    end
    return args
end

# PORT: pl-index.c better_index
"True when `speedup` beats `better_than` by `min_speedup`, or there is nothing to beat."
function better_index(better_than, speedup::Float32, min_speedup::Float32)::Bool
    if better_than !== nothing
        return speedup > better_than.speedup * min_speedup
    end
    return true
end

# PORT: pl-index.c cp_hints_from_arg_info
"Hints for a single-argument index on argument `arg0` (0-based) (pl-index.c)."
function cp_hints_from_arg_info!(hints::hash_hints, arg0::Int, ai::arg_info)::Nothing
    hints.args = ((arg0 + 1) % iarg_t, 0x00, 0x00, 0x00)
    hints.ln_buckets = ai.ln_buckets
    hints.speedup = ai.speedup
    hints.list = ai.list
    return nothing
end

# PORT: pl-index.c cp_hints_from_assessment
"Hints for the index assessment `a` describes (pl-index.c)."
function cp_hints_from_assessment!(hints::hash_hints, a::hash_assessment)::Nothing
    hints.args = a.args
    hints.ln_buckets = (MSB(a.size) & 0x1f) % UInt8
    hints.speedup = a.speedup
    hints.list = a.list
    return nothing
end

# PORT: pl-index.c bestHash
# SYNC: 11.1.0 bc07dc370
# DIVERGES: upstream's `canIndex(av[i])` is any non-variable, and upstream guarantees that
# `indexOfWord` is non-zero for every non-variable. Here a grounded value without a `gnd_key`, and
# a `$expr/n` compound, are non-variables whose key is 0: the test is the key (`_argv_key != 0`), so
# they count as NOT indexable and the guarantee every caller relies on (`assert(chp->key)` after
# `createIndex`) holds. (Moved here from the term `canIndex`, deleted with the term path, 2026-10-23.)
"""
Find the best argument(s) to hash the clauses of `clist` on for the call `av`: assess the
instantiated arguments not assessed before, pick the best single one, and try two-argument indexes
when it is poor. True with the result in `hints` (pl-index.c).
"""
function bestHash!(
    gd, av::A, argc::Int, clist::ClauseList{T}, better_than::Union{Nothing, ClauseIndex{T}},
    hints::hash_hints, ctx::index_context{T}
)::Bool where {T, A}
    best = -1
    best_speedup = 0.0f0
    ia = (0x00, 0x00, 0x00, 0x00)
    ac = argc > MAXINDEXARG ? MAXINDEXARG : argc
    # Step 1: find instantiated args
    instantiated = Vector{iarg_t}(undef, ac)
    ninstantiated = 0
    for i in 0:(ac - 1)
        if _argv_key(av, i) != 0                    # canIndex(argv[i]), on the words (L1c-5)
            ninstantiated += 1
            instantiated[ninstantiated] = i % iarg_t
        end
    end
    if ninstantiated == 0
        return false
    end
    aset = init_assessment_set()        # Prepare for assessment
    keep_erased = clist.erased_clauses != 0 && index_keeps_erased(ctx)
    if keep_erased
        args = erased_arg_info!(ctx.predicate)
    else
        args = ensure_arg_info!(clist, ac)
    end
    # Step 2: find new unassessed args
    for i in 1:ninstantiated
        arg = Int(instantiated[i])
        if !args[arg + 1].assessed
            ia = Base.setindex(ia, (arg + 1) % iarg_t, 1)
            alloc_assessment!(aset, ia)
        end
    end
    if !isempty(aset.assessments)       # Step 3: assess them
        assess_candidate_indexes!(gd, ac, clist, args, keep_erased, aset, ctx)
    end
    # Step 4: find the best (single) arg
    for i in 1:ninstantiated
        arg = Int(instantiated[i])
        ainfo = args[arg + 1]
        if ainfo.speedup > best_speedup
            best = arg
            best_speedup = ainfo.speedup
        end
    end
    if best >= 0                        # Found at least one index
        if consider_better_index(
            best_speedup, assessed_clauses(clist, keep_erased) % UInt32, ctx.conf
        ) && ninstantiated > 1           # ... but not a real good one ...
            if find_multi_argument_hash!(
                gd, ac, clist, args, keep_erased, instantiated, ninstantiated, better_than,
                hints, ctx
            )
                return true
            end
        end
        if better_index(better_than, best_speedup, MIN_SPEEDUP(ctx.conf))
            ainfo = args[best + 1]
            cp_hints_from_arg_info!(hints, best, ainfo)
            return true
        end
    end
    return false
end

# PORT: pl-index.c find_multi_argument_hash
# SYNC: 11.1.0 bc07dc370
"""
Try a two-argument index when every single-argument index is poor; true with the result in
`hints` (pl-index.c). `instantiated` is sorted best-first in place.
"""
function find_multi_argument_hash!(
    gd, ac::Int, clist::ClauseList{T}, args::Vector{arg_info}, keep_erased::Bool,
    instantiated::Vector{iarg_t}, ninstantiated::Int,
    better_than::Union{Nothing, ClauseIndex{T}}, hints::hash_hints, ctx::index_context{T}
)::Bool where {T}
    sort_assessments!(args, instantiated, ninstantiated)
    ok = 0
    while ok < ninstantiated &&
          args[Int(instantiated[ok + 1]) + 1].speedup > MIN_SPEEDUP(ctx.conf)
        ok += 1
    end
    if ok >= 2 && Int(clist.jiti_tried) <= ac
        ia = (0x00, 0x00, 0x00, 0x00)
        clist.jiti_tried += 0x01
        aset = init_assessment_set()
        for m in 1:(ok - 1)
            ia = Base.setindex(ia, (Int(instantiated[m + 1]) + 1) % iarg_t, 2)
            for n in 0:(m - 1)
                ia = Base.setindex(ia, (Int(instantiated[n + 1]) + 1) % iarg_t, 1)
                alloc_assessment!(aset, ia)
            end
        end
        assess_scan_clauses!(
            gd, clist, ac, aset.assessments, length(aset.assessments), keep_erased, ctx
        )
        nbest = best_assessment!(
            aset.assessments, length(aset.assessments),
            Int(assessed_clauses(clist, keep_erased)), ctx.conf
        )
        if nbest !== nothing &&
            better_index(better_than, nbest.speedup, MIN_SPEEDUP(ctx.conf))
            hints.speedup = 0.0f0       # memset(hints, 0, sizeof(*hints))
            hints.list = false
            hints.args = nbest.args
            hints.ln_buckets = (MSB(nbest.size) & 0x1f) % UInt8   # dubious cast
            hints.speedup = nbest.speedup
            return true
        end
    end
    return false
end

# PORT: pl-index.c erased_args_unindexable
# SYNC: 11.1.0 bc07dc370
"""
True if the argument of `ci` cannot be indexed if the erased clauses are included, as assessed for old goals (pl-index.c). Replacing `ci`
by an index that holds these clauses would then only remove the index of the other goals.
"""
function erased_args_unindexable!(
    gd, argc::Int, clist::ClauseList{T}, ci::ClauseIndex{T}, ctx::index_context{T}
)::Bool where {T}
    if ci.args[2] == 0
        ea = erased_arg_info!(ctx.predicate)
        arg = Int(ci.args[1])
        if !ea[arg].assessed
            ac = argc > MAXINDEXARG ? MAXINDEXARG : argc
            aset = init_assessment_set()
            alloc_assessment!(aset, (ci.args[1], 0x00, 0x00, 0x00))
            assess_candidate_indexes!(gd, ac, clist, ea, true, aset, ctx)
        end
        return ea[arg].speedup == 0.0f0
    end
    return false
end

# ── FIND CANDIDATE INDEXES ──────────────────────────────────────────────────────────────────────
# PORT: pl-index.c cmp_assessment
"Order of assessments by increasing speedup (pl-index.c)."
cmp_assessment(a1::hash_assessment, a2::hash_assessment)::Int =
    (a1.speedup > a2.speedup) - (a1.speedup < a2.speedup)

# PORT: pl-index.c assess_all_arguments
"Ensure `clist.args[a]` is assessed for every argument below `ac` but mode `-` ones."
function assess_all_arguments!(
    gd, ac::Int, clist::ClauseList{T}, ctx::index_context{T}
)::Nothing where {T}
    ac == 0 && return nothing       # nothing to assess; `clist->args`, NULL for a predicate without arguments, is only handed on in the C
    aset = init_assessment_set()
    for i in 0:(ac - 1)
        if ctx.depth == 0 && mode_arg_is_unbound(ctx.predicate, i)
            continue
        end
        ai = ((@atomic :acquire clist.args)::Vector{arg_info})[i + 1]
        if !ai.assessed
            alloc_assessment!(aset, ((i + 1) % iarg_t, 0x00, 0x00, 0x00))
        end
    end
    assess_candidate_indexes!(
        gd, ac, clist, (@atomic :acquire clist.args)::Vector{arg_info}, false, aset, ctx
    )
    return nothing
end

# PORT: pl-index.c create_good_indexes
# DIVERGES: returns (number of assessments consumed, new hint count) where upstream returns the
# first and writes the second through `nphints`.
"Hints for the good single-argument indexes, best first (pl-index.c)."
function create_good_indexes!(
    clist::ClauseList{T}, assessments::AbstractVector{iarg_t}, nassessments::Int,
    hints::Vector{hash_hints}, nhints::Int, max_hints::Int, conf::clause_index_conf
)::Tuple{Int, Int} where {T}
    args = (@atomic :acquire clist.args)::Vector{arg_info}
    i = 0
    while i < nassessments && nhints < max_hints
        arg0 = Int(assessments[i + 1])
        ai = args[arg0 + 1]
        if Float32(clist.number_of_clauses) / ai.speedup < MIN_SPEEDUP(conf)
            if clist.number_of_clauses > MIN_CLAUSES_FOR_INDEX(conf) % UInt32 ||
                Int(clist.primary_index) != arg0
                nhints += 1
                cp_hints_from_arg_info!(_hint_at!(hints, nhints), arg0, ai)
            end
        else
            break
        end
        i += 1
    end
    return (i, nhints)
end

# PORT: pl-index.c create_deep_indexes
# DIVERGES: returns (assessments kept, new hint count) where upstream writes them through pointers.
"Hints for the list (deep) indexes; keeps the remaining assessments above `MIN_SPEEDUP`."
function create_deep_indexes!(
    clist::ClauseList{T}, assessments::AbstractVector{iarg_t}, nassessments::Int,
    hints::Vector{hash_hints}, nhints::Int, max_hints::Int, conf::clause_index_conf
)::Tuple{Int, Int} where {T}
    args = (@atomic :acquire clist.args)::Vector{arg_info}
    keep = 0
    for i in 1:nassessments
        arg0 = Int(assessments[i])
        ai = args[arg0 + 1]
        if ai.list && nhints < max_hints
            nhints += 1
            cp_hints_from_arg_info!(_hint_at!(hints, nhints), arg0, ai)
        elseif ai.speedup > MIN_SPEEDUP(conf)
            keep += 1
            assessments[keep] = arg0 % iarg_t
        end
    end
    return (keep, nhints)
end

# PORT: pl-index.c candidate_indexes
# DIVERGES: upstream's `nphints` is in and out — the most hints on entry, their count on exit; here
# the most is the `max_hints` argument and the count is returned, (true, number of hints).
"""
Find all candidate indexes of `clist`: the good single-argument ones, the list (deep) ones, and
two-argument ones better than `MIN_SPEEDUP` times the arguments they combine, merged by speedup
(pl-index.c).
"""
function candidate_indexes!(
    gd, ac::Int, clist::ClauseList{T}, hints::Vector{hash_hints}, max_hints::Int,
    ctx::index_context{T}
)::Tuple{Bool, Int} where {T}
    nhints = 0
    # Assess all non-yet-assessed arguments
    assess_all_arguments!(gd, ac, clist, ctx)
    # no argument: C reads clist->args[i] under i<ac only (a 0-ary predicate has no args)
    ac == 0 && return (true, 0)
    # Sort by quality
    args = (@atomic :acquire clist.args)::Vector{arg_info}
    all_assessments = Vector{iarg_t}(undef, ac)
    nassessments = 0
    for i in 0:(ac - 1)
        ai = args[i + 1]
        if ai.assessed && (ai.speedup > MIN_SPEEDUP(ctx.conf) || ai.list)
            nassessments += 1
            all_assessments[nassessments] = i % iarg_t
        end
    end
    if nassessments == 0
        return (true, 0)
    end
    sort_assessments!(
        (@atomic :acquire clist.args)::Vector{arg_info}, all_assessments, nassessments
    )
    # Create the good ones. They are best and need not be combined
    good, nhints = create_good_indexes!(
        clist, all_assessments, nassessments, hints, nhints, max_hints, ctx.conf
    )
    if nhints == max_hints
        return (true, nhints)
    end
    assessments = view(all_assessments, (good + 1):nassessments)      # assessments += good
    nassessments -= good
    # Create the poor deep indexes and remove the other poor ones
    nassessments, nhints = create_deep_indexes!(
        clist, assessments, nassessments, hints, nhints, max_hints, ctx.conf
    )
    if nhints == max_hints
        return (true, nhints)
    end
    # Assess combinations of two of the remaining arguments. If there are too many, only combine the
    # middle ones as these are the most promising. We need at least two for a combination.
    aset = init_assessment_set()
    alist = hash_assessment[]
    f = 0
    t = nassessments
    while true
        l1 = t - f
        if l1 < 2
            break
        end
        l1 -= 1
        if l1 * l1 > max_hints - nhints
            if f % 2 == 0
                f += 1
            else
                t -= 1
            end
        else
            break
        end
    end
    if t - f >= 2
        ia = (0x00, 0x00, 0x00, 0x00)
        for m in (f + 1):(t - 1)
            ia = Base.setindex(ia, (Int(assessments[m + 1]) + 1) % iarg_t, 2)
            for n in f:(m - 1)
                ia = Base.setindex(ia, (Int(assessments[n + 1]) + 1) % iarg_t, 1)
                alloc_assessment!(aset, ia)
            end
        end
        assess_scan_clauses!(
            gd, clist, ac, aset.assessments, length(aset.assessments), false, ctx
        )
        for a in aset.assessments
            poor = false
            assess_remove_duplicates!(a, Int(clist.number_of_clauses), ctx.conf)
            for j in 1:2
                ai = args[a.args[j]]
                if a.speedup < ai.speedup * MIN_SPEEDUP(ctx.conf)
                    poor = true
                    break
                end
            end
            if !poor
                push!(alist, a)
            end
        end
        # DIVERGES: a stable sort; upstream's qsort leaves equal speedups in unspecified order.
        sort!(alist; lt=(x, y) -> cmp_assessment(x, y) < 0)
    end
    # Merge the remaining single argument indexes and the combinations by speedup. This must also be
    # done if there is only one remaining single argument index (8e1bc111).
    ap = 1
    single = 0
    while nhints < max_hints
        if single < nassessments
            si = Int(assessments[single + 1])
            # skip the primary index
            if clist.number_of_clauses <= MIN_CLAUSES_FOR_INDEX(ctx.conf) % UInt32 &&
                Int(clist.primary_index) == si
                single += 1
                continue
            end
            ai = args[si + 1]
            if ap <= length(alist)
                if alist[ap].speedup > ai.speedup
                    nhints += 1
                    cp_hints_from_assessment!(_hint_at!(hints, nhints), alist[ap])
                    ap += 1
                else
                    nhints += 1
                    cp_hints_from_arg_info!(_hint_at!(hints, nhints), si, ai)
                    single += 1
                end
            else
                nhints += 1
                cp_hints_from_arg_info!(_hint_at!(hints, nhints), si, ai)
                single += 1
            end
        elseif ap <= length(alist)
            nhints += 1
            cp_hints_from_assessment!(_hint_at!(hints, nhints), alist[ap])
            ap += 1
        else
            break
        end
    end
    # free_keys_in_assessment_set(&aset), free_assessment_set(&aset): the keys are garbage collected.
    return (true, nhints)
end

# PORT: pl-index.c get_existing_index
# SYNC: 10.1.21 057cecfec
"The live index of `org` over the arguments `hints` name, or `nothing` (pl-index.c). Every call searches from the first slot."
function get_existing_index(org, hints::hash_hints)
    if org !== nothing
        for ci in org
            if !(ISDEADCI(ci) || UNUSABLECI(ci))
                if ci.args == hints.args
                    return ci
                end
            end
        end
    end
    return nothing
end

# PORT: pl-index.c sort_indexes
# SYNC: 10.1.21 057cecfec
# The array is 1-based here and `count` its used length.
"""
Sort the indexes of `set_candidate_indexes!` by decreasing speedup (pl-index.c): `candidate_indexes!` returns the good
ones first, then the deep ones for poor arguments and then combinations, while `existing_hash` uses the first index
that applies. The sort is stable (insertion sort), so equal ones keep the order of `candidate_indexes!`.
"""
function sort_indexes!(cip::AbstractVector, count::Int)::Nothing
    for i in 2:count
        ci = cip[i]
        j = i
        while j > 1 && cip[j - 1].speedup < ci.speedup
            cip[j] = cip[j - 1]
            j -= 1
        end
        cip[j] = ci
    end
    return nothing
end

# PORT: pl-index.c set_candidate_indexes
# SYNC: 10.1.21 057cecfec
# `lock` is false when the caller holds `L_PREDICATE` (`update_primary_index!`), as upstream.
"""
Set the candidate indexes of a static predicate: every meaningful index, NOT yet realised (each is
filled the first time a call can use it), and stop searching for others (pl-index.c).
"""
function set_candidate_indexes!(
    gd, def::Definition{T}, clist::ClauseList{T}, max::Int, lock::Bool,
    conf::clause_index_conf
)::Bool where {T}
    hints = hash_hints[]                                    # malloc(sizeof(*hints)*max): grows, see `_hint_at!`
    ctx = index_context{T}(
        global_generation(gd), def, nothing, 0, _TOP_POSITION, false, GEN_INVALID, nothing,
        conf
    )   # (no visibleClause test in candidate_indexes!)
    ac = def.arity > MAXINDEXARG ? MAXINDEXARG : def.arity
    _, max = candidate_indexes!(gd, ac, clist, hints, max, ctx)
    if max > 0
        cip = Vector{Union{Nothing, ClauseIndex{T}}}(undef, max)
        lock && PL_LOCK(gd, L_PREDICATE)
        try
            org = clist.clause_indexes
            for i in 1:max
                ei = get_existing_index(org, hints[i])
                if ei !== nothing
                    cip[i] = ei
                else
                    cip[i] = newClauseIndexTable(hints[i], false, ctx)
                end
            end
            # (upstream's DEBUG(0, assert(isSortedIndexes(cip))) after the sort is not made in a release build)
            sort_indexes!(cip, max)
            setIndexes!(def, clist, cip)
            clist.fixed_indexes = true
        finally
            lock && PL_UNLOCK(gd, L_PREDICATE)
        end
    else
        clist.fixed_indexes = true
    end
    return true
end

# ── THE PRIMARY INDEX ───────────────────────────────────────────────────────────────────────────
# PORT: pl-index.c PINDEX_POSSIBLE
"`can_be_primary_index`: the argument discriminates (pl-index.c)."
const PINDEX_POSSIBLE = 0
# PORT: pl-index.c PINDEX_IMPOSSIBLE
"No meaningful indexing possible (pl-index.c)."
const PINDEX_IMPOSSIBLE = -1
# PORT: pl-index.c PINDEX_MAYBEDEEP
"Some argument has the same functor in every clause — maybe a deep index (pl-index.c)."
const PINDEX_MAYBEDEEP = -2

# PORT: pl-index.c can_be_primary_index
"Whether argument `arg0` (0-based) of the clauses of `clist` can serve as the primary index."
function can_be_primary_index(gd, clist::ClauseList{T}, arg0::Int)::Int where {T}
    first = true
    key = word(0)
    cref = clist.first_clause
    while cref !== nothing
        cl = cref.clause::Clause{T}
        if (cl.flags & CL_ERASED) == 0
            clkey = argKey(gd, Code(cl, 1), arg0)
            if first
                first = false
                key = clkey
            elseif key != clkey
                return PINDEX_POSSIBLE
            end
        end
        cref = cref.next
    end
    if !first && isFunctor(key)
        return PINDEX_MAYBEDEEP
    end
    return PINDEX_IMPOSSIBLE
end

# PORT: pl-index.c preferred_primary_index
"""
The argument to use as primary index (0-based), or `PINDEX_IMPOSSIBLE`, or `PINDEX_MAYBEDEEP` when
some argument holds the same functor in every clause (pl-index.c).
"""
function preferred_primary_index(gd, def::Definition{T})::Int where {T}
    clist = def.impl_clauses
    rc = PINDEX_IMPOSSIBLE
    # is primary index ok?
    if !mode_arg_is_unbound(def, Int(clist.primary_index))
        first = true
        key = word(0)                   # Keep compiler happy
        cref = clist.first_clause
        while cref !== nothing
            if ((cref.clause::Clause{T}).flags & CL_ERASED) == 0
                if first
                    first = false
                    key = cref.key
                elseif key != cref.key
                    return Int(clist.primary_index)
                end
            end
            cref = cref.next
        end
        if !first && isFunctor(key)
            rc = PINDEX_MAYBEDEEP
        end
    end
    for a in 0:(def.arity - 1)
        if a != Int(clist.primary_index) && !mode_arg_is_unbound(def, a)
            c = can_be_primary_index(gd, clist, a)
            if c == PINDEX_POSSIBLE
                return a
            end
            if c == PINDEX_MAYBEDEEP
                rc = PINDEX_MAYBEDEEP
            end
        end
    end
    return rc
end

# PORT: pl-index.c modify_primary_index_arg
"Re-key the clauses of `def` on argument `an` (0-based) and make it the primary index."
function modify_primary_index_arg!(gd, def::Definition{T}, an::Int)::Nothing where {T}
    clist = def.impl_clauses
    if Int(clist.primary_index) != an
        cref = clist.first_clause
        while cref !== nothing
            cl = cref.clause::Clause{T}
            cref.key = argKey(gd, Code(cl, 1), an)
            cref = cref.next
        end
        clist.primary_index = an % iarg_t
        clist.unindexed = false
    end
    return nothing
end

# PORT: pl-index.c update_primary_index
"""
Choose the primary index of a small static predicate — the argument `cref.key` holds, used for the
linear scan instead of a hash table (pl-index.c). Upstream calls it when it sets the predicate's
supervisor, before the first call. `rgen` is `LD->reload.generation` (`STATIC_RELOADING`), R2 LB6a.
"""
function update_primary_index!(
    gd, def::Definition{T}, rgen::gen_t, conf::clause_index_conf
)::Nothing where {T}
    clist = def.impl_clauses
    if clist.pindex_verified
        return nothing
    end
    clist.pindex_verified = true
    if def.arity > 0
        noc = clist.number_of_clauses
        if noc < MIN_CLAUSES_FOR_INDEX(conf) % UInt32 &&
            (def.flags & (P_DYNAMIC | P_MULTIFILE | P_THREAD_LOCAL | P_FOREIGN)) == 0 &&
            !STATIC_RELOADING(rgen, def)
            arg0 = Int(clist.primary_index)
            argn = preferred_primary_index(gd, def)
            if argn >= 0
                if argn != arg0
                    modify_primary_index_arg!(gd, def, argn)
                end
            else
                if argn == PINDEX_MAYBEDEEP
                    set_candidate_indexes!(gd, def, clist, 10, false, conf)
                end
                clist.unindexed = clist.clause_indexes === nothing
            end
        end
    else
        clist.unindexed = true
    end
    return nothing
end

# DIVERGES (no upstream function): a caller outside any reload — the tests' database builders — has no database to read
# `reload_generation` from; the value is GEN_INVALID.
"`update_primary_index!` for a caller outside a reload (R2 LB6a)."
update_primary_index!(gd, def::Definition, conf::clause_index_conf) =
    update_primary_index!(gd, def, GEN_INVALID, conf)

# ── PREDICATE PROPERTY SUPPORT: `indexed(L)` ────────────────────────────────────────────────────
"""
One element of `predicate_property(P, indexed(L))` — the keys of the dict upstream's
`unify_clause_index` builds (`size` is `sizeofClauseIndex`, upstream's byte count).
"""
struct index_property
    arguments::Vector{Int}      # list of arguments hashed
    position::Vector{Int}       # argument nesting; [] is a toplevel index
    buckets::Int                # # buckets of the hash
    speedup::Float32            # expected speedup
    list::Bool                  # has sub indexes
    realised::Bool              # the index is realised
    collisions::Int             # buckets that represent multiple keys
    size::Int                   # sizeofClauseIndex()
end

# `sizeof` of the structs `sizeofClauseIndex` adds up, on 64-bit Linux (LP64: pointer, `word`, `size_t` 8;
# `unsigned`, `float` 4; `iarg_t` is `unsigned char`), measured with gcc on the pin's struct definitions
# (pl-incl.h:1569-1579 `clause_ref`, :1554 `clause_list`, :1715 `clause_bucket`, :1738 `clause_index`):
#   clause_bucket = head 8 + tail 8 + key 8 + dirty 4 (+4 padding)                                         = 32
#   clause_index  = buckets, size, resize_above, resize_below, dirty (5 x 4) + the four 1-bit flags (4)
#                   + args 4 + position 8 + speedup 4 (= 40) + entries 8                                    = 48
#   clause_list   = args, first_clause, last_clause, clause_indexes (4 x 8) + number_of_clauses 4 (+4)
#                   + erased_clauses 8 + number_of_rules 4 + the three 1-bit flags (4, sharing a unit with
#                   jiti_tried and primary_index, 1 + 1 byte) (+0)                                          = 56
#   clause_ref    = next 8 + d 8 + value (the larger of a Clause pointer 8 and a clause_list 56)            = 72
#   SIZEOF_CREF_LIST   = sizeof(clause_ref)                                                                 = 72
#   SIZEOF_CREF_CLAUSE = offsetof(clause_ref, value.clause) 16 + sizeof(Clause) 8                           = 24
# (`SIZEOF_CREF_CLAUSE` in src/pl-incl.jl is the same 24 bytes counted in positions, 3.)
"`sizeof(struct clause_bucket)` at the pin (pl-incl.h): 32."
const SIZEOF_CLAUSE_BUCKET = 32
# SYNC: 11.1.0 bc07dc370 (48 before it: `skipped_erased` and `good_from` are new)
"`sizeof(struct clause_index)` at af9e2e7e (pl-incl.h): 64."
const SIZEOF_CLAUSE_INDEX = 64
"`SIZEOF_CREF_LIST` = `sizeof(clause_ref)` at the pin (pl-incl.h): 72 bytes."
const SIZEOF_CREF_LIST = 72
"`SIZEOF_CREF_CLAUSE` in bytes at the pin (pl-incl.h): 24 (src/pl-incl.jl's constant of that name counts positions)."
const SIZEOF_CREF_CLAUSE_BYTES = 24

# PORT: pl-index.c sizeofClauseIndex
# DIVERGES: the value is upstream's byte count on a 64-bit Linux build (the constants above), the
# memory the C structures would take; the kernel's own structures are not that size. Upstream's callers
# are `unify_clause_index` (the `size` key of the `indexed` property) and `sizeofClauseIndexes`.
"The size in bytes of the clause index `ci` as upstream allocates it (pl-index.c `sizeofClauseIndex`)."
function sizeofClauseIndex(ci::clause_index)::Int
    size = SIZEOF_CLAUSE_INDEX
    entries = ci.entries
    if entries !== nothing
        vars = 0
        usize = ci.is_list ? SIZEOF_CREF_LIST : SIZEOF_CREF_CLAUSE_BYTES
        size += Int(ci.buckets) * SIZEOF_CLAUSE_BUCKET
        size += Int(ci.size) * usize
        cref = entries[1].head
        while cref !== nothing
            if cref.key == 0
                vars += 1
            end
            cref = cref.next
        end
        size += vars * Int(ci.buckets) * usize
    end
    return size
end

# PORT: pl-index.c collisionCount
"The number of buckets of a realised index that hold several keys (pl-index.c)."
function collisionCount(ci::clause_index)::Int
    cc = 0
    entries = ci.entries
    if entries !== nothing
        for bkt in entries
            if bkt.head !== nothing && (@atomic :acquire bkt.key) == 0
                cc += 1
            end
        end
    end
    return cc
end

"`sizeof(ClauseIndex)`, a pointer, on a 64-bit Linux build: 8 (the unit `sizeofClauseIndexes` adds per slot)."
const SIZEOF_CLAUSE_INDEX_POINTER = 8

# PORT: pl-index.c sizeofClauseIndexes
# DIVERGES: the byte counts are upstream's on a 64-bit Linux build (`sizeof(*cip)` and `sizeof(ci)` are one pointer, 8), and each live
# index adds `sizeofClauseIndex`; no `acquire_def`/`release_def`.
"The size in bytes of the index array of `def` and its live indexes, as upstream allocates them (pl-index.c, the memory reports)."
function sizeofClauseIndexes(def::Definition{T})::Int where {T}
    size = 0
    cip = def.impl_clauses.clause_indexes
    if cip !== nothing
        size += SIZEOF_CLAUSE_INDEX_POINTER             # terminating NULL
        for ci in cip
            size += SIZEOF_CLAUSE_INDEX_POINTER         # sizeof(ci)
            if ISDEADCI(ci)
                continue
            end
            size += sizeofClauseIndex(ci)
        end
    end
    return size
end

# PORT: pl-index.c unify_clause_index
# DIVERGES: returns the dict's values as an `index_property`; `unify_index_property` (src/pl-dict.jl) makes the Prolog dict of it.
"The `indexed` property entry of index `ci` (pl-index.c)."
function unify_clause_index(ci::clause_index)::index_property
    arguments = Int[]
    for a in ci.args                    # put_args()
        a == 0 && break
        push!(arguments, Int(a))
    end
    position = Int[]
    for p in ci.position
        p == END_INDEX_POS && break
        push!(position, Int(p) + 1)
    end
    return index_property(
        arguments, position, Int(ci.buckets), ci.speedup, ci.is_list,
        ci.entries !== nothing, collisionCount(ci), sizeofClauseIndex(ci)
    )
end

# PORT: pl-index.c add_deep_indexes
"Append the indexes of the clause lists of list index `ci`, recursively (pl-index.c)."
function add_deep_indexes!(out::Vector{index_property}, ci::ClauseIndex{T})::Bool where {T}
    if ci.entries === nothing
        return true
    end
    for bkt in ci.entries::Vector{ClauseBucket{T}}
        cref = bkt.head
        while cref !== nothing
            if isFunctor(cref.key)
                cl = cref.clauses::ClauseList{T}
                cip = cl.clause_indexes
                if cip !== nothing
                    for dci in cip
                        if ISDEADCI(dci) || UNUSABLECI(dci)
                            continue
                        end
                        push!(out, unify_clause_index(dci))
                        if dci.is_list
                            add_deep_indexes!(out, dci)
                        end
                    end
                end
            end
            cref = cref.next
        end
    end
    return true
end

# PORT: pl-index.c unify_index_pattern
# DIVERGES: returns the list (`nothing` where upstream fails: no index) instead of unifying it.
"""
    unify_index_pattern(def) -> Union{Nothing, Vector{index_property}}

`predicate_property(P, indexed(L))`: every live index of `def`, deep ones after the list index
holding them; `nothing` when `def` has none (pl-index.c).
"""
function unify_index_pattern(
    def::Definition{T}
)::Union{Nothing, Vector{index_property}} where {T}
    out = index_property[]
    found = 0
    cip = def.impl_clauses.clause_indexes
    if cip !== nothing
        for ci in cip
            if ISDEADCI(ci) || UNUSABLECI(ci)
                continue
            end
            found += 1
            push!(out, unify_clause_index(ci))
            if ci.is_list
                add_deep_indexes!(out, ci)
            end
        end
    end
    return found != 0 ? out : nothing
end
