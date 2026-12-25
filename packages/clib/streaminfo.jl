# UPSTREAM: swipl-devel packages/clib/streaminfo.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13CSTRI (packages/clib/streaminfo.c): the foreign half of library(streaminfo), `$stream_info/2`, registered by
# `install_streaminfo` when `use_foreign_library(foreign(streaminfo))` runs (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) the predicate uses the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (2) the library is reached by the static-extension route, not by a shared object.

# PORT: streaminfo.c print_byte
"Write the byte `value` to `out`: itself when printable or white space, else as `\\\\uXXXX` (streaminfo.c)."
function print_byte(out::IOSTREAM, value::Int)::Int
    # if ( isgraph(value) || isspace(value) )
    if ccall(:isgraph, Cint, (Cint,), value) != 0 ||
        ccall(:isspace, Cint, (Cint,), value) != 0
        Sfprintf(out, "%c", Int64(value))
    else
        Sfprintf(out, "\\\\u%04x", Int64(value))
    end

    return 0
end

# PORT: streaminfo.c print_buffer
# DIVERGES: the data is the `len` bytes of `s.mem` from the index `first`, read as they are written (upstream
# passes a `char*` into the buffer).
"Dump `len` bytes of the buffer of `s` to `out`, a run of more than ten 0-bytes as its count (streaminfo.c)."
function print_buffer(out::IOSTREAM, s::IOSTREAM, first::Int, len::Int)::Int
    Sfprintf(out, "----------------\n")
    i = 0
    while i < len
        if s.mem[first + i] == 0x00
            zeros = 0
            while i + zeros < len && s.mem[first + i + zeros] == 0x00
                zeros += 1
            end
            if zeros > 10
                Sfprintf(out, "<%zd 0-bytes>", Int64(zeros))
            end
            i += zeros
        else
            print_byte(out, Int(s.mem[first + i]))
        end
        i += 1
    end
    if s.mem[first + len - 1] != UInt8('\n')
        Sfprintf(out, "\n")
    end
    Sfprintf(out, "----------------\n")

    return 0
end

# PORT: streaminfo.c stream_info as pl_stream_info2_va
# (PL_register_foreign("$stream_info", 2, stream_info, 0))
# DIVERGES: (1) varargs.
"`\$stream_info(+To, +Stream)`: write the buffered data of `Stream` to the stream `To` (streaminfo.c)."
function pl_stream_info2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    to = PL__t0
    stream = PL__t0 + 1
    s = nothing
    rc = false

    out = PL_get_stream_handle(ld, to)
    if out === nothing
        pl_error(ld, CLIB_ERR_ARGTYPE, 1, to, "stream"; pred="stream_info", arity=2)
    else
        s = PL_get_stream_handle(ld, stream)
        if s === nothing
            pl_error(ld, CLIB_ERR_ARGTYPE, 2, stream, "stream"; pred="stream_info", arity=2)
        else
            rc = true
            if (s.flags & SIO_INPUT) != 0
                if s.buffer != 0
                    if s.bufp > s.buffer
                        Sfprintf(out, "Processed input:\n")
                        print_buffer(out, s, s.buffer, s.bufp - s.buffer)
                    end

                    if s.bufp < s.limitp
                        Sfprintf(out, "Unprocessed input:\n")
                        print_buffer(out, s, s.bufp, s.limitp - s.bufp)
                    end
                end
            elseif (s.flags & SIO_OUTPUT) != 0
                if s.buffer != 0
                    if s.bufp > s.buffer
                        Sfprintf(out, "Buffered output:\n")
                        print_buffer(out, s, s.buffer, s.bufp - s.buffer)
                    end

                    if s.bufp < s.limitp
                        Sfprintf(out, "Possibly sent output (or junk):\n")
                        print_buffer(out, s, s.bufp, s.limitp - s.bufp)
                    end
                end
            end
        end
    end

    # finish:
    if out !== nothing
        rc = rc && PL_release_stream(ld, out)
    end
    if s !== nothing
        rc = rc && PL_release_stream(ld, s)
    end

    return rc ? FTRUE : FFALSE
end

# PORT: streaminfo.c install_streaminfo as clib_streaminfo_extension
"streaminfo.c's registration table (`install_streaminfo`'s `PL_register_foreign` call)."
const clib_streaminfo_extension = (
    PL_extension("\$stream_info", 2, pl_stream_info2_va, PL_FA_VARARGS),
)

# PORT: streaminfo.c install_streaminfo
# DIVERGES: (2) as `install_unix` (packages/clib/unix.jl).
"Register the predicate of library(streaminfo) in the module `m` (streaminfo.c `install_streaminfo`)."
function install_streaminfo(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_streaminfo_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_STREAMINFO_FIRST + k, e.flags
        )
    end
    return nothing
end
