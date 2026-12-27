# ORIGINAL: white-box rows for mutants of LANED1, LANED3, LANED6, LEFTROWS18, S13COVK and S13DIVWAMP (tools/mutants): no swipl-devel counterpart.
# test/core_lang/test_s13mut19.jl: no database is booted (`setupProlog`): under LEFTROWS18-S7's fault CI's process ended early in a file
# that boots one, before a check failed, and then the row has no verdict. Expected values: swipl 10.1.20, asked with the goal in the comment of the row, else the C at
# 18168e629eab with its line.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M19 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot, with the foreign frame open."
function _m19_engine()
    gd = LK.setupProlog(_M19)
    ld = LK.PL_local_data{_M19}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return ld
end

"The first call of the predicate function `pred` with the argument references from `t`: its truth."
function _m19_call(ld, pred::F, t::Int, arity::Int)::Bool where {F}
    ctx = LK.foreign_context{_M19}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return pred(ld, t, arity, ctx) == LK.FTRUE
end

"The formal term of the pending exception as its name and first two arguments' names, which is taken away; `nothing` without one."
function _m19_error(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = child(lk_answer(ld, ex), 2)
    names = Tuple(sym_text(child(formal, i)) for i in 1:3)
    LK.PL_clear_exception(ld)
    return names
end

"`f(s, t)` on a file of `bytes` opened with `how`, `t` the first of `n` references, holding the stream."
function _m19_file(f::F, ld, bytes::Vector{UInt8}, how::String, n::Int) where {F}
    return mktempdir() do dir
        path = joinpath(dir, "s13mut19.dat")
        write(path, bytes)
        s = first(LK.Sopen_file(path, how))
        t = LK.PL_new_term_refs(ld, n)
        @test LK.PL_unify_stream(ld, t, s)
        try
            f(s, t)
        finally
            LK.Sclearerr(s, ld)
            LK.Sclose(s)
        end
    end
end

# pl-wam.c:372-404: `fr->parent = fli_context; lTop = (LocalFrame)(fr+1); fli_context = fr;`. The frame is not closed: without the last
# assignment closing it ends the process (PL_close_foreign_frame finds no such frame), as dispatch_signal would for any signal.
@testset "PL_open_signal_foreign_frame makes its frame the current one, without a boot (LEFTROWS18-S7)" begin
    for sync in (true, false)
        ld = _m19_engine()
        before = ld.fli_context
        fid = LK.PL_open_signal_foreign_frame(ld, sync)
        @test fid != 0
        @test ld.fli_context != before
        @test ld.fliframes[ld.fli_context].base == fid
        @test ld.fliframes[ld.fli_context].parent == before
    end
end

# pl-file.c:3626-3642: `if ( PL_unify_integer(chr, c) ) return streamStatus(s);`. A file of one byte, open(F,read,S,[type(binary),
# eof_action(error)]), get_byte(S,A), get_byte(S,B), get_byte(S,C): A = 97, B = -1, then permission_error(input,past_end_of_stream,S). The -1
# of the failed read unifies with the fresh C, so only the stream's status tells.
@testset "get_byte/2 raises the error of its stream (LD1-13)" begin
    ld = _m19_engine()
    _m19_file(ld, collect(b"a"), "rb", 2) do s, t
        s.flags |= LK.SIO_FEOF2ERR
        for expected in (97, -1)
            LK.PL_put_variable(ld, t + 1)
            @test _m19_call(ld, LK.pl_get_byte2_va, t, 2)
            @test lk_eq(lk_answer(ld, t + 1), lk_gnd(_M19, expected))
        end
        LK.PL_put_variable(ld, t + 1)
        @test !_m19_call(ld, LK.pl_get_byte2_va, t, 2)
        @test _m19_error(ld) == ("permission_error", "input", "past_end_of_stream")
    end
end

# pl-file.c:4651-4656: `return size;`. write/2 locks the stream, which gives it a buffer, and nobody looks at what the last flush of that
# buffer wrote; a text longer than the buffer does: open_null_stream(S), write(S, <5000 x>), character_count(S,N): N = 5000, no error.
@testset "a null stream takes every byte (LD3-1)" begin
    ld = _m19_engine()
    t = LK.PL_new_term_refs(ld, 1)
    @test _m19_call(ld, LK.pl_open_null_stream1_va, t, 1)
    s = LK.PL_get_stream(ld, t, UInt32(0))
    @test LK.S_write(s, collect(b"abc"), 1, 3) == 3
    @test LK.Sputcode(Int('x'), s) == Int('x')              # no buffer: S__flushbufc asks for the count
    @test LK.Sferror(s) == 0
    @test s.position.charno == 1
end

# pl-file.c:5922: `if ( !(s->flags & SIO_FEOF) )`. A file of one byte, get_code/2 twice (97, -1), fill_buffer(S): true with eof_action(eof_code)
# and with eof_action(error), and stream_property(S,end_of_stream(at)) after both. A second fill reads past the end: `past`, or the error.
@testset "fill_buffer/1 leaves a stream at its end alone (LD6-12)" begin
    for action in (UInt32(0), LK.SIO_FEOF2ERR)
        ld = _m19_engine()
        _m19_file(ld, collect(b"a"), "r", 1) do s, t
            s.flags |= action
            @test LK.Sgetcode(s) == 97 && LK.Sgetcode(s) == -1
            @test (s.flags & (LK.SIO_FEOF | LK.SIO_FEOF2)) == LK.SIO_FEOF
            @test _m19_call(ld, LK.pl_fill_buffer1_va, t, 1)
            @test _m19_error(ld) === nothing
            @test (s.flags & (LK.SIO_FEOF | LK.SIO_FEOF2 | LK.SIO_FERR)) == LK.SIO_FEOF
        end
    end
end

# pl-file.c:3338-3342: `Sseek64(s, off0, SIO_SEEK_SET); if ( s->position ) *s->position = pos0;`. The seek sets the character count to the
# byte count, so ASCII text (d250) has the right one either way. A UTF-8 file "éab\n", fill_buffer(S), get_code(S,233),
# read_pending_codes(S,x,_) fails, and stream_property(S,position(P)) is '$stream_position'(1,1,1,2) before and after; then get_code gives 97.
@testset "a failed read_pending_codes/3 puts the character count back (LD6-35)" begin
    ld = _m19_engine()
    _m19_file(ld, Vector{UInt8}("éab\n"), "r", 3) do s, t
        s.encoding = LK.ENC_UTF8
        @test LK.Sgetcode(s) == 233
        place() = (p=s.position; (p.charno, p.lineno, p.linepos, p.byteno))
        @test place() == (1, 1, 1, 2)
        LK.PL_put_atom(ld, t + 1, lk_sym(_M19, :x))         # no list: the unification fails
        @test !_m19_call(ld, LK.pl_read_pending_codes3_va, t, 3)
        @test _m19_error(ld) === nothing
        @test place() == (1, 1, 1, 2)
        @test LK.Sgetcode(s) == 97
    end
end

"Make the term reference `t` hold the list of `xs`."
function _m19_put_list!(ld, t::Int, xs::_M19...)
    h = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, t)
    for x in reverse(xs)
        LK.putSlotValue!(ld, h + 1, x, LK.PutVarMap())
        @test LK.PL_cons_list(ld, t, h, t)
    end
    return nothing
