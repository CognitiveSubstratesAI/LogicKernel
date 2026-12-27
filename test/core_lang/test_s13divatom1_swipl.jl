# ORIGINAL: white-box rows of S13DIVATOM1 (pl-atom.c from line 909 on against 18168e629eab): no swipl-devel counterpart.
#   * current_blob (pl-atom.c:2171): an atom made from bytes is enumerated, `<garbage_collected>` is not, a candidate is referenced while it is
#     unified; a built-in atom keeps that reference, as swipl 10.1.20 shows: its `'$atom_references'/2` count is 0, 1, 2 before and after two
#     walks of current_atom/1, and the walk leaves an atom collection wanted (`statistics(atom_garbage_collection, [1|_])` after it);
#   * the bytes of the atoms (`GD->statistics.atom_string_space`): swipl's `statistics(atoms, [_, B, _])` grows by 31 for an atom of 30 characters
#     and by 16 for one of 3 wide characters, and `statistics(atom_garbage_collection, [_, F, _])` grows by what a collection takes from it;
#   * rehashAtoms does nothing while the database is cleaned up (:1884), the `OOPS` line of a wide atom and of a blob (:1724), a released blob
#     goes to the GC hook in cleanupAtoms (:2131): written from the C, swipl cannot be asked.
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the walk puts atoms into terms through PL_unify_atom, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot, and its database."
function _da_ld()
    gd = LK.setupProlog(_DA)
    return gd, LK.PL_local_data{_DA}(gd)
end
_da_bytes(s::String) = Vector{UInt8}(codeunits(s))
_da_refs(a) = LK.ATOM_REF_COUNT(@atomic a.references)
"The text of the atom at `t`."
_da_text(ld, t) = LK.sym_text(LK.PL_get_atom(ld, t))
"The type-given or untyped walk's answer from index `i` on, with the atom's text."
function _da_from(ld, i::Int)
    a = LK.PL_new_term_ref(ld)
    rc = LK.current_blob(ld, a, nothing, LK.FRG_REDO, i)
    return rc, _da_text(ld, a)
end

@testset "current_blob: an atom made from bytes is enumerated and its reference is given back" begin
    _, ld = _da_ld()
    w = LK.lookupAtom(ld.atoms, _da_bytes("da1_from_bytes"))
    i = LK.indexAtom(w)
    @test LK.atomSymbol(ld.atom_symbols, i) === nothing
    @test _da_from(ld, i) == (LK.PL_retry(i + 1), "da1_from_bytes")
    @test _da_refs(LK.atomValue(ld.atoms, w)) == 1
    @test LK.atomSymbol(ld.atom_symbols, i) !== nothing
end

@testset "current_blob: <garbage_collected> is passed over, the next atom is the answer" begin
    _, ld = _da_ld()
    i = LK.indexAtom(LK.ATOM_garbage_collected)
    next = String(
        LK.fetchAtomArray(ld.atoms, i + 1).name[1:(LK.fetchAtomArray(ld.atoms, i + 1).length)]
    )
    @test _da_from(ld, i) == (LK.PL_retry(i + 2), next)
end

@testset "current_blob: a walk leaves one more reference on a built-in atom, and an atom collection is wanted" begin
    _, ld = _da_ld()
    atoms = ld.atoms
    w = LK.builtin_atom("abort")
    a = LK.atomValue(atoms, w)
    n = _da_refs(a)
    atoms.margin = 10000                                            # upstream's default
    @atomic atoms.unregistered = 0
    atoms.non_garbage = 0
    @test !LK.AGC_wanted(atoms) && !LK.considerAGC(atoms)
    @atomic a.references = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
    for k in 1:2
        @test _da_from(ld, LK.indexAtom(w)) == (LK.PL_retry(LK.indexAtom(w) + 1), "abort")
        @test _da_refs(a) == k
    end
    @test (@atomic atoms.unregistered) == -1                        # the first reference only
    @test LK.AGC_wanted(atoms) && LK.considerAGC(atoms)              # a `size_t` below 0 is a huge number
    atoms.margin = 0
    @test !LK.AGC_wanted(atoms) && !LK.considerAGC(atoms)
end

