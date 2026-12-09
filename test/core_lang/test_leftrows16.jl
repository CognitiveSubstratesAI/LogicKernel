# ORIGINAL: white-box rows of the pl-modul.c and pl-init.c functions LEFTROWS16 ported (cleanupModules with empty_module and
# unallocModuleSymbol; PL_set_resource_db_mem, findRelHome, getVarFromStream, loadStateOptions) on an unbooted database — no swipl-devel
# counterpart: swipl cannot be asked for a C call (the static helpers, the embedding API), so the rows call the Julia function directly.
# test/core_lang/test_leftrows16.jl — the expected values are written from src/pl-modul.c and src/pl-init.c at the pin 18168e62 (a
# comment per row names the line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS16.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the module table and the atoms ride the term layer: src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L16 = lk_term_type(Union{Int64, Float64, String})
_l16s(x) = lk_sym(_L16, Symbol(x))

"A fresh engine without a boot: `(gd, ld)`."
function _l16_engine()
    gd = LK.setupProlog(_L16)
    ld = LK.PL_local_data{_L16}(gd)
    return gd, ld
end

@testset "unallocModuleSymbol and empty_module (pl-modul.c:298, :447): the source and typein modules go back to user" begin
    gd, ld = _l16_engine()
    user = LK.MODULE_user(gd)
    a = LK.lookupModule(gd, _l16s("lr16_a"))
    b = LK.lookupModule(gd, _l16s("lr16_b"))
    @test a.index != user.index && b.index != user.index && a.index != b.index

    # unallocModule(val2ptr(value)): LD->modules.source == m and typein == m become MODULE_user; another module is left alone
    ld.modules_source = a.index
    ld.modules_typein = b.index
    LK.unallocModuleSymbol(gd, ld, a)
    @test ld.modules_source == user.index           # source was a
    @test ld.modules_typein == b.index              # typein was b: not touched

    # the same for the typein module, through empty_module (the hook cleanupModules installs)
    ld.modules_source = b.index
    ld.modules_typein = a.index
    LK.empty_module(gd, ld, a)
    @test ld.modules_source == b.index
    @test ld.modules_typein == user.index

    # neither hook takes the module out of the table: that is destroyHTableWP's, upstream, and cleanupModules!'s here
    @test LK.isCurrentModule(gd.modules, _l16s("lr16_a")) === a
end

@testset "cleanupModules (pl-modul.c:461): the table is emptied and every module freed" begin
    gd, ld = _l16_engine()
    user = LK.MODULE_user(gd)
    a = LK.lookupModule(gd, _l16s("lr16_c"))
    @test length(gd.modules.modules) >= 3           # system, user and the new one
    @test !isempty(gd.modules.names)

    ld.modules_source = a.index
    ld.modules_typein = a.index
    LK.cleanupModules!(gd, ld)

    @test isempty(gd.modules.modules)               # GD->tables.modules = NULL: the table is destroyed
    @test isempty(gd.modules.names)
    @test LK.isCurrentModule(gd.modules, _l16s("lr16_c")) === nothing
    @test LK.isCurrentModule(gd.modules, _l16s("user")) === nothing
    @test ld.modules_source == user.index           # unallocModule(a) went on the way
    @test ld.modules_typein == user.index

    # `if ( (t=GD->tables.modules) )`: a second call has no table and does nothing
    LK.cleanupModules!(gd, ld)
    @test isempty(gd.modules.modules)
    @test ld.modules_source == user.index

    # `system` is a module of the table too: a source module that names it is reset as well
    gd2, ld2 = _l16_engine()
    user2 = LK.MODULE_user(gd2)
    ld2.modules_source = LK.MODULE_system(gd2).index
    ld2.modules_typein = user2.index
    LK.cleanupModules!(gd2, ld2)
    @test ld2.modules_source == user2.index
    @test isempty(gd2.modules.modules)
end
