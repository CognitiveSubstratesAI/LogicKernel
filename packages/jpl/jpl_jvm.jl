# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL4 (packages/jpl/src/main/c/jpl.c, lines 1852-2100 and the `jni_ensure_jvm` macro): starting or finding the
# Java VM, and the `jni_void` predicates of 0 to 2 arguments.
#
# The differences from upstream, cited by number below (the others are those of jpl.jl):
# (1) libjvm is not linked: it is looked up when first needed, in `JAVA_HOME` if that is a directory, then in the
#     directories of jpl.pl's `java_home/1` and of CMake's FindJNI default, then by name for the dynamic loader.
#     Where upstream's library would not load, the call raises `existence_error(library, jvm)`, the error of jpl.pl's
#     `check_lib/1`, without its context.
# (2) the options are a vector, without the limit MAX_JVM_OPTIONS; `ignoreUnrecognized` is false.
# (3) `jvm_dia == NULL` (the JVM has been started) is read as `jvm_aia !== nothing`: jni_create_jvm_c sets both.
# (4) `CLASSPATH` is read from `ENV`; on Windows with the ANSI function, as upstream does (jpl_classpath).
# (5) `jni_ensure_jvm` answers the `JNIEnv *` it sets upstream, `C_NULL` where it is false.
# (6) NOT RUN: no test of this library has been run.
# (7) on Linux the VM cuts the stack of the first thread to `-Xss` and puts pages without access below it, and its handler of the
#     memory fault needs that same stack: an overflow there ends the process without a word. A level of the engine takes some 6 times the C
#     stack upstream's takes, so 1280 kB is too little: the VM is given the size the stack has (`jpl_stack_option`), and the end it leaves is noted
#     for `stack_avail` (`_note_c_stack_floor!`, src/os/pl-cstack.jl), also where the program chose a smaller `-Xss`.
# (8) on Linux the VM puts its own handler of the memory fault in the place of Julia's and hands Julia's faults on to the action it found, which it
#     keeps in memory of its own. Julia stops its threads by such a fault, at each collection and once more when the process ends
#     (`jl_atexit_hook`: `jl_safepoint_suspend_all_threads`), and `exit` runs the destructor of that memory (libjvm.so of JDK 17:
#     `~SavedSignalHandlers`): a thread still at work was then sent to a freed address and the process ended by signal 11 without a word.
#     The action the VM found is put back when the process begins to end (`jpl_restore_at_exit`). Nothing in jpl.c answers to it: upstream
#     has no thread that is stopped by a fault. A Java thread whose own code meets a memory fault after that moment is no longer served by the VM.

# ORIGINAL (S13JPL4): <jni.h> `JavaVMOption`.
struct JavaVMOption
    optionString::Ptr{UInt8}
    extraInfo::Ptr{Cvoid}
end

# ORIGINAL (S13JPL4): <jni.h> `JavaVMInitArgs`.
struct JavaVMInitArgs
    version::jint
    nOptions::jint
    options::Ptr{JavaVMOption}
    ignoreUnrecognized::jboolean
end

#                    ******************************
#                    *           LIBJVM           *
#                    ******************************

# ORIGINAL (S13JPLP12): the JDK that owns the `java` of PATH (jpl.pl `java_home/1` reads it from the build).
"The JDK directory of the program `java` (links resolved), `nothing` when there is no program."
jpl_java_home_of(java::Nothing)::Nothing = nothing
jpl_java_home_of(java::String)::String = dirname(dirname(realpath(java)))

# ORIGINAL (S13JPLP12): what a JDK must hold for library(jpl) here (difference (1)).
"""
The JDK directory and the empty string, or `nothing` and the name of what is missing: `JAVA_HOME` if it is a
directory, else the JDK of `java` on PATH; then `include/jni.h` and `lib/server/libjvm.so` in it.
"""
function jpl_probe_jdk(
    java_home::Union{Nothing, String}, java::Union{Nothing, String}
)::Tuple{Union{Nothing, String}, String}
    home = java_home !== nothing && isdir(java_home) ? java_home : jpl_java_home_of(java)
    home === nothing && return (nothing, "a JDK (JAVA_HOME or java on PATH)")
    isfile(joinpath(home, "include", "jni.h")) || return (nothing, "include/jni.h")
    isfile(joinpath(home, "lib", "server", "libjvm.so")) ||
        return (nothing, "lib/server/libjvm.so")
    return (home, "")
