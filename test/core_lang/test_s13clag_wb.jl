# ORIGINAL: S13CLAG white-box rows. No upstream test file reads `LD->atoms.unregistering` after a clause is freed
# (pl-proc.c `freeClause`, `unregister_atom_clause`; pl-atom.c `unregister_atom`): each row drops a clause down one path and
# reads the engine's field, on every term type.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - the clauses go through the term layer (a consulted file)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _cg_new()
    gd = LK.PL_global_data{_CG}()
    return gd, LK.PL_local_data{_CG}(gd)
end

"Consult `text` (its directives run)."
function _cg_load(gd, ld, text::String)
    f = joinpath(mktempdir(), "s13clag.pl")
    write(f, text)
    LK.load_file!(gd, ld, f)
    return nothing
end

"The word of the atom `name`; the lookup's own reference is given back."
_cg_word(gd, name::String) =
    LK._uncounted_atom_word!(gd.atoms, gd.atom_symbols, lk_sym(_CG, Symbol(name)))

"The reference count of the atom of word `w`, without the flags of the word."
_cg_refs(gd, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references)

_cg_def(gd, name::Symbol) =
    LK.isCurrentProcedure(sym_key(lk_sym(_CG, name)), 1, LK.MODULE_user(gd)).definition

_cg_proc(gd, name::Symbol) =
    LK.lookupProcedure(lk_sym(_CG, name), 1, LK.MODULE_user(gd))

"A compiled fact `p(a)`, not yet added to the predicate."
function _cg_clause(gd, ld, p::Symbol, a::Symbol)
    head = mk_expr(_CG, _CG[lk_sym(_CG, p), lk_sym(_CG, a)])
    return LK.compileClause(gd, ld, head, nothing, _cg_proc(gd, p), LK.MODULE_user(gd))
end

"The term `text` read into a fresh term reference."
function _cg_read(ld, text::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) || error("read failed")
    return t
end

@testset "unregister_atom_clause: the engine's field takes the word at count 0, only there, and only with ld" begin
    gd, ld = _cg_new()
    w = _cg_word(gd, "s13clag_cb")
    LK.register_atom_clause(w, gd)
    LK.register_atom_clause(w, gd)
    @atomic ld.atoms_unregistering = 0
    @test _cg_refs(gd, w) == 2
    @test LK.unregister_atom_clause(w, gd, ld)
    @test _cg_refs(gd, w) == 1
    @test (@atomic ld.atoms_unregistering) == 0
    @test LK.unregister_atom_clause(w, gd, ld)
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
    LK.register_atom_clause(w, gd)
    @atomic ld.atoms_unregistering = 0
    @test LK.unregister_atom_clause(w, gd)
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == 0
end

@testset "freeClause!: with ld the released word, without ld the field stays 0" begin
    gd, ld = _cg_new()
    for (atom, with_ld) in ((:s13clag_fa, true), (:s13clag_fb, false))
        cl = _cg_clause(gd, ld, :s13clag_f, atom)
        w = _cg_word(gd, String(atom))
        @test _cg_refs(gd, w) == 1
        @atomic ld.atoms_unregistering = 0
        with_ld ? LK.freeClause!(gd, cl, ld) : LK.freeClause!(gd, cl)
        @test _cg_refs(gd, w) == 0
        @test (@atomic ld.atoms_unregistering) == (with_ld ? w : 0)
    end
end

