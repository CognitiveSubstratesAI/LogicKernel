# ORIGINAL: a differential of library(filesex)'s foreign predicates (packages/clib/files.c) against swipl at the pin
# test/files/test_filesex_swipl.jl — set_time_file/3, link_file/3, files_ex:file_mode_/2 and chmod_/2, through ONE program
# (test_filesex_swipl.pl: rows t(Name, Line), each row printing its own answer), the kernel's lines compared with
# test_filesex_swipl.out — written from swipl 11.1.0 (af9e2e7e, 2026-11-30: the runs in two fresh directories printed
# the same), but row t27 is the branch's PIN's (swipl 10.1.20: `representation_error(int)`; 11.1.0 prints
# `representation_error(int(99999999999))`, so t27 changes when the sync moves the pin).
# With `swipl` on PATH the .out is checked against a live run too. The rows run in order in a fresh directory.
# The second testset pins the route that reaches the library, `use_foreign_library/1` through
# `'$activate_static_extension'/1` (src/pl-load.jl; pl-load.c under O_STATIC_EXTENSIONS). swipl's build has shared
# objects and no such predicate: each row carries swipl's answer in a comment (k01, k02, k07, k08 match it).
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

# ---- the static-extension route (the known differences)
const _FX_ROUTE_PL = raw"""
p(T, L) :- copy_term(T, C), numbervars(C, 0, _), format(atom(L), "~W", [C, [quoted(true), numbervars(true)]]).
raised(G, R) :- catch(( call(G) -> R = true ; R = false ), error(F, _), R = raised(F)).

k(k01, L) :- catch('$syspreds':use_foreign_library_noi(user:foreign(lk_nosuch)), E, true), p(E, L).
k(k02, L) :- raised('$syspreds':use_foreign_library_noi(user:foreign(readutil)), R), p(R, L).
% setup_call_cleanup/3 erases loading/1 after the errors above
k(k03, L) :- raised('$syspreds':loading(_), R), p(R, L).
k(k04, L) :- raised('$activate_static_extension'(_), R), p(R, L).
% a string names an extension too, and the predicates go into the CONTEXT module; outside use_foreign_library/1
% the hook files them under '<spontaneous>'
k(k05, L) :- raised(@('$activate_static_extension'("files"), lk_fx_mod), R1),
    raised(predicate_property(lk_fx_mod:chmod_(_, _), foreign), R2),
    '$syspreds':current_foreign_library('<spontaneous>', Ps), p(R1-R2-Ps, L).
k(k06, L) :- use_module(library(filesex)), '$syspreds':current_foreign_library(foreign(files), Ps), p(Ps, L).
% library(readutil)'s link_foreign/0 catches the error, asserts its Prolog definitions and makes them static again
% (compile_predicates/1): not dynamic, and clause/2 gives the asserted body
k(k07, L) :- use_module(library(readutil)),
    open(lk_fx_line, write, W), write(W, abc), nl(W), close(W),
    open(lk_fx_line, read, S), read_line_to_codes(S, Cs), close(S),
    raised(predicate_property(read_util:read_line_to_codes(_, _), dynamic), D),
    raised(clause(read_util:read_line_to_codes(_, _), _), C),
    p(Cs-D-C, L).
k(k08, L) :- catch(load_foreign_library(foreign(lk_nosuch)), E, true), p(E, L).
"""

const _FX_ROUTE_WANT = String[
    # swipl 10.1.20, the same goal: this term (pl-load.c's static route upstream would give existence_error)
    "k01 error(shared_object(open,'lk_nosuch: cannot open shared object file: No such file or directory'),context(system:open_shared_object/3,A))",
    # swipl 10.1.20: succeeds (it loads the shared object readutil); here the static extension
    "k02 true",
    # swipl 11.1.0 has no '$syspreds':loading/1 (library(shlib) loads its libraries)
    "k03 false",
    # swipl 11.1.0: '$activate_static_extension'/1 is not defined; instantiation_error is CVT_EXCEPTION's (pl-load.c)
    "k04 raised(instantiation_error)",
    # swipl 11.1.0: not defined (as above). By hand: setof/3's standard order is by arity, then name
    "k05 true-true-[lk_fx_mod:chmod_(A,B),lk_fx_mod:file_mode_(C,D),lk_fx_mod:link_file(E,F,G),lk_fx_mod:set_time_file(H,I,J)]",
    # swipl 11.1.0: library(shlib) lists the same four under foreign(files) in registration order (set_time_file/3,
    # link_file/3, file_mode_/2, chmod_/2); syspred.pl:584-585 sorts them with setof/3
    "k06 [files_ex:chmod_(A,B),files_ex:file_mode_(C,D),files_ex:link_file(E,F,G),files_ex:set_time_file(H,I,J)]",
    # swipl 10.1.20: the same codes; read_line_to_codes/2 is foreign, so not dynamic, and clause/2 raises
    "k07 [97,98,99]-false-raised(permission_error(access,private_procedure,read_util:read_line_to_codes/2))",
    # swipl 10.1.20, the same goal: this term (library(shlib) calls open_shared_object/3)
    "k08 error(shared_object(open,'lk_nosuch: cannot open shared object file: No such file or directory'),context(system:open_shared_object/3,A))"
]

@testset "FILESEX: use_foreign_library/1 by the static-extension route (its rows, swipl beside each)" begin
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
