# UPSTREAM: swipl-devel packages/xpce/src/unx/stream.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class stream, the super class of process and socket: decoding of the input, its records, encoded output. Written for a build
# with sockets or processes (HAVE_SOCKET, HAVE_WINSOCK, HAVE_FORK); every platform of XPCE has one of them. The bytes go
# through the ws_ functions of the window system (sdl/sdlstream.jl); a block of bytes is a Vector{UInt8} and a length.

# PORT: stream.c OsError as OsError_stream
OsError_stream()::Name = getOsErrorPce(GD.PCE)

# PORT: stream.c StreamError
StreamError()::Name = Sys.iswindows() ? SockError() : OsError_stream()

# PORT: stream.c initialiseStream
@pce function initialiseStream(
    s::Stream, rfd::PceInt, wfd::PceInt, input::Code, sep::PceAny
)::status
    s.rdfd = s.wrfd = -1
    s.ws_ref = nothing
    s.input_buffer = nothing
    s.input_allocated = s.input_p = 0
    s.input_pending = nothing
    s.input_pending_len = 0

    isDefault(rfd) && (rfd = NIL)
    isDefault(wfd) && (wfd = NIL)
    isDefault(input) && (input = NIL)
    isDefault(sep) && (sep = newObject(GD.ClassRegex, CtoName("\n")))

    notNil(rfd) && (s.rdfd = valInt(rfd))
    notNil(wfd) && (s.wrfd = valInt(wfd))

    @assign s input_message input
    @assign s encoding getClassVariableValueObject(s, NAME_encoding)
    recordSeparatorStream(s, sep)

    return SUCCEED
end

# PORT: stream.c unlinkStream
@pce function unlinkStream(s::Stream)::status
    return closeStream(s)
end

# ── open/close ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: stream.c closeStream
@pce function closeStream(s::Stream)::status
    closeOutputStream(s)
    closeInputStream(s)

    ws_close_stream(s)

    return SUCCEED
end

# PORT: stream.c closeInputStream
@pce function closeInputStream(s::Stream)::status
    if s.rdfd >= 0
        @DEBUG NAME_stream Cprintf("%s: Closing input\n", pp(s))

        ws_close_input_stream(s)
        s.rdfd = -1

        if s.input_buffer !== nothing
            s.input_buffer = nothing
        end
        s.input_allocated = s.input_p = 0
        if s.input_pending !== nothing
            s.input_pending = nothing
        end
        s.input_pending_len = 0
    end

    return SUCCEED
end

# PORT: stream.c closeOutputStream
@pce function closeOutputStream(s::Stream)::status
    if s.wrfd >= 0
        input_too = s.wrfd == s.rdfd

        @DEBUG NAME_stream Cprintf("%s: Closing output\n", pp(s))

        ws_close_output_stream(s)
        s.wrfd = -1
        input_too && closeInputStream(s)
    end

    return SUCCEED
end

# PORT: stream.c inputStream
@pce function inputStream(s::Stream, fd::PceInt)::status
    if notDefault(fd)
        if isNil(fd)
            closeInputStream(s)
        else
            s.rdfd = valInt(fd)                 # Unix only!
        end
    end

    # if notNil(s.input_message)
    ws_input_stream(s)

    return SUCCEED
end

# ── handle input ────────────────────────────────────────────────────────────────────────────────────────

# PORT: stream.c BLOCKSIZE
# SYNC 11.0.4: a193944c8
const BLOCKSIZE = 4096                          # >= PIPE_READ_CHUNK of sdl/sdlinput.h
# PORT: stream.c ALLOCSIZE as ALLOCSIZE_stream
const ALLOCSIZE_stream = 1024
# PORT: stream.c MAX_PENDING
const MAX_PENDING = 16                          # >= longest incomplete sequence

# PORT: stream.c Round as Round_stream
@inline Round_stream(n::Int, r::Int)::Int = (n + r - 1) & ~(r - 1)

# PORT: stream.c stream_encoding
@pce function stream_encoding(s::Stream)::IOENC
    enc = name_to_encoding(s.encoding)

    return enc == ENC_UNKNOWN ? ENC_UTF8 : enc
end

