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
    @atomic a.references = _A2_ZERO_REFS
    return a
end

"A table with three new atoms in one hash bucket: `(atoms, a1, a2, a3, v)`; the chain is a3, a2, a1, ..."
function _a2_chain()
    atoms = _a2_table()
    mask = UInt32((@atomic atoms.table).buckets - 1)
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
    i for i in 1:((@atomic atoms.highest) - 1) if
    LK.ATOM_IS_MARKED(@atomic LK.fetchAtomArray(atoms, i).references)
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

"What `sub_size` (pl-atom.c) leaves in a counter that holds `cnt` when `units` are taken off it."
function _atom2_sub_size(cnt::Int, units::Int)::Int
    reg = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
    @atomic reg.space = cnt
    LK.sub_size(reg, Val(:space), units)
    return @atomic reg.space
end

@testset "sub_size, del_type_live, add_type_units (pl-atom.c)" begin
    @test _atom2_sub_size(5, 3) == 2
    @test _atom2_sub_size(3, 3) == 0                                    # `old > units ? old-units : 0`
    @test _atom2_sub_size(3, 5) == 0                                    # no wrap
    @test _atom2_sub_size(0, 0) == 0
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_stat_probe")
    reg = LK._blob_registration(atoms, LK.text_atom)
    live0, space0 = (@atomic reg.live), (@atomic reg.space)
    LK.del_type_live(reg, a)
    @test (@atomic reg.live) == live0 - 1
    @test (@atomic reg.space) == space0 - a.length
    @atomic reg.space = 2                                                   # a length can exceed the space: no wrap
    LK.del_type_live(reg, a)
    @test (@atomic reg.space) == 0
    @test (@atomic reg.live) == live0 - 2
    @atomic reg.unregistered = 0
    LK.add_type_units(reg, a)                                       # `if ( type->gc_margin )`: none declared
    @test (@atomic reg.unregistered) == 0
    reg.gc_margin = 10
    LK.add_type_units(reg, a)
    @test (@atomic reg.unregistered) == a.length
    LK.add_type_units(reg, a)
    @test (@atomic reg.unregistered) == 2 * a.length
end

