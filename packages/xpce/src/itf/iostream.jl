# UPSTREAM: swipl-devel packages/xpce/src/itf/iostream.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Reading and writing to objects is done using the `wchar' encoding of streams to fully support international character sets. To
# simplify the interface we will translate the size of the read and write requests to n/sizeof(wchar_t) and do the translation
# to/from the buffer here.
#
# The functions of `Sobjectfunctions` keep C's names and arguments: a `char *buf` is a vector of bytes (a view where C moves the
# pointer), `errno` is `Libc.errno()`. A stream calls them by the methods at the end of this part.

# PORT: iostream.c open_object
"The record of a stream over an object. (C: also `OpenObject`, its pointer.)"
mutable struct open_object <: AbstractSfilter
    object::PceAny                 # The client (opened) object
    point::Int                     # Current location
    encoding::IOENC                # used encoding
end

# PORT: iostream.c Sread_object
@pce function Sread_object(h::open_object, buf::AbstractVector{UInt8}, size::Int)::Int
    if isFreedObj(h.object)
        Libc.errno(Libc.EIO)
        return -1
    end

    if h.encoding == ENC_WCHAR
        advance = div(size, sizeof(Cwchar_t))
    elseif h.encoding == ENC_OCTET
        advance = size
    else
        @pceassert false
        Libc.errno(Libc.EIO)
        return -1
    end

    argv = PceAny[toInt(h.point), toInt(advance)]

    sub = getv(h.object, NAME_readAsFile, 2, argv)
    if sub !== nothing && instanceOfObject(sub, GD.ClassCharArray)
        s = CharArray(sub).data

        @pceassert s.s_size <= advance

        if h.encoding == ENC_WCHAR
            chread = stringToWcharBuffer(buf, s)
        else
            if isstrA(s)
                copyto!(buf, 1, s.s_textA, s.offset + 1, s.s_size)
            else
                Libc.errno(Libc.EIO)                       # C goes on: `chread` is set again below
            end
            chread = s.s_size
        end

        h.point += s.s_size
    else
        Libc.errno(Libc.EIO)
        chread = -1
    end

    return chread
end

# PORT: iostream.c Swrite_object
@pce function Swrite_object(h::open_object, buf::AbstractVector{UInt8}, size::Int)::Int
    s = PceString()
    where_ = toInt(h.point)

    if isFreedObj(h.object)
        Libc.errno(Libc.EIO)
        return -1
    end

    if h.encoding == ENC_WCHAR
        @pceassert size % sizeof(Cwchar_t) == 0
        advance = div(size, sizeof(Cwchar_t))

        str_set_wcharBuffer(s, buf, size)
    elseif h.encoding == ENC_OCTET
        advance = size
        str_set_n_ascii(s, size, buf)
    else
        @pceassert false
        Libc.errno(Libc.EIO)
        return -1
    end

    ca = StringToScratchCharArray(s)

    rval = sendPCE(h.object, NAME_writeAsFile, where_, ca)
    if rval
        h.point += advance
    end
    doneScratchCharArray(ca)

    if rval
        return size
    end

    Libc.errno(Libc.EIO)
    return -1
end

# PORT: iostream.c Sseek_object
"Note: pos is measured in bytes. If we use wchar encoding we must compensate for this."
@pce function Sseek_object(h::open_object, pos::Int, whence::Int)::Int
    usize = h.encoding == ENC_WCHAR ? sizeof(Cwchar_t) : 1

    pos = div(pos, usize)

    if isFreedObj(h.object)
        Libc.errno(Libc.EIO)
        return -1
    end

    if whence == SIO_SEEK_SET
        h.point = pos
    elseif whence == SIO_SEEK_CUR
        h.point += pos                                     # check for end!?
    elseif whence == SIO_SEEK_END
        size = if hasGetMethodObject(h.object, NAME_sizeAsFile)
            getPCE(h.object, NAME_sizeAsFile)
        else
            nothing
        end
        if size !== nothing
            h.point = valInt(size) - pos
        else
            Libc.errno(Libc.EPIPE)                         # better idea?
            return -1
        end
    else
        Libc.errno(Libc.EINVAL)
        return -1
    end

    return h.point * usize
end

# PORT: iostream.c Sclose_object
@pce function Sclose_object(h::open_object)::Int
    if isFreedObj(h.object)
        Libc.errno(Libc.EIO)
        return -1
    end

    delCodeReference(h.object)
    freeableObj(h.object)

    return 0
end

