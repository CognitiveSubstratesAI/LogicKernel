# ORIGINAL: S13T2B — the counters beside the atom table (src/pl-atom.jl) are atomic fields, changed as pl-atom.c does it:
#   * two tasks that drop and take the last reference of atoms end with the exact `unregistered` counts, of the table and of the type;
#   * two tasks that count atoms of one type in and out end with the exact `live` and `space`;
#   * of two tasks that want to collect, one is let in;
#   * an engine that announces an atom while a collection starts is seen by the collection, or marks the atom itself.
# WHITE BOX: no goal shows a lost update, so the expected values are read from the pin 18168e629eab: pl-atom.c sub_size (:241),
# add_type_live (:258), del_type_live (:265), add_type_units (:272), del_type_units (:285), register_atom (:1570), unregister_atom (:1674),
# pl_garbage_collect_atoms (:1431, the compare-and-swap of `gc_active`) and pl-inline.h pushVolatileAtom (:405).
# The race row of `statistics_atoms` is in test_s13t3a_wb.jl: only lookupBlob adds to it.
# With one thread in the default pool the race rows still run, but prove nothing (an @info says so).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atomic counters of the atom table: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T2BT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _T2B_N = 200_000

_t2b_table() = LK.do_init_atoms!(LK.atoms_t())

"A new text atom of `atoms`, with the one reference its lookup took."
_t2b_new(atoms, s::String) =
    LK.atomValue(atoms, LK.lookupAtom(atoms, Vector{UInt8}(codeunits(s))))

"Wait until `c` is at least `n`; gives its thread away now and then, so that one thread is enough to end."
function _t2b_wait(c::Threads.Atomic{Int}, n::Int)
    spins = 0
    while c[] < n
        spins += 1
        spins % 1000 == 0 ? yield() : GC.safepoint()
    end
end

"Run `f(round)` and `g(round)` in a task each, `rounds` times, both starting each round together. `check(round)` runs between rounds."
function _t2b_rounds(f::F, g::G, check::C, rounds::Int) where {F, G, C}
    start = Threads.Atomic{Int}(0)
    done = Threads.Atomic{Int}(0)
    first = Threads.@spawn for r in 1:rounds
        Threads.atomic_add!(start, 1)
        _t2b_wait(start, 2r)
        f(r)
        Threads.atomic_add!(done, 1)
        _t2b_wait(done, 2r)
        check(r)                                                    # the other task waits for the next start
    end
    second = Threads.@spawn for r in 1:rounds
        _t2b_wait(start, 2r - 1)
        Threads.atomic_add!(start, 1)
        foreach(_ -> GC.safepoint(), 1:(r % 256))                   # `f` starts later than this: try many offsets
        g(r)
        Threads.atomic_add!(done, 1)
        _t2b_wait(done, 2r)
    end
    wait(first)
    wait(second)
    return nothing
end

Threads.threadpoolsize(:default) < 2 &&
    @info "S13T2B race rows prove nothing here: one thread in the default pool"

@testset "sub_size: the counter named, never below 0" begin
    reg = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
    @atomic reg.space = 10
    @atomic reg.unregistered = 20
    @test LK.sub_size(reg, Val(:space), 3) === nothing
    @test ((@atomic reg.space), (@atomic reg.unregistered), (@atomic reg.live)) ==
        (7, 20, 0)
    LK.sub_size(reg, Val(:unregistered), 21)
    @test ((@atomic reg.space), (@atomic reg.unregistered), (@atomic reg.live)) == (7, 0, 0)
end

@testset "two tasks drop and take last references: the unregistered counts" begin
    atoms = _t2b_table()
    a = _t2b_new(atoms, "lk_t2b_first")
    b = _t2b_new(atoms, "lk_t2b_second_one")
    reg = LK.PL_find_blob_type(atoms, "text")
    reg.gc_margin = typemax(Int) >> 1                               # the type counts units and never asks
    n = @atomic atoms.unregistered
    units = @atomic reg.unregistered
    toggle(x) =
        for _ in 1:_T2B_N
            LK.unregister_atom(atoms, x)                            # 1 -> 0: counted
            LK.register_atom(atoms, x)                              # 0 -> 1: counted off
        end
    bump(x) =
        for _ in 1:_T2B_N
            LK.unregister_atom(atoms, x)
            LK.bump_atom_references(atoms, x, @atomic x.references)
        end
    for (f, g) in ((toggle, toggle), (bump, bump))
        _t2b_rounds(_ -> f(a), _ -> g(b), _ -> nothing, 1)
        @test (@atomic atoms.unregistered) == n
        @test (@atomic reg.unregistered) == units
    end
    LK.unregister_atom(atoms, a)
    LK.unregister_atom(atoms, b)
    @test (@atomic atoms.unregistered) == n + 2
    @test (@atomic reg.unregistered) == units + a.length + b.length
end

@testset "two tasks count atoms of one type in and out: live and space" begin
    atoms = _t2b_table()
    a = _t2b_new(atoms, "lk_t2b_live")
    b = _t2b_new(atoms, "lk_t2b_live_too")
    reg = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
    add(x) = foreach(_ -> LK.add_type_live(reg, x), 1:_T2B_N)
    del(x) = foreach(_ -> LK.del_type_live(reg, x), 1:_T2B_N)
    all_in = _T2B_N * (a.length + b.length)
    _t2b_rounds(_ -> add(a), _ -> add(b), _ -> nothing, 1)
    @test ((@atomic reg.live), (@atomic reg.space)) == (2 * _T2B_N, all_in)
    _t2b_rounds(_ -> del(a), _ -> del(b), _ -> nothing, 1)
    @test ((@atomic reg.live), (@atomic reg.space)) == (0, 0)
end

@testset "of two tasks that want to collect, one is let in (pl-atom.c:1431)" begin
    gd = LK.PL_global_data{_T2BT}()
    rounds = 50_000
    won = zeros(Int, 2)                                             # one entry a task, read between rounds
    exact = 0
    _t2b_rounds(
        _ -> (won[1] = LK._agc_claim!(gd)), _ -> (won[2] = LK._agc_claim!(gd)),
        function (_)
            exact += sum(won) == 1 && (@atomic gd.atoms.gc_active)
            @atomic gd.atoms.gc_active = false
        end,
        rounds
    )
    @test exact == rounds
end

@testset "an atom announced while a collection starts is not missed (pl-inline.h:405)" begin
    ld = LK.PL_local_data{_T2BT}(LK.PL_global_data{_T2BT}())
    atoms = ld.atoms
    a = LK.atomValue(atoms, LK._atom_word!(ld, lk_sym(_T2BT, :lk_t2b_volatile)))
    plain = @atomic a.references
    @test !LK.ATOM_IS_MARKED(plain)
    rounds = 50_000
    seen = zeros(UInt64, 1)                                         # what the collection reads
    kept = 0
    @atomic ld.atoms_unregistering = 0
    _t2b_rounds(
        _ -> LK.pushVolatileAtom(ld, a.atom),
        function (_)
            @atomicreplace atoms.gc_active false => true
            seen[1] = @atomic ld.atoms_unregistering                # markAtomsOnStacks
        end,
        function (_)
            kept += seen[1] == a.atom || LK.ATOM_IS_MARKED(@atomic a.references)
            @atomic atoms.gc_active = false
            @atomic ld.atoms_unregistering = 0
            @atomic a.references = plain
        end,
        rounds
    )
    @test kept == rounds
end
