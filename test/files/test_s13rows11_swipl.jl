# ORIGINAL: a differential of the open(2) of a FIFO and of a large write(2) to a pipe, under a signal, with swipl (os/pl-stream.c Sopen_file,
# Swrite_file, S__flushbuf).
# test/files/test_s13rows11_swipl.jl — the rows are test_s13rows11_swipl.pl, run by its all/1 in a fresh directory; the .out holds
# swipl 11.1.0's lines (af9e2e7e). The white-box testsets are the waits themselves: they leave the Julia thread to the other tasks.
# NOT RUN: written edit-only
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _R11_PL = joinpath(@__DIR__, "test_s13rows11_swipl.pl")
const _R11_OUT = joinpath(@__DIR__, "test_s13rows11_swipl.out")

# the text of the atom that all/1 of the program answers, run in a fresh directory
function _r11_all()::String
    gd = LK.PL_global_data{_R11}()
    ld = LK.PL_local_data{_R11}(gd)
    st, _ = LK.load_file!(gd, ld, _R11_PL)
    st === :ok || return "not loaded"
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_R11, :all)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_R11, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = mktempdir(d -> cd(() -> LK.PL_next_solution(gd, ld, qid), d))
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        LK.RemoveTemporaryFiles(gd)     # as swipl at its halt: the next database gives the same names, and mkfifo fails on one that is there
    end
end

function _r11_env()
    gd = LK.PL_global_data{_R11}()
    return gd, LK.PL_local_data{_R11}(gd)
end

_r11_blocks(fd::Integer) =
    (
        ccall(:fcntl, Cint, (Cint, Cint, Cint...), fd, 3, 0) &    # F_GETFL
        Int(Base.Filesystem.JL_O_NONBLOCK)
    ) == 0

# Run `f` with the shell program `script` beside it, which ends a wait that would never end: it acts only after the sleep it starts
# with, well above what `f` takes on a slow runner, and is killed when `f` returns. The testset then fails on the time. The kill
# reaches the shell alone, so the script ends the sleep it started (`_r11_sleep`).
function _r11_bounded(f, script::String, secs::Int; stdin=devnull, label::String)::Nothing
    p = run(
        pipeline(`sh -c $script`; stdin=stdin, stdout=devnull, stderr=devnull); wait=false
    )
    t0 = time()
    try
        f()
    finally
        kill(p)
        wait(p)
    end
    time() - t0 < secs || println(stderr, "  ", label, " ended by the watchdog")
    @test time() - t0 < secs
    return nothing
end

# a sleep of `secs` seconds that ends with its shell when the shell is killed
_r11_sleep(secs::Int)::String = "s=; trap '[ -n \"\$s\" ] && kill \$s; exit 0' TERM; sleep $secs </dev/null & s=\$!; wait \$s"

# after `secs` seconds, give each FIFO of `glob` its other end for a moment, again and again
_r11_release(glob::String, secs::Int)::String = """
    $(_r11_sleep(secs)); i=0
    while [ \$i -lt 200 ]; do
        for f in $glob; do [ -p "\$f" ] && : <>"\$f"; done
        sleep 1; i=\$((i+1))
    done"""

