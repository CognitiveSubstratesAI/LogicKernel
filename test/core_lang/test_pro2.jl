# ORIGINAL: the unit test of the ports of PRO2: pl-pro.c setAccessLevel, getAccessLevelMask, accessLevel, pl_metacut, trap_gdb, `$trap_gdb`/0,
# is_ht_capacity, llvm_dummy (src/pl-pro.jl).
# Expected values: swipl 10.1.20's own answers where the C is reachable from Prolog (recorded 2026-12-12 from the installed swipl:
# `current_prolog_flag(access_level, X)` is `user`, after `set_prolog_flag(access_level, system)` it is `system`; `set_prolog_flag(access_level, foo)`
# raises `domain_error(access_level, foo)`; `'$trap_gdb'` and `call(!)` succeed), else the C text at the pin 18168e62 (pl-pro.c:782-789
# `is_ht_capacity`: the capacities are 89 and `cap*2+1` from there; pl-pro.c:1016-1019 `llvm_dummy` and :706-709 `trap_gdb` return 0).
# `'$trap_gdb'/0` is registered; this row calls the Julia function directly.
# test/core_lang/test_pro2.jl. NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer: src/pl-pro.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_p2_ld(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

@testset "pl-pro.c: setAccessLevel returns the old level; accessLevel names it (swipl 10.1.20 `access_level` flag)" begin
    T = _P2
    ld = _p2_ld(T)
    user, system = lk_sym(T, :user), lk_sym(T, :system)
    # the kernel starts in the user view (swipl: `current_prolog_flag(access_level, user)`)
    @test sym_key(LK.accessLevel(ld)) == sym_key(user)
    @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_SYSTEM) == LK.ACCESS_LEVEL_USER      # the old level
    @test ld.prolog_flag_access_level == LK.ACCESS_LEVEL_SYSTEM
    @test sym_key(LK.accessLevel(ld)) == sym_key(system)                             # swipl: `system` after set_prolog_flag
    @test LK.SYSTEM_MODE(ld)
    @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_SYSTEM) == LK.ACCESS_LEVEL_SYSTEM    # setting the same level returns it
    @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_USER) == LK.ACCESS_LEVEL_SYSTEM
    @test sym_key(LK.accessLevel(ld)) == sym_key(user)
    @test !LK.SYSTEM_MODE(ld)
    # a level that is neither: `accessLevel` answers NULL_ATOM (pl-pro.c:1048), here `nothing`
    @test LK.setAccessLevel(ld, 2) == LK.ACCESS_LEVEL_USER
    @test LK.accessLevel(ld) === nothing
    @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_USER) == 2
    @test sym_key(LK.accessLevel(ld)) == sym_key(user)
end

@testset "pl-pro.c: getAccessLevelMask maps `user` and `system` to their levels and refuses any other atom (swipl: domain_error(access_level, foo))" begin
    T = _P2
    val = Ref(-7)
    @test LK.getAccessLevelMask(lk_sym(T, :user), val)
    @test val[] == LK.ACCESS_LEVEL_USER
    @test LK.getAccessLevelMask(lk_sym(T, :system), val)
    @test val[] == LK.ACCESS_LEVEL_SYSTEM
    val[] = -7
    @test !LK.getAccessLevelMask(lk_sym(T, :foo), val)
    @test val[] == -7                                           # `*val` is not written for a refused atom
    @test !LK.getAccessLevelMask(lk_sym(T, :User), val)         # atoms are case sensitive
    @test val[] == -7
end

@testset "pl-pro.c: pl_metacut, `\$trap_gdb`/0, trap_gdb and llvm_dummy (swipl: `call(!)` and `'\$trap_gdb'` succeed)" begin
    T = _P2
    ld = _p2_ld(T)
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_metacut(ld) == LK.FTRUE
    @test LK.trap_gdb() == 0                                    # `return 0` (pl-pro.c:708)
    @test LK.pl_trap_gdb0_va(ld, 0, 0, ctx) == LK.FTRUE
    @test LK.llvm_dummy() == 0                                  # `return 0` (pl-pro.c:1018)
end

@testset "pl-pro.c: is_ht_capacity is true for 89 and each cap*2+1 from there (the CHR hash table capacities, pl-pro.c:782-789)" begin
    # hand-written: the C loop `cap = 89; while cap < arity: cap = cap*2+1; return cap == arity` has no swipl-visible answer
    caps = Int[89]
    while length(caps) < 10
        push!(caps, caps[end] * 2 + 1)
    end
    @test caps[1:4] == [89, 179, 359, 719]
    for c in caps
        @test LK.is_ht_capacity(c)
        @test !LK.is_ht_capacity(c - 1)
        @test !LK.is_ht_capacity(c + 1)
    end
    @test !LK.is_ht_capacity(0)                                 # below 89: the loop does not run, 89 != arity
    @test !LK.is_ht_capacity(1)
    @test !LK.is_ht_capacity(88)
    @test !LK.is_ht_capacity(-89)
end
