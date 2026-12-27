# ORIGINAL: S13RULE1O — notes whose reason was no reason, written as the C has them (af9e2e7e); on every term type.
#   * pl-alloc.c thread_idle/2 :1920: `long` runs garbageCollect(GC_USER), whose end trims the stacks; with the flag `gc` off it does neither
#   * pl-alloc.c outOfStack :676-689, :712: the message of a low spare, of a second overflow, and of a ball that finds no room
#   * pl-alloc.c push_overflow_context, push_cycle, push_stack: the tests of the global stack's room
#   * pl-error.c PL_error :133: EPLEXCEPTION raises nothing
#   * pl-glob.c mb_add_path: a file name that is no text of the locale. DIVERGES: upstream's `assert(0)` ends the process; here the name is
#     left out of the answer (a library does not end its host).
# swipl 11.1.0: `long` counts one more collection, with `gc` off none, `short` none; the low-spare message on user_error, after
# '$set_prolog_stack'(local, spare, _, 100000), is "[Thread 1]: local-overflow: spare=29440 (def=800000)\nLast resource exception:\n" and the
# C stack. The room rows are read from the C: no program chooses the room.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-alloc.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database and its local data, the thread's."
function _o1_dbs()
    db = _RDB()
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

"Whether the goal `text` succeeds in the database `db`."
function _o1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

"What `f()` writes to the process's error stream of `ld`; an ErrorException of `f` is its end."
function _o1_err(f, ld)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    orig = ld.S__iob[LK.SNO_USER_ERROR + 1]
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    catch e
        e isa ErrorException || rethrow()
    finally
        ld.S__iob[LK.SNO_USER_ERROR + 1] = orig
    end
    LK.Sflush(s)
    b = bufp[]
    out = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

"Leave room for `n` cells on the global stack (upstream's `gMax-gTop`)."
_o1_room!(ld, n::Int) = (ld.global_size += n - (LK._globalMax(ld) - ld.gTop); nothing)

"The arity of the compound word `w`."
_o1_arity(ld, w::LK.word)::Int = Int(LK.arityFunctor(ld.functors, ld.gstack[LK.valPtr(w)]))

@testset "thread_idle(_, long) collects the stacks; short, and gc off, do not" begin
    db, _, _ = _o1_dbs()
    n = "statistics(garbage_collection, [A|_]), thread_idle(true, HOW), statistics(garbage_collection, [B|_]), D is B-A, "
    @test _o1_call(db, replace(n, "HOW" => "long") * "D == 1")
    @test _o1_call(db, replace(n, "HOW" => "short") * "D == 0")
    @test _o1_call(
        db,
        "set_prolog_flag(gc, false), " * replace(n, "HOW" => "long") *
        "set_prolog_flag(gc, true), D == 0"
    )
end

@testset "thread_idle(_, long) trims only through the collection" begin
    db, gd, ld = _o1_dbs()
    how(gcflag) = _o1_call(db, "set_prolog_flag(gc, $gcflag), thread_idle(true, long)")
    big = (ld.global_size += 1_000_000)             # room only a trim gives back
    @test how("false")
    @test ld.global_size >= big && !ld.trim_stack_requested
    @test how("true")
    @test ld.global_size < big && !ld.trim_stack_requested
end

@testset "a low spare is reported, a full one is not" begin
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    me = LK.PL_thread_self()
    ld.global_spare = ld.global_def_spare ÷ 4       # not below a quarter
    @test _o1_err(() -> LK.outOfStack!(ld, LK.STACK_OVERFLOW_RAISE, :global), ld) == ""
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    ld.global_spare = ld.global_def_spare ÷ 4 - 1
    want = "[Thread $me]: global-overflow: spare=$(8 * ld.global_spare) (def=$(8 * ld.global_def_spare))\nLast resource exception:\n"
    @test startswith(
        _o1_err(() -> LK.outOfStack!(ld, LK.STACK_OVERFLOW_RAISE, :global), ld), want
    )
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    ld.global_spare = 0
    @test _o1_err(() -> LK.outOfStack!(ld, LK.STACK_OVERFLOW_RAISE, :stack), ld) == ""     # the combined stack has no spare
