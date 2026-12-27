# ORIGINAL: LK-ONLY — a module's super modules under a reader without a lock (S13SUPERS): `module_t.supers` of src/pl-incl.jl is never
# changed in place (src/pl-modul.jl stores a new vector). The ORDER rows are swipl 10.1.20's answers to
#   add_import_module(m, a, end), add_import_module(m, b, start), add_import_module(m, c, end), delete_import_module(m, a),
#   add_import_module(m, b, end), set_module(m:base(a)), set_module(m:base(c)), add_import_module(c, m, end)
# each followed by findall(X, import_module(m, X), L). The vector's identity and the lock are white box: swipl cannot be asked.
# allow-new-artifact: S13SUPERS, the white-box test of the lock-free readers of a module's super modules
# test/core_lang/test_s13supers_wb.jl
#   * THREADS: the reader testset needs `julia -t 2` or more to read WHILE the writer changes; with one thread it passes without
#     testing that.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13SUPERS); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SU = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_su_supers(m) = @atomic :acquire m.supers
_su_names(gd, m) = [String(LK.sym_text(gd.modules[i].atom)) for i in _su_supers(m)]

function _su_db()
    gd = LK.setupProlog(_SU)
    gd.thread_enabled = true                                # PL_LOCK takes L_MODULE only then
    ld = LK.PL_local_data{_SU}(gd)
    mk(n) = LK.lookupModule(gd, LK.mk_sym(_SU, Symbol(n)))

    return (gd, ld, mk(:su_m), mk(:su_a), mk(:su_b), mk(:su_c))
end

_su_lock_count(gd) = gd.mutexes[LK.L_MODULE + 1].lock_count

@testset "s13supers the order of the supers, as swipl's import_module/2 lists them" begin
    gd, ld, m, a, b, c = _su_db()
    @test _su_names(gd, m) == ["user"]
    @test LK.addSuperModule(gd, ld, m, a, 'Z')
    @test LK.addSuperModule(gd, ld, m, b, 'A')
    @test LK.addSuperModule(gd, ld, m, c, 'Z')
    @test _su_names(gd, m) == ["su_b", "user", "su_a", "su_c"]
    @test m.level == 3
    @test LK.delSuperModule(gd.modules, m, a)
    @test _su_names(gd, m) == ["su_b", "user", "su_c"]
    @test LK.addSuperModule(gd, ld, m, b, 'Z')                 # already one: kept where it is
    @test _su_names(gd, m) == ["su_b", "user", "su_c"]
    @test LK.setSuperModule(gd.modules, ld, m, a)              # several: cleared, then added
    @test _su_names(gd, m) == ["su_a"]
    @test LK.setSuperModule(gd.modules, ld, m, c)              # one: replaced
    @test _su_names(gd, m) == ["su_c"]
    @test m.level == c.level + 1
    @test !LK.delSuperModule(gd.modules, m, a)
    @test !LK.addSuperModule(gd, ld, c, m, 'Z')                # a cycle
    @test ld.exception_term != 0
    @test _su_names(gd, c) == ["user"]
    @test _su_lock_count(gd) == 0                              # released on the error path too
    LK.clearSupersModule(gd, m)
    @test isempty(_su_supers(m)) && m.level == 0
    @test _su_lock_count(gd) == 0
end

@testset "s13supers a vector a reader took is not changed by any writer" begin
    gd, ld, m, a, b, c = _su_db()
    function unchanged(write)
        held = _su_supers(m)
        was = copy(held)
        write()

        return held == was && _su_supers(m) !== held
    end
    @test unchanged(() -> LK.addSuperModule(gd, ld, m, a, 'Z'))
    @test unchanged(() -> LK.addSuperModule(gd, ld, m, b, 'A'))
    @test unchanged(() -> LK.delSuperModule(gd.modules, m, a))
    @test unchanged(() -> LK.setSuperModule(gd.modules, ld, m, c))     # several supers
    @test unchanged(() -> LK.setSuperModule(gd.modules, ld, m, a))     # one super
    @test unchanged(() -> LK.clearSupersModule(gd, m))
end

# Run `write` in another task while this one holds L_MODULE: whether it was still waiting, and the supers did not change.
function _su_waits(gd, m, write)
    mutex = gd.mutexes[LK.L_MODULE + 1]
    was = copy(_su_supers(m))
    started = Threads.Atomic{Bool}(false)
    LK.countingMutexLock(mutex)
    local t, waited
    try
        t = Threads.@spawn begin
            started[] = true
            write()
        end
        while !started[]
            yield()
        end
        sleep(0.2)
        waited = !istaskdone(t) && _su_supers(m) == was
    finally
        LK.countingMutexUnlock(mutex)
    end
    wait(t)

    return waited
end

@testset "s13supers addSuperModule and clearSupersModule wait for L_MODULE" begin
    gd, ld, m, a, b, c = _su_db()
    add() = LK.addSuperModule(gd, ld, m, a, 'Z')
    clear() = LK.clearSupersModule(gd, m)
    add()                                                    # compiled before the timed calls
    clear()
    @test _su_waits(gd, m, add)
    @test _su_names(gd, m) == ["su_a"]
    @test _su_waits(gd, m, clear)
    @test isempty(_su_supers(m))
    @test _su_lock_count(gd) == 0
end

@testset "s13supers readers walk while a writer changes the supers" begin
    gd, ld, m, a, b, c = _su_db()
    user, sys = gd.modules_user, gd.modules_system
    U, A, B, C = user.index, a.index, b.index, c.index
    states = ([U], [U, A], [B, U, A], [B, U], [C], Int[])
    stop = Threads.Atomic{Bool}(false)
    function reader()
        bad = 0
        while !stop[]
            held = _su_supers(m)
            was = copy(held)
            (was in states) || (bad += 1)
            LK.getUnknownModule(gd, m)
            LK.isSuperModule(gd.modules, sys, m)
            held == was || (bad += 1)
            yield()
        end

        return bad
    end
    readers = [Threads.@spawn(reader()) for _ in 1:2]
    for _ in 1:2000
        LK.addSuperModule(gd, ld, m, a, 'Z')
        LK.addSuperModule(gd, ld, m, b, 'A')
        LK.delSuperModule(gd.modules, m, a)
        LK.delSuperModule(gd.modules, m, b)
        LK.setSuperModule(gd.modules, ld, m, c)
        LK.setSuperModule(gd.modules, ld, m, user)
        yield()
    end
    stop[] = true
    @test all(t -> fetch(t) == 0, readers)
    @test _su_supers(m) == [U]
end

@testset "s13supers a copy of a module has its own supers" begin
    gd, ld, m, a, b, c = _su_db()
    y = deepcopy(m)
    @test _su_supers(y) == _su_supers(m)
    @test _su_supers(y) !== _su_supers(m)
end
