# ORIGINAL: white-box rows of the MODULE's lingering list STRUCT-D added (`module_t.lingering`, pl-incl.h:2252 `ListCell lingering`; pl-proc.c
# lingerDefinition :174 and unallocDefinition :280; pl-modul.c freeLingeringDefinitions :337 and unallocModule :372; the producers pl-modul.c
# import :1718 and fixExportModule :1646, pl-proc.c abolishProcedure :1544 and autoImport :3105-3125, pl-index.c lingerClauseListRef :1379) —
# no swipl-devel counterpart: swipl cannot be asked for a C struct member or a static C function, so the rows read `m.lingering` of the Julia
# module and call the Julia functions directly (the consulted rows are the programs of test_export_import_swipl.jl's i15 and i16).
# test/core_lang/test_struct_d.jl — the expected values are written from src/pl-proc.c (lingerDefinition: a new cell at the HEAD of
# `def->module`'s list; autoImport: `threads_created - threads_finished == 1` unallocates, else lingers), src/pl-modul.c (import: the
# `unshareDefinition(odef) > 0` branch fixes up, else lingers; freeLingeringDefinitions: every definition unallocated) and src/pl-index.c
# (gcClauseBucket: only a LIST reference is `lingerClauseListRef`d) at the pin 18168e62 / af9e2e7e, never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/STRUCTD.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — modules, definitions and consulted programs ride the term layer: src/pl-incl.jl, src/pl-proc.jl, src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sds(x) = lk_sym(_SD, Symbol(x))

"The cells of the module's lingering list (the definitions), head first."
function _sd_defs(m)
    out = Any[]
    c = m.lingering
    while c !== nothing
        push!(out, c.value)
        c = c.next
    end
    return out
end

"A fresh booted database `(gd, ld)` (the template's copy, as test_export_import_swipl.jl's `_mx_kernel`)."
function _sd_engine()
    gd = LK.PL_global_data{_SD}()
    ld = LK.PL_local_data{_SD}(gd)
    return gd, ld
end

"A module `name` of `gd` (created if needed) and the definition of its procedure `p/1` (undefined, shared 1): `(m, def)`."
function _sd_mdef(gd, mname::String, p::String="p")
    m = LK.lookupModule(gd, _sds(mname))
    return m, LK.lookupProcedure(_sds(p), 1, m).definition
end

"Linger ONE object on the definition's own list in generation `g` (kind: a `LINGER_*` number)."
function _sd_own_linger!(gd, def, g::Integer)
    @atomic gd._generation = UInt64(g)
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_CI, UInt64[g])
    return nothing
end

@testset "module_t.lingering: the member, at upstream's place, NULL in a new module" begin
    gd, _ = _sd_engine()
    names = collect(fieldnames(LK.module_t{_SD}))
    i = findfirst(==(:lingering), names)
    @test i !== nothing
    if i !== nothing
        @test names[i - 1] == :supers                  # pl-incl.h:2251-2253: `supers`, `lingering`, `code_size`
        @test names[i + 1] == :code_size
    end
    # pl-incl.h:2310-2337 (11.1.0): the five members at the end of the C's record, and 22 more here
    @test all(
        in(names), (:last_modified, :source_refs, :gc_flags, :gc_references, :definitions)
    )
    @test fieldcount(LK.module_t{_SD}) == 27
    @test fieldtype(LK.module_t{_SD}, :lingering) ==
        Union{Nothing, LK.list_cell{LK.definition{_SD}}}
    @test fieldnames(LK.list_cell{Int}) == (:value, :next)  # pl-incl.h:2234-2237
    m, _ = _sd_mdef(gd, "sd_new")
    @test m.lingering === nothing                      # a new module: no lingering definitions
end

@testset "lingerDefinition: a new cell at the head of the definition's OWN module" begin
    gd, _ = _sd_engine()
    ma, d1 = _sd_mdef(gd, "sd_la", "p")
    _, d2 = _sd_mdef(gd, "sd_la", "q")
    mb, d3 = _sd_mdef(gd, "sd_lb", "p")
    LK.lingerDefinition(gd, d1)
    @test _sd_defs(ma) == Any[d1]
    @test ma.lingering.next === nothing                # c->next = o (NULL)
    LK.lingerDefinition(gd, d2)
    ds = _sd_defs(ma)
    @test length(ds) == 2 && ds[1] === d2 && ds[2] === d1      # c->next = o; m->lingering = c: the newest first
    @test mb.lingering === nothing                     # `def->module`'s list only
    LK.lingerDefinition(gd, d3)
    @test _sd_defs(mb) == Any[d3] && length(_sd_defs(ma)) == 2
    @test d1.lingering === nothing                     # the definition's own list is another member
