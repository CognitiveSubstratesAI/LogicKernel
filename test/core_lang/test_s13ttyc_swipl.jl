# ORIGINAL: S13TTYC's tests: the flag tty_control from the standard streams, statistics(c_stack, X) and a thread's C stack figures; no
# swipl-devel counterpart. swipl's answers (10.1, `swipl -q -f none -F none`, queried for this file): current_prolog_flag(tty_control, X) is
# `true` with standard input and output on a pty (under `script -qc`), `false` with them piped, also under `--tty` and `--tty=true`, and
# `false` on a pty under `--no-tty`; statistics(c_stack, X) is the soft stack limit (8388608 by default).
# allow-new-artifact: S13TTYC, the test of pl-file.c initIO's tty_control, pl-prims.c's c_stack key and start_thread's CStackSize
# TERM TYPES PER CHUNK: ALL — src/pl-prims.jl (the c_stack key), src/pl-thread.jl (start_thread), src/os/pl-file.jl (initIO)
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Run `f()` with standard input and output on /dev/null."
_tc_notty(f) = redirect_stdio(f; stdin=devnull, stdout=devnull)

"Run `f()` with standard input on the slave of a new pty, and standard output on it too unless `piped`."
function _tc_tty(f; piped::Bool=false)
    m = ccall(:posix_openpt, Cint, (Cint,), 0x2 | 0x100)        # O_RDWR | O_NOCTTY
    m >= 0 || error("posix_openpt")
    ccall(:grantpt, Cint, (Cint,), m) == 0 && ccall(:unlockpt, Cint, (Cint,), m) == 0 ||
        error("grantpt/unlockpt")
    name = unsafe_string(ccall(:ptsname, Cstring, (Cint,), m))
    s = ccall(:open, Cint, (Cstring, Cint), name, 0x2 | 0x100)
    s >= 0 || error("open $name")
    tty = Base.TTY(RawFD(s))
    try
        return redirect_stdio(f; stdin=tty, stdout=piped ? devnull : tty)
    finally
        close(tty)
        ccall(:close, Cint, (Cint,), m)
    end
end

_tc_flag(gd) = LK.sym_text(LK.current_prolog_flag(gd, "tty_control").a)
_tc_mask(ld) = LK.truePrologFlag(ld, LK.PLFLAG_TTY_CONTROL)
_tc_engine(gd) = LK.PL_local_data{_TC}(gd)

@testset "tc01: tty_control follows the standard streams (pl-file.c initIO)" begin
    gd = LK.PL_global_data{_TC}()
    ld = _tc_tty(() -> _tc_engine(gd))
    @test _tc_flag(gd) == "true"
    @test _tc_mask(ld)
    ld2 = _tc_notty(() -> _tc_engine(gd))                      # before PL_initialise each engine reads its streams
    @test _tc_flag(gd) == "false"
    @test !_tc_mask(ld2)
    ld3 = _tc_tty(() -> _tc_engine(gd))                        # and the database's cleared flag does not stick
    @test _tc_flag(gd) == "true"
    @test _tc_mask(ld3)
    ld4 = _tc_tty(() -> _tc_engine(gd); piped=true)             # stdout alone no terminal clears it too
    @test _tc_flag(gd) == "false"
    @test !_tc_mask(ld4)
end

@testset "tc02: after PL_initialise a new engine leaves the flag alone" begin
    gd = LK.PL_global_data{_TC}()
    _tc_tty(() -> _tc_engine(gd))
    gd.initialised = true
    ld = _tc_notty(() -> _tc_engine(gd))
    @test _tc_flag(gd) == "true"
    @test _tc_mask(ld)
end

@testset "tc03: --tty=true on no terminal stays false, --no-tty on a terminal is false" begin
    argv(o) = String["swipl", o, "-f", "none", "-F", "none", "-t", "halt"]
    gd, ld, ok = _tc_notty(() -> LK.PL_initialise!(_TC, argv("--tty=true")))
    @test ok
    @test _tc_flag(gd) == "false"
    @test !_tc_mask(ld)
    gd, ld, ok = _tc_tty(() -> LK.PL_initialise!(_TC, argv("--no-tty")))
    @test ok
    @test _tc_flag(gd) == "false"
    @test !_tc_mask(ld)
    gd, ld, ok = _tc_tty(() -> LK.PL_initialise!(_TC, argv("--tty=true")))
    @test ok
    @test _tc_flag(gd) == "true"
    @test _tc_mask(ld)
end

const _TC_PL = """
tc_main(S) :- statistics(c_stack, S).
tc_thread(S) :- thread_create(tc_child, Id), thread_join(Id, E), ( E = exited(c(S)) -> true ; S = E ).
tc_child :- statistics(c_stack, S), thread_exit(c(S)).
"""

"The first answer of `name(X)`, an integer."
function _tc_int(gd, ld, name::String)::Int
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TC, Symbol(name))), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TC, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
    try
        LK.PL_next_solution(gd, ld, qid) != 0 || error("$name/1 has no answer")
        v = LK.PL_get_int64_api(ld, a)
        v === nothing && error("$name/1: not an integer")
        return v
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "tc04: statistics(c_stack, S) is the C stack's size, in main and in a thread" begin
    gd = LK.PL_global_data{_TC}()
    ld = LK.PL_local_data{_TC}(gd)
    path = joinpath(mktempdir(), "tc.pl")
    write(path, _TC_PL)
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    soft = split(
        only(filter(startswith("Max stack size"), readlines("/proc/self/limits")))
    )[4]
    @test _tc_int(gd, ld, "tc_main") == (soft == "unlimited" ? 0 : parse(Int, soft))
    @test _tc_int(gd, ld, "tc_thread") > 0
end
