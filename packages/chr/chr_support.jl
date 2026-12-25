# UPSTREAM: swipl-devel packages/chr/chr_support.c @ c2d3ccbf3ec0
# CLASS: code
# UPSTREAM NOTICE: none in packages/chr/chr_support.c (licence: packages/chr/README)
# The file is part of the CHR package (K.U. Leuven).
#
# S13CHR: the foreign library chr_support: lookup_ht1/4 and memberchk_eq/2. All of chr_support.c. No file of the package
# loads it (the load directive in chr_hashtable_store.pl is commented out) and packages/chr/CMakeLists.txt builds no
# object of it, so `static_extensions` (src/pl-load.jl) has no row: `use_foreign_library(foreign(chr_support))` finds
# no such library. `install_chr_support` binds it for a caller in Julia.

# PORT: chr_support.c pl_lookup_ht1 as pl_lookup_ht1_va
# (PL_register_foreign("lookup_ht1", 4, pl_lookup_ht1, 0))
# DIVERGES: varargs. A `Capacity` or hash that is no C `int`, and a `Capacity` of 0, fail: the C (chr_support.c
# pl_lookup_ht1) gives no value for them.
"`lookup_ht1(+HT, +Hash, +Key, ?Values)` (chr_support.c)."
function pl_lookup_ht1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ht = PL__t0
    pl_hash = PL__t0 + 1
    key = PL__t0 + 2
    values = PL__t0 + 3

    pl_capacity = PL_new_term_ref(ld)
    table = PL_new_term_ref(ld)
    bucket = PL_new_term_ref(ld)

    # HT = ht(Capacity,_,Table)
    PL_get_arg(ld, 1, ht, pl_capacity)
    capacity = PL_get_integer(ld, pl_capacity)
    PL_get_arg(ld, 3, ht, table)

    # Index is (Hash mod Capacity) + 1
    hash = PL_get_integer(ld, pl_hash)
    (capacity === nothing || hash === nothing || capacity == 0) && return FFALSE
    index = rem(hash, capacity) + 1

    # arg(Index,Table,Bucket)
    PL_get_arg(ld, index, table, bucket)

    # nonvar(Bucket)
    PL_is_variable(ld, bucket) && return FFALSE

    if PL_is_list(ld, bucket)
        pair = PL_new_term_ref(ld)
        k = PL_new_term_ref(ld)
        vs = PL_new_term_ref(ld)
        while PL_get_list(ld, bucket, pair, bucket)
            PL_get_arg(ld, 1, pair, k)
            if PL_compare(ld, k, key) == 0
                # Values = Vs
                PL_get_arg(ld, 2, pair, vs)
                return PL_unify(ld, values, vs) ? FTRUE : FFALSE
            end
        end
        return FFALSE
    else
        k = PL_new_term_ref(ld)
        vs = PL_new_term_ref(ld)
        PL_get_arg(ld, 1, bucket, k)
        # K == Key
        if PL_compare(ld, k, key) == 0
            # Values = Vs
            PL_get_arg(ld, 2, bucket, vs)
            return PL_unify(ld, values, vs) ? FTRUE : FFALSE
        else
            return FFALSE
        end
    end
end

# PORT: chr_support.c pl_memberchk_eq as pl_memberchk_eq_va
# (PL_register_foreign("memberchk_eq", 2, pl_memberchk_eq, 0))
# DIVERGES: varargs.
"`memberchk_eq(+Element, +MaybeList)` (chr_support.c)."
function pl_memberchk_eq_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    element = PL__t0
    head = PL_new_term_ref(ld)                  # variable for the elements
    list = PL_copy_term_ref(ld, PL__t0 + 1)     # copy as we need to write

    while PL_get_list(ld, list, head, list)
        PL_compare(ld, element, head) == 0 && return FTRUE
    end

    return FFALSE
end

# PORT: chr_support.c install_chr_support as chr_support_extension
"chr_support.c's registration table."
const chr_support_extension = (
    PL_extension("memberchk_eq", 2, pl_memberchk_eq_va, PL_FA_VARARGS),
    PL_extension("lookup_ht1", 4, pl_lookup_ht1_va, PL_FA_VARARGS)
)

# PORT: chr_support.c install_chr_support
# DIVERGES: binds the predicates into `m_` at `_EXT_CHR_SUPPORT_FIRST + k` (src/pl-ext.jl).
"Install the predicates of the foreign library chr_support in `m_` (chr_support.c)."
function install_chr_support(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m_::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(chr_support_extension)
        bindForeign!(
            gd, ld, m_, e.predicate_name, e.arity, _EXT_CHR_SUPPORT_FIRST + k, e.flags
        )
    end
    return nothing
end
