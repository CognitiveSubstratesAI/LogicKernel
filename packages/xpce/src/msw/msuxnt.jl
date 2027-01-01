# UPSTREAM: swipl-devel packages/xpce/src/msw/msuxnt.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2018, VU University Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# C's file is one line, `#include "uxnt.c"`: xpce has the kernel's Unix-on-NT layer compiled into it, statics included. Its port is
# LogicKernel's src/os/windows/uxnt.jl. The functions here are the same ones in the shape the files of xpce call them: a name is a
# `String` of UTF-8, the state and the calls of Windows are not arguments, and a failure is in `Libc.errno()`.
#
# XPCE.jl includes the file on Windows only; it loads on every system, and what only takes a name apart runs on every system. Loaded
# without LogicKernel there are the constants only, as in h/stream.jl. Written, not verified on the system itself.

@static if UNDER_KERNEL
    "The module that holds the port of uxnt.c."
    const uxnt = parentmodule(@__MODULE__)
    import ..XOS_TIME_CREATE,
        ..XOS_TIME_ACCESS, ..XOS_TIME_MODIFIED, .._XOS_FILE, .._XOS_DIR

    "The statics of xpce's own copy of uxnt.c."
    const S_msuxnt = uxnt.XosState()

    "`f(st)` with the `errno` it leaves in `st` put where C has it."
    function with_errno_msuxnt(f)
        st = S_msuxnt
        st.errno = 0
        r = f(st)
        st.errno != 0 && Libc.errno(st.errno)
        return r
    end
    utf8_msuxnt(s::String)::Vector{UInt8} = Vector{UInt8}(codeunits(s))
    text_msuxnt(b::Union{Nothing, Vector{UInt8}})::Union{Nothing, String} =
        b === nothing ? nothing : String(copy(b))

    # ── names ───────────────────────────────────────────────────────────────────────────────────────────

    _xos_home()::String =
        text_msuxnt(with_errno_msuxnt(st -> uxnt._xos_home(st, uxnt.xos_win32())))
    _xos_is_absolute_filename(spec::String)::Bool =
        uxnt._xos_is_absolute_filename(utf8_msuxnt(spec))
    _xos_canonical_filename(spec::String, len::Int=PATH_MAX)::Union{Nothing, String} =
        text_msuxnt(
            with_errno_msuxnt(
                st -> uxnt._xos_canonical_filename(st, utf8_msuxnt(spec), len)
            )
        )
    _xos_canonical_filenameW(spec::Vector{Cwchar_t}, len::Int)::Union{Nothing, String} =
        text_msuxnt(
            with_errno_msuxnt(
                st -> uxnt._xos_canonical_filenameW(st, Vector{UInt16}(spec), len)
            )
        )
    _xos_os_filename(cname::String, len::Int=PATH_MAX)::Union{Nothing, String} =
        text_msuxnt(
            with_errno_msuxnt(st -> uxnt._xos_os_filename(st, utf8_msuxnt(cname), len))
        )
    _xos_limited_os_filename(spec::String, len::Int)::Union{Nothing, String} =
        text_msuxnt(
            with_errno_msuxnt(
                st -> uxnt._xos_limited_os_filename(st, utf8_msuxnt(spec), len)
            )
        )
    function _xos_long_file_nameW(
        file::Vector{Cwchar_t}, len::Int
    )::Union{Nothing, Vector{Cwchar_t}}
        r = with_errno_msuxnt() do st
            uxnt._xos_long_file_nameW(st, uxnt.xos_win32(), Vector{UInt16}(file), len)
        end
        return r === nothing ? nothing : Vector{Cwchar_t}(r)
    end

    # ── files and directories ───────────────────────────────────────────────────────────────────────────

    "C's status of the call: an error (-1) counts as true."
    _xos_same_file(p1::String, p2::String)::Bool = with_errno_msuxnt() do st
        uxnt._xos_same_file(st, uxnt.xos_win32(), utf8_msuxnt(p1), utf8_msuxnt(p2)) != 0
    end
    _xos_exists(path::String, flags::Int)::Bool = with_errno_msuxnt() do st
        uxnt._xos_exists(st, uxnt.xos_win32(), utf8_msuxnt(path), flags) == 1
    end
    _xos_access(path::String, mode::Int)::Int = with_errno_msuxnt() do st
        uxnt._xos_access(st, uxnt.xos_win32(), utf8_msuxnt(path), mode)
    end
    _xos_open(path::String, access::Int, mode::Int)::Int = with_errno_msuxnt() do st
        uxnt._xos_open(st, uxnt.xos_win32(), utf8_msuxnt(path), access, mode)
    end
    _xos_remove(path::String)::Int = with_errno_msuxnt() do st
        uxnt._xos_remove(st, uxnt.xos_win32(), utf8_msuxnt(path))
    end
    _xos_rename(old::String, new::String)::Int = with_errno_msuxnt() do st
        uxnt._xos_rename(st, uxnt.xos_win32(), utf8_msuxnt(old), utf8_msuxnt(new))
    end
    _xos_chdir(path::String)::Int = with_errno_msuxnt() do st
        uxnt._xos_chdir(st, uxnt.xos_win32(), utf8_msuxnt(path))
    end
    _xos_mkdir(path::String, mode::Int)::Int = with_errno_msuxnt() do st
        uxnt._xos_mkdir(st, uxnt.xos_win32(), utf8_msuxnt(path), mode)
    end
    _xos_rmdir(path::String)::Int = with_errno_msuxnt() do st
        uxnt._xos_rmdir(st, uxnt.xos_win32(), utf8_msuxnt(path))
    end
    _xos_getcwd(len::Int)::Union{Nothing, String} =
        text_msuxnt(with_errno_msuxnt(st -> uxnt._xos_getcwd(st, uxnt.xos_win32(), len)))
    "The size of the file goes into `sizep`; 0 or -1."
    function _xos_file_size(path::String, sizep::Ref)::Int
        rc, size = with_errno_msuxnt(
            st -> uxnt._xos_file_size(st, uxnt.xos_win32(), utf8_msuxnt(path))
        )
        rc == 0 && (sizep[] = size)
        return rc
    end
    "The time `which` (XOS_TIME_*) of the file goes into `tp`; 0 or -1."
    function _xos_get_file_time(name::String, which::Int, tp::Ref{Float64})::Int
        rc, time = with_errno_msuxnt(
            st -> uxnt._xos_get_file_time(st, uxnt.xos_win32(), utf8_msuxnt(name), which)
        )
        rc == 0 && (tp[] = time)
        return rc
    end
else
    # swipl-devel src/os/windows/uxnt.h:138-140, 194-195 @ af9e2e7ed0be
    const XOS_TIME_CREATE = 1
    const XOS_TIME_ACCESS = 2
    const XOS_TIME_MODIFIED = 3
    const _XOS_FILE = 1
    const _XOS_DIR = 2
end
