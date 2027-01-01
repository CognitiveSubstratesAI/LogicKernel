# UPSTREAM: swipl-devel packages/xpce/src/itf/srcsink.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: srcsink.c initialiseSourceSink
@pce function initialiseSourceSink(ss::SourceSink)::status
    val = PceCValue()

    if hostQuery(HOST_ENCODING, val)
        enc = IOENC(val.integer)
        @assign ss encoding encoding_to_name(enc)       # never NULL
    end
    obtainClassVariablesObject(ss)

    return SUCCEED
end

# PORT: srcsink.c getConvertSourceSink
@pce function getConvertSourceSink(class::Class, name::Name)::PceAny
    return answerObject(GD.ClassFile, name)
end

# PORT: srcsink.c encodingSourceSink
@pce function encodingSourceSink(ss::SourceSink, encoding::Name)::status
    ss.encoding = encoding

    return SUCCEED
end

# PORT: srcsink.c encname
struct encname
    name::Name
    code::IOENC
end

# PORT: srcsink.c enc_names
const enc_names = encname[
    encname(NAME_octet, ENC_OCTET),
    encname(NAME_ascii, ENC_ASCII),
    encname(NAME_iso_latin_1, ENC_ISO_LATIN_1),
    encname(NAME_text, ENC_ANSI),
    encname(NAME_utf8, ENC_UTF8),
    encname(NAME_unicodeBe, ENC_UTF16BE),
    encname(NAME_unicodeLe, ENC_UTF16LE),
    encname(NAME_wchar, ENC_WCHAR)
]

# PORT: srcsink.c encoding_to_name
function encoding_to_name(enc::IOENC)::Name
    for en in enc_names
        if en.code == enc
            return en.name
        end
    end

    return Name(NIL)
end

# PORT: srcsink.c name_to_encoding
@pce function name_to_encoding(name::Name)::IOENC
    for en in enc_names
        if en.name == name
            return en.code
        end
    end

    return ENC_UNKNOWN
end

# PORT: srcsink.c setStreamEncodingSourceSink
@pce function setStreamEncodingSourceSink(ss::SourceSink, fd::IOSTREAM)::status
    enc = name_to_encoding(ss.encoding)

    if enc == ENC_UNKNOWN
        return errorPce(ss, NAME_unknownEncoding, ss.encoding)
    end

    fd.encoding = enc
    return SUCCEED
end

# ── generic actions ─────────────────────────────────────────────────────────────────────────────────────

# PORT: srcsink.c getContentsSourceSink
@pce function getContentsSourceSink(
    ss::SourceSink, from::PceInt, len::PceInt
)::Union{Nothing, StringObj}
    mode = ss.encoding == NAME_octet ? "rbr" : "rr"
    fd = Sopen_object(ss, mode)

    if fd !== nothing
        size = Int(Ssize(fd))
        s = PceString()

        isDefault(from) && (from = ZERO)

        if from != ZERO
            pos = Sseek(fd, valInt(from), 0)            # SIO_SEEK_SET

            if pos != -1
                size -= pos
            end
        end

        if notDefault(len)
            size = min(valInt(len), size)
        end

        if size > STR_MAX_SIZE
            errorPce(ss, NAME_stringTooLong, toInt(size))
            return nothing
        end

        if ss.encoding == NAME_octet || ss.encoding == NAME_iso_latin_1
            str_inithdr(s, false)
            # DIVERGES: a stream of unknown size (Ssize() is -1, class audio_stream): C hands -1 to str_alloc() and Sfread(), which reads
            # until the stream reports its error.  A Julia vector cannot be made so: the bytes are read first, up to the end or the
            # error, and their number is the size; checkErrorSourceSink() then answers as in C.
            unknown = charA[]
            if size < 0
                while (c = Sgetc(fd)) != EOF
                    push!(unknown, c % charA)
                end
            end
            s.s_size = size < 0 ? length(unknown) : size
            str_alloc(s)

            size < 0 ? copyto!(s.s_textA, unknown) : Sfread(s.s_textA, 1, size, fd)
            ok = checkErrorSourceSink(ss, fd)
            Sclose(fd)

            if ok
                str::StringObj = answerObject(GD.ClassString)

                str_unalloc(str.data)
                assignString(str.data, s)

                return str
            else
                str_unalloc(s)
                return nothing
            end
        else
            n = 0

            str_inithdr(s, false)
            s.s_size = 256
            str_settext(s, zeros(charA, s.s_size))

            setStreamEncodingSourceSink(ss, fd)

            while n < size && (c = Sgetcode(fd)) != EOF
                if c > 0xff && !s.s_iswide
                    w = zeros(charW, s.s_size)
                    f = s.s_textA
                    for i in 1:n
                        w[i] = f[i]
                    end

                    s.s_iswide = true
                    str_settext(s, w)
                end
                if n >= s.s_size
                    s.s_size *= 2

                    if isstrA(s)
                        resize!(s.s_textA, s.s_size)
                    else
                        resize!(s.s_textW, s.s_size)
                    end
                end
                if isstrA(s)
                    s.s_textA[n + 1] = c
                else
                    s.s_textW[n + 1] = c
                end
                n += 1
            end

            ok = checkErrorSourceSink(ss, fd)
            Sclose(fd)
            s.s_size = n

            return ok ? StringToString(s) : nothing
        end
    end

    return nothing