if Sys.islinux()
    @testset "S13ROWS11: the open of a FIFO and a large write under a signal == swipl 11.1.0's" begin
        want = split(chomp(read(_R11_OUT, String)), '\n')
        # 900 s: all/1 took 350 s where nothing was compiled beforehand (alt_interned, -O0, a loaded machine), and a release
        # while the rows run changes their answers
        answer = Ref("")
        fifos = "'$(tempdir())'/swipl_ff_$(getpid())_*"       # tmp_file/2's FIFOs of this process
        _r11_bounded(
            () -> (answer[] = _r11_all()), _r11_release(fifos, 900), 900; label="all/1"
        )
        got = split(chomp(answer[]), '\n')
        @test length(want) == 11
        @test length(got) == length(want)
        for (g, w) in zip(got, want)
            @test g == w
        end
    end

    @testset "S13ROWS11: the wait for a FIFO's other end" begin
        gd, ld = _r11_env()
        dir = mktempdir()
        path = joinpath(dir, "ff")
        @test ccall(:mkfifo, Cint, (Cstring, Cuint), path, 0o600) == 0
        _r11_bounded(_r11_release("'$path'", 60), 60; label="the waits") do
            @test LK.S__is_fifo(path, 'r') && LK.S__is_fifo(path, 'w')
            @test !LK.S__is_fifo(dir, 'r') && !LK.S__is_fifo(joinpath(dir, "none"), 'r')
            sig = LK.SIGMASK_MASK(10)
            @atomic ld.gc.sig_pending |= sig
            for op in ('r', 'w', 'a', 'u')
                @test LK.S__openfd(path, op, Int(0o666)) == Int(Libc.EINTR)
            end
            @atomic ld.gc.sig_pending &= ~sig
            # both ends on this very Julia thread
            reader = @async LK.S__openfd(path, 'r', Int(0o666))
            sleep(0.1)
            @test !istaskdone(reader)
            w = LK.S__openfd(path, 'w', Int(0o666))
            @test w isa IOStream
            @test timedwait(() -> istaskdone(reader), 30.0) === :ok     # (no byte was written)
            if w isa IOStream && istaskdone(reader)
                r = fetch(reader)
                @test r isa IOStream
                @test _r11_blocks(LK.S__iofd(w)) && _r11_blocks(LK.S__iofd(r))
                close(w)
                close(r)
            end
        end
    end

    @testset "S13ROWS11: more bytes than a pipe takes leave the Julia thread to the reader" begin
        gd, ld = _r11_env()
        ends = zeros(Cint, 2)
        @test ccall(:pipe, Cint, (Ptr{Cint},), ends) == 0
        # no process started below may inherit an end: the last row asks for EPIPE once this process closed the reading one
        for fd in ends
            ccall(:fcntl, Cint, (Cint, Cint, Cint...), fd, 2, 1)    # F_SETFD, FD_CLOEXEC
        end
        h = LK.Sjulia_io(Base.fdio(ends[2], true), true)
        data = UInt8[i % 251 for i in 1:300_000]
        @test LK.S__write_step(h, ends[2], length(data)) == LK.S_PIPE_ROOM
        @test LK.S__write_step(h, ends[2], 100) == 100
        mktemp() do _, io                                           # a file takes them all in one call
            f = LK.Sjulia_io(io, false)
            @test LK.S__write_step(f, LK.S__iofd(io), length(data)) == length(data)
        end
        # should the write hold the Julia thread, another process empties the pipe after 60 s (its sleep does not hold the pipe)
        drain = run(
            pipeline(
                `sh -c $(_r11_sleep(60) * "; trap - TERM; exec cat >/dev/null")`;
                stdin=Base.fdio(ends[1]), stdout=devnull, stderr=devnull
            ); wait=false
        )
        writer = @async LK.Swrite_julia_io(h, data, 1, length(data))
        got = UInt8[]
        try
            buf = zeros(UInt8, 1 << 16)
            fds = [LK._PollFd(ends[1], LK._POLLIN, Cshort(0))]
            t0 = time()
            while length(got) < length(data) && time() - t0 < 30
                yield()
                ccall(:poll, Cint, (Ptr{Cvoid}, Culong, Cint), fds, 1, 0) == 1 || continue
                n = ccall(
                    :read, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), ends[1], buf, length(buf)
                )
                append!(got, view(buf, 1:Int(n)))
            end
        finally
            kill(drain)                                             # it holds the reading end
            wait(drain)
        end
        same = got == data                                          # (not printed: 300 000 bytes)
        @test same
        @test timedwait(() -> istaskdone(writer), 30.0) === :ok
        istaskdone(writer) && @test fetch(writer) == length(data)
        # the reader is gone
        ccall(:close, Cint, (Cint,), ends[1])
        @test LK.Swrite_julia_io(h, data, 1, length(data)) == -1
        @test Libc.errno() == Libc.EPIPE
        close(h.io)
    end
end