@testset "clause GC (cleanDefinition!) notes the atom of the clause it frees" begin
    gd, ld = _cg_new()
    _cg_load(gd, ld, ":- dynamic s13clag_g/1.\n:- assertz(s13clag_g(s13clag_ga)).\n")
    # the load itself erases clauses: they are collected first, so that the only dirty predicate is s13clag_g/1
    @atomic gd._generation += 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    goal = _cg_read(ld, "retract(s13clag_g(s13clag_ga))")
    @test LK.PL_call(gd, ld, goal, 0) != 0
    w = _cg_word(gd, "s13clag_ga")
    @test _cg_refs(gd, w) == 1
    @atomic gd._generation += 1
    @atomic ld.atoms_unregistering = 0
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "assert_term!: a static predicate refuses the clause" begin
    gd, ld = _cg_new()
    _cg_load(gd, ld, "s13clag_st(x0).\n")
    t = _cg_read(ld, "s13clag_st(s13clag_sa)")
    w = _cg_word(gd, "s13clag_sa")
    @test _cg_refs(gd, w) == 0
    @atomic ld.atoms_unregistering = 0
    @test LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0) === nothing
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# swipl: `No permission to redefine imported_procedure `s13clag_m:s13clag_im/1'`. (An ISO built-in is refused before the clause is compiled.)
@testset "assert_term!: an imported predicate is not overruled from a file" begin
    gd, ld = _cg_new()
    _cg_load(
        gd, ld,
        "s13clag_m:s13clag_im(x0).\n:- s13clag_m:export(s13clag_m:s13clag_im/1).\n:- import(s13clag_m:s13clag_im/1).\n"
    )
    t = _cg_read(ld, "s13clag_im(s13clag_oa)")
    w = _cg_word(gd, "s13clag_oa")
    loc = LK.sourceloc{_CG}(lk_sym(_CG, :s13clag_file), 1)
    @test _cg_refs(gd, w) == 0
    @atomic ld.atoms_unregistering = 0
    @test LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, loc, 0) === nothing
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "assertDefinition!: a normal clause refused by an SSU predicate" begin
    gd, ld = _cg_new()
    _cg_load(gd, ld, "s13clag_ss(s13clag_s1) => true.\n")
    cl = _cg_clause(gd, ld, :s13clag_ss, :s13clag_s2)
    w = _cg_word(gd, "s13clag_s2")
    @test _cg_refs(gd, w) == 1
    @atomic ld.atoms_unregistering = 0
    @test LK.assertDefinition!(gd, ld, _cg_def(gd, :s13clag_ss), cl, LK.CL_END) ===
        nothing
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

const _CG_TL = ":- set_prolog_gc_thread(false).\n:- thread_local s13clag_tl/1.\n:- assertz(s13clag_tl(s13clag_th)).\n"

# (S13LDEF) the three ways an instance is destroyed: its clause is erased and stays until clause GC, which notes the atom it gives back
@testset "a destroyed thread-local instance: clause GC notes the atom of its clause ($how)" for how in
                                                                                                (
    :one, :one_no_engine, :all, :cleanup
)
    gd, ld = _cg_new()
    _cg_load(gd, ld, _CG_TL)
    @atomic gd._generation += 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)            # what the load erased goes first
    def = _cg_def(gd, :s13clag_tl)
    tid = ld.thread_info.pl_tid
    w = _cg_word(gd, "s13clag_th")
    @test _cg_refs(gd, w) == 1
    @atomic ld.atoms_unregistering = 0
    gd.clauses_cgc_space_factor = typemax(typeof(gd.clauses_cgc_space_factor))     # any erased clause is reason enough to collect
    @test !LK.isSignalledGCThread(ld, LK.SIG_CLAUSE_GC)
    if how === :one
        LK.destroyLocalDefinition(gd, def, tid, ld)
    elseif how === :one_no_engine
        LK.destroyLocalDefinition(gd, def, tid)
    elseif how === :all
        LK.destroyLocalDefinitions(gd, ld, def)
    else
        LK.cleanupLocalDefinitions(gd, ld)
    end
    @test _cg_refs(gd, w) == 1
    @test (@atomic ld.atoms_unregistering) == 0
    # registerDirtyDefinition asks the running engine for a collection; without an engine there is none to ask
    @test LK.isSignalledGCThread(ld, LK.SIG_CLAUSE_GC) == (how !== :one_no_engine)
    @atomic gd._generation += 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _cg_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end
