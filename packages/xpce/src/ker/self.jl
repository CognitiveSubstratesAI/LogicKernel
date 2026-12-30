# UPSTREAM: swipl-devel packages/xpce/src/ker/self.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class pce with its one object @pce, and `pceInitialise`, which starts xpce. The branches CMake takes with SDL3 on Linux, macOS and
# Windows.

"The changing statics of self.c: `done` of callExitMessagesPce and `dying` of diePce."
mutable struct self_state
    done::Int
    dying::Int
end
const S_self = self_state(0, 0)

# config.h, written by CMakeLists.txt: PCE_VERSION is the text of the file VERSION, PCE_OS is CMAKE_HOST_SYSTEM_NAME and PCE_MACHINE
# is SWIPL_ARCH (cmake/Ports.cmake), on Windows what self.c itself defines.
const PCE_VERSION = "10.0.0"
const PCE_OS = Sys.iswindows() ? "Windows" : string(Sys.KERNEL)
const PCE_MACHINE = if Sys.iswindows()
    "x86_64"
elseif Sys.isapple() && Sys.ARCH === :aarch64
    "arm64-darwin"
else
    lowercase(string(Sys.ARCH, "-", Sys.KERNEL))
end

"C's `getenv(name)`."
_getenv_self(name::String)::Union{Nothing, String} = get(ENV, name, nothing)

# PORT: self.c setAppDataPce
@pce function setAppDataPce(pce::Pce, dir::Union{Nothing, String})::Int
    appdataname::Union{Nothing, Name} = nothing

    if dir !== nothing
        appdataname = CtoName(dir)
    else
        @static if Sys.iswindows()
            appdataname = ws_appdata("xpce")
        end
        if appdataname === nothing
            appdataname = CtoName("~/.xpce")
        end
    end
    @assign pce application_data newObject(GD.ClassDirectory, appdataname)

    return SUCCEED
end

# PORT: self.c initialisePce
@pce function initialisePce(pce::Pce)::status
    if isdefined(GD, :PCE) && notNil(GD.PCE)
        return errorPce(classOfObject(pce), NAME_cannotCreateInstances)
    end

    GD.PCE = pce

    @pceassert slotcount(Name) == 2         # C: sizeof(string) == 2*sizeof(void*)

    @assign pce debugging OFF
    @assign pce trap_errors ON
    @assign pce catched_errors newObject(GD.ClassChain)
    @assign pce catch_error_signals OFF

    @assign pce exit_messages newObject(GD.ClassChain)
    @assign pce exception_handlers newObject(GD.ClassSheet)

    @assign pce home DEFAULT
    @assign pce defaults CtoString("\$PCEHOME/Defaults")
    @assign pce user_defaults CtoString("\$PCEAPPDATA/Defaults")
    @assign pce version CtoName(PCE_VERSION)
    @assign pce machine CtoName(PCE_MACHINE)
    @assign pce operating_system CtoName(PCE_OS)
    @assign pce window_system NAME_sdl
    @assign pce features newObject(GD.ClassChain)

    at_pce_exit(exit_pce, ATEXIT_FIFO)

    return SUCCEED
end

# Unicode note. Cprintf for SWI-Prolog maps to Svfprintf(), which is designed to accept the argument of %Us as a UTF-8 string. Such
# a string is produced by charArrayToUTF8() as well as pp().

# PORT: self.c writePcev
@pce function writePcev(pce::Pce, argc::Int, argv::AbstractVector{PceAny})::status
    for i in 0:(argc - 1)
        a = argv[i + 1]

        if i > 0
            Cputchar(Int(' '))
        end

        if instanceOfObject(a, GD.ClassCharArray)
            Cprintf("%Us", charArrayToUTF8(a))
        elseif isNum(a)
            d = valNum(a)
            l = unsafe_trunc(Int, d)
            if Float64(l) == d
                Cprintf("%ld", l)
            else
                Cprintf("%g", d)
            end
        elseif instanceOfObject(a, GD.ClassReal)
            Cprintf("%g", valReal(a))
        else
            s = pp(a)
            Cprintf("%Us", s)
        end
    end

    return SUCCEED
end

# PORT: self.c writeLnPcev
@pce function writeLnPcev(pce::Pce, argc::Int, argv::AbstractVector{PceAny})::status
    writePcev(pce, argc, argv)
    Cputchar(Int('\n'))

    return SUCCEED
end

