# ORIGINAL: a differential of the stack limit in the lists of a text and a white-box set of a wrapped stream's control function —
# test/core_text/test_s13divstr8_swipl.jl — (os/pl-text.c unify_text over pl-codelist.h INIT_SEQ_STRING; os/pl-file.c controlWrappedIO)
# with swipl. The rows are test_s13divstr8_swipl.pl, run by its all/1; the .out holds swipl 11.1.0's lines (af9e2e7e).
# The *_loop rows are resource errors since 25ebf765d (the lists that a minor collection kept are old data that the next minor collection
# does not look at); the *_major rows run the same loops with the flag gc_generational off, where every list is collected.
# NOT RUN: written edit-only
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _D8_PL = joinpath(@__DIR__, "test_s13divstr8_swipl.pl")
const _D8_OUT = joinpath(@__DIR__, "test_s13divstr8_swipl.out")

# the text of the atom that `name/1` of the program answers
function _d8_call(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::Symbol
)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, name)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "S13DIVSTR8: a list of a text that passes the stack limit is a resource error, garbage is collected (pl-codelist.h)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, _D8_PL)
    @test st === :ok
    want = split(chomp(read(_D8_OUT, String)), '\n')
    got = split(chomp(_d8_call(gd, ld, :all)), '\n')
    @test length(want) == 22
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

# LK-ONLY: the answer of a control function is seen by C callers only. A wrapped file answers as before in swipl too (set_prolog_IO/3 of
# a file: '$size_stream'/2 gives its size, set_stream(S, encoding(octet)) succeeds).
@testset "S13DIVSTR8: the control function of a wrapped stream is controlWrappedIO (pl-file.c wrapIO)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    mktemp() do path, io
        write(io, "hello")
        close(io)
        s, _ = LK.Sopen_file(path, "r")
        n = Ref(Int64(0))
        LK.wrapIO(gd, ld, s, true)
        @test LK.S_control(s, LK.SIO_GETSIZE, n) == 0 && n[] == 5     # the file's own function is asked
        @test LK.S_control(s, LK.SIO_LASTERROR, Ref{Union{Nothing, String}}(nothing)) == -1
        @test LK.Sclose(s, ld) == 0
    end
    # a function set without `control`: `SCONTROL_NONE` by itself, `rval = 0` once wrapped
    t = LK.Sopen_string(ld, UInt8[0x61, 0x62], 2, "r")
    n = Ref(Int64(7))
    @test LK.S_control(t, LK.SIO_GETSIZE, n) == LK.SCONTROL_NONE
    LK.wrapIO(gd, ld, t, true)
    @test LK.S_control(t, LK.SIO_GETSIZE, n) == 0
    @test n[] == 7                                                    # nothing was called
    @test LK.S_control_wrapped(t, LK.SIO_GETSIZE, n) == LK.SCONTROL_NONE
    LK.closeWrappedIO(t, t.wrapped)
    @test LK.S_control(t, LK.SIO_GETSIZE, n) == LK.SCONTROL_NONE      # its own function set again
end
