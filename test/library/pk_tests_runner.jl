# ORIGINAL: no swipl-devel counterpart. Runs one upstream test file of a package, unchanged (packages/<p>/test_*.pl, byte for
# byte the pin's), the way upstream's build does: the file is loaded and the predicate it exports under its own name is called,
# which calls run_tests/1 and so fails when a test fails. Included by test/library/test_s13plt_*.jl after term_under_test.jl.

include(joinpath(@__DIR__, "..", "package_files.jl"))

const _PK_PL = joinpath(@__DIR__, "pk_tests_runner.pl")
const _PK_PACKAGES = normpath(joinpath(@__DIR__, "..", "..", "packages"))

"Whether `goal` has an answer in the database of `ld`."
function _pk_holds(ld, ::Type{T}, goal::T)::Bool where {T}
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), goal])
    for _ in LK.query_answers(ld, q; limit=1)
        return true
    end
    return false
end

"""
Whether this process has the `n` Julia threads `what` needs; false with a message and a skipped test when it has not. A
Prolog thread is a Julia task, and one that waits in accept(2), recv(2), connect(2) or poll(2) holds its Julia thread:
with fewer threads than waiting Prolog threads plus one the test never ends.
"""
function pk_enough_threads(n::Int, what::String)::Bool
    Threads.nthreads() >= n && return true
    @info "$what skipped: it needs $n Julia threads, this process has $(Threads.nthreads())"
    @test_skip Threads.nthreads() >= n
    return false
end

"""
Whether this process has the `n` Julia threads the test file `file` needs. When it has not, a Julia of its own with `n`
threads runs the whole file on the reference term type, its success is a test of this process, and the answer is false: the rows
have run. For a file that needs more threads than a CI job has (test/ci_reach.jl counts `pk_enough_threads` as a demand on the
job, this not). The child has the flags of this process but for the coverage, which it does not count, and is ended after
`seconds`.
"""
function pk_own_threads(n::Int, file::String; seconds::Float64=800.0)::Bool
    Threads.nthreads() >= n && return true
    haskey(ENV, "LK_PK_THREADS") && error(
        "$file: started with $(ENV["LK_PK_THREADS"]) Julia threads, it has $(Threads.nthreads())"
    )
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=$n --project=$(Base.active_project()) $file`,
        "LK_PK_THREADS" => string(n),
        "LOGICKERNEL_TERM" => "reference",       # no second kernel is compiled (test/child_run.jl)
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    p = run(ignorestatus(cmd), devnull, RawFD(1), RawFD(2); wait=false)
    ended = timedwait(() -> process_exited(p), seconds) === :ok
    if !ended
        kill(p, Base.SIGTERM)
        timedwait(() -> process_exited(p), 20.0) === :ok || kill(p, Base.SIGKILL)
    end
    @test ended && success(p)
    return false
end

"The ids of the sockets that are open in this process now."
pk_open_sockets()::Set{Int64} = lock(() -> Set{Int64}(keys(LK.NBIO_SOCKETS)), LK.NBIO_LOCK)

"""
End the Prolog threads of `gd` that a test file leaves waiting on a socket (upstream's build ends them with the process):
shutdown(2) of every socket opened since `before` (`pk_open_sockets`) makes accept(2) fail and recv(2) answer the end of file. An
older one is not touched: the table is the process's, and an HTTP server another test file left accepts again after each failure
(library(http/thread_httpd) prints it), for as long as the process runs. Waits at most 20 seconds; whether all threads of `gd` ended.
"""
function pk_stop_sockets(gd::LK.PL_global_data{T}, before::Set{Int64})::Bool where {T}
    fds = lock(LK.NBIO_LOCK) do
        Cint[s.socket for (id, s) in LK.NBIO_SOCKETS if s.socket >= 0 && !(id in before)]
    end
    for fd in fds
        @ccall shutdown(fd::Cint, LK.SHUT_RDWR::Cint)::Cint
    end
    # the thread `gc` (class system) waits for signals, on no socket: it stays
    system = sym_key(lk_sym(T, :system))                    # (a thread's class is an atom, a term of T)
    issystem(i) = i.class !== nothing && sym_key(i.class) == system
    waiting(i) =
        i !== nothing && !issystem(i) && i.task !== nothing &&
        i.task !== current_task() && !istaskdone(i.task)
    return timedwait(() -> !any(waiting, copy(gd.thread.infos)), 20.0) === :ok
end

"The program `pk_prolog_executable` writes: this kernel's `main` on the arguments the script gets, the script's path first. It
adds a line with the name of its own term type to the file `<script>.type`, which `pk_child_types` reads."
const _PK_MAIN = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(popfirst!(ARGS))
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
open(io -> println(io, nameof(T)), ARGS[1] * ".type", "a")
gd = LK.PL_global_data{T}()
LK.setPrologFlag(gd, "executable", LK.FT_ATOM | LK.FF_READONLY, ARGS[1])   # the script, not Julia: a child may start it again
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, ARGS))
"""

"""
Write `dir/swipl`, a shell script that runs this kernel as a program with Prolog's own options, and answer its path. The
flag `executable` of a database made in a Julia process is `julia`, which reads `-f` and `-g` its own way; a test file that
starts `current_prolog_flag(executable, Exe)` again needs a program that does not. The child has this process's flags but for the
coverage: with it each start took about 155 s in CI (test_desktop.pl starts ten), without it a child's start is a few seconds
(thread/test_s13gct7_swipl.jl: 156 s before its child lost the flag, 14.5 s after). The child is Prolog on the REFERENCE term type
whatever type the test file runs on: LogicKernel's precompiled code is that type's, and a child of an alternative type compiles
the kernel anew at each start (CI: 194.5 s a start on `alt`, 9.4 s on `reference`). The type under test is this process's.
The reason is that compile, 194 s at each of the ten starts, and not the time limit of a CI job. The start of a program on the
alternative types is tested in the process itself (the files of test_s13plt_clib.jl on `alt` and `alt_interned`) and by
core_lang/test_maingap1.jl, which runs `main` on every type. `pk_run_test_file` checks that each child was on the reference type.
"""
function pk_prolog_executable(dir::String)::String
    path = joinpath(dir, "swipl")
    term = normpath(joinpath(@__DIR__, "..", "term_under_test.jl"))
    project = dirname(Base.active_project())
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project -e $_PK_MAIN $term`
    write(
        path,
        "#!/bin/sh\nexport LOGICKERNEL_TERM=reference\n" *
        "exec $(Base.shell_escape_posixly(cmd.exec...)) \"\$0\" \"\$@\"\n"
    )
    chmod(path, 0o755)
    return path
