# ORIGINAL: PROC6's gate - pl-proc.c's destruction of a predicate definition (swipl-devel 18168e629eab; src/pl-proc.jl):
# destroyDefinition, delayedDestroyDefinition, unallocDefinition, unallocProcedure, free_ddi_symbol, initProcedures,
# cleanupProcedures, unallocClause, register_atom_clause and unregister_atom_clause; the P_ERASED flag (pl-incl.h) and the
# trailer of maybeUnregisterDirtyDefinition.
#   * NO swipl ORACLE: these are C functions of the clause-GC machinery (a destroyed definition, the dirty-definition table, the
#     reference counts of a source file); swipl 10.1.20 answers none of them from Prolog (the effects are the memory freed).
#     Every expected value below is read from the C at 18168e629eab: pl-proc.c destroyDefinition (:206-247),
#     delayedDestroyDefinition (:249-269), unallocDefinition (:272-287), unallocProcedure (:289-304), free_ddi_symbol (:306-315),
#     initProcedures (:317-322), cleanupProcedures (:329-337), unallocClause (:1731-1748), the two atom callbacks (:1750-1762).
#   * The rows read the state a definition is left in: its flags (P_ERASED, P_DIRTYREG), `module_` (NULL = 0), membership of the
#     database's dirty table, and the members `unallocDefinition!` releases (`tabling`, `events`, the supervisor `codes`).
#   * UNVERIFIED on the kernel: nothing was compiled when these rows were written (edit-only step): every kernel answer; the gate
#     decides. In particular the integration row (a destroyed predicate is finished by `pl_garbage_collect_clauses!`) assumes that
#     clause GC with no running query unlinks both erased clauses.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - the clause texts go through the term layer (compileClause)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# the database every row works in (names of their own): a booted kernel, two consulted files
const _P6_GD = LK.PL_global_data{_P6}()
const _P6_LD = LK.PL_local_data{_P6}(_P6_GD)
const _P6_ST = let d = mktempdir()
    f1 = joinpath(d, "proc6a.pl")
    f2 = joinpath(d, "proc6b.pl")
    write(f1, "p6_boot(1).\n")
    write(f2, "p6_boot2(1).\n")
    (first(LK.load_file!(_P6_GD, _P6_LD, f1)), first(LK.load_file!(_P6_GD, _P6_LD, f2)))
end
# a second database, whose halt state and dirty table the rows change
const _P6_GD2 = LK.PL_global_data{_P6}()
const _P6_LD2 = LK.PL_local_data{_P6}(_P6_GD2)

"The definition of the user procedure `name/arity`, created when missing."
_p6_def(gd::LK.PL_global_data{T}, name::Symbol, arity::Int=1) where {T} =
    LK.lookupProcedure(lk_sym(T, name), arity, LK.MODULE_user(gd)).definition
"The procedure `name/arity` of user, created when missing."
_p6_proc(gd::LK.PL_global_data{T}, name::Symbol, arity::Int=1) where {T} =
    LK.lookupProcedure(lk_sym(T, name), arity, LK.MODULE_user(gd))
"The fact `name(a)` added at the end of `def`."
function _p6_fact!(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, def::LK.Definition{T}
) where {T}
    proc = LK.lookupProcedure(def.name, def.arity, LK.MODULE_user(gd))
    proc.definition === def || error("the head names another predicate")
    head = mk_expr(T, T[def.name, lk_sym(T, :a)])
    cl = LK.compileClause(gd, ld, head, nothing, proc, LK.MODULE_user(gd))
    cl === nothing && error("compileClause refused the clause")
    LK.assertDefinition!(gd, ld, def, cl, LK.CL_END)
    return cl
end
"Give `def` every member `unallocDefinition!` releases: tabling attributes, an event list, a non-virgin supervisor."
function _p6_load!(def::LK.Definition{T}) where {T}
    def.tabling = LK.table_props()
    def.events = LK.event_list{T, LK.Definition{T}}()
    def.codes = def.code_data.staticp
    return def
end
"Has `unallocDefinition!` run on `def`: no tabling attributes, no events, the shared virgin supervisor?"
_p6_unalloced(def::LK.Definition) =
    def.tabling === nothing && def.events === nothing && def.codes === def.code_data.virgin
