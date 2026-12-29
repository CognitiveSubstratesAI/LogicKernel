# ORIGINAL: white-box rows for mutants of PROC1, PROC6, RELOAD, REMGAP2 and G1D (tools/mutants): no swipl-devel counterpart.
# test/core_lang/test_s13mut13.jl: no database is booted (`setupProlog`): under some of these faults a boot does not get through, and then no
# row has a verdict. Expected values: swipl 10.1.20 where the row says so, else the C at 18168e629eab with its line.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M13 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _m13_engine()
    gd = LK.setupProlog(_M13)
    ld = LK.PL_local_data{_M13}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A term reference for `term`."
function _m13_ref(ld::LK.PL_local_data{T}, term::T)::Int where {T}
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, term, LK.PutVarMap())
    return t
end
_m13_e(::Type{T}, f::Symbol, xs::T...) where {T} = mk_expr(T, T[lk_sym(T, f), xs...])

"The dynamic predicate `name/1` of `user` with the fact `name(a)`: its procedure and the clause."
function _m13_fact(gd, ld, name::Symbol)
    user = LK.MODULE_user(gd)
    head = _m13_e(_M13, name, lk_sym(_M13, :a))
    proc = LK.lookupProcedure(LK.child(head, 1), 1, user)
    LK.setDynamicDefinition!(gd, proc.definition, true)
    clause = LK.compileClause(gd, ld, head, nothing, proc, user)
    @test LK.assertDefinition!(gd, ld, proc.definition, clause, LK.CL_END) !== nothing
    return proc, clause
end

# pl-proc.c:3070-3077: GP_RESOLVE makes no module (get_module), GP_DEFINE does; both raise the type error of the head.
# swipl 10.1.20: catch('$require'(s13m_nomod:3), E, true) gives type_error(callable, 3), and current_module(s13m_nomod) is true after it.
@testset "\$require/1 of an uncallable head: the module is made (PROC1-require-find-not-define)" begin
    gd, ld = _m13_engine()
    three = mk_gnd(_M13, 3)
    name = lk_sym(_M13, :s13m_nomod)
    @test LK.isCurrentModule(gd.modules, name) === nothing
    @test LK.pl_require(ld, _m13_ref(ld, _m13_e(_M13, :(:), name, three))) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test LK.isCurrentModule(gd.modules, name) !== nothing
end

# pl-proc.c pl_check_definition: `if ( ison(def, P_FOREIGN) ) succeed;` comes before the counts, which share their memory (the union `impl`)
# with the C function there. The first call shows that these counts are reported where the predicate is not foreign.
@testset "\$check_definition/1 reads no clause count of a foreign predicate (PROC1-check-definition-foreign)" begin
    gd, ld = _m13_engine()
    proc, _ = _m13_fact(gd, ld, :s13m_chk)
    def = proc.definition
    def.impl_clauses.erased_clauses = UInt(9)
    goal = _m13_e(_M13, :s13m_chk, lk_sym(_M13, :a))
    spec = _m13_ref(ld, _m13_e(_M13, :(:), lk_sym(_M13, :user), goal))
    n = length(ld.messages)
    @test LK.pl_check_definition(ld, spec) == LK.FTRUE
    @test length(ld.messages) == n + 1
    def.flags |= LK.P_FOREIGN
    @test LK.pl_check_definition(ld, spec) == LK.FTRUE
    @test length(ld.messages) == n + 1
end

# pl-proc.c maybeUnregisterDirtyDefinition: `if ( ison(def, P_ERASED) ) delayedDestroyDefinition(def);`
@testset "maybeUnregisterDirtyDefinition! finishes an erased predicate only (PROC6-maybeunreg-trailer-inverted)" begin
    gd, ld = _m13_engine()
    proc, _ = _m13_fact(gd, ld, :s13m_live)
    live = proc.definition
    # the entry of the dirty table is an argument since 11.1.0 (3992b97ba)
    LK.registerDirtyDefinition!(gd, ld, live)
    ddi = gd.procedures_dirty[live]
    done = try
        LK.maybeUnregisterDirtyDefinition!(gd, live, ddi, ld)
        true
    catch e                                     # the assertion `def->module == NULL` of delayedDestroyDefinition
        e isa AssertionError || rethrow()
        false
    end
    @test done
    @test live.impl_clauses.number_of_clauses == 1 && live.module_ != 0
    # erased, without a clause, its count still 1 (so the first test of the function leaves it in the table): finished here
    gone = LK.lookupProcedure(lk_sym(_M13, :s13m_gone), 1, LK.MODULE_user(gd)).definition
    LK.registerDirtyDefinition!(gd, ld, gone)
    gone.impl_clauses.erased_clauses = UInt(1)
    gone.module_ = 0
    gone.flags |= LK.P_ERASED
    @test haskey(gd.procedures_dirty, gone)
    LK.maybeUnregisterDirtyDefinition!(gd, gone, gd.procedures_dirty[gone], ld)
    @test !haskey(gd.procedures_dirty, gone)
