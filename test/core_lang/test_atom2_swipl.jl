# ORIGINAL: white-box cases of the atom GC's sweep on the table alone (src/pl-atom.jl, ATOM2); upstream has no unit test of these static functions (its tests reach them through garbage_collect_atoms/0, which waits with pl-gc.c), so each case is hand-written from the C of pl-atom.c at swipl-devel 18168e629eab, with its reason
# test/core_lang/test_atom2_swipl.jl — ATOM2: markAtom, unmarkAtoms, invalidateAtom, destroyAtom, collectAtoms,
# maybe_free_atom_tables, PL_agc_hook, compare_unavailable, findAtomSelf, checkAtoms_src, resetListAtoms, and the
# helpers sub_size, del_type_live, add_type_units (pl-atom.c), ATOM_IS_MARKED and ATOM_PRE_DESTROY_REFERENCE (pl-incl.h).
#   * the functions act on an `atoms_t` alone, so every case builds a fresh table (`do_init_atoms!`); the term-type
#     header below is the chunk's convention and no case reads a term;
#   * expected values come from the C: markAtom's range test (`i >= highest`, `i < builtin`), collectAtoms' sweep
#     from `builtin`, destroyAtom's `no_hole_before`; resetListAtoms' effect was measured on swipl 10.1.20 itself:
#     `swipl --traditional -g "functor([a|b],N,A)"` answers `'.'/2` and `[]=='[]'` is true (without the switch:
#     `'[|]'/2` and false), which is what the reset restores here (the name `.`, `[]` a text atom);
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run): every kernel answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A2T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh atom table, as a database's (`do_init_atoms!`)."
_a2_table() = LK.do_init_atoms!(LK.atoms_t())
_a2_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))
const _A2_ZERO_REFS = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE

"A new text atom with reference count 0 (as `lookupAtom` makes it, then its one reference dropped)."
function _a2_new(atoms, s::AbstractString)
    w = LK.lookupAtom(atoms, _a2_bytes(s))
    a = LK.atomValue(atoms, w)
    a.references = _A2_ZERO_REFS
    return a
end

"A table with three new atoms in one hash bucket: `(atoms, a1, a2, a3, v)`; the chain is a3, a2, a1, ..."
function _a2_chain()
    atoms = _a2_table()
    mask = UInt32(atoms.table.buckets - 1)
    found = Dict{UInt32, Vector{String}}()
    i = 0
    while true
        i += 1
        s = "lk_a2_chain_$i"
        v = LK.MurmurHashAligned2(_a2_bytes(s), length(s), LK.MURMUR_SEED) & mask
        group = get!(found, v, String[])
        push!(group, s)
        if length(group) == 3
            a1 = _a2_new(atoms, group[1])
            a2 = _a2_new(atoms, group[2])
            a3 = _a2_new(atoms, group[3])
            return (atoms, a1, a2, a3, Int(v) + 1)
        end
    end
end

const _A2_BLOB = LK.PL_blob_t(UInt32(0), "lk_atom2_blob")         # not unique, not text, copies its text

"The words of a table's atoms that are marked."
_a2_marked(atoms) = [
    i for i in 1:(atoms.highest - 1) if
    LK.ATOM_IS_MARKED(LK.fetchAtomArray(atoms, i).references)
]

@testset "ATOM_IS_MARKED and ATOM_PRE_DESTROY_REFERENCE (pl-incl.h)" begin
    @test LK.ATOM_IS_MARKED(LK.ATOM_MARKED_REFERENCE)
    @test LK.ATOM_IS_MARKED(UInt32(7) | LK.ATOM_MARKED_REFERENCE | LK.ATOM_VALID_REFERENCE)
    @test !LK.ATOM_IS_MARKED(UInt32(0))
    @test !LK.ATOM_IS_MARKED(LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE)
    @test !LK.ATOM_IS_MARKED(LK.ATOM_DESTROY_REFERENCE)
    # (ATOM_DESTROY_REFERENCE|ATOM_RESERVED_REFERENCE): the valid bit is off, so the atom reads as not valid
    @test LK.ATOM_PRE_DESTROY_REFERENCE == (UInt32(0x1) << 28) | (UInt32(0x1) << 31)
    @test !LK.ATOM_IS_VALID(LK.ATOM_PRE_DESTROY_REFERENCE)
    @test LK.ATOM_IS_RESERVED(LK.ATOM_PRE_DESTROY_REFERENCE)
    @test !LK.ATOM_IS_FREE(LK.ATOM_PRE_DESTROY_REFERENCE)