end

# pl-vmi.c T_ATOM: `atom_t c = code2atom(*PC++); pushVolatileAtom(c); VMH_GOTO(t_const, c)`. In a clause of '$vm_assert'/3 the operand is packed
# here (the literal and its word). Asked with a free argument the fault binds a word that is none, and the program ends without a failed check;
# with a bound argument the words are compared only. swipl 10.1.20: functor(H,P,10), assertz(H,R0),
# '$vm_assert'(R0,[t_trie_gen2,t_atom(A),i_exitfact],_), and P(z,X,_,...): for A = a true with a, false with b and -5; for A = -5 true with -5 alone.
@testset "T_ATOM compares the constant of its operand (S13COVK-6)" begin
    ld = _m19_engine()
    gd = ld.GD
    f(name, xs...) = mk_expr(_M19, _M19[lk_sym(_M19, name), xs...])
    put!(t, x) = LK.putSlotValue!(ld, t + 1, x, LK.PutVarMap())
    a, b = lk_sym(_M19, :a), lk_sym(_M19, :b)
    five, minus = lk_gnd(_M19, 5), lk_gnd(_M19, -5)
    for (name, constant, others) in ((:tga, a, (b, minus)), (:tgi, minus, (a, five)))
        proc = LK.lookupProcedure(lk_sym(_M19, name), 10, LK.MODULE_user(gd))
        LK.setDynamicDefinition!(gd, proc.definition, true)
        t = LK.PL_new_term_refs(ld, 3)
        put!(t, f(:/, lk_sym(_M19, name), lk_gnd(_M19, 10)))
        _m19_put_list!(
            ld, t + 1, lk_sym(_M19, :t_trie_gen2), f(:t_atom, constant),
            lk_sym(_M19, :i_exitfact)
        )
        @test _m19_call(ld, LK.pl_vm_assert3_va, t, 3)
        LK.PL_clear_exception(ld)       # the indicator is no clause reference: a successful call drops that error (PL_clear_foreign_exception)
        holds(x) = begin
            args = LK.PL_new_term_refs(ld, 10)
            put!(args, lk_sym(_M19, :z))
            put!(args + 1, x)
            LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_NORMAL, proc, args)
        end
        @test holds(constant)
        @test !any(holds, others)
    end
