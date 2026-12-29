# ORIGINAL: white-box tests of pl-cstack.c's registration table, round_pages and the addr2line(1) family (CSTACK1b: addr2line_popen, a2l_stop, a2l_socketpair, a2l_start, a2l_find, a2l_query, addr2line_server, addr2line2)
# test/core_lang/test_cstack1.jl — CSTACK1b's rows. Expected values: the table and the description format come from swipl 10.1.20
# (evidence/CSTACK1/probe_cbtrace.out: `c_backtrace_clear/0` and `c_backtrace_print/1` are not defined in a release build, so the table is empty;
# evidence/CSTACK1/probe_addr2line.out: `pl_atom_length2_va() at pl-prims.c:?`, the description `addr2line2` builds from addr2line(1)'s two lines).
# The object-file answers are taken from the real tool: each test asks the SAME addr2line(1) binary through an independent `read` of its
# two lines and derives the expected description from them by the rule of pl-cstack.c:1235-1250 (function + "()", " at " + location unless it starts with
# '?'), and also pins the one value that does not depend on the installed libc's debug data: the function name (`abs`).
# The server's bookkeeping (slots, `next`, owner, stop, restart) is derived by hand from the C (pl-cstack.c:1373-1440).
# UNTESTED on the kernel: written without a compile, the gate decides.
# TERM TYPES PER CHUNK: REFERENCE — no function here takes or builds a term; it runs once for each of the three types in CI and at milestones.
using Test, LogicKernel
const LK = LogicKernel
# the test project does not list the standard library Libdl
const Libdl = Base.Libc.Libdl

# the object file and the offset of libc's `abs` (what `dladdr` gives upstream's `addr2line`); nothing on a platform without addr2line(1)
function _abs_of_libc()
    (Sys.islinux() && Sys.which("addr2line") !== nothing) || return nothing
    addr = Libdl.dlsym(Libdl.dlopen("libc.so.6"), :abs)
    info = Ref{NTuple{4, Ptr{Cvoid}}}()
    ccall(:dladdr, Cint, (Ptr{Cvoid}, Ptr{NTuple{4, Ptr{Cvoid}}}), addr, info) == 0 &&
        return nothing
    fname = unsafe_string(Ptr{UInt8}(info[][1]))
    return (fname, UInt64(UInt(addr)) - UInt64(UInt(info[][2])))
end
const _ABS = _abs_of_libc()

# the description upstream builds from the tool's two lines, derived here without `read_addr2line`
function _expected(fname::String, off::UInt64)::String
    lines = readlines(`addr2line -fe $fname $(LK._cstack_fmt_ptr(off))`)
    return string(lines[1], "()", startswith(lines[2], "?") ? "" : string(" at ", lines[2]))
end

@testset "CSTACK1b: BeginPredDefs(cbtrace) is an empty table (swipl 10.1.20: no c_backtrace_clear/0, c_backtrace_print/1)" begin
    @test LK.PL_predicates_from_cbtrace === ()
    @test isempty(LK.PL_predicates_from_cbtrace)
    # the two predicates exist only under O_DEBUG && BTRACE_DONE (pl-cstack.c:888-921): nothing of that name is defined
    @test !isdefined(LK, :c_backtrace_clear) && !isdefined(LK, :c_backtrace_print)
end

@testset "CSTACK1b: round_pages rounds up to the page size" begin
    ps = UInt64(Sys.PAGESIZE)
    @test LK._cstack_round_pages(UInt64(0)) == 0
    @test LK._cstack_round_pages(UInt64(1)) == ps
    @test LK._cstack_round_pages(ps - 1) == ps
    @test LK._cstack_round_pages(ps) == ps
    @test LK._cstack_round_pages(ps + 1) == 2ps
    @test LK._cstack_round_pages(5ps - 3) == 5ps
end

@testset "CSTACK1b: ADDR2LINE_CMD, with %p as glibc prints it" begin
    @test LK._cstack_addr2line_cmd("/x/libfoo.so", UInt64(0x1f4)) ==
        "addr2line -fe \"/x/libfoo.so\" 0x1f4"
    @test LK._cstack_addr2line_cmd("a b.so", UInt64(0)) == "addr2line -fe \"a b.so\" (nil)"
    @test LK.MAXCMD == 1024 && LK.A2L_SERVERS == 4
end

