# ORIGINAL: S13T3A — the atom hash table (src/pl-atom.jl) is read without a lock and changed as pl-atom.c does it:
#   * two tasks that look up one new text get one atom; two tasks that insert and unlink in one bucket lose nothing;
#   * two tasks that look up overlapping texts past two rehashes end with one atom a text, on its chain once, and the exact counts;
#   * a slot that is reserved is waited for when it has a type, and passed over by the rehash when it has none;
#   * no insert while a rehash runs, and one rehash at a time (L_REHASH_ATOMS);
#   * a GC hook that makes an atom, with room in the table and without.
# WHITE BOX: no goal shows a lost update or a wait, and the hook is a C function, so the expected values are read from the pin
# 18168e629eab: pl-atom.c lookupBlob (:923-1046), rehashAtoms (:1870-1935), invalidateAtom (:1224), pl_garbage_collect_atoms (:1444).
# With one thread in the default pool the race rows still run, but prove nothing, and the rows that wait are left out (an @info says so).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom hash table: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T3AT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _T3A_TWO = Threads.threadpoolsize(:default) >= 2

_t3a_table() = LK.do_init_atoms!(LK.atoms_t())
_t3a_bytes(s::String) = Vector{UInt8}(codeunits(s))
_t3a_new(atoms, s::String) = LK.atomValue(atoms, LK.lookupAtom(atoms, _t3a_bytes(s)))
"`(atom word, whether it is new)` of the text `s`."
_t3a_look(atoms, s::String) =
    LK.lookupBlob(atoms, _t3a_bytes(s), ncodeunits(s), LK.text_atom)
_t3a_count(a) = LK.ATOM_REF_COUNT(@atomic a.references)
_t3a_buckets(atoms) = (@atomic atoms.table).buckets

"The atoms on all chains of the table, once for each time they are met."
function _t3a_chained(atoms)
    met = LK.atom[]
    t = @atomic atoms.table
    for v in 1:(t.buckets)
        a = @atomic t.table[v]
        while a !== nothing
            push!(met, a)
            a = @atomic a.next
        end
    end
    return met
end

"One bucket for every atom, and a count of atoms that never asks for a rehash."
function _t3a_one_bucket(atoms)
    @atomic atoms.table = LK.atom_table(1)
    @atomic atoms.statistics_atoms = -1_000_000
    return nothing
end

"The count of atoms from which the next new text asks for a rehash."
_t3a_crowd(atoms) = (@atomic atoms.statistics_atoms = 2 * _t3a_buckets(atoms) + 1)

"Wait until `c` is at least `n`; gives its thread away now and then, so that one thread is enough to end."
function _t3a_wait(c::Threads.Atomic{Int}, n::Int)
    spins = 0
    while c[] < n
        spins += 1
        spins % 1000 == 0 ? yield() : GC.safepoint()
    end
end

"Run `f(round)` and `g(round)` in a task each, `rounds` times, both starting each round together. `check(round)` runs between rounds."
function _t3a_rounds(f::F, g::G, check::C, rounds::Int) where {F, G, C}
    start = Threads.Atomic{Int}(0)
    done = Threads.Atomic{Int}(0)
    first = Threads.@spawn for r in 1:rounds
        Threads.atomic_add!(start, 1)
        _t3a_wait(start, 2r)
        f(r)
        Threads.atomic_add!(done, 1)
        _t3a_wait(done, 2r)
        check(r)                                                    # the other task waits for the next start
    end
    second = Threads.@spawn for r in 1:rounds
        _t3a_wait(start, 2r - 1)
        Threads.atomic_add!(start, 1)
        foreach(_ -> GC.safepoint(), 1:(r % 256))                   # `f` starts later than this: try many offsets
        g(r)
        Threads.atomic_add!(done, 1)
        _t3a_wait(done, 2r)
    end
    wait(first)
    wait(second)
    return nothing
end

"""
Run `f()` in a task for `ms` milliseconds, then `go()`: `(whether the task had ended before go, its answer)`. No `yield` before `go`: `f` spins, and
must not get this thread.
"""
function _t3a_held(f::F, go::G, ms::Int=50) where {F, G}
    started = Threads.Atomic{Bool}(false)
    t = Threads.@spawn begin
        started[] = true
        f()
    end
    while !started[]
        GC.safepoint()
    end
    t0 = time_ns()
    while time_ns() - t0 < 1_000_000 * ms && !istaskdone(t)
        GC.safepoint()
    end
    early = istaskdone(t)
    go()
    return early, fetch(t)
end

