# ORIGINAL: white-box rows of the terminal mode in getSingleChar, with_tty_raw/1, initIO and dieIO (pl-file.c, at 18168e629eab)
# test/core_lang/test_refsm_tty_swipl.jl — PushTty/PopTty around a read of user_input.
# WHITE-BOX: swipl changes a mode only on a terminal (on `< /dev/null` it changes none; the answers of with_tty_raw/1 there are
# rows d314-d317 of test_lane_d_swipl.jl), so no row here can be asked of it. The mode inside a goal is seen through the prompt:
# a wrapped user_input (`Sread_user`, pl-file.c) writes the prompt before a read unless the stream is in raw mode. The
# reads are gets: a peek never prompts (`Speekcode` hides the position record that `PrologPrompt` reads).
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RT_PROGRAM = """
r_plain :- get_code(C), C == 0'a.
r_raw :- with_tty_raw(get_code(C)), C == 0'a.
r_fail :- \\+ with_tty_raw((get_code(_), fail)).
r_exc :- catch(with_tty_raw((get_code(_), throw(x))), x, true).
r_single :- get_single_char(C), C == 0'a.
"""

# an engine whose user_input holds a wrapped terminal stream over "abc\n" and whose user_output is a buffer
function _rt_engine(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st = mktempdir() do d
        f = joinpath(d, "row.pl")
        write(f, _RT_PROGRAM)
        first(LK.load_file!(gd, ld, f))
    end
    @test st === :ok
    ui = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("abc\n"))
    out = IOBuffer()
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    ui.flags |= LK.SIO_ISATTY
    LK.wrapIO(gd, ld, ui, true)
    return gd, ld, ui, uo, out
end

# (the goal `name/0` succeeded, what was written to user_output)
function _rt_run(::Type{T}, gd, ld, uo, out, name::Symbol) where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    ld.prompt_next = true
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    LK.Sflush(uo)
    return (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST, String(take!(out)))
end

@testset "with_tty_raw/1 and get_single_char/1: raw while they read, the mode restored (pl-file.c)" begin
    # (goal, tty_control, a prompt is written)
    rows = [
        (:r_plain, true, true),         # the control: a read in cooked mode prompts
        (:r_raw, true, false),
        (:r_fail, true, false),
        (:r_exc, true, false),
        (:r_single, true, false),
        (:r_raw, false, true),          # tty_control false: PushTty leaves the mode
        (:r_single, false, true)
    ]
    for (name, control, prompted) in rows, mode in (LK.TTY_COOKED, LK.TTY_RAW)
        gd, ld, ui, uo, out = _rt_engine(_RT)
        if control
            LK.setPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
        else
            LK.clearPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
        end
        LK.Sset_ttymode(ui, mode)
        ok, bytes = _rt_run(_RT, gd, ld, uo, out, name)
        want = prompted && mode == LK.TTY_COOKED
        @test (name, control, mode, ok, !isempty(bytes)) ==
            (name, control, mode, true, want)
        @test (name, control, LK.Sttymode(ui)) == (name, control, mode)
    end
end

@testset "initIO saves the mode, dieIO restores it and resets (pl-file.c)" begin
    gd = LK.PL_global_data{_RT}()
    tty = gd.os_tty
    tty.tab.mode, tty.modified, tty.fileno = 99, true, 99
    ld = LK.PL_local_data{_RT}(gd)
    ui = LK.Suser_input(ld)
    @test (tty.tab.mode, tty.modified, tty.fileno) == (LK.TTY_COOKED, false, LK.Sfileno(ui))
    # modified, the same descriptor: the saved mode is put back
    tty.tab.mode, tty.modified = LK.TTY_RAW, true
    LK.dieIO(ld)
    @test LK.Sttymode(ui) == LK.TTY_RAW
    @test (tty.tab.mode, tty.modified, tty.fileno) == (0, false, -1)
    # another descriptor than at the start: nothing is put back, the record is reset all the same
    gd = LK.PL_global_data{_RT}()
    tty = gd.os_tty
    ld = LK.PL_local_data{_RT}(gd)
    ui = LK.Suser_input(ld)
    tty.tab.mode, tty.modified, tty.fileno = LK.TTY_RAW, true, 99
    LK.dieIO(ld)
    @test LK.Sttymode(ui) == LK.TTY_COOKED
    @test (tty.tab.mode, tty.modified, tty.fileno) == (0, false, -1)
end

# initIO calls ResetTty (pl-file.c:555), which makes `Sread_terminal` the read of the standard streams (pl-os.c). Each row's
# output is swipl's (10.1.20, `swipl -q -f none -F none -g "<goal>" -g halt` with the input on a pipe). The goals are read
# from `initIO`'s own user_input, its Julia IO replaced by a buffer (no test reads the process's stdin); `ld.prompt_next`
# is left as `initIO` set it.
const _RT_STARTUP = [
    # (name, goal body, input, swipl's standard output)
    (
        :s_chars,
        "set_stream(user_input, tty(true)), get_char(A), get_char(B), get_char(C), get_char(D), writeq([A,B,C,D]), nl",
        "a\nb\n",
        "|: [a,'\\n',b,'\\n']\n"
    ),
    (
        :s_codes,
        "set_stream(user_input, tty(true)), get_code(C), write(C), nl, get_code(D), get_code(E), write(D-E), nl",
        "ab\n",
        "|: 97\n98-10\n"
    ),
    (
        :s_read,
        "set_stream(user_input, tty(true)), prompt(_, 'P> '), read(X), writeq(X), nl",
        "a.\nb.\n",
        "P> a\n"
    ),
    # a peek hides the position record (`Speekcode`), so `PrologPrompt` answers no prompt
    (
        :s_peek,
        "set_stream(user_input, tty(true)), peek_char(C), write(c(C)), nl",
        "a\nb\n",
        "c(a)\n"
    ),
    # no terminal: no prompt
    (:s_pipe, "get_char(A), writeq(A), nl", "a\n", "a\n")
]

@testset "ResetTty at start-up: the standard streams read with Sread_terminal (pl-os.c)" begin
    for (name, body, input, want) in _RT_STARTUP
        gd = LK.PL_global_data{_RT}()
        ld = LK.PL_local_data{_RT}(gd)
        st = mktempdir() do d
            f = joinpath(d, "row.pl")
            write(f, "$name :- $body.\n")
            first(LK.load_file!(gd, ld, f))
        end
        @test st === :ok
        ui = LK.Suser_input(ld)
        ui.handle = LK.Sjulia_io(IOBuffer(input), false)
        ui.flags &= ~LK.SIO_ISATTY                      # a pipe, whatever the test's own stdin is
        out = IOBuffer()
        uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
        proc = LK.isCurrentProcedure(sym_key(lk_sym(_RT, name)), 0, LK.MODULE_user(gd))
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        LK.Sflush(uo)
        @test (name, rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST, String(take!(out))) ==
            (name, true, want)
    end
end

@testset "ResetTty: one function block for the three streams, made once (pl-os.c)" begin
    gd = LK.PL_global_data{_RT}()
    ld = LK.PL_local_data{_RT}(gd)
    ui, uo, ue = LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld)
    io = ui.iofunctions
    @test io !== nothing && !io.user_read
    @test uo.iofunctions === io && ue.iofunctions === io
    @test io.table[io.ld] === ld
    @test all(isnothing, gd.ld_table)                   # no entry of the wrapped streams' registry
    ld.prompt_next = false
    LK.ResetTty(ld)
    @test ld.prompt_next
    @test ui.iofunctions === io && uo.iofunctions === io && ue.iofunctions === io
end
