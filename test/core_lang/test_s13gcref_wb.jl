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

# S13TGTRED1: the same for the tracer that a warning starts (pl-init.c `vwarning`: `pl_trace()` under the flag `debug_on_error`). Its two
# messages, `debug_mode(true)` and `trace_mode(true)`, are printed when `trapUndefined` has no foreign frame open above the query. The
# first collection after it ended the process: "relocated_cells = 49, needs_relocation = 48" (test_autoload_swipl.jl).
const _GCR_TRACE_PROGRAM = """
user:exception(undefined_predicate, gcr_twice/0, retry).
:- dynamic mode/1.
:- leash(-all), visible(-all).                  % the tracer shows nothing and asks nothing: `all` leaves the exception port out
:- leash(-exception), visible(-exception).
twice :- catch(gcr_twice, _, true), note_mode.
note_mode :- current_prolog_flag(debug, D), assertz(mode(D)), nodebug.
collect :- twice, findall(X, between(1, 50, X), L), garbage_collect, length(L, 50).
"""

@testset "S13TGTRED1: the tracer a warning starts takes no reference in the frame below its query" begin
    gd = LK.PL_global_data{_GCR}()
    ld = LK.PL_local_data{_GCR}(gd)
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    mktempdir() do dir
        file = joinpath(dir, "gcref_trace.pl")
        write(file, _GCR_TRACE_PROGRAM)
        st, _ = LK.load_file!(gd, ld, file)
        @test st === :ok
    end
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    proc(name) =
        LK.isCurrentProcedure(LK.sym_key(lk_sym(_GCR, name)), 0, LK.MODULE_user(gd))
    modes() = [
        lk_name(LK.child(a, 2)) for a in LK.query_answers(
            ld,
            LK.mk_expr(
                _GCR, _GCR[lk_sym(_GCR, :mode), LK.mk_var(_GCR, LK.fresh_var_keys!(1))]
            )
        )
    ]
    @test LK.validUserStreams(ld)                                               # else no tracer starts
    for (name, force) in ((:twice, false), (:collect, false), (:twice, true))
        fid = LK.PL_open_foreign_frame(ld)
        fr = ld.fli_context
        LK.PL_new_term_refs(ld, 1)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc(name), LK.PL_new_term_refs(ld, 0)
        )
        ld.gc_force = force                                                     # a collection at every safe point
        rc = try
            LK.PL_next_solution(gd, ld, qid)
        finally
            ld.gc_force = false
        end
        @test (name, rc != 0) == (name, true)
        @test (name, ld.fliframes[fr].size) == (name, 1)
        LK.PL_close_query(ld, qid)
        LK.PL_discard_foreign_frame(ld, fid)
    end
    @test modes() == fill(Symbol("true"), 3)                                    # the warning did switch the debug mode on, each time
    @test isempty(LK.stack_violations(ld))
end