_T3A_TWO ||
    @info "S13T3A: one thread in the default pool: the race rows prove nothing, the rows that wait are left out"

@testset "a new table is empty; a copy of the atoms has its own" begin
    t = LK.atom_table(8)
    @test t.buckets == 8 && length(t.table) == 8
    @test all(i -> (@atomic t.table[i]) === nothing, 1:8)

    atoms = _t3a_table()
    a = _t3a_new(atoms, "lk_t3a_copied")
    other = deepcopy(atoms)
    @test (@atomic other.table) !== (@atomic atoms.table)
    @test _t3a_buckets(other) == _t3a_buckets(atoms)
    b = LK.atomValue(other, a.atom)
    @test b !== a && LK.findAtomSelf(other, b) && !LK.findAtomSelf(other, a)
    @test length(_t3a_chained(other)) == length(_t3a_chained(atoms))
    @test _t3a_look(other, "lk_t3a_copied") == (a.atom, false)
    @test (_t3a_count(b), _t3a_count(a)) == (2, 1)
    _t3a_new(other, "lk_t3a_only_there")
    @test length(_t3a_chained(other)) == length(_t3a_chained(atoms)) + 1
end

@testset "L_REHASH_ATOMS is one object, of the atom table and of the lock table" begin
    atoms = LK.atoms_t()
    mutexes = LK.new_PL_mutexes(atoms)
    @test mutexes[LK.L_REHASH_ATOMS + 1] === atoms.rehash_lock
    @test [m.name for m in mutexes] == [m.name for m in LK.new_PL_mutexes()]
    gd = LK.PL_global_data{_T3AT}()
    copy = LK.copy_global_data(gd)
    for g in (gd, copy)
        @test g.mutexes[LK.L_REHASH_ATOMS + 1] === g.atoms.rehash_lock
    end
    @test copy.atoms.rehash_lock !== gd.atoms.rehash_lock
end

@testset "the rehash is asked for a blob that is in the table, not for another (pl-atom.c:939-976)" begin
    atoms = _t3a_table()
    n = _t3a_buckets(atoms)
    plain = LK.PL_blob_t(UInt32(0), "lk_t3a_plain")
    LK.lookupBlob(atoms, UInt8[1, 2], 2, plain)                     # it registers the type
    _t3a_crowd(atoms)
    w, new = LK.lookupBlob(atoms, UInt8[1, 2], 2, plain)
    @test new && _t3a_buckets(atoms) == n
    taken = atoms.rehash_lock.count
    a = _t3a_new(atoms, "lk_t3a_crowded")
    @test _t3a_buckets(atoms) == 2n
    @test atoms.rehash_lock.count == taken + 1 && atoms.rehash_lock.lock_count == 0
    @test LK.findAtomSelf(atoms, a)
    @test !LK.findAtomSelf(atoms, LK.atomValue(atoms, w))
end

@testset "rehashAtoms passes over a slot that is reserved and has no type (pl-atom.c:1914)" begin
    atoms = _t3a_table()
    a = _t3a_new(atoms, "lk_t3a_before")
    slot = LK.reserveAtom(atoms)
    b = _t3a_new(atoms, "lk_t3a_after")
    chained = length(_t3a_chained(atoms))
    n = _t3a_buckets(atoms)
    _t3a_crowd(atoms)
    @test LK.rehashAtoms(atoms)
    @test _t3a_buckets(atoms) == 2n && !(@atomic atoms.rehashing)
    @test LK.rehashAtoms(atoms) && _t3a_buckets(atoms) == 2n        # a thread that waited for the lock finds it done
    @test (@atomic slot.references) == LK.ATOM_RESERVED_REFERENCE
    @test length(_t3a_chained(atoms)) == chained
    @test LK.findAtomSelf(atoms, a) && LK.findAtomSelf(atoms, b)
    @test !LK.findAtomSelf(atoms, slot)
end