@testset "CSTACK1b: addr2line_popen" begin
    # the same two lines through the line parser, as swipl's probe prints them (evidence/CSTACK1/probe_addr2line.out)
    @test LK.read_addr2line(IOBuffer("pl_atom_length2_va\npl-prims.c:?\n"), 1024) ==
        (true, "pl_atom_length2_va() at pl-prims.c:?")
    # a command of MAXCMD bytes or more is not run (pl-cstack.c:1262: `len < sizeof(cmd)`)
    @test LK.addr2line_popen("x"^2000, UInt64(1), 1024) == (false, "")
    if _ABS === nothing
        @info "CSTACK1b: no addr2line(1) here, the object-file rows are not run"
    else
        fname, off = _ABS
        ok, desc = LK.addr2line_popen(fname, off, 1024)
        @test ok
        @test desc == _expected(fname, off)
        @test startswith(desc, "abs()")
        # an address with no symbol: the tool says `??` and `??:0`, which is `??()` without a location
        @test LK.addr2line_popen(fname, UInt64(1), 1024) == (true, "??()")
        # the description is cut at the buffer: `size` 4 keeps 3 bytes, and `abs()` does not fit (`o+len >= ebuf`)
        @test LK.addr2line_popen(fname, off, 4) == (false, "")
    end
end

@testset "CSTACK1b: a2l_socketpair makes two distinct open descriptors" begin
    ok, a, b = LK.a2l_socketpair()
    @test ok
    @test a > 2 && b > 2 && a != b
    LK._cstack_close_fd(a)
    LK._cstack_close_fd(b)
end

@testset "CSTACK1b: a2l_query on a slot with no connection is a broken connection" begin
    @test LK.a2l_query(LK.a2l_server(), UInt64(1), 1024) == (-1, "")
    s = LK.a2l_server()
    @test s.fname === nothing && s.in === nothing && s.proc === nothing && s.owner == 0
    st = LK.a2l_state()
    @test length(st.servers) == 4 && st.next == 0 &&
        all(x -> x.fname === nothing, st.servers)
    # stopping a free slot does nothing
    @test LK.a2l_stop(s) === nothing
end