end

# pl-vmi.c:5085-5089 b_throw_debug: `if ( !printMessage(ATOM_error, PL_TERM, exception_term) ) { Sdprintf("Could not print message for exception:\n\t");
# PL_write_term(Suser_error, exception_term, 1200, PL_WRT_QUOTED|PL_WRT_NEWLINE); }`. A print_message/2 that raises leaves unwind(abort)
# (test_s13divwam_print_wb.jl), which reads the same without quotes. Here it raises unwind(thread_exit('S13 a')): more urgent than the pending
# error/2, so it takes its place, and the inner query does not print it, as the outer one was opened with PL_Q_EXCEPT_THREAD_EXIT
# (pl-wam.c:2245-2247). swipl 10.1.20: writeq(unwind(thread_exit('S13 a'))) writes unwind(thread_exit('S13 a')).
@testset "an exception that cannot be printed is written quoted (S13DIVWAM-13)" begin
    ld = _m19_engine()
    gd = ld.GD
    proc = LK.lookupProcedure(lk_sym(_M19, Symbol("true")), 0, LK.MODULE_system(gd))
    f(name, xs...) = mk_expr(_M19, _M19[lk_sym(_M19, name), xs...])
    leave = f(:unwind, f(:thread_exit, lk_sym(_M19, Symbol("S13 a"))))
    pr = gd.procedures_print_message2
    head = f(:print_message, lk_var(_M19, UInt64(1)), lk_var(_M19, UInt64(2)))
    clause = LK.compileClause(gd, ld, head, f(:throw, leave), pr, LK.MODULE_system(gd))
    LK.assertDefinition!(gd, pr.definition, clause, LK.CL_END)
    flags = LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_THREAD_EXIT
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, 0)
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    LK.PL_open_foreign_frame(ld)
    ex = LK.PL_new_term_ref(ld)
    ball = f(:error, lk_sym(_M19, :a), lk_sym(_M19, :b))
    LK.putSlotValue!(ld, ex + 1, ball, LK.PutVarMap())
    LK.PL_raise_exception(ld, ex)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    io = IOBuffer()
    err = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, io)
    argp = LK.argp_t{_M19}(
        LK.ARGP_SLOT, LK.argFrameP(ld.frames[fr].base, 0), ld.placeholder
    )
    LK._vmh_b_throw_debug!(ld, qid, fr, argp, LK.code[], _M19[], 1, 0)
    LK.Sflush(err)
    @test String(take!(io)) ==
        "Could not print message for exception:\n\tunwind(thread_exit('S13 a'))\n"
end
