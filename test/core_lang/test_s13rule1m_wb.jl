# ORIGINAL: S13RULE1M — notes whose reason was no reason, written as the C has them; on every term type.
#   * pl-os.c CpuCount :371: the processors `sysconf` counts, whatever Julia was told
#   * pl-os.c System :3104, :3112, :3170: the terminals of the user streams are saved for the time of a shell
#   * pl-cstack.c sigCrashHandler :826: the process ends by the signal
#   * pl-init.c PL_initialise :1555, :1619: `swipl -o state -b file` writes a state. swipl 11.1.0: status 0 and the message
#     m('Boot compilation has created ~w~n', '<none>'); status 1 for a file that is not there; the process ended by signal 6 for a
#     state it cannot create, and for a file without `$load_additional_boot_files` (the state file is there then)
#   * pl-locale.c updateLocale: setlocale/3 changes the locale of the streams that are open. swipl 11.1.0 writes "1234567 1,234,567 1234567"
# The rest is read from the C at af9e2e7e. NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-init.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, and its local data."
function _m1_dbs()
    db = _RDB()
    db.gd.halt_exit = false
    empty!(db.gd.halt_exited)
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

@testset "CpuCount asks the system (pl-os.c)" begin
    n = LK.CpuCount()
    was = Sys.CPU_THREADS
    try
        Core.eval(Base.Sys, :(CPU_THREADS = $(n + 95)))                     # what JULIA_CPU_THREADS does at the start
        @test LK.CpuCount() == n
    finally
        Core.eval(Base.Sys, :(CPU_THREADS = $was))
    end
end

"How many descriptors of this process are open on the file `name`."
_m1_open_on(name::String)::Int = count(readdir("/proc/self/fd"; join=true)) do f
    return islink(f) && readlink(f) == name
end

if Sys.islinux()
    @testset "a shell keeps a duplicate of each user stream's terminal while it runs (pl-os.c System)" begin
        _, gd, ld = _m1_dbs()
        streams = (LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld))
        m = Int(ccall(:posix_openpt, Cint, (Cint,), 0x2 | 0x100))           # O_RDWR | O_NOCTTY
        @test m >= 0
        @test ccall(:grantpt, Cint, (Cint,), m) == 0 &&
            ccall(:unlockpt, Cint, (Cint,), m) == 0
        buf = zeros(UInt8, 4096)
        @test ccall(:ptsname_r, Cint, (Cint, Ptr{UInt8}, Csize_t), m, buf, length(buf)) == 0
        name = String(buf[1:(findfirst(==(0x00), buf) - 1)])
        s = LK._c_open(name, LK.O_RDWR | LK.O_NOCTTY)
        @test s >= 0
        old = map(x -> x.fileno, streams)
        out = tempname()
        try
            foreach(x -> (x.fileno = s), streams)
            before = _m1_open_on(name)
            @test before >= 1
            script = "for f in /proc/$(getpid())/fd/*; do readlink \$f; done > $out"
            @test LK.System(ld, script) == 0
            @test count(==(name), readlines(out)) == before + 3             # save_ctty
            @test _m1_open_on(name) == before                               # restore_ctty closed them
            LK.setPrologFlag(gd, "posix_shell", LK.FT_ATOM, "/no/such/shell")
            LK.System(ld, "true")
            @test _m1_open_on(name) == before                               # close_ctty, where no shell was started
        finally
            foreach((x, o) -> (x.fileno = o), streams, old)
            LK._c_close(s)
            LK._c_close(m)
            rm(out; force=true)
        end
    end

    # the program of a process of its own: a started system; SIGALRM is ignored when signal 8 is reported, and an exit hook writes its action
    program = raw"""
    using Test, LogicKernel
    const LK = LogicKernel
    include(ARGS[1])
    const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
    function hook(status::Cint, ::Ptr{Cvoid})::Cint
        old = zeros(UInt, 32)
        ccall(:sigaction, Cint, (Cint, Ptr{Cvoid}, Ptr{UInt}), 14, C_NULL, old)
        println("hook ", status, " alarm ", old[1])
        flush(stdout)
        return 0
    end
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    LK.PL_initialise!(gd, ld, ["swipl", "-q", "-f", "none", "-F", "none"]; os_signals=true)
    LK.set_sighandler(gd.signals_handlers[1].os, 14, LK.OSIG_IGN)
    LK.register_halt(gd.os_exit_hooks, @cfunction(hook, Cint, (Cint, Ptr{Cvoid})), C_NULL)
    LK.sigCrashHandler(gd, ld, 8)
    println("returned")
    """
    @testset "a fatal signal ends the process by that signal (pl-cstack.c sigCrashHandler)" begin
        term = joinpath(@__DIR__, "..", "term_under_test.jl")
        project = dirname(Base.active_project())
        out, err = IOBuffer(), IOBuffer()
        cmd = addenv(
            `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project -e $program $term`,
            "LOGICKERNEL_TERM" => "reference"
        )
        p, pid = lk_run_child("S13RULE1M sigCrashHandler", cmd; stdout=out, stderr=err)
        @test p.termsignal == 8
        @test String(take!(out)) == "hook 136 alarm 0\n"
        @test occursin("Killing $pid with default signal handlers\n", String(take!(err)))
    end