end

@testset "a second overflow is reported before the engine is given up" begin
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    ld.outofstack = :trail
    out = _o1_err(() -> LK.outOfStack!(ld, LK.STACK_OVERFLOW_RAISE, :trail), ld)
    @test startswith(
        out, "[Thread $(LK.PL_thread_self())]: failed to recover from trail-overflow\n"
    )
    @test ld.unusable
end

@testset "the context without room for the dict is the stack's name" begin
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    _o1_room!(ld, 20)
    g = ld.gTop
    @test LK.push_overflow_context(ld, :global) == LK._atom_word!(ld, _rs("global"))
    @test ld.gTop == g
    _o1_room!(ld, 21)
    @test _o1_arity(ld, LK.push_overflow_context(ld, :global)) == 13        # the tag and six pairs: no frame
end

@testset "the dict without room for the goals has no `stack` key" begin
    db, gd, ld = _o1_dbs()
    _radd!(db, _rf("o1p", _rs("a")))
    _radd!(db, _rf("o1p", _rs("b")))
    fid = LK.PL_open_foreign_frame(ld)
    x = LK.PL_new_term_ref(ld)
    q = LK.PL_open_query(
        gd, ld, nothing, UInt32(LK.PL_Q_CATCH_EXCEPTION),
        LK.lookupProcedure(_rs("o1p"), 1, db.user), x
    )
    @test LK.PL_next_solution(gd, ld, q) != 0
    env = ld.environment_frame
    ld.environment_frame = ld.queries[LK.QueryFromQid(ld, q)].frame
    try
        _o1_room!(ld, 21)
        g = ld.gTop
        w = LK.push_overflow_context(ld, :global)
        @test _o1_arity(ld, w) == 15                # seven pairs
        @test ld.gTop == g + 16                     # the pair's two cells given back
        _o1_room!(ld, 1000)
        @test _o1_arity(ld, LK.push_overflow_context(ld, :global)) == 17    # and the key `stack`
    finally
        ld.environment_frame = env
    end
    LK.PL_close_query(ld, q)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "a ball without room is the atom abort" begin
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    ld.global_def_spare = ld.global_spare = 0
    _o1_room!(ld, 5)
    out = _o1_err(() -> LK.outOfStack!(ld, LK.STACK_OVERFLOW_RAISE, :global), ld)
    @test out ==
        "ERROR: Out of global-stack.\nERROR: No room for exception term.  Aborting.\n"
    @test ld.slots[ld.exception_bin + 1] == LK._atom_word!(ld, _rs("abort"))
    @test ld.exception_term == ld.exception_bin
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    ld.global_def_spare = ld.global_spare = 0
    _o1_room!(ld, 6)
    @test _o1_err(() -> LK.outOfStack!(ld, LK.STACK_OVERFLOW_RAISE, :global), ld) == ""
    @test _o1_arity(ld, ld.slots[ld.exception_bin + 1]) == 2                # error(resource_error(stack), global)
end

@testset "PL_error with EPLEXCEPTION raises nothing" begin
    _, _, ld = _o1_dbs()
    LK.PL_open_foreign_frame(ld)
    file = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, file, _rs("o1file"))
    raise(e) = LK.PL_error(
        ld,
        "",
        0,
        LK.MSG_ERRNO,
        LK.ERR_FILE_OPERATION,
        _rs("open"),
        _rs("file"),
        file,
        Int(e)
    )
    @test !raise(LK.EPLEXCEPTION) && ld.exception_term == 0
    @test !raise(Base.Libc.ENOENT) && ld.exception_term != 0
end

@testset "expand_file_name/2 leaves out a name that is no text of the locale" begin
    if !Sys.iswindows() && !Sys.isapple()           # there the file system refuses the name
        db, _, _ = _o1_dbs()
        mktempdir() do dir
            write(joinpath(dir, "ok.o1x"), "")
            write(joinpath(dir, String(UInt8['a', 0xff, 'b']) * ".o1x"), "")
            @test _o1_call(
                db, "expand_file_name('$dir/*.o1x', [F]), file_base_name(F, 'ok.o1x')"
            )
        end
    end
end
