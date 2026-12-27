# ORIGINAL: SURGE-S18's gate — the class-A functions of pl-error.c and pl-util.c (src/pl-error.jl: PL_instantiation_error,
# PL_uninstantiation_error, PL_no_memory, fits_size, put_name_arity and the code ERR_NOT_IMPLEMENTED_PROC; src/pl-util.jl:
# isUserSystemPredicate, notImplemented); upstream has no such test.
# test/core_lang/test_error_util_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. Where swipl 10.1.20 can be asked, the value is its answer, probed with the `swipl` of the pin
# (2026-12-06): `X is foo(1,2)` raises `type_error(evaluable, foo/2)` and `X is foo+1` `type_error(evaluable, foo/0)`;
# the rows of the code ERR_NOT_EVALUABLE go through `put_name_arity` and must keep that term.
# Hand-written, because no Prolog goal reaches the function: the formal terms of PL_instantiation_error,
# PL_uninstantiation_error, PL_no_memory and notImplemented are the ones pl-error.c's PL_error builds for their codes
# (`instantiation_error`, `uninstantiation_error(Culprit)`, `resource_error(memory)`,
# `not_implemented(procedure, Name/Arity)`); fits_size is the 64-bit arm (`true`); isUserSystemPredicate follows the
# three tests of pl-util.c:295-304 (locked, the cleaning stage is not CLN_DATA, the `user` module has the procedure).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-error.jl, src/pl-util.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(db, t)` — the value `i` is term reference `t + i - 1`."
function _s18_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, max(length(vs), 1))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db, t
end

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _s18_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

"Whether `f` is `name(args...)`: the functor name and the children after the head, by name or value."
function _s18_is_term(f, name::Symbol, args...)
    f === nothing && return false
    lk_name(child(f, 1)) == name || return false
    for (i, a) in enumerate(args)
        c = child(f, i + 1)
        if a isa Symbol
            lk_name(c) == a || return false
        else
            lk_value(c) == a || return false
        end
    end
    return true
end

"Whether `c` is the term `name/arity`."
_s18_is_pi(c, name::Symbol, arity::Integer) =
    c !== nothing && lk_name(child(c, 1)) == :/ && lk_name(child(c, 2)) == name &&
    lk_value(child(c, 3)) == Int64(arity)

@testset "PL_instantiation_error, PL_uninstantiation_error, PL_no_memory" begin
    db, t = _s18_engine(_R[_rs("a")])
    ld = db.ld

    @test !LK.PL_instantiation_error(ld, t)
    f = _s18_formal(ld)
    @test f !== nothing && lk_name(f) == :instantiation_error
    @test ld.exception_term == 0

    # the culprit is the term reference's value: uninstantiation_error(a)
    @test !LK.PL_uninstantiation_error(ld, t)
    @test _s18_is_term(_s18_formal(ld), :uninstantiation_error, :a)

    @test !LK.PL_no_memory(ld)
    @test _s18_is_term(_s18_formal(ld), :resource_error, :memory)

    # an exception already pending is not overruled (pl-error.c: "do not overrule older exception"); the result is still false
    @test !LK.PL_instantiation_error(ld, t)
    @test !LK.PL_no_memory(ld)
    f = _s18_formal(ld)
    @test f !== nothing && lk_name(f) == :instantiation_error
    @test ld.exception_term == 0
end

@testset "fits_size: the 64-bit arm" begin
    for v in (Int64(0), Int64(1), typemax(Int64), Int64(-1), typemin(Int64))
        @test LK.fits_size(v) === true
    end
end

@testset "put_name_arity and the code ERR_NOT_EVALUABLE that calls it" begin
    db, _ = _s18_engine(_R[])
    ld = db.ld
    r = LK.PL_new_term_ref(ld)
    @test LK.put_name_arity(ld, r, (LK.mk_sym(_R, :foo), 3))
    @test _s18_is_pi(lk_answer(ld, r), :foo, 3)
    @test LK.put_name_arity(ld, r, (LK.mk_sym(_R, :bar), 0))
    @test _s18_is_pi(lk_answer(ld, r), :bar, 0)

    # swipl: X is foo(1,2) -> type_error(evaluable, foo/2); X is foo+1 -> type_error(evaluable, foo/0)
    for (name, arity) in ((:foo, 2), (:foo, 0))
        @test !LK.PL_error(ld, LK.ERR_NOT_EVALUABLE, (LK.mk_sym(_R, name), arity))
        f = _s18_formal(ld)
        @test _s18_is_term(f, :type_error, :evaluable)
        @test _s18_is_pi(child(f, 3), name, arity)
    end
end

@testset "ERR_NOT_IMPLEMENTED_PROC and notImplemented" begin
    db, _ = _s18_engine(_R[])
    ld = db.ld

    @test !LK.notImplemented(ld, "foo", 2)
    f = _s18_formal(ld)
    @test _s18_is_term(f, :not_implemented, :procedure)
    @test _s18_is_pi(child(f, 3), :foo, 2)
    @test ld.exception_term == 0

    # the code through PL_error itself, a name of one character and arity 0
    @test !LK.PL_error(ld, LK.ERR_NOT_IMPLEMENTED_PROC, ("x", 0))
    f = _s18_formal(ld)
    @test _s18_is_term(f, :not_implemented, :procedure)
    @test _s18_is_pi(child(f, 3), :x, 0)

    # pending: not overruled
    @test !LK.PL_instantiation_error(ld, 0)
    @test !LK.notImplemented(ld, "foo", 2)
    f = _s18_formal(ld)
    @test f !== nothing && lk_name(f) == :instantiation_error
end

@testset "isUserSystemPredicate (pl-util.c:295-304)" begin
    db = _RDB()
    gd = db.gd
    user = LK.MODULE_user(gd)
    system = LK.MODULE_system(gd)

    # not locked: false, whatever `user` has
    pu = LK.lookupProcedure(LK.mk_sym(_R, :s18_user_pred), 1, user)
    @test !LK.isUserSystemPredicate(gd, pu.definition)

    # locked, and `user` has the procedure: true (here the definition IS user's)
    pu.definition.flags |= LK.P_LOCKED
    @test LK.isUserSystemPredicate(gd, pu.definition)

    # the stage of the clean-up is CLN_DATA: false; any earlier stage: true
    gd.halt_cleaning = LK.CLN_DATA
    @test !LK.isUserSystemPredicate(gd, pu.definition)
    gd.halt_cleaning = LK.CLN_IO
    @test LK.isUserSystemPredicate(gd, pu.definition)
    gd.halt_cleaning = LK.CLN_NORMAL
    @test LK.isUserSystemPredicate(gd, pu.definition)

    # a locked predicate of `system` that `user` has no procedure of: false; once `user` has one of that name and arity: true
    ps = LK.lookupProcedure(LK.mk_sym(_R, :s18_system_only), 2, system)
    ps.definition.flags |= LK.P_LOCKED
    @test !LK.isUserSystemPredicate(gd, ps.definition)
    LK.lookupProcedure(LK.mk_sym(_R, :s18_system_only), 3, user)       # another arity: still false
    @test !LK.isUserSystemPredicate(gd, ps.definition)
    LK.lookupProcedure(LK.mk_sym(_R, :s18_system_only), 2, user)
    @test LK.isUserSystemPredicate(gd, ps.definition)
end