if _T3A_TWO
    @testset "a lookup waits for the atom another thread is making (pl-atom.c:955)" begin
        atoms = _t3a_table()
        a = _t3a_new(atoms, "lk_t3a_making")
        valid = @atomic a.references
        @atomic a.references = LK.ATOM_RESERVED_REFERENCE
        early, answer = _t3a_held(
            () -> _t3a_look(atoms, "lk_t3a_making"), () -> (@atomic a.references = valid)
        )
        @test !early
        @test answer == (a.atom, false)
        @test _t3a_count(a) == 2
    end

    @testset "rehashAtoms waits for the atom another thread is making (pl-atom.c:1916)" begin
        for made in (true, false)
            atoms = _t3a_table()
            a = _t3a_new(atoms, "lk_t3a_making")
            valid = @atomic a.references
            @atomic a.references = LK.ATOM_RESERVED_REFERENCE
            n = _t3a_buckets(atoms)
            _t3a_crowd(atoms)
            early, _ = _t3a_held(
                () -> LK.rehashAtoms(atoms),
                function ()
                    made || (a.type = LK.ATOM_TYPE_INVALID)         # it lost its race: the slot is given back
                    @atomic a.references = made ? valid : UInt32(0)
                end
            )
            @test !early
            @test _t3a_buckets(atoms) == 2n
            @test LK.findAtomSelf(atoms, a) == made
        end
    end

    @testset "no atom is inserted while a rehash runs (pl-atom.c:1009)" begin
        atoms = _t3a_table()
        _t3a_look(atoms, "lk_t3a_first")                            # compiled before it is timed
        @atomic atoms.rehashing = true
        early, (w, new) = _t3a_held(
            () -> _t3a_look(atoms, "lk_t3a_later"), () -> (@atomic atoms.rehashing = false),
            10                                                      # each try reserves another slot: not for long
        )
        @test !early
        @test new && LK.findAtomSelf(atoms, LK.atomValue(atoms, w))
        @test count(a -> a.atom == w, _t3a_chained(atoms)) == 1
    end

    @testset "a lookup that wants a rehash waits for L_REHASH_ATOMS (pl-atom.c:971)" begin
        atoms = _t3a_table()
        n = _t3a_buckets(atoms)
        _t3a_crowd(atoms)
        LK.countingMutexLock(atoms.rehash_lock)
        seen = zeros(Int, 1)
        early, (w, new) = _t3a_held(
            () -> _t3a_look(atoms, "lk_t3a_waits"),
            function ()
                seen[1] = _t3a_buckets(atoms)
                LK.countingMutexUnlock(atoms.rehash_lock)
            end
        )
        @test !early && seen[1] == n
        @test new && _t3a_buckets(atoms) == 2n
        @test LK.findAtomSelf(atoms, LK.atomValue(atoms, w))
    end
end

@testset "two tasks look up one new text: one atom, new for one of them" begin
    atoms = _t3a_table()
    rounds = 20_000
    names = ["lk_t3a_same_$r" for r in 1:rounds]
    got = fill((UInt64(0), false), 2)                               # one entry a task, read between rounds
    exact = 0
    _t3a_one_bucket(atoms)
    n = @atomic atoms.statistics_atoms
    _t3a_rounds(
        r -> (got[1] = _t3a_look(atoms, names[r])),
        r -> (got[2] = _t3a_look(atoms, names[r])),
        function (_)
            (w1, new1), (w2, new2) = got
            a = LK.atomValue(atoms, w1)
            exact +=
                w1 == w2 && xor(new1, new2) && _t3a_count(a) == 2 &&
                _t3a_chained(atoms) == [a]
            @atomic atoms.table = LK.atom_table(1)
        end,
        rounds
    )
    @test exact == rounds
    @test (@atomic atoms.statistics_atoms) == n + rounds
end

@testset "one task inserts at the head another task unlinks: the bucket holds the new atom" begin
    atoms = _t3a_table()
    rounds = 50_000
    names = ["lk_t3a_head_$r" for r in 1:rounds]
    _t3a_one_bucket(atoms)
    invalid = LK.atom[]
    made = [_t3a_new(atoms, "lk_t3a_head_0")]
    prev = [made[1]]
    exact = 0
    # the first round that loses the new atom or keeps the old one ends the race: with either, the chain could later lead back to itself, and
    # a walk of it would not end (S13T3A-M2, -M3 had no verdict, or a cut one)
    lost = Ref(false)
    alone(a) = (
        h=(@atomic (@atomic atoms.table).table[1]);
        h === a && (@atomic h.next) === nothing
    )
    _t3a_rounds(
        r -> lost[] || (made[1] = _t3a_new(atoms, names[r])),
        function (_)
            lost[] && return nothing
            a = prev[1]
            LK.invalidateAtom(atoms, a, (@atomic a.references), invalid, nothing, nothing)
        end,
        function (_)
            (lost[] = lost[] || !alone(made[1])) && return nothing
            exact += 1
            foreach(a -> LK.destroyAtom(atoms, a), invalid)
            empty!(invalid)
            prev[1] = made[1]
        end,
        rounds
    )
    @test exact == rounds
end

