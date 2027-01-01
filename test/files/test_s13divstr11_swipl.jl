# ORIGINAL: a differential — test/files/test_s13divstr11_swipl.jl — of wait_for_input/3 whose ready list does not unify, of prompt/2, prompt1/1,
# protocol/1 and of see/1, tell/1 and their kin (os/pl-file.c) with swipl. The rows are test_s13divstr11_swipl.pl, run by its all/1 in a
# fresh directory; the .out holds swipl 11.1.0's lines (af9e2e7e). The white-box sets below it name the C they are read off.
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DS11_PL = joinpath(@__DIR__, "test_s13divstr11_swipl.pl")
const _DS11_OUT = joinpath(@__DIR__, "test_s13divstr11_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _ds11_all(path::String)::String
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return "not loaded"
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TL, :all)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), LK.PutVarMap())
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
    end
end

@testset "S13DIVSTR11: wait_for_input/3, the prompts, the protocol, see and tell" begin
    want = split(chomp(read(_DS11_OUT, String)), '\n')
    got = split(chomp(_ds11_all(_DS11_PL)), '\n')
    @test length(want) == 39
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

# a stream over `io` that is no standard stream of the process (no SIO_STATIC, so no descriptor)
function _ds11_stream(ld, io::IOBuffer, flags::UInt32)
    s = LK._std_stream(ld, io, flags | LK.SIO_LBUF)
    s.position = s.posbuf
    return s
end

# bind user_input and current_input (or the output pair) to `s`, the process's stream stays
function _ds11_bind!(ld, user::Int, current::Int, s)
    LK.setStandardStream(ld, user, s)
    LK.setStandardStream(ld, current, s)
    return s
end

# white box: `S__iob` is C-internal, no goal reads it. Read off pl-stream.c:4576-4579 and 4629-4643, pl-file.c:1476-1509.
@testset "S13DIVSTR11: S__getiob, Sname and dieIO take the process's streams" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    pin = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("a\n"))
    pout = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
    perr = LK.process_stream(ld, LK.SNO_USER_ERROR)
    uin = _ds11_bind!(
        ld, LK.SNO_USER_INPUT, LK.SNO_CURRENT_INPUT,
        _ds11_stream(ld, IOBuffer("bc\n"), LK.SIO_INPUT)
    )
    @test LK.S__getiob(ld) === (pin, pout, perr)
    @test LK.Sname(ld, pin) == "input" && LK.Sname(ld, pout) == "output"
    @test LK.Sname(ld, perr) == "error" && LK.Sname(ld, uin) == "?"

    # Sreset drops what the process's input holds, not what a rebound user_input holds
    @test LK.Sgetcode(uin) == Int('b')
    @test LK.Sgetcode(pin) == Int('a')
    LK.Sreset(LK.S__getiob(ld)...)
    @test LK.Sgetcode(uin) == Int('c')
    @test LK.Sgetcode(pin) == -1

    # dieIO forgets the contexts of the process's streams, and every alias name and flag with the tables
    for s in (pin, pout, perr)
        LK.getStreamContext(ld, s)
    end
    LK.aliasStream(ld, gd, pout, lk_sym(_TL, :ds11_out))
    @test pin.context != 0 && pout.context != 0 && !isempty(gd.stream_alias_names)
    LK.dieIO(ld)
    @test pin.context == 0 && pout.context == 0 && perr.context == 0
    @test isempty(gd.stream_alias_names) && isempty(gd.stream_context_flags)
end

# with_tty_raw/1 (pl-file.c) puts user_input in raw mode when the thread's user_input is a terminal (SYNC: 11.1.3 0a2437583;
# until then it asked the process's Sinput).
# The goal at_end_of_stream reads user_input through Sread_user, which writes the prompt only outside raw mode (pl-file.c:6036).
function _ds11_raw_output(sinput_tty::Bool, user_tty::Bool)::String
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
    pin = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer(""))
    buf = IOBuffer()
    out = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, buf)
    uin = _ds11_bind!(
        ld, LK.SNO_USER_INPUT, LK.SNO_CURRENT_INPUT,
        _ds11_stream(ld, IOBuffer("x\n"), LK.SIO_INPUT)
    )
    LK.wrapIO(gd, ld, uin, true)
    sinput_tty && (pin.flags |= LK.SIO_ISATTY)
    user_tty && (uin.flags |= LK.SIO_ISATTY)
    ld.prompt_next = true
    fid = LK.PL_open_foreign_frame(ld)
    g = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, g, lk_sym(_TL, :at_end_of_stream))
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_with_tty_raw1_va(ld, g, 1, ctx) == LK.FFALSE        # there is an x to read
    @test LK.Sttymode(uin) == LK.TTY_COOKED                         # PopTty
    LK.PL_close_foreign_frame(ld, fid)
    LK.Sflush(out)
    return String(take!(buf))
end

@testset "S13DIVSTR11: with_tty_raw/1 asks the thread's user_input whether it is a terminal" begin
    @test _ds11_raw_output(false, true) == ""
    @test _ds11_raw_output(true, false) == "|: "
    @test _ds11_raw_output(true, true) == ""
end

# break (pl-pro.c pl_break1) sets Scurin = Sinput and Scurout = Soutput, but its query_loop starts with resetProlog, which sets them to
# Suser_input and Suser_output (pl-pro.c:63-71): the goal runs on the user streams, and the current ones are put back after it.
@testset "S13DIVSTR11: break runs on the user streams and puts the current ones back" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    pbuf, ubuf = IOBuffer(), IOBuffer()
    pout = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, pbuf)
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer(""))
    uout = _ds11_bind!(
        ld, LK.SNO_USER_OUTPUT, LK.SNO_CURRENT_OUTPUT,
        _ds11_stream(ld, ubuf, LK.SIO_OUTPUT)
    )
    uin = _ds11_bind!(
        ld, LK.SNO_USER_INPUT, LK.SNO_CURRENT_INPUT,
        _ds11_stream(ld, IOBuffer("x\n"), LK.SIO_INPUT)
    )
    @test LK.pl_break1(gd, ld, lk_sym(_TL, :nl))
    LK.Sflush(pout)
    LK.Sflush(uout)
    @test isempty(take!(pbuf))
    @test String(take!(ubuf)) == "\n"
    @test !LK.pl_break1(gd, ld, lk_sym(_TL, :at_end_of_stream))     # Sinput is at its end, user_input is not
    @test LK.Scurout(ld) === uout && LK.Scurin(ld) === uin
end

# setFileNameStream makes a stream known to Prolog, as pl-file.c:506 (getStreamContext). fileNameStream does not (a forced difference:
# pl-file.c:533 makes the context there too).
@testset "S13DIVSTR11: giving a stream a name registers it, asking for the name does not" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    s = _ds11_stream(ld, IOBuffer("x\n"), LK.SIO_INPUT)
    @test LK.fileNameStream(gd, s) === nothing && s.context == 0
    LK.setFileNameStream(ld, gd, s, lk_sym(_TL, Symbol("a.pl")))
    @test sym_text(LK.fileNameStream(gd, s)) == "a.pl" && s.context != 0
    LK.setFileNameStream(ld, gd, s, lk_sym(_TL, Symbol("")))        # '' forgets it
    @test LK.fileNameStream(gd, s) === nothing
end
