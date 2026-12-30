# UPSTREAM: swipl-devel packages/xpce/src/itf/asfile.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Thread objects as SWI-Prolog streams. This module is used by the Prolog interface through pce_open/3. It should be merged with
# iostream.c, which defines almost the same, providing XPCE with uniform access to a variety of objects.
#
# A `char *buf` with its size is a vector of bytes (a view where C moves the pointer) and the size; `errno` is `Libc.errno()`.

# PORT: asfile.c pce_file_handle
mutable struct pce_file_handle
    magic::Int                     # PCE_IO_MAGIC
    object::PceAny                 # object `file-i-fied'
    point::Int                     # current position
    flags::Int                     # general flags field
    encoding::IOENC                # Stream encoding used
    my_flags::Int                  # private flags
end
# PORT: asfile.c PceFileHandle
const PceFileHandle = pce_file_handle

# PORT: asfile.c PCE_IO_MAGIC
const PCE_IO_MAGIC = 0x72eb9ace % Int
# PORT: asfile.c MY_ISSTREAM
const MY_ISSTREAM = 0x0001         # data a a byte-stream

# Open flags recognised:
#
#   PCE_RDONLY      Reading only
#   PCE_WRONLY      Writing only
#   PCE_RDWR        Reading and writing
#   PCE_APPEND      Keep appending
#   PCE_TRUNC       Tuncate object prior to writing

"The variables of asfile.c."
mutable struct asfile_state
    handles::Vector{Union{Nothing, PceFileHandle}}     # array of handles
    max_handles::Int               # # handles allocated
end
const S_asfile = asfile_state([], 0)

# PORT: asfile.c allocFileHandle
"A free handle, from 0 (C's failure for want of memory does not occur)."
@pce function allocFileHandle()::Int
    S = S_asfile

    for handle in 0:(S.max_handles - 1)
        if S.handles[handle + 1] === nothing
            return handle
        end
    end

    n = S.max_handles == 0 ? 16 : S.max_handles * 2
    rval = S.max_handles

    append!(S.handles, fill(nothing, n - S.max_handles))
    S.max_handles = n

    return rval
end

# PORT: asfile.c pceOpen_nolock
@pce function pceOpen_nolock(
    obj::PceAny, flags::Int, encoding::Union{Nothing, Ref{IOENC}}
)::Int
    handle = allocFileHandle()

    if handle < 0
        return handle
    end

    if !isProperObject(obj)
        Libc.errno(Libc.EINVAL)
        return -1
    end

    if flags & PCE_WRONLY != 0
        if !hasSendMethodObject(obj, NAME_writeAsFile)
            Libc.errno(Libc.EACCES)
            return -1
        end

        if flags & PCE_TRUNC != 0
            if !hasSendMethodObject(obj, NAME_truncateAsFile) ||
                !sendPCE(obj, NAME_truncateAsFile)
                Libc.errno(Libc.EACCES)
                return -1
            end
        end
    end
    if flags & PCE_RDONLY != 0
        if !hasGetMethodObject(obj, NAME_readAsFile)
            Libc.errno(Libc.EACCES)
            return -1
        end
    end

    addRefObj(obj)                 # so existence check is safe
    h = pce_file_handle(0, obj, 0, flags, ENC_UNKNOWN, 0)

    if instanceOfObject(obj, GD.ClassStream) || (
        instanceOfObject(obj, GD.ClassSourceSink) &&
        SourceSink(obj).encoding == NAME_octet
    )
        h.my_flags |= MY_ISSTREAM
        h.encoding = ENC_OCTET
    else
        h.encoding = ENC_WCHAR
    end

    S_asfile.handles[handle + 1] = h
    h.magic = PCE_IO_MAGIC

    if encoding !== nothing
        encoding[] = h.encoding
    end

    return handle
end

# PORT: asfile.c pceOpen
@pce function pceOpen(obj::PceAny, flags::Int, encoding::Union{Nothing, Ref{IOENC}})::Int
    pceMTLock()
    rc = pceOpen_nolock(obj, flags, encoding)
    pceMTUnlock()

    return rc
end

# PORT: asfile.c pceClose_nolock
@pce function pceClose_nolock(handle::Int)::Int
    S = S_asfile
    h = 0 <= handle < S.max_handles ? S.handles[handle + 1] : nothing

    if h !== nothing
        if h.flags & (PCE_RDWR | PCE_WRONLY) != 0 &&       # tell the end of the data
            !isFreedObj(h.object) &&
            hasSendMethodObject(h.object, NAME_closeAsFile)
            sendPCE(h.object, NAME_closeAsFile)
        end
        delRefObject(NIL, h.object)                        # handles deferred unalloc()
        h.magic = 0
        S.handles[handle + 1] = nothing

        return 0
    end

    Libc.errno(Libc.EBADF)
    return -1
end

# PORT: asfile.c pceClose
@pce function pceClose(handle::Int)::Int
    pceMTLock()
    rc = pceClose_nolock(handle)
    pceMTUnlock()

    return rc
end

# PORT: asfile.c findHandle
@pce function findHandle(handle::Int)::Union{Nothing, PceFileHandle}
    if 0 <= handle < S_asfile.max_handles
        h = S_asfile.handles[handle + 1]
        if h !== nothing && h.magic == PCE_IO_MAGIC
            return h
        end
    end

    Libc.errno(Libc.EBADF)
    return nothing
