# ORIGINAL: white-box rows of the definition's lingering list STRUCT-C added (`definition.lingering`, pl-incl.h:1834, a `linger_list`
# pointer; pl-alloc.c linger_always :225 and free_lingering :249; their callers cleanDefinition pl-proc.c:1909, freeSupervisor
# pl-supervisor.c:97-107 and c_wrap_predicate pl-wrap.c:379) — no swipl-devel counterpart: swipl cannot be asked for a C struct member
# or for a static C function, so the rows read `def.lingering` of the Julia definition and call the Julia functions directly.
# test/core_lang/test_struct_c.jl — the expected values are written from src/pl-alloc.c (linger_always :225, free_lingering :249: a cell
# goes when its generation is BELOW the argument), src/pl-proc.c (cleanDefinition :1856-1912: `active = min(ddi_oldest_generation, start)`,
# inside the `mustCleanDefinition && DDI_MARKING` block), src/pl-supervisor.c (freeSupervisor :97, freeCodesDefinition :111) and
# src/pl-wrap.c (:372-379: the replaced wrapper reference lingers) at the pin 18168e62 / af9e2e7e, never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/STRUCTC.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the definitions and the wrapper program ride the term layer: src/pl-incl.jl, src/pl-wrap.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_scs(x) = lk_sym(_SC, Symbol(x))

"A fresh database and a new definition `name/1` of `user`: `(gd, def)`."
function _sc_def(name::String)
    gd = LK.setupProlog(_SC)
    proc = LK.lookupProcedure(_scs(name), 1, LK.MODULE_user(gd))
    return gd, proc.definition
end

"The cells of `def`'s lingering list, head first."
function _sc_cells(def)
    out = LK.linger_list[]
    c = def.lingering
    while c !== nothing
        push!(out, c)
        c = c.next
    end
    return out
end

"The generations of the cells, head first."
_sc_gens(def) = [c.generation for c in _sc_cells(def)]

"Linger ONE object (a fresh `UInt64[g]`) on `def` in generation `g`, kind `k`."
function _sc_linger!(gd, def, g::Integer, k::Int=LK.LINGER_UNALLOC_CI)
    @atomic gd._generation = UInt64(g)
    LK.linger_always!(gd, def, k, UInt64[g])         # UInt64: g may be GEN_MAX, above typemax(Int)
    return nothing
end

@testset "definition.lingering: the member, at upstream's place, NULL in a new definition" begin
    gd, def = _sc_def("sc_new")
    D = LK.Definition{_SC}
    names = collect(fieldnames(D))
    i = findfirst(==(:lingering), names)
    @test i !== nothing
    if i !== nothing
        @test names[i - 1] == :filling                 # pl-incl.h:1868-1877 (11.1.0): `shared`, `filling`, `module`, `lingering`, ..., `events`
        @test names[i + 1] == :events
        @test fieldtype(D, :lingering) == Union{Nothing, LK.linger_list{LK.Clause{_SC}}}
    end
    # the 16 of 10.1.20 and the six of 11.1.0 (pl-incl.h:1857-1882; `functor` is the word beside `functor_name` and `arity`)
    @test all(
        in(names),
        (:filling, :last_erased, :erased_args, :clause_refs, :functor_ref, :functor)
    )
    @test fieldcount(D) == 22
    @test def.lingering === nothing                     # as upstream's memset
    @test fieldnames(LK.linger_list) == (:next, :generation, :object, :unalloc)   # pl-alloc.h:66-71
end

@testset "linger_always!: a new cell at the head, in the current generation" begin
    gd, def = _sc_def("sc_la")
    obj1 = Int[1]
    obj2 = Int[2]
    @atomic gd._generation = UInt64(7)
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_CI, obj1)
    @test length(_sc_cells(def)) == 1
    c1 = def.lingering
    @test c1.generation == 7
    @test c1.unalloc == LK.LINGER_UNALLOC_CI
    @test c1.object == objectid(obj1)
    @test c1.next === nothing
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_INDEX_ARRAY, obj2)    # c->next = o; *list = c
    @test length(_sc_cells(def)) == 2
    @test def.lingering !== c1                          # the head is the new cell
    @test def.lingering.next === c1
    @test def.lingering.unalloc == LK.LINGER_UNALLOC_INDEX_ARRAY
    @test def.lingering.object == objectid(obj2)
    @atomic gd._generation = UInt64(9)
    LK.linger_always!(gd, def, LK.LINGER_FREE_CODES_PTR, obj1)
    @test _sc_gens(def) == [9, 7, 7]
    @test [c.unalloc for c in _sc_cells(def)] ==
        [LK.LINGER_FREE_CODES_PTR, LK.LINGER_UNALLOC_INDEX_ARRAY, LK.LINGER_UNALLOC_CI]
    # the LINGER_* numbers are the five unalloc functions, one each
    @test sort!([
        LK.LINGER_VFREE_CLAUSE_LIST_REF, LK.LINGER_UNALLOC_INDEX_ARRAY,
        LK.LINGER_UNALLOC_CI, LK.LINGER_FREE_WRAPPER_CREF, LK.LINGER_FREE_CODES_PTR
    ]) == [1, 2, 3, 4, 5]