end

@testset "unallocDefinition!: the listeners, the supervisor and the own lingering list go" begin
    gd, _ = _sd_engine()
    m, def = _sd_mdef(gd, "sd_ua")
    def.codes = LK.code[LK.I_EXIT]                     # a private (non-shared) supervisor block
    _sd_own_linger!(gd, def, 3)
    _sd_own_linger!(gd, def, 5)
    def.events = LK.event_list{_SD, LK.definition{_SD}}()      # an (empty) listener list
    @test def.codes !== def.code_data.virgin
    @test def.lingering !== nothing
    @test def.events !== nothing
    LK.unallocDefinition!(gd, def)
    @test def.codes === def.code_data.virgin           # freeCodesDefinition(def, false)
    @test def.lingering === nothing                    # free_lingering(&def->lingering, GEN_MAX): both cells (generation < GEN_MAX)
    @test def.events === nothing                       # destroy_event_list
    @test m.lingering === nothing                      # not a module operation
    # a cell lingered IN GEN_MAX is not below GEN_MAX: it stays (free_lingering's rule: `c->generation < generation` goes)
    _, def2 = _sd_mdef(gd, "sd_ua", "q")
    _sd_own_linger!(gd, def2, LK.GEN_MAX)
    _sd_own_linger!(gd, def2, 7)                       # and one below it, at the head: goes
    LK.unallocDefinition!(gd, def2)
    @test def2.lingering !== nothing
    @test def2.lingering.generation == LK.GEN_MAX
    @test def2.lingering.next === nothing
    # freeCodesDefinition(def, FALSE) lingers nothing: with do_linger the private block would be a cell in generation GEN_MAX, which stays
    _, def3 = _sd_mdef(gd, "sd_ua", "r")
    def3.codes = LK.code[LK.I_EXIT]
    @atomic gd._generation = LK.GEN_MAX
    LK.unallocDefinition!(gd, def3)
    @test def3.codes === def3.code_data.virgin
    @test def3.lingering === nothing
end

@testset "freeLingeringDefinitions, unallocModule: every lingering definition is unallocated and the list dropped" begin
    gd, ld = _sd_engine()
    m, d1 = _sd_mdef(gd, "sd_fl", "p")
    _, d2 = _sd_mdef(gd, "sd_fl", "q")
    _, d3 = _sd_mdef(gd, "sd_fl", "r")
    for d in (d1, d2, d3)
        d.codes = LK.code[LK.I_EXIT]
        _sd_own_linger!(gd, d, 2)
        LK.lingerDefinition(gd, d)
    end
    @test length(_sd_defs(m)) == 3
    LK.freeLingeringDefinitions(gd, m.lingering)       # for(; c; c=n) unallocDefinition(c->value)
    for d in (d1, d2, d3)
        @test d.codes === d.code_data.virgin
        @test d.lingering === nothing
    end
    @test length(_sd_defs(m)) == 3                     # the caller drops the list: this function alone does not
    LK.freeLingeringDefinitions(gd, nothing)           # an empty list: nothing to do
    # unallocModule: the list is freed and dropped, the source/typein modules still go back to user
    for d in (d1, d2, d3)
        d.codes = LK.code[LK.I_EXIT]
    end
    ld.modules_source = m.index
    LK.unallocModule(gd, ld, m)
    @test m.lingering === nothing
    for d in (d1, d2, d3)
        @test d.codes === d.code_data.virgin           # freed again through the module
    end
    @test ld.modules_source == LK.MODULE_user(gd).index
    # a module without a list: its own procedure is destroyed with the procedure table (its hook, unallocProcedureSymbol)
    m2, d4 = _sd_mdef(gd, "sd_fl2")
    d4.codes = LK.code[LK.I_EXIT]
    LK.unallocModule(gd, ld, m2)
    @test m2.lingering === nothing && isempty(m2.procedures)
    @test d4.codes === d4.code_data.virgin && d4.module_ == 0 &&
        (d4.flags & LK.P_ERASED) != 0
end

const _SD_PL = """
:- assertz(sdq:qq(42)).
:- assertz(sdq:rr(5)).
:- catch(sdx:qq(_), error(_, _), true).
:- sdz:import(sdx:qq/1).
:- sdx:import(sdq:qq/1).
:- catch(sdy:rr(_), error(_, _), true).
:- sdy:import(sdq:rr/1).
:- sdy:import(sdq:rr/1).
"""

