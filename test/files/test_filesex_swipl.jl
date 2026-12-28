# ORIGINAL: a differential of library(filesex)'s foreign predicates (packages/clib/files.c) against swipl at the pin
# test/files/test_filesex_swipl.jl — set_time_file/3, link_file/3, files_ex:file_mode_/2 and chmod_/2, through ONE program
# (test_filesex_swipl.pl: rows t(Name, Line), each row printing its own answer), the kernel's lines compared with
# test_filesex_swipl.out — written from swipl 11.1.0 (af9e2e7e, 2026-11-30: the runs in two fresh directories printed
# the same); row t27 is `representation_error(int(99999999999))` there and in 10.1.21, `representation_error(int)` in 10.1.20.
# With `swipl` on PATH the .out is checked against a live run too. The rows run in order in a fresh directory.
# The second testset pins the route that reaches the library, `use_foreign_library/1` through library(shlib) and
# `open_shared_object/3`, which knows the kernel's packages by name (src/pl-load.jl). k01-k03 and k06-k11 are swipl's
# answers; k04 and k05 ask `'$activate_static_extension'/1`, which swipl's build does not have.
# NOT RUN when written (edit-only, FILESEX-2): every expectation on the kernel is UNVERIFIED on the kernel: gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _FX_PL = joinpath(@__DIR__, "test_filesex_swipl.pl")
const _FX_OUT = joinpath(@__DIR__, "test_filesex_swipl.out")
const _FX_NROWS = 42
const _FX_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
_fx_names(prefix::String, n::Int)::Vector{String} =
    [prefix * lpad(i, 2, '0') for i in 1:n]

"The goal `user:pred(name, L)`, `L` a variable."
function _fx_goal(::Type{T}, pred::String, name::String)::T where {T}
    g = LK.mk_expr(
        T, T[lk_sym(T, Symbol(pred)), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
    )
    return LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
end

"The kernel's lines `NAME ANSWER` of the rows `names` of `pred/2`, in order, after loading the program `path`."
function _fx_kernel(::Type{T}, path::String, pred::String, names::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    lines = String[]
    for name in names
        n = 0
        for a in LK.query_answers(ld, _fx_goal(T, pred, name))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

# what swipl runs over the same program
const _FX_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 42, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Print the lines that differ, whole, then require the two equal."
function _fx_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "FILESEX: files.c's four predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_FX_OUT)
    # non-vacuity: every row answered, successes and errors of both operating-system classes among them
    @test length(want) == _FX_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) > 20 && count(contains(" ex("), want) > 12
    @test count(contains("permission_error("), want) >= 3
    got = mktempdir() do d
        cd(() -> _fx_kernel(_FX, _FX_PL, "t", _fx_names("t", _FX_NROWS)), d)
    end
    _fx_same(got, want)
end

@testset "FILESEX oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_FX_OUT)) == _FX_NROWS
    if _FX_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_filesex_swipl.out)"
    else
        live = mktempdir() do d
            drv = joinpath(mktempdir(), "drv.pl")
            write(drv, _FX_DRIVER)
            cmd = `$(_FX_SWIPL) -f none -q -g main -t halt $drv -- $(_FX_PL)`
            String.(
                split(
                    chomp(
                        read(
                            pipeline(Cmd(cmd; dir=d); stdin=devnull, stderr=devnull), String
                        )
                    ),
                    '\n'
                )
            )
        end
        _fx_same(live, readlines(_FX_OUT))
    end
end

# ---- the route to a foreign library
const _FX_ROUTE_PL = raw"""
p(T, L) :- copy_term(T, C), numbervars(C, 0, _), format(atom(L), "~W", [C, [quoted(true), numbervars(true)]]).
raised(G, R) :- catch(( call(G) -> R = true ; R = false ), error(F, _), R = raised(F)).

k(k01, L) :- catch('$syspreds':use_foreign_library_noi(user:foreign(lk_nosuch)), E, true), p(E, L).
k(k02, L) :- raised('$syspreds':use_foreign_library_noi(user:foreign(readutil)), R), p(R, L).
% loading/1 is library(shlib)'s: syspred.pl:551-591 is not compiled
k(k03, L) :- raised('$syspreds':loading(_), R), p(R, L).
k(k04, L) :- raised('$activate_static_extension'(_), R), p(R, L).
% a string names an extension too, and the predicates go into the CONTEXT module; outside use_foreign_library/1
% the hook files them under '<spontaneous>'
k(k05, L) :- use_module(library(shlib)), raised(@('$activate_static_extension'("files"), lk_fx_mod), R1),
    raised(predicate_property(lk_fx_mod:chmod_(_, _), foreign), R2),
    findall(lk_fx_mod:P, shlib:foreign_predicate('<spontaneous>', lk_fx_mod:P), Ps), p(R1-R2-Ps, L).
k(k06, L) :- use_module(library(filesex)), current_foreign_library(foreign(files), Ps), p(Ps, L).
% the shared object is loaded already (k02), so library(readutil)'s link_foreign/0 defines nothing in read_util
k(k07, L) :- use_module(library(readutil)),
    open(lk_fx_line, write, W), write(W, abc), nl(W), close(W),
    open(lk_fx_line, read, S), read_line_to_codes(S, Cs), close(S),
    raised(predicate_property(read_util:read_line_to_codes(_, _), dynamic), D),
    raised(clause(read_util:read_line_to_codes(_, _), _), C),
    p(Cs-D-C, L).
k(k08, L) :- catch(load_foreign_library(foreign(lk_nosuch)), E, true), p(E, L).
k(k09, L) :- current_prolog_flag(open_shared_object, F), p(F, L).
% a library that is loaded is not loaded again, into no other module either
k(k10, L) :- use_module(library(filesex)), use_foreign_library(foreign(files)),
    findall(M-I, shlib:current_library(foreign(files), I, _, M, _), Is), p(Is, L).
k(k11, L) :- findall(N/A, ( member(N/A, [use_foreign_library/1, use_foreign_library/2, use_foreign_library_noi/1,
        ensure_shlib/0, current_foreign_library/2, loading/1]), functor(H, N, A),
        predicate_property('$syspreds':H, defined), \+ predicate_property('$syspreds':H, imported_from(_)) ), Ps), p(Ps, L).
% k02 put the foreign predicates into user: clause/2 may not read them
k(k12, L) :- raised(predicate_property(user:read_line_to_codes(_, _), foreign), F),
    raised(clause(user:read_line_to_codes(_, _), _), C), p(F-C, L).
"""

