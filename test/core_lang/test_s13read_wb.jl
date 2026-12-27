# ORIGINAL: white-box rows of src/pl-read.jl that swipl cannot be asked (S13READ2), against pl-read.c at 18168e629eab.
# test/core_lang/test_s13read_wb.jl
#   * raw_read (pl-read.c 2047-2064): a terminal with a descriptor is read in the mode `ttytab` holds and put back in its own. swipl changes a
#     mode only on a terminal. The mode inside the read is seen through the prompt, as in test_refsm_tty_swipl.jl: a wrapped user_input
#     (`Sread_user`, pl-file.c) writes the prompt before a read unless the stream is in raw mode.
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SRW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "raw_read: a terminal is read in the mode of ttytab, its own mode put back (pl-read.c 2050-2056)" begin
    # (row, the stream has a descriptor, the mode of ttytab, the stream's mode, a prompt is written: the read is cooked)
    rows = [
        ("raw", true, LK.TTY_COOKED, LK.TTY_RAW, true),
        ("cooked", true, LK.TTY_RAW, LK.TTY_COOKED, false),
        ("both cooked", true, LK.TTY_COOKED, LK.TTY_COOKED, true),
        ("no descriptor", false, LK.TTY_COOKED, LK.TTY_RAW, false)
    ]
    @testset "$row" for (row, has_fd, tab, mode, prompted) in rows
        gd = LK.PL_global_data{_SRW}()
        ld = LK.PL_local_data{_SRW}(gd)
        ui = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("abc.\n"))
        out = IOBuffer()
        uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
        ui.flags |= LK.SIO_ISATTY
        LK.wrapIO(gd, ld, ui, true)
        open("/dev/null", "r") do null              # a descriptor that is no terminal: only the stream's mode moves
            ui.fileno = has_fd ? Int(Base.cconvert(Cint, Base._fd(null))) : -1     # the number of a RawFD
            gd.os_tty.tab.mode = tab
            LK.Sset_ttymode(ui, mode)
            ld.prompt_next = true
            fid = LK.PL_open_foreign_frame(ld)
            t = LK.PL_new_term_ref(ld)
            @test LK.read_term(t, LK.init_read_data(gd, ld, ui))
            @test LK.PL_get_atom(ld, t) !== nothing
            LK.PL_close_foreign_frame(ld, fid)
            LK.Sflush(uo)
            @test isempty(take!(out)) === !prompted
            @test LK.Sttymode(ui) == mode
            ui.fileno = -1
        end
    end
end
