# UPSTREAM: swipl-devel packages/utf8proc/uniname4pl.c @ a110320c7181
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
#
# S13UNI: the foreign library `uniname4pl` (library(uniname)), all of uniname4pl.c.
# DIVERGES (named once here): (1) the engine is an argument (`ld`, `gd`); (2) bound at `_EXT_UNINAME4PL_FIRST + k`
# (src/pl-ext.jl).

const NAME_BUF = 256

# PORT: uniname4pl.c unify_name
"Unify `t` with the atom of the UTF-8 bytes `s[1:len]`."
function unify_name(
    ld::PL_local_data{T}, t::term_t, s::Vector{UInt8}, len::Int
)::Bool where {T}
    return PL_unify_chars(ld, t, PL_ATOM | Int(REP_UTF8), len, s)
end

# PORT: uniname4pl.c pl_unicode_name as pl_unicode_name2_va
# SYNC: 10.1.21 8fca2af
# DIVERGES: (1); the enumeration record is a pool record of the local data (`ld.uniname_iters`) and its index the redo
# context, so there is no `PL_resource_error("memory")` of a failed `malloc`.
"`unicode_name(?CodePoint, ?Name)` (uniname4pl.c)."
function pl_unicode_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    code = PL__t0
    name = PL__t0 + 1
    buf = Vector{UInt8}(undef, NAME_BUF)
    pool = ld.uniname_iters

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_CUTTED
        free_foreign_state!(pool, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    if ctl == FRG_FIRST_CALL
        if PL_is_integer(ld, code)
            cp = PL_get_integer_ex(ld, code)
            cp === nothing && return FFALSE
            (cp < 0 || cp > 0x10FFFF) && return FFALSE
            n = uniname_get(UInt32(cp), buf, length(buf))
            n == 0 && return FFALSE
            return unify_name(ld, name, buf, n) ? FTRUE : FFALSE
        end

        if !PL_is_variable(ld, name)
            s = PL_get_nchars(
                ld,
                name,
                UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | REP_UTF8 | CVT_EXCEPTION)
            )
            s === nothing && return FFALSE
            any(iszero, view(s[2], 1:s[1])) && return FFALSE     # strlen(s) != len
            found = uniname_lookup(s[2])
            found === nothing && return FFALSE
            return PL_unify_integer(ld, code, Int(found)) ? FTRUE : FFALSE
        end

        i = alloc_foreign_state!(pool)
        uniname_iter_init(pool.states[i])
    else
        i = PL_foreign_context_address(PL__ctx)
    end

    it = pool.states[i]
    while true                                  # redo:
        next = uniname_iter_next(it, buf, length(buf))
        if next === nothing
            free_foreign_state!(pool, i)
            return FFALSE
        end
        cp_, n = next
        fid = PL_open_foreign_frame(ld)
        if PL_unify_integer(ld, code, Int(cp_)) && unify_name(ld, name, buf, n)
            PL_close_foreign_frame(ld, fid)
            return PL_retry_address(i)
        end
        PL_discard_foreign_frame(ld, fid)       # undo, try next cp
    end
end

# ORIGINAL: the `PL_register_foreign` call of `install_uniname4pl`, as a table.
"uniname4pl.c's registration table."
const uniname4pl_extension = (
    PL_extension(
        "unicode_name", 2, pl_unicode_name2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
)

# PORT: uniname4pl.c install_uniname4pl
# DIVERGES: (2).
"Register `unicode_name/2` in the module `m`."
function install_uniname4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(uniname4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_UNINAME4PL_FIRST + k, e.flags
        )
    end
    return nothing
end
