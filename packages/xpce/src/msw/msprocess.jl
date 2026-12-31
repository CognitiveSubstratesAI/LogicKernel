# UPSTREAM: swipl-devel packages/xpce/src/msw/msprocess.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# XPCE.jl includes the file on Windows only; it loads on every system, openProcess() excepted, whose name unx/process.jl defines
# elsewhere. Written, not verified on the system itself. The C types of the functions called are those of the headers msw/headers.jl
# names: CreateProcessW() processthreadsapi.h:289, CreatePipe() namedpipeapi.h:22, SetHandleInformation() handleapi.h:28.
# PIPE_SIZE is that of txt/terminal_8.jl: both C files define it as 8192.

# PORT: msprocess.c APIError
APIError() = WinStrError(Libc.GetLastError())

# PORT: msprocess.c getEnvironmentSizeProcess
@pce function getEnvironmentSizeProcess(p::Process)::Int
    size = 0

    isNil(p.environment) && return 0

    @for_cell cell p.environment.attributes begin
        a = Attribute(cell.value)

        size += valInt(getSizeCharArray(a.name)) + valInt(getSizeCharArray(a.value)) + 2
    end

    return size + 1
end

# PORT: msprocess.c createWin32EnvironmentBlock
# SYNC 11.0.4: 446494ce0 (the name)
"""
Create a Win32 environment block as requested by the Win32 API. This is rather different from the Unix version, which expects a
char** ending with a NULL pointer. Win32 is a char * holding name=value fields, separated by '\\0'. The last is terminated by a
secondary '\\0'.
"""
@pce function createWin32EnvironmentBlock(p::Process)::Union{Nothing, Vector{UInt8}}
    if notNil(p.environment)
        buf = sizehint!(UInt8[], getEnvironmentSizeProcess(p))

        @for_cell cell p.environment.attributes begin
            a = Attribute(cell.value)

            append!(buf, codeunits(something(toCharp(a.name), "")))
            push!(buf, UInt8('='))
            append!(buf, codeunits(something(toCharp(a.value), "")))
            push!(buf, 0x00)
        end

        push!(buf, 0x00)
        return buf
    end

    return nothing
end

# PORT: msprocess.c os_file_nameW
# SYNC 11.0.4: 463ab338b
"""
The text of `ca` as an OS file name: wide, with backslashes and with a 0 at its end. `nothing` if it does not fit C's buffer of `size`
characters.
"""
@pce function os_file_nameW(ca::CharArray, size::Int)::Union{Nothing, Vector{Cwchar_t}}
    len = Ref(0)
    s = charArrayToWC(ca, len)

    len[] + 1 > size && return nothing
    buf = zeros(Cwchar_t, len[] + 1)
    for i in 1:len[]
        buf[i] = s[i] == Cwchar_t('/') ? Cwchar_t('\\') : s[i]
    end

    return buf
end

# PORT: msprocess.c command_line
# SYNC 11.0.4: a193944c8 463ab338b
"""
Build the command line of `p` in `b`. The program is the first word, as we let CreateProcessW() find it. A batch file (.bat, .cmd) is run
by cmd.exe, which needs other quoting and cannot be passed all text.
"""
@pce function command_line(p::Process, b::wbuf)::status
    args = p.arguments
    prog = os_file_nameW(p.name, PATH_MAX)

    prog === nothing &&
        return errorPce(p, NAME_execError, CtoName("program name too long"))
    wcslen = findfirst(iszero, prog)::Int - 1
    batch = is_batch_file(prog[1:wcslen])
    add_quoted_arg(b, prog, wcslen, false)

    for i in 1:valInt(args.size)
        len = Ref(0)
        s = charArrayToWC(args.elements[i], len)

        batch && !batch_safe_arg(s, len[]) &&
            return errorPce(
                p, NAME_execError, CtoName("argument cannot be passed to a batch file")
            )
        wbuf_add(b, ' ')
        add_quoted_arg(b, s, len[], batch)
    end

    return SUCCEED
end