"Is `def` still holding what `_p6_load!` gave it?"
_p6_loaded(def::LK.Definition) =
    def.tabling !== nothing && def.events !== nothing && def.codes === def.code_data.staticp
"`def` as a destroyed predicate waiting for clause GC: module NULL, P_ERASED, registered dirty."
function _p6_erased!(gd::LK.PL_global_data{T}, def::LK.Definition{T}) where {T}
    def.module_ = 0
    def.flags |= LK.P_ERASED | LK.P_DIRTYREG
    gd.procedures_dirty[def] = LK.ddi_new(def)
    return def
end
"The references of the source file `index`."
_p6_refs(gd::LK.PL_global_data, index::Integer) =
    @atomic LK.indexToSourceFile(gd, index).references

@testset "the booted database the rows work in" begin
    @test _P6_ST == (:ok, :ok)
    @test LK.P_ERASED == LK.FLAG64(24) && LK.P_ERASED != LK.P_DIRTYREG
    @test _P6_GD.halt_cleaning == LK.CLN_NORMAL && _P6_GD2.halt_cleaning == LK.CLN_NORMAL
end

@testset "unallocClause!: the source-file references of a clause, given back" begin
    gd = _P6_GD
    cl = _p6_def(gd, :p6_boot).impl_clauses.first_clause.clause
    cl2 = _p6_def(gd, :p6_boot2).impl_clauses.first_clause.clause
    s1, s2 = cl.source_no, cl2.source_no
    @test s1 != 0 && s2 != 0 && s1 != s2
    @test cl.owner_no == s1
    # the counts are set high so that releasing never reaches "no reference to release"; the loaded ones are restored below
    o1, o2 = _p6_refs(gd, s1), _p6_refs(gd, s2)
    r1 = UInt32(10)
    @atomic LK.indexToSourceFile(gd, s1).references = r1
    r2 = UInt32(10)
    @atomic LK.indexToSourceFile(gd, s2).references = r2
    # owner == source: ONE reference given back
    @test LK.unallocClause!(gd, cl) === nothing
    @test _p6_refs(gd, s1) == r1 - 1 && _p6_refs(gd, s2) == r2
    # owner != source: both are given back
    cl.owner_no = s2
    @test LK.unallocClause!(gd, cl) === nothing
    @test _p6_refs(gd, s1) == r1 - 2 && _p6_refs(gd, s2) == r2 - 1
    # source_no 0 (a clause `assert_term!` never stamped): nothing is released
    cl.source_no = UInt32(0)
    @test LK.unallocClause!(gd, cl) === nothing
    @test _p6_refs(gd, s1) == r1 - 2 && _p6_refs(gd, s2) == r2 - 1
    # restore: the later rows (and the database's other users) see the clause and the references as loaded
    cl.source_no, cl.owner_no = s1, s1
    @atomic LK.indexToSourceFile(gd, s1).references = o1
    @atomic LK.indexToSourceFile(gd, s2).references = o2
end

@testset "freeClause!: unallocClause! unless the clause has a blob" begin
    gd = _P6_GD
    cl = _p6_def(gd, :p6_boot).impl_clauses.first_clause.clause
    s1 = cl.source_no
    o1 = _p6_refs(gd, s1)
    r1 = UInt32(10)
    @atomic LK.indexToSourceFile(gd, s1).references = r1
    cl.flags |= LK.DBREF_CLAUSE
    LK.freeClause!(gd, cl)
    @test _p6_refs(gd, s1) == r1                        # DBREF_CLAUSE: left alone
    cl.flags &= ~LK.DBREF_CLAUSE
    LK.freeClause!(gd, cl)
    @test _p6_refs(gd, s1) == r1 - 1                    # released
    @atomic LK.indexToSourceFile(gd, s1).references = o1
end

@testset "register_atom_clause, unregister_atom_clause: the callbacks reach PL_(un)register_atom" begin
    T = _P6
    a = lk_sym(T, :p6_atom)
    rec = LK.atomValue(_P6_LD.atoms, LK._atom_word!(_P6_LD, a))
    refs = @atomic rec.references
    @test LK.register_atom_clause(rec.atom, _P6_GD) === true
    @test (@atomic rec.references) == refs + UInt32(1)
    @test LK.unregister_atom_clause(rec.atom, _P6_GD) === true
    @test (@atomic rec.references) == refs
end

