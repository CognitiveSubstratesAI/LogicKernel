# ORIGINAL: S13GCQ — white-box test of the protection an atom has between the lookup of its word and its use: `_uncounted_atom_word!` gives the
# lookup's reference back in the name of the running engine, so an atom nobody else holds is that engine's `atoms_unregistering`, which
# `markAtomsOnStacks` marks (pl-atom.c `unregister_atom`, pl-gc.c). Every caller in src/pl-comp.jl that has an engine passes it.
#   * NO swipl ORACLE: `LD->atoms.unregistering` is no answer of swipl; the expected values are read from the C at the pin 18168e629eab.
#   * UNVERIFIED on the kernel: nothing was compiled when these rows were written (edit-only step); the gate decides.
# allow-new-artifact: S13GCQ, the engine argument of `_uncounted_atom_word!`
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the words of the term layer's symbols: src/pl-inline.jl, src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GQ = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gq_sym(s::String) = lk_sym(_GQ, Symbol(s))

function _gq_engine()
    gd = LK.PL_global_data{_GQ}()
    ld = LK.PL_local_data{_GQ}(gd)
    LK.PL_open_foreign_frame(ld)                              # term references are made below (r02)
    return gd, ld
end

"The word of the atom `name`, which nothing holds a reference to; the engine's noted atom is cleared after the lookup."
function _gq_unheld(ld, name::String)
    w = LK._atom_word!(ld, _gq_sym(name))
    @test LK.ATOM_REF_COUNT(
        @atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references
    ) == 0
    @atomic ld.atoms_unregistering = LK.word(0)
    return w
end

_gq_noted(ld) = @atomic ld.atoms_unregistering

"A compile record of a goal clause whose engine is `ld`."
function _gq_ci(gd, ld)
    ci = LK.compileInfo{_GQ}(gd, 0, LK.MODULE_user(gd), gd.procedures_dcall1)
    ci.islocal = true
    ci.ld = ld
    ci.local_ld = ld                    # as `_compileGoalClause!` sets it: the functors of a goal are volatile, looked up in this engine
    return ci
end

@testset "S13GCQ r01: _uncounted_atom_word! notes the atom in its engine" begin
    gd, ld = _gq_engine()
    w = _gq_unheld(ld, "gcq_plain")
    @test LK._uncounted_atom_word!(gd.atoms, gd.atom_symbols, _gq_sym("gcq_plain")) == w
    @test _gq_noted(ld) == 0                                  # no engine named: nothing noted
    @test LK._uncounted_atom_word!(gd.atoms, gd.atom_symbols, _gq_sym("gcq_plain"), ld) == w
    @test _gq_noted(ld) == w
    # the mark of a collection reaches it, though no cell and no reference names it
    LK.unmarkAtoms(ld.atoms)
    LK.markAtomsOnStacks(ld)
    @test LK.ATOM_IS_MARKED(
        @atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references
    )
    LK.unmarkAtoms(ld.atoms)
end

@testset "S13GCQ r02: the compiler's words (pl-comp.c compileArgument, vm_compile_instruction)" begin
    gd, ld = _gq_engine()
    # an atom argument of a goal clause: its code holds no reference
    w = _gq_unheld(ld, "gcq_arg")
    LK.compileArgument!(_gq_ci(gd, ld), _gq_sym("gcq_arg"), LK.A_BODY | LK.A_NOARGVAR)
    @test _gq_noted(ld) == w
    # the name of a compound argument, looked up before its functor is made
    w = _gq_unheld(ld, "gcq_name")
    t = mk_expr(_GQ, _GQ[_gq_sym("gcq_name"), lk_gnd(_GQ, 1)])
    LK.compileArgument!(_gq_ci(gd, ld), t, LK.A_BODY | LK.A_NOARGVAR)
    @test _gq_noted(ld) == w
    # b_functor(gcq_vm/1) for the assembler
    name = LK.PL_new_term_ref(ld)
    arity = LK.PL_new_term_ref(ld)
    pi_ = LK.PL_new_term_ref(ld)
    instr = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, name, _gq_sym("gcq_vm"))
    LK.PL_put_integer(ld, arity, 1)
    fd(s, n) = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _gq_sym(s)), n)
    @test LK.PL_cons_functor(ld, pi_, fd("/", 2), name, arity)
    @test LK.PL_cons_functor(ld, instr, fd("b_functor", 1), pi_)
    w = _gq_unheld(ld, "gcq_vm")
    @test LK.vm_compile_instruction(gd, ld, instr, _gq_ci(gd, ld), Ref(0))
    @test _gq_noted(ld) == w
end

@testset "S13GCQ r03: a literal's word (pl-comp.c forAtomsInCodes)" begin
    gd, ld = _gq_engine()
    w = _gq_unheld(ld, "gcq_lit")
    codes = LK.code[LK.B_EQ_VC, LK.VAROFFSET(0), LK.code(1)]
    PC() = LK.Code{_GQ}(codes, _GQ[_gq_sym("gcq_lit")], 1)
    seen = Tuple{LK.word, LK.word}[]
    func = a -> (push!(seen, (a, _gq_noted(ld))); true)
    @test LK.forAtomsInCodes(func, gd, PC(), 3)
    @test LK.forAtomsInCodes(func, gd, PC(), 3, ld)
    @test seen == [(w, LK.word(0)), (w, w)]                   # noted before `func` is called
end

@testset "S13GCQ r04: setPrologFlag holds the flag's name from its lookup on (pl-prologflag.c setPrologFlag, PL_new_atom)" begin
    gd, ld = _gq_engine()
    refs(w) = LK.ATOM_REF_COUNT(
        @atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references
    )
    w = _gq_unheld(ld, "gcq_flag")
    LK.setPrologFlag(gd, "gcq_flag", UInt32(LK.FT_INTEGER), 1)
    @test refs(w) == 1
    LK.setPrologFlag(gd, "gcq_flag", UInt32(LK.FT_INTEGER), 2)    # it exists: 11.0.4 gives its PL_new_atom back
    @test refs(w) == 1                                            # ("the table has a reference"; 11.1.0 keeps it)
end
