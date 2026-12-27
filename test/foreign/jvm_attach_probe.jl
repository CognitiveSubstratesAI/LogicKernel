# ORIGINAL: no swipl-devel counterpart. A program of its own, started by `jpl_attach_probe` (test/library/jpl_test_classes.jl)
# in a process of its own: does Java's machine attach the OS thread when the caller runs on the stack of a Julia task?
# LogicKernel is not loaded. Argument: the path of libjvm.so. Linux.
#
# One line for each attach: `[jvm-probe] case=<case> copied=<0|1> thread=<n> getenv=<n> rc=<n> sp=… stack=…-… inside=<Bool>`.
# `rc` is the answer of AttachCurrentThread (0 JNI_OK, -1 JNI_ERR), `getenv` that of GetEnv before it (-2: not attached),
# `stack` the OS thread's own stack (what HotSpot's os::current_stack_base_and_size reads), `inside` whether the caller was on it.
#   root     the root task, on the thread that made the VM, detached first
#   task     a task as src/pl-thread.jl starts a Prolog thread. With JULIA_COPY_STACKS=1 it runs on the thread's stack by copying
#   gcsafe   such a task, the call made with `@ccall gc_safe=true`
#   pthread  a thread of pthread_create that Julia adopts, which is how upstream starts a Prolog thread
const Libdl = Base.Libc.Libdl             # no package is loaded: the load path of a test process may hold no stdlib

const JNI_VERSION = 0x00010008 % Cint
const JNI_OK = Cint(0)
const JNI_EDETACHED = Cint(-2)

struct InitArgs                            # <jni.h> JavaVMInitArgs
    version::Cint
    nOptions::Cint
    options::Ptr{Cvoid}
    ignoreUnrecognized::UInt8
end

const VM = Ref{Ptr{Cvoid}}(C_NULL)
const COPIED = get(ENV, "JULIA_COPY_STACKS", "0") == "1" ? 1 : 0

"The function `i` of the JNI invocation interface: 4 AttachCurrentThread, 5 DetachCurrentThread, 6 GetEnv."
vm_function(i::Int)::Ptr{Cvoid} = unsafe_load(
    unsafe_load(Ptr{Ptr{Ptr{Cvoid}}}(VM[])), i + 1
)

@noinline stack_pointer()::UInt =
    UInt(ccall("llvm.frameaddress.p0", llvmcall, Ptr{Cvoid}, (Int32,), Int32(0)))

"The lowest address of this OS thread's own stack and the one above its end."
function stack_bounds()::Tuple{UInt, UInt}
    attr = zeros(UInt8, 256)               # larger than any pthread_attr_t of glibc
    low = Ref{Ptr{Cvoid}}(C_NULL)
    size = Ref{Csize_t}(0)
    self = @ccall pthread_self()::Ptr{Cvoid}
    rc = @ccall pthread_getattr_np(self::Ptr{Cvoid}, attr::Ptr{UInt8})::Cint
    rc == 0 || return (UInt(0), UInt(0))
    @ccall pthread_attr_getstack(
        attr::Ptr{UInt8}, low::Ref{Ptr{Cvoid}}, size::Ref{Csize_t}
    )::Cint
    @ccall pthread_attr_destroy(attr::Ptr{UInt8})::Cint
    return (UInt(low[]), UInt(low[]) + UInt(size[]))
end

function attach(what::String; gcsafe::Bool=false)::Nothing
    env = Ref{Ptr{Cvoid}}(C_NULL)
    sp = stack_pointer()
    low, high = stack_bounds()
    had = @ccall $(vm_function(6))(
        VM[]::Ptr{Cvoid}, env::Ref{Ptr{Cvoid}}, JNI_VERSION::Cint
    )::Cint
    f = vm_function(4)
    rc = had
    if had == JNI_EDETACHED
        rc = if gcsafe
            @ccall gc_safe = true $f(
                VM[]::Ptr{Cvoid}, env::Ref{Ptr{Cvoid}}, C_NULL::Ptr{Cvoid}
            )::Cint
        else
            @ccall $f(VM[]::Ptr{Cvoid}, env::Ref{Ptr{Cvoid}}, C_NULL::Ptr{Cvoid})::Cint
        end
    end
    println(
        "[jvm-probe] case=$what copied=$COPIED thread=$(Threads.threadid()) getenv=$had rc=$rc ",
        "sp=0x$(string(sp; base=16)) stack=0x$(string(low; base=16))-0x$(string(high; base=16)) ",
        "inside=$(low <= sp < high)"
    )
    flush(stdout)
    # the next case on this OS thread attaches anew
    if had == JNI_EDETACHED && rc == JNI_OK
        @ccall $(vm_function(5))(VM[]::Ptr{Cvoid})::Cint
    end
    return nothing
end

on_pthread(::Ptr{Cvoid})::Ptr{Cvoid} = (attach("pthread"); C_NULL)

function main(path::String)::Cint
    lib = Libdl.dlopen(path, Libdl.RTLD_GLOBAL | Libdl.RTLD_NOW)
    env = Ref{Ptr{Cvoid}}(C_NULL)
    args = Ref(InitArgs(JNI_VERSION, 0, C_NULL, 1))
    rc = @ccall $(Libdl.dlsym(lib, :JNI_CreateJavaVM))(
        VM::Ref{Ptr{Cvoid}}, env::Ref{Ptr{Cvoid}}, args::Ref{InitArgs}
    )::Cint
    println("[jvm-probe] JNI_CreateJavaVM copied=$COPIED julia=$VERSION rc=$rc")
    flush(stdout)
    rc == JNI_OK || return Cint(1)
    @ccall $(vm_function(5))(VM[]::Ptr{Cvoid})::Cint
    attach("root")
    for _ in 1:4
        wait(Threads.@spawn :default attach("task"))
    end
    for _ in 1:4
        wait(Threads.@spawn :default attach("gcsafe"; gcsafe=true))
    end
    tid = Ref{Ptr{Cvoid}}(C_NULL)
    start = @cfunction(on_pthread, Ptr{Cvoid}, (Ptr{Cvoid},))
    if (@ccall pthread_create(
        tid::Ref{Ptr{Cvoid}}, C_NULL::Ptr{Cvoid}, start::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}
    )::Cint) == 0
        @ccall gc_safe = true pthread_join(tid[]::Ptr{Cvoid}, C_NULL::Ptr{Cvoid})::Cint
    end
    println("[jvm-probe] END copied=$COPIED")
    flush(stdout)
    return Cint(0)
end

# `_exit`: the VM's own threads are not waited for
@ccall _exit(main(ARGS[1])::Cint)::Cvoid