@testset "import (pl-modul.c:1718) and fixExportModule (:1646): the definition nothing shares any more lingers" begin
    f = tempname() * ".pl"
    write(f, _SD_PL)
    gd, ld = _sd_engine()
    st, _ = LK.load_file!(gd, ld, f)
    rm(f)
    @test st === :ok
    smod(n) = LK.isCurrentModule(gd.modules, _sds(n))
    pdef(m, n) = LK.isCurrentProcedure(LK.sym_key(_sds(n)), 1, smod(m)).definition
    # i15: mfx's own (undefined) qq/1 definition X was shared by mfx and by mfz's import; mfx imports sdq's: X is shared by mfz only,
    # `import` fixes up (fixExport): mfz's procedure is re-pointed and X reaches 0 in fixExportModule, where it lingers: X.module = sdx
    ds = _sd_defs(smod("sdx"))
    @test length(ds) == 1
    if length(ds) == 1
        X = ds[1]
        @test X.shared == 0
        @test X.module_ == smod("sdx").index
        @test X !== pdef("sdq", "qq") && X !== pdef("sdx", "qq") && X !== pdef("sdz", "qq")
        @test pdef("sdz", "qq") === pdef("sdq", "qq")       # re-pointed (MOD5a rows i15)
    end
    @test smod("sdz").lingering === nothing                  # the module of a definition, not the module that was re-pointed
    @test smod("sdq").lingering === nothing
    # i16: sdy's own undefined rr/1 definition is shared by sdy only; the first import replaces it: `unshareDefinition(odef) == 0`: lingers;
    # the second import is `already done` and lingers nothing
    ds = _sd_defs(smod("sdy"))
    @test length(ds) == 1
    if length(ds) == 1
        @test ds[1].shared == 0
        @test ds[1].module_ == smod("sdy").index
        @test ds[1] !== pdef("sdy", "rr")
    end
    @test pdef("sdy", "rr") === pdef("sdq", "rr")
end

@testset "fixExportModule: a definition another procedure still shares does not linger" begin
    gd, _ = _sd_engine()
    mz, old = _sd_mdef(gd, "sd_fz", "p")
    mq, new = _sd_mdef(gd, "sd_fq", "p")
    mo = LK.lookupModule(gd, _sds("sd_fo"))
    po = LK.lookupProcedure(_sds("p"), 1, mo)
    po.definition = old                                     # a second sharer (mo imports mz:p/1)
    LK.shareDefinition(old)
    @test old.shared == 2
    LK.fixExportModule(gd, mz, old, new)                    # mz's procedure follows: 2 -> 1
    @test old.shared == 1
    @test new.shared == 2
    @test mz.lingering === nothing                          # the last sharer is not gone yet
    LK.fixExportModule(gd, mo, old, new)                    # and mo's: 1 -> 0
    @test old.shared == 0
    @test _sd_defs(mz) == Any[old]                          # lingered on its OWN module (old.module_ == mz), not on mo
    @test mo.lingering === nothing
    @test new.shared == 3
end

@testset "abolishProcedure! of an imported link: the old definition lingers when nothing shares it" begin
    gd, ld = _sd_engine()
    ma, da = _sd_mdef(gd, "sd_aa", "p")
    mb, _ = _sd_mdef(gd, "sd_ab", "p")
    pb = LK.lookupProcedure(_sds("p"), 1, mb)
    pb.definition = da                                      # mb imports ma:p/1 (and ma's own procedure shares it too)
    LK.shareDefinition(da)
    @test da.shared == 2
    @test LK.abolishProcedure!(gd, ld, pb, mb)
    @test da.shared == 1
    @test ma.lingering === nothing && mb.lingering === nothing   # still shared by ma's procedure: no linger
    @test pb.definition !== da && pb.definition.module_ == mb.index
    # now a link nobody else shares: the count reaches 0
    mc, _ = _sd_mdef(gd, "sd_ac", "p")
    pc = LK.lookupProcedure(_sds("p"), 1, mc)
    pc.definition = da                                      # (da.shared stays 1: only pc counts)
    @test LK.abolishProcedure!(gd, ld, pc, mc)
    @test da.shared == 0
    @test _sd_defs(ma) == Any[da]                           # on da's module, ma
    @test mc.lingering === nothing
end

