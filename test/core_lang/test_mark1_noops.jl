# ORIGINAL: the no-op names of pl-gc.c (MARK1, src/pl-gcdriver.jl, section `MARK1`): swipl runs none of them in a release build (the debug code is compiled out,
# the O_PLMT locks and the stack shifter need threads or pointers that the kernel's vector stacks do not have), so no row consults swipl.
# test/core_lang/test_mark1_noops.jl — each of the 49 functions is called on a live engine:
#   * it answers `nothing` (the Bool ones `false`) and the engine's heights (gTop, lTop, trail top, argument stack) are the same after the call;
#   * the list of names is cross-checked against the markers: every name has a `# PORT: pl-gc.c <name>` line in src/pl-gcdriver.jl (both sides non-empty);
#   * MUST-FAIL ARM: the comparison `=== nothing` is run on `LK.PL_check_stacks`, which answers `false`, and must differ (the guard can fail).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _MK1_NOOPS = Tuple{Symbol, Tuple, Any}[
    (:recordMark, (1,), nothing),
    (:print_addr, (1,), nothing),
    (:print_val, (1,), nothing),
    (:do_check_relocation, (1,), nothing),
    (:do_relocated_cell, (1,), nothing),
    (:printNotRelocated, (), nothing),
    (:cmp_address, (1, 1), nothing),
    (:check_marked, ("x",), nothing),
    (:startOfVMI, (1,), nothing),
    (:alloc_start_map, (), nothing),
    (:set_start, (1,), nothing),
    (:is_start, (1,), false),
    (:scan_global, (1,), false),
    (:check_mark, (1,), nothing),
    (:check_environments, (1, 1, 1), nothing),
    (:check_choicepoints, (1,), nothing),
    (:check_foreign, (), nothing),
    (:check_trail, (), nothing),
    (:check_new_arguments, (LK.vm_state(),), nothing),
    (:PrintStackParms, (1, 1, 1), nothing),
    (:needsRelocation, (1,), nothing),
    (:markLocal, (1,), nothing),
    (:processLocal, (1,), nothing),
    (:push_marked, (1,), nothing),
    (:popall_marked, (), nothing),
    (:include_spare_stack, (1, 1), nothing),
    (:reenable_spare_stack, (1, true), nothing),
    (:enterGC, (), nothing),
    (:leaveGC, (), nothing),
    (:markAtomsOnGlobalStack, (true,), nothing),
    (:markAtomsOnLocalStack, (), nothing),
    (:markAtomsOnStacks, (), nothing),
    (:update_wpointer, (1, 1), nothing),
    (:update_gpointer, (1, 1), nothing),
    (:update_lgpointer, (1, 1, 1), nothing),
    (:update_mark, (1, 1, 1), nothing),
    (:update_local_pointer, (1, 1), nothing),
    (:update_lg_pointer, (1, 1, 1), nothing),
    (:update_arguments, (1, 1), nothing),
    (:update_trie_gen, (1, 1), nothing),
    (:update_environments, (1, 1, 1), nothing),
    (:update_choicepoints, (1, 1, 1, 1), nothing),
    (:update_new_arguments, (LK.vm_state(), 1), nothing),
    (:update_argument, (1, 1), nothing),
    (:update_trail, (1, 1, 1), nothing),
    (:update_global, (1, 1), nothing),
    (:update_foreign, (1, 1, 1), nothing),
    (:update_gvars, (1,), nothing),
    (:update_stacks, (LK.vm_state(), 1, 1, 1), nothing)
]

"The heights an engine holds (global top, local top, trail top, argument stack) as a tuple."
_mk1_heights(ld) = (ld.gTop, ld.lTop, length(ld.trail), ld.aTop)

@testset "MARK1 no-op names of pl-gc.c" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    @test length(_MK1_NOOPS) == 49
    @test length(unique(first.(_MK1_NOOPS))) == 49
    for (name, args, want) in _MK1_NOOPS
        f = getfield(LK, name)
        h0 = _mk1_heights(ld)
        r = f(ld, args...)
        @test r === want
        @test _mk1_heights(ld) == h0
    end
end

@testset "MARK1 every name has its marker" begin
    src = read(joinpath(dirname(pathof(LK)), "pl-gcdriver.jl"), String)
    for (name, _, _) in _MK1_NOOPS
        @test occursin("# PORT: pl-gc.c $(name)\n", src)
    end
end

@testset "MARK1 the comparison can fail" begin
    # a function that DOES work does not answer `nothing`: `PL_check_stacks` is a Bool, so the `=== nothing` row would fail on it
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    @test LK.PL_check_stacks(db.ld) !== nothing
end
