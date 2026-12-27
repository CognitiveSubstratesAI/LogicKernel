# ORIGINAL: white-box cases of the atom references (src/pl-atom.jl, src/pl-fli.jl, S13AGC1); upstream has no unit test of them.
# test/core_lang/test_s13agc1_swipl.jl — S13AGC1: the reference `lookupBlob` takes on an atom it finds, PL_register_atom,
# PL_unregister_atom, the debug build's pair, unregister_atom with `LD->atoms.unregistering` and the mark while a collection runs.
#   * the functions are C functions with no swipl predicate: expected values are written from pl-atom.c:306, :953, :1570-1762 at the
#     pin; the change a holder makes was read from swipl 10.1.20 with `'$atom_references'/2` around nb_setval/2: 0, 1, 0 (one more
#     while the variable holds the atom, back when it is overwritten);
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _G1V = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE

_g1_bytes(s::String) = Vector{UInt8}(codeunits(s))
_g1_table() = LK.do_init_atoms!(LK.atoms_t())
_g1_ld() = LK.PL_local_data{_G1T}(LK.PL_global_data{_G1T}())
_g1_sym(s::String) = lk_sym(_G1T, Symbol(s))
_g1_rec(ld, a) = LK.atomValue(ld.atoms, LK._atom_word!(ld, a))

@testset "lookupBlob: an atom found takes one more reference (pl-atom.c:953)" begin
    at = _g1_table()
    w = LK.lookupAtom(at, _g1_bytes("agc1_lookup"))
    a = LK.atomValue(at, w)
    @test (@atomic a.references) == _G1V | UInt32(1)
    @test LK.lookupAtom(at, _g1_bytes("agc1_lookup")) == w
    @test (@atomic a.references) == _G1V | UInt32(2)
    @test LK.lookupBlob(at, _g1_bytes("agc1_lookup"), 11, LK.text_atom) == (w, false)
    @test (@atomic a.references) == _G1V | UInt32(3)
    # another atom of the table is not counted
    b = LK.atomValue(at, LK.lookupAtom(at, _g1_bytes("agc1_other")))
    @test (@atomic b.references) == _G1V | UInt32(1)
    @test (@atomic a.references) == _G1V | UInt32(3)
    # a built-in atom is not counted: index < GD->atoms.builtin
    t = LK.atomValue(at, LK.lookupAtom(at, _g1_bytes("text")))
    @test LK.indexAtom(t.atom) < at.builtin
    before = @atomic t.references
    @test LK.lookupAtom(at, _g1_bytes("text")) == t.atom && (@atomic t.references) == before
    # the first atom after the built-in ones is counted
    c = LK.fetchAtomArray(at, at.builtin)
    refs = @atomic c.references
    @test LK.lookupBlob(at, c.name, c.length, c.type) == (c.atom, false)
    @test (@atomic c.references) == refs + UInt32(1)
end

@testset "lookupBlob: an atom at 0 references leaves the unregistered count; the maximum stays" begin
    at = _g1_table()
    w = LK.lookupAtom(at, _g1_bytes("agc1_zero"))
    a = LK.atomValue(at, w)
    n = @atomic at.unregistered
    LK.unregister_atom(at, a)
    @test (@atomic a.references) == _G1V && (@atomic at.unregistered) == n + 1
    @test LK.lookupAtom(at, _g1_bytes("agc1_zero")) == w            # the same atom, not a new one
    @test (@atomic a.references) == _G1V | UInt32(1) && (@atomic at.unregistered) == n
    @atomic a.references = _G1V | LK.ATOM_REF_COUNT_MASK                    # reached max references
    @test LK.lookupAtom(at, _g1_bytes("agc1_zero")) == w
    @test (@atomic a.references) == _G1V | LK.ATOM_REF_COUNT_MASK
end

@testset "PL_register_atom, PL_unregister_atom: round trip, built-in atoms, LD->atoms.unregistering" begin
    ld = _g1_ld()
    @test (@atomic ld.atoms_unregistering) == 0
    a = _g1_sym("agc1_round")
    rec = _g1_rec(ld, a)
    @test (@atomic rec.references) == _G1V                                    # the engine's cache of atom words holds no reference
    @test (@atomic ld.atoms_unregistering) == rec.atom                        # the reference of its lookup was given back
    @atomic ld.atoms_unregistering = 0
    LK.PL_register_atom(ld, a)
    @test (@atomic rec.references) == _G1V | UInt32(1)
    n = @atomic ld.atoms.unregistered
    @test LK.PL_register_atom(ld, a) === nothing
    @test (@atomic rec.references) == _G1V | UInt32(2)
    @test LK.PL_unregister_atom(ld, a) === nothing
    @test (@atomic rec.references) == _G1V | UInt32(1)
    @test (@atomic ld.atoms.unregistered) == n                                # not the last reference
    @atomic ld.atoms_unregistering = 0
    LK.PL_unregister_atom(ld, a)
    @test (@atomic rec.references) == _G1V
    @test (@atomic ld.atoms_unregistering) == rec.atom &&
        (@atomic ld.atoms.unregistered) == n + 1
    LK.PL_register_atom(ld, a)
    @test (@atomic rec.references) == _G1V | UInt32(1) &&
        (@atomic ld.atoms.unregistered) == n
    # a built-in atom is not counted
    t = _g1_sym("text")
    r = _g1_rec(ld, t)
    @test LK.indexAtom(r.atom) < ld.atoms.builtin
    before = @atomic r.references
    LK.PL_register_atom(ld, t)
    @test (@atomic r.references) == before
    LK.PL_unregister_atom(ld, t)
    @test (@atomic r.references) == before
