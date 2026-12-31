# UPSTREAM: swipl-devel packages/xpce/src/h/unix.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: unix.h IsDirSep
@inline IsDirSep(c::Integer)::Bool =
    c == UInt8('/') || (Sys.iswindows() && c == UInt8('\\'))

# PORT: unix.h ABSTRACT_STREAM
@ABSTRACT struct ABSTRACT_STREAM
    input_message::Code            # Message forwarded on input
    record_separator::PceAny       # Separate input records
    encoding::Name                 # Encoding of the byte stream
    wrfd::Int                      # FD to write to process
    rdfd::Int                      # FD to read from process
    rdstream::Union{Nothing, Libc.FILE} # Stream to read from process
    ws_ref::WsRef                  # Window System Handle
    input_buffer::Union{Nothing, Vector{charW}} # Decoded input
    input_allocated::Int           # Allocated size of buffer
    input_p::Int                   # Characters in input buffer
    input_pending::Union{Nothing, Vector{UInt8}} # Incomplete multibyte sequence
    input_pending_len::Int         # Bytes in input_pending
end

# PORT: unix.h fileobj as FileObj
@NewClass struct FileObj
    ABSTRACT_SOURCE_SINK
    name::Name                     # name of the file
    path::Name                     # full path-name of the file
    kind::Name                     # {text,binary}
    status::Name                   # current open mode
    filter::Name                   # I/O filter used
    bom::BoolObj                   # Use/has BOM marker?
    newline_mode::Name             # Newline mode {dos,posix}
    fd::Union{Nothing, IOSTREAM}   # file descriptor
end

# PORT: unix.h rc as RC
@NewClass struct RC
    ABSTRACT_SOURCE_SINK
    name::Name                     # name of the resource
    rc_class::Name                 # class of the resource
    context::PceAny                # Module info
end
RC(n, t, d, s) = classvarRC(n, t, d, s)        # a class variable row, C's macro of the same name (kernel.h)

# PORT: unix.h directory as Directory
@NewClass struct Directory
    name::Name                     # name of directory
    path::Name                     # full path name
    modified::Int                  # time stamp (was: time_t)
end

# PORT: unix.h stream as Stream
@NewClass struct Stream
    ABSTRACT_STREAM
end

# PORT: unix.h process as Process
@NewClass struct Process
    ABSTRACT_STREAM
    name::CharArray                # name of command ran
    arguments::PceVector           # vector of arguments
    status::Name                   # status of process
    code::PceAny                   # Signal/exit status
    use_tty::BoolObj               # use a tty?
    tty::Name                      # Pseudo tty used
    terminate_message::Code        # message forwarded o terminate
    pid::PceInt                    # Process id
    directory::Directory           # Initial working dir
    environment::Sheet             # Child environment
end

# PORT: unix.h socketobj as Socket
@NewClass struct Socket
    ABSTRACT_STREAM
    address::PceAny                # Address for the socket
    domain::Name                   # {unix,inet}
    status::Name                   # status of socket
    accept_message::Code           # message forwarded on accept
    clients::Chain                 # Chain of accepted sockets
    master::Socket                 # Master socket (listen)
    authority::FileObj             # Authority-file
end