@testset "current_blob: a blob is no answer of current_atom/1 and keeps no reference; current_blob/2 gives its type" begin
    _, ld = _da_ld()
    type = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "da1_type")
    w, new = LK.lookupBlob(ld.atoms, _da_bytes("da1_data"), 8, type)
    @test new
    i = LK.indexAtom(w)
    a = LK.PL_new_term_ref(ld)
    @test LK.current_blob(ld, a, nothing, LK.FRG_REDO, i) == LK.FFALSE     # the last atom of the table
    @test _da_refs(LK.atomValue(ld.atoms, w)) == 1
    t = LK.PL_new_term_ref(ld)
    @test LK.current_blob(ld, a, t, LK.FRG_REDO, i) == LK.PL_retry(i + 1)
    @test _da_text(ld, t) == "da1_type"
    @test _da_refs(LK.atomValue(ld.atoms, w)) == 1
end

@testset "the bytes of the atoms: made, found again, collected (swipl: 31 for 30 characters, 16 for 3 wide ones)" begin
    _, ld = _da_ld()
    v = zeros(Int64, 4)
    space() = (LK.qp_statistics(ld, :atoms, v) == 3 || error("atoms"); v[2])
    freed() = (LK.qp_statistics(ld, :atom_garbage_collection, v) == 3 || error("agc"); v[2])
    s0 = space()
    @test s0 > 0
    w = LK.lookupAtom(ld.atoms, _da_bytes("s13_space_atom_of_30_chars_xxx"))
    @test LK.atomValue(ld.atoms, w).length == 30 && space() == s0 + 31
    LK.lookupAtom(ld.atoms, _da_bytes("s13_space_atom_of_30_chars_xxx"))
    @test space() == s0 + 31
    LK.lookupUCSAtom(ld.atoms, UInt32['q', 0x20ac, 'z'], 3, ld)
    @test space() == s0 + 47

    atoms = LK.do_init_atoms!(LK.atoms_t())                         # a table alone: only the atom below is collected
    b0 = @atomic atoms.atom_string_space
    a = LK.atomValue(atoms, LK.lookupAtom(atoms, _da_bytes("da1_gone")))
    LK.unregister_atom(atoms, a)
    @test LK.collectAtoms(atoms, LK.atom[], nothing, nothing) == 1
    @test (@atomic atoms.atom_string_space) == b0 &&
        (@atomic atoms.atom_string_space_freed) == 9
    @test freed() == 0
end

@testset "rehashAtoms: no point any more while the database is cleaned up" begin
    gd, ld = _da_ld()
    atoms = ld.atoms
    t = @atomic atoms.table
    n = @atomic atoms.statistics_atoms
    @atomic atoms.statistics_atoms = 2 * t.buckets + 1
    gd.halt_cleaning = LK.CLN_PROLOG
    @test LK.rehashAtoms(atoms, ld) && (@atomic atoms.table) === t
    gd.halt_cleaning = LK.CLN_NORMAL
    @test LK.rehashAtoms(atoms, ld) && (@atomic atoms.table).buckets == 2 * t.buckets
    @atomic atoms.statistics_atoms = n
end

@testset "unregister_atom: the name in the OOPS line of a wide atom and of a blob" begin
    _, ld = _da_ld()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    len = Ref(0)
    err = LK.Sopenmem(bufp, len, "w")
    err.encoding = LK.ENC_UTF8
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = err
    ld.S__iob[LK.SNO_USER_ERROR + 1] = err
    function line(w)
        from = len[]
        a = LK.atomValue(ld.atoms, w)
        @atomic a.references = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
        LK.unregister_atom(ld.atoms, a, ld)
        LK.Sflush(err)
        return String(bufp[][(from + 1):len[]])
    end
    @test line(LK.lookupUCSAtom(ld.atoms, UInt32['q', 0x20ac, 'z'], 3, ld)) ==
        "OOPS: PL_unregister_atom('q\u20acz'): -1 references\n"
    w, _ = LK.lookupBlob(
        ld.atoms, _da_bytes("da1_data"), 8, LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "da1_type")
    )
    @test line(w) ==
        "OOPS: PL_unregister_atom('<da1_type>(0x$(string(w; base=16)))'): -1 references\n"
end

@testset "cleanupAtoms: a blob whose data was released goes to the GC hook, not to its type" begin
    atoms = LK.do_init_atoms!(LK.atoms_t())
    w, _ = LK.lookupBlob(atoms, UInt8[], 0, LK.PL_blob_t(LK.PL_BLOB_NOCOPY, "da1_nocopy"))
    released, asked = UInt64[], UInt64[]
    LK.cleanupAtoms(atoms, x -> push!(released, x), x -> push!(asked, x))
    @test asked == [w] && !(w in released)
end