# PORT: stream.c complete_prefix
"""
Length of the prefix of `data[1:len]` that holds only complete characters for `enc`. The remainder is kept until more data
arrives.
"""
@pce function complete_prefix(enc::IOENC, data::Vector{UInt8}, len::Int)::Int
    if enc == ENC_UTF8
        i = len

        back = 1
        while i > 0 && back <= 4
            c = data[i]
            i -= 1

            if (c & 0xc0) != 0x80               # not a continuation byte
                need =
                    if c >= 0xf0 && c < 0xf8
                        4
                    elseif c >= 0xe0 && c < 0xf0
                        3
                    elseif c >= 0xc0 && c < 0xe0
                        2
                    else
                        1
                    end

                return back < need ? i : len
            end
            back += 1
        end

        return len
    elseif enc == ENC_UTF16BE || enc == ENC_UTF16LE
        n = len & ~1

        if n >= 2
            u = if enc == ENC_UTF16BE
                (Int(data[n - 1]) << 8) | Int(data[n])
            else
                (Int(data[n]) << 8) | Int(data[n - 1])
            end
            if u >= 0xd800 && u <= 0xdbff       # high surrogate
                n -= 2
            end
        end

        return n
    elseif enc == ENC_ANSI
        state = zeros(UInt8, 128)               # at least a mbstate_t
        i = 0

        while i < len
            rc = GC.@preserve data @ccall mbrlen(
                pointer(data, i + 1)::Ptr{UInt8}, (len - i)::Csize_t, state::Ptr{UInt8}
            )::Csize_t

            rc == -2 % Csize_t && return i
            if rc == -1 % Csize_t || rc == 0
                fill!(state, 0x00)
                i += 1
            else
                i += Int(rc)
            end
        end

        return len
    else
        return len
    end
end

# PORT: stream.c add_char_stream
@pce function add_char_stream(s::Stream, c::Int)::Nothing
    if s.input_p >= s.input_allocated
        s.input_allocated = Round_stream(s.input_p + 1, ALLOCSIZE_stream)
        old = s.input_buffer
        s.input_buffer = resize!(old === nothing ? charW[] : old, s.input_allocated)
    end

    s.input_p += 1
    s.input_buffer[s.input_p] = c % charW
end

# PORT: stream.c add_data_stream
"""
Decode `data[1:len]` using the stream's encoding and add it to the input buffer. An incomplete multibyte sequence at the end
is saved in input_pending and prepended to the next block.
"""
@pce function add_data_stream(s::Stream, data::Vector{UInt8}, len::Int)::Nothing
    enc = stream_encoding(s)
    bytes = data
    size = len

    if s.input_pending_len > 0
        size = s.input_pending_len + len
        bytes = UInt8[
            view(s.input_pending, 1:s.input_pending_len)
            view(data, 1:len)
        ]
        s.input_pending_len = 0
    end

    n = complete_prefix(enc, bytes, size)
    if size - n > MAX_PENDING
        n = size
    end
    if n < size
        if s.input_pending === nothing
            s.input_pending = Vector{UInt8}(undef, MAX_PENDING)
        end
        copyto!(s.input_pending, 1, bytes, n + 1, size - n)
        s.input_pending_len = size - n
    end

    if enc == ENC_OCTET || enc == ENC_ISO_LATIN_1
        for i in 1:n
            add_char_stream(s, Int(bytes[i]))
        end
    elseif n > 0
        fd = Sopen_string(bytes, n, "r")

        if fd !== nothing
            fd.encoding = enc
            while (c = Sgetcode(fd)) != -1      # EOF
                add_char_stream(s, c)
            end
            Sclose(fd)
        end
    end
end

# PORT: stream.c write_char
@pce function write_char(c::Int)::Nothing
    if c < 32 || (c >= 127 && c < 128 + 32)
        if c == Int('\t')
            prt = "\\t"
        elseif c == Int('\r')
            prt = "\\r"
        elseif c == Int('\n')
            prt = "\\n"
        elseif c == Int('\b')
            prt = "\\b"
        else
            prt = "<$c>"
        end

        Cprintf("%s", prt)
    else
        Cputchar(c)
    end
end

# PORT: stream.c write_buffer as write_buffer_stream
"Prints `size` characters of `buf` from position `from` (C: a pointer into the buffer)."
@pce function write_buffer_stream(
    buf::Union{Nothing, Vector{charW}}, from::Int, size::Int
)::Nothing
    if size > 50
        write_buffer_stream(buf, from, 25)
        Cprintf(" ... ")
        write_buffer_stream(buf, from + size - 25, 25)
    else
        for n in 0:(size - 1)
            write_char(Int(buf[from + n]))
        end
    end
end