end

"The names of the term types the children of the script `dir/swipl` ran on, each as the child itself wrote it, in order."
function pk_child_types(dir::String)::Vector{String}
    file = joinpath(dir, "swipl.type")
    return isfile(file) ? readlines(file) : String[]
end

"""
Load `packages/pkg/file` in a fresh database and call `name/0` in the package's own directory. A file that declares no
plunit unit is run with `plunit=false`; `also` names a predicate of pk_tests_runner.pl that must hold after the run.
A non-empty `units` runs those plunit units alone, in place of `name/0`. `sockets`: the file leaves threads that wait on a
socket, which are ended after the run (`pk_stop_sockets`). `root` holds the directory `pkg`, `prelude` names Prolog files loaded
before the test file (test/core_lang/up_tests_runner.jl). `executable`: the file starts the flag `executable` with Prolog's
options, so the flag is the script of `pk_prolog_executable` (not on Windows, which runs no shell script). `answers`: such a
program has written its term type when the test ends; false where the file does not wait for one. `passed`: the number of tests plunit
must have passed.
"""
function pk_run_test_file(
    ::Type{T},
    pkg::String,
    file::String,
    name::Symbol;
    plunit::Bool=true,
    also::Union{Nothing, Symbol}=nothing,
    units::Vector{Symbol}=Symbol[],
    sockets::Bool=false,
    root::String=_PK_PACKAGES,
    prelude::Vector{String}=String[],
    executable::Bool=false,
    answers::Bool=executable,
    passed::Union{Nothing, Int}=nothing
) where {T}
    dir = joinpath(root, pkg)
    path = joinpath(dir, file)
    @test isfile(path)
    before = pk_open_sockets()
    mktempdir() do tmp
        cd(dir) do
            gd = LK.PL_global_data{T}()
            gd.halt_exit = false
            executable && !Sys.iswindows() &&
                LK.setPrologFlag(
                    gd, "executable", LK.FT_ATOM | LK.FF_READONLY, pk_prolog_executable(tmp)
                )
            ld = LK.PL_local_data{T}(gd)
            st, ball = LK.load_file!(gd, ld, _PK_PL)
            @test st === :ok && ball === nothing
            @test _pk_holds(
                ld, T, LK.mk_expr(T, T[lk_sym(T, :pk_tmp_dir), lk_sym(T, Symbol(tmp))])
            )
            for f in prelude
                st, ball = LK.load_file!(gd, ld, f)
                @test st === :ok && ball === nothing
            end
            st, ball = LK.load_file!(gd, ld, path)
            @test st === :ok && ball === nothing
            plunit && @test _pk_holds(ld, T, lk_sym(T, :pk_has_units))
            goal = name
            if !isempty(units)
                driver = joinpath(tmp, "pk_units.pl")
                write(driver, "pk_units :- plunit:run_tests([$(join(units, ','))]).\n")
                st, ball = LK.load_file!(gd, ld, driver)
                @test st === :ok && ball === nothing
                goal = :pk_units
            end
            @test _pk_holds(ld, T, lk_sym(T, goal))
            passed === nothing || @test _pk_holds(
                ld, T, LK.mk_expr(T, T[lk_sym(T, :pk_passed), lk_gnd(T, Int64(passed))])
            )
            also === nothing || @test _pk_holds(ld, T, lk_sym(T, also))
            sockets && @test pk_stop_sockets(gd, before)
            if executable && !Sys.iswindows()
                types = pk_child_types(tmp)
                want = string(
                    nameof(LK.Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}})
                )
                answers && @test !isempty(types)
                @test all(==(want), types)
            end
        end
    end
    return nothing
end
