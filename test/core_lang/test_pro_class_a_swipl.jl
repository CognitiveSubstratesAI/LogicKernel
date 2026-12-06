# ORIGINAL: SURGE-S16's gate — the class-A functions of pl-pro.c (src/pl-pro.jl: setAccessLevel, getAccessLevelMask, accessLevel, trap_gdb with
# `$trap_gdb/0`, is_ht_capacity, llvm_dummy); upstream has no such test.
# test/core_lang/test_pro_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's interface and the shared
# rules helpers, whose engine `_RDB` is generic over the term type).
#
# EXPECTED VALUES. Where swipl 10.1.20 can be asked, the value is its answer (probed with the `swipl` of the pin, 2026-12-06):
#   * `'$trap_gdb'` succeeds once, without an exception;
#   * the access level, through the flag: `current_prolog_flag(access_level, X)` is `user`, after `set_prolog_flag(access_level, system)`
#     it is `system`, `set_prolog_flag(access_level, foo)` raises `domain_error(access_level, foo)` (that is the caller of getAccessLevelMask,
#     setAccessLevelFromAtom, tested with the flag's code); `accessLevel` is `PL_unify_atom(val, accessLevel())` of that flag.
# Hand-written, because no Prolog goal reaches the function (a C-interface helper or a debug-only function): setAccessLevel's returned old level,
# getAccessLevelMask on atoms other than `user` and `system`, accessLevel for a level that is neither, trap_gdb and llvm_dummy (return 0:
# pl-pro.c:707-710, :1017-1020), is_ht_capacity (pl-pro.c:782-791: the capacities 89, 179, 359, ... of chr_hashtable_store.pl, `cap*2+1`).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-pro.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"The text of the atom `a` (nothing: `nothing`)."
_sp_text(a) = a === nothing ? nothing : _ratom_text(a)

@testset "setAccessLevel returns the old level and sets the new one (pl-pro.c:683-691)" begin
    db = _RDB()
    ld = db.ld
    saved = ld.prolog_flag_access_level
    try
        @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_USER) == saved
        @test ld.prolog_flag_access_level == LK.ACCESS_LEVEL_USER
        @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_SYSTEM) == LK.ACCESS_LEVEL_USER
        @test ld.prolog_flag_access_level == LK.ACCESS_LEVEL_SYSTEM
        @test LK.SYSTEM_MODE(ld)
        @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_SYSTEM) == LK.ACCESS_LEVEL_SYSTEM
        @test LK.setAccessLevel(ld, LK.ACCESS_LEVEL_USER) == LK.ACCESS_LEVEL_SYSTEM
        @test !LK.SYSTEM_MODE(ld)
    finally
        LK.setAccessLevel(ld, saved)
    end
end

@testset "getAccessLevelMask: user and system, nothing else (pl-pro.c:1026-1037)" begin
    ld = _RDB().ld
    val = Ref(-1)
    @test LK.getAccessLevelMask(ld, _rs(:user), val)
    @test val[] == LK.ACCESS_LEVEL_USER
    @test LK.getAccessLevelMask(ld, _rs(:system), val)
    @test val[] == LK.ACCESS_LEVEL_SYSTEM
    val[] = 42
    for other in (:foo, :User, :SYSTEM, Symbol(""), :usr)
        @test !LK.getAccessLevelMask(ld, _rs(other), val)
        @test val[] == 42                                       # upstream leaves *val alone when it returns false
    end
end

@testset "accessLevel: the atom of the level (pl-pro.c:1039-1049); swipl's flag answers user, then system" begin
    db = _RDB()
    ld = db.ld
    saved = ld.prolog_flag_access_level
    try
        LK.setAccessLevel(ld, LK.ACCESS_LEVEL_USER)
        @test _sp_text(LK.accessLevel(ld)) == "user"            # swipl: current_prolog_flag(access_level, user)
        LK.setAccessLevel(ld, LK.ACCESS_LEVEL_SYSTEM)
        @test _sp_text(LK.accessLevel(ld)) == "system"          # swipl: after set_prolog_flag(access_level, system)
        LK.setAccessLevel(ld, 7)                                # neither level: NULL_ATOM
        @test LK.accessLevel(ld) === nothing
        # the two functions agree: the atom of a level maps back to that level
        for lvl in (LK.ACCESS_LEVEL_USER, LK.ACCESS_LEVEL_SYSTEM)
            LK.setAccessLevel(ld, lvl)
            val = Ref(-1)
            @test LK.getAccessLevelMask(ld, LK.accessLevel(ld), val)
            @test val[] == lvl
        end
    finally
        LK.setAccessLevel(ld, saved)
    end
end

@testset "trap_gdb and llvm_dummy return 0 (pl-pro.c:707-710, :1017-1020)" begin
    @test LK.trap_gdb() == 0
    @test LK.llvm_dummy() == 0
end

@testset "is_ht_capacity: 89 and cap*2+1 from it (pl-pro.c:782-791)" begin
    caps = Int[89]
    while length(caps) < 8
        push!(caps, caps[end] * 2 + 1)
    end
    @test caps[1:4] == [89, 179, 359, 719]
    for c in caps
        @test LK.is_ht_capacity(c)
        @test !LK.is_ht_capacity(c - 1)
        @test !LK.is_ht_capacity(c + 1)
    end
    for n in (-1, 0, 1, 88, 90, 100, 178, 180, 256, 257, 1000)
        @test !LK.is_ht_capacity(n)
    end
end

@testset "'\$trap_gdb'/0 is a registered predicate and succeeds once (swipl: '\$trap_gdb' is true)" begin
    db = _RDB()
    ans = _rcall(db, _rs("\$trap_gdb"))
    @test length(ans) == 1
    @test !startswith(ans[1][1], "exception(")
    @test ans[1][2]                                             # deterministic
    @test any(e -> e.predicate_name == "\$trap_gdb" && e.arity == 0, LK.PL_predicates_from_pro)
end