end

# ── util ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: srcsink.c checkErrorSourceSink
@pce function checkErrorSourceSink(ss::SourceSink, fd::IOSTREAM)::status
    if Sferror(fd) != 0
        return errorPce(ss, NAME_ioError, getOsErrorPce(GD.PCE))
    end

    return SUCCEED
end

# ── object loading saving ───────────────────────────────────────────────────────────────────────────────

# PORT: srcsink.c checkObjectSourceSink
@pce function checkObjectSourceSink(ss::SourceSink)::status
    fd = Sopen_object(ss, "rbr")
    if fd !== nothing
        rval = checkObjectMagic(fd)

        Sclose(fd)

        return rval
    end

    return FAIL
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# PORT: srcsink.c T_writeAsFile as T_writeAsFile_srcsink
const T_writeAsFile_srcsink = ["at=[int]", "text=char_array"]
# PORT: srcsink.c T_readAsFile as T_readAsFile_srcsink
const T_readAsFile_srcsink = ["from=int", "size=int"]
# PORT: srcsink.c T_contents as T_contents_srcsink
const T_contents_srcsink = ["from=[int]", "size=[int]"]

# PORT: srcsink.c var_source_sink
const var_source_sink = vardecl[SV(
    NAME_encoding, "{octet,ascii,iso_latin_1,text,utf8,unicode_be,unicode_le,wchar}",
    IV_GET | IV_STORE, encodingSourceSink,
    NAME_encoding, "Encoding of the data-source"
),]

# PORT: srcsink.c send_source_sink
const send_source_sink = senddecl[
    SM(
        NAME_initialise, 0, nothing, initialiseSourceSink,
        DEFAULT, "Initialise abstract class"
    ),
    SM(
        NAME_truncateAsFile, 0, nothing, virtualObject,
        NAME_stream, "Truncate object (virtual method)"
    ),
    SM(
        NAME_writeAsFile, 2, T_writeAsFile_srcsink, virtualObject2,
        NAME_stream, "Write data to object (virtual method)"
    ),
    SM(
        NAME_closeAsFile, 0, nothing, succeedObject,
        NAME_stream, "pce_open/3 stream for writing is closed (virtual method)"
    ),
    SM(
        NAME_access, 1, "mode={read,write,append,execute}", virtualObject1,
        NAME_test, "Test if resource has access (virtual method)"
    ),
    SM(
        NAME_checkObject, 0, nothing, checkObjectSourceSink,
        NAME_file, "Test if file contains a saved PCE object"
    )
]

# PORT: srcsink.c get_source_sink
const get_source_sink = getdecl[
    GM(
        NAME_convert, 1, "file", "path=name", getConvertSourceSink,
        DEFAULT, "Convert name to file"
    ),
    GM(
        NAME_readAsFile, 2, "string", T_readAsFile_srcsink, getVirtualObject2,
        NAME_stream, "Read data from object (virtual method)"
    ),
    GM(
        NAME_sizeAsFile, 0, "characters=int", nothing, getVirtualObject,
        NAME_stream, "Get current size (virtual method)"
    ),
    GM(
        NAME_contents, 2, "string", T_contents_srcsink, getContentsSourceSink,
        NAME_read, "New string holding text (from, length)"
    ),
    GM(
        NAME_object, 0, "object=any|function", nothing, getObjectSourceSink,
        NAME_file, "Reload object created with ->save_in_file"
    )
]

# PORT: srcsink.c rc_source_sink
const rc_source_sink = classvardecl[RC(NAME_encoding, nothing, "iso_latin_1", nothing),]

# PORT: srcsink.c source_sink_decls
const source_sink_decls = ClassDecl(
    var_source_sink, send_source_sink, get_source_sink, rc_source_sink, 0, nothing
)

# PORT: srcsink.c makeClassSourceSink
@pce function makeClassSourceSink(class::Class)::status
    return declareClass(class, source_sink_decls)
end