# PORT: stream.c str_set_input_stream
"Makes `str` the first `len` characters of the input buffer (no copy)."
@pce function str_set_input_stream(str::PceString, s::Stream, len::Int)::Nothing
    str_inithdr(str, true)
    str.s_size = len
    str.s_textW = s.input_buffer
    str.offset = 0
end

# PORT: stream.c dispatch_stream
@pce function dispatch_stream(s::Stream, size::Int, discard::Bool)::Nothing
    q = PceString()

    @pceassert size <= s.input_p

    mark = markAnswerStack()
    str_set_input_stream(q, s, size)
    str = instance(StringToString(q))
    if discard
        s.input_buffer = nothing
        s.input_allocated = s.input_p = 0
    else
        copyto!(s.input_buffer, 1, s.input_buffer, size + 1, s.input_p - size)
        s.input_p -= size
    end

    @DEBUG NAME_input begin
        Cprintf("Sending: %d characters, %s", size, pp(str))
        Cprintf("\n\tLeft: %d characters, `", s.input_p)
        write_buffer_stream(s.input_buffer, 1, s.input_p)
        Cprintf("'\n")
    end

    if notNil(s.input_message)
        addCodeReference(s)
        @pceassert isProperObject(s)
        forwardReceiverCodev(s.input_message, s, 1, PceAny[str])
        @pceassert isProperObject(s)
        delCodeReference(s)
    end

    rewindAnswerStack(mark, NIL)
end

# PORT: stream.c dispatch_input_stream
@pce function dispatch_input_stream(s::Stream)::Nothing
    while !onFlag(s, F_FREED | F_FREEING) && s.input_buffer !== nothing && s.input_p > 0
        if isNil(s.record_separator)
            dispatch_stream(s, s.input_p, true)

            return nothing
        end

        if isInteger(s.record_separator)
            bsize = valInt(s.record_separator)

            if bsize <= s.input_p
                dispatch_stream(s, bsize, false)
                continue
            end

            return nothing
        end

        if instanceOfObject(s.record_separator, GD.ClassRegex)
            re = PceRegex(s.record_separator)
            str = PceString()

            str_set_input_stream(str, s, s.input_p)
            if search_string_regex(re, str)
                size = valInt(getRegisterEndRegex(s.record_separator, ZERO))

                dispatch_stream(s, size, false)
                continue
            end
        end

        return nothing
    end
end

# PORT: stream.c handleInputStream
@pce function handleInputStream(s::Stream)::status
    buf = Vector{UInt8}(undef, BLOCKSIZE)

    onFlag(s, F_FREED | F_FREEING) && return FAIL

    n = ws_read_stream_data(s, buf, BLOCKSIZE, DEFAULT)
    if n > 0
        here = s.input_p

        add_data_stream(s, buf, n)

        @DEBUG NAME_input begin
            Cprintf("Read (%d bytes, %d chars): `", n, s.input_p - here)
            write_buffer_stream(s.input_buffer, here + 1, s.input_p - here)
            Cprintf("'\n")
        end

        notNil(s.input_message) && dispatch_input_stream(s)
    elseif n != -2                              # Win 9x errornous WSAEWOULDBLOCK
        @DEBUG NAME_stream begin
            if n < 0
                Cprintf("Read failed: %s\n", strName(StreamError()))
            else
                Cprintf("%s: Got 0 characters: EOF\n", pp(s))
            end
        end
        sendPCE(s, NAME_closeInput)
        sendPCE(s, NAME_endOfFile)
    end

    return SUCCEED
end

# ── output handling ─────────────────────────────────────────────────────────────────────────────────────

# PORT: stream.c writeStringStream
"""
Write `str` to `s`. The Prolog stream layer encodes the text into a memory buffer that is written in one go. Doing the I/O
ourselves keeps I/O errors xpce errors rather than Prolog stream errors.
"""
@pce function writeStringStream(s::Stream, str::PceString)::status
    enc = stream_encoding(s)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    size = Ref(0)
    rc = SUCCEED

    s.wrfd < 0 && return errorPce(s, NAME_notOpen)
    str.s_size == 0 && return SUCCEED
    if isstrA(str) && (enc == ENC_OCTET || enc == ENC_ISO_LATIN_1)
        text = str.s_textA[(str.offset + 1):(str.offset + str.s_size)]
        return ws_write_stream_data(s, text, str.s_size)
    end

    fd = Sopenmem(buf, size, "wb")
    fd === nothing && return errorPce(s, NAME_ioError, OsError_stream())
    fd.encoding = enc

    for i in 0:(str.s_size - 1)
        c = Int(str_fetch(str, i))

        if Scanrepresent(c, fd) < 0
            rc = errorPce(s, NAME_representation, NAME_encoding)
            break
        end
        Sputcode(c, fd)
    end

    if Sclose(fd) < 0 && rc
        rc = errorPce(s, NAME_ioError, OsError_stream())
    end
    if rc
        rc = ws_write_stream_data(s, buf[], size[])
    end

    return rc
