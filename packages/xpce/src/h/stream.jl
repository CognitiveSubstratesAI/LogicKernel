# ORIGINAL: xpce's kernel.h includes SWI-Stream.h, whose port is LogicKernel's src/os/pl-stream.jl: this file takes what xpce
# uses of it into XPCE. Loaded alone (packages/xpce/test) there is no kernel and no stream: then only the types and constants are
# here, with the header's values, and a call of a stream function names a function that does not exist.

@static if UNDER_KERNEL
    import ..IOSTREAM, ..EOF
    import ..IOENC, ..ENC_UNKNOWN, ..ENC_OCTET, ..ENC_ASCII, ..ENC_ISO_LATIN_1, ..ENC_ANSI,
        ..ENC_UTF8, ..ENC_UTF16BE, ..ENC_UTF16LE
    import ..ENC_WCHAR, ..SIO_BOM, ..SIO_NL_POSIX, ..SIO_NL_DOS, ..SIO_NL_DETECT
    import ..SIO_FBUF, ..SIO_LBUF, ..SIO_NBUF, ..SIO_ISATTY, ..Ssetttysize, ..Sfputs
    import ..Sgetc, ..Sfgets, ..Sungetc, ..Sgetcode, ..Speekcode, ..Sgetw
    import ..Sputc, ..Sputcode, ..Sputw, ..Sfread, ..Sfwrite, ..Scanrepresent
    import ..Sflush, ..Sfeof, ..Sferror, ..Sclose, ..Sfileno, ..Stell, ..Sseek, ..Stell64,
        ..Sseek64, ..Ssize, ..ScheckBOM, ..SwriteBOM
    import ..Sfdopen, ..Sopen_pipe, ..Sopen_string, ..Sopenmem
    import ..GLOBAL_LD, ..Sopen_file
    import ..SIO_TEXT, ..SIO_RECORDPOS, ..SIO_INPUT, ..SIO_OUTPUT, ..SIO_SEEK_SET,
        ..SIO_SEEK_CUR, ..SIO_SEEK_END
    # upstream's IOFUNCTIONS of a stream over something of xpce: the methods of the record's own type
    import ..Snew, ..Sfilterfunctions, ..AbstractSfilter, ..SSLOT_SEEK
    import ..Sfilter_read, ..Sfilter_write, ..Sfilter_close, ..Sfilter_control,
        ..Sfilter_seek_slots, ..Sfilter_seek64
    import ..Sopen_iri_or_file as kernel_open_iri_or_file

    "C's two arguments: upstream's function finds the engine itself (`GET_LD`). A thread without an engine has no hook for an IRI."
    function Sopen_iri_or_file(
        path::String, how::String
    )::Tuple{Union{Nothing, IOSTREAM}, Int}
        ld = GLOBAL_LD()
        return if ld === nothing
            Sopen_file(path, how)
        else
            # the term type of the engine is known only here: a barrier, as `S__engine` (src/os/pl-stream.jl) has them
            Base.invokelatest(
                kernel_open_iri_or_file, ld, path, how
            )::Tuple{Union{Nothing, IOSTREAM}, Int}
        end
    end
else
    abstract type IOSTREAM end
    abstract type AbstractSfilter end
    const SSLOT_SEEK = 1
    const EOF = -1
    const SIO_FBUF = UInt32(1) << 0
    const SIO_LBUF = UInt32(1) << 1
    const SIO_NBUF = UInt32(1) << 2
    const SIO_INPUT = UInt32(1) << 6
    const SIO_OUTPUT = UInt32(1) << 7
    const SIO_RECORDPOS = UInt32(1) << 11
    const SIO_TEXT = UInt32(1) << 15
    const SIO_ISATTY = UInt32(1) << 21
    const SIO_BOM = UInt32(1) << 30
    const SIO_NL_POSIX = 0
    const SIO_NL_DOS = 1
    const SIO_NL_DETECT = 3
    const SIO_SEEK_SET = 0
    const SIO_SEEK_CUR = 1
    const SIO_SEEK_END = 2
    @enum IOENC::UInt8 begin
        ENC_UNKNOWN = 0
        ENC_OCTET
        ENC_ASCII
        ENC_ISO_LATIN_1
        ENC_ANSI
        ENC_UTF8
        ENC_UTF16BE
        ENC_UTF16LE
        ENC_WCHAR
    end
end
