# ORIGINAL: white-box rows for mutants of S13SIG2, S13QREFS, S13TRC2 and STREAM2 (tools/mutants): no swipl-devel counterpart.
# test/core_lang/test_s13mut18.jl: no database is booted (`setupProlog`): under S13QREFS's fault a boot ends the process, and then the
# row has no verdict. Expected values: swipl 10.1.20 where the row says so, else the C at 18168e629eab with its line.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M18 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _m18_engine()
    gd = LK.setupProlog(_M18)
    ld = LK.PL_local_data{_M18}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A term reference holding `t`."
function _m18_ref(ld, t::_M18)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"A query on the dynamic predicate `name/arity` of `mod`, with a foreign frame open above it: its number."
function _m18_query(gd, ld, mod, name::Symbol, arity::Int, flags::UInt32)::Int
    proc = LK.lookupProcedure(lk_sym(_M18, name), arity, mod)
    LK.setDynamicDefinition!(gd, proc.definition, true)
    args = LK.PL_new_term_refs(ld, max(arity, 1))
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, args)
    @test ld.environment_frame == ld.queries[LK.QueryFromQid(ld, qid)].frame
    LK.PL_open_foreign_frame(ld)
    return qid
end

# pl-setup.c dispatch_signal, the PLSIG_THROW branch: `predname = stringAtom(environment_frame->predicate->functor->name)`. Without a name
# PL_error takes the predicate of the frame itself, and writes its module: a predicate of `user` has the same context either way.
# swipl 10.1.20: on_signal(usr1, _, throw) and a `kill -USR1` while s13m18:wait/1 runs gives error(signal(usr1,10),context(wait/1,_)).
@testset "a thrown signal names the predicate without its module (S13SIG2-D14)" begin
    gd, ld = _m18_engine()
    sh = gd.signals_handlers[LK.SIGNAL_INDEX(10)]
    sh.handler, sh.predicate = LK.SIGH_NONE, nothing
    sh.flags = LK.PLSIG_THROW | LK.PLSIG_SYNC
    mod = LK.lookupModule(gd, lk_sym(_M18, :s13m18))
    _m18_query(gd, ld, mod, :wait, 1, LK.PL_Q_NORMAL)
    LK.dispatch_signal(ld, 10, true)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    formal, context, at = (LK.PL_new_term_ref(ld) for _ in 1:3)
    @test LK._PL_get_arg(ld, 1, ex, formal) && LK._PL_get_arg(ld, 2, ex, context)
    @test LK._PL_get_arg(ld, 1, context, at)
    f(name, xs...) = mk_expr(_M18, _M18[lk_sym(_M18, name), xs...])
    @test lk_eq(
        lk_answer(ld, formal), f(:signal, lk_sym(_M18, :usr1), lk_gnd(_M18, 10))
    )
    @test lk_eq(lk_answer(ld, at), f(:/, lk_sym(_M18, :wait), lk_gnd(_M18, 1)))
    LK.PL_clear_exception(ld)
end

# pl-mutex.c mutexCreate: `ref->mutex = m`. A boot locks mutexes, and one without its record ends the process.
@testset "a new mutex is entered in the registry (S13QREFS QR-5)" begin
    gd, ld = _m18_engine()
    for name in (nothing, lk_sym(_M18, :s13m18_mutex))
        m = LK.mutexCreate(ld, name)
        @test gd.thread.mutex_refs[m.serial] === m
    end
end

"What `b_throw_debug` prints for the ball `s13m18_ball` raised in a query with `flags` inside a PL_Q_NORMAL one, and whether it is marked printed."
function _m18_printed(flags::UInt32)::Tuple{String, Bool}
    gd, ld = _m18_engine()
    user = LK.MODULE_user(gd)
    _m18_query(gd, ld, user, :s13m18_outer, 0, LK.PL_Q_NORMAL)
    qid = _m18_query(gd, ld, user, :s13m18_inner, 0, flags)
    LK.PL_raise_exception(ld, _m18_ref(ld, lk_sym(_M18, :s13m18_ball)))
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)     # the ball is no error/2: no tracer all the same
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    argp = LK.argp_t{_M18}(
        LK.ARGP_SLOT, LK.argFrameP(ld.frames[fr].base, 0), ld.placeholder
    )
    n = length(ld.messages)
    @test !LK._vmh_b_throw_debug!(ld, qid, fr, argp, LK.code[], _M18[], 1, 0)
    text = join(string.(ld.messages[(n + 1):end]))
    return text, LK.PL_same_term(ld, ld.exception_printed, ld.exception_term)