@testset "unallocDefinition!: tabling, events and supervisor released" begin
    gd = _P6_GD
    def = _p6_load!(_p6_def(gd, :p6_unalloc))
    @test _p6_loaded(def) && !_p6_unalloced(def)
    @test LK.unallocDefinition!(gd, def) === nothing
    @test _p6_unalloced(def)
    # each member on its own
    d2 = _p6_load!(_p6_def(gd, :p6_unalloc2))
    d2.events = nothing
    d2.codes = d2.code_data.virgin
    LK.unallocDefinition!(gd, d2)
    @test d2.tabling === nothing
    d3 = _p6_load!(_p6_def(gd, :p6_unalloc3))
    d3.tabling = nothing
    d3.codes = d3.code_data.virgin
    LK.unallocDefinition!(gd, d3)
    @test d3.events === nothing
    d4 = _p6_load!(_p6_def(gd, :p6_unalloc4))
    d4.tabling = nothing
    d4.events = nothing
    LK.unallocDefinition!(gd, d4)
    @test d4.codes === d4.code_data.virgin
end

@testset "destroyDefinition!: a normal predicate is erased and left to clause GC" begin
    gd, ld = _P6_GD, _P6_LD
    def = _p6_def(gd, :p6_dd)
    _p6_fact!(gd, ld, def)
    _p6_fact!(gd, ld, def)
    _p6_load!(def)
    m0 = def.module_
    @test m0 != 0 && def.impl_clauses.number_of_clauses == 2
    @test (def.flags & (LK.P_ERASED | LK.P_DIRTYREG)) == 0
    @test LK.destroyDefinition!(gd, def) === nothing
    @test (def.flags & LK.P_ERASED) != 0
    @test (def.flags & LK.P_DIRTYREG) != 0 && haskey(gd.procedures_dirty, def)
    @test def.module_ == 0
    @test def.codes === def.code_data.virgin             # freeCodesDefinition(def, false)
    @test def.impl_clauses.clause_indexes === nothing    # deleteIndexesDefinition
    @test def.impl_clauses.number_of_clauses == 0        # removeClausesPredicate
    @test def.impl_clauses.erased_clauses == 2
    # left to clause GC: not yet unallocated
    @test def.tabling !== nothing && def.events !== nothing
    # SYNC: 10.1.21: removeClausesPredicate erases at `global_generation()+1` and makes that the generation; a clause erased at the
    # generation clause GC starts at is garbage (pl-proc.c ddi_is_garbage: `cl->generation.erased > start`). Clause GC finishes it: no
    # running query, the erased clauses are unlinked, then `maybeUnregisterDirtyDefinition!`
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test def.impl_clauses.first_clause === nothing
    @test !haskey(gd.procedures_dirty, def)
    @test def.tabling === nothing && def.events === nothing
end

"The record of `def` in a clause GC that found no goal running it."
function _p6_marked(def)
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    return ddi
end

@testset "destroyDefinition!: no clauses to erase is still erased, not freed" begin
    gd = _P6_GD
    def = _p6_load!(_p6_def(gd, :p6_dd0))
    LK.destroyDefinition!(gd, def)
    @test (def.flags & LK.P_ERASED) != 0 && (def.flags & LK.P_DIRTYREG) != 0
    @test def.module_ == 0 && haskey(gd.procedures_dirty, def)
    @test def.tabling !== nothing                        # returned before unallocDefinition
    # freeCodesDefinition(def, false) is destroyDefinition's own first step (pl-proc.c): with no clause to delete,
    # removeClausesPredicate resets nothing, so only that step can have put the shared supervisor back (PROC6-destroy-codes-kept)
    @test def.codes === def.code_data.virgin
    # `maybeUnregisterDirtyDefinition!` (clause GC's visit of every dirty definition) finishes it: erased, no clauses
    LK.maybeUnregisterDirtyDefinition!(gd, def, _p6_marked(def))
    @test !haskey(gd.procedures_dirty, def) && _p6_unalloced(def)
end

