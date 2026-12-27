# ORIGINAL: the yield of a foreign predicate (S13DIVWAM): pl-vmi.c I_FEXITNDET's `YIELD_PTR` arm (4735-4751) and foreign_resume
# (4578-4603), pl-wam.c PL_next_solution's `YIELD_TERM_FOREIGN` arm (3876-3883) and discardForeignFrame's `YIELD_PTR` arm (656-658),
# pl-error.c ERR_PERMISSION_YIELD (393-404) at the pin 18168e629eab. Upstream's only predicate that yields is one of its WebAssembly
# build (src/wasm/pl-wasm.c:95), so swipl on this machine has no answer: the expected values are read off the C text.
# The dispatch table of the foreign predicates is a compile-time tuple, so the yielding predicate is a more specific method of
# `current_key/1` (for this file's term type only), removed at the end. NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — a foreign call rides the term layer: src/pl-wam.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
# payload: this file redefines an engine method on its own type, which the other files must not see compiled
const _FY = lk_term_type(Union{Int64, Float64, String})

"The calls of the yielding predicate: control, context, arity."
const _FY_LOG = Tuple{Int, UInt, Int}[]
"Whether the second resume leaves a choice point."
const _FY_RETRY = Ref(false)

"`current_key(X)` that yields twice (states 1 and 2), then unifies `X` with 2; on a redo with its context."
function LK.pl_current_key1_va(
    ld::LK.PL_local_data{_FY}, h0::LK.term_t, ac::Int, ctx::LK.control_t{_FY}
)::LK.foreign_t
    push!(_FY_LOG, (ctx.control, ctx.context, ac))
    ctx.control == LK.FRG_CUTTED && return LK.FTRUE
    ctx.control == LK.FRG_FIRST_CALL && return LK.PL_yield_address(1)
    if ctx.control == LK.FRG_RESUME
        n = Int(ctx.context >> LK.FRG_REDO_BITS)
        n == 1 && return LK.PL_yield_address(2)
        LK.PL_unify_integer(ld, h0, n) || return LK.FFALSE
        return _FY_RETRY[] ? LK.PL_retry(7) : LK.FTRUE
    end
    return LK.PL_unify_integer(ld, h0, Int(ctx.context)) ? LK.FTRUE : LK.FFALSE
end

const _FY_PROGRAM = """
fy3(A, B, X) :- A = B, current_key(X), A = B.
fy2(X) :- current_key(X), X > 5.
"""
const _FY_FLAGS = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS

"An engine with the program and the query `name(..)` of arity `n` opened with `flags`: `(gd, ld, qid, args)`."
function _fy_query(name::Symbol, n::Int, flags)
    empty!(_FY_LOG)
    gd = LK.PL_global_data{_FY}()
    ld = LK.PL_local_data{_FY}(gd)
    f = joinpath(mktempdir(), "fy.pl")
    write(f, _FY_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_FY, name)), n, LK.MODULE_user(gd))
    @assert proc !== nothing
    av = LK.PL_new_term_refs(ld, n)
    return gd, ld, LK.PL_open_query(gd, ld, nothing, flags, proc, av), av
end

const _FY_FIRST = (Int(LK.FRG_FIRST_CALL), UInt(0), 1)
const _FY_RES1 = (Int(LK.FRG_RESUME), UInt(1) << 2, 1)
const _FY_RES2 = (Int(LK.FRG_RESUME), UInt(2) << 2, 1)

try
    @testset "a yield leaves PL_next_solution and is resumed (deterministic exit)" begin
        _FY_RETRY[] = false
        gd, ld, qid, av = _fy_query(:fy3, 3, _FY_FLAGS | LK.PL_Q_ALLOW_YIELD)
        @test LK.PL_S_YIELD == 255
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_YIELD
        @test LK.PL_yielded(ld, qid) == LK.YIELD_TERM_FOREIGN
        @test _FY_LOG == [_FY_FIRST]
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_YIELD          # it yields again
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_LAST
        @test LK.PL_yielded(ld, qid) == 0
        @test LK.PL_get_integer(ld, av + 2) == 2
        # called with its own arity (1), not that of the query's goal (3)
        @test _FY_LOG == [_FY_FIRST, _FY_RES1, _FY_RES2]
        LK.PL_close_query(ld, qid)
    end

    @testset "a resumed predicate leaves a choice point" begin
        _FY_RETRY[] = true
        gd, ld, qid, av = _fy_query(:fy2, 1, _FY_FLAGS | LK.PL_Q_ALLOW_YIELD)
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_YIELD
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_YIELD
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_LAST           # 2 > 5 fails, the redo gives 7
        @test LK.PL_get_integer(ld, av) == 7
        @test _FY_LOG == [_FY_FIRST, _FY_RES1, _FY_RES2, (Int(LK.FRG_REDO), UInt(7), 1)]
        LK.PL_close_query(ld, qid)
    end

    @testset "a query closed while it holds a yield: FRG_CUTTED with the state" begin
        _FY_RETRY[] = false
        gd, ld, qid, _ = _fy_query(:fy2, 1, _FY_FLAGS | LK.PL_Q_ALLOW_YIELD)
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_YIELD
        LK.PL_close_query(ld, qid)
        @test _FY_LOG == [_FY_FIRST, (Int(LK.FRG_CUTTED), UInt(1) << 2, 1)]
        @test ld.query == 0
    end

    @testset "a query without PL_Q_ALLOW_YIELD: permission_error(yield, engine, Self)" begin
        _FY_RETRY[] = false
        gd, ld, qid, _ = _fy_query(:fy2, 1, _FY_FLAGS)
        @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_EXCEPTION
        ex = LK.PL_exception(ld, qid)
        @test ex != 0
        a = LK.PL_new_term_refs(ld, 4)
        @test LK._PL_get_arg(ld, 1, ex, a)                               # error(Formal, Context)
        @test LK._PL_get_arg(ld, 2, ex, a + 1)
        @test LK.PL_is_functor(ld, a, LK.mk_sym(_FY, :permission_error), 3)
        for (i, what) in ((1, "yield"), (2, "engine"), (3, "main"))
            @test LK._PL_get_arg(ld, i, a, a + 2)
            @test String(lk_name(LK.PL_get_atom(ld, a + 2))) == what
        end
        @test LK._PL_get_arg(ld, 2, a + 1, a + 3)                        # context(_, Message)
        @test String(lk_name(LK.PL_get_atom(ld, a + 3))) == "not an async query"
        LK.PL_close_query(ld, qid)
    end
finally
    m = which(
        LK.pl_current_key1_va,
        Tuple{LK.PL_local_data{_FY}, LK.term_t, Int, LK.control_t{_FY}}
    )
    parentmodule(m) === LK || Base.delete_method(m)
end