@testset "two tasks look up overlapping texts past two rehashes" begin
    n = 21_000
    names = ["lk_t3a_many_$i" for i in 1:n]
    for _ in 1:5
        atoms = _t3a_table()
        before = @atomic atoms.statistics_atoms
        chained = length(_t3a_chained(atoms))
        @test _t3a_buckets(atoms) == LK.ATOMHASHSIZE && before < 2 * LK.ATOMHASHSIZE
        got = [zeros(UInt64, n), zeros(UInt64, n)]                  # one vector a task; every third text is for both
        make(k) =
            for i in 1:n
                i % 3 == k || (got[k][i] = LK.lookupAtom(atoms, _t3a_bytes(names[i])))
            end
        _t3a_rounds(_ -> make(1), _ -> make(2), _ -> nothing, 1)

        shared = filter(i -> i % 3 == 0, 1:n)
        @test all(i -> got[1][i] == got[2][i], shared)
        word(i) = i % 3 == 1 ? got[2][i] : got[1][i]
        made = [LK.atomValue(atoms, word(i)) for i in 1:n]
        @test all(i -> String(made[i].name[1:(made[i].length)]) == names[i], 1:n)
        @test all(i -> _t3a_count(made[i]) == (i % 3 == 0 ? 2 : 1), 1:n)
        @test (@atomic atoms.statistics_atoms) == before + n
        @test _t3a_buckets(atoms) == 4 * LK.ATOMHASHSIZE
        met = _t3a_chained(atoms)
        @test length(met) == chained + n                            # each on its chain, and once
        @test length(Set(a.atom for a in met)) == chained + n
        @test issubset(Set(a.atom for a in made), Set(a.atom for a in met))
    end
end

"A table with an atom nobody refers to, `(atoms, a)`."
function _t3a_garbage()
    atoms = _t3a_table()
    a = _t3a_new(atoms, "lk_t3a_garbage")
    @atomic a.references = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
    return atoms, a
end

@testset "a GC hook makes an atom: the table has room" begin
    for as_release in (true, false)
        atoms, a = _t3a_garbage()
        w = a.atom
        made = LK.atom[]
        hook = function (x)
            x == w || return false
            push!(made, _t3a_new(atoms, "lk_t3a_by_hook"))
            return true
        end
        LK.countingMutexLock(atoms.rehash_lock)                     # as pl_garbage_collect_atoms (:1444)
        reclaimed = try
            LK.collectAtoms(
                atoms, LK.atom[], as_release ? hook : nothing,
                as_release ? nothing : hook
            )
        finally
            LK.countingMutexUnlock(atoms.rehash_lock)
        end
        @test reclaimed == 1 && length(made) == 1
        @test LK.findAtomSelf(atoms, made[1]) && _t3a_count(made[1]) == 1
        @test !LK.findAtomSelf(atoms, a) && LK.ATOM_IS_FREE(@atomic a.references)
    end
end

@testset "a GC hook makes an atom: the table is too small" begin
    # The collection holds L_REHASH_ATOMS (:1444) and the lookup takes it for the rehash (:971). A mutex its own task holds is an error
    # here (DIVERGES of `countingMutexLock`, src/pl-thread.jl) and a hook that raises keeps its atom (DIVERGES of `_ask_agc_hook`); this
    # pins both, and that the atom asked about can still be used.
    for as_release in (true, false)
        atoms, a = _t3a_garbage()
        w = a.atom
        ref = @atomic a.references
        n = _t3a_buckets(atoms)
        _t3a_crowd(atoms)
        hook = x -> x == w && LK.lookupAtom(atoms, _t3a_bytes("lk_t3a_by_hook")) != 0
        LK.countingMutexLock(atoms.rehash_lock)
        try
            @test_throws ErrorException(
                "countingMutexLock: L_REHASH_ATOMS is locked by this task already"
            ) hook(w)
            @test LK.collectAtoms(
                atoms, LK.atom[], as_release ? hook : nothing, as_release ? nothing : hook
            ) == 0
        finally
            LK.countingMutexUnlock(atoms.rehash_lock)
        end
        restored = (@atomic a.references) == ref
        @test restored
        @test _t3a_buckets(atoms) == n
        if restored                                                 # else both of these search for ever
            @test _t3a_look(atoms, "lk_t3a_garbage") == (w, false)
            b = _t3a_new(atoms, "lk_t3a_by_hook")
            @test _t3a_buckets(atoms) == 2n
            @test LK.findAtomSelf(atoms, a) && LK.findAtomSelf(atoms, b)
        end
    end
end
