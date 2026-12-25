# ORIGINAL: TAIL5's rows — `freeFlagSymbol` of swipl-devel 18168e629eab (the pin), src/pl-flag.c:62-68, the `free_symbol` hook of the flag
# table that `initFlags` (pl-flag.c:71-75) installs and `destroyHTableWP` (via `cleanupFlags`, 78-85) calls on every entry. The expected values
# are the C at the pin, hand-written: the hook is a file-local static no predicate reaches, so swipl 10.1.20 cannot be asked about it from Prolog.
# test/core_lang/test_tail5.jl — on every term type:
#   * `freeFlagSymbol(name, flag)` is `freeFlagValue(f); freeHeap(f)`: it returns nothing, leaves the flag's three value fields and its type
#     as they were (an atom, an integer, a float flag), and does not read the key (`name`), nor remove the entry from the table
#     (the removal is `destroyHTableWP`'s own);
#   * the DIVERGES at src/pl-flag.jl:20-26 (the table is a `Dict`, with no `free_symbol` slot; the Julia `Table` has the field): the table of
#     the database is no `Table`, and `Table` has the field the C installs, so `cleanupFlags` has to call the hook itself;
#   * `cleanupFlags` reaches every entry (the hook is called per flag, `destroyHTableWP`'s loop) and leaves the flag records as the hook leaves
#     them, and the table empty; on an empty table, and twice, it is the same.
# Mutation-tested by tools/mutants/TAIL5.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the flag table (src/pl-flag.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# one flag of each type in a fresh database's table: `(gd, fa, fi, ff)`; keys are plain words (the key of a flag is any `word`)
function _t5_flags()
    gd = LK.PL_global_data{_T5}()
    fa = LK.flag{_T5}(UInt64(0x1001), LK.FLG_ATOM, lk_sym(_T5, :tail5), Int64(0), 0.0)
    fi = LK.flag{_T5}(UInt64(0x1002), LK.FLG_INTEGER, lk_sym(_T5, :none), Int64(42), 0.0)
    ff = LK.flag{_T5}(UInt64(0x1003), LK.FLG_FLOAT, lk_sym(_T5, :none), Int64(0), 2.5)
    for f in (fa, fi, ff)
        gd.flags_table[f.key] = f
    end
    return gd, fa, fi, ff
end

@testset "freeFlagSymbol (pl-flag.c:62-68): freeFlagValue, then the record; nothing the kernel holds is altered" begin
    # UNVERIFIED on the kernel: gate decides
    gd, fa, fi, ff = _t5_flags()
    n0 = length(gd.flags_table)
    @test n0 >= 3
    # an atom flag: `freeFlagValue` would `PL_unregister_atom` (the kernel has no atom GC), so the flag reads as before
    @test LK.freeFlagSymbol(fa.key, fa) === nothing
    @test fa.key == 0x1001 && fa.type == LK.FLG_ATOM &&
        sym_key(fa.a) == sym_key(lk_sym(_T5, :tail5))
    @test fa.i == 0 && fa.f == 0.0
    # an integer flag and a float flag: no field is cleared (the C frees the record, not the value, in the numeric arms)
    @test LK.freeFlagSymbol(fi.key, fi) === nothing
    @test fi.key == 0x1002 && fi.type == LK.FLG_INTEGER && fi.i == 42 && fi.f == 0.0
    @test LK.freeFlagSymbol(ff.key, ff) === nothing
    @test ff.key == 0x1003 && ff.type == LK.FLG_FLOAT && ff.f == 2.5 && ff.i == 0
    # `name` is `(void)`: any key gives the same answer and the same flag
    @test LK.freeFlagSymbol(UInt64(0), fi) === nothing
    @test LK.freeFlagSymbol(typemax(UInt64), fi) === nothing
    @test fi.key == 0x1002 && fi.type == LK.FLG_INTEGER && fi.i == 42
    # the hook does not delete: `destroyHTableWP` clears the table, the hook only frees an entry
    @test length(gd.flags_table) == n0
    @test gd.flags_table[0x1001] === fa && gd.flags_table[0x1002] === fi &&
        gd.flags_table[0x1003] === ff
end

@testset "freeFlagSymbol: the DIVERGES (a Dict has no free_symbol slot, the Julia Table has one)" begin
    # UNVERIFIED on the kernel: gate decides
    gd = LK.PL_global_data{_T5}()
    @test gd.flags_table isa Dict
    @test !(gd.flags_table isa LK.Table)
    @test :free_symbol in fieldnames(LK.Table)                      # `t->free_symbol`, the member the C sets in `initFlags`
    # the method takes the key and the flag, as `void (*)(table_key_t, table_value_t)` does (the value a `flag`)
    @test hasmethod(LK.freeFlagSymbol, Tuple{UInt64, LK.flag{_T5}})
    @test !hasmethod(LK.freeFlagSymbol, Tuple{LK.flag{_T5}})
end

@testset "cleanupFlags (pl-flag.c:78-85) reaches every flag through freeFlagSymbol and empties the table" begin
    # UNVERIFIED on the kernel: gate decides
    gd, fa, fi, ff = _t5_flags()
    @test length(gd.flags_table) >= 3
    @test LK.cleanupFlags(gd) === nothing
    @test isempty(gd.flags_table)                                   # GD->flags.table = NULL: an empty table
    # the records were freed by the hook, which leaves them as they were (the GC frees them): the three still read
    @test fa.type == LK.FLG_ATOM && sym_key(fa.a) == sym_key(lk_sym(_T5, :tail5))
    @test fi.type == LK.FLG_INTEGER && fi.i == 42
    @test ff.type == LK.FLG_FLOAT && ff.f == 2.5
    # an empty table, and a second call: the same
    @test LK.cleanupFlags(gd) === nothing
    @test isempty(gd.flags_table)
    # and the table is usable again: a flag put in is cleaned up by the next call
    gd.flags_table[fi.key] = fi
    @test length(gd.flags_table) == 1
    @test LK.cleanupFlags(gd) === nothing
    @test isempty(gd.flags_table)
    @test LK.initFlags(gd) === nothing                              # initFlags leaves the table empty (pl-flag.c:71-75)
    @test isempty(gd.flags_table)
end