end

# pl-vmi.c:5067-5080 b_throw_debug: `isoff(QueryFromQid(QID), PL_Q_CATCH_EXCEPTION)` comes before isCaughtInOuterQuery. With that flag alone
# isCaughtInOuterQuery answers "caught in C" too (pl-wam.c, its last test), so the flag decides only beside PL_Q_PASS_EXCEPTION, where the
# search goes on to the outer query. swipl 10.1.20 (PL_call_predicate(NULL, flags, call/1, throw(my_ball)) from a foreign predicate called by
# '$call_no_catch'/1) prints the unhandled exception for 0x02 and 0x10, nothing for 0x08 and 0x18.
# No print_message/2 without a boot: the message goes to the engine's list.
@testset "a query that catches the exception in C prints nothing (S13TRC2-1)" begin
    for flags in (LK.PL_Q_NORMAL, LK.PL_Q_PASS_EXCEPTION)
        text, marked = _m18_printed(flags)
        @test occursin("unhandled_exception", text) && occursin("s13m18_ball", text)
        @test marked
    end
    for flags in (
        LK.PL_Q_CATCH_EXCEPTION, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_PASS_EXCEPTION
    )
        @test _m18_printed(flags) == ("", false)
    end
end

"What `f()` answers and the `errno` it leaves, 0 before it."
function _m18_errno(f::F)::Tuple{Int, Int} where {F}
    Base.Libc.errno(0)
    r = f()
    return Int(r), Int(Base.Libc.errno())
end

# pl-stream.c:3463-3472, :3489-3498: EBADF of a terminal is the end of file and a clean close, and errno is 0 again. A closed IOBuffer does
# not show it: its read answers the end and its close 0 by themselves. A closed file's read is EBADF, and so is the close of a file whose
# descriptor was closed under it; the file functions show that first.
@testset "a terminal closed under its stream reads as its end (STR2-45)" begin
    buf = zeros(UInt8, 4)
    io = open("/dev/null")
    close(io)
    h = LK.Sjulia_io(io, true)
    @test _m18_errno(() -> LK.Sread_julia_io(h, buf, 1, 4)) == (-1, LK.EBADF)
    @test _m18_errno(() -> LK.Sread_tty(h, buf, 1, 4)) == (0, 0)
end

# The descriptor's number is free after the ccall: nothing else is opened before the stream is closed.
@testset "a terminal whose descriptor is gone closes without an error (STR2-47)" begin
    for (f, expected) in ((LK.Sclose_julia_io, (-1, LK.EBADF)), (LK.Sclose_tty, (0, 0)))
        h = LK.Sjulia_io(open("/dev/null"), true)
        @test @ccall(close(LK.S__julia_fd(h)::Cint)::Cint) == 0
        @test _m18_errno(() -> f(h)) == expected
    end
end

# pl-stream.c:3977-3985: `read(fileno(fp), buf, size)` answers what the pipe holds. The writer stays open and writes six bytes more after ten
# seconds, so a read that waits for all of `size` ends too, with 8.
@testset "Sread_pipe does not wait for `size` bytes (STR2D-1)" begin
    p = Base.Pipe()
    Base.link_pipe!(p)
    rd = LK.Sjulia_io(p.out, false)
    buf = zeros(UInt8, 8)
    write(p.in, "xy")
    @test LK.Sread_pipe(rd, buf, 1, 2) == 2         # compiled now: the next read starts at once
    write(p.in, "ab")
    late = Timer(_ -> write(p.in, "cdefgh"), 10)
    n = LK.Sread_pipe(rd, buf, 1, 8)
    close(late)
    @test n == 2
    @test buf[1:2] == b"ab"
    close(p.in)
    close(p.out)
end

# pl-write.c writeAtomText, the `%WAs` of Svfprintf. Alone in its row: under the fault a text whose encoding does not fit is read for ever.
@testset "writeAtomText takes wide characters (STR2F-129)" begin
    s = LK.Sopen_buffer(zeros(UInt8, 64), 64)
    n = try
        LK.writeAtomText(s, Int32[0x4e2d, 0x61], 2, LK.ENC_WCHAR)
    catch e
        e isa ArgumentError || rethrow()
        -2                                          # refused
    end
    @test n == 2
    @test String(s.mem[1:(s.bufp - 1)]) == "中a"    # swipl 10.1.20: writeq('中a')
end