end

# pl-proc.c unregister_atom_clause: `PL_unregister_atom(a); return true;`
@testset "unregister_atom_clause gives a reference back (PROC6-unregister-atom-dropped)" begin
    gd, ld = _m13_engine()
    rec = LK.atomValue(ld.atoms, LK._atom_word!(ld, lk_sym(_M13, :s13m_atom)))
    refs = @atomic rec.references
    @test LK.register_atom_clause(rec.atom, gd) === true
    @test LK.register_atom_clause(rec.atom, gd) === true
    @test (@atomic rec.references) == refs + UInt32(2)
    @test LK.unregister_atom_clause(rec.atom, gd, ld) === true
    @test (@atomic rec.references) == refs + UInt32(1)
end

# pl-proc.c:1914-1976: `update = global_generation()+1` ... `GD->_generation = update`: the new clause is visible from now on. A whole reload hides
# the loss, because the next change of the database advances the generation too; here the function is the last change.
@testset "reconsultFinalizePredicate advances the generation (RELOAD-14)" begin
    gd, ld = _m13_engine()
    T = _M13
    proc, clause = _m13_fact(gd, ld, :s13m_rel)
    G = LK.GEN_RELOAD(ld)
    rl = LK.sf_reload{T}(
        IdDict{LK.Procedure{T}, LK.p_reload{T}}(), G, 0,
        IdDict{LK.module_t{T}, LK.m_reload{T}}(), UInt32(0)
    )
    clause.generation_created = G
    r = LK.p_reload{T}(proc.definition, G, nothing, nothing, LK.P_MODIFIED, UInt32(0))
    gen = LK.global_generation(gd)
    LK.reconsultFinalizePredicate(gd, ld, rl, proc.definition, r)
    @test clause.generation_created == gen + 1
    @test LK.global_generation(gd) == gen + 1
    @test LK.visibleClause(ld, clause, LK.global_generation(gd))
end

"`mbsnrtowcs` over `nms` bytes of `bytes` from the 0-based offset `off`: (count, offset after it)."
function _m13_mbsn(bytes::Vector{UInt8}, off::Int, nms::Int)
    ps = zeros(UInt8, 16)                       # mbstate_t, memset to 0
    GC.@preserve bytes begin
        src = Ref{Ptr{UInt8}}(pointer(bytes) + off)
        n = LK.mbsnrtowcs(nothing, src, nms, 0, ps)
        return n, Int(src[] - pointer(bytes))
    end
end

# pl-file.c mbsnrtowcs: `const char *es = us+nms;`. A character lies behind the `nms` bytes: one byte more is counted, and the loop ends.
@testset "mbsnrtowcs reads nms bytes (REMGAP2-M8)" begin
    @test _m13_mbsn(Vector{UInt8}(codeunits("abcdef")), 0, 2) == (2, 2)
    @test _m13_mbsn(Vector{UInt8}(codeunits("abcdef")), 0, 0) == (0, 0)
end

# pl-file.c mbsnrtowcs: `if ( skip == (size_t)-1 ) return skip;`. Without it `us += skip` goes one byte BACK: the byte before the bad one starts
# a character that `nms` cuts, so the loop ends there with the count 1 (after 0xff it would go on for ever).
@testset "mbsnrtowcs: a bad sequence is the error count (REMGAP2-M7)" begin
    # LC_CTYPE is 0 in glibc
    old = unsafe_string(ccall(:setlocale, Ptr{UInt8}, (Cint, Ptr{UInt8}), 0, C_NULL))
    new = ccall(:setlocale, Ptr{UInt8}, (Cint, Cstring), 0, "C.UTF-8")
    if new == C_NULL
        @info "S13MUT13: libc has no C.UTF-8 locale, the row of mbsnrtowcs' bad sequence was not run"
    else
        try
            @test _m13_mbsn(UInt8[0xe2, 0x82, 0x61], 1, 1) == (typemax(Csize_t), 1)     # 0x82 starts no character
            @test _m13_mbsn(UInt8[0xe2, 0x82, 0x61], 0, 2) == (0, 0)                    # (size_t)-2: cut
        finally
            ccall(:setlocale, Ptr{UInt8}, (Cint, Cstring), 0, old)
        end
    end
end

# pl-vmi.c GROW_STACK_SPACE: a full global stack grows, within the limit, and the goal goes on. The query's first call passes the VM's check.
@testset "a call over a full global stack grows it (G1D4-wam-raise-instead-of-grow)" begin
    gd, ld = _m13_engine()
    proc, _ = _m13_fact(gd, ld, :s13m_grow)
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, args
    )
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop)       # fresh variables up to the stack's size
    size0 = LK._globalMax(ld)
    @test !LK.hasStackSpace(ld, 0) && 8 * size0 < ld.stacks_limit
    rc = LK.PL_next_solution(gd, ld, qid)
    @test rc in (LK.PL_S_TRUE, LK.PL_S_LAST)
    @test LK._globalMax(ld) > size0
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
end