end

@testset "linger_always!: `GD->halt.cleaning == CLN_DATA` lingers nothing" begin
    gd, def = _sc_def("sc_cln")
    @atomic gd._generation = UInt64(4)
    gd.halt_cleaning = LK.CLN_DATA
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_CI, Int[1])     # else (*unalloc)(object)
    @test def.lingering === nothing
    gd.halt_cleaning = LK.CLN_NORMAL
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_CI, Int[1])
    @test _sc_gens(def) == [4]
end

@testset "free_lingering!: the cells of a generation BELOW the argument go" begin
    # the tail goes, head and middle stay: lingered 3, 7, 7, 9 -> head first [9, 7, 7, 3]
    gd, def = _sc_def("sc_fl1")
    for g in (3, 7, 7, 9)
        _sc_linger!(gd, def, g)
    end
    @test _sc_gens(def) == [9, 7, 7, 3]
    LK.free_lingering!(def, UInt64(7))                  # 3 < 7 goes; 7 < 7 does not
    @test _sc_gens(def) == [9, 7, 7]
    LK.free_lingering!(def, UInt64(8))                  # both 7 go
    @test _sc_gens(def) == [9]
    LK.free_lingering!(def, UInt64(9))                  # 9 < 9 is false: it stays
    @test _sc_gens(def) == [9]
    LK.free_lingering!(def, UInt64(10))
    @test def.lingering === nothing
    # the head goes: lingered 9 then 3 -> [3, 9]; the middle goes: lingered 9, 3, 9 -> [9, 3, 9]
    gd, def = _sc_def("sc_fl2")
    _sc_linger!(gd, def, 9)
    _sc_linger!(gd, def, 3)
    @test _sc_gens(def) == [3, 9]
    LK.free_lingering!(def, UInt64(5))
    @test _sc_gens(def) == [9]
    gd, def = _sc_def("sc_fl3")
    for g in (9, 3, 9)
        _sc_linger!(gd, def, g)
    end
    @test _sc_gens(def) == [9, 3, 9]
    LK.free_lingering!(def, UInt64(5))
    @test _sc_gens(def) == [9, 9]
    @test def.lingering.next.next === nothing           # the list is still linked to its end
    # an empty list is left alone; GEN_MAX frees what lingered in any generation below it
    LK.free_lingering!(def, LK.GEN_MAX)
    @test def.lingering === nothing
    LK.free_lingering!(def, LK.GEN_MAX)
    @test def.lingering === nothing
    gd, def = _sc_def("sc_fl4")
    _sc_linger!(gd, def, LK.GEN_MAX - 1)
    _sc_linger!(gd, def, LK.GEN_MAX)
    LK.free_lingering!(def, LK.GEN_MAX)                 # GEN_MAX - 1 < GEN_MAX goes, GEN_MAX stays
    @test _sc_gens(def) == [LK.GEN_MAX]
end

