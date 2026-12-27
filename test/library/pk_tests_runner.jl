# ORIGINAL: no swipl-devel counterpart. Runs one upstream test file of a package, unchanged (packages/<p>/test_*.pl, byte for
# byte the pin's), the way upstream's build does: the file is loaded and the predicate it exports under its own name is called,
# which calls run_tests/1 and so fails when a test fails. Included by test/library/test_s13plt_*.jl after term_under_test.jl.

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
End the Prolog threads of `gd` that a test file leaves waiting on a socket (upstream's build ends them with the process):
shutdown(2) of every socket still open makes accept(2) fail and recv(2) answer the end of file. Waits at most 20 seconds;
whether all of them ended.
"""
function pk_stop_sockets(gd)::Bool
    fds = lock(LK.NBIO_LOCK) do
        Cint[s.socket for s in values(LK.NBIO_SOCKETS) if s.socket >= 0]
    end
    for fd in fds
        @ccall shutdown(fd::Cint, LK.SHUT_RDWR::Cint)::Cint
    end
    # the thread `gc` (class system) waits for signals, on no socket: it stays
    waiting(i) =
        i !== nothing && i.class !== :system && i.task !== nothing &&
        i.task !== current_task() && !istaskdone(i.task)
    return timedwait(() -> !any(waiting, copy(gd.thread.infos)), 20.0) === :ok
end

"""
Load `packages/pkg/file` in a fresh database and call `name/0` in the package's own directory. A file that declares no
plunit unit is run with `plunit=false`; `also` names a predicate of pk_tests_runner.pl that must hold after the run.
A non-empty `units` runs those plunit units alone, in place of `name/0`. `sockets`: the file leaves threads that wait on a
socket, which are ended after the run (`pk_stop_sockets`).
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
) where {T}
    dir = joinpath(_PK_PACKAGES, pkg)
    path = joinpath(dir, file)
    @test isfile(path)
    mktempdir() do tmp
        cd(dir) do
            gd = LK.PL_global_data{T}()
            gd.halt_exit = false
            ld = LK.PL_local_data{T}(gd)
            st, ball = LK.load_file!(gd, ld, _PK_PL)
            @test st === :ok && ball === nothing
            @test _pk_holds(
                ld, T, LK.mk_expr(T, T[lk_sym(T, :pk_tmp_dir), lk_sym(T, Symbol(tmp))])
            )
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
            also === nothing || @test _pk_holds(ld, T, lk_sym(T, also))
            sockets && @test pk_stop_sockets(gd)
        end
    end
    return nothing
end