@testset "autoImport (pl-proc.c:3105): alone the replaced definition is unallocated, with a second thread it lingers" begin
    f = tempname() * ".pl"
    write(f, ":- assertz(sdzz(11)).\n")
    gd, ld = _sd_engine()
    st, _ = LK.load_file!(gd, ld, f)
    rm(f)
    @test st === :ok
    # one thread (the main thread: created 1, finished 0): `unregisterDirtyDefinition; unallocDefinition`
    @test gd.statistics_threads_created - gd.statistics_threads_finished == 1
    sda, odef1 = _sd_mdef(gd, "sd_ia", "sdzz")
    odef1.codes = LK.code[LK.I_EXIT]
    _sd_own_linger!(gd, odef1, 4)
    LK.registerDirtyDefinition!(gd, odef1)
    @test haskey(gd.procedures_dirty, odef1)
    def = LK.autoImport(gd, _sds("sdzz"), 1, sda)
    @test def ===
        LK.isCurrentProcedure(LK.sym_key(_sds("sdzz")), 1, LK.MODULE_user(gd)).definition
    @test LK.isCurrentProcedure(LK.sym_key(_sds("sdzz")), 1, sda).definition === def
    @test odef1.shared == 0
    @test sda.lingering === nothing                         # not lingered: unallocated
    @test odef1.codes === odef1.code_data.virgin            # unallocDefinition: freeCodesDefinition
    @test odef1.lingering === nothing                       # unallocDefinition: free_lingering(GEN_MAX)
    @test !haskey(gd.procedures_dirty, odef1)               # unregisterDirtyDefinition
    # a second thread exists: the definition may still run there, it lingers on its module
    gd.statistics_threads_created = 2
    sdb, odef2 = _sd_mdef(gd, "sd_ib", "sdzz")
    odef2.codes = LK.code[LK.I_EXIT]
    _sd_own_linger!(gd, odef2, 4)
    LK.registerDirtyDefinition!(gd, odef2)
    LK.autoImport(gd, _sds("sdzz"), 1, sdb)
    @test odef2.shared == 0
    @test _sd_defs(sdb) == Any[odef2]                       # lingerDefinition(odef)
    @test odef2.codes !== odef2.code_data.virgin            # not unallocated
    @test odef2.lingering !== nothing
    @test haskey(gd.procedures_dirty, odef2)                # not unregistered either
    # a replaced definition another procedure still shares neither lingers nor is unallocated
    sdc, odef3 = _sd_mdef(gd, "sd_ic", "sdzz")
    pshare = LK.lookupProcedure(_sds("sdzz"), 1, LK.lookupModule(gd, _sds("sd_id")))
    pshare.definition = odef3
    LK.shareDefinition(odef3)
    LK.autoImport(gd, _sds("sdzz"), 1, sdc)
    @test odef3.shared == 1
    @test sdc.lingering === nothing
end

@testset "gcClauseBucket!: an unlinked clause-LIST reference lingers on the definition (pl-index.c:1379)" begin
    gd, _ = _sd_engine()
    _, def = _sd_mdef(gd, "sd_gb")
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)                                      # DDI_MARKING
    cl = LK.ClauseList{_SD}()
    cl.erased_clauses = 1                                   # a list that is erased and holds nothing: it is unlinked
    ref = LK.ClauseRef{_SD}(nothing, UInt64(5), nothing, cl)
    ch = LK.ClauseBucket{_SD}()
    ch.head = ref
    ch.tail = ref
    ch.dirty = UInt32(1)
    @atomic gd._generation = UInt64(9)
    n = LK.gcClauseBucket!(gd, def, ch, ch.dirty, true, ddi, UInt64(100))
    @test n == 1                                            # a key != 0: counted
    @test ch.head === nothing && ch.tail === nothing
    c = def.lingering
    @test c !== nothing
    if c !== nothing
        @test c.unalloc == LK.LINGER_VFREE_CLAUSE_LIST_REF
        @test c.object === ref                              # held until it is freed (S13HOLD4)
        @test c.generation == 9
        @test c.next === nothing
    end
    # the tests' gd-less cleanDefinition!: `gd` is nothing, no cell
    _, def2 = _sd_mdef(gd, "sd_gb", "q")
    ddi2 = LK.ddi_new(def2)
    LK.ddi_reset!(ddi2)
    cl2 = LK.ClauseList{_SD}()
    cl2.erased_clauses = 1
    ref2 = LK.ClauseRef{_SD}(nothing, UInt64(5), nothing, cl2)
    ch2 = LK.ClauseBucket{_SD}()
    ch2.head = ref2
    ch2.tail = ref2
    ch2.dirty = UInt32(1)
    @test LK.gcClauseBucket!(nothing, def2, ch2, ch2.dirty, true, ddi2, UInt64(100)) == 1
    @test ch2.head === nothing
    @test def2.lingering === nothing
end
