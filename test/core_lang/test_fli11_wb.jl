# ORIGINAL: white-box rows of the pl-fli.c functions FLI11 ports (PL_context, PL_module_name, PL_new_module, PL_pred,
# PL_predicate) on an unbooted database — no swipl-devel counterpart for a C call of the foreign interface. Expected values are
# the C text's (pl-fli.c at 18168e629eab, line numbers in the testset names); no swipl 11.1.0 oracle exists locally.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _F11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f11a(x::String) = lk_sym(_F11, Symbol(x))
"The functor word of `name`/`n`, entered in the table: what PL_pred takes."
function _f11f(ld, name::String, n::Int)
    return LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f11a(name)), n)
end

"A fresh engine without a boot and its database, a foreign frame open."
function _f11_engine()
    gd = LK.setupProlog(_F11)
    ld = LK.PL_local_data{_F11}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "PL_context, PL_module_name, PL_new_module (pl-fli.c:4693, :4699, :4705)" begin
    gd, ld = _f11_engine()
    # no environment frame: the module `user`
    @test ld.environment_frame == 0
    @test LK.PL_context(ld) === LK.MODULE_user(gd)
    # a module is made by its atom, and found again by it
    a = _f11a("m11a")
    m = LK.PL_new_module(ld, a)
    @test m === LK.lookupModule(gd, a)                                      # lookupModule(name)
    @test LK.PL_new_module(ld, _f11a("m11a")) === m
    @test LK.PL_new_module(ld, _f11a("m11b")) !== m
    @test m !== LK.MODULE_user(gd)
    # the name of a module is the atom it was made by
    @test String(lk_name(LK.PL_module_name(m))) == "m11a"
    @test LK.sym_key(LK.PL_module_name(m)) == LK.sym_key(a)
    @test String(lk_name(LK.PL_module_name(LK.MODULE_user(gd)))) == "user"
end

@testset "PL_pred (pl-fli.c:4734)" begin
    gd, ld = _f11_engine()
    m = LK.PL_new_module(ld, _f11a("m11c"))
    f = _f11f(ld, "p11", 2)
    p = LK.PL_pred(ld, f, m)
    @test p === LK.lookupProcedure(_f11a("p11"), 2, m)                     # lookupProcedure(functor, module)
    @test LK.PL_pred(ld, f, m) === p                                        # the same predicate again
    info = LK.PL_predicate_info(gd, p)
    @test String(lk_name(info[1])) == "p11" && info[2] == 2 && info[3] === m
    # another arity, another predicate; another module, another predicate
    @test LK.PL_pred(ld, _f11f(ld, "p11", 3), m) !== p
    @test LK.PL_pred(ld, f, LK.MODULE_user(gd)) !== p
    # no module: the context module (user here)
    q = LK.PL_pred(ld, f, nothing)
    @test LK.PL_predicate_info(gd, q)[3] === LK.PL_context(ld)
    @test q === LK.PL_pred(ld, f, LK.PL_context(ld))
    @test q !== p
    # arity 0, and the highest arity allowed
    @test LK.PL_predicate_info(gd, LK.PL_pred(ld, _f11f(ld, "p11z", 0), m))[2] == 0
    ph = LK.PL_pred(ld, _f11f(ld, "p11h", LK.MAXARITY), m)
    @test LK.PL_predicate_info(gd, ph)[2] == LK.MAXARITY
    # an arity out of range is an API error
    @test startswith(
        system_text(() -> LK.PL_pred(ld, _f11f(ld, "p11", LK.MAXARITY + 1), m), ld),
        "API error: "
    )
end

@testset "PL_predicate (pl-fli.c:4748)" begin
    gd, ld = _f11_engine()
    p = LK.PL_predicate(ld, "p11", 3, "m11d")
    m = LK.PL_new_module(ld, _f11a("m11d"))
    @test p === LK.PL_pred(ld, _f11f(ld, "p11", 3), m)
    info = LK.PL_predicate_info(gd, p)
    @test String(lk_name(info[1])) == "p11" && info[2] == 3 && info[3] === m
    @test LK.PL_predicate(ld, "p11", 3, "m11d") === p                       # found again
    @test LK.PL_predicate(ld, "p11", 3, "m11e") !== p
    @test LK.PL_predicate(ld, "p11", 2, "m11d") !== p
    # the functor is entered in the functor table
    n = _f11a("p11new")
    @test LK.isCurrentFunctor(ld.functors, LK._atom_word!(ld, n), 4) == 0
    LK.PL_predicate(ld, "p11new", 4, "m11d")
    @test LK.isCurrentFunctor(ld.functors, LK._atom_word!(ld, n), 4) != 0
    # no module name: the context module
    q = LK.PL_predicate(ld, "p11", 3, nothing)
    @test LK.PL_predicate_info(gd, q)[3] === LK.PL_context(ld)
    @test q !== p
    # a character above ASCII
    @test String(
        lk_name(LK.PL_predicate_info(gd, LK.PL_predicate(ld, "pé", 1, "m11d"))[1])
    ) == "pé"
    # an arity out of range, a name that is no UTF-8
    @test startswith(
        system_text(() -> LK.PL_predicate(ld, "p11", -1, "m11d"), ld), "API error: "
    )
    @test startswith(
        system_text(() -> LK.PL_predicate(ld, "p11", LK.MAXARITY + 1, "m11d"), ld),
        "API error: "
    )
    @test startswith(
        system_text(() -> LK.PL_predicate(ld, String(UInt8[0xff]), 1, "m11d"), ld),
        "API error: "
    )
    @test startswith(
        system_text(() -> LK.PL_predicate(ld, "p11", 1, String(UInt8[0xff])), ld),
        "API error: "
    )
    @test LK.PL_predicate(ld, "p11", LK.MAXARITY, "m11d") isa LK.Procedure
end