if _ABS !== nothing
    fname, off = _ABS
    me = Base.Libc.getpid()

    @testset "CSTACK1b: addr2line_server starts one process per object file and reuses it" begin
        st = LK.a2l_state()
        rc, desc = LK.addr2line_server(st, fname, off, 1024)
        @test rc == 1
        @test desc == _expected(fname, off)
        s1 = st.servers[1]
        @test s1.fname == fname && s1.owner == me && s1.pid != 0
        @test st.next == 1                       # the slot after the one used
        proc1 = s1.proc
        # the same object file again: the same server, no new process, no new slot
        rc2, desc2 = LK.addr2line_server(st, fname, UInt64(1), 1024)
        @test (rc2, desc2) == (1, "??()")
        @test st.servers[1].proc === proc1 && st.next == 1
        @test all(x -> x.fname === nothing, st.servers[2:4])
        # a2l_find answers the same slot
        @test LK.a2l_find(st, fname) === s1
        # the lock is free again after a call
        @test trylock(st.lock)
        unlock(st.lock)
        LK.a2l_stop(s1)
        @test s1.fname === nothing && s1.in === nothing && s1.proc === nothing
        @test process_exited(proc1)              # the server exits on EOF and a2l_stop waited for it
        @test LK.a2l_stop(s1) === nothing        # a stopped slot: nothing again
    end

    @testset "CSTACK1b: a2l_find takes the slots in turn and replaces the oldest after four" begin
        mktempdir() do dir
            links = String[]
            for i in 1:5
                l = joinpath(dir, "l$(i).so")
                symlink(realpath(fname), l)
                push!(links, l)
            end
            st = LK.a2l_state()
            procs = Union{Nothing, Base.Process}[]
            for i in 1:4
                s = LK.a2l_find(st, links[i])
                @test s === st.servers[i]
                @test s.fname == links[i]
                push!(procs, s.proc)
            end
            @test st.next == 0                   # wrapped (a2l_next = (3+1) % 4)
            # the fifth file replaces slot 1: its old process is stopped and waited for
            s5 = LK.a2l_find(st, links[5])
            @test s5 === st.servers[1] && s5.fname == links[5]
            @test process_exited(procs[1])
            @test s5.proc !== procs[1]
            @test st.next == 1
            @test !process_exited(procs[2]) && st.servers[2].fname == links[2]
            for s in st.servers
                LK.a2l_stop(s)
            end
            @test all(p -> process_exited(p), procs)
            @test all(x -> x.fname === nothing, st.servers)
        end
    end

    @testset "CSTACK1b: a server of another process is discarded by a2l_find (pl-cstack.c:1394)" begin
        st = LK.a2l_state()
        s1 = LK.a2l_find(st, fname)
        proc1 = s1.proc
        s1.owner = Int32(me + 1)                 # as after a fork(): not our child
        s2 = LK.a2l_find(st, fname)              # the file is the same, but the server is not ours: stopped, a new one in slot 2
        @test s1.fname === nothing
        @test s2 === st.servers[2] && s2.fname == fname
        wait(proc1)                              # the test reaps what a2l_stop was not allowed to
        @test process_exited(proc1)
        LK.a2l_stop(s2)
    end

    @testset "CSTACK1b: a dead server is stopped and addr2line2 falls back to popen" begin
        st = LK.a2l_state()
        @test LK.addr2line2(st, fname, off, 1024) == (true, _expected(fname, off))
        s1 = st.servers[1]
        proc1 = s1.proc
        kill(proc1)
        wait(proc1)
        # the query finds the connection broken (-1): the slot is stopped, and addr2line2 asks popen instead
        ok, desc = LK.addr2line2(st, fname, off, 1024)
        @test ok && desc == _expected(fname, off)
        @test s1.fname === nothing
        # the next call starts a new server in the next slot
        @test LK.addr2line2(st, fname, off, 1024) == (true, _expected(fname, off))
        @test st.servers[2].fname == fname
        for s in st.servers
            LK.a2l_stop(s)
        end
    end

    @testset "CSTACK1b: a busy or recursive call does not wait: -1, and addr2line2 uses popen" begin
        st = LK.a2l_state()
        lock(st.lock)
        try
            @test LK.addr2line_server(st, fname, off, 1024) == (-1, "")
            @test all(x -> x.fname === nothing, st.servers)     # no server was started
            @test LK.addr2line2(st, fname, off, 1024) == (true, _expected(fname, off))
            @test all(x -> x.fname === nothing, st.servers)
        finally
            unlock(st.lock)
        end
    end

    # pl-cstack.c:1436 a2l_query: `return ferror(s->in) || feof(s->in) ? -1 : 0;`, no read. A live server's answer that does not fit
    # the buffer gives 0 at once. The time limit ends the server, so that a query that waits fails and does not hang.
    @testset "CSTACK1b: an answer that does not fit the buffer is 0 at once, the server stays" begin
        st = LK.a2l_state()
        s = LK.a2l_find(st, fname)
        t = @async LK.a2l_query(s, off, 3)
        done = timedwait(() -> istaskdone(t), 10.0; pollint=0.01) === :ok
        @test done
        done || kill(s.proc)
        @test fetch(t) == (0, "")
        @test process_running(s.proc)
        LK.a2l_stop(s)
    end

    @testset "CSTACK1b: a file addr2line cannot open gives no description" begin
        st = LK.a2l_state()
        rc, desc = LK.addr2line_server(st, "/nonexistent/lk-cstack1.so", UInt64(1), 1024)
        # the server starts (exec succeeds) and exits on the missing file: a read finds the end of the stream
        @test rc == -1 && desc == ""
        @test all(x -> x.fname === nothing, st.servers)         # stopped on the broken connection
    end
end

if _ABS !== nothing
    fname, off = _ABS

    # pl-cstack.c:1260 (af9e2e7e) addr2line_popen: the command is run only when `len > 0 && len < sizeof(cmd)`
    @testset "CSTACK1b: addr2line_popen runs no command of MAXCMD bytes or more, though it would succeed" begin
        mktempdir() do dir
            deep = joinpath(dir, ntuple(_ -> "d"^200, 6)...)
            mkpath(deep)
            long = joinpath(deep, "l.so")
            symlink(realpath(fname), long)
            @test LK.MAXCMD <= ncodeunits(LK._cstack_addr2line_cmd(long, off)) <
                2 * LK.MAXCMD
            @test readlines(`addr2line -fe $long $(LK._cstack_fmt_ptr(off))`)[1] == "abs"   # the tool answers
            @test LK.addr2line_popen(long, off, 4096) == (false, "")
            @test LK.addr2line_popen(fname, off, 4096) == (true, _expected(fname, off))
        end
    end

    # pl-cstack.c:1472-1478 (af9e2e7e) addr2line2: `if ( rc >= 0 ) return rc;`, else addr2line_popen. White box: the slot's name is
    # changed to no file, so only the running server (of libc) can answer for it; a second process would give nothing.
    @testset "CSTACK1b: addr2line2 takes the server's answer and starts no second process" begin
        st = LK.a2l_state()
        s = LK.a2l_find(st, fname)
        other = "/nonexistent/lk-cstack1-served.so"
        s.fname = other
        @test LK.addr2line_popen(other, off, 1024) == (false, "")
        @test LK.addr2line2(st, other, off, 1024) == (true, _expected(fname, off))
        LK.a2l_stop(s)
    end
end
