# ORIGINAL: white-box cases of S13CIFIX14's engine repairs: no swipl-devel counterpart.
# test/foreign/test_s13cifix14_wb.jl: the reader's positions make room for their term references (pl-fli.c PL_new_term_ref), a foreign
# predicate's -1 is a signed number (pl-wam.c error_foreign_return_code), dlerror's message survives (pl-load.c).
# NOT RUN: written edit-only
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _C14 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# swipl 10.1.20 prints the two answers below for the same goals
const _C14_PL = raw"""
row(N, Line) :-
    numlist(1, N, L0), findall(aaaaaaaaaaaaaaaaaaa, member(_, L0), L), atomic_list_concat(L, +, A0), atom_concat(A0, ' .', A),
    open_string(A, S), read_term(S, _, [subterm_positions(P)]), close(S),
    P = term_position(From, To, FF, _, [_, _]), format(atom(Line), "~w-~w-~w", [From, FF, To]).
"""

@testset "S13CIFIX14: the positions of a long term have room for their references" begin
    gd = LK.PL_global_data{_C14}()
    ld = LK.PL_local_data{_C14}(gd)
    path = joinpath(mktempdir(), "row.pl")
    write(path, _C14_PL)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    for (n, want) in ((1000, "0-19979-19999"), (20000, "0-399979-399999"))
        g = LK.mk_expr(
            _C14, _C14[lk_sym(_C14, :row), LK.mk_gnd(_C14, n), lk_var(_C14, UInt64(1))]
        )
        q = LK.mk_expr(_C14, _C14[lk_sym(_C14, Symbol(":")), lk_sym(_C14, :user), g])
        got = String[
            LK.sym_text(LK.child(LK.child(a, 3), 3)) for a in LK.query_answers(ld, q)
        ]
        @test got == [want]
    end
end

@testset "S13CIFIX14: a reference made at the end of the local stack grows it" begin
    gd = LK.PL_global_data{_C14}()
    ld = LK.PL_local_data{_C14}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    while ld.lTop < ld.lMax
        LK.PL_new_term_ref(ld)
    end
    lmax = ld.lMax
    r = LK._err_int(ld, 7)
    @test r != 0 && LK.PL_get_integer(ld, r) == 7
    @test ld.lMax > lmax && ld.lTop <= ld.lMax
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "S13CIFIX14: the foreign return value -1 is reported as -1" begin
    gd = LK.PL_global_data{_C14}()
    ld = LK.PL_local_data{_C14}(gd)
    LK.error_foreign_return_code(ld, reinterpret(LK.foreign_t, -1))
    @test ld.exception_term != 0
    fid = LK.PL_open_foreign_frame(ld)
    formal, arg = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, ld.exception_term, formal)            # error(Formal, _)
    @test LK.PL_is_functor(ld, formal, lk_sym(_C14, :domain_error), 2)
    LK._PL_get_arg(ld, 2, formal, arg)
    @test LK.PL_get_integer(ld, arg) == -1
    LK.PL_close_foreign_frame(ld, fid)
    LK.PL_clear_exception(ld)
end

@testset "S13CIFIX14: the message of a failed dlopen is there at the first dlerror" begin
    LK._DLERROR[] = C_NULL                              # as in a new process
    @test LK.PL_dlopen("/nonexistent/lk_s13cifix14.so", LK.RTLD_NOW) == C_NULL
    @test startswith(LK.PL_dlerror(), "/nonexistent/lk_s13cifix14.so: ")
    @test LK.PL_dlerror() == ""                         # reading it ends it
    # what Julia looks up between the two calls does not end it, a call that succeeds does
    @test LK.PL_dlopen("/nonexistent/lk_s13cifix19.so", LK.RTLD_NOW) == C_NULL
    @test ccall(:dlsym, Ptr{Cvoid}, (Ptr{Cvoid}, Cstring), C_NULL, "getpid") != C_NULL
    @test startswith(LK.PL_dlerror(), "/nonexistent/lk_s13cifix19.so: ")
    @test LK.PL_dlopen("/nonexistent/lk_s13cifix19.so", LK.RTLD_NOW) == C_NULL
    @test LK.PL_dlsym(C_NULL, "getpid") != C_NULL
    @test LK.PL_dlerror() == ""
end
