# ORIGINAL: white-box rows of the class-A functions of pl-util.c SMALL5 ported (`notImplemented`; `procedureName` and `setInteger` are S09's) on a fresh database; swipl cannot be asked for them (C helpers: a built-in's text of a predicate, the error a foreign stub raises, the getter-and-setter of an `int` flag), so the expected values are HAND-WRITTEN from pl-util.c and pl-error.c at the pin 18168e62 (a comment per row names the C line's logic).
# test/core_lang/test_util_small5.jl — src/pl-util.jl (notImplemented), src/pl-error.jl (PL_not_implemented_proc).
#   * notImplemented(name, arity) raises error(not_implemented(procedure, Name/Arity), _) and returns false (pl-error.c:405-416); an exception already
#     pending is not overruled ("do not overrule older exception");
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the error term and the term references ride the term layer: src/pl-util.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"The formal part of the pending exception as a term (`nothing`: none pending), the exception cleared."
function _u5_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    return f
end

"A database and an engine with an open foreign frame: `(db, gd, ld)`."
function _u5_engine()
    db = _RDB()
    LK.PL_open_foreign_frame(db.ld)
    return db, db.gd, db.ld
end

@testset "notImplemented (pl-util.c:308, pl-error.c:405-416)" begin
    _, _, ld = _u5_engine()
    @test LK.PL_exception(ld, 0) == 0
    @test LK.notImplemented(ld, "foo", 3) === false
    f = _u5_formal(ld)
    @test f !== nothing
    # error(not_implemented(procedure, foo/3), _): hand-written from the C, a foreign stub is not reachable from a goal
    @test lk_eq(f, _rf("not_implemented", _rs(:procedure), _rf("/", _rs(:foo), _rg(3))))
    @test LK.PL_exception(ld, 0) == 0                          # cleared
    # a second name and arity, an arity of 0
    @test LK.notImplemented(ld, "pl_x", 0) === false
    f = _u5_formal(ld)
    @test lk_eq(f, _rf("not_implemented", _rs(:procedure), _rf("/", _rs(:pl_x), _rg(0))))
    # "do not overrule older exception": the first error stays
    @test LK.notImplemented(ld, "first", 1) === false
    @test LK.notImplemented(ld, "second", 2) === false
    f = _u5_formal(ld)
    @test lk_eq(f, _rf("not_implemented", _rs(:procedure), _rf("/", _rs(:first), _rg(1))))
    @test LK.PL_exception(ld, 0) == 0
end