end

@testset "sub_size, del_type_live, add_type_units (pl-atom.c)" begin
    @test LK.sub_size(5, 3) == 2
    @test LK.sub_size(3, 3) == 0                                    # `old > units ? old-units : 0`
    @test LK.sub_size(3, 5) == 0                                    # no wrap
    @test LK.sub_size(0, 0) == 0
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_stat_probe")
    reg = LK._blob_registration(atoms, LK.text_atom)
    live0, space0 = reg.live, reg.space
    LK.del_type_live(reg, a)
    @test reg.live == live0 - 1
    @test reg.space == space0 - a.length
    reg.space = 2                                                   # a length can exceed the space: no wrap
    LK.del_type_live(reg, a)
    @test reg.space == 0
    @test reg.live == live0 - 2
    reg.unregistered = 0
    LK.add_type_units(reg, a)                                       # `if ( type->gc_margin )`: none declared
    @test reg.unregistered == 0
    reg.gc_margin = 10
    LK.add_type_units(reg, a)
    @test reg.unregistered == a.length
    LK.add_type_units(reg, a)
    @test reg.unregistered == 2 * a.length
end

@testset "markAtom: valid atoms above the built-ins only (pl-atom.c)" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_mark_probe")
    w = a.atom
    @test LK.indexAtom(w) == atoms.builtin                          # the first atom past the built-ins is markable
    refs0 = a.references
    LK.markAtom(atoms, w)
    @test LK.ATOM_IS_MARKED(a.references)
    @test a.references == refs0 | LK.ATOM_MARKED_REFERENCE          # nothing else changes
    LK.markAtom(atoms, w)                                           # marked already: unchanged
    @test a.references == refs0 | LK.ATOM_MARKED_REFERENCE
    # a built-in atom is in the locked range
    text = LK.atomValue(atoms, LK.builtin_atom("text"))
    before = text.references
    LK.markAtom(atoms, LK.builtin_atom("text"))
    @test text.references == before
    # the last built-in: index builtin-1
    last_builtin = LK.fetchAtomArray(atoms, atoms.builtin - 1)
    before = last_builtin.references
    LK.markAtom(atoms, last_builtin.atom)
    @test last_builtin.references == before
    # a word that is no atom (an index above `highest`): nothing happens
    far = (UInt64(atoms.highest + 100) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test LK.markAtom(atoms, far) === nothing
    # an index in a block that was never allocated: only the range test keeps markAtom from reading it
    @test LK.markAtom(atoms, (UInt64(1) << 40 << LK.LMASK_BITS) | LK.TAG_ATOM) === nothing
    @test _a2_marked(atoms) == [LK.indexAtom(w)]
    # an atom that is not valid (a free or destroyed slot) is not marked
    b = _a2_new(atoms, "lk_a2_mark_probe2")
    b.references = LK.ATOM_DESTROY_REFERENCE
    LK.markAtom(atoms, b.atom)
    @test b.references == LK.ATOM_DESTROY_REFERENCE
end

@testset "unmarkAtoms: clears every mark from the first non-built-in, across blocks (pl-atom.c)" begin
    atoms = _a2_table()
    ws = [_a2_new(atoms, "lk_a2_unmark_$i").atom for i in 1:1500]   # indexes 1067..2566: blocks 10 and 11
    @test LK.indexAtom(ws[end]) > 2048
    for w in ws
        LK.markAtom(atoms, w)
    end
    @test length(_a2_marked(atoms)) == 1500
    # a built-in atom's mark is not touched: the sweep starts at `builtin`
    text = LK.atomValue(atoms, LK.builtin_atom("text"))
    text.references |= LK.ATOM_MARKED_REFERENCE
    @test LK.unmarkAtoms(atoms) === nothing
    @test _a2_marked(atoms) == [LK.indexAtom(LK.builtin_atom("text"))]
    @test LK.ATOM_IS_MARKED(text.references)
    for w in (ws[1], ws[1000], ws[end])
        @test LK.atomValue(atoms, w).references == _A2_ZERO_REFS    # the count and flags stay
    end
    text.references &= ~LK.ATOM_MARKED_REFERENCE
    @test isempty(_a2_marked(atoms))
end

@testset "maybe_free_atom_tables and PL_agc_hook (pl-atom.c)" begin
    atoms = _a2_table()
    t = atoms.table
    @test LK.maybe_free_atom_tables(atoms) === nothing
    @test atoms.table === t                                         # no previous table is kept here
    slot = Ref{Union{Nothing, Function}}(nothing)
    f(w) = true
    g(w) = false
    @test LK.PL_agc_hook(slot, f) === nothing                       # the old hook
    @test slot[] === f
    @test LK.PL_agc_hook(slot, g) === f
    @test slot[] === g
    @test LK.PL_agc_hook(slot, nothing) === g
    @test slot[] === nothing
end

@testset "compare_unavailable: text, then length, then identity (pl-atom.c)" begin
    atoms = _a2_table()
    mk(bytes) = first(LK.lookupBlob(atoms, bytes, length(bytes), _A2_BLOB))
    ab, ac, abc, empty = mk(_a2_bytes("ab")),
    mk(_a2_bytes("ac")), mk(_a2_bytes("abc")),
    mk(UInt8[])
    hi, lo = mk(UInt8[0x80]), mk(UInt8[0x7f])
    @test LK.compare_unavailable(atoms, ab, ac) == LK.CMP_LESS
    @test LK.compare_unavailable(atoms, ac, ab) == LK.CMP_GREATER
    @test LK.compare_unavailable(atoms, ab, abc) == LK.CMP_LESS     # equal prefix: the shorter first
    @test LK.compare_unavailable(atoms, abc, ab) == LK.CMP_GREATER
    @test LK.compare_unavailable(atoms, abc, ac) == LK.CMP_LESS     # the text decides before the length
    @test LK.compare_unavailable(atoms, ac, abc) == LK.CMP_GREATER
    @test LK.compare_unavailable(atoms, empty, ab) == LK.CMP_LESS
    @test LK.compare_unavailable(atoms, ab, empty) == LK.CMP_GREATER
    @test LK.compare_unavailable(atoms, hi, lo) == LK.CMP_GREATER   # memcmp: unsigned bytes
    @test LK.compare_unavailable(atoms, lo, hi) == LK.CMP_LESS
    @test LK.compare_unavailable(atoms, ab, ab) == LK.CMP_EQUAL
    ab2 = mk(_a2_bytes("ab"))                                       # a distinct blob, equal text
    @test ab2 != ab
    @test LK.compare_unavailable(atoms, ab, ab2) ==
        (ab < ab2 ? LK.CMP_LESS : LK.CMP_GREATER)
    @test LK.compare_unavailable(atoms, ab2, ab) ==
        (ab2 < ab ? LK.CMP_LESS : LK.CMP_GREATER)
    @test LK.compare_unavailable(atoms, ab, ab2) == -LK.compare_unavailable(atoms, ab2, ab)
end

@testset "findAtomSelf and checkAtoms_src (pl-atom.c)" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_check_probe")
    @test LK.findAtomSelf(atoms, a)
    @test all(
        i -> LK.findAtomSelf(atoms, LK.fetchAtomArray(atoms, i)), 1:(atoms.builtin - 1)
    )
    io = IOBuffer()
    @test LK.checkAtoms_src(atoms, io, "f.jl:", 7) == 0             # a sound table: no error, no output
    @test isempty(take!(io))
    # an atom off its chain is reported ("cannot find self") but is not counted as an error
    v = Int(a.hash_value & UInt32(atoms.table.buckets - 1)) + 1
    saved = atoms.table.table[v]
    atoms.table.table[v] = a.next                                   # `a` is the head: unlink it
    @test !LK.findAtomSelf(atoms, a)
    @test LK.checkAtoms_src(atoms, io, "f.jl:", 7) == 0
    out = String(take!(io))
    @test occursin("f.jl:7: cannot find self", out)
    @test occursin("index $(LK.indexAtom(a.atom))", out)
    atoms.table.table[v] = saved
    @test LK.findAtomSelf(atoms, a)
    # a valid atom without a name is an error, with its index and file:line in the message
    b = _a2_new(atoms, "lk_a2_check_probe2")
    name = b.name
    b.name = UInt8[]
    @test LK.checkAtoms_src(atoms, io, "g.jl:", 9) == 1
    out = String(take!(io))
    @test occursin("g.jl:9: invalid atom at index $(LK.indexAtom(b.atom))", out)
    b.name = name
    a.references = LK.ATOM_DESTROY_REFERENCE                       # not valid: skipped
    a.name = UInt8[]
    @test LK.checkAtoms_src(atoms, io, "h.jl:", 1) == 0
    @test isempty(take!(io))
end

@testset "invalidateAtom: the references word, the hooks, the hash chain (pl-atom.c)" begin
    atoms = _a2_table()
    invalid = LK.atom[]
    a = _a2_new(atoms, "lk_a2_inv_probe")
    reg = LK._blob_registration(atoms, LK.text_atom)
    ref = a.references
    # a changed references word (another thread's bump) refuses, and changes nothing
    @test !LK.invalidateAtom(atoms, a, ref + UInt32(1), invalid, nothing, nothing)
    @test a.references == ref && isempty(invalid) && LK.findAtomSelf(atoms, a)
    live0, space0, len = reg.live, reg.space, a.length
    @test LK.invalidateAtom(atoms, a, ref, invalid, nothing, nothing)
    @test a.references == LK.ATOM_DESTROY_REFERENCE
    @test a.length == 0
    @test invalid == [a]
    @test !LK.findAtomSelf(atoms, a)                                # off the chain
    @test reg.live == live0 - 1 && reg.space == space0 - len        # del_type_live, before the length is cleared
    @test LK.lookupAtom(atoms, _a2_bytes("lk_a2_inv_probe")) != a.atom    # a new atom now
    # the newest invalidated atom is the last of the vector (upstream's head of the list)
    b = _a2_new(atoms, "lk_a2_inv_probe_b")
    @test LK.invalidateAtom(atoms, b, b.references, invalid, nothing, nothing)
    @test invalid[end] === b && invalid[1] === a && length(invalid) == 2
    # the type's release hook decides, and gets the atom word; it is the only hook asked when given
    asked = UInt64[]
    c = _a2_new(atoms, "lk_a2_inv_probe_c")
    refc = c.references
    live0 = reg.live
    @test !LK.invalidateAtom(
        atoms, c, refc, invalid, w -> (push!(asked, w); false), w -> true
    )
    @test asked == [c.atom]
    @test c.references == refc && LK.findAtomSelf(atoms, c) && reg.live == live0 &&
        length(invalid) == 2
    @test LK.invalidateAtom(
        atoms, c, refc, invalid, w -> (push!(asked, w); true), w -> false
    )
    @test asked == [c.atom, c.atom]
    @test c.references == LK.ATOM_DESTROY_REFERENCE && invalid[end] === c
    # without a release hook, the GC hook decides: `no` keeps the atom
    d = _a2_new(atoms, "lk_a2_inv_probe_d")
    refd = d.references
    @test !LK.invalidateAtom(
        atoms, d, refd, invalid, nothing, w -> (push!(asked, w); false)
    )
    @test asked[end] == d.atom
    @test d.references == refd && LK.findAtomSelf(atoms, d)
    @test LK.invalidateAtom(atoms, d, refd, invalid, nothing, w -> true)
    @test d.references == LK.ATOM_DESTROY_REFERENCE && length(invalid) == 4
    # a blob that is not unique is on no chain: nothing to unlink, and the chains are untouched
    w, _ = LK.lookupBlob(atoms, _a2_bytes("x"), 1, _A2_BLOB)
    e = LK.atomValue(atoms, w)
    e.references = _A2_ZERO_REFS
    before = copy(atoms.table.table)
    @test LK.invalidateAtom(atoms, e, e.references, invalid, nothing, nothing)
    @test atoms.table.table == before
    @test e.references == LK.ATOM_DESTROY_REFERENCE && invalid[end] === e
end

@testset "invalidateAtom unlinks the head, a middle and the tail of a hash chain (pl-atom.c)" begin
    atoms, a1, a2, a3, v = _a2_chain()
    @test atoms.table.table[v] === a3 && a3.next === a2 && a2.next === a1
    below = a1.next
    invalid = LK.atom[]
    @test LK.invalidateAtom(atoms, a2, a2.references, invalid, nothing, nothing)      # the middle
    @test atoms.table.table[v] === a3 && a3.next === a1 && a1.next === below
    @test LK.findAtomSelf(atoms, a1) && LK.findAtomSelf(atoms, a3)
    atoms, a1, a2, a3, v = _a2_chain()
    @test LK.invalidateAtom(atoms, a3, a3.references, LK.atom[], nothing, nothing)    # the head
    @test atoms.table.table[v] === a2 && a2.next === a1
    atoms, a1, a2, a3, v = _a2_chain()
    below = a1.next
    @test LK.invalidateAtom(atoms, a1, a1.references, LK.atom[], nothing, nothing)    # the tail of the three
    @test atoms.table.table[v] === a3 && a3.next === a2 && a2.next === below
end

@testset "destroyAtom: the slot is free for reuse and no_hole_before follows (pl-atom.c)" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_destroy_probe")
    index = LK.indexAtom(a.atom)
    invalid = LK.atom[]
    @test LK.invalidateAtom(atoms, a, a.references, invalid, nothing, nothing)
    atoms.no_hole_before = index + 50
    @test LK.destroyAtom(atoms, a)
    @test String(copy(a.name)) == "<reclaimed>"
    @test a.type === LK.ATOM_TYPE_INVALID
    @test a.references == 0
    @test atoms.no_hole_before == index                             # lowered to the hole
    @test LK.ATOM_IS_FREE(a.references)
    b = _a2_new(atoms, "lk_a2_destroy_probe_b")                     # takes the hole
    @test LK.indexAtom(b.atom) == index
    c = _a2_new(atoms, "lk_a2_destroy_probe_c")
    d = _a2_new(atoms, "lk_a2_destroy_probe_d")
    LK.invalidateAtom(atoms, c, c.references, invalid, nothing, nothing)
    LK.invalidateAtom(atoms, d, d.references, invalid, nothing, nothing)
    atoms.no_hole_before = 3                                        # lower than the slot: unchanged
    @test LK.destroyAtom(atoms, c)
    @test atoms.no_hole_before == 3
    atoms.no_hole_before = LK.indexAtom(d.atom)                     # the slot itself: unchanged
    @test LK.destroyAtom(atoms, d) && atoms.no_hole_before == LK.indexAtom(d.atom)
end

@testset "collectAtoms: the sweep from the first non-built-in (pl-atom.c)" begin
    atoms = _a2_table()
    builtin_refs = [LK.fetchAtomArray(atoms, i).references for i in 1:(atoms.builtin - 1)]
    invalid = LK.atom[]
    garbage = _a2_new(atoms, "lk_a2_gc_garbage")                   # count 0, not marked: reclaimed
    marked = _a2_new(atoms, "lk_a2_gc_marked")                     # count 0, marked: kept, mark cleared
    held = _a2_new(atoms, "lk_a2_gc_held")                         # count 1: kept
    held.references = _A2_ZERO_REFS + UInt32(1)
    held_marked = _a2_new(atoms, "lk_a2_gc_held_marked")           # count 2, marked: kept, mark cleared
    held_marked.references = _A2_ZERO_REFS + UInt32(2)
    LK.markAtom(atoms, marked.atom)
    LK.markAtom(atoms, held_marked.atom)
    reg = LK._blob_registration(atoms, LK.text_atom)
    reg.gc_margin = 10
    reg.unregistered = 99                                          # recomputed by the sweep
    reg.non_garbage = 77
    atoms.non_garbage = 88                                         # set with `unregistered` by the sweep (pl-atom.c: both = unregistered)
    gindex = LK.indexAtom(garbage.atom)
    glen = garbage.length
    mlen = marked.length
    @test LK.collectAtoms(atoms, invalid, nothing, nothing) == 1
    @test isempty(invalid)                                         # destroyed, not only invalidated
    @test garbage.type === LK.ATOM_TYPE_INVALID && garbage.references == 0
    @test String(copy(garbage.name)) == "<reclaimed>"
    @test atoms.no_hole_before == gindex
    @test marked.references == _A2_ZERO_REFS                       # mark cleared, count 0
    @test held.references == _A2_ZERO_REFS + UInt32(1)
    @test held_marked.references == _A2_ZERO_REFS + UInt32(2)      # mark cleared
    @test isempty(_a2_marked(atoms))
    @test LK.findAtomSelf(atoms, marked) && LK.findAtomSelf(atoms, held)
    @test atoms.unregistered == 1                                  # only `marked` is a count-0 survivor
    @test atoms.non_garbage == 1                                   # GD->atoms.non_garbage
    @test reg.unregistered == mlen && reg.non_garbage == mlen      # add_type_units for it, margin 10
    @test glen > 0
    # the built-in atoms are untouched, though their count is 0 and they are not marked
    @test [LK.fetchAtomArray(atoms, i).references for i in 1:(atoms.builtin - 1)] ==
        builtin_refs
    @test LK.lookupAtom(atoms, _a2_bytes("text")) == LK.builtin_atom("text")
    # the reclaimed slot is reused by the next new atom
    n = LK.lookupAtom(atoms, _a2_bytes("lk_a2_gc_new"))
    @test LK.indexAtom(n) == gindex
    # a second sweep: `marked` lost its mark and has no reference, `n` has one, `held*` have counts
    @test LK.collectAtoms(atoms, invalid, nothing, nothing) == 1
    @test marked.type === LK.ATOM_TYPE_INVALID && atoms.unregistered == 0 &&
        atoms.non_garbage == 0
    @test LK.collectAtoms(atoms, invalid, nothing, nothing) == 0
end

@testset "collectAtoms: a type without gc_margin counts no units; a hook that says no keeps the atom" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_gc_nomargin")
    b = _a2_new(atoms, "lk_a2_gc_nomargin_b")
    LK.markAtom(atoms, b.atom)
    reg = LK._blob_registration(atoms, LK.text_atom)
    reg.unregistered = 5
    asked = UInt64[]
    @test LK.collectAtoms(atoms, LK.atom[], nothing, w -> (push!(asked, w); false)) == 0
    @test asked == [a.atom]                                        # the hook is asked about the unmarked one only
    @test a.references == _A2_ZERO_REFS && LK.findAtomSelf(atoms, a)
    @test a.type === LK.text_atom
    @test reg.unregistered == 0 && reg.non_garbage == 0            # gc_margin 0: no units
    @test atoms.unregistered == 1                                  # `b`, the only one counted
    # the same sweep with a release hook that agrees reclaims `a`
    LK.markAtom(atoms, b.atom)
    @test LK.collectAtoms(atoms, LK.atom[], w -> true, nothing) == 1
    @test a.type === LK.ATOM_TYPE_INVALID
end

@testset "collectAtoms over two blocks of the atom array (pl-atom.c)" begin
    atoms = _a2_table()
    ws = [_a2_new(atoms, "lk_a2_gcblk_$i").atom for i in 1:1500]
    @test LK.indexAtom(ws[1]) < 2048 <= LK.indexAtom(ws[end])
    kept = Set(ws[i] for i in 1:7:1500)
    for w in kept
        LK.markAtom(atoms, w)
    end
    @test LK.collectAtoms(atoms, LK.atom[], nothing, nothing) == 1500 - length(kept)
    for w in ws
        a = LK.atomValue(atoms, w)
        if w in kept
            @test a.references == _A2_ZERO_REFS && LK.findAtomSelf(atoms, a)
        else
            @test a.type === LK.ATOM_TYPE_INVALID && a.references == 0
        end
    end
    @test atoms.unregistered == length(kept)
    @test atoms.no_hole_before == LK.indexAtom(ws[2])              # the first reclaimed slot
    @test isempty(_a2_marked(atoms))
end

"An atom of text `prefix_i` whose hash chain is bucket `v` (1-based) of the table, new with count 0."
function _a2_in_bucket(atoms, v::Int, prefix::AbstractString)
    mask = UInt32(atoms.table.buckets - 1)
    i = 0
    while true
        i += 1
        s = "$(prefix)_$i"
        h = LK.MurmurHashAligned2(_a2_bytes(s), length(s), LK.MURMUR_SEED)
        Int(h & mask) + 1 == v && return _a2_new(atoms, s)
    end
end

@testset "resetListAtoms: `[|]` back to `.`, `[]` back to a text atom (pl-atom.c, --traditional)" begin
    for neighbours in (false, true)
        atoms = _a2_table()
        mask = UInt32(atoms.table.buckets - 1)
        dot = LK.atomValue(atoms, LK.builtin_atom("dot"))
        nil = LK.atomValue(atoms, LK.builtin_atom("nil"))
        @test String(dot.name[1:(dot.length)]) == "[|]"
        @test nil.type === LK.reserved_symbol
        @test LK.lookupAtom(atoms, _a2_bytes("[|]")) == LK.builtin_atom("dot")  # SWI-7: `[|]` IS the constructor
        vold = Int(dot.hash_value & mask) + 1
        vnew = Int(LK.MurmurHashAligned2(_a2_bytes("."), 1, LK.MURMUR_SEED) & mask) + 1
        x = y = nothing
        if neighbours                      # an atom above `[|]` in its chain, one in the chain `.` joins
            x = _a2_in_bucket(atoms, vold, "lk_a2_reset_x")
            y = _a2_in_bucket(atoms, vnew, "lk_a2_reset_y")
            @test x.next === dot
        end
        below, ynext = dot.next, atoms.table.table[vnew]
        @test LK.resetListAtoms(atoms)
        @test String(dot.name[1:(dot.length)]) == "."
        @test dot.length == 1
        @test dot.hash_value == LK.MurmurHashAligned2(_a2_bytes("."), 1, LK.MURMUR_SEED)
        @test nil.type === LK.text_atom
        # the chains: `.` heads its new bucket, over what was there; `[|]`'s old chain lost it
        @test atoms.table.table[vnew] === dot && dot.next === ynext
        neighbours && @test x.next === below
        neighbours && @test LK.findAtomSelf(atoms, x) && LK.findAtomSelf(atoms, y)
        # swipl --traditional: `.` is the constructor and `[]==[]` is `'[]'`
        @test LK.findAtomSelf(atoms, dot)
        @test LK.lookupAtom(atoms, _a2_bytes(".")) == LK.builtin_atom("dot")
        @test LK.lookupAtom(atoms, _a2_bytes("[|]")) != LK.builtin_atom("dot")
        @test LK.lookupAtom(atoms, _a2_bytes("[]")) == LK.builtin_atom("nil")
        @test all(
            i -> LK.findAtomSelf(atoms, LK.fetchAtomArray(atoms, i)), 1:(atoms.builtin - 1)
        )
        # idempotent
        @test LK.resetListAtoms(atoms)
        @test String(dot.name[1:(dot.length)]) == "." && nil.type === LK.text_atom
        @test LK.lookupAtom(atoms, _a2_bytes(".")) == LK.builtin_atom("dot")
    end
end