end

# ORIGINAL (S13JPL4): where upstream's link step and jpl.pl `java_home/1` find libjvm (difference (1)).
"The files and names tried for libjvm, in order; `java_home` is the value of `JAVA_HOME`."
function jpl_libjvm_candidates(java_home::Union{Nothing, String})::Vector{String}
    name = if Sys.iswindows()
        "jvm.dll"
    elseif Sys.isapple()
        "libjvm.dylib"
    else
        "libjvm.so"
    end
    server =
        Sys.iswindows() ? joinpath("bin", "server", name) : joinpath("lib", "server", name)
    homes = String[]
    java_home !== nothing && isdir(java_home) && push!(homes, java_home)
    on_path = jpl_java_home_of(Sys.which("java"))
    on_path === nothing || push!(homes, on_path)
    push!(homes, "/usr/lib/java", "/usr/local/lib/java", "/usr/lib/jvm/default-java")
    out = String[]
    for home in homes
        push!(out, joinpath(home, server), joinpath(home, "jre", server))
    end
    push!(out, name)
    return out
end

# ORIGINAL (S13JPL4): the loading of libjvm that upstream's dynamic loader does with libjpl (difference (1)).
"The handle of libjvm, or `C_NULL` where none of the candidates loads."
function jpl_load_libjvm(
    candidates::Vector{String}=jpl_libjvm_candidates(get(ENV, "JAVA_HOME", nothing))
)::Ptr{Cvoid}
    for file in candidates
        handle = PL_dlopen(file, RTLD_NOW | RTLD_GLOBAL)
        handle == C_NULL || return handle
    end
    return C_NULL
end

# ORIGINAL (S13JPL4): the error of jpl.pl `check_lib/1` for a libjvm that is not found (difference (1)).
"Raise `existence_error(library, jvm)`; false."
function jpl_no_libjvm(ld::PL_local_data{T})::Bool where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, mk_sym(T, :jvm)) || return false
    return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :library), t)
end

#                    ******************************
#                    *     JVM INITIALISATION     *
#                    ******************************

# PORT: jpl.c jni_get_created_jvm_count
# DIVERGES: (1); -1 where there is no libjvm.
"The number of Java VMs of this process, or -1."
function jni_get_created_jvm_count()::Int
    lib = jpl_load_libjvm()
    lib == C_NULL && return -1
    n = Ref{jint}(0)
    rc = ccall(
        PL_dlsym(lib, "JNI_GetCreatedJavaVMs"), jint, (Ptr{Ptr{Cvoid}}, jsize, Ref{jint}),
        C_NULL, jsize(0), n
    )
    return rc == 0 ? Int(n[]) : -1
end

# PORT: jpl.c fix_thread_stack
"Add `-Xss1280k` (or the size `xss`) unless a stack size is given."
function fix_thread_stack(opt::Vector{String}, xss::String="-Xss1280k")::Vector{String}
    any(o -> startswith(o, "-Xss"), opt) || push!(opt, xss)
    return opt
end

# ORIGINAL (S13R1110E): difference (7). A limit above 8 MiB, or none, is read as 8 MiB, the stack Julia gives a task: the VM touches the
# whole of it.
"The `-Xss` option that leaves the first thread the C stack the process gave it, at most 8 MiB."
function jpl_stack_option()::String
    size = UInt64(8 * 1024 * 1024)
    rlim = UInt64[0, 0]                                 # struct rlimit {rlim_cur, rlim_max}
    if ccall(:getrlimit, Cint, (Cint, Ptr{UInt64}), _RLIMIT_STACK, rlim) == 0
        size = min(size, max(rlim[1], UInt64(1280 * 1024)))
    end
    return string("-Xss", size ÷ 1024, "k")