@testset "destroyDefinition!: foreign and thread-local predicates are freed at once" begin
    gd = _P6_GD
    for (name, flag) in ((:p6_ddf, LK.P_FOREIGN), (:p6_ddt, LK.P_THREAD_LOCAL))
        def = _p6_load!(_p6_def(gd, name))
        def.flags |= flag
        m0 = def.module_
        LK.destroyDefinition!(gd, def)
        @test (def.flags & LK.P_ERASED) == 0 && !haskey(gd.procedures_dirty, def)
        @test (def.flags & LK.P_DIRTYREG) == 0
        @test def.module_ == m0                          # module NULL only in the erased branch
        @test _p6_unalloced(def)
    end
    # a dirty-registered foreign definition is unregistered before it is freed
    def = _p6_load!(_p6_def(gd, :p6_ddf2))
    def.flags |= LK.P_FOREIGN | LK.P_DIRTYREG
    gd.procedures_dirty[def] = LK.ddi_new(def)
    LK.destroyDefinition!(gd, def)
    @test !haskey(gd.procedures_dirty, def) && (def.flags & LK.P_DIRTYREG) == 0
    @test _p6_unalloced(def)
end

@testset "destroyDefinition!: at final cleanup (CLN_DATA) the definition is freed at once" begin
    gd, ld = _P6_GD2, _P6_LD2
    def = _p6_def(gd, :p6_ddc)
    _p6_fact!(gd, ld, def)
    _p6_load!(def)
    m0 = def.module_
    gd.halt_cleaning = LK.CLN_DATA
    try
        LK.destroyDefinition!(gd, def)
    finally
        gd.halt_cleaning = LK.CLN_NORMAL
    end
    @test (def.flags & LK.P_ERASED) == 0
    @test (def.flags & LK.P_DIRTYREG) == 0 && !haskey(gd.procedures_dirty, def)
    @test def.module_ == m0
    # removeClausesPredicate ran: at CLN_DATA it frees the clauses and empties the list, the counters stay (pl-proc.c, its `else`)
    @test def.impl_clauses.first_clause === nothing &&
        def.impl_clauses.last_clause === nothing
    @test def.impl_clauses.erased_clauses == 0
    @test _p6_unalloced(def)
end

@testset "delayedDestroyDefinition!: waits for the clauses, finishes without them" begin
    gd, ld = _P6_GD, _P6_LD
    # clauses left, normal mode: nothing is done
    # loaded after the clause: asserting into a static predicate resets its supervisor (pl-proc.c assertDefinition:
    # `if ( isoff(def, P_DYNAMIC|P_LOCKED_SUPERVISOR) ) freeCodesDefinition(def, true)`)
    def = _p6_def(gd, :p6_dl1)
    _p6_fact!(gd, ld, def)
    _p6_load!(def)
    _p6_erased!(gd, def)
    @test LK.delayedDestroyDefinition!(gd, def) === nothing
    @test haskey(gd.procedures_dirty, def) && _p6_loaded(def)
    @test def.impl_clauses.number_of_clauses == 1
    # no clauses: unregistered and unallocated
    d2 = _p6_erased!(gd, _p6_load!(_p6_def(gd, :p6_dl2)))
    @test haskey(gd.procedures_dirty, d2)
    LK.delayedDestroyDefinition!(gd, d2)
    @test !haskey(gd.procedures_dirty, d2) && (d2.flags & LK.P_DIRTYREG) == 0
    @test _p6_unalloced(d2)
    # a definition still in a module (module != NULL) is refused: the guard of the upstream function
    d3 = _p6_load!(_p6_def(gd, :p6_dl3))
    @test_throws AssertionError LK.delayedDestroyDefinition!(gd, d3)
    # final cleanup: the clauses are removed (erased) and the definition freed although a clause is linked
    gd2, ld2 = _P6_GD2, _P6_LD2
    d4 = _p6_def(gd2, :p6_dl4)
    _p6_fact!(gd2, ld2, d4)
    _p6_load!(d4)
    _p6_erased!(gd2, d4)
    gd2.halt_cleaning = LK.CLN_DATA
    try
        LK.delayedDestroyDefinition!(gd2, d4)
    finally
        gd2.halt_cleaning = LK.CLN_NORMAL
    end
    @test d4.impl_clauses.first_clause === nothing &&
        d4.impl_clauses.last_clause === nothing
    @test d4.impl_clauses.erased_clauses == 0 && d4.impl_clauses.number_of_clauses == 1     # not counted down at CLN_DATA
    @test !haskey(gd2.procedures_dirty, d4) && _p6_unalloced(d4)
end