end

@testset "unregister at 0 references: the warning, and the count field below 0 as in the C (pl-atom.c:1724)" begin
    ld = _g1_ld()
    a = _g1_sym("agc1_below")
    rec = _g1_rec(ld, a)
    @test (@atomic rec.references) == _G1V
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    len = Ref(0)
    err = LK.Sopenmem(bufp, len, "w")
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = err                                # `Serror` of the engine
    ld.S__iob[LK.SNO_USER_ERROR + 1] = err
    LK.PL_unregister_atom(ld, a)
    LK.Sflush(err)
    @test String(bufp[][1:len[]]) ==
        "OOPS: PL_unregister_atom('agc1_below'): -1 references\n"
    @test (@atomic rec.references) == _G1V - UInt32(1)                        # the borrow takes the VALID bit, as `oldref - 1` does
    @test LK.ATOM_REF_COUNT(@atomic rec.references) == LK.ATOM_REF_COUNT_MASK
end

@testset "unregister_atom while a collection runs: the last reference marks the atom (pl-atom.c:1684)" begin
    ld = _g1_ld()
    a = _g1_sym("agc1_active")
    rec = _g1_rec(ld, a)
    LK.PL_register_atom(ld, a)
    LK.PL_register_atom(ld, a)
    @atomic ld.atoms_unregistering = 0
    @test !(@atomic ld.atoms.gc_active)
    n = @atomic ld.atoms.unregistered
    @atomic ld.atoms.gc_active = true
    @test LK.unregister_atom(ld.atoms, rec, ld) === false           # by the record: a lookup of the word marks it
    @test (@atomic rec.references) == _G1V | UInt32(1)                        # one left: no mark
    @test LK.unregister_atom(ld.atoms, rec, ld) === false
    @test (@atomic rec.references) == _G1V | LK.ATOM_MARKED_REFERENCE
    @test (@atomic ld.atoms.unregistered) == n && (@atomic ld.atoms_unregistering) == 0
    @atomic ld.atoms.gc_active = false
end

@testset "pushVolatileAtom: a cached word has the protection of a looked up one (pl-inline.h:404)" begin
    ld = _g1_ld()
    a = _g1_sym("agc1_volatile")
    rec = _g1_rec(ld, a)
    @atomic ld.atoms_unregistering = 0
    @test LK._atom_word!(ld, a) == rec.atom                         # from the cache
    @test (@atomic ld.atoms_unregistering) == rec.atom && (@atomic rec.references) == _G1V
    @atomic ld.atoms.gc_active = true
    @test LK._atom_word!(ld, a) == rec.atom
    @test (@atomic rec.references) == _G1V | LK.ATOM_MARKED_REFERENCE
    @atomic ld.atoms.gc_active = false
end

@testset "_PL_debug_register_atom, _PL_debug_unregister_atom (pl-atom.c:1071, :1090)" begin
    ld = _g1_ld()
    a = _g1_sym("agc1_debug")
    rec = _g1_rec(ld, a)
    LK.PL_register_atom(ld, a)
    @test LK._PL_debug_register_atom(ld, a, "f.c", 1, "f") === nothing
    @test (@atomic rec.references) == _G1V | UInt32(2)
    @test LK._PL_debug_unregister_atom(ld, a, "f.c", 2, "f") === nothing
    @test (@atomic rec.references) == _G1V | UInt32(1)
    LK._PL_debug_unregister_atom(ld, a, "f.c", 3, "f")
    @test (@atomic rec.references) == _G1V && (@atomic ld.atoms_unregistering) == rec.atom
    t = _g1_sym("text")
    before = @atomic _g1_rec(ld, t).references
    LK._PL_debug_register_atom(ld, t, "f.c", 4, "f")
    @test (@atomic _g1_rec(ld, t).references) == before
    LK._PL_debug_unregister_atom(ld, t, "f.c", 5, "f")
    @test (@atomic _g1_rec(ld, t).references) == before
end

@testset "\$atom_references/2: a holder adds one and gives it back; asking does not count" begin
    ld = _g1_ld()
    ctx = LK.foreign_context{_G1T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    a = _g1_sym("agc1_ask")
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, a)
    ask() = begin
        LK.PL_put_variable(ld, t + 1)
        @test LK.pl_atom_references2_va(ld, t, 2, ctx) == LK.FTRUE
        LK.PL_get_integer(ld, t + 1)
    end
    n = ask()
    empty!(ld.atom_words)                                           # an engine that has not looked the text up
    @test ask() == n
    LK._atom_word!(ld, a)                                           # its cache holds no reference
    @test ask() == n
    LK.PL_register_atom(ld, a)                                      # swipl around nb_setval/2: 0, 1, 0
    @test ask() == n + 1
    LK.PL_unregister_atom(ld, a)
    @test ask() == n
    LK.PL_close_foreign_frame(ld, fid)
end