end

# ORIGINAL (S13EXITSEG): see (8).
"The action the system has for the memory-fault signal now (`sigaction` with a NULL new action); the all-zero action when the call fails."
function jpl_fault_action()::SigAction
    old = Ref(SigAction())
    ccall(
        (:sigaction, LIBC), Cint, (Cint, Ptr{Cvoid}, Ref{SigAction}),
        SIG_MEMFAULT, C_NULL, old
    )
    return old[]
end

# ORIGINAL (S13EXITSEG): see (8). `atexit` runs before the runtime stops the other threads and before the destructors of libjvm.
"Put the memory-fault action `found` back when the process ends, if another one has taken its place; whether that is so."
function jpl_restore_at_exit(found::SigAction)::Bool
    jpl_fault_action().handler == found.handler && return false
    atexit(() -> (_c_sigaction(SIG_MEMFAULT, Ref(found), Ref(SigAction())); nothing))
    return true
end

# PORT: jpl.c jni_create_jvm_c
# DIVERGES: (1), (2), (3), (8)
"Find the running Java VM (2) or create one (0); a negative JNI error code otherwise."
function jni_create_jvm_c(jpl::jpl_statics, classpath::Union{Nothing, String})::jint
    lib = jpl_load_libjvm()
    lib == C_NULL && return jint(-1)                    # JNI_ERR
    opt = String[]
    classpath === nothing || push!(opt, "-Djava.class.path=" * classpath)
    if jpl.jvm_aia === nothing
        append!(opt, jpl.jvm_dia)
        jpl.jvm_aia = jpl.jvm_dia
        jpl.jvm_dia = String[]
    end
    @static if Sys.islinux()
        fix_thread_stack(opt, jpl_stack_option())       # (7)
    end

    jvm = Ref{Ptr{Cvoid}}(C_NULL)
    n = Ref{jint}(0)
    rc = ccall(
        PL_dlsym(lib, "JNI_GetCreatedJavaVMs"), jint, (Ref{Ptr{Cvoid}}, jsize, Ref{jint}),
        jvm, jsize(1), n
    )
    if rc == 0 && n[] == 1
        jpl.jvm = jvm[]
        jni_env(jpl) != C_NULL && return jint(2)        # success (JVM already available)
    end

    env = Ref{Ptr{Cvoid}}(C_NULL)
    found = Sys.islinux() ? jpl_fault_action() : SigAction()
    r = GC.@preserve opt begin
        options = JavaVMOption[JavaVMOption(pointer(o), C_NULL) for o in opt]
        GC.@preserve options begin
            args = Ref(
                JavaVMInitArgs(
                    JNI_VERSION_1_2, jint(length(options)), pointer(options), jboolean(0)
                )
            )
            @jni_waits ccall(
                PL_dlsym(lib, "JNI_CreateJavaVM"), jint,
                (Ref{Ptr{Cvoid}}, Ref{Ptr{Cvoid}}, Ref{JavaVMInitArgs}),
                jvm, env, args
            )
        end
    end
    _note_c_stack_floor!()                              # (7)
    Sys.islinux() && jpl_restore_at_exit(found)         # (8)
    jpl.jvm = r == 0 ? jvm[] : C_NULL                   # -ve, i.e. some create error
    return r
end

# PORT: jpl.c jni_get_created_jvm_count_plc
# DIVERGES: (1), and (4) of jpl.jl
"`jni_get_created_jvm_count(-N)`."
function jni_get_created_jvm_count_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl_load_libjvm() == C_NULL && return jpl_no_libjvm(ld) ? FTRUE : FFALSE
    return PL_unify_integer(ld, PL__t0, jni_get_created_jvm_count()) ? FTRUE : FFALSE
end

