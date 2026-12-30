# ORIGINAL: S13AGC — white-box: what a new atom table starts with (pl-atom.c do_init_atoms), and the check mode's report of a reference
# taken on a freed atom. The margin upstream starts with is 10000 (pl-atom.c:3373 at af9e2e7e), and so does ours.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the atom table alone; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AGC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "a new atom table has swipl's margin 10000, the check mode off ($LK_TERM_IMPL)" begin
    @test LK._AGC_MARGIN == 10000
    @test LK._atom_gc_settings() === (10000, false)
    atoms = LK.do_init_atoms!(LK.atoms_t())
    @test atoms.initialised && atoms.margin == 10000 && !atoms.check_freed
    gd = LK.PL_global_data{_AGC}()
    @test gd.atoms.margin == 10000 && !gd.atoms.check_freed
    # that many dropped atoms ask for a collection; margin 0 disables it
    atoms.non_garbage = 0
    @atomic atoms.unregistered = 9_999
    @test !LK.AGC_wanted(atoms) && !LK.considerAGC(atoms, nothing)
    @atomic atoms.unregistered = 10_000
    @test LK.AGC_wanted(atoms) && LK.considerAGC(atoms, nothing)
    atoms.margin = 0
    @test !LK.AGC_wanted(atoms) && !LK.considerAGC(atoms, nothing)
end

"The text of the exception `f()` raises, \"\" for none."
function _agc_error(f)::String
    try
        f()
        return ""
    catch e
        return sprint(showerror, e)
    end
end

@testset "a reference taken on a freed atom is reported by name in the check mode ($LK_TERM_IMPL)" begin
    for check in (true, false)
        atoms = LK.do_init_atoms!(LK.atoms_t())
        atoms.check_freed = check
        w = LK.lookupAtom(atoms, Vector{UInt8}(codeunits("s13agc_freed")))
        rec = LK.fetchAtomArray(atoms, LK.indexAtom(w))
        @test LK.ATOM_REF_COUNT(LK.register_atom(atoms, rec)) == 2  # a live atom: no report
        LK.unregister_atom(atoms, rec)
        LK.unregister_atom(atoms, rec)
        @test LK.collectAtoms(atoms, LK.atom[], nothing, nothing) == 1
        report = _agc_error(() -> LK.register_atom(atoms, rec))
        @test (
            check,
            occursin(
                "('s13agc_freed') is used after an atom collection has freed it", report
            )
        ) ==
            (check, check)
        @test (check, isempty(report)) == (check, !check)
    end
end
