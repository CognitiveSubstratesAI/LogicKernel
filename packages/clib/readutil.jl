# UPSTREAM: swipl-devel packages/clib/readutil.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2005-2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CREAD (packages/clib/readutil.c): the foreign half of library(readutil) (module `read_util`):
# read_line_to_codes/2,3 and read_stream_to_codes/2,3, registered by `install_readutil` when the library's
# `link_foreign` runs `use_foreign_library(foreign(readutil))`, so its Prolog fallback clauses are not asserted.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (2) the library is reached by the static-extension route, not by a shared object;
#   (3) `tail == 0` (no tail argument) is the term reference 0, as upstream; the 1024-byte C buffer is a byte
#       vector flushed at the same lengths.

const READUTIL_BUFSIZE = 1024                                     # #define BUFSIZE 1024
const READUTIL_UCFLAGS = Int(REP_UTF8) | PL_CODE_LIST             # #define UCFLAGS (REP_UTF8|PL_CODE_LIST)

# PORT: readutil.c read_line_to_codes3
# DIVERGES: (3); `ATOM_end_of_file` is made where it is used.
"Read a line from `stream` as the difference list `codes`-`tail`; `tail` 0 drops the newline (readutil.c)."
function read_line_to_codes3(
    ld::PL_local_data{T}, stream::term_t, codes::term_t, tail::term_t
)::Bool where {T}
    buf = UInt8[]
    diff = PL_new_term_refs(ld, 2)
    cl = diff
    rc = false

    PL_unify(ld, codes, cl) || return false
    s = PL_get_stream(ld, stream, SIO_INPUT)
    s === nothing && return false

    while true
        c = Sgetcode(s)

        if c == -1                                                # EOF
            if Sferror(s) != 0 || PL_exception(ld, 0) != 0
                break                                             # error
            end

            if tail == 0 && isempty(buf)
                rc = PL_unify_atom(ld, codes, mk_sym(T, :end_of_file))
                break
            end
            if PL_unify_chars(ld, cl, READUTIL_UCFLAGS, length(buf), buf) &&
                (tail == 0 || PL_unify_nil(ld, tail))
                rc = true
            end
            break
        end

        if length(buf) + 8 >= READUTIL_BUFSIZE                    # UTF-8 <= 6 bytes
            cr = buf[end] == UInt8('\r')                          # keep \r: may be discarded (SYNC: 10.1.21)

            cr && pop!(buf)
            if !PL_unify_chars(
                ld, diff, PL_DIFF_LIST | READUTIL_UCFLAGS, length(buf), buf
            ) || !PL_put_term(ld, cl, diff + 1)
                break
            end
            empty!(buf)
            cr && push!(buf, UInt8('\r'))
        end

        utf8_put_char(buf, c)
        if c == Int('\n')
            if tail != 0
                rc =
                    PL_unify_chars(
                        ld, diff, PL_DIFF_LIST | READUTIL_UCFLAGS, length(buf), buf
                    ) && PL_unify(ld, diff + 1, tail)
            else
                pop!(buf)
                if !isempty(buf) && buf[end] == UInt8('\r')
                    pop!(buf)
                end
                rc = PL_unify_chars(ld, cl, READUTIL_UCFLAGS, length(buf), buf)
            end
            break
        end
    end

    PL_release_stream(ld, s)                                      # out:
    return rc
end

# PORT: readutil.c read_line_to_codes2
"`read_line_to_codes(+Stream, -Codes)` (readutil.c)."
read_line_to_codes2(ld::PL_local_data, stream::term_t, codes::term_t)::Bool =
    read_line_to_codes3(ld, stream, codes, 0)

# PORT: readutil.c read_stream_to_codes3
# DIVERGES: (3).
"Read the rest of `stream` as the difference list `codes`-`tail`; `tail` 0 closes the list (readutil.c)."
function read_stream_to_codes3(
    ld::PL_local_data{T}, stream::term_t, codes::term_t, tail::term_t
)::Bool where {T}
    buf = UInt8[]
    diff = PL_new_term_refs(ld, 2)
    cl = diff

    PL_unify(ld, codes, cl) || return false
    s = PL_get_stream(ld, stream, SIO_INPUT)
    s === nothing && return false

    while true
        c = Sgetcode(s)

        if c == -1                                                # EOF
            PL_release_stream(ld, s) || return false              # error
            PL_exception(ld, 0) != 0 && return false

            if tail != 0
                return PL_unify_chars(
                    ld, diff, PL_DIFF_LIST | READUTIL_UCFLAGS, length(buf), buf
                ) && PL_unify(ld, diff + 1, tail)
            else
                return PL_unify_chars(ld, cl, READUTIL_UCFLAGS, length(buf), buf)
            end
        end

        if length(buf) + 7 >= READUTIL_BUFSIZE
            if !PL_unify_chars(
                ld, diff, PL_DIFF_LIST | READUTIL_UCFLAGS, length(buf), buf
            ) || !PL_put_term(ld, cl, diff + 1)
                PL_release_stream(ld, s)
                return false
            end
            empty!(buf)
        end

        utf8_put_char(buf, c)
    end
end

# PORT: readutil.c read_stream_to_codes2
"`read_stream_to_codes(+Stream, -Codes)` (readutil.c)."
read_stream_to_codes2(ld::PL_local_data, stream::term_t, codes::term_t)::Bool =
    read_stream_to_codes3(ld, stream, codes, 0)

# ORIGINAL (S13CREAD): the `PL_FA_VARARGS` entries of the four functions above, DIVERGES (1).
"`read_line_to_codes/3` as registered."
function pl_read_line_to_codes3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_line_to_codes3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

"`read_line_to_codes/2` as registered."
function pl_read_line_to_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_line_to_codes2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

"`read_stream_to_codes/3` as registered."
function pl_read_stream_to_codes3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_stream_to_codes3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

"`read_stream_to_codes/2` as registered."
function pl_read_stream_to_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_stream_to_codes2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: readutil.c install_readutil as clib_readutil_extension
# (the registration table, in upstream's order)
# DIVERGES: (1); (2) a table of the static-extension route (src/pl-ext.jl), bound on demand.
"readutil.c's registration table (`install_readutil`'s `PL_register_foreign` calls)."
const clib_readutil_extension = (
    PL_extension("read_line_to_codes", 3, pl_read_line_to_codes3_va, PL_FA_VARARGS),
    PL_extension("read_line_to_codes", 2, pl_read_line_to_codes2_va, PL_FA_VARARGS),
    PL_extension("read_stream_to_codes", 3, pl_read_stream_to_codes3_va, PL_FA_VARARGS),
    PL_extension("read_stream_to_codes", 2, pl_read_stream_to_codes2_va, PL_FA_VARARGS)
)

# PORT: readutil.c install_readutil
# DIVERGES: (2) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_READUTIL_FIRST + k`), by `bindForeign!`, where upstream calls `PL_register_foreign`.
"Register the predicates of library(readutil) in the module `m` (readutil.c `install_readutil`)."
function install_readutil(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_readutil_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_READUTIL_FIRST + k, e.flags)
    end
    return nothing
end