end

"The statuses `swipl -q -o prc -b file` ends with, and the database that was started."
function _m1_boot(prc::String, file::String)
    _, gd, ld = _m1_dbs()
    rc = try
        LK.PL_initialise!(gd, ld, ["swipl", "-q", "-o", prc, "-b", file])
    catch e
        e isa LK.ProcessEnded || rethrow()
        false
    end
    @test !rc
    @test LK.GLOBAL_LD() === ld                                             # the caller's engine again
    return (gd.halt_exited, gd)
end

@testset "a boot session writes a state (pl-init.c PL_initialise, -b)" begin
    mktempdir() do dir
        d = realpath(dir)
        prc, f, said = joinpath(d, "s.prc"), joinpath(d, "ok.pl"), joinpath(d, "said")
        write(
            f,
            """
            system:'\$boot_message'(F, A) :- open('$said', write, S), writeq(S, m(F, A)), close(S).
            user:'\$load_additional_boot_files'.
            user:m1_fact(1).
            user:m1_fact(two).
            """
        )
        halts, gd = _m1_boot(prc, f)
        @test halts == [0]
        @test read(said, String) == "m(\"Boot compilation has created ~w~n\",\"<none>\")"

        db, _, ld = _m1_dbs()
        db.gd.defaults_home = gd.defaults_home                              # the home of the writer: no path translation
        z = LK.zip_open_archive(ld, prc, LK.RC_RDONLY)
        @test z !== nothing
        s = LK.SopenZIP(ld, z, "\$prolog/state.qlf", LK.RC_RDONLY)
        @test s !== nothing
        db.gd.bootsession = true
        @test LK.loadWicFromStream(ld, prc, s)
        db.gd.bootsession = false
        LK.Sclose(s, ld)
        @test LK.zip_close_archive(z) == 0
        want = _m1_dbs()[1]
        _radd!(want, _rf("m1_fact", _rg(1)))
        _radd!(want, _rf("m1_fact", _rs("two")))
        @test _rcall(db, _rf("m1_fact", _rv(1))) == _rcall(want, _rf("m1_fact", _rv(1)))

        @test _m1_boot(joinpath(d, "t.prc"), joinpath(d, "missing.pl"))[1] == [1]
        @test _m1_boot(joinpath(d, "no", "u.prc"), f)[1] == [134]
        g = joinpath(d, "bad.pl")
        write(g, "a(1).\n")
        # the process ends at the first; the kernel under the halt seam goes on and meets the same error once more
        @test first(_m1_boot(joinpath(d, "v.prc"), g)[1]) == 134
        @test isfile(joinpath(d, "v.prc"))
    end
end

"Whether the goal `text` succeeds in the database `db`."
function _m1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

@testset "setlocale/3 reaches an open stream (pl-locale.c updateLocale)" begin
    LC_NUMERIC = LK.LC_NUMERIC
    was, _ = LK._libc_setlocale(LC_NUMERIC, nothing)
    has, _ = LK._libc_setlocale(LC_NUMERIC, "en_US.UTF-8")
    LK._libc_setlocale(LC_NUMERIC, was)
    if has === nothing
        @info "setlocale/3 on an open stream NOT RUN: this machine has no locale en_US.UTF-8 (the strings: test_locale_stream_swipl.jl)"
    else
        db, _, _ = _m1_dbs()
        out = tempname()
        try
            @test _m1_call(
                db,
                "setlocale(numeric, O, 'C'), open('$out', write, S), format(S, \"~:d \", [1234567]), " *
                "setlocale(numeric, _, 'en_US.UTF-8'), format(S, \"~:d \", [1234567]), " *
                "setlocale(numeric, _, 'C'), format(S, \"~:d\", [1234567]), close(S), setlocale(numeric, _, O)"
            )
            @test read(out, String) == "1234567 1,234,567 1234567"
        finally
            LK._libc_setlocale(LC_NUMERIC, was)
            rm(out; force=true)
        end
    end
end
