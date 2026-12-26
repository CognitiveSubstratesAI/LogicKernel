# ORIGINAL: S13GCREF — white-box test of an exception no query catches, on every term type (src/pl-wam.jl, pl-vmi.c b_throw_debug).
# The message of an uncaught exception is built from term references. They belong to a frame of their own (the C makes them inside
# `printMessage`'s frame): a foreign frame that is open below the query must not grow by them, because its slots end where the query
# begins, and the stack collector would follow the words of the query as references of that frame. Found by 655 goals at a toplevel
# (evidence S13GCREF): the collector ended the process in its 167th run. The expected value is the C's: `fr->size` is not touched.
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the message of an uncaught exception: src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GCR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _GCR_PROGRAM = """
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3, seen/1.
user:message_hook(T, error, _) :- assertz(seen(T)).
ball :- throw(my_ball).
type :- atom_length(_, _).
fails :- fail.
:- set_prolog_flag(debug_on_error, false).      % no tracer: it would ask the user
"""

@testset "S13GCREF: an uncaught exception takes no reference in the frame below its query" begin
    gd = LK.PL_global_data{_GCR}()
    ld = LK.PL_local_data{_GCR}(gd)
    mktempdir() do dir
        file = joinpath(dir, "gcref.pl")
        write(file, _GCR_PROGRAM)
        st, _ = LK.load_file!(gd, ld, file)
        @test st === :ok
    end
    proc(name) =
        LK.isCurrentProcedure(LK.sym_key(lk_sym(_GCR, name)), 0, LK.MODULE_user(gd))
    seen() = length(
        LK.query_answers(
            ld,
            LK.mk_expr(
                _GCR, _GCR[lk_sym(_GCR, :seen), LK.mk_var(_GCR, LK.fresh_var_keys!(1))]
            )
        )
    )
    before = ld.fli_context
    for (name, messages) in ((:ball, 1), (:type, 2), (:ball, 3), (:fails, 3))
        fid = LK.PL_open_foreign_frame(ld)
        fr = ld.fli_context
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_NORMAL, proc(name), LK.PL_new_term_refs(ld, 0)
        )
        @test LK.PL_next_solution(gd, ld, qid) == 0
        @test (LK.PL_exception(ld, qid) != 0) == (name !== :fails)
        @test ld.fliframes[fr].size == 0                                        # the frame below the query is as it was
        LK.PL_close_query(ld, qid)
        LK.PL_discard_foreign_frame(ld, fid)
        @test ld.fli_context == before
        @test seen() == messages                                                # the message was printed, once
    end
    @test isempty(LK.stack_violations(ld))
end