# PORT: jpl.c jni_create_jvm
"1 if the VM was already initialised; else start or find it and run `jni_init`; negative on error."
function jni_create_jvm(jpl::jpl_statics, cp::Union{Nothing, String})::Int
    jpl.jvm != C_NULL && return 1                       # already initialised
    r1 = jni_create_jvm_c(jpl, cp)
    r1 < 0 && return Int(r1)                            # err code from JVM-specific routine
    r2 = jni_init(jpl)
    r2 < 0 && return Int(r2)                            # err code from jni_init()
    return Int(r1)
end

# ORIGINAL (S13PLAT5): how `jni_create_default_jvm` reads `CLASSPATH`. On Windows `GetEnvironmentVariable` is the ANSI function
# there (jpl.c is built without UNICODE), and its bytes are what the JVM takes: an option is text in the platform's encoding.
"The value of `CLASSPATH`, or `nothing` without one."
function jpl_classpath()::Union{Nothing, String}
    @static if Sys.iswindows()
        len = ccall(
            (:GetEnvironmentVariableA, "kernel32"), stdcall, UInt32,
            (Cstring, Ptr{UInt8}, UInt32), "CLASSPATH", C_NULL, 0
        )
        len > 0 || return nothing
        cp = zeros(UInt8, Int(len) + 1)
        ccall(
            (:GetEnvironmentVariableA, "kernel32"), stdcall, UInt32,
            (Cstring, Ptr{UInt8}, UInt32), "CLASSPATH", cp, len + 1
        )
        return String(_zip_cstr(cp))                    # up to the first NUL
    end
    return get(ENV, "CLASSPATH", nothing)
end

# PORT: jpl.c jni_create_default_jvm
# DIVERGES: (4)
"Create or find the VM with the class path `CLASSPATH`; false (with a message) on error."
function jni_create_default_jvm(jpl::jpl_statics, ld::PL_local_data{T})::Bool where {T}
    r = jni_create_jvm(jpl, jpl_classpath())
    r < 0 &&
        Sdprintf(Serror(ld)::IOSTREAM, "[JPL: failed to create Java VM (error %d)]\n", r)
    return r >= 0                                       # e.g. 2 -> "JVM already available"
end

# ORIGINAL (S13JPLP12): org.jpl7.fli.Prolog's static initialiser calls `JPL.loadNativeLibrary()`, which upstream finds
# libjpl with; there is no libjpl here. `JPL.setNativeLibraryPath` (public, JPL.java) is given the file of the libjvm
# already loaded, so that the initialiser loads that and succeeds; the natives are then registered.
"Call `org.jpl7.JPL.setNativeLibraryPath(path)`; false when the class or the method is not there."
function jpl_set_native_library(jpl::jpl_statics, env::Ptr{Cvoid}, path::String)::Bool
    cls = @jni_waits ccall(
        jni_function(env, jni_env_slot.FindClass),
        jobject,
        (Ptr{Cvoid}, Cstring),
        env,
        "org/jpl7/JPL"
    )
    cls == C_NULL && return false
    mid = @jni_waits ccall(
        jni_function(env, jni_env_slot.GetStaticMethodID), Ptr{Cvoid},
        (Ptr{Cvoid}, jobject, Cstring, Cstring),
        env, cls, "setNativeLibraryPath", "(Ljava/lang/String;)Ljava/lang/String;"
    )
    mid == C_NULL && return false
    str = ccall(
        jni_function(env, jni_env_slot.NewStringUTF),
        jobject,
        (Ptr{Cvoid}, Cstring),
        env,
        path
    )
    str == C_NULL && return false
    args = jvalue[reinterpret(UInt64, str)]
    @jni_waits ccall(
        jni_function(env, jni_env_slot.CallStaticObjectMethodA), jobject,
        (Ptr{Cvoid}, jobject, Ptr{Cvoid}, Ptr{jvalue}), env, cls, mid, args
    )
    return true
end