@testset "maybeUnregisterDirtyDefinition!: a non-erased predicate is not destroyed" begin
    gd = _P6_GD
    def = _p6_load!(_p6_def(gd, :p6_mu))
    LK.maybeUnregisterDirtyDefinition!(gd, def, _p6_marked(def))
    @test _p6_loaded(def) && (def.flags & LK.P_ERASED) == 0
end

@testset "free_ddi_symbol!: only an erased predicate is finished" begin
    gd = _P6_GD
    d1 = _p6_load!(_p6_def(gd, :p6_fd1))
    LK.free_ddi_symbol!(gd, d1, LK.ddi_new(d1))
    @test _p6_loaded(d1)
    d2 = _p6_erased!(gd, _p6_load!(_p6_def(gd, :p6_fd2)))
    @test LK.free_ddi_symbol!(gd, d2, gd.procedures_dirty[d2]) === nothing
    @test _p6_unalloced(d2) && !haskey(gd.procedures_dirty, d2)
end

@testset "unallocProcedure!: the definition is destroyed when no other procedure shares it" begin
    gd = _P6_GD
    # the last sharer
    proc = _p6_proc(gd, :p6_up1)
    def = _p6_load!(proc.definition)
    @test def.shared == 1
    LK.unallocProcedure!(gd, proc)
    @test def.shared == 0 && def.module_ == 0
    @test (def.flags & LK.P_ERASED) != 0 && haskey(gd.procedures_dirty, def)
    # another procedure shares the definition: it stays
    p2 = _p6_proc(gd, :p6_up2)
    d2 = _p6_load!(p2.definition)
    m0 = d2.module_
    LK.shareDefinition(d2)
    LK.unallocProcedure!(gd, p2)
    @test d2.shared == 1 && d2.module_ == m0
    @test (d2.flags & LK.P_ERASED) == 0 && _p6_loaded(d2)
    # a foreign definition: module NULL all the same (unallocProcedure sets it, destroyDefinition only in the erased branch)
    p5 = _p6_proc(gd, :p6_up5)
    d5 = _p6_load!(p5.definition)
    d5.flags |= LK.P_FOREIGN
    LK.unallocProcedure!(gd, p5)
    @test d5.module_ == 0 && (d5.flags & LK.P_ERASED) == 0 && _p6_unalloced(d5)
    # the procedure's source file is released, 0 is none
    p3 = _p6_proc(gd, :p6_up3)
    s1 = _p6_def(gd, :p6_boot).impl_clauses.first_clause.clause.source_no
    o1 = _p6_refs(gd, s1)
    r1 = UInt32(10)
    @atomic LK.indexToSourceFile(gd, s1).references = r1
    p3.source_no = s1
    LK.unallocProcedure!(gd, p3)
    @test _p6_refs(gd, s1) == r1 - 1
    p4 = _p6_proc(gd, :p6_up4)
    @test p4.source_no == 0
    LK.unallocProcedure!(gd, p4)
    @test _p6_refs(gd, s1) == r1 - 1
    @atomic LK.indexToSourceFile(gd, s1).references = o1
end

@testset "initProcedures!, cleanupProcedures!: the dirty table made, and freed at halt" begin
    gd, ld = _P6_GD2, _P6_LD2
    # initProcedures!: a new empty table
    keep = _p6_def(gd, :p6_ip1)
    gd.procedures_dirty[keep] = LK.ddi_new(keep)
    old = gd.procedures_dirty
    @test LK.initProcedures!(gd) === nothing
    @test gd.procedures_dirty !== old && isempty(gd.procedures_dirty)
    # cleanupProcedures!: an erased predicate is finished, a dirty one left as it is, the table emptied
    e = _p6_erased!(gd, _p6_load!(_p6_def(gd, :p6_cp1)))
    n = _p6_load!(_p6_def(gd, :p6_cp2))
    n.flags |= LK.P_DIRTYREG
    gd.procedures_dirty[n] = LK.ddi_new(n)
    @test length(gd.procedures_dirty) == 2
    @test LK.cleanupProcedures!(gd) === nothing
    @test isempty(gd.procedures_dirty)
    @test _p6_unalloced(e)
    @test _p6_loaded(n) && (n.flags & LK.P_ERASED) == 0
    # an empty table is fine
    @test LK.cleanupProcedures!(gd) === nothing
    @test isempty(gd.procedures_dirty)
end
