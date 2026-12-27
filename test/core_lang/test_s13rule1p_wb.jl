# ORIGINAL: S13RULE1P — notes of a difference from the C, each looked at beside the C (af9e2e7e); on every term type.
#   * pl-gmp.c gmp_check_size :147: `max_integer_size` is asked of every block GMP allocates; Julia's BigInt has no allocator hook. DIVERGES:
#     `2**8000` (1008 bytes) under 1024 is answered here; swipl 11.1.0 raises resource_error(tripwire(max_integer_size,1024)), because GMP
#     asks for a few limbs more than the result has. One byte below the result both raise.
#   * pl-gc.c setStartOfVMI :3838, :3862, :3868 and walk_and_mark :2291, :2296: the asserts on the depth of the compound being built. No program
#     reaches them (the compiler closes every compound), so the code is laid by hand.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-gc.jl, src/pl-gmp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database and its local data, the thread's."
function _p1_dbs()
    db = _RDB()
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

"Whether the goal `text` succeeds in the database `db`."
function _p1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

@testset "max_integer_size: the result of a power, not the block GMP asks for" begin
    db, _, _ = _p1_dbs()
    lim(n) = "set_prolog_flag(max_integer_size, $n), catch((X is 2**8000, R = made(X)), error(E, _), R = E), set_prolog_flag(max_integer_size, infinite), "
    @test _p1_call(db, lim(1024) * "R = made(Y), Y =:= 1<<8000")               # swipl 11.1.0: the tripwire
    @test _p1_call(db, lim(1007) * "R == resource_error(tripwire(max_integer_size, 1007))")    # as swipl
end

"The code of `ops`, each an instruction with zero operands."
function _p1_codes(ops...)::Vector{LK.code}
    codes = LK.code[]
    for op in ops
        push!(codes, op)
        append!(codes, zeros(LK.code, LK.codeTable(op).arguments))
    end
    return codes
end

@testset "the walks of the collector assert the depth" begin
    _, gd, ld = _p1_dbs()
    base = 100
    function start(ops...)
        vm = LK.vm_state()
        codes = _p1_codes(ops...)
        vm.pc = length(codes) + 1                       # inside the last instruction
        vm.argp = base
        LK.gc_walk_start_of_vmi!(gd, vm, codes, base)
        return vm
    end
    @test start(LK.B_FUNCTOR, LK.B_POP, LK.B_UNIFY_EXIT, LK.I_EXIT).adepth == 0
    @test start(LK.H_RFUNCTOR, LK.I_ENTER, LK.I_EXIT).in_body                  # NO_ADEPTH is allowed at I_ENTER
    @test_throws AssertionError start(LK.B_FUNCTOR, LK.B_UNIFY_EXIT, LK.I_EXIT)
    @test_throws AssertionError start(LK.H_RFUNCTOR, LK.B_UNIFY_EXIT, LK.I_EXIT)   # and not here
    @test_throws AssertionError start(LK.B_FUNCTOR, LK.I_ENTER, LK.I_EXIT)
    @test_throws AssertionError start(LK.B_FUNCTOR, LK.B_UNIFY_VAR, LK.I_EXIT)

    function walk(depth, op)
        ws = LK.gc_walk_state(0, base, 0, 0)
        ws.adepth = depth
        codes = _p1_codes(op, LK.I_EXIT)
        at = LK.walk_and_mark_gc(ld, ld.gc.mark_counts, ws, codes, 1, LK.I_EXIT)
        return (at == length(codes), ws.adepth)
    end
    @test walk(0, LK.I_ENTER) == (true, 0)
    @test walk(LK.GC_NO_ADEPTH, LK.I_ENTER) == (true, 0)
    @test walk(LK.GC_NO_ADEPTH, LK.B_UNIFY_EXIT) == (true, LK.GC_NO_ADEPTH)
    @test_throws AssertionError walk(1, LK.I_ENTER)
    @test_throws AssertionError walk(1, LK.B_UNIFY_EXIT)
end