# PORT: iostream.c Sobjectfunctions as Sfilter_read
# (the four entries of the table are the four methods: C's `seek`, no `seek64`)
Sfilter_read(h::open_object, mem::Vector{UInt8}, from::Int, size::Int)::Int =
    Sread_object(h, view(mem, from:(from + size - 1)), size)
Sfilter_write(h::open_object, mem::Vector{UInt8}, from::Int, size::Int)::Int =
    Swrite_object(h, view(mem, from:(from + size - 1)), size)
Sfilter_seek_slots(::open_object)::Int = SSLOT_SEEK
function Sfilter_seek64(h::open_object, pos::Int64, whence::Int)::Tuple{Int64, Int}
    r = Sseek_object(h, pos, whence)
    return (r, r < 0 ? Libc.errno() : 0)
end
Sfilter_close(h::open_object)::Int = Sclose_object(h)

# PORT: iostream.c Sopen_object
"""
Note that files have their own open/close. In the old days that used stdio FILE*. Now that they both use IOSTREAM*, this should
be merged.
"""
@pce function Sopen_object(obj::PceAny, mode::String)::Union{Nothing, IOSTREAM}
    if instanceOfObject(obj, GD.ClassFile)
        f = FileObj(obj)
        name = getOsNameFile(f)

        s, err = Sopen_iri_or_file(nameToFN(name), mode)
        if s !== nothing
            if !occursin('b', mode)
                oldstat = f.status
                ofd = f.fd

                # HACKS
                f.status = mode[1] == 'r' ? NAME_read : NAME_write
                f.fd = s

                if mode[1] == 'r'
                    rc = doBOMFile(f)
                    if rc
                        setStreamEncodingSourceSink(SourceSink(obj), s)
                    end
                elseif mode[1] == 'w'
                    setStreamEncodingSourceSink(SourceSink(obj), s)
                    rc = doBOMFile(f)
                else
                    setStreamEncodingSourceSink(SourceSink(obj), s)
                    rc = false
                end

                s.newline = if f.newline_mode == NAME_posix
                    SIO_NL_POSIX
                elseif f.newline_mode == NAME_dos
                    SIO_NL_DOS
                else
                    SIO_NL_DETECT
                end

                f.fd = ofd
                f.status = oldstat
                if !rc
                    return nothing
                end
            end
            return s
        end

        Libc.errno(err)
        errorPce(
            obj, NAME_openFile, mode[1] == 'r' ? NAME_read : NAME_write,
            getOsErrorPce(GD.PCE)
        )

        return s
    elseif instanceOfObject(obj, GD.ClassRC) && GD.TheCallbackFunctions.rc_open !== nothing
        rc_open = GD.TheCallbackFunctions.rc_open
        setHostContext = GD.TheCallbackFunctions.setHostContext
        res = RC(obj)

        rc_class = notDefault(res.rc_class) ? strName(res.rc_class) : nothing

        if notNil(res.context) && setHostContext !== nothing
            savedcontext = callField(PceAny, setHostContext, res.context)

            s = callField(
                Union{Nothing, IOSTREAM}, rc_open, strName(res.name), rc_class, mode
            )
            callField(PceAny, setHostContext, savedcontext)
        else
            s = callField(
                Union{Nothing, IOSTREAM}, rc_open, strName(res.name), rc_class, mode
            )
        end

        if s === nothing
            errorPce(
                obj, NAME_openFile, mode[1] == 'r' ? NAME_read : NAME_write,
                getOsErrorPce(GD.PCE)
            )
        end

        return s
    else
        flags = SIO_TEXT | SIO_RECORDPOS

        if startswith(mode, 'r')
            flags |= SIO_INPUT
        elseif startswith(mode, 'w')
            flags |= SIO_OUTPUT
        else
            Libc.errno(Libc.EINVAL)
            return nothing
        end

        for c in SubString(mode, 2)
            if c == 'b'                                    # binary
                flags &= ~SIO_TEXT
            elseif c == 'r'                                # no record
                flags &= ~SIO_RECORDPOS
            else
                Libc.errno(Libc.EINVAL)
                return nothing
            end
        end

        h = open_object(obj, 0, ENC_UNKNOWN)
        addCodeReference(obj)

        stream = Snew(h, flags, Sfilterfunctions)

        if flags & SIO_TEXT != 0
            stream.encoding = ENC_WCHAR                    # see comment above
        else
            stream.encoding = ENC_OCTET
        end
        h.encoding = stream.encoding

        return stream
    end
end
