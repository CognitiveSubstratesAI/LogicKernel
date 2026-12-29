# ORIGINAL: the unit test of A_CMP_VV and A_CMP_VI (swipl-devel V10.1.21: pl-comp.c arithCompilable, compileArithCmpVar, cmpFunctor;
# pl-vmi.c A_CMP_VV, A_CMP_VI, a_cmp_slow). The code of a clause is read from the C of 10.1.21 (the swipl on PATH is 10.1.20, which has
# no such instruction); the answers of the goals (ac04) are the same in 10.1.20, which was asked for them.
# test/core_lang/test_sync10121_arithcmp.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the compiler and the run loop walk the term layer: src/pl-comp.jl, src/pl-vmi.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database with `text` consulted under `optimise`."
function _ap_new(text::String)
    gd = LK.PL_global_data{_AP}()
    ld = LK.PL_local_data{_AP}(gd)
    f = joinpath(mktempdir(), "arithcmp.pl")
    write(f, ":- set_prolog_flag(optimise, true).\n" * text)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return gd, ld
end
_ap_proc(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(sym_key(lk_sym(_AP, name)), arity, LK.MODULE_user(gd))
_ap_codes(gd, name::Symbol, arity::Int) =
    _ap_proc(gd, name, arity).definition.impl_clauses.first_clause.clause.codes

"The outcome of `name/0`: `:yes`, `:no` or `:exception` (`:true` is the Boolean, no symbol)."
function _ap_run(gd, ld, name::Symbol)::Symbol
    fid = LK.PL_open_foreign_frame(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(
        gd, ld, nothing, flags, _ap_proc(gd, name, 0), LK.PL_new_term_refs(ld, 1)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return if rc == LK.PL_S_EXCEPTION
        :exception
    elseif rc == LK.PL_S_FALSE
        :no
    else
        :yes
    end
end

const _AP_OPS = (
    ("<", LK.LT),
    (">", LK.GT),
    ("=<", LK.LE),
    (">=", LK.GE),
    ("=\\=", LK.NE),
    ("=:=", LK.EQ)
)

@testset "ac01 Var <cmp> Var and Var <cmp> SmallInt are one instruction, with the comparison as first operand" begin
    text = join(
        "vv$i(A, B) :- A $op B.\nvi$i(A) :- A $op -7.\n" for
        (i, (op, _)) in enumerate(_AP_OPS)
    )
    gd, _ = _ap_new(text)
    for (i, (_, cmp)) in enumerate(_AP_OPS)
        @test _ap_codes(gd, Symbol("vv$i"), 2) ==
            LK.code[
            LK.I_ENTER, LK.A_CMP_VV, cmp, LK.VAROFFSET(0), LK.VAROFFSET(1), LK.I_EXIT
        ]
        @test _ap_codes(gd, Symbol("vi$i"), 1) ==
            LK.code[
            LK.I_ENTER,
            LK.A_CMP_VI,
            cmp,
            LK.VAROFFSET(0),
            reinterpret(LK.code, Int64(-7)),
            LK.I_EXIT
        ]
    end
end

@testset "ac02 any other operand: A_ENTER and the comparison's own instruction" begin
    gd, _ = _ap_new("""
        d(A) :- A < 1.5.
        l(A) :- 1 < A.
        z(A) :- A < 100000000000000000000.
        e(A, B) :- A < B + 1.
        """)
    for (name, ar) in ((:d, 1), (:l, 1), (:z, 1), (:e, 2))
        cd = _ap_codes(gd, name, ar)
        @test cd[2] == LK.A_ENTER && LK.A_LT in cd && !(LK.A_CMP_VV in cd) &&
            !(LK.A_CMP_VI in cd)
    end
end

@testset "ac03 a \"char\" list whose element or tail is unbound is evaluated at run time (arithCompilable)" begin
    gd, ld = _ap_new("""
        c1(C) :- [C] =:= 0'a.
        c2(T) :- 0'a =:= max([0'a|T], 0).
        c3 :- [0'a] =:= 0'a.
        ok :- c1(0'a), c2([]), c3.
        no :- c1(0'b).
        """)
    @test LK.I_DEPART in _ap_codes(gd, :c1, 1) && !(LK.A_ENTER in _ap_codes(gd, :c1, 1))
    @test LK.I_DEPART in _ap_codes(gd, :c2, 1) && !(LK.A_ENTER in _ap_codes(gd, :c2, 1))
    @test LK.A_ENTER in _ap_codes(gd, :c3, 0)
    @test _ap_run(gd, ld, :ok) === :yes && _ap_run(gd, ld, :no) === :no
end

# (name, body, outcome): the bodies call `vv(A, B) :- A < B` and its fellows with the operands bound at run time
const _AP_ROWS = [
    (:r1, "lt(1, 2), gt(2, 1), le(2, 2), ge(2, 2), ne(1, 2), eq(2, 2)", :yes),
    (:r2, "lt(2, 1)", :no), (:r3, "gt(1, 2)", :no), (:r4, "le(3, 2)", :no),
    (:r5, "ge(2, 3)", :no), (:r6, "ne(2, 2)", :no), (:r7, "eq(1, 2)", :no),
    (
        :r8,
        "lt(1+2, 4), lt(1.5, 2), eq(2.0, 2), gt(100000000000000000000, 1), eq(1r3, 2r6)",
        :yes
    ),   # a_cmp_slow
    (:r9, "lt(4, 1+2)", :no),
    (:r10, "ilt(1+1), ilt(2.5), ilt(-100000000000000000000)", :yes),
    (:r11, "ilt(3.5)", :no),
    (:r12, "lt(_, 1)", :exception), (:r13, "lt(1, foo)", :exception),
    (:r14, "ilt(_)", :exception),
    (:r15, "f(1, a), f(5, b), f(1.0, a), f(2+3, b)", :yes),
    (:r16, "f(foo, _)", :exception)
]

@testset "ac04 the answers: small integers inline, the rest through compareNumbers, the else branch of a fast condition" begin
    text =
        """
     lt(A, B) :- A < B.
     gt(A, B) :- A > B.
     le(A, B) :- A =< B.
     ge(A, B) :- A >= B.
     ne(A, B) :- A =\\= B.
     eq(A, B) :- A =:= B.
     ilt(A) :- A < 3.
     f(X, Y) :- ( X < 3 -> Y = a ; Y = b ).
     """ * join("$name :- $body.\n" for (name, body, _) in _AP_ROWS)
    gd, ld = _ap_new(text)
    @test LK.C_FASTCOND in _ap_codes(gd, :f, 2)                     # try_fast_condition knows the instruction
    for (name, _, expected) in _AP_ROWS
        @test (name, _ap_run(gd, ld, name)) == (name, expected)
    end
end

@testset "ac05 the clause decompiles to the goal it was compiled from (cmpFunctor)" begin
    text = join(
        "vv$i(A, B) :- A $op B.\nvi$i(A) :- A $op -7.\n" for
        (i, (op, _)) in enumerate(_AP_OPS)
    )
    checks = join(
        (
        "k$i :- clause(vv$i(X, Y), G), G == (X $op Y), clause(vi$i(Z), H), H == (Z $op -7).\n"
        for (i, (op, _)) in enumerate(_AP_OPS)
    )
    )
    gd, ld = _ap_new(text * checks)
    for i in eachindex(_AP_OPS)
        @test _ap_run(gd, ld, Symbol("k$i")) === :yes
    end
end