# PORT: self.c formatPcev
@pce function formatPcev(
    pce::Pce, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    s = PceString()

    str_writefv(s, fmt, argc, argv)
    Cputstr(s)
    str_unalloc(s)

    return SUCCEED
end

# ── error handling ────────────────────────────────────────────────────────────────────

# PORT: self.c getOsErrorPce
@pce function getOsErrorPce(pce::Pce)::Name
    return CtoName(Libc.strerror(Libc.errno()))
end

# PORT: self.c getUnresolvedTypesPce
@pce function getUnresolvedTypesPce(pce::Pce)::Chain
    ch::Chain = answerObject(GD.ClassChain)

    @for_hash_table GD.TypeTable s begin
        t = PceType(s.value)
        if t.kind == NAME_class
            ctx = t.context                 # a class or its name

            if isName(ctx)
                class = getMemberHashTable(GD.classTable, ctx)
                if class !== nothing && instanceOfObject(class, GD.ClassClass)
                    @assign t context class
                    ctx = class
                end
            end

            if isName(ctx) || isNil(Class(ctx).super_class)
                appendChain(ch, t)
            end
        end
    end

    return ch
end

# Here upstream has the method behind row 14 of `send_pce`; see the note at that table.

# PORT: self.c catchErrorPce
@pce function catchErrorPce(pce::Pce, ids::PceAny)::status
    @assign pce last_error NIL

    return prependChain(pce.catched_errors, ids)
end

# PORT: self.c catchPopPce
@pce function catchPopPce(pce::Pce)::status
    return deleteHeadChain(pce.catched_errors)
end

# PORT: self.c catchedErrorPce
@pce function catchedErrorPce(pce::Pce, id::Name)::status
    @for_cell cell pce.catched_errors begin
        if isDefault(cell.value)
            return SUCCEED                  # catch all of them
        end

        if cell.value == id
            return SUCCEED
        end

        if instanceOfObject(cell.value, GD.ClassChain) && memberChain(cell.value, id)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: self.c getHomePce
@pce function getHomePce(pce::Pce)::Name
    if isDefault(pce.home)
        h = _getenv_self("PCEHOME")

        if h !== nothing
            @assign pce home CtoName(h)
        else
            @assign pce home CtoName("/usr/local/lib/xpce")
        end
    end

    return pce.home
end

@static if Sys.iswindows()
    # PORT: self.c vareq
    vareq(s::String, q::String)::Bool = lowercase(s) == lowercase(q)
else
    # PORT: self.c vareq
    vareq(s::String, q::String)::Bool = s == q
end

# PORT: self.c getEnvironmentVariablePce
@pce function getEnvironmentVariablePce(pce::Pce, name::Name)::Union{Nothing, Name}
    if (s = _getenv_self(strName(name))) !== nothing
        return CtoName(s)
    end
    if vareq(strName(name), "PCEHOME")
        return getPCE(GD.PCE, NAME_home)
    end
    if vareq(strName(name), "PCEAPPDATA")
        dir = getPCE(GD.PCE, NAME_applicationData)

        if dir !== nothing
            return getPCE(dir, NAME_path)
        end
    end

    return nothing
end

# PORT: self.c exitMessagePce
@pce function exitMessagePce(pce::Pce, code::Code)::status
    return prependChain(pce.exit_messages, code)
end

# PORT: self.c callExitMessagesPce
@pce function callExitMessagesPce(stat::Int, pce::Union{Nothing, Pce})::Nothing
    done = S_self.done
    S_self.done += 1

    if done == 0 && pce !== nothing && notNil(pce)
        @for_cell cell pce.exit_messages begin
            addCodeReference(cell.value)
            forwardCode(cell.value, toInt(stat))
            delCodeReference(cell.value)
        end
    end
end

# PORT: self.c exit_pce
@pce function exit_pce(rval::Int)::Nothing
    callExitMessagesPce(rval, isdefined(GD, :PCE) ? GD.PCE : nothing)
end

# PORT: self.c run_pce_atexit_hooks
"For usage with ANSI atexit()."
@pce function run_pce_atexit_hooks()::Nothing
    run_pce_exit_hooks(0)
end

# ── debugging ─────────────────────────────────────────────────────────────────────────

# PORT: self.c getIsRuntimeSystemPce
@pce function getIsRuntimeSystemPce(pce::Pce)::BoolObj
    return OFF
end

# PORT: self.c debuggingSubjectPce
@pce function debuggingSubjectPce(pce::Pce, what::Name)::status
    if GD.PCEdebugging && memberChain(GD.PCEdebugSubjects, what)
        return SUCCEED
    end
    return FAIL
end

# PORT: self.c crashPce
# DIVERGES: C stores through a NULL pointer, which ends the process unless xpce catches the signal. A library must not end its
# host (src/pl-alloc.jl, outOfStack!), so this throws a Julia error with the text errorSignal gives that fault.
@pce function crashPce(pce::Pce)::status
    error("Segmentation violation")
end

# PORT: self.c debugSubjectPce
@pce function debugSubjectPce(pce::Pce, what::Name)::status
    if !memberChain(GD.PCEdebugSubjects, what)
        appendChain(GD.PCEdebugSubjects, what)
    end

    return debuggingPce(pce, ON)
end

# PORT: self.c nodebugSubjectPce
@pce function nodebugSubjectPce(pce::Pce, what::Name)::status
    deleteChain(GD.PCEdebugSubjects, what)

    return SUCCEED
end

# PORT: self.c debuggingPce
@pce function debuggingPce(pce::Pce, val::BoolObj)::status
    @assign pce debugging val

    GD.PCEdebugging = GD.PCE.debugging == ON

    return SUCCEED
end

# PORT: self.c trapErrorsPce
@pce function trapErrorsPce(pce::Pce, trap::BoolObj)::status
    @assign pce trap_errors trap

    return SUCCEED
end

# PORT: self.c printStackPce
@pce function printStackPce(pce::Pce, depth::PceInt)::status
    n = isDefault(depth) ? 5 : valInt(depth)

    pceBackTrace(nothing, n)

    return SUCCEED
end

# PORT: self.c maxGoalDepthPce
@pce function maxGoalDepthPce(pce::Pce, depth::PceInt)::status
    TheThreadData().max_goal_depth = isInteger(depth) ? valInt(depth) : NO_MAX_GOAL_DEPTH

    return SUCCEED
end

# PORT: self.c getMaxGoalDepthPce
@pce function getMaxGoalDepthPce(pce::Pce)::PceInt
    depth = TheThreadData().max_goal_depth
    return depth == NO_MAX_GOAL_DEPTH ? NIL : toInt(depth)
end

# ── exceptions ────────────────────────────────────────────────────────────────────────

# PORT: self.c exceptionPcev
@pce function exceptionPcev(
    pce::Pce, name::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    msg = checkType(getValueSheet(pce.exception_handlers, name), GD.TypeCode, pce)
    if msg !== nothing
        return forwardCodev(msg, argc, argv)
    end

    return FAIL
end

# PORT: self.c exceptionPce
Base.@constprop :none Base.@nospecializeinfer function exceptionPce(
    @nospecialize(pce), @nospecialize(kind), @nospecialize(args...)
)::status
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    return exceptionPcev(pce, kind, argc, argv)
end

# ── statistics ────────────────────────────────────────────────────────────────────────

# PORT: self.c getFileDesCount
@pce function getFileDesCount()::Int
    @static if Sys.iswindows()
        return 20                           # FOPEN_MAX
    else
        return Int(@ccall getdtablesize()::Cint)
    end
end

"C's `fstat(fd, &buf)`: -1 if `fd` is no open descriptor. `buf` has room for the system's `struct stat` (Windows: 56 bytes)."
function fstat_self(fd::Int, buf::Vector{UInt8})::Int
    @static if Sys.iswindows()
        return Int(@ccall _fstat64(fd::Cint, buf::Ptr{UInt8})::Cint)
    else
        return (@ccall jl_fstat(RawFD(fd)::RawFD, buf::Ptr{UInt8})::Int32) == 0 ? 0 : -1
    end
end

# PORT: self.c getFdPce
@pce function getFdPce(pce::Pce)::PceInt
    # HAVE_FSTAT is defined on every system, MinGW's library has it: C's other branch is not compiled
    cntr = 0
    buf = zeros(UInt8, Sys.iswindows() ? 64 : Int(@ccall jl_sizeof_stat()::Int32))
    mx = getFileDesCount()

    for i in 0:(mx - 1)
        if fstat_self(i, buf) == -1
            cntr += 1
            continue
        end
    end
    return toInt(cntr)
end

# PORT: self.c getCoreUsagePce
@pce function getCoreUsagePce(pce::Pce)::PceInt
    return toInt(S_alloc.allocbytes)
end

# PORT: self.c getWastedCorePce
@pce function getWastedCorePce(pce::Pce)::PceInt
    return toInt(S_alloc.wastedbytes)
end

# PORT: self.c getDeferredUnallocedPce
@pce function getDeferredUnallocedPce(pce::Pce)::PceInt
    return toInt(GD.deferredUnalloced)
end

# PORT: self.c getAnswerStackSizePce
@pce function getAnswerStackSizePce(pce::Pce)::PceInt
    return countAnswerStack()
end

# PORT: self.c getNoCreatedPce
@pce function getNoCreatedPce(pce::Pce)::PceInt
    return getNoCreatedClass(GD.ClassObject, ON)
end

# PORT: self.c getNoFreedPce
@pce function getNoFreedPce(pce::Pce)::PceInt
    return getNoFreedClass(GD.ClassObject, ON)
end

# PORT: self.c wsVersionPart
"Major (div=10000), minor (100) or patch (1) of <-window_system_version"
@pce function wsVersionPart(pce::Pce, div::Int)::PceInt
    v = isInteger(pce.window_system_version) ? valInt(pce.window_system_version) ÷ div : 0

    return toInt(div == 10000 ? v : v % 100)
end

# PORT: self.c bannerPce
@pce function bannerPce(pce::Pce)::status
    host = getPCE(HostObject(), NAME_system)

    writef(
        "XPCE %s for %s-%s and SDL%d.%d.%d on %s\n",
        pce.version,
        pce.machine,
        pce.operating_system,
        wsVersionPart(pce, 10000),
        wsVersionPart(pce, 100),
        wsVersionPart(pce, 1),
        pce.window_system_driver
    )
    writef(
        "Copyright (C) 1993-2026 University of Amsterdam, SWI-Prolog Solutions b.v.\n" *
        "XPCE comes with ABSOLUTELY NO WARRANTY. " *
        "This is free software,\nand you are welcome to redistribute it " *
        "under certain conditions.\n"
    )

    if host != NAME_unknown
        writef("The host-language is %s\n", host)
    end

    return SUCCEED
end

# PORT: self.c count_subclasses
@pce function count_subclasses(class::Class)::PceInt
    rval::PceInt = ONE

    if notNil(class.sub_classes)
        @for_cell cell class.sub_classes begin
            rval = add(rval, count_subclasses(cell.value))
        end
    end

    return rval
end

# PORT: self.c infoPce
@pce function infoPce(pce::Pce)::status
    classes = count_subclasses(GD.ClassObject)

    writef("Version:\n")
    writef("\tRelease:            %s\n", pce.version)
    writef("\tSystem:             %s\n", pce.machine)
    writef("\tOperating System:   %s\n", pce.operating_system)
    writef(
        "\tGraphics library:   SDL%d.%d.%d\n",
        wsVersionPart(pce, 10000),
        wsVersionPart(pce, 100),
        wsVersionPart(pce, 1)
    )
    writef("\tSDL driver:         %s\n", pce.window_system_driver)
    writef("\n")
    writef("Memory allocation:\n")
    writef("\tCore in use:        %d Bytes\n", getCoreUsagePce(pce))
    writef("\tCore wasted:        %d Bytes\n", getWastedCorePce(pce))
    writef("\tObjects allocated:  %d\n", getNoCreatedPce(pce))
    writef("\tObjects freed:\t    %d\n", getNoFreedPce(pce))
    writef("\tObjects in use:\t    %d\n", sub(getNoCreatedPce(pce), getNoFreedPce(pce)))
    writef("\n")
    writef("Other info:\n")
    writef("\tClasses:            %d\n", classes)
    writef("\n")
    writef("Designed and implemented by:\n")
    writef("\tAnjo Anjewierden\n")
    writef("\tJan Wielemaker\n")
    writef("\n")

    bannerPce(GD.PCE)

    return SUCCEED
end

@static if Sys.iswindows()
    # PORT: self.c getCpuTimePce
    @pce function getCpuTimePce(pce::Pce, which::Name)::Num
        # TBD: warn on bad type?
        return toNum(Float64(Float32(@ccall clock()::Clong) / Float32(1000)))
    end
else
    # PORT: self.c getCpuTimePce
    "`times()` fills a `struct tms`: the user and the system time of the process, then those of its children."
    @pce function getCpuTimePce(pce::Pce, which::Name)::Num
        buffer = zeros(Clong, 4)

        @ccall times(buffer::Ptr{Clong})::Clong
        utime, stime = buffer[1], buffer[2]
        f = if which == NAME_user
            Float32(Float32(utime) / 60.0)
        elseif which == NAME_system
            Float32(Float32(stime) / 60.0)
        else
            Float32(Float32(utime + stime) / 60.0)
        end

        return toNum(Float64(f))
    end
end

# PORT: self.c getMaxIntegerPce
@pce function getMaxIntegerPce(pce::Pce)::PceInt
    return toInt(PCE_MAX_INT)
end

# PORT: self.c getMinIntegerPce
@pce function getMinIntegerPce(pce::Pce)::PceInt
    return toInt(PCE_MIN_INT)
end

# PORT: self.c featurePce
@pce function featurePce(pce::Pce, feature::PceAny)::status
    return appendChain(pce.features, feature)
end

# PORT: self.c hasFeaturePce
@pce function hasFeaturePce(pce::Pce, feature::PceAny)::status
    return memberChain(pce.features, feature)
end

# PORT: self.c getDatePce
@pce function getDatePce(pce::Pce)::Union{Nothing, StringObj}
    @static if Sys.iswindows()
        clock = Ref{Int64}(@ccall _time64(C_NULL::Ptr{Cvoid})::Int64)
        text = unsafe_string(@ccall _ctime64(clock::Ptr{Int64})::Cstring)
    else
        clock = Ref{Clong}(@ccall time(C_NULL::Ptr{Cvoid})::Clong)
        text = unsafe_string(@ccall ctime(clock::Ptr{Clong})::Cstring)
    end
    tmp = first(text, 24)                   # without the newline
    return CtoString(tmp)
end

# PORT: self.c getMclockPce
@pce function getMclockPce(pce::Pce)::PceInt
    return toInt(mclock())
end

# PORT: self.c openUrlPce
@pce function openUrlPce(pce::Pce, url::CharArray)::status
    return ws_open_url(url.data)
end

# PORT: self.c getUserPce
@pce function getUserPce(pce::Pce)::Name
    if (user = ws_user()) !== nothing
        return user
    end

    return NAME_unknown
end

@static if Sys.isbsd()
    "<pwd.h>: `struct passwd` of macOS and the BSDs."
    struct passwd_self
        pw_name::Cstring
        pw_passwd::Cstring
        pw_uid::Cuint
        pw_gid::Cuint
        pw_change::Clong
        pw_class::Cstring
        pw_gecos::Cstring
        pw_dir::Cstring
        pw_shell::Cstring
    end
else
    "<pwd.h>: `struct passwd` of the GNU C library."
    struct passwd_self
        pw_name::Cstring
        pw_passwd::Cstring
        pw_uid::Cuint
        pw_gid::Cuint
        pw_gecos::Cstring
        pw_dir::Cstring
        pw_shell::Cstring
    end
end

# PORT: self.c getUserInfoPce
@pce function getUserInfoPce(pce::Pce, what::Name, user::Name)::PceAny
    @static if !Sys.iswindows()
        ptr = if isDefault(user)
            @ccall getpwuid((@ccall getuid()::Cuint)::Cuint)::Ptr{passwd_self}
        else
            @ccall getpwnam(strName(user)::Cstring)::Ptr{passwd_self}
        end

        if ptr != C_NULL
            pwd = unsafe_load(ptr)
            if what == NAME_name
                return CtoName(unsafe_string(pwd.pw_name))
            elseif what == NAME_password
                return CtoName(unsafe_string(pwd.pw_passwd))
            elseif what == NAME_userId
                return toInt(pwd.pw_uid)
            elseif what == NAME_groupId
                return toInt(pwd.pw_gid)
            elseif what == NAME_gecos
                return CtoName(unsafe_string(pwd.pw_gecos))
            elseif what == NAME_home
                return CtoName(unsafe_string(pwd.pw_dir))
            elseif what == NAME_shell
                return CtoName(unsafe_string(pwd.pw_shell))
            end
        end
    end

    return nothing
end

@static if Sys.iswindows()
    # PORT: self.c _emu_gethostname
    "The C library has no gethostname (it is in ws2_32, where CMake does not look): the environment is asked."
    function _emu_gethostname(buf::Vector{UInt8}, len::Int)::Int
        s = _getenv_self("HOSTNAME")
        s === nothing && (s = "doshost")
        copyto!(buf, codeunits(s))
        buf[ncodeunits(s) + 1] = 0
        return 0
    end
end

# PORT: self.c getHostnamePce
@pce function getHostnamePce(pce::Pce)::Union{Nothing, Name}
    buf = zeros(UInt8, LINESIZE)

    rc = @static if Sys.iswindows()
        _emu_gethostname(buf, LINESIZE)
    else
        @ccall gethostname(buf::Ptr{UInt8}, LINESIZE::Csize_t)::Cint
    end
    if rc != 0
        errorPce(pce, NAME_hostname, getOsErrorPce(pce))
        return nothing
    end

    return CtoName(String(buf[1:(findfirst(==(0x00), buf) - 1)]))
end

# PORT: self.c getPidPce
@pce function getPidPce(pce::Pce)::PceInt
    return toInt(@static Sys.iswindows() ? ws_getpid() : getpid())
end

# PORT: self.c catchErrorSignalsPce
"""
(JW) When switched on pce will catch all normal error signals, print the C-stack and exit normally. Otherwise a core dump is
produced.
"""
@pce function catchErrorSignalsPce(pce::Pce, val::BoolObj)::status
    if pce.catch_error_signals != val
        @assign pce catch_error_signals val
        catchErrorSignals(val)
    end

    return SUCCEED
end

# ── display management ────────────────────────────────────────────────────────────────

# PORT: self.c informPce
@pce function informPce(
    pce::Pce, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    d = CurrentDisplay(NIL)

    if d !== nothing
        return informDisplay(d, DEFAULT, DEFAULT, fmt, argc, argv)
    end

    return formatPcev(pce, fmt, argc, argv)
end

# PORT: self.c confirmPce
@pce function confirmPce(
    pce::Pce, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    d = CurrentDisplay(NIL)

    if d !== nothing
        return confirmDisplay(d, DEFAULT, DEFAULT, fmt, argc, argv)
    end

    for _ in 1:3
        line = zeros(charA, 256)

        formatPcev(pce, fmt, argc, argv)
        Cprintf(" (y/n) ? ")
        Cflush()

        if Cgetline(line, sizeof(line)) !== nothing
            s = 1

            while line[s] == UInt8(' ') || line[s] == UInt8('\t')
                s += 1
            end

            if line[s] == UInt8('n')
                return FAIL
            elseif line[s] == UInt8('y')
                return SUCCEED
            else
                writef("Please answer `y' or `n'\n")
            end

            continue
        end

        break
    end

    hostAction(HOST_HALT)
    exit(1)
    return FAIL                             # fool compiler
end

# ── case handling ─────────────────────────────────────────────────────────────────────

# PORT: self.c syntaxPce
@pce function syntaxPce(pce::Pce, casemap::Name, ws::PceInt)::status
    # realise all classes
    msg = answerObject(GD.ClassMessage, Arg(2), NAME_realise)
    sendPCE(GD.classTable, NAME_forAll, msg)
    doneObject(msg)

    if isDefault(ws)
        ws = toInt(Int('_'))
    end

    msg = answerObject(GD.ClassMessage, Arg(1), NAME_syntax, casemap, ws)
    @DEBUG NAME_name checkNames(true)
    @TRY forNamePce(pce, msg)
    @DEBUG NAME_name checkNames(true)
    doneObject(msg)

    char_flags[GD.syntax.word_separator + 1] = PU
    char_flags[valInt(ws) + 1] = WS
    GD.syntax.word_separator = valInt(ws)
    GD.syntax.uppercase = casemap == NAME_uppercase

    return SUCCEED
end

# ── miscellaneous ─────────────────────────────────────────────────────────────────────

# PORT: self.c failPce
@pce function failPce(pce::Pce)::status
    return FAIL
end

# PORT: self.c succeedPce
@pce function succeedPce(pce::Pce)::status
    return SUCCEED
end

# PORT: self.c benchPce
@pce function benchPce(pce::Pce, msg::Message, count::PceInt, how::Name)::status
    cnt = valInt(count)

    if how == NAME_forward
        for _ in 1:cnt
            forwardCodev(msg, 0, PceAny[])
        end
    elseif how == NAME_execute
        for _ in 1:cnt
            ExecuteMessage(msg)
        end
    else
        receiver = msg.receiver
        selector = msg.selector

        if msg.arg_count == ZERO
            argv = PceAny[]
            argc = 0
        elseif msg.arg_count == ONE
            argv = PceAny[msg.arguments]
            argc = 1
        else
            arguments = PceVector(msg.arguments)
            argv = arguments.elements::Vector{PceAny}
            argc = valInt(arguments.size)
        end

        if how == NAME_send
            for _ in 1:cnt
                sendv(receiver, selector, argc, argv)
            end
        elseif how == NAME_qad
            for _ in 1:cnt
                qadSendv(receiver, selector, argc, argv)
            end
        end
    end

    return SUCCEED
end

# PORT: self.c resetPce
@pce function resetPce(pce::Pce)::status
    GD.changedLevel = 0
    resetDebugger()                         # these first, so the system
    resetAnswerStack()                      # can push/pop goal again
    resetMessageResolve()                   # and resolve methods

    if notNil(pce)
        debuggingPce(pce, OFF)
        clearChain(pce.catched_errors)
    end

    resetTypes()
    resetDraw()
    resetDispatch()

    resetApplications()
    if (dm = getObjectAssoc(NAME_displayManager)) !== nothing
        sendPCE(dm, NAME_reset)
    end

    return SUCCEED
end

# PORT: self.c diePce
@pce function diePce(pce::Pce, rval::PceInt)::status
    rv = isDefault(rval) ? 0 : valInt(rval)

    dying = S_self.dying
    S_self.dying += 1
    if dying == 0                           # avoid loops
        callExitMessagesPce(rv, pce)

        hostAction(HOST_HALT, rv)
        # should not get here
        killAllProcesses(rv)                # should be done by above
    end

    exit(rv)
    return FAIL                             # should not be reached
end

# PORT: self.c getInstancePcev
@pce function getInstancePcev(
    pce::Pce, class::Class, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    return answerObjectv(class, argc, argv)
end

# PORT: self.c getConvertPce
@pce function getConvertPce(pce::Pce, obj::PceAny, type::PceType)::PceAny
    return checkType(obj, type, pce)
end

# PORT: self.c makeClassUsingCode
@pce function makeClassUsingCode(class::Class)::status
    if notNil(class.make_class_message)
        return forwardCode(class.make_class_message, class.name)
    end

    return FAIL
end

# PORT: self.c defineClassPce
@pce function defineClassPce(
    pce::Pce, name::Name, super::Name, summary::StringObj, msg::Code
)::status
    class = nameToTypeClass(name)
    class === nothing && return FAIL

    if notDefault(class.realised)           # already existing
        nameToTypeClass(super) === nothing && return FAIL
        if notNil(class.super_class) && class.super_class.name != super
            return errorPce(class, NAME_cannotChangeSuperClass)
        end
    else
        class = Class(defineClass(name, super, summary, SendFunc(makeClassUsingCode)))
        @assign class make_class_message msg
    end

    return SUCCEED
end

# ── references ────────────────────────────────────────────────────────────────────────

# PORT: self.c getObjectFromReferencePce
"""
Only named references resolve. An object's address, which `object<-object_reference' reports for an anonymous object, is not
accepted: after the object is freed and its memory reused it would denote whatever was created in its place.
"""
@pce function getObjectFromReferencePce(pce::Pce, ref::PceAny)::PceAny
    if isName(ref)
        return findGlobal(ref)
    end

    return nothing
end

# PORT: self.c forNameReferencePce
@pce function forNameReferencePce(pce::Pce, msg::Code)::status
    return forSomeAssoc(msg)
end

# PORT: self.c renameReferencePce
@pce function renameReferencePce(pce::Pce, old::Name, new::Name)::status
    return renameAssoc(old, new)
end

# PORT: self.c getVersionPce
@pce function getVersionPce(pce::Pce, how::Name)::PceAny
    if isDefault(how) || how == NAME_string
        return pce.version
    end
    if how == NAME_name
        s = codeunits(strName(pce.version))
        len = length(s)
        q = 0

        for _ in 1:3
            while q < len && UInt8('0') <= s[q + 1] <= UInt8('9')
                q += 1
            end
            if q < len && s[q + 1] == UInt8('.')
                q += 1
            end
        end
        if q > 0 && s[q] == UInt8('.')
            q -= 1
        end
        @pceassert q + 1 < 100              # C: sizeof(v)

        return CtoName(String(s[1:q]))
    else # if ( how == NAME_number )
        s = strName(pce.version)
        m = match(r"^\s*([-+]?\d+)\.\s*([-+]?\d+)\.\s*([-+]?\d+)", s)

        if m !== nothing
            major, minor, patchlevel = (parse(Int, c::AbstractString) for c in m.captures)
            return toInt(major * 10000 + minor * 100 + patchlevel)
        end

        return toInt(-1)
    end
end

# ── threads ───────────────────────────────────────────────────────────────────────────

# PORT: self.c getMultiThreadingPce
@pce function getMultiThreadingPce(pce::Pce)::BoolObj
    return GD.XPCE_mt ? ON : OFF
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# Type declarations

# PORT: self.c T_instance as T_instance_self
const T_instance_self = String["class=class", "argument=unchecked ..."]
# PORT: self.c T_bench as T_bench_self
const T_bench_self = String[
    "message=message", "times=int", "how={forward,execute,qad,send}"
]
# PORT: self.c T_userInfo as T_userInfo_self
const T_userInfo_self = String[
    "field={name,password,user_id,group_id,gecos,home,shell}", "user=[name]"
]
# PORT: self.c T_formatAchar_array_argumentAany_XXX as T_formatAchar_array_argumentAany_XXX_self
const T_formatAchar_array_argumentAany_XXX_self = String[
    "format=char_array", "argument=any ..."
]
# PORT: self.c T_exception as T_exception_self
const T_exception_self = String["identifier=name", "context=any ..."]
# PORT: self.c T_defineClass as T_defineClass_self
const T_defineClass_self = String[
    "name=name", "super=name", "summary=[string]", "realise=code"
]
# PORT: self.c T_convert as T_convert_self
const T_convert_self = String["object=unchecked", "type=type"]
# PORT: self.c T_renameReference as T_renameReference_self
const T_renameReference_self = String["old=name", "new=name"]
# PORT: self.c T_syntax as T_syntax_self
const T_syntax_self = String["syntax={uppercase}", "word_separator=[char]"]

# Instance Variables

# PORT: self.c var_pce
const var_pce = vardecl[
    SV(
        NAME_debugging, "bool", IV_GET | IV_STORE, debuggingPce,
        NAME_debugging, "Add consistency checks"
    ),
    SV(
        NAME_trapErrors, "bool", IV_GET | IV_STORE, trapErrorsPce,
        NAME_debugging, "Trap tracer on errors"
    ),
    IV(
        NAME_lastError, "name*", IV_BOTH,
        NAME_exception, "Id of last occurred error"
    ),
    IV(
        NAME_catchedErrors, "chain", IV_GET,
        NAME_exception, "Errors are expected by code"
    ),
    SV(
        NAME_catchErrorSignals, "bool", IV_GET | IV_STORE, catchErrorSignalsPce,
        NAME_debugging, "Trap Unix signals to deal with errors"
    ),
    IV(
        NAME_exitMessages, "chain", IV_GET,
        NAME_quit, "Executed when the process terminates"
    ),
    IV(
        NAME_exceptionHandlers, "sheet", IV_GET,
        NAME_exception, "Exception-name -> handler mapping"
    ),
    IV(
        NAME_home, "[name]", IV_SEND,
        NAME_environment, "PCE's home directory"
    ),
    IV(
        NAME_defaults, "source_sink|char_array", IV_BOTH,
        NAME_environment, "File/rc from which to load defaults"
    ),
    IV(
        NAME_userDefaults, "source_sink|char_array*", IV_BOTH,
        NAME_environment, "... and the user's own (@nil: read none)"
    ),
    IV(
        NAME_applicationData, "directory", IV_BOTH,
        NAME_environment, "Directory for application data"
    ),
    IV(
        NAME_version, "name", IV_NONE,
        NAME_version, "Version indication"
    ),
    IV(
        NAME_machine, "name", IV_GET,
        NAME_version, "Name of this machine/architecture"
    ),
    IV(
        NAME_operatingSystem, "name", IV_GET,
        NAME_version, "Name of operating system"
    ),
    IV(
        NAME_windowSystem, "{x11,windows,sdl}", IV_GET,
        NAME_version, "Basic window system used"
    ),
    IV(
        NAME_windowSystemVersion, "int*", IV_GET,
        NAME_version, "Window system version as 10000*Major+100*Minor+Patch"
    ),
    IV(
        NAME_windowSystemDriver, "name*", IV_GET,
        NAME_version, "Video driver used by SDL"
    ),
    IV(
        NAME_features, "chain", IV_GET,
        NAME_version, "List of installed features"
    )
]

# Send Methods

# PORT: self.c send_pce
"Upstream's rows in its order."
const send_pce = senddecl[
    SM(
        NAME_initialise, 0, nothing, initialisePce,
        DEFAULT, "Create @pce (done only once)"
    ),
    SM(
        NAME_syntax, 2, T_syntax_self, syntaxPce,
        NAME_host, "Specify language compatible syntax"
    ),
    SM(
        NAME_defineClass, 4, T_defineClass_self, defineClassPce,
        NAME_class, "Declare a class without details"
    ),
    SM(
        NAME_fail, 0, nothing, failPce,
        NAME_control, "Simply fails"
    ),
    SM(
        NAME_succeed, 0, nothing, succeedPce,
        NAME_control, "Simply succeeds"
    ),
    SM(
        NAME_info, 0, nothing, infoPce,
        NAME_debugging, "Write statistics/info to terminal"
    ),
    SM(
        NAME_maxGoalDepth, 1, "[int]*", maxGoalDepthPce,
        NAME_debugging, "Set maximum recursion level"
    ),
    SM(
        NAME_listWastedCore, 1, "list_content=[bool]", listWastedCorePce,
        NAME_debugging, "List wasted core map"
    ),
    SM(
        NAME_nodebugSubject, 1, "subject=name", nodebugSubjectPce,
        NAME_debugging, "Don't Report internal event on terminal"
    ),
    SM(
        NAME_printStack, 1, "depth=[0..]", printStackPce,
        NAME_debugging, "Print PCE message stack to host-window"
    ),
    SM(
        NAME_debugSubject, 1, "subject=name", debugSubjectPce,
        NAME_debugging, "Report internal event on terminal"
    ),
    SM(
        NAME_bench, 3, T_bench_self, benchPce,
        NAME_statistics, "Benchmark for message passing"
    ),
    SM(
        NAME_debuggingSubject, 1, "subject=name", debuggingSubjectPce,
        NAME_debugging, "Succeed if we are debugging this subject"
    ),
    SM(
        NAME_crash, 0, nothing, crashPce,
        NAME_debugging, "Write in an illegal address to force a crash"
    ),
    SM(
        NAME_catchError, 1, "identifier=[name|chain]", catchErrorPce,
        NAME_exception, "Indicate code is prepared to handle errors"
    ),
    SM(
        NAME_catchPop, 0, nothing, catchPopPce,
        NAME_exception, "Pop pushed error handlers"
    ),
    SM(
        NAME_catched, 1, "identifier=name", catchedErrorPce,
        NAME_exception, "Test if error_id is catched"
    ),
    SM(
        NAME_exception, 2, T_exception_self, exceptionPcev,
        NAME_exception, "Raise an exception"
    ),
    SM(
        NAME_banner, 0, nothing, bannerPce,
        NAME_initialise, "Write standard banner to terminal"
    ),
    SM(
        NAME_forName, 1, "message=code", forNamePce,
        NAME_name, "Execute code on all defined names"
    ),
    SM(
        NAME_die, 1, "status=[int]", diePce,
        NAME_quit, "Exit this (Unix) process with status"
    ),
    SM(
        NAME_exitMessage, 1, "message=code", exitMessagePce,
        NAME_quit, "Execute code while dying"
    ),
    SM(
        NAME_forNameReference, 1, "message=code", forNameReferencePce,
        NAME_reference, "Run code on all name references (global objects)"
    ),
    SM(
        NAME_renameReference, 2, T_renameReference_self, renameReferencePce,
        NAME_reference, "Rename global reference"
    ),
    SM(
        NAME_confirm, 2, T_formatAchar_array_argumentAany_XXX_self, confirmPce,
        NAME_report, "Test if the user confirms string"
    ),
    SM(
        NAME_format, 2, T_formatAchar_array_argumentAany_XXX_self, formatPcev,
        NAME_report, "Formatted like C's printf"
    ),
    SM(
        NAME_inform, 2, T_formatAchar_array_argumentAany_XXX_self, informPce,
        NAME_report, "Inform the user of something"
    ),
    SM(
        NAME_write, 1, "argument=any ...", writePcev,
        NAME_report, "Write arguments, separated by spaces"
    ),
    SM(
        NAME_writeLn, 1, "argument=any ...", writeLnPcev,
        NAME_report, "Write arguments, separated by spaces, add nl"
    ),
    SM(
        NAME_writeln, 1, "argument=any ...", writeLnPcev,
        NAME_report, "Write arguments, separated by spaces, add nl"
    ),
    SM(
        NAME_openUrl, 1, "url=char_array", openUrlPce,
        NAME_environment, "Open a URL using the platform defaults"
    ),
    SM(
        NAME_feature, 1, "any", featurePce,
        NAME_version, "Define new feature"
    ),
    SM(
        NAME_hasFeature, 1, "any", hasFeaturePce,
        NAME_version, "Test if feature is defined"
    ),
    SM(
        NAME_loadDefaults, 1, "source_sink", (@later loadDefaultsPce),
        NAME_default, "Load class variable defaults from file"
    )
]

# Get Methods

# PORT: self.c get_pce
const get_pce = getdecl[
    GM(
        NAME_home, 0, "name", nothing, getHomePce,
        DEFAULT, "Find XPCE's home directory"
    ),
    GM(
        NAME_convert, 2, "converted=unchecked", T_convert_self, getConvertPce,
        NAME_conversion, "Convert anything to specified type"
    ),
    GM(
        NAME_unresolvedTypes, 0, "chain", nothing, getUnresolvedTypesPce,
        NAME_debugging, "New chain with unresolved types"
    ),
    GM(
        NAME_maxGoalDepth, 0, "int*", nothing, getMaxGoalDepthPce,
        NAME_debugging, "Maximum recursion level"
    ),
    GM(
        NAME_environmentVariable, 1, "value=name", "name=name", getEnvironmentVariablePce,
        NAME_environment, "Unix environment variable (getenv)"
    ),
    GM(
        NAME_hostname, 0, "host=name", nothing, getHostnamePce,
        NAME_environment, "Name of host on which PCE runs"
    ),
    GM(
        NAME_user, 0, "user=name", nothing, getUserPce,
        NAME_environment, "Login name of user"
    ),
    GM(
        NAME_userInfo, 2, "value=name|int", T_userInfo_self, getUserInfoPce,
        NAME_environment, "Get information on user (from the passwd file)"
    ),
    GM(
        NAME_fd, 0, "number=int", nothing, getFdPce,
        NAME_file, "Number of free file descriptors"
    ),
    GM(
        NAME_maxInteger, 0, "value=int", nothing, getMaxIntegerPce,
        NAME_limit, "Highest representable integer"
    ),
    GM(
        NAME_minInteger, 0, "value=int", nothing, getMinIntegerPce,
        NAME_limit, "Lowest representable integer"
    ),
    GM(
        NAME_instance, 2, "created=object|function", T_instance_self, getInstancePcev,
        NAME_oms, "Create instance of any class"
    ),
    GM(
        NAME_objectFromReference, 1, "object=unchecked", "reference=name",
        getObjectFromReferencePce,
        NAME_oms, "Convert object-name into object"
    ),
    GM(
        NAME_pid, 0, "identifier=int", nothing, getPidPce,
        NAME_process, "Process id of this process"
    ),
    GM(
        NAME_osError, 0, "identifier=name", nothing, getOsErrorPce,
        NAME_report, "Name of last operating system error"
    ),
    GM(
        NAME_isRuntimeSystem, 0, "bool", nothing, getIsRuntimeSystemPce,
        NAME_runtime, "@on if this is the runtime library"
    ),
    GM(
        NAME_answerStackSize, 0, "cells=int", nothing, getAnswerStackSizePce,
        NAME_statistics, "Number of cells (objects) in `answer' state"
    ),
    GM(
        NAME_coreUsage, 0, "bytes=int", nothing, getCoreUsagePce,
        NAME_statistics, "Total core in active use"
    ),
    GM(
        NAME_coreWasted, 0, "bytes=int", nothing, getWastedCorePce,
        NAME_statistics, "Core requested from system, but not in use"
    ),
    GM(
        NAME_cpuTime, 1, "seconds=num", "kind=[{user,system}]", getCpuTimePce,
        NAME_statistics, "Total CPU time for this process"
    ),
    GM(
        NAME_deferredUnalloced, 0, "number=int", nothing, getDeferredUnallocedPce,
        NAME_statistics, "# freed referenced objects"
    ),
    GM(
        NAME_objectsAllocated, 0, "number=int", nothing, getNoCreatedPce,
        NAME_statistics, "Total number of objects created"
    ),
    GM(
        NAME_objectsFreed, 0, "number=int", nothing, getNoFreedPce,
        NAME_statistics, "Total number of objects freed"
    ),
    GM(
        NAME_date, 0, "string", nothing, getDatePce,
        NAME_time, "Unix's standard time string for now"
    ),
    GM(
        NAME_mclock, 0, "int", nothing, getMclockPce,
        NAME_time, "#Elapsed milliseconds since XPCE was started"
    ),
    GM(
        NAME_version, 1, "name|int", "how=[{string,name,number}]", getVersionPce,
        NAME_version, "Representation of the version number"
    ),
    GM(
        NAME_multiThreading, 0, "bool", nothing, getMultiThreadingPce,
        NAME_thread, nothing
    )
]

# Resources

# PORT: self.c BUTTON_ELEVATION
"""
The button elevation and window pen differ per platform. On Windows, the button relief uses the Windows 3D colours. Elsewhere the
relief and shadow are derived from the background (see r_elevation_relief()), which works for both light and dark system colours.
"""
const BUTTON_ELEVATION = if Sys.iswindows()
    "elevation(button, 1, ui_button_background,\n" *
    "\t   @default, ui_shadow, '3d', ui_button_pressed)"
else
    "elevation(button, 2, ui_button_background,\n" *
    "\t   @default, @default, '3d', ui_button_pressed)"
end

# PORT: self.c rc_pce
const rc_pce = classvardecl[
    RC(
    NAME_initialise, "code*",
    "and(_dialog_bg        @= colour(ui_dialog_background),\n" *
    "    _dialog_fg        @= colour(ui_dialog_foreground),\n" *
    "    _graph_bg         @= colour(ui_window_background),\n" *
    "    _button_elevation @= " * BUTTON_ELEVATION * ",\n" *
    "    _win_pen          @= number(" * UXWIN("0", "1") * "),\n" *
    "    _select_style     @= style(\n" *
    "\t\t\t     background := ui_selection_background,\n" *
    "\t\t\t     colour     := ui_selection_foreground),\n" *
    "    _txt_height       @= elevation(@nil, 2, ui_window_background))",
    "Code object to run when initialising defaults"
),
]

# Class Declaration

# PORT: self.c pce_termnames
const pce_termnames = Name[NAME_version]

# PORT: self.c pce_decls
const pce_decls = ClassDecl(var_pce, send_pce, get_pce, rc_pce, 1, pce_termnames)

# PORT: self.c makeClassPce
@pce function makeClassPce(class::Class)::status
    declareClass(class, pce_decls)

    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)

    GD.PCE = globalObject(NAME_pce, GD.ClassPce)
    protectObject(GD.PCE)

    return SUCCEED
end

# ── initialisation ────────────────────────────────────────────────────────────────────

# PORT: self.c objectAttributeTable
@pce function objectAttributeTable(name::Name)::HashTable
    ht::HashTable = globalObject(name, GD.ClassHashTable)
    @assign ht refer NAME_value

    return ht
end

# PORT: self.c protectConstant
@pce function protectConstant(obj::PceAny)::Nothing
    i = obj::instance

    i.flags = F_PROTECTED | OBJ_MAGIC
    allocRange(i, structsize(Constant))
end

# PORT: self.c pceInitialise
@pce function pceInitialise(
    handles::Int,
    home::Union{Nothing, String},
    appdata::Union{Nothing, String},
    argc::Int,
    argv::Vector{String}
)::status
    GD.XPCE_initialised && return SUCCEED

    GD.XPCE_initialised = true
    GD.inBoot = true

    GD.PCEargc = argc
    GD.PCEargv = argv

    TheThreadData().max_goal_depth = NO_MAX_GOAL_DEPTH

    GD.PCEdebugging = false
    if _getenv_self("PCEDEBUGBOOT") !== nothing
        GD.PCEdebugBoot = true
        @DEBUG_BOOT Cprintf("Debugging boot cycle\n")
    else
        GD.PCEdebugBoot = false
    end

    GD.PCE = NIL
    pceReset()                              # reset important globals
    mark = markAnswerStack()
    GD.syntax.word_separator = Int('_')

    @DEBUG_BOOT Cprintf("Alloc ...\n")
    pceInitAlloc()
    protectConstant(NIL)
    protectConstant(DEFAULT)
    protectConstant(ON)
    protectConstant(OFF)
    initNamesPass1()
    @DEBUG_BOOT Cprintf("Types ...\n")
    initTypes()
    @DEBUG_BOOT Cprintf("Names ...\n")
    initCharArrays()
    initNamesPass2()
    @DEBUG_BOOT Cprintf("Name Assocs ...\n")
    initAssoc(handles)

    let t = createType(CtoName("any ..."), NAME_any, NIL)
        vectorType(t, ON)
    end

    # Make instanceOfObject(impl, ClassMethod) work ...
    GD.ClassMethod.tree_index = 1
    GD.ClassMethod.neighbour_index = 4
    GD.ClassSendMethod.tree_index = 2
    GD.ClassGetMethod.tree_index = 3

    @DEBUG_BOOT Cprintf("Boot classes ...\n")

    GD.ClassObject = bootClass(
        NAME_object,                        # Name
        NIL,                                # SuperClass
        structsize(PceObject),              # Instance size
        1,                                  # # PCE typed slots
        SendFunc(initialiseObject),         # Initialisation function
        0
    )

    GD.ClassChain = bootClass(
        NAME_chain,
        NAME_object,
        structsize(Chain),
        0,
        SendFunc(initialiseChainv),
        1, "any ..."
    )

    GD.ClassProgramObject = bootClass(
        NAME_programObject,
        NAME_object,
        structsize(ProgramObject),
        1,
        SendFunc(initialiseProgramObject),
        0
    )

    GD.ClassType = bootClass(
        NAME_type,
        NAME_programObject,
        structsize(PceType),
        6,
        SendFunc(initialiseType),
        4, "name", "name", "any", "any"     # changed later!!
    )
    lookupBootClass(GD.ClassType, GetFunc(getLookupType), 1, "name")

    GD.ClassSourceLocation = bootClass(
        NAME_sourceLocation,
        NAME_object,
        structsize(SourceLocation),
        4,
        SendFunc(initialiseSourceLocation),
        4, "name", "[int]*", "[int]*", "[int]*"
    )

    GD.ClassVector = bootClass(
        NAME_vector,
        NAME_object,
        structsize(PceVector),
        2,
        SendFunc(initialiseVectorv),
        1, "any ..."
    )

    GD.ClassHashTable = bootClass(
        NAME_hashTable,
        NAME_object,
        structsize(HashTable),
        1,
        SendFunc(initialiseHashTable),
        2, "[int]", "[{none,name,value,both}]"
    )

    GD.ClassBehaviour = bootClass(
        NAME_behaviour,
        NAME_programObject,
        structsize(Behaviour),
        2,
        SendFunc(initialiseBehaviour),
        0
    )

    GD.ClassMethod = bootClass(
        NAME_method,
        NAME_behaviour,
        structsize(PceMethod),
        5,
        SendFunc(initialiseMethod),
        6, "name", "[vector]", "code|any", "[string]*",
        "[source_location]*", "[name]*"
    )

    GD.ClassSendMethod = bootClass(
        NAME_sendMethod,
        NAME_method,
        structsize(SendMethod),
        0,
        SendFunc(initialiseMethod),
        6, "name", "[vector]", "code|any",
        "[string]*", "[source_location]*", "[name]*"
    )

    GD.ClassGetMethod = bootClass(
        NAME_getMethod,
        NAME_method,
        structsize(GetMethod),
        0,
        SendFunc(initialiseGetMethod),
        7, "name", "[type]", "[vector]", "code|any",
        "[string]*", "[source_location]*", "[name]*"
    )

    GD.ClassCharArray = bootClass(
        NAME_charArray,
        NAME_object,
        structsize(CharArray),
        0,
        SendFunc(initialiseCharArray),
        1, "char_array"
    )

    GD.ClassName = bootClass(
        NAME_name,
        NAME_charArray,
        structsize(Name),
        1,
        SendFunc(initialiseName),
        1, "char_array"
    )

    GD.ClassString = bootClass(
        NAME_string,
        NAME_charArray,
        structsize(StringObj),
        0,
        SendFunc(initialiseStringv),
        2, "[name]", "any ..."
    )

    GD.ClassTuple = bootClass(
        NAME_tuple,
        NAME_object,
        structsize(PceTuple),
        2,
        SendFunc(initialiseTuple),
        2, "any", "any"
    )

    @DEBUG_BOOT Cprintf("Initialised boot classes\n")

    GD.classTable = globalObject(NAME_classes, GD.ClassHashTable)
    GD.PCEdebugSubjects = globalObject(NAME_DebugSubjects, GD.ClassChain)
    initDebugger()

    GD.TypeTable.class = GD.ClassHashTable
    newAssoc(NAME_types, GD.TypeTable)
    createdClass(GD.ClassHashTable, GD.TypeTable, NAME_new)

    GD.TypeExpression = newObject(GD.ClassType, NAME_expression, NAME_compound)
    superType(GD.TypeExpression, GD.TypeInt)
    superType(GD.TypeExpression, nameToType(NAME_function))
    superType(GD.TypeExpression, nameToType(NAME_number))
    superType(GD.TypeExpression, nameToType(NAME_real))
    superType(GD.TypeExpression, nameToType(NAME_var))

    GD.TypeCode = nameToType(NAME_code)
    GD.TypeImage = nameToType(NAME_image)
    GD.TypeColour = nameToType(NAME_colour)
    GD.TypeEquation = CtoType("=")

    GD.ObjectConstraintTable = objectAttributeTable(NAME_objectConstraintTable)
    GD.ObjectAttributeTable = objectAttributeTable(NAME_objectAttributeTable)
    GD.ObjectSendMethodTable = objectAttributeTable(NAME_objectSendMethodTable)
    GD.ObjectGetMethodTable = objectAttributeTable(NAME_objectGetMethodTable)
    GD.ObjectRecogniserTable = objectAttributeTable(NAME_objectRecogniserTable)
    GD.ObjectHyperTable = objectAttributeTable(NAME_objectHyperTable)

    GD.name_procent_s = CtoName("%s")
    GD.name_cxx = CtoName("C++")
    GD.name_nil = CtoName("[]")
    GD.name_space = CtoName(" ")

    @DEBUG_BOOT Cprintf("Building class definitions\n")
    initClassDefs()
    @DEBUG_BOOT Cprintf("Realising Boot classes ...\n")
    realiseBootClass(GD.ClassObject)
    realiseBootClass(GD.ClassChain)
    realiseBootClass(GD.ClassProgramObject)
    realiseBootClass(GD.ClassType)
    realiseBootClass(GD.ClassSourceLocation)
    realiseBootClass(GD.ClassVector)
    realiseBootClass(GD.ClassHashTable)
    realiseBootClass(GD.ClassBehaviour)
    realiseBootClass(GD.ClassMethod)
    realiseBootClass(GD.ClassSendMethod)
    realiseBootClass(GD.ClassGetMethod)
    realiseBootClass(GD.ClassCharArray)
    realiseBootClass(GD.ClassName)
    realiseBootClass(GD.ClassString)
    realiseBootClass(GD.ClassTuple)
    @DEBUG_BOOT Cprintf("Boot classes realised.\n")
    initTypeAliases()

    # Realise the classes that have instances. Realising a class may define new classes, which can resize the table and make the
    # scan skip some. So we scan until a scan realises nothing.
    changed = true
    while changed
        changed = false
        @for_hash_table GD.classTable s begin
            class = Class(s.value)
            if class.no_created != class.no_freed && class.realised == OFF
                realiseClass(class)
                changed = true
            end
        end
    end

    realiseClass(GD.ClassPce)               # make @pce
    realiseClass(GD.ClassVar)               # @arg1, ...
    realiseClass(GD.ClassConstant)          # @default, @nil
    realiseClass(GD.ClassBool)              # @on, @off

    @DEBUG_BOOT Cprintf("Defining features\n")

    featurePce(GD.PCE, NAME_process)
    featurePce(GD.PCE, NAME_socket)

    if home !== nothing
        sendPCE(GD.PCE, NAME_home, CtoName(home))
    end
    if appdata !== nothing
        setAppDataPce(GD.PCE, appdata)
    end

    rewindAnswerStack(mark, NIL)
    GD.inBoot = false

    ws_initialise(argc, argv)
    if hostAction(HOST_ATEXIT, run_pce_exit_hooks) == 0
        atexit(run_pce_atexit_hooks)
    end

    @DEBUG_BOOT Cprintf("Initialisation complete.\n")
    return SUCCEED
end
