# UPSTREAM: swipl-devel packages/nlp/pl-isub.c @ b8570e776407
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2015, VU University Amsterdam
#
# S13NLP: the foreign library isub, `'$isub'/5`. All of pl-isub.c.
# DIVERGES (the file): `FAST_SIZE` and its stack buffers have no Julia form (a text is a vector the GC owns); `wcsdup` does
# not fail.

# PORT: pl-isub.c get_chars
# DIVERGES: returns the NUL-terminated wide characters, or `nothing` where upstream returns FALSE; as `wcscpy`,
# the text ends at its first NUL.
"The text of `t` as NUL-terminated wide characters; `nothing` with the error raised (pl-isub.c)."
function get_chars(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt32}} where {T}
    s = PL_get_wchars(ld, t, CVT_ATOMIC | CVT_LIST | CVT_EXCEPTION)
    s === nothing && return nothing
    n = something(findfirst(iszero, s), length(s) + 1) - 1
    sb = Vector{UInt32}(undef, n + 1)
    copyto!(sb, 1, s, 1, n)
    sb[n + 1] = 0
    return sb
end

# PORT: pl-isub.c isub_interrupted
# SYNC: 10.1.21 f162d40
"Run the pending signals' handlers: did one raise an exception (pl-isub.c)."
isub_interrupted(ld::PL_local_data)::Bool = PL_handle_signals(ld) < 0

# PORT: pl-isub.c pl_isub as pl_isub5_va
# (PL_register_foreign("$isub", 5, pl_isub, 0))
# SYNC: 10.1.21 f162d40
# DIVERGES: varargs.
"`'\$isub'(+Text1, +Text2, -Similarity, +Options, +SubstringThreshold)` (pl-isub.c)."
function pl_isub5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t1 = PL__t0
    t2 = PL__t0 + 1
    tsim = PL__t0 + 2
    toptions = PL__t0 + 3
    tsubstring_threshold = PL__t0 + 4

    s1 = get_chars(ld, t1)
    s1 === nothing && return FFALSE
    s2 = get_chars(ld, t2)
    s2 === nothing && return FFALSE
    substring_threshold = PL_get_integer_ex(ld, tsubstring_threshold)
    substring_threshold === nothing && return FFALSE
    options = PL_get_integer_ex(ld, toptions)
    options === nothing && return FFALSE

    sim = isub_score_inplace(
        s1, s2, options, substring_threshold, Base.Fix1(isub_interrupted, ld)
    )
    ld.exception_term != 0 && return FFALSE                 # PL_exception(0)
    return PL_unify_float(ld, tsim, sim) ? FTRUE : FFALSE
end

# PORT: pl-isub.c install_isub as nlp_isub_extension
"pl-isub.c's registration table."
const nlp_isub_extension = (PL_extension("\$isub", 5, pl_isub5_va, PL_FA_VARARGS),)

# PORT: pl-isub.c install_isub
# DIVERGES: binds the predicate into `m` at `_EXT_ISUB_FIRST + k` (src/pl-ext.jl).
"Register the predicate of pl-isub.c in the module `m` (pl-isub.c `install_isub`)."
function install_isub(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(nlp_isub_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_ISUB_FIRST + k, e.flags)
    end
    return nothing
end