end

# PORT: asfile.c pceWrite_nolock
@pce function pceWrite_nolock(handle::Int, buf::AbstractVector{UInt8}, size::Int)::Int
    h = findHandle(handle)
    if h === nothing
        return -1
    end

    if h.flags & (PCE_RDWR | PCE_WRONLY) != 0
        s = PceString()
        where_::PceAny = h.flags & PCE_APPEND != 0 ? DEFAULT : toInt(h.point)

        if isFreedObj(h.object)
            Libc.errno(Libc.EIO)
            return -1
        end

        if h.my_flags & MY_ISSTREAM != 0
            str_set_n_ascii(s, size, buf)
        else
            @pceassert size % sizeof(Cwchar_t) == 0
            str_set_wcharBuffer(s, buf, size)
        end

        ca = StringToScratchCharArray(s)

        rval = sendPCE(h.object, NAME_writeAsFile, where_, ca)
        if rval
            h.point += h.my_flags & MY_ISSTREAM != 0 ? size : div(size, sizeof(Cwchar_t))
        end
        doneScratchCharArray(ca)

        if rval
            return size
        end

        Libc.errno(Libc.EIO)
        return -1
    else
        Libc.errno(Libc.EBADF)
        return -1
    end
end

# PORT: asfile.c pceWrite
@pce function pceWrite(handle::Int, buf::AbstractVector{UInt8}, size::Int)::Int
    pceMTLock()
    rc = pceWrite_nolock(handle, buf, size)
    pceMTUnlock()

    return rc
end

# PORT: asfile.c pceSeek_nolock
"""
Note: pos is measured in bytes. If we use wchar encoding we must compensate for this. (Upstream divides by the size of a
wide character in every encoding, and `sizeof` makes it an unsigned division: a negative offset becomes a large number of
which the product below restores the low bits.)
"""
@pce function pceSeek_nolock(handle::Int, offset::Int, whence::Int)::Int
    offset = div(offset % UInt, sizeof(Cwchar_t) % UInt) % Int

    h = findHandle(handle)
    if h !== nothing
        if isFreedObj(h.object)
            Libc.errno(Libc.EIO)
            return -1
        end

        if whence == PCE_SEEK_SET
            h.point = offset
        elseif whence == PCE_SEEK_CUR
            h.point += offset
        elseif whence == PCE_SEEK_END
            size = if hasGetMethodObject(h.object, NAME_sizeAsFile)
                getPCE(h.object, NAME_sizeAsFile)
            else
                nothing
            end
            if size !== nothing
                h.point = valInt(size) - offset
            else
                Libc.errno(Libc.EPIPE)                     # better idea?
                return -1
            end
        else
            Libc.errno(Libc.EINVAL)
            return -1
        end
        return h.point * sizeof(Cwchar_t)
    else
        Libc.errno(Libc.EBADF)
        return -1
    end
end

# PORT: asfile.c pceSeek
@pce function pceSeek(handle::Int, offset::Int, whence::Int)::Int
    pceMTLock()
    rc = pceSeek_nolock(handle, offset, whence)
    pceMTUnlock()

    return rc
end

# PORT: asfile.c pceRead_nolock
"See also Sread_object()."
@pce function pceRead_nolock(handle::Int, buf::AbstractVector{UInt8}, size::Int)::Int
    h = findHandle(handle)
    if h === nothing
        return -1
    end

    if h.flags & (PCE_RDWR | PCE_RDONLY) != 0
        if isFreedObj(h.object)
            Libc.errno(Libc.EIO)
            return -1
        end

        argv = PceAny[toInt(h.point), toInt(div(size, sizeof(Cwchar_t)))]

        sub = getv(h.object, NAME_readAsFile, 2, argv)
        if sub !== nothing && instanceOfObject(sub, GD.ClassCharArray)
            s = CharArray(sub).data

            @pceassert s.s_size <= div(size, sizeof(Cwchar_t))

            chread = stringToWcharBuffer(buf, s)
            h.point += s.s_size
        else
            Libc.errno(Libc.EIO)
            chread = -1
        end

        return chread
    else
        Libc.errno(Libc.EBADF)
        return -1
    end
end

# PORT: asfile.c pceRead
@pce function pceRead(handle::Int, buf::AbstractVector{UInt8}, size::Int)::Int
    pceMTLock()
    rc = pceRead_nolock(handle, buf, size)
    pceMTUnlock()

    return rc
end

# PORT: asfile.c pceControl_nolock
"`closure` is an encoding, the argument of the only command."
@pce function pceControl_nolock(
    handle::Int, cmd::Int, closure::Union{Nothing, Ref{IOENC}}
)::Int
    h = findHandle(handle)
    if h === nothing
        return -1
    end

    if cmd == PCE_SETENCODING
        if h.my_flags & MY_ISSTREAM != 0
            return 0
        end
    end

    Libc.errno(Libc.EPERM)
    return -1
end

# PORT: asfile.c pceControl
@pce function pceControl(handle::Int, cmd::Int, closure::Union{Nothing, Ref{IOENC}})::Int
    pceMTLock()
    rc = pceControl_nolock(handle, cmd, closure)
    pceMTUnlock()

    return rc
end

# PORT: asfile.c pceOsError
@pce function pceOsError()::String
    return strName(getOsErrorPce(GD.PCE))
end
