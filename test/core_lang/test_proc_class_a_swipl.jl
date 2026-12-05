# ORIGINAL: SURGE-S11's gate — the class-A functions of pl-proc.c (src/pl-proc.jl: `pl_require` (`'$require'/1`), `activePredicate`,
# and `setDynamicDefinition_unlocked` as `_setDynamicDefinition!`), no upstream unit.
# test/core_lang/test_proc_class_a_swipl.jl — on every term type (the values are built with the shared rules helpers,
# whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. `'$require'/1`: swipl 10.1.20's answers, probed 2026-12-05 with the driver of rules_common.jl (`r/1`), kept as
# text below (`_PR_SWIPL`) so the rows are checked where swipl is not installed (CI's Pkg.test); the differential compares the kernel
# with swipl itself when it is. What the rows pin: the predicate is created undefined (`defined` attribute 0, `current_predicate/1`
# fails), a module qualifier that names no module does NOT create the module (GP_RESOLVE: `current_module(foo)` fails), an unbound
# argument is `instantiation_error`, `1` is `type_error(callable, 1)`, a built-in or library name resolves and succeeds.
# Hand-written, because no Prolog goal reaches the function (a Julia-level helper): `activePredicate` (a vector of definitions or
# `nothing`; pl-proc.c:1325-1335: true when `def` is one of them) and the flags `setDynamicDefinition!` sets and clears
# (pl-proc.c:3762-3777: `P_DYNAMIC|P_TRANSACT` together, no change when already so). The registration row follows pl-ext.c:133
# (`FRG("$require", 1, pl_require, META)`, after `$c_current_predicate`/2 at :132).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# the goals, in the order of the probe; every variable is used once (a singleton: `_` in the answer text)
const _PR_GOALS = _R[
    _rf("\$require", _rf("s11a", _rv(1))),                                  # 1: creates user:s11a/1, undefined
    _rf("current_predicate", _rf("/", _rs("s11a"), _rg(Int64(1)))),         # 2: fails: not defined
    _rf("\$require", _rf("s11b", _rv(1), _rv(2))),                          # 3
    _rf("\$get_predicate_attribute", _rf("s11b", _rv(1), _rv(2)), _rs("defined"), _rv(3)),   # 4: 0
    _rf("current_predicate", _rf("/", _rs("s11b"), _rg(Int64(2)))),         # 5: fails
    _rf("\$require", _rf(":", _rs("foo"), _rf("s11c", _rg(Int64(1))))),     # 6: foo names no module: resolved in user
    _rf("current_module", _rs("foo")),                                      # 7: fails: no module was made
    _rf("current_predicate", _rf("/", _rs("s11c"), _rg(Int64(1)))),         # 8: fails
    _rf("\$require", _rv(1)),                                               # 9: instantiation_error
    _rf("\$require", _rg(Int64(1))),                                        # 10: type_error(callable, 1)
    _rf("\$require", _rf("append", _rv(1), _rv(2), _rv(3))),                # 11: a library name resolves
    _rf("\$require", _rs("s11e")),                                          # 12: an atom head
    _rf("\$require", _rf("/", _rs("s11a"), _rg(Int64(1)))),                 # 13: the head `/(s11a, 1)`, as given
    _rf("\$require", _rf("atom_length", _rv(1), _rv(2))),                   # 14: a built-in resolves
    _rf("\$get_predicate_attribute", _rf("s11a", _rv(1)), _rs("defined"), _rv(2))   # 15: 0
]

# swipl 10.1.20's lines for `_PR_GOALS` (rules_common.jl's `r/1`: `G det|nondet` per answer, then `end`)
const _PR_SWIPL = [
    "'\$require'(s11a(_)) det", "end",
    "end",
    "'\$require'(s11b(_,_)) det", "end",
    "'\$get_predicate_attribute'(s11b(_,_),defined,0) det", "end",
    "end",
    "'\$require'(:(foo,s11c(1))) det", "end",
    "end",
    "end",
    "exception(instantiation_error) det", "end",
    "exception(type_error(callable,1)) det", "end",
    "'\$require'(append(_,_,_)) det", "end",
    "'\$require'(s11e) det", "end",
    "'\$require'(/(s11a,1)) det", "end",
    "'\$require'(atom_length(_,_)) det", "end",
    "'\$get_predicate_attribute'(s11a(_),defined,0) det", "end"
]