@testset "cleanDefinition!: free_lingering(&def->lingering, min(oldest access, start))" begin
    # no access generation recorded: ddi_oldest_generation is GEN_MAX, so `start` decides
    gd, def = _sc_def("sc_cd1")
    for g in (2, 8)
        _sc_linger!(gd, def, g)
    end
    def.impl_clauses.erased_clauses = 1                  # mustCleanDefinition
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)                                  # DDI_MARKING
    @test LK.cleanDefinition!(def, ddi, UInt64(5)) == 0
    @test _sc_gens(def) == [8]                          # 2 < 5 went, 8 stayed
    # an access generation older than `start` decides
    gd, def = _sc_def("sc_cd2")
    for g in (2, 4, 8)
        _sc_linger!(gd, def, g)
    end
    def.impl_clauses.erased_clauses = 1
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    LK.ddi_add_access_gen!(ddi, UInt64(3))
    @test LK.ddi_oldest_generation(ddi) == 3
    LK.cleanDefinition!(def, ddi, UInt64(5))            # active = 3: only 2 goes
    @test _sc_gens(def) == [8, 4]
    # `start` older than every access generation decides
    gd, def = _sc_def("sc_cd3")
    for g in (2, 4, 8)
        _sc_linger!(gd, def, g)
    end
    def.impl_clauses.erased_clauses = 1
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    LK.ddi_add_access_gen!(ddi, UInt64(6))
    LK.cleanDefinition!(def, ddi, UInt64(3))            # active = min(6, 3) = 3: only 2 goes
    @test _sc_gens(def) == [8, 4]
    # outside the block (nothing erased, or not marking) the list is not touched
    gd, def = _sc_def("sc_cd4")
    for g in (2, 4)
        _sc_linger!(gd, def, g)
    end
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    LK.cleanDefinition!(def, ddi, UInt64(100))          # erased_clauses == 0
    @test _sc_gens(def) == [4, 2]
    def.impl_clauses.erased_clauses = 1
    LK.cleanDefinition!(def, LK.ddi_new(def), UInt64(100))      # not DDI_MARKING
    @test _sc_gens(def) == [4, 2]
end

@testset "freeSupervisor, freeCodesDefinition!: a block another thread may run lingers" begin
    gd, def = _sc_def("sc_fs")
    @atomic gd._generation = UInt64(6)
    codes = LK.code[LK.I_EXIT]                          # not one of the database's shared blocks
    LK.freeSupervisor(gd, def, def.code_data.virgin, true)      # size == 0: built-in
    @test def.lingering === nothing
    LK.freeSupervisor(gd, def, codes, false)            # freeCodes(codes)
    @test def.lingering === nothing
    LK.freeSupervisor(def, codes, true)                 # the method without the database records nothing
    @test def.lingering === nothing
    LK.freeSupervisor(gd, def, codes, true)             # linger(&def->lingering, free_codes_ptr, codes)
    @test length(_sc_cells(def)) == 1
    @test def.lingering.unalloc == LK.LINGER_FREE_CODES_PTR
    @test def.lingering.generation == 6
    @test def.lingering.object.codes === codes
    # freeCodesDefinition!: the supervisor goes back to S_VIRGIN; with do_linger it lingers
    gd, def = _sc_def("sc_fc")
    codes = LK.code[LK.I_EXIT]
    def.codes = codes
    LK.freeCodesDefinition!(gd, def, false)
    @test def.codes === def.code_data.virgin
    @test def.lingering === nothing
    def.codes = codes
    LK.freeCodesDefinition!(gd, def, true)
    @test def.codes === def.code_data.virgin
    @test length(_sc_cells(def)) == 1
    @test def.lingering.unalloc == LK.LINGER_FREE_CODES_PTR
    @test def.lingering.object.codes === codes
    LK.freeCodesDefinition!(gd, def, true)              # already S_VIRGIN: nothing more
    @test length(_sc_cells(def)) == 1
    # a database in its final data cleanup lingers nothing (linger_always's else branch)
    gd, def = _sc_def("sc_fd")
    gd.halt_cleaning = LK.CLN_DATA
    LK.freeSupervisor(gd, def, LK.code[LK.I_EXIT], true)
    @test def.lingering === nothing
end

@testset "setDefaultSupervisor: the replaced supervisor lingers (pl-supervisor.c:97-107 via setDefaultSupervisor)" begin
    # a definition whose supervisor is a block of its own (not one of the database's shared ones): the supervisor `createSupervisor`
    # builds for a predicate without clauses differs from it, so it is replaced and `freeSupervisor(def, old, true)` lingers it
    gd, def = _sc_def("sc_sd")
    @atomic gd._generation = UInt64(3)
    old = LK.code[LK.I_EXIT]
    def.codes = old
    @test LK.setDefaultSupervisor(gd, def)
    @test def.codes !== old
    @test length(_sc_cells(def)) == 1
    @test def.lingering.unalloc == LK.LINGER_FREE_CODES_PTR
    @test def.lingering.object.codes === old
    @test def.lingering.generation == 3
    # the same supervisor again: nothing is replaced, nothing lingers
    @test LK.setDefaultSupervisor(gd, def)
    @test length(_sc_cells(def)) == 1