@static if Sys.iswindows()
    # PORT: msprocess.c openProcess
    # SYNC 11.0.4: a193944c8 c1de7c73d 463ab338b
    """
    Start the process. Its output is read through the overlapped read end of a pipe by the watcher thread (see ws_input_stream()) and its
    termination is seen through its handle (see ws_watch_process()). Only the ends of the pipes the child uses are inherited: if the child
    inherits our ends, it holds its own input open and the pipes of other processes we start.
    """
    @pce function openProcess(
        p::Process, cmd::CharArray, argc::Int, argv::AbstractVector{PceAny}
    )::status
        rval = SUCCEED

        if notDefault(cmd)
            notNil(p.pid) && return errorPce(p, NAME_noChangeAfterOpen)

            @assign p name cmd
            @assign p arguments newObjectv(GD.ClassVector, argc, argv)
        end

        if isNil(p.pid)
            wrfd = (Ref{Ptr{Cvoid}}(C_NULL), Ref{Ptr{Cvoid}}(C_NULL))      # output to process
            rdfd = (Ref{Ptr{Cvoid}}(C_NULL), Ref{Ptr{Cvoid}}(C_NULL))      # input from process
            cmdline = wbuf()
            cwd = nothing

            if p.use_tty == ON
                Cprintf("%s: Warning: no TTY control in Win32\n", pp(p))
            end

            command_line(p, cmdline) || return FAIL
            push!(cmdline, 0)

            sa = Ref(SECURITY_ATTRIBUTES(sizeof(SECURITY_ATTRIBUTES), C_NULL, 1))
            if (@ccall "kernel32".CreatePipe(              # read, write
                wrfd[1]::Ptr{Ptr{Cvoid}}, wrfd[2]::Ptr{Ptr{Cvoid}},
                sa::Ptr{SECURITY_ATTRIBUTES}, 0::UInt32
            )::Cint) == 0
                return errorPce(p, NAME_noPipe, APIError())
            end
            ok = GC.@preserve sa CreatePipeEx(
                rdfd[1], rdfd[2],
                Ptr{Cvoid}(Base.unsafe_convert(Ptr{SECURITY_ATTRIBUTES}, sa)),
                PIPE_SIZE, FILE_FLAG_OVERLAPPED, 0
            )
            if !ok
                msg = APIError()
                CloseHandle(wrfd[1][])
                CloseHandle(wrfd[2][])
                return errorPce(p, NAME_noPipe, msg)
            end
            for h in (wrfd[2][], rdfd[1][])
                @ccall "kernel32".SetHandleInformation(
                    h::Ptr{Cvoid}, HANDLE_FLAG_INHERIT::UInt32, 0::UInt32
                )::Cint
            end

            notDefault(p.directory) && (cwd = os_file_nameW(p.directory.path, PATH_MAX))

            processinfo = PROCESS_INFORMATION(C_NULL, C_NULL, 0, 0)
            startinfo = Ref(
                STARTUPINFOW(
                    sizeof(STARTUPINFOW), C_NULL, C_NULL, C_NULL, 0, 0, 0, 0, 0, 0, 0,
                    STARTF_USESTDHANDLES, 0, 0, C_NULL,
                    wrfd[1][], rdfd[2][], rdfd[2][]
                )
            )

            env = createWin32EnvironmentBlock(p)
            if (@ccall "kernel32".CreateProcessW(
                C_NULL::Ptr{Cwchar_t},             # executable
                cmdline::Ptr{Cwchar_t},            # cmdline
                C_NULL::Ptr{Cvoid},                # Process security
                C_NULL::Ptr{Cvoid},                # Thread security
                1::Cint,                           # Inherited handles
                (DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP)::UInt32,
                (env === nothing ? C_NULL : env)::Ptr{UInt8},     # environment char **
                (cwd === nothing ? C_NULL : cwd)::Ptr{Cwchar_t},  # directory
                startinfo::Ptr{STARTUPINFOW},
                processinfo::Ref{PROCESS_INFORMATION}
            )::Cint) != 0
                CloseHandle(processinfo.hThread)   # don't need this
                pidProcess(p, toInt(Int(processinfo.dwProcessId)))
                p.rdfd = Int(rdfd[1][])
                p.wrfd = Int(wrfd[2][])
                @assign p status NAME_running
                @assign p code NIL                 # see ws_end_of_output_process()
                ws_watch_process(p, processinfo.hProcess)

                @DEBUG NAME_process Cprintf(
                    "%s: Created Process %d --> %s --> %d, id = %d\n",
                    pp(p), p.wrfd, transcode(String, cmdline[1:(end - 1)]), p.rdfd,
                    processinfo.dwProcessId
                )

                inputStream(p, DEFAULT)
            else
                error = Libc.GetLastError()

                if error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND
                    errorPce(p, NAME_execError, CtoName("command not found"))
                else
                    errorPce(p, NAME_execError, WinStrError(error))
                end
                CloseHandle(wrfd[2][])
                CloseHandle(rdfd[1][])
                rval = FAIL
            end

            CloseHandle(wrfd[1][])
            CloseHandle(rdfd[2][])
        end

        return rval
    end
end
