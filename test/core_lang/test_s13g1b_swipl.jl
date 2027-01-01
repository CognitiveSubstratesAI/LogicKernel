# ORIGINAL: S13G1B — the automatic start of the atom GC on every term type: `considerAGC`, `considerAGCType` and `lookupBlob`'s call
# (pl-atom.c, src/pl-atom.jl) and `set_prolog_flag(agc_margin, N)`. The goals of `_G1B_PROGRAM` are true in swipl (11.1.0,
# `swipl -q -f none -F none`, `set_prolog_flag(gc_thread, false)`); the counters and the request are not visible from Prolog, so those rows
# are read off the C. NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the automatic start of the atom GC: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G1BT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# `ran(M, P, K, Grew)`: with the margin `M` and no dropped atom left over, whether making the `K` atoms `P1`..`PK` collected.
# An atom that atom_concat/3 makes is thread-local since 11.1.0 (67b81104a) and does not count towards the margin: a clause makes it shared,
# and an erased clause keeps it until clause GC (400 atoms do not spend a margin of 100, 1000 do).
const _G1B_PROGRAM = raw"""
:- dynamic s13g1b_t/1.
mk(P, K) :- forall(between(1, K, N), ( atom_concat(P, N, A), assertz(s13g1b_t(A)), retract(s13g1b_t(A)) )).
ran(M, P, K, Grew) :-
    set_prolog_flag(agc_margin, M), garbage_collect_atoms, statistics(agc, C0), mk(P, K), statistics(agc, C1),
    ( C1 > C0 -> Grew = yes ; Grew = no ).
r_off :- ran(0, s13g1b_a_, 30000, G), G == no.
r_spent :- ran(500, s13g1b_b_, 5000, G), G == yes.
r_within :- ran(5000, s13g1b_c_, 300, G), G == no.
r_negative :-
    set_prolog_flag(agc_margin, 5000),
    catch(set_prolog_flag(agc_margin, -1), error(domain_error(D, -1), _), true), D == not_less_than_zero,
    current_prolog_flag(agc_margin, Q), Q == 5000.
r_small_within :- ran(100, s13g1b_d_, 50, G), G == no.
r_small_spent :- ran(100, s13g1b_e_, 3000, G), G == yes.
r_off_again :- ran(0, s13g1b_f_, 30000, G), G == no.
r_default :- current_prolog_flag(agc_margin, M), M == 10000, statistics(agc, C0), mk(s13g1b_g_, 50000), statistics(agc, C1),
    C1 > C0, C1 > 0.
r_default_off :- set_prolog_flag(agc_margin, 0), garbage_collect_atoms, statistics(agc, C0), mk(s13g1b_h_, 50000),
    statistics(agc, C1), C1 == C0.
"""

function _g1b_new()
    gd = LK.PL_global_data{_G1BT}()
    ld = LK.PL_local_data{_G1BT}(gd)
    ld.GD = gd
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)                 # the signal is raised in this engine
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _g1b_true(gd, ld, name::Symbol)::Bool
    proc = LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(_G1BT, name)), 0, LK.MODULE_user(gd))
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

"The records of `n` new text atoms, one reference each."
function _g1b_held(ld, prefix::String, n::Int)
    atoms = ld.atoms
    return map(1:n) do i
        w = LK._atom_word!(ld, lk_sym(_G1BT, Symbol(prefix, i)))
        p = LK.fetchAtomArray(atoms, LK.indexAtom(w))
        LK.register_atom(atoms, p)
        p
    end
end

_g1b_asked(ld) = LK.pendingGcSignal(ld, LK.SIG_ATOM_GC)

