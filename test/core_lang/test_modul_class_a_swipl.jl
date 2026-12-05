# ORIGINAL: SURGE-S5's gate — the class-A rows of pl-modul.c (src/pl-modul.jl): `empty_module` (new), and the eight predicate rows the queue names by their
# C names (`$current_source_module`, `$current_typein_module`, `$set_source_module`, `$set_typein_module`, `$declare_module`, `$destroy_module`, `$import`,
# `$undefined_export`), which already stood as `pl_*_va` and are only registered here, by the table order of `PL_predicates_from_module`.
# test/core_lang/test_modul_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's interface and the shared rules
# helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. `empty_module` is the `free_symbol` hook of the module table at halt (`cleanupModules`): no Prolog goal reaches it, so swipl cannot be
# asked and the values are hand-written from pl-modul.c at the pin (18168e62): `empty_module(key, value)` is `unallocModule(val2ptr(value))`, which puts the
# source module and the typein module back to `user` when either IS the freed module (pl-modul.c, `unallocModule`: `if ( LD->modules.source == m ) ...
# = MODULE_user`), and touches nothing else. The kernel keeps the module record (Julia owns the memory): the row says so.
# The registration rows read the kernel's own table: the eight names stand, with their arities and `PL_FA_*` flags, as pl-modul.c's `BeginPredDefs(module)`
# gives them (PRED_IMPL lines 880..1826 at the pin).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

@testset "empty_module: the freed module is neither the source nor the typein module afterwards" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    gd, ld = db.gd, db.ld
    user = LK.MODULE_user(gd)
    m = LK.lookupModule(gd, _rs("s5_gone"))
    other = LK.lookupModule(gd, _rs("s5_other"))
    @test m.index != user.index && other.index != user.index && m.index != other.index

    # both the source and the typein module are the freed one: both go back to user
    ld.modules_source = m.index
    ld.modules_typein = m.index
    @test LK.empty_module(gd, ld, m.name, m.index) === nothing
    @test ld.modules_source == user.index && ld.modules_typein == user.index

    # only the source module is the freed one: the typein module (another) stays
    ld.modules_source = m.index
    ld.modules_typein = other.index
    LK.empty_module(gd, ld, m.name, m.index)
    @test ld.modules_source == user.index && ld.modules_typein == other.index

    # only the typein module is the freed one: the source module (another) stays
    ld.modules_source = other.index
    ld.modules_typein = m.index
    LK.empty_module(gd, ld, m.name, m.index)
    @test ld.modules_source == other.index && ld.modules_typein == user.index

    # neither is the freed one: nothing moves
    ld.modules_source = other.index
    ld.modules_typein = other.index
    LK.empty_module(gd, ld, m.name, m.index)
    @test ld.modules_source == other.index && ld.modules_typein == other.index

    # the key is not read (upstream: `(void)key`): any key gives the same answer
    ld.modules_source = m.index
    ld.modules_typein = m.index
    LK.empty_module(gd, ld, UInt64(0), m.index)
    @test ld.modules_source == user.index && ld.modules_typein == user.index

    # the module record stays in the table (DIVERGES: Julia owns the memory); the entry's value is the index
    @test gd.modules[m.index] === m
    @test LK.isCurrentModule(gd.modules, _rs("s5_gone")) === m

    # the module whose index is the value is the one freed: `other` freed leaves `m` alone
    ld.modules_source = m.index
    ld.modules_typein = m.index
    LK.empty_module(gd, ld, other.name, other.index)
    @test ld.modules_source == m.index && ld.modules_typein == m.index
end

@testset "the eight predicate rows stand in PL_predicates_from_module, with pl-modul.c's arities and flags" begin
    # (name, arity, PL_FA_TRANSPARENT in the C's PRED_IMPL flags) at the pin: lines 1094, 1101, 1113, 1120, 1376, 1826, 1812, 1575
    rows = [
        ("\$current_typein_module", 1, false), ("\$set_typein_module", 1, false),
        ("\$current_source_module", 1, false), ("\$set_source_module", 1, false),
        ("\$declare_module", 6, false), ("\$destroy_module", 1, false),
        ("\$import", 2, true), ("\$undefined_export", 2, false)
    ]
    byname = Dict((e.predicate_name, e.arity) => e for e in LK.PL_predicates_from_module)
    for (name, arity, transparent) in rows
        e = get(byname, (name, arity), nothing)
        @test e !== nothing
        e === nothing && continue
        @test (e.flags & LK.PL_FA_TRANSPARENT != 0) == transparent
        @test e.flags & LK.PL_FA_NONDETERMINISTIC == 0
    end
end
