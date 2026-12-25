# ORIGINAL: S13T3C — the atom array grows while other threads read it and reserve in it (src/pl-atom.jl), as pl-atom.c does it:
#   * `highest` is moved by compare-and-swap: two tasks that extend the array never lower it, and no slot has two owners;
#   * a block is put in by compare-and-swap: two tasks that find one missing end with one block;
#   * the symbol store (`atom_symbols`, `# ORIGINAL:` in src/pl-atom.jl) the same, and no entry goes with the block of the task that lost;
#   * a copy of the atoms, and of the symbols, has blocks of its own.
# WHITE BOX: no goal shows a lost block or a lost slot, so the expected values are read from the pin 18168e629eab:
# pl-atom.c allocateAtomBlock (:750-768), reserveAtomSlots (:797-846), reserveAtom (:852-867).
# With one thread in the default pool the race rows still run, but prove nothing (an @info says so).
# NOT RUN when written (edit-only lane).
# TERM TYPES PER CHUNK: ALL — the symbol store holds terms of each type, the atom array under it: src/pl-atom.jl
using Test
using LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T3CT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _T3C_TWO = Threads.threadpoolsize(:default) >= 2

_t3c_table() = LK.do_init_atoms!(LK.atoms_t())
_t3c_block(x, idx::Int) = @atomic x.blocks[idx + 1]
_t3c_refs(atoms, i::Int) = @atomic LK.fetchAtomArray(atoms, i).references
_t3c_refs!(atoms, i::Int, r::UInt32) = @atomic LK.fetchAtomArray(atoms, i).references = r
_t3c_sym(s::String) = lk_sym(_T3CT, Symbol(s))

"Wait until `c` is at least `n`; gives its thread away now and then, so that one thread is enough to end."
function _t3c_wait(c::Threads.Atomic{Int}, n::Int)
    spins = 0
    while c[] < n
        spins += 1
        spins % 1000 == 0 ? yield() : GC.safepoint()
    end
end

"Run `f()` and `g()` in a task each, `rounds` times, both starting each round together. `check()` runs between rounds."
function _t3c_rounds(f::F, g::G, check::C, rounds::Int) where {F, G, C}
    start = Threads.Atomic{Int}(0)
    done = Threads.Atomic{Int}(0)
    first = Threads.@spawn for r in 1:rounds
        Threads.atomic_add!(start, 1)
        _t3c_wait(start, 2r)
        f()
        Threads.atomic_add!(done, 1)
        _t3c_wait(done, 2r)
        check()                                                     # the other task waits for the next start
    end
    second = Threads.@spawn for r in 1:rounds
        _t3c_wait(start, 2r - 1)
        Threads.atomic_add!(start, 1)
        foreach(_ -> GC.safepoint(), 1:(r % 32))                    # `f` starts later than this: try many offsets
        g()
        Threads.atomic_add!(done, 1)
        _t3c_wait(done, 2r)
    end
    wait(first)
    wait(second)
    return nothing
end

_T3C_TWO || @info "S13T3C: one thread in the default pool: the race rows prove nothing"

@testset "reserveAtom extends the array by one and leaves the hint at the end of the scan (pl-atom.c:823, :839)" begin
    atoms = _t3c_table()
    h = @atomic atoms.highest
    @test atoms.no_hole_before == h
    a = LK.reserveAtom(atoms)
    @test LK.indexAtom(a.atom) == h && a === LK.fetchAtomArray(atoms, h)
    @test _t3c_refs(atoms, h) == LK.ATOM_RESERVED_REFERENCE
    @test (@atomic atoms.highest) == h + 1
    @test atoms.no_hole_before == h                                 # `= index`, the end of the scan: not one past it
    @test LK.indexAtom(LK.reserveAtom(atoms).atom) == h + 1
    @test (@atomic atoms.highest) == h + 2 && atoms.no_hole_before == h + 1
    _t3c_refs!(atoms, h, UInt32(0))                                 # a hole
    atoms.no_hole_before = h
    @test LK.indexAtom(LK.reserveAtom(atoms).atom) == h
    @test (@atomic atoms.highest) == h + 2 && atoms.no_hole_before == h + 1
end

@testset "a new slot that a hole scan took first is passed over (pl-atom.c:840-842)" begin
    atoms = _t3c_table()
    h = @atomic atoms.highest
    _t3c_refs!(atoms, h, LK.ATOM_RESERVED_REFERENCE)                # as the other thread leaves it
    @test LK.indexAtom(LK.reserveAtom(atoms).atom) == h + 1
    @test (@atomic atoms.highest) == h + 2
end

@testset "a block that is there is kept" begin
    atoms = LK.atoms_t()
    @test all(isnothing, atoms.array.blocks) && length(atoms.array.blocks) == 64
    LK.allocateAtomBlock(atoms, 3)
    b = _t3c_block(atoms.array, 3)
    @test length(b) == 8 && all(a -> a.type === LK.ATOM_TYPE_INVALID, b)
    LK.allocateAtomBlock(atoms, 3)
    @test _t3c_block(atoms.array, 3) === b
    @test count(!isnothing, atoms.array.blocks) == 1
end

