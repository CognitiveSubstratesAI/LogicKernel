# ORIGINAL: PROF1's third piece: pl-prof.c `free_relatives`, `prof_release_def` and the module reference that `profCall` takes and
# `freeProfileNode` gives back (swipl-devel 18168e629eab). The module reference count of a temporary module is not readable from Prolog
# in swipl 10.1.20 (`acquireModulePtr` and the profile type's `release` are C internals), so the expected values are hand-written from the
# C: pl-prof.c:1118-1125 `free_relatives`, 1345-1350 `prof_release_def`, 1727-1734 `profCall` (`acquireModulePtr(def->module)` after the
# `P_NOPROFILE` test), 1917-1934 `freeProfileNode` (the `release` of each CHILD, `n->type && n->type->release`, before it is freed) and
# 1938-1951 `freeProfileData` (the roots are freed with no release), with pl-modul.c `releaseModule` (only the references of a
# module that is not permanent are counted, and the last one frees nothing: SYNC: 11.1.0 77c3148da).
# test/core_lang/test_prof1_release_swipl.jl, on every term type:
#   * `free_relatives`: a chain of references is emptied, an empty one stays empty;
#   * `prof_release_def`: one reference of a module that is not permanent is given back, a permanent module keeps its count, the last
#     reference leaves the module, and the typein and source modules, as they are;
#   * `profCall`: takes a reference on a temporary module for EVERY call (a new node, the same node again, recursion), none for a
#     `P_NOPROFILE` definition, none for a module that is not temporary;
#   * `freeProfileData`/`freeProfileNode`: the children of a freed node are released, the root is not (as upstream), a child of another
#     profile type or with no handle is skipped, and the last reference of a destroyed child frees it.
# Mutation-tested by tools/mutants/PROF1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database and local data."
function _r1env(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"A temporary module `name` of `gd` holding `refs` references, and its definition of `p/1`."
function _r1tmp!(
    ::Type{T}, gd::LK.PL_global_data{T}, name::String, refs::Int
)::Tuple{LK.module_t{T}, LK.Definition{T}} where {T}
    m = LK.lookupModule(gd, lk_sym(T, Symbol(name)))
    m.class = lk_sym(T, :temporary)
    @atomic m.gc_flags |= LK.MG_TEMPORARY               # as set_module/1 with gc_code = module: pinned, its references counted
    @atomic m.gc_references = UInt32(refs)
    return m, LK.lookupProcedure(lk_sym(T, :p), 1, m).definition
end

"A reference of kind `kind` with every number 0, for a chain."
_r1ref(::Type{T}, kind::Int) where {T} =
    LK.prof_ref{T}(
        kind, nothing, LK.PROF_TYPE_DEFAULT, 0, 0, 0, LK.prof_mem(), LK.prof_mem(), 0, 0, 0
    )

@testset "PROF1: free_relatives empties the chain of callers or callees" begin
    T = _R1
    chain = [
        _r1ref(T, LK.PROF_REF_SPONTANEOUS), _r1ref(T, LK.PROF_REF_RECURSIVE),
        _r1ref(T, LK.PROF_REF_SPONTANEOUS)
    ]
    @test length(chain) == 3
    @test LK.free_relatives(chain) === nothing
    @test isempty(chain)
    # an empty chain stays empty
    @test LK.free_relatives(chain) === nothing && isempty(chain)
    # the two chains of a summary are freed one at a time
    s = LK.node_sum{T}()
    push!(s.callers, _r1ref(T, LK.PROF_REF_SPONTANEOUS))
    push!(s.callees, _r1ref(T, LK.PROF_REF_RECURSIVE))
    LK.free_relatives(s.callers)
    @test isempty(s.callers) && length(s.callees) == 1
    LK.free_relatives(s.callees)
    @test isempty(s.callees)
end

@testset "PROF1: prof_release_def gives one reference of a temporary module back" begin
    T = _R1
    gd, ld = _r1env(T)
    m, def = _r1tmp!(T, gd, "pr1_tmp", 2)
    @test def.module_ == m.index
    @test LK.prof_release_def(gd, ld, def) === nothing
    @test (@atomic m.gc_references) == 1
    # the last reference of a module that is not destroyed: nothing is freed
    ld.modules_typein = m.index
    LK.prof_release_def(gd, ld, def)
    @test (@atomic m.gc_references) == 0 && ld.modules_typein == m.index
    # a permanent module (pinned, not MG_TEMPORARY) keeps its count (pl-modul.c isPermanentModule)
    um = LK.MODULE_user(gd)
    udef = LK.lookupProcedure(lk_sym(T, :pu), 1, um).definition
    @atomic um.gc_references = UInt32(3)
    LK.prof_release_def(gd, ld, udef)
    @test (@atomic um.gc_references) == 3
    # the last reference of a module '$destroy_module'/1 let go frees nothing (SYNC: 11.1.0 77c3148da): the module, its typein and source
    # places stay until collectVolatileModules finds it empty and unreferenced (pl-modul.c releaseModule)
    d, ddef = _r1tmp!(T, gd, "pr1_destroyed", 2)
    @atomic d.gc_flags &= ~(LK.MG_PINNED | LK.MG_TEMPORARY)     # as destroyTemporaryModule
    ld.modules_typein = d.index
    ld.modules_source = d.index
    LK.prof_release_def(gd, ld, ddef)                       # 2 -> 1: still referenced
    @test (@atomic d.gc_references) == 1 && ld.modules_typein == d.index &&
        ld.modules_source == d.index
    LK.prof_release_def(gd, ld, ddef)                       # 1 -> 0
    @test (@atomic d.gc_references) == 0
    @test ld.modules_typein == d.index && ld.modules_source == d.index
    @test LK.findModule(gd.modules, d.atom) === d &&
        (@atomic d.gc_flags) & LK.MG_DESTROY == 0
end

@testset "PROF1: profCall takes a reference on the module of the definition" begin
    T = _R1
    gd, ld = _r1env(T)
    m, def = _r1tmp!(T, gd, "pr1_call", 0)
    @test LK.profCall(ld, def) == 1 && (@atomic m.gc_references) == 1 &&
        ld.profile.nodes == 1
    # the same definition again: the node is found again (recursion), and the reference is taken all the same (C takes it first)
    @test LK.profCall(ld, def) == 1 && (@atomic m.gc_references) == 2 &&
        ld.profile.nodes == 1
    @test LK.prof_node_at(ld, 1).recur == 1
    # another temporary module: a child node, its own count
    m2, def2 = _r1tmp!(T, gd, "pr1_call2", 0)
    @test LK.profCall(ld, def2) == 2 && (@atomic m2.gc_references) == 1 &&
        (@atomic m.gc_references) == 2
    # a definition of a module that is not temporary: no count (the user module is of class user)
    um = LK.MODULE_user(gd)
    udef = LK.lookupProcedure(lk_sym(T, :pcu), 1, um).definition
    @test LK.profCall(ld, udef) == 3 && (@atomic um.gc_references) == 0
end

@testset "PROF1: profCall of a P_NOPROFILE definition returns the current node and takes no reference" begin
    T = _R1
    gd, ld = _r1env(T)
    m, def = _r1tmp!(T, gd, "pr1_nop", 0)
    def.flags |= LK.P_NOPROFILE
    @test ld.profile.current == 0
    @test LK.profCall(ld, def) == 0 && (@atomic m.gc_references) == 0 &&
        ld.profile.nodes == 0
    m2, def2 = _r1tmp!(T, gd, "pr1_nop2", 0)
    @test LK.profCall(ld, def2) == 1 && (@atomic m2.gc_references) == 1
    # with a current node the same definition returns it, still without a reference
    @test LK.profCall(ld, def) == 1 && (@atomic m.gc_references) == 0 &&
        ld.profile.nodes == 1
end

@testset "PROF1: freeProfileData releases the children of every freed node and not the root" begin
    T = _R1
    gd, ld = _r1env(T)
    mr, dr = _r1tmp!(T, gd, "pr1_root", 0)
    mc, dc = _r1tmp!(T, gd, "pr1_child", 0)
    mg, dg = _r1tmp!(T, gd, "pr1_grand", 0)
    @test (LK.profCall(ld, dr), LK.profCall(ld, dc), LK.profCall(ld, dg)) == (1, 2, 3)
    @test (
        (@atomic mr.gc_references), (@atomic mc.gc_references), (@atomic mg.gc_references)
    ) == (1, 1, 1)
    @test LK.prof_node_at(ld, 2).parent == 1 && LK.prof_node_at(ld, 3).parent == 2
    @test LK.freeProfileData(ld) === nothing
    @test ld.profile.nodes == 0 && ld.profile.roots == 0
    # the child and the grandchild gave their references back; the root's stays, as upstream's (freeProfileData frees a root with no release)
    @test (
        (@atomic mr.gc_references), (@atomic mc.gc_references), (@atomic mg.gc_references)
    ) == (1, 0, 0)
    # resetProfiler frees the same way
    gd, ld = _r1env(T)
    mr, dr = _r1tmp!(T, gd, "pr1_root", 0)
    mc, dc = _r1tmp!(T, gd, "pr1_child", 0)
    LK.profCall(ld, dr)
    LK.profCall(ld, dc)
    @test ((@atomic mr.gc_references), (@atomic mc.gc_references)) == (1, 1)
    @test LK.resetProfiler(ld) === true
    @test ((@atomic mr.gc_references), (@atomic mc.gc_references)) == (1, 0)
end

@testset "PROF1: freeProfileNode: siblings are each released once; a child of another type or with no handle is skipped" begin
    T = _R1
    gd, ld = _r1env(T)
    root = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    ma, da = _r1tmp!(T, gd, "pr1_sib_a", 1)
    mb, db = _r1tmp!(T, gd, "pr1_sib_b", 1)
    mn, dn = _r1tmp!(T, gd, "pr1_sib_none", 1)
    a = LK.new_call_node!(ld, da, LK.PROF_TYPE_DEFAULT)
    b = LK.new_call_node!(ld, db, LK.PROF_TYPE_DEFAULT)
    c = LK.new_call_node!(ld, dn, 0)                        # no profile type: `n->type` is NULL, nothing to release
    d = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)    # no handle (ORIGINAL helper's node): skipped
    # the sibling chain of the root: a -> b -> c -> d, as `prof_call` links them (`next`)
    LK.prof_node_at(ld, root).siblings = a
    LK.prof_node_at(ld, a).next = b
    LK.prof_node_at(ld, b).next = c
    LK.prof_node_at(ld, c).next = d
    ld.profile.roots = root
    @test LK.freeProfileData(ld) === nothing
    @test ld.profile.nodes == 0
    @test (
        (@atomic ma.gc_references), (@atomic mb.gc_references), (@atomic mn.gc_references)
    ) == (0, 0, 1)
end

@testset "PROF1: freeing the tree gives the last reference of an unpinned child's module back" begin
    T = _R1
    gd, ld = _r1env(T)
    mr, dr = _r1tmp!(T, gd, "pr1_droot", 0)
    mc, dc = _r1tmp!(T, gd, "pr1_dchild", 0)
    LK.profCall(ld, dr)
    LK.profCall(ld, dc)
    @atomic mc.gc_flags &= ~(LK.MG_PINNED | LK.MG_TEMPORARY)    # as destroyTemporaryModule
    ld.modules_typein = mc.index
    LK.freeProfileData(ld)
    @test (@atomic mc.gc_references) == 0 && ld.modules_typein == mc.index   # (collectVolatileModules frees a module, not the last reference)
    # the root's module is not released: it stays referenced
    @test (@atomic mr.gc_references) == 1
end
