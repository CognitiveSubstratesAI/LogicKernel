# ORIGINAL: white-box cases of the two repairs of S13ATOMHOLD2 (src/pl-comp.jl `compileGoalClause`, src/pl-write.jl
# `scanLiveBlobs`, src/pl-read.jl `read_blob_end`); upstream has no unit test of them.
# test/core_lang/test_s13atomhold2_wb.jl — S13R43T: the atoms of a goal clause survive a stack and an atom collection; the
# reference count of a live blob after `blob(resolve)` and after an ambiguous scan; a dead blob goes once its term is gone.
#   * no swipl predicate shows reference counts: expected values are written from pl-atom.c (scanLiveBlobs, lookupLiveBlob),
#     pl-read.c (read_blob_end) and pl-comp.c (the atoms of a clause on the local stack are read word by word) at the pin;
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the goal clause and the blob reader: src/pl-comp.jl, src/pl-write.jl, src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A2T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _A2_PROGRAM = """
mk(G) :-
    atom_concat(s13ah2_, goal_atom, New), atom_concat(s13ah2_, spare_atom, _),
    G = (garbage_collect, garbage_collect_atoms, p(New)).
p(X) :- atom_length(X, 16).
goal :- mk(G), call(G).
res_one :- read_term_from_atom('<unavailable>(1)', B, [blob(resolve)]), blob(B, unavailable).
res_two :- read_term_from_atom('<unavailable>(4)', B, [blob(resolve)]), blob(B, unavailable).
make_dead :- read_term_from_atom('<unavailable>(5)', B, [blob(resolve)]), blob(B, unavailable).
"""

"A new database with `_A2_PROGRAM` loaded."
function _a2_new()
    gd = LK.PL_global_data{_A2T}()
    ld = LK.PL_local_data{_A2T}(gd)
    ld.GD = gd
    f = joinpath(mktempdir(), "s13ah2.pl")
    write(f, _A2_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _a2_true(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_A2T, Symbol(name))), 0, LK.MODULE_user(gd)
    )
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

_a2_word(ld, s::String) = LK._atom_word!(ld, LK.mk_sym(_A2T, Symbol(s)))
_a2_rec(atoms, w) = LK.fetchAtomArray(atoms, LK.indexAtom(w))
_a2_refs(atoms, w) = LK.ATOM_REF_COUNT(@atomic _a2_rec(atoms, w).references)

"The number of valid atoms of the type `type` whose text is `name`. Not a lookup: that would hold the atom."
function _a2_count(atoms, name::String, type)::Int
    bytes = Vector{UInt8}(codeunits(name))
    n = 0
    for i in (atoms.builtin):((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        LK.ATOM_IS_VALID(@atomic a.references) && a.type === type || continue
        n += a.name[1:(a.length)] == bytes
    end
    return n
end

"Clear what ended goals left above the local top (atom GC reads there too) and in `atoms_unregistering`, then collect."
function _a2_collect!(gd, ld)
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    _a2_word(ld, "s13ah2_last")
    n = gd.atoms.gc
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == n + 1
    return nothing
end

"A dead blob of the text `text` with its term symbol, so that a scan sees it; the caller owns one reference."
function _a2_dead(gd, ld, text::String)
    bytes = Vector{UInt8}(codeunits(text))
    w = LK.newDeadBlob(ld.atoms, UInt64(0), bytes, length(bytes), false, nothing)
    LK._blob_term!(ld.atoms, ld.atom_symbols, _A2T, w)
    return w
end

@testset "the atoms of a goal clause survive a stack and an atom collection (pl-comp.c, the clause on the local stack)" begin
    gd, ld = _a2_new()
    loose = "s13ah2_loose"
    _a2_word(ld, loose)
    _a2_word(ld, "s13ah2_last")                     # `loose` is not the announced atom
    @test _a2_count(gd.atoms, loose, LK.text_atom) == 1
    n = gd.atoms.gc
    @test _a2_true(gd, ld, "goal")                  # p/1 reads the text of the atom after both collections
    @test gd.atoms.gc == n + 1                      # the atom collection did run
    @test _a2_count(gd.atoms, loose, LK.text_atom) == 0
end

@testset "blob(resolve) leaves the reference count of the live blob it names (pl-read.c read_blob_end)" begin
    gd, ld = _a2_new()
    a = _a2_dead(gd, ld, "<unavailable>(1)")
    other = _a2_dead(gd, ld, "<unavailable>(2)")    # a candidate of the type that does not match
    before, obefore = _a2_refs(ld.atoms, a), _a2_refs(ld.atoms, other)
    u = Vector{UInt8}(codeunits("<unavailable>(1)"))
    @test LK.scanLiveBlobs(gd, ld, "unavailable", UInt64(0), false, u, length(u)) ==
        (a, false)
    @test _a2_refs(ld.atoms, a) == before + 1       # the answer comes with a reference
    @test _a2_refs(ld.atoms, other) == obefore      # !eq
    LK.PL_unregister_atom(ld.atoms, a, ld)
    @test _a2_true(gd, ld, "res_one")
    @test _a2_count(gd.atoms, "<unavailable>(1)", LK.unavailable_blob) == 1     # the live blob was named, none made
    @test _a2_refs(ld.atoms, a) == before
    @test _a2_refs(ld.atoms, other) == obefore
end

@testset "an ambiguous scan leaves both reference counts (pl-atom.c scanLiveBlobs)" begin
    gd, ld = _a2_new()
    a = _a2_dead(gd, ld, "<unavailable>(4)")
    b = _a2_dead(gd, ld, "<unavailable>(4)")
    abefore, bbefore = _a2_refs(ld.atoms, a), _a2_refs(ld.atoms, b)
    u = Vector{UInt8}(codeunits("<unavailable>(4)"))
    @test LK.scanLiveBlobs(gd, ld, "unavailable", UInt64(0), false, u, length(u)) ==
        (0, true)
    @test _a2_refs(ld.atoms, a) == abefore
    @test _a2_refs(ld.atoms, b) == bbefore
    @test _a2_true(gd, ld, "res_two")               # refused to guess: a third, dead blob
    @test _a2_count(gd.atoms, "<unavailable>(4)", LK.unavailable_blob) == 3
    @test _a2_refs(ld.atoms, a) == abefore
    @test _a2_refs(ld.atoms, b) == bbefore
end

@testset "a dead blob that was read is collected once its term is gone (pl-read.c read_blob_end)" begin
    gd, ld = _a2_new()
    text = "<unavailable>(5)"
    @test _a2_count(gd.atoms, text, LK.unavailable_blob) == 0
    @test _a2_true(gd, ld, "make_dead")
    @test _a2_count(gd.atoms, text, LK.unavailable_blob) == 1
    _a2_collect!(gd, ld)
    @test _a2_count(gd.atoms, text, LK.unavailable_blob) == 0
end