@testset "a copy has its own blocks" begin
    atoms = _t3c_table()
    w = LK.lookupAtom(atoms, Vector{UInt8}("lk_t3c_copy"))
    i = LK.indexAtom(w)
    other = deepcopy(atoms)
    a, b = LK.fetchAtomArray(atoms, i), LK.fetchAtomArray(other, i)
    @test b !== a && b.atom == w && b.name == a.name
    @test (@atomic other.highest) == (@atomic atoms.highest)
    @test count(!isnothing, other.array.blocks) == count(!isnothing, atoms.array.blocks)
    @test LK.findAtomSelf(other, b) && !LK.findAtomSelf(other, a)   # the array and the hash table of the copy hold one atom

    syms = LK.atom_symbols{_T3CT}()
    LK.setAtomSymbol!(syms, 9, _t3c_sym("lk_t3c_nine"))
    copied = deepcopy(syms)
    @test sym_key(LK.atomSymbol(copied, 9)) == sym_key(LK.atomSymbol(syms, 9))
    LK.setAtomSymbol!(copied, 10, _t3c_sym("lk_t3c_ten"))
    @test LK.atomSymbol(syms, 10) === nothing
end

@testset "two tasks find one block missing: one block" begin
    atoms = LK.atoms_t()
    rounds = 20_000
    got = Vector{Union{Nothing, Vector{LK.atom}}}(nothing, 2)       # one entry a task, read between rounds
    exact = 0
    make(t) = (LK.allocateAtomBlock(atoms, 4); got[t]=_t3c_block(atoms.array, 4))
    _t3c_rounds(
        () -> make(1),
        () -> make(2),
        function ()
            b = _t3c_block(atoms.array, 4)
            exact += b !== nothing && got[1] === b && got[2] === b
            @atomic atoms.array.blocks[5] = nothing
        end,
        rounds
    )
    @test exact == rounds
end

@testset "two tasks record a symbol in one missing block: both are there" begin
    syms = LK.atom_symbols{_T3CT}()
    rounds = 20_000
    v1, v2 = _t3c_sym("lk_t3c_one"), _t3c_sym("lk_t3c_two")
    exact = 0
    _t3c_rounds(
        () -> LK.setAtomSymbol!(syms, 17, v1),
        () -> LK.setAtomSymbol!(syms, 30, v2),
        function ()
            s1, s2 = LK.atomSymbol(syms, 17), LK.atomSymbol(syms, 30)
            exact +=
                s1 !== nothing && s2 !== nothing && sym_key(s1) == sym_key(v1) &&
                sym_key(s2) == sym_key(v2)
            @atomic syms.blocks[5] = nothing
        end,
        rounds
    )
    @test exact == rounds
end

# One task takes 1 slot and the other 64: a store of `highest` that does not compare puts it below the slots of the longer batch.
@testset "two tasks extend the array: $what (pl-atom.c:839)" for (what, one) in (
    ("reserveAtom", atoms -> [Int(LK.indexAtom(LK.reserveAtom(atoms).atom))]),
    ("reserveAtomSlots", atoms -> LK.reserveAtomSlots(atoms, 1))
)
    atoms = _t3c_table()
    rounds = 20_000
    h = @atomic atoms.highest
    @test h + 128 < 2048                                            # one block: the rows above are about blocks
    got = [Int[], Int[]]
    exact = 0
    _t3c_rounds(
        () -> (got[1] = one(atoms)),
        () -> (got[2] = LK.reserveAtomSlots(atoms, 64)),
        function ()
            slots = vcat(got[1], got[2])
            high = @atomic atoms.highest
            exact += allunique(slots) && maximum(slots) < high && length(slots) == high - h
            foreach(i -> _t3c_refs!(atoms, i, UInt32(0)), h:(h + 127))
            @atomic atoms.highest = h
            atoms.no_hole_before = h
        end,
        rounds
    )
    @test exact == rounds
end

@testset "two tasks reserve past four new blocks: every slot has one owner" begin
    atoms = _t3c_table()
    n = 15_000
    h = @atomic atoms.highest
    take() = [Int(LK.indexAtom(LK.reserveAtom(atoms).atom)) for _ in 1:n]
    t1, t2 = Threads.@spawn(take()), Threads.@spawn(take())
    slots = sort!(vcat(fetch(t1), fetch(t2)))
    @test slots == collect(h:(h + 2n - 1))
    @test (@atomic atoms.highest) == h + 2n
    @test all(i -> _t3c_refs(atoms, i) == LK.ATOM_RESERVED_REFERENCE, slots)
end

@testset "two tasks make atoms of new symbols: each atom answers with its own symbol" begin
    atoms = _t3c_table()
    syms = LK.atom_symbols{_T3CT}()
    n = 5_000
    make(p) =
        [(s=_t3c_sym("lk_t3c_$(p)_$i"); (LK._atom_word!(atoms, syms, s), s)) for i in 1:n]
    t1, t2 = Threads.@spawn(make("a")), Threads.@spawn(make("b"))
    rows = vcat(fetch(t1), fetch(t2))
    @test allunique(first.(rows))
    @test all(rows) do (w, s)
        v = LK.atomSymbol(syms, LK.indexAtom(w))
        v !== nothing && sym_key(v) == sym_key(s)
    end
end