end

@testset "several tasks linger on one definition while another frees: no cell is lost (pl-alloc.c, the compare-and-swap loops)" begin
    # true on one Julia thread too; the races need more than one
    gd, def = _sc_def("sc_thr")
    ntask, n = 8, 2000
    for _ in 1:n
        _sc_linger!(gd, def, 3, LK.LINGER_UNALLOC_INDEX_ARRAY)
    end
    old = _sc_cells(def)
    @test length(old) == n
    @atomic gd._generation = UInt64(9)
    gate = Base.Event()
    adders = [
        Threads.@spawn begin
            wait(gate)
            for i in 1:n
                LK.linger_always!(gd, def, LK.LINGER_UNALLOC_INDEX_ARRAY, UInt64[i])
            end
        end for _ in 1:ntask
    ]
    freer = Threads.@spawn begin
        wait(gate)
        while !all(istaskdone, adders)
            LK.free_lingering!(def, UInt64(5))
            yield()
        end
    end
    notify(gate)
    foreach(wait, adders)
    wait(freer)
    LK.free_lingering!(def, UInt64(5))
    @test all(c -> c.object == UInt(0), old)            # each freed
    left = _sc_cells(def)
    @test length(left) == ntask * n && all(c -> c.generation == 9, left)
    LK.free_lingering!(def, UInt64(10))
    @test def.lingering === nothing
end

# the replaced wrapper reference (pl-wrap.c:372-379): wrap_predicate/4 with a name already wrapped replaces the wrapper's body
const _SC_PL = """
sc_wp(1).
sc_r0(ok) :- sc_wp(_).
sc_r1(ok) :- wrap_predicate(sc_wp(_), n1, W, (W, true)).
sc_r2(ok) :- wrap_predicate(sc_wp(_), n1, V, (V, true)).
sc_r3(ok) :- unwrap_predicate(sc_wp/1, n1).
"""

"Whether the row `name/1` of `gd` has a first solution."
function _sc_row(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::String
)::Bool where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

@testset "'\$c_wrap_predicate'/5 replacing a wrapper lingers the old clause reference; unwrap lingers the wrapper's supervisor" begin
    f = tempname() * ".pl"
    write(f, _SC_PL)
    gd = LK.PL_global_data{_SC}()
    ld = LK.PL_local_data{_SC}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    rm(f)
    @test st === :ok
    proc = LK.isCurrentProcedure(sym_key(_scs("sc_wp")), 1, LK.MODULE_user(gd))
    @test proc !== nothing
    def = proc.definition
    nref() = count(c -> c.unalloc == LK.LINGER_FREE_WRAPPER_CREF, _sc_cells(def))
    ncodes() = count(c -> c.unalloc == LK.LINGER_FREE_CODES_PTR, _sc_cells(def))
    @test nref() == 0
    @test _sc_row(gd, ld, "sc_r0")                      # the first call: S_TRUSTME with its clause
    s0, t0 = def.codes, def.codes_crefs
    @test length(t0) == 1 && t0.codes === s0
    @test _sc_row(gd, ld, "sc_r1")                      # the first wrapper: nothing replaced
    @test nref() == 0
    @test ncodes() == 0                                 # the closure has the old supervisor: it is not on the list
    @test LK.supervisor_crefs(gd, def, s0) === t0
    @test _sc_row(gd, ld, "sc_r2")                      # the same name again: the old wrapper reference lingers
    @test nref() == 1
    obj_gen = [
        c.generation for c in _sc_cells(def) if c.unalloc == LK.LINGER_FREE_WRAPPER_CREF
    ]
    @test only(obj_gen) <= LK.global_generation(gd)
    before = ncodes()
    wcodes, wtable = def.codes, def.codes_crefs
    @test _sc_row(gd, ld, "sc_r3")                      # unwrap_predicate/2: freeSupervisor(def, codes, true)
    @test ncodes() == before + 1
    @test nref() == 1                                   # unwrap lingers the supervisor, not a wrapper reference
    @test def.codes === s0 && def.codes_crefs === t0
    @test LK.supervisor_crefs(gd, def, wcodes) === wtable   # for a thread that still runs the wrapper
end