const _FX_ROUTE_WANT = String[
    # swipl 11.1.0, the same goal: this term
    "k01 error(shared_object(open,'lk_nosuch: cannot open shared object file: No such file or directory'),context(system:open_shared_object/3,A))",
    # swipl 11.1.0: succeeds (it loads the shared object readutil); here the kernel's own
    "k02 true",
    # swipl 11.1.0
    "k03 raised(existence_error(procedure,'\$syspreds':loading/1))",
    # swipl 11.1.0: '$activate_static_extension'/1 is not defined; instantiation_error is CVT_EXCEPTION's (pl-load.c)
    "k04 raised(instantiation_error)",
    # swipl 11.1.0: not defined (as above). By hand: in registration order, as k06
    "k05 true-true-[lk_fx_mod:set_time_file(A,B,C),lk_fx_mod:link_file(D,E,F),lk_fx_mod:file_mode_(G,H),lk_fx_mod:chmod_(I,J)]",
    # swipl 11.1.0
    "k06 [files_ex:set_time_file(A,B,C),files_ex:link_file(D,E,F),files_ex:file_mode_(G,H),files_ex:chmod_(I,J)]",
    # swipl 11.1.0, the whole program: k02 loaded readutil into user, so read_util has no definition of its own
    "k07 [97,98,99]-false-false",
    # swipl 10.1.20, the same goal: this term (library(shlib) calls open_shared_object/3)
    "k08 error(shared_object(open,'lk_nosuch: cannot open shared object file: No such file or directory'),context(system:open_shared_object/3,A))",
    # swipl 11.1.0, the same goals
    "k09 true",
    "k10 [files_ex-install_files]",
    "k11 [use_foreign_library/1,use_foreign_library/2,use_foreign_library_noi/1,ensure_shlib/0]",
    # swipl 11.1.0, the whole program
    "k12 true-raised(permission_error(access,private_procedure,read_line_to_codes/2))"
]

@testset "FILESEX: use_foreign_library/1 through library(shlib) (its rows, swipl beside each)" begin
    got = mktempdir() do d
        f = joinpath(d, "route.pl")
        write(f, _FX_ROUTE_PL)
        cd(() -> _fx_kernel(_FX, f, "k", _fx_names("k", length(_FX_ROUTE_WANT))), d)
    end
    _fx_same(got, _FX_ROUTE_WANT)
end

# swipl's build has shared objects, so it has no answer for this arm: the value is our own (the DIVERGES of pl-load.jl).
@testset "FILESEX: '\$activate_static_extension'/1 fails when the install function leaves an exception" begin
    gd = LK.PL_global_data{_FX}()
    ld = LK.PL_local_data{_FX}(gd)
    ld.GD = gd
    ctx = LK.control_t{_FX}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_FX, :files))
    @test LK.pl_activate_static_extension1_va(ld, t, 1, ctx) == LK.FTRUE
    # the exception stands in for one the install function leaves. It is raised before the call, so the hook '$foreign_registered'/2, which each
    # registration calls and whose query drops a pending exception, is taken out of this database (notify_registered_foreign, pl-fli.c:5099).
    delete!(
        LK.MODULE_system(gd).procedures,
        (sym_key(lk_sym(_FX, Symbol("\$foreign_registered"))), 2)
    )
    e = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, e, lk_sym(_FX, :boom))
    LK.PL_raise_exception(ld, e)
    @test ld.exception_term != 0
    @test LK.pl_activate_static_extension1_va(ld, t, 1, ctx) == LK.FFALSE
    LK.PL_clear_exception(ld)
    LK.PL_discard_foreign_frame(ld, fid)
end