@testset "markAtom: valid atoms above the built-ins only (pl-atom.c)" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_mark_probe")
    w = a.atom
    @test LK.indexAtom(w) == atoms.builtin                          # the first atom past the built-ins is markable
    refs0 = @atomic a.references
    LK.markAtom(atoms, w)
    @test LK.ATOM_IS_MARKED(@atomic a.references)
    @test (@atomic a.references) == refs0 | LK.ATOM_MARKED_REFERENCE          # nothing else changes
    LK.markAtom(atoms, w)                                           # marked already: unchanged
    @test (@atomic a.references) == refs0 | LK.ATOM_MARKED_REFERENCE
    # a built-in atom is in the locked range
    text = LK.atomValue(atoms, LK.builtin_atom("text"))
    before = @atomic text.references
    LK.markAtom(atoms, LK.builtin_atom("text"))
    @test (@atomic text.references) == before
    # the last built-in: index builtin-1
    last_builtin = LK.fetchAtomArray(atoms, atoms.builtin - 1)
    before = @atomic last_builtin.references
    LK.markAtom(atoms, last_builtin.atom)
    @test (@atomic last_builtin.references) == before
    # a word that is no atom (an index above `highest`): nothing happens
    far = (UInt64((@atomic atoms.highest) + 100) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test LK.markAtom(atoms, far) === nothing
    # an index in a block that was never allocated: only the range test keeps markAtom from reading it
    @test LK.markAtom(atoms, (UInt64(1) << 40 << LK.LMASK_BITS) | LK.TAG_ATOM) === nothing
    @test _a2_marked(atoms) == [LK.indexAtom(w)]
    # an atom that is not valid (a free or destroyed slot) is not marked
    b = _a2_new(atoms, "lk_a2_mark_probe2")
    @atomic b.references = LK.ATOM_DESTROY_REFERENCE
    LK.markAtom(atoms, b.atom)
    @test (@atomic b.references) == LK.ATOM_DESTROY_REFERENCE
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
    @atomic text.references |= LK.ATOM_MARKED_REFERENCE
    @test LK.unmarkAtoms(atoms) === nothing
    @test _a2_marked(atoms) == [LK.indexAtom(LK.builtin_atom("text"))]
    @test LK.ATOM_IS_MARKED(@atomic text.references)
    for w in (ws[1], ws[1000], ws[end])
        @test (@atomic LK.atomValue(atoms, w).references) == _A2_ZERO_REFS    # the count and flags stay
    end
    @atomic text.references &= ~LK.ATOM_MARKED_REFERENCE
    @test isempty(_a2_marked(atoms))
end

_a2_hook_yes(::UInt64)::Cint = Cint(1)
_a2_hook_no(::UInt64)::Cint = Cint(0)

@testset "maybe_free_atom_tables and PL_agc_hook (pl-atom.c)" begin
    atoms = _a2_table()
    t = (@atomic atoms.table)
    @test LK.maybe_free_atom_tables(atoms) === nothing
    @test (@atomic atoms.table) === t                                         # no previous table is kept here
    f = @cfunction(_a2_hook_yes, Cint, (UInt64,))
    g = @cfunction(_a2_hook_no, Cint, (UInt64,))
    @test f != g && atoms.gc_hook == C_NULL                         # a fresh table has no hook
    @test LK.PL_agc_hook(atoms, f) == C_NULL                        # the old hook
    @test atoms.gc_hook == f
    @test LK.PL_agc_hook(atoms, g) == f
    @test atoms.gc_hook == g
    @test LK.PL_agc_hook(atoms, C_NULL) == g
    @test atoms.gc_hook == C_NULL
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
    v = Int(a.hash_value & UInt32((@atomic atoms.table).buckets - 1)) + 1
    saved = @atomic((@atomic atoms.table).table[v])
    @atomic (@atomic atoms.table).table[v] = @atomic a.next                                   # `a` is the head: unlink it
    @test !LK.findAtomSelf(atoms, a)
    @test LK.checkAtoms_src(atoms, io, "f.jl:", 7) == 0
    out = String(take!(io))
    @test occursin("f.jl:7: cannot find self", out)
    @test occursin("index $(LK.indexAtom(a.atom))", out)
    @atomic (@atomic atoms.table).table[v] = saved
    @test LK.findAtomSelf(atoms, a)
    # a valid atom without a name is an error, with its index and file:line in the message
    b = _a2_new(atoms, "lk_a2_check_probe2")
    name = b.name
    b.name = UInt8[]
    @test LK.checkAtoms_src(atoms, io, "g.jl:", 9) == 1
    out = String(take!(io))
    @test occursin("g.jl:9: invalid atom at index $(LK.indexAtom(b.atom))", out)
    b.name = name
    @atomic a.references = LK.ATOM_DESTROY_REFERENCE                       # not valid: skipped
    a.name = UInt8[]
    @test LK.checkAtoms_src(atoms, io, "h.jl:", 1) == 0
    @test isempty(take!(io))
end

@testset "invalidateAtom: the references word, the hooks, the hash chain (pl-atom.c)" begin
    atoms = _a2_table()
    invalid = LK.atom[]
    a = _a2_new(atoms, "lk_a2_inv_probe")
    reg = LK._blob_registration(atoms, LK.text_atom)
    ref = @atomic a.references
    # a changed references word (another thread's bump) refuses, and changes nothing
    @test !LK.invalidateAtom(atoms, a, ref + UInt32(1), invalid, nothing, nothing)
    @test (@atomic a.references) == ref && isempty(invalid) && LK.findAtomSelf(atoms, a)
    live0, space0, len = (@atomic reg.live), (@atomic reg.space), a.length
    @test LK.invalidateAtom(atoms, a, ref, invalid, nothing, nothing)
    @test (@atomic a.references) == LK.ATOM_DESTROY_REFERENCE
    @test a.length == 0
    @test invalid == [a]
    @test !LK.findAtomSelf(atoms, a)                                # off the chain
    @test (@atomic reg.live) == live0 - 1 && (@atomic reg.space) == space0 - len        # del_type_live, before the length is cleared
    @test LK.lookupAtom(atoms, _a2_bytes("lk_a2_inv_probe")) != a.atom    # a new atom now
    # the newest invalidated atom is the last of the vector (upstream's head of the list)
    b = _a2_new(atoms, "lk_a2_inv_probe_b")
    @test LK.invalidateAtom(atoms, b, (@atomic b.references), invalid, nothing, nothing)
    @test invalid[end] === b && invalid[1] === a && length(invalid) == 2
    # the type's release hook decides, and gets the atom word; it is the only hook asked when given
    asked = UInt64[]
    c = _a2_new(atoms, "lk_a2_inv_probe_c")
    refc = @atomic c.references
    live0 = @atomic reg.live
    @test !LK.invalidateAtom(
        atoms, c, refc, invalid, w -> (push!(asked, w); false), w -> true
    )
    @test asked == [c.atom]
    @test (@atomic c.references) == refc && LK.findAtomSelf(atoms, c)
    @test (@atomic reg.live) == live0 && length(invalid) == 2
    @test LK.invalidateAtom(
        atoms, c, refc, invalid, w -> (push!(asked, w); true), w -> false
    )
    @test asked == [c.atom, c.atom]
    @test (@atomic c.references) == LK.ATOM_DESTROY_REFERENCE && invalid[end] === c
    # without a release hook, the GC hook decides: `no` keeps the atom
    d = _a2_new(atoms, "lk_a2_inv_probe_d")
    refd = @atomic d.references
    @test !LK.invalidateAtom(
        atoms, d, refd, invalid, nothing, w -> (push!(asked, w); false)
    )
    @test asked[end] == d.atom
    @test (@atomic d.references) == refd && LK.findAtomSelf(atoms, d)
    @test LK.invalidateAtom(atoms, d, refd, invalid, nothing, w -> true)
    @test (@atomic d.references) == LK.ATOM_DESTROY_REFERENCE && length(invalid) == 4
    # a blob that is not unique is on no chain: nothing to unlink, and the chains are untouched
    w, _ = LK.lookupBlob(atoms, _a2_bytes("x"), 1, _A2_BLOB)
    e = LK.atomValue(atoms, w)
    @atomic e.references = _A2_ZERO_REFS
    before = [
        @atomic((@atomic atoms.table).table[i]) for i in 1:((@atomic atoms.table).buckets)
    ]
    @test LK.invalidateAtom(atoms, e, (@atomic e.references), invalid, nothing, nothing)
    @test all(i -> before[i] === @atomic((@atomic atoms.table).table[i]), eachindex(before))
    @test (@atomic e.references) == LK.ATOM_DESTROY_REFERENCE && invalid[end] === e
end

@testset "invalidateAtom unlinks the head, a middle and the tail of a hash chain (pl-atom.c)" begin
    atoms, a1, a2, a3, v = _a2_chain()
    @test @atomic((@atomic atoms.table).table[v]) === a3 && (@atomic a3.next) === a2 &&
        (@atomic a2.next) === a1
    below = (@atomic a1.next)
    invalid = LK.atom[]
    @test LK.invalidateAtom(atoms, a2, (@atomic a2.references), invalid, nothing, nothing)      # the middle
    @test @atomic((@atomic atoms.table).table[v]) === a3 && (@atomic a3.next) === a1 &&
        (@atomic a1.next) === below
    @test LK.findAtomSelf(atoms, a1) && LK.findAtomSelf(atoms, a3)
    atoms, a1, a2, a3, v = _a2_chain()
    @test LK.invalidateAtom(atoms, a3, (@atomic a3.references), LK.atom[], nothing, nothing)    # the head
    @test @atomic((@atomic atoms.table).table[v]) === a2 && (@atomic a2.next) === a1
    atoms, a1, a2, a3, v = _a2_chain()
    below = (@atomic a1.next)
    @test LK.invalidateAtom(atoms, a1, (@atomic a1.references), LK.atom[], nothing, nothing)    # the tail of the three
    @test @atomic((@atomic atoms.table).table[v]) === a3 && (@atomic a3.next) === a2 &&
        (@atomic a2.next) === below
end

@testset "destroyAtom: the slot is free for reuse and no_hole_before follows (pl-atom.c)" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_destroy_probe")
    index = LK.indexAtom(a.atom)
    invalid = LK.atom[]
    @test LK.invalidateAtom(atoms, a, (@atomic a.references), invalid, nothing, nothing)
    atoms.no_hole_before = index + 50
    @test LK.destroyAtom(atoms, a)
    @test String(copy(a.name)) == "<reclaimed>"
    @test a.type === LK.ATOM_TYPE_INVALID
    @test (@atomic a.references) == 0
    @test atoms.no_hole_before == index                             # lowered to the hole
    @test LK.ATOM_IS_FREE(@atomic a.references)
    b = _a2_new(atoms, "lk_a2_destroy_probe_b")                     # takes the hole
    @test LK.indexAtom(b.atom) == index
    c = _a2_new(atoms, "lk_a2_destroy_probe_c")
    d = _a2_new(atoms, "lk_a2_destroy_probe_d")
    LK.invalidateAtom(atoms, c, (@atomic c.references), invalid, nothing, nothing)
    LK.invalidateAtom(atoms, d, (@atomic d.references), invalid, nothing, nothing)
    atoms.no_hole_before = 3                                        # lower than the slot: unchanged
    @test LK.destroyAtom(atoms, c)
    @test atoms.no_hole_before == 3
    atoms.no_hole_before = LK.indexAtom(d.atom)                     # the slot itself: unchanged
    @test LK.destroyAtom(atoms, d) && atoms.no_hole_before == LK.indexAtom(d.atom)
end

@testset "collectAtoms: the sweep from the first non-built-in (pl-atom.c)" begin
    atoms = _a2_table()
    refs_of(i) = @atomic LK.fetchAtomArray(atoms, i).references
    builtin_refs = map(refs_of, 1:(atoms.builtin - 1))
    invalid = LK.atom[]
    garbage = _a2_new(atoms, "lk_a2_gc_garbage")                   # count 0, not marked: reclaimed
    marked = _a2_new(atoms, "lk_a2_gc_marked")                     # count 0, marked: kept, mark cleared
    held = _a2_new(atoms, "lk_a2_gc_held")                         # count 1: kept
    @atomic held.references = _A2_ZERO_REFS + UInt32(1)
    held_marked = _a2_new(atoms, "lk_a2_gc_held_marked")           # count 2, marked: kept, mark cleared
    @atomic held_marked.references = _A2_ZERO_REFS + UInt32(2)
    LK.markAtom(atoms, marked.atom)
    LK.markAtom(atoms, held_marked.atom)
    reg = LK._blob_registration(atoms, LK.text_atom)
    reg.gc_margin = 10
    @atomic reg.unregistered = 99                                          # recomputed by the sweep
    reg.non_garbage = 77
    atoms.non_garbage = 88                                         # set with `unregistered` by the sweep (pl-atom.c: both = unregistered)
    gindex = LK.indexAtom(garbage.atom)
    glen = garbage.length
    mlen = marked.length
    @test LK.collectAtoms(atoms, invalid, nothing, nothing) == 1
    @test isempty(invalid)                                         # destroyed, not only invalidated
    @test garbage.type === LK.ATOM_TYPE_INVALID && (@atomic garbage.references) == 0
    @test String(copy(garbage.name)) == "<reclaimed>"
    @test atoms.no_hole_before == gindex
    @test (@atomic marked.references) == _A2_ZERO_REFS                       # mark cleared, count 0
    @test (@atomic held.references) == _A2_ZERO_REFS + UInt32(1)
    @test (@atomic held_marked.references) == _A2_ZERO_REFS + UInt32(2)      # mark cleared
    @test isempty(_a2_marked(atoms))
    @test LK.findAtomSelf(atoms, marked) && LK.findAtomSelf(atoms, held)
    @test (@atomic atoms.unregistered) == 1                                  # only `marked` is a count-0 survivor
    @test atoms.non_garbage == 1                                   # GD->atoms.non_garbage
    @test (@atomic reg.unregistered) == mlen && reg.non_garbage == mlen      # add_type_units for it, margin 10
    @test glen > 0
    # the built-in atoms are untouched, though their count is 0 and they are not marked
    @test map(refs_of, 1:(atoms.builtin - 1)) == builtin_refs
    @test LK.lookupAtom(atoms, _a2_bytes("text")) == LK.builtin_atom("text")
    # the reclaimed slot is reused by the next new atom
    n = LK.lookupAtom(atoms, _a2_bytes("lk_a2_gc_new"))
    @test LK.indexAtom(n) == gindex
    # a second sweep: `marked` lost its mark and has no reference, `n` has one, `held*` have counts
    @test LK.collectAtoms(atoms, invalid, nothing, nothing) == 1
    @test marked.type === LK.ATOM_TYPE_INVALID && (@atomic atoms.unregistered) == 0 &&
        atoms.non_garbage == 0
    @test LK.collectAtoms(atoms, invalid, nothing, nothing) == 0
end

@testset "collectAtoms: a type without gc_margin counts no units; a hook that says no keeps the atom" begin
    atoms = _a2_table()
    a = _a2_new(atoms, "lk_a2_gc_nomargin")
    b = _a2_new(atoms, "lk_a2_gc_nomargin_b")
    LK.markAtom(atoms, b.atom)
    reg = LK._blob_registration(atoms, LK.text_atom)
    @atomic reg.unregistered = 5
    asked = UInt64[]
    @test LK.collectAtoms(atoms, LK.atom[], nothing, w -> (push!(asked, w); false)) == 0
    @test asked == [a.atom]                                        # the hook is asked about the unmarked one only
    @test (@atomic a.references) == _A2_ZERO_REFS && LK.findAtomSelf(atoms, a)
    @test a.type === LK.text_atom
    @test (@atomic reg.unregistered) == 0 && reg.non_garbage == 0            # gc_margin 0: no units
    @test (@atomic atoms.unregistered) == 1                                  # `b`, the only one counted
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
            @test (@atomic a.references) == _A2_ZERO_REFS && LK.findAtomSelf(atoms, a)
        else
            @test a.type === LK.ATOM_TYPE_INVALID && (@atomic a.references) == 0
        end
    end
    @test (@atomic atoms.unregistered) == length(kept)
    @test atoms.no_hole_before == LK.indexAtom(ws[2])              # the first reclaimed slot
    @test isempty(_a2_marked(atoms))
end

"An atom of text `prefix_i` whose hash chain is bucket `v` (1-based) of the table, new with count 0."
function _a2_in_bucket(atoms, v::Int, prefix::AbstractString)
    mask = UInt32((@atomic atoms.table).buckets - 1)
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
        mask = UInt32((@atomic atoms.table).buckets - 1)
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
            @test (@atomic x.next) === dot
        end
        below, ynext = (@atomic dot.next), @atomic((@atomic atoms.table).table[vnew])
        @test LK.resetListAtoms(atoms)
        @test String(dot.name[1:(dot.length)]) == "."
        @test dot.length == 1
        @test dot.hash_value == LK.MurmurHashAligned2(_a2_bytes("."), 1, LK.MURMUR_SEED)
        @test nil.type === LK.text_atom
        # the chains: `.` heads its new bucket, over what was there; `[|]`'s old chain lost it
        @test @atomic((@atomic atoms.table).table[vnew]) === dot &&
            (@atomic dot.next) === ynext
        neighbours && @test (@atomic x.next) === below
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
