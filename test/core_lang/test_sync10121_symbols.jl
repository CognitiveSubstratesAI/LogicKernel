# ORIGINAL: the unit test of register_clause_symbols (swipl-devel V10.1.21, pl-comp.c): a clause takes one reference on each atom and functor
# its code names, once, after its code is copied, and freeClause gives them back over the same walk. The expected values are read from the C of
# 10.1.21: 10.1.20 leaves the atoms of `\==` and of the LCO copy of a last call registered for good (test_s13agcr1_swipl.jl aa06-aa09).
# test/core_lang/test_sync10121_symbols.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the clauses go through the term layer: src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _CS_CTX = LK.control_t{_CS}(LK.FRG_FIRST_CALL, UInt(0), nothing)
const _CS_BLOB = LK.PL_blob_t(LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL, "cs_blob")

function _cs_new()
    gd = LK.PL_global_data{_CS}()
    ld = LK.PL_local_data{_CS}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_cs_ref(ld, w) = @atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references
_cs_count(ld, w) = Int(LK.ATOM_REF_COUNT(_cs_ref(ld, w)))
_cs_atoms(ld, names) = [LK._atom_word!(ld, lk_sym(_CS, n)) for n in names]
_cs_counts(ld, ws) = [_cs_count(ld, w) for w in ws]
"The term `text` in a fresh term reference."
function _cs_read(ld, text::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) || error("read failed")
    return t
end
"The count of the functor `name/arity`; `nothing` if there is none or it is permanent."
function _cs_functor(ld, name::Symbol, arity::Int)
    f = LK.isCurrentFunctor(ld.functors, LK._atom_word!(ld, lk_sym(_CS, name)), arity)
    f == 0 && return nothing
    ref = @atomic LK.valueFunctor(ld.functors, f).references
    return ref & LK.FUNCTOR_PERMANENT_REF != 0 ? nothing : Int(LK.FUNCTOR_REF_COUNT(ref))
end

@testset "cs01 one reference for each atom operand, all given back by freeClause" begin
    gd, ld = _cs_new()
    t = _cs_read(
        ld, "(cs_p(cs_a, cs_f(cs_b, cs_b)) :- cs_q(X), X \\== cs_c, X == cs_d, cs_r(cs_e))"
    )
    ws = _cs_atoms(ld, (:cs_a, :cs_b, :cs_c, :cs_d, :cs_e))
    before = _cs_counts(ld, ws)
    f0 = _cs_functor(ld, :cs_f, 2)
    cl = LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0, 0)
    @test cl isa LK.Clause
    @test _cs_counts(ld, ws) - before == [1, 2, 1, 1, 2]    # cs_e: B_ATOM and the L_ATOM of the LCO copy
    f0 === nothing || @test _cs_functor(ld, :cs_f, 2) == f0 + 1
    LK.freeClause!(gd, cl, ld)
    @test _cs_counts(ld, ws) == before
    f0 === nothing || @test _cs_functor(ld, :cs_f, 2) == f0
end

@testset "cs02 a clause that does not compile leaves no reference" begin
    gd, ld = _cs_new()
    t = _cs_read(ld, "(cs_p(cs_a, cs_f(cs_b)) :- cs_q(cs_c), X = cs_d, 1)")
    ws = _cs_atoms(ld, (:cs_a, :cs_b, :cs_c, :cs_d))
    before = _cs_counts(ld, ws)
    f0 = _cs_functor(ld, :cs_f, 1)
    @test LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0, 0) === nothing
    @test ld.exception_term != 0                            # type_error(callable, _)
    @test _cs_counts(ld, ws) == before
    @test _cs_functor(ld, :cs_f, 1) == f0
end

@testset "cs03 '\$vm_assert'/3: the references of the clause, none after an error" begin
    gd, ld = _cs_new()
    args(text) = begin
        t = _cs_read(ld, text)
        a = LK.PL_new_term_refs(ld, 3)
        for i in 1:3
            LK._PL_get_arg(ld, i, t, a + i - 1)
        end
        a
    end
    ok = args("v(cs_v/1, [h_atom(cs_a), i_exitfact], _)")
    bad = args("v(cs_v/1, [h_atom(cs_b), cs_no_such_instruction], _)")
    ws = _cs_atoms(ld, (:cs_a, :cs_b))
    before = _cs_counts(ld, ws)
    @test LK.pl_vm_assert3_va(ld, ok, 3, _CS_CTX) == LK.FTRUE
    @test _cs_counts(ld, ws) - before == [1, 0]
    @test LK.pl_vm_assert3_va(ld, bad, 3, _CS_CTX) == LK.FFALSE && ld.exception_term != 0
    @test _cs_counts(ld, ws) - before == [1, 0]
end

@testset "cs04 a clause of a thread-local predicate leaves a local atom local" begin
    gd, ld = _cs_new()
    file = joinpath(mktempdir(), "cs04.pl")
    write(file, ":- thread_local cs_t/1.\n:- dynamic cs_d/1.\n")
    @test LK.load_file!(gd, ld, file)[1] === :ok
    for (name, islocal) in ((:cs_t, true), (:cs_d, false))
        s = String(name)
        w = LK.newLocalBlob(
            ld.atoms, Vector{UInt8}(codeunits(s)), length(s), _CS_BLOB, nothing, ld
        )
        LK._blob_term!(ld.atoms, ld.atom_symbols, _CS, w)   # as every producer of a blob does: the clause compiler reads the cell back
        @test LK.ATOM_IS_LOCAL(_cs_ref(ld, w))
        n = _cs_count(ld, w)
        a = LK.PL_new_term_refs(ld, 2)
        ld.slots[a + 1] = w
        LK.PL_cons_functor(
            ld, a + 1, LK.lookupFunctorDef(ld.functors, _cs_atoms(ld, (name,))[1], 1), a
        )
        @test LK.assert_term!(gd, ld, a + 1, 0, LK.CL_END, nothing, nothing, 0, 0) isa
            LK.Clause
        @test LK.ATOM_IS_LOCAL(_cs_ref(ld, w)) == islocal
        @test _cs_count(ld, w) == n + 1
    end
end

@testset "cs05 the functors of a goal clause are on the stack, not counted" begin
    gd, ld = _cs_new()
    user = LK.MODULE_user(gd)
    ci = LK.compileInfo{_CS}(gd, 0, user, LK.lookupProcedure(lk_sym(_CS, :cs_g), 0, user))
    ci.ld = ld
    a = _cs_atoms(ld, (:cs_h,))[1]
    f = LK._ci_functor!(ci, a, 3)                           # a clause: held until it has its references
    @test ci.held_functors == [f] && _cs_functor(ld, :cs_h, 3) == 1
    LK._ci_release_symbols!(ci)
    @test isempty(ci.held_functors) && _cs_functor(ld, :cs_h, 3) == 0
    ci.islocal = true
    ci.local_ld = ld
    @test LK._ci_functor!(ci, a, 3) == f
    @test isempty(ci.held_functors) && _cs_functor(ld, :cs_h, 3) == 0
    p = ld.lTop
    ld.slots[p + 1] = UInt64(0)
    lits = _CS[lk_sym(_CS, :cs_h)]
    pc = LK.Code{_CS}(
        UInt64[LK.B_FUNCTOR, LK.functor_operand(UInt64(1), 3, f), LK.B_POP], lits, 1
    )
    @test LK.make_atoms_reachable(ld, p, pc, 3) === p + 1
    @test ld.slots[p + 1] == f
    lmax = ld.lMax
    ld.lMax = p
    @test LK.make_atoms_reachable(ld, p, pc, 3) === nothing # no room
    ld.lMax = lmax
end