# ORIGINAL (S13JPL12): upstream's natives are bound by their symbol names when Java loads libjpl; here they are
# registered when the VM has been started. Without JPL's classes on the class path there is nothing to bind.
"Register the natives of org.jpl7.fli.Prolog; the lookup's exception is cleared when the class is not found."
function _jpl_bind_natives(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Nothing where {T}
    env == C_NULL && return nothing
    lib = jpl_load_libjvm()
    (
        jpl_set_native_library(jpl, env, Base.Libc.Libdl.dlpath(lib)) &&
        jpl_register_natives(jpl, ld, env)
    ) ||
        ccall(jni_function(env, jni_env_slot.ExceptionClear), Cvoid, (Ptr{Cvoid},), env)
    return nothing
end

# PORT: jpl.c jni_ensure_jvm
# DIVERGES: (1), (5)
"The `JNIEnv *` of this thread, starting the Java VM if there is none; `C_NULL` on failure."
function jni_ensure_jvm(jpl::jpl_statics, ld::PL_local_data{T})::Ptr{Cvoid} where {T}
    if jpl.jvm == C_NULL
        if jpl_load_libjvm() == C_NULL
            jpl_no_libjvm(ld)
            return C_NULL
        end
        jni_create_default_jvm(jpl, ld) || return C_NULL
        _jpl_bind_natives(jpl, ld, jni_env(jpl))
    end
    return jni_env(jpl)
end

# ORIGINAL (S13JPL4): C's `LD`, for the callers that hand over the statics only.
"`jni_ensure_jvm` for the current engine."
function jni_ensure_jvm(jpl::jpl_statics)::Ptr{Cvoid}
    ld = PL_current_engine()
    ld === nothing && return jpl.jvm == C_NULL ? C_NULL : jni_env(jpl)
    # A dynamic call: the task's slot does not name the term type, and a direct call would make inference go through the kernel without it.
    return Base.invokelatest(jni_ensure_jvm, jpl, ld)::Ptr{Cvoid}
end

# PORT: jpl.c jni_ensure_jvm_plc
# DIVERGES: (4) of jpl.jl
"`jni_ensure_jvm`."
function jni_ensure_jvm_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return jni_ensure_jvm(_query_gd(ld).jpl, ld) != C_NULL ? FTRUE : FFALSE
end

#                    ******************************
#                    *          jni_void          *
#                    ******************************

# PORT: jpl.c jni_void_0_plc
# DIVERGES: (4) of jpl.jl
"`jni_void(+N)`: the JNI function of index `N` that takes no argument (17, `ExceptionClear`)."
function jni_void_0_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, PL__t0)                      # JNI function index
    n === nothing && return FFALSE
    n == 17 || return FFALSE
    ccall(jni_function(env, jni_env_slot.ExceptionClear), Cvoid, (Ptr{Cvoid},), env)
    return jni_check_exception(jpl, ld, env) ? FTRUE : FFALSE
end

# PORT: jpl.c jni_void_1_plc
# DIVERGES: (4) of jpl.jl
"`jni_void(+N, +Arg1)`: the JNI function of index `N` of one argument (18, `FatalError`)."
function jni_void_1_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, PL__t0)
    n === nothing && return FFALSE
    n == 18 || return FFALSE
    r = false
    c1 = jni_term_to_charP(jpl, ld, PL__t0 + 1)
    if c1 !== nothing
        msg = String(copy(c1))
        ccall(
            jni_function(env, jni_env_slot.FatalError),
            Cvoid,
            (Ptr{Cvoid}, Cstring),
            env,
            msg
        )
        r = true
    end
    return jni_check_exception(jpl, ld, env) && r ? FTRUE : FFALSE
end

# PORT: jpl.c jni_void_2_plc
# DIVERGES: (4) of jpl.jl
"`jni_void(+N, +Arg1, +Arg2)`: upstream has no function of two arguments, so it fails."
function jni_void_2_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    env = jni_ensure_jvm(_query_gd(ld).jpl, ld)
    env == C_NULL && return FFALSE
    PL_get_integer(ld, PL__t0) === nothing && return FFALSE
    return FFALSE
end