end

# PORT: stream.c appendStream
@pce function appendStream(s::Stream, data::CharArray)::status
    return writeStringStream(s, data.data)
end

# PORT: stream.c newlineStream
@pce function newlineStream(s::Stream)::status
    str = PceString()

    str_set_n_ascii(str, 1, "\n")
    return writeStringStream(s, str)
end

# PORT: stream.c appendLineStream
@pce function appendLineStream(s::Stream, data::CharArray)::status
    if !appendStream(s, data) || !newlineStream(s)
        return FAIL
    end

    return SUCCEED
end

# PORT: stream.c formatStream
@pce function formatStream(
    s::Stream, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    tmp = PceString()

    str_writefv(tmp, fmt, argc, argv)
    rc = writeStringStream(s, tmp)
    str_unalloc(tmp)

    return rc
end

# PORT: stream.c waitStream
@pce function waitStream(s::Stream)::status
    while s.rdfd >= 0
        dispatchDisplayManager(TheDisplayManager(), DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# ── input handling ──────────────────────────────────────────────────────────────────────────────────────

# PORT: stream.c getReadLineStream
@pce function getReadLineStream(s::Stream, timeout::Num)::Union{Nothing, StringObj}
    if isNum(timeout)
        v = valNum(timeout)

        v < 0.0 && return NIL

        epoch = Int(mclock())
        tmo = unsafe_trunc(Int, v * 1000.0)
        use_timeout = true
    else
        use_timeout = false
        epoch = tmo = 0
    end

    while s.rdfd >= 0
        if s.input_buffer !== nothing
            @DEBUG NAME_stream Cprintf("Scanning %d chars\n", s.input_p)
            q = s.input_buffer
            for len in 1:(s.input_p)
                if q[len] == charW('\n')
                    str = PceString()

                    str_set_input_stream(str, s, len)
                    rval = StringToString(str)
                    copyto!(q, 1, q, len + 1, s.input_p - len)
                    s.input_p -= len

                    return rval
                end
            end
            @DEBUG NAME_stream Cprintf("No newline, reading\n")
        end

        if use_timeout
            now = Int(mclock())

            now - epoch > tmo && return NIL
            left = tmo - (now - epoch)
        else
            left = 0
        end

        if !ws_dispatch(nothing, use_timeout ? toNum(left / 1000.0) : NIL)
            return NIL
        end
    end

    return nothing
end

# PORT: stream.c endOfFileStream
@pce function endOfFileStream(s::Stream)::status
    @DEBUG NAME_stream Cprintf("Stream %s: end of output\n", pp(s))

    return SUCCEED
end

# PORT: stream.c recordSeparatorStream
@pce function recordSeparatorStream(s::Stream, re::PceAny)::status
    if s.record_separator != re
        if isInteger(re) && valInt(re) > STR_MAX_SIZE
            return errorPce(s, NAME_maxRecordSize, toInt(STR_MAX_SIZE))
        end

        @assign s record_separator re

        instanceOfObject(re, GD.ClassRegex) && compileRegex(re, ON)

        dispatch_input_stream(s)                # handle possible pending data
    end

    return SUCCEED
end

# PORT: stream.c inputMessageStream
@pce function inputMessageStream(s::Stream, msg::Code)::status
    if s.input_message != msg
        old = s.input_message

        @assign s input_message msg
        if isNil(old) && notNil(msg)
            ws_input_stream(s)
        elseif notNil(old) && isNil(msg)
            ws_no_input_stream(s)
        end
    end

    return SUCCEED
end

# ── as file ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: stream.c writeAsFileStream
@pce function writeAsFileStream(s::Stream, where_::PceInt, txt::CharArray)::status
    notDefault(where_) && return errorPce(s, NAME_cannotSeekNonFile)

    return appendStream(s, txt)
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# PORT: stream.c T_format as T_format_stream
const T_format_stream = ["format=char_array", "argument=any ..."]
# PORT: stream.c T_initialise as T_initialise_stream
const T_initialise_stream = [
    "rfd=[int]", "wfd=[int]", "input_message=[code]", "record_separator=[regex|int]"
]
# PORT: stream.c T_writeAsFile as T_writeAsFile_stream
const T_writeAsFile_stream = ["at=[int]", "text=char_array"]

# PORT: stream.c var_stream
const var_stream = vardecl[
    SV(
        NAME_inputMessage, "code*", IV_GET | IV_STORE, inputMessageStream,
        NAME_input, "Forwarded on input from the stream"
    ),
    SV(
        NAME_recordSeparator, "regex|int*", IV_GET | IV_STORE, recordSeparatorStream,
        NAME_input, "Regex that describes the record separator"
    ),
    IV(
        NAME_encoding, "{octet,ascii,iso_latin_1,text,utf8,unicode_be,unicode_le}", IV_BOTH,
        NAME_encoding, "Encoding of the byte stream"
    ),
    IV(NAME_wrfd, "alien:int", IV_NONE, NAME_internal, "File-handle to write to stream"),
    IV(NAME_rdfd, "alien:int", IV_NONE, NAME_internal, "File-handle to read from stream"),
    IV(
        NAME_rdstream, "alien:FILE *", IV_NONE, NAME_internal, "Stream used for <-read_line"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "Window system synchronisation"),
    IV(
        NAME_inputBuffer, "alien:charW *", IV_NONE,
        NAME_internal, "Buffer for collecting decoded input"
    ),
    IV(
        NAME_inputAllocated, "alien:int", IV_NONE,
        NAME_internal, "Allocated size of input_buffer"
    ),
    IV(
        NAME_inputP, "alien:int", IV_NONE,
        NAME_internal, "Number of characters in input_buffer"
    ),
    IV(
        NAME_inputPending, "alien:unsigned char *", IV_NONE,
        NAME_internal, "Incomplete multibyte sequence"
    ),
    IV(
        NAME_inputPendingLen, "alien:int", IV_NONE,
        NAME_internal, "Number of bytes in input_pending"
    )
]

# PORT: stream.c send_stream
const send_stream = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_stream, initialiseStream, DEFAULT, "Create stream"
    ),
    SM(NAME_unlink, 0, nothing, unlinkStream, DEFAULT, "Cleanup stream"),
    SM(NAME_wait, 0, nothing, waitStream, NAME_control, "Wait for the complete output"),
    SM(
        NAME_endOfFile, 0, nothing, endOfFileStream,
        NAME_input, "Send when end-of-file is reached"
    ),
    SM(
        NAME_closeInput, 0, nothing, closeInputStream,
        NAME_open, "Close input section of stream"
    ),
    SM(
        NAME_closeOutput, 0, nothing, closeOutputStream,
        NAME_open, "Close output section of stream"
    ),
    SM(
        NAME_input, 1, "fd=[int]*", inputStream,
        NAME_open, "Enable input from file-descriptor"
    ),
    SM(NAME_append, 1, "data=char_array", appendStream, NAME_output, "Send data to stream"),
    SM(
        NAME_appendLine, 1, "data=char_array", appendLineStream,
        NAME_output, "->append and ->newline"
    ),
    SM(
        NAME_format, 2, T_format_stream, formatStream,
        NAME_output, "Format arguments and send to stream"
    ),
    SM(
        NAME_newline, 0, nothing, newlineStream,
        NAME_output, "Send a newline to the stream"
    ),
    SM(
        NAME_writeAsFile, 2, T_writeAsFile_stream, writeAsFileStream,
        NAME_stream, "Allow pce_open(Socket, append, Stream)"
    )
]

# PORT: stream.c get_stream
const get_stream = getdecl[
    GM(
    NAME_readLine, 1, "string*", "timeout=[num]", getReadLineStream,
    NAME_input, "Read line with optional timeout (seconds)"
),
]

# PORT: stream.c rc_stream
const rc_stream = classvardecl[
    RC(NAME_encoding, nothing, "utf8", "Default encoding of the byte stream"),
]

# PORT: stream.c stream_decls
const stream_decls = ClassDecl(var_stream, send_stream, get_stream, rc_stream, 0, nothing)

# PORT: stream.c makeClassStream
@pce function makeClassStream(class::Class)::status
    return declareClass(class, stream_decls)
end
