# UPSTREAM: swipl-devel packages/nlp/snowball.c @ b8570e776407
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2026, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# The licence is BSD 2-clause, as in the file.
#
# S13SNOW1: the foreign library snowball: snowball/3 and snowball_algorithms/1. The C's `__thread` cache is the task's
# local storage, one cache for each database (the C's process has one). The cache holds a reference on each language
# atom; `stem_destroy_cache`, run at the exit of a thread, drops them. The stemmers themselves are Julia's.

# PORT: snowball.c STEMMER_BUCKETS
"The number of buckets of the cache of stemmers (snowball.c)."
const STEMMER_BUCKETS = 32

# PORT: snowball.c stemmer
"One cached stemmer of a language (snowball.c)."
mutable struct stemmer{T}
    language::T
    next::Union{Nothing, stemmer{T}}
    stemmer::sb_stemmer
end

# PORT: snowball.c stem_cache
"The stemmers of one thread, hashed by language (snowball.c)."
struct stem_cache{T}
    stemmers::Vector{Union{Nothing, stemmer{T}}}
end

# PORT: snowball.c cache_ptr as stem_caches
# DIVERGES: the `__thread` variable is an entry of the task's local storage, and it holds one cache for each database: the atoms
# of a cache are registered with the table of its database (upstream: a process has one).
const stem_caches{T} = WeakKeyDict{PL_global_data{T}, stem_cache{T}}

# PORT: snowball.c stem_destroy_cache
# DIVERGES: the database and the local data are arguments; the memory of the stemmers is the collector's.
"Drop this thread's cache and the references on its atoms (snowball.c)."
function stem_destroy_cache(
    gd::PL_global_data{T}, ld::PL_local_data{T}, buf::Nothing
)::Nothing where {T}
    caches = get(task_local_storage(), stem_caches{T}, nothing)
    caches isa stem_caches{T} || return nothing
    cache = get(caches, gd, nothing)
    cache === nothing && return nothing
    for bucket in cache.stemmers
        s = bucket
        while s !== nothing
            PL_unregister_atom(ld, s.language)
            s = s.next
        end
    end
    delete!(caches, gd)
    return nothing
end

# PORT: snowball.c get_cache
"This thread's cache for the database `gd`, made at first use (snowball.c)."
function get_cache(gd::PL_global_data{T})::stem_cache{T} where {T}
    store = task_local_storage()
    caches = get(store, stem_caches{T}, nothing)
    if !(caches isa stem_caches{T})
        caches = stem_caches{T}()
        store[stem_caches{T}] = caches
    end
    cache = get(caches, gd, nothing)
    cache === nothing || return cache
    new_cache = stem_cache{T}(Vector{Union{Nothing, stemmer{T}}}(nothing, STEMMER_BUCKETS))
    caches[gd] = new_cache
    return new_cache
end

# PORT: snowball.c ATOM_HASH
# SYNC: 10.1.21 a8fbac4: by `PL_atom_index`.
"The bucket (0-based) of the atom `a` (snowball.c)."
ATOM_HASH(ld::PL_local_data{T}, a::T) where {T} =
    Int(PL_atom_index(ld, a) % UInt32 & UInt32(STEMMER_BUCKETS - 1))

# PORT: snowball.c get_lang_stemmer
# DIVERGES: returns the stemmer, or `nothing` after raising, where the C writes `*stemmerp`; a failed allocation throws
# `OutOfMemoryError`, so there is no `ENOMEM` branch.
"The stemmer for the algorithm that `t` names (snowball.c)."
function get_lang_stemmer(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, sb_stemmer} where {T}
    cache = get_cache(_query_gd(ld))
    lang = PL_get_atom(ld, t)
    if lang === nothing
        PL_type_error(ld, "atom", t)
        return nothing
    end
    k = ATOM_HASH(ld, lang)
    s = cache.stemmers[k + 1]
    while s !== nothing
        compareStandard(s.language, lang, true) == CMP_EQUAL && return s.stemmer
        s = s.next
    end
    lname = PL_atom_chars(ld, lang)
    n = findfirst(iszero, lname)                            # the C's strcmp() stops at a NUL
    st = sb_stemmer_new(String(lname[1:(n === nothing ? length(lname) : n - 1)]))
    if st === nothing
        PL_domain_error(ld, "snowball_algorithm", t)
        return nothing
    end
    PL_register_atom(ld, lang)
    cache.stemmers[k + 1] = stemmer{T}(lang, cache.stemmers[k + 1], st)
    return st
end

# PORT: snowball.c snowball as pl_snowball3_va
# (PL_register_foreign("snowball", 3, snowball, 0))
# SYNC: 10.1.21 91e8913
# DIVERGES: varargs.
"`snowball(+Algorithm, +In, -Stem)` (snowball.c)."
function pl_snowball3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    st = get_lang_stemmer(ld, PL__t0)
    st === nothing && return FFALSE
    r = PL_get_nchars(
        ld, PL__t0 + 1, CVT_ATOM | CVT_STRING | CVT_LIST | REP_UTF8 | CVT_EXCEPTION
    )
    r === nothing && return FFALSE
    len, s = r
    len > typemax(Int32) &&
        return if PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_word_length))
            FTRUE
        else
            FFALSE
        end

    stemmed = sb_stemmer_stem(st, s, len)
    stemmed === nothing && return PL_resource_error(ld, "memory") ? FTRUE : FFALSE
    olen = sb_stemmer_length(st)
    return if PL_unify_chars(ld, PL__t0 + 2, Int(PL_ATOM) | Int(REP_UTF8), olen, stemmed)
        FTRUE
    else
        FFALSE
    end
end

# PORT: snowball.c snowball_algorithms as pl_snowball_algorithms1_va
# (PL_register_foreign("snowball_algorithms", 1, snowball_algorithms, 0))
# DIVERGES: varargs.
"`snowball_algorithms(-List)` (snowball.c)."
function pl_snowball_algorithms1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tail = PL_copy_term_ref(ld, PL__t0)
    head = PL_new_term_ref(ld)
    for algo in sb_stemmer_list()
        (
            PL_unify_list(ld, tail, head, tail) &&
            PL_unify_atom_chars(ld, head, codeunits(algo))
        ) || return FFALSE
    end
    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: snowball.c install_snowball as nlp_snowball_extension
"snowball.c's registration table."
const nlp_snowball_extension = (
    PL_extension("snowball", 3, pl_snowball3_va, PL_FA_VARARGS),
    PL_extension("snowball_algorithms", 1, pl_snowball_algorithms1_va, PL_FA_VARARGS)
)

# PORT: snowball.c install_snowball
# DIVERGES: binds the predicates into `m_` at `_EXT_SNOWBALL_FIRST + k` (src/pl-ext.jl).
"Install the predicates of the foreign library snowball in `m_` (snowball.c)."
function install_snowball(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m_::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(nlp_snowball_extension)
        bindForeign!(
            gd, ld, m_, e.predicate_name, e.arity, _EXT_SNOWBALL_FIRST + k, e.flags
        )
    end
    PL_thread_at_exit(gd, ld, stem_destroy_cache, nothing, true)
    return nothing
end