@testset "pl_require: '\$require'/1 against swipl 10.1.20" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ours = _rlines(db, _PR_GOALS)
    @test length(ours) == length(_PR_SWIPL)
    @test ours == _PR_SWIPL
    ours == _PR_SWIPL || println(stderr, "    kernel ", ours, "\n    swipl  ", _PR_SWIPL)
    if _R_SWIPL
        theirs = _rswipl(Tuple{_R, Union{Nothing, _R}}[], _PR_GOALS)
        @test theirs == _PR_SWIPL   # the pinned text IS swipl's
        @test ours == theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end

    # what `$require` left: the procedures exist in `user` and none is defined (GP_RESOLVE creates an undefined one)
    for (nm, ar) in (("s11a", 1), ("s11b", 2), ("s11c", 1), ("s11e", 0))
        p = LK.isCurrentProcedure(LK.sym_key(_rs(nm)), ar, db.user)
        @test p !== nothing
        p === nothing || @test !LK.isDefinedProcedure(db.gd, p)
    end
end

@testset "pl_require: registered as pl-ext.c:133, META, after \$c_current_predicate/2" begin
    names = String[e.predicate_name for e in LK.foreigns]
    i1 = findfirst(==("\$c_current_predicate"), names)
    i2 = findfirst(==("\$require"), names)
    @test i1 !== nothing && i2 !== nothing && i2 == i1 + 1
    e = LK.foreigns[i2]
    @test e.arity == 1
    @test e.function_ === LK.pl_require
    @test (e.flags & LK.PL_FA_TRANSPARENT) != 0
end

@testset "activePredicate: is the definition one of those in use" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    d1 = _rproc(db, _rf("s11p", _rv(1))).definition
    d2 = _rproc(db, _rf("s11q", _rv(1))).definition
    d3 = _rproc(db, _rf("s11r", _rv(1), _rv(2))).definition
    @test !LK.activePredicate(nothing, d1)                  # `defs == NULL`: no predicate in use
    @test !LK.activePredicate(typeof(d1)[], d1)             # an empty list
    @test LK.activePredicate([d1], d1)
    @test !LK.activePredicate([d1], d2)
    @test LK.activePredicate([d1, d2], d2)
    @test LK.activePredicate([d1, d2, d3], d3)
    @test !LK.activePredicate([d1, d3], d2)
    # by identity (the pointer), not by name and arity: a second definition of the same name is another one
    @test d1 !== d2 && !LK.activePredicate([d2], d1)
end

@testset "setDynamicDefinition_unlocked: P_DYNAMIC and P_TRANSACT are set and cleared together" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    both = LK.P_DYNAMIC | LK.P_TRANSACT
    def = _rproc(db, _rf("s11d", _rv(1))).definition
    @test (def.flags & both) == 0
    @test LK.setDynamicDefinition!(def, true)               # static --> dynamic
    @test (def.flags & both) == both
    @test LK.setDynamicDefinition!(def, true)               # already dynamic: true, unchanged
    @test (def.flags & both) == both
    @test LK.setDynamicDefinition!(def, false)              # dynamic --> static
    @test (def.flags & both) == 0
    @test LK.setDynamicDefinition!(def, false)              # already static: true, unchanged
    @test (def.flags & both) == 0
    # the method with the database (the one the callers that have it use) does the same
    @test LK.setDynamicDefinition!(db.gd, def, true)
    @test (def.flags & both) == both
    @test LK.setDynamicDefinition!(db.gd, def, false)
    @test (def.flags & both) == 0
end
