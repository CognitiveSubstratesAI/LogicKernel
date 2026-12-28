# ORIGINAL: S13RULE1K — notes whose reason was no reason, written as the C has them; on every term type.
#   * pl-os.c PrologPath :1051, utf8_path_lwr :1590, BaseName :2049, DirName :2087: a name that is too long sets `errno = ENAMETOOLONG`
#   * pl-zip.c Sread_zip_entry :739, Swrite_zip_entry :752: `errno = EPERM`
#   * pl-trace.c traceInterception :1616, writeFrameGoal :1150: with a debug level above 0 the built-in tracer runs and writes the goal line
#   * pl-trace.c interruptHandler :1979: an interrupt while the system starts ends the process with 1
#   * pl-fli.c notify_registered_foreign :6332: no hook before the system is initialised
# swipl 11.1.0 for the tracer rows: with '$debuglevel'(_, 0) the hook sees [call,exit]; with 1 it sees [] and user_error has
# "   Call:  (13) p(_)" and "   Exit:  (13) p(1)" (two spaces before the level: the C's own line). The rest is read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-fli.jl, src/pl-trace.jl, src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, and its local data."
function _k1_dbs()
    db = _RDB()
    db.gd.halt_exit = false
    empty!(db.gd.halt_exited)
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

"Whether the goal `text` succeeds in the database `db`."
function _k1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

"What `f()` writes to the stream in slot SNO_USER_ERROR of `streams`, the slot restored afterwards."
function _k1_err(f, streams)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    orig = streams[LK.SNO_USER_ERROR + 1]
    streams[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        streams[LK.SNO_USER_ERROR + 1] = orig
    end
    LK.Sflush(s)
    b = bufp[]
    out = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

"`f(name)` and the errno it leaves (0: none set)."
function _k1_errno(f, name::String)
    Libc.errno(0)
    r = f(name)
    return (r, Int(Libc.errno()))
end

@testset "a name that is too long sets errno (pl-os.c)" begin
    long = "a"^LK.PATH_MAX
    toolong = (nothing, Int(LK.ENAMETOOLONG))
    for f in (LK.BaseName, LK.DirName, LK.utf8_path_lwr)
        @test _k1_errno(f, "/A1/b1/c1")[2] == 0
    end
    @test _k1_errno(LK.BaseName, long) == toolong
    @test _k1_errno(LK.DirName, long * "/b1") == toolong
    @test _k1_errno(LK.utf8_path_lwr, long) == toolong
    if !Sys.iswindows()                                                     # there PrologPath is the function of uxnt.c
        @test _k1_errno(LK.PrologPath, long) == toolong
        @test _k1_errno(LK.PrologPath, "/a1") == ("/a1", 0)
    end
end

@testset "a zip entry without a reader or writer sets errno (pl-zip.c Sread_zip_entry, Swrite_zip_entry)" begin
    mem = zeros(UInt8, 10)
    for f in (LK.Sfilter_read, LK.Sfilter_write)
        Libc.errno(0)
        @test f(LK.ZipEntry(LK.zipper()), mem, 1, 10) == -1
        @test Libc.errno() == LK.EPERM
    end
end

@testset "the tracer with a debug level (pl-trace.c)" begin
    db, gd, ld = _k1_dbs()
    @test _k1_call(db, "assertz(k1p(1)), assertz(k1seen(none)), retract(k1seen(none))")
    @test _k1_call(
        db, "assertz((prolog_trace_interception(P,_,_,continue) :- assertz(k1seen(P))))"
    )
    run(level) = _k1_err(ld.IO_streams) do
        @test _k1_call(
            db,
            "'\$debuglevel'(_, $level), leash(-all), trace, k1p(_), notrace, nodebug, '\$debuglevel'(_, 0)"
        )
    end
    out = run(1)
    @test _k1_call(db, "\\+ k1seen(_)")
    @test occursin(r"   Call:  \([0-9]+\) k1p\(_[A-Za-z0-9_]*\)", out)
    @test occursin(r"   Exit:  \([0-9]+\) k1p\(1\)", out)
    out = run(0)
    @test _k1_call(db, "findall(P, k1seen(P), [call,exit])")
    @test !occursin("k1p", out)
end

@testset "an interrupt while the system starts (pl-trace.c interruptHandler)" begin
    _, gd, ld = _k1_dbs()
    gd.bootsession = true
    @test !LK._system_initialised(gd)
    out = _k1_err(() -> LK.interruptHandler(ld, 2), ld.S__iob)
    @test out == "Interrupt during startup. Cannot continue\n"
    @test gd.halt_exited == [1]
end

@testset "the hook of a foreign predicate waits for the system (pl-fli.c notify_registered_foreign)" begin
    db, gd, ld = _k1_dbs()
    told() = begin
        LK.notify_registered_foreign(gd, ld, lk_sym(_R, :k1f), 2, db.user)
        return _k1_call(db, "retract(k1told(user, k1f(_, _)))")
    end
    @test _k1_call(db, "assertz(k1told(a, b)), retract(k1told(a, b))")
    delete!(
        LK.MODULE_system(gd).procedures,
        (sym_key(lk_sym(_R, Symbol("\$foreign_registered"))), 2)
    )
    pr = LK.lookupProcedure(
        lk_sym(_R, Symbol("\$foreign_registered")), 2, LK.MODULE_system(gd)
    )
    M, H = _rv(1), _rv(2)
    cl = LK.compileClause(
        gd,
        ld,
        _rf("\$foreign_registered", M, H),
        _rf(":", _rs("user"), _rf("assertz", _rf("k1told", M, H))),
        pr,
        LK.MODULE_system(gd)
    )
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    @test told()
    gd.bootsession = true                                                   # the state is being loaded, `initialised` is not set yet
    LK.notify_registered_foreign(gd, ld, lk_sym(_R, :k1f), 2, db.user)
    gd.bootsession = false
    @test _k1_call(db, "\\+ k1told(_, _)")
    @test told()
end