# no set_prolog_flag before r_default: the margin a database starts with collects by itself
@testset "with the default margin 50000 atoms are collected by themselves, with 0 none is" begin
    gd, ld = _g1b_new()
    f = joinpath(mktempdir(), "s13g1b_default.pl")
    write(f, _G1B_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    for g in (:r_default, :r_default_off)
        @test (g, _g1b_true(gd, ld, g)) == (g, true)
    end
end

@testset "the margin of agc_margin decides whether making atoms collects them" begin
    gd, ld = _g1b_new()
    f = joinpath(mktempdir(), "s13g1b.pl")
    write(f, _G1B_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    for g in (
        :r_off,
        :r_spent,
        :r_within,
        :r_negative,
        :r_small_within,
        :r_small_spent,
        :r_off_again
    )
        @test (g, _g1b_true(gd, ld, g)) == (g, true)
    end
end

@testset "the default margin is swipl's 10000; with the margin 0 nothing asks" begin
    gd, ld = _g1b_new()
    atoms = gd.atoms
    @test atoms.margin == 10000                                     # do_init_atoms (pl-atom.c)
    atoms.margin = 0
    held = _g1b_held(ld, "s13g1b_zero_", 1)
    @atomic atoms.unregistered = 1_000_000
    @test !LK.unregister_atom(atoms, held[1], ld)
    @test !LK.considerAGC(atoms, ld) && !LK.AGC_wanted(atoms)
    @test !_g1b_asked(ld)
end

@testset "a drop asks exactly at non_garbage + margin; a 2 -> 1 drop does not ask" begin
    gd, ld = _g1b_new()
    atoms = gd.atoms
    held = _g1b_held(ld, "s13g1b_edge_", 2)
    twice = _g1b_held(ld, "s13g1b_twice_", 1)[1]
    LK.register_atom(atoms, twice)
    atoms.margin = 2
    atoms.non_garbage = (@atomic atoms.unregistered) + 10
    @atomic atoms.unregistered = atoms.non_garbage
    @test !LK.unregister_atom(atoms, held[1], ld)                   # one below
    @test !_g1b_asked(ld)
    @test LK.unregister_atom(atoms, held[2], ld)                    # non_garbage + margin
    @test _g1b_asked(ld)

    gd, ld = _g1b_new()
    atoms = gd.atoms
    twice = _g1b_held(ld, "s13g1b_two_", 1)[1]
    LK.register_atom(atoms, twice)
    atoms.margin = 1
    atoms.non_garbage = 0
    @atomic atoms.unregistered = 100                                        # the budget is spent, and the count stays above 0
    @test !LK.unregister_atom(atoms, twice, ld)
    @test !_g1b_asked(ld)
    @test LK.unregister_atom(atoms, twice, ld)                      # 1 -> 0
    @test _g1b_asked(ld)
end

@testset "without an engine, or with one of no database, the answer is given and nothing is raised" begin
    gd, ld = _g1b_new()
    atoms = gd.atoms
    held = _g1b_held(ld, "s13g1b_noengine_", 1)[1]
    atoms.margin = 1
    atoms.non_garbage = 0
    loose = LK.PL_local_data{_G1BT}(gd)
    loose.GD = nothing                                              # the constructor names the database
    @test LK.unregister_atom(atoms, held)
    @test LK.considerAGC(atoms) && LK.considerAGC(atoms, loose)
    @test !_g1b_asked(ld) && !_g1b_asked(loose)
    @test LK.considerAGC(atoms, ld)                                 # the next caller with an engine asks
    @test _g1b_asked(ld)
end

@testset "lookupBlob asks when the number of atoms is a multiple of 128" begin
    gd, ld = _g1b_new()
    atoms = gd.atoms
    type = LK.PL_blob_t(UInt32(0), "s13g1b_blob")
    LK.PL_register_blob_type(atoms, type)                           # its name atom is made before the count is read
    make(s) =
        LK.lookupBlob(atoms, Vector{UInt8}(codeunits(s)), ncodeunits(s), type, nothing, ld)
    atoms.margin = 1
    atoms.non_garbage = 0
    @atomic atoms.unregistered = 1                                          # spent
    @atomic atoms.statistics_atoms = ((@atomic atoms.statistics_atoms) ÷ 128 + 1) * 128 - 2
    make("a")
    @test (@atomic atoms.statistics_atoms) % 128 == 127 && !_g1b_asked(ld)
    make("b")
    @test (@atomic atoms.statistics_atoms) % 128 == 0 && _g1b_asked(ld)
end

@testset "a type with its own gc_margin asks when its units are spent" begin
    gd, ld = _g1b_new()
    atoms = gd.atoms
    type = LK.PL_blob_t(UInt32(0), "s13g1b_margin_blob")
    reg = LK.PL_register_blob_type(atoms, type)
    records = map(("abc", "def")) do s
        w, _ = LK.lookupBlob(atoms, Vector{UInt8}(codeunits(s)), ncodeunits(s), type)
        LK.fetchAtomArray(atoms, LK.indexAtom(w))
    end
    atoms.margin = 1_000_000                                        # the table's budget is far away
    reg.gc_margin = 4
    @test !LK.unregister_atom(atoms, records[1], ld)                # 3 units of 4
    @test (@atomic reg.unregistered) == 3 && !_g1b_asked(ld)
    @test LK.unregister_atom(atoms, records[2], ld)                 # 6
    @test (@atomic reg.unregistered) == 6 && _g1b_asked(ld)

    atoms.margin = 0                                                # agc_margin 0 disables the types' budgets too
    @test !LK.considerAGCType(atoms, reg, ld)
end

@testset "handleSignals collects what the request was raised for" begin
    gd, ld = _g1b_new()
    atoms = gd.atoms
    held = _g1b_held(ld, "s13g1b_signal_", 1)[1]
    atoms.margin = 1
    atoms.non_garbage = (@atomic atoms.unregistered)
    n = atoms.gc
    @test LK.unregister_atom(atoms, held, ld)
    @atomic ld.atoms_unregistering = 0                                      # or the dropped atom is still marked
    @test _g1b_asked(ld) && atoms.gc == n
    word = held.atom
    @test LK.handleSignals(ld) >= 1
    @test atoms.gc == n + 1 && !_g1b_asked(ld)
    @test !LK.ATOM_IS_VALID((@atomic LK.fetchAtomArray(atoms, LK.indexAtom(word)).references))
end
