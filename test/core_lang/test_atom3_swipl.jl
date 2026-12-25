# ORIGINAL: white-box cases of the dead blobs, the AGC wish, tracking and the cleanup of the atom table (src/pl-atom.jl, ATOM3); upstream has no unit test of these functions (its tests reach them through read_term/2,3 with blob(dead), garbage_collect_atoms/0 and halt), so each case is hand-written from the C of pl-atom.c at swipl-devel 18168e629eab, with its reason; the type name a dead blob records is the one swipl 10.1.20 answers
# test/core_lang/test_atom3_swipl.jl — ATOM3: write_unavailable, deadBlobType, blob_address, newDeadBlob, tracking,
# AGC_wanted, considerAGC, dbgAtomName, releaseReservedAtoms, cleanupAtoms (pl-atom.c), the blob types
# `unregistered_blob_atom` and `unavailable_blob`, and the helper `_atom_from_utf8`.
#   * the functions act on an `atoms_t` alone, so every case builds a fresh table (`do_init_atoms!`); the term-type
#     header below is the chunk's convention and no case reads a term;
#   * the type name of a dead blob was MEASURED on swipl 10.1.20 itself with
#     `read_term_from_atom(A, T, [blob(dead)]), blob(T, Ty)`: `<stream>(0x55c1e0)` -> stream, `<clause>(0x63c0850)` ->
#     clause, `<foo_bar>(a,b)` -> foo_bar, `<stream>(0x55c1e0, "é")` -> stream, `<stream>(0x55c1e0, '日本')` -> stream,
#     `<日本>(0x55c1e0)` -> 日本, `<é>(0x1)` -> é; `write(T)` prints the source text unchanged (the UTF-8 bytes are kept);
#     `<>(0x1)` is read as the compound `<>(1)` (no dead blob) and `<a>b>(0x1)` is a syntax error, so what the C does
#     with such a text (`<>`: the empty atom; `<a>b>`: the type `a`, the first `>`) is hand-derived from `deadBlobType`;
#   * `blob_address` is a static C function with no swipl answer to ask: its table is hand-written from the C
#     (`s[1] == '0'`, `s[2] == 'x'`, lower-case hex, `,` or `)`, a non-zero address, `e - s >= 4`);
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run): every kernel answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A3T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh atom table, as a database's (`do_init_atoms!`)."
_a3_table() = LK.do_init_atoms!(LK.atoms_t())
_a3_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))

"The `unavailable` blob read_term/2,3 makes of the UTF-8 text `s` (no live blob is looked for)."
_a3_dead(atoms, s::AbstractString) =
    LK.newDeadBlob(atoms, UInt64(0), _a3_bytes(s), ncodeunits(s), false, nothing)

"`(ok, bytes)`: what `write_unavailable` of blob `w` writes to a memory stream of encoding `enc`."
function _a3_written(atoms, w; enc=LK.ENC_UTF8)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    s.encoding = enc
    ok = LK.write_unavailable(atoms, s, w, 0)
    LK.Sclose(s)
    b = bufp[]
    return (ok, (b === nothing || sizep[] == 0) ? UInt8[] : b[1:sizep[]])
end

const _A3_OTHER = LK.PL_blob_t(UInt32(0), "lk_atom3_other")       # not unique, not text, copies its text

"The atom record of text atom `s` (new, with its one reference)."
_a3_text(atoms, s::AbstractString) = LK.atomValue(atoms, LK.lookupAtom(atoms, _a3_bytes(s)))

@testset "unregistered_blob_atom and unavailable_blob: flags and names (pl-atom.c)" begin
    @test LK.unregistered_blob_atom.name == "unregistered"
    @test LK.unregistered_blob_atom.flags == (LK.PL_BLOB_NOCOPY | LK.PL_BLOB_TEXT)
    @test LK.unavailable_blob.name == "unavailable"
    @test LK.unavailable_blob.flags == 0                         # neither unique, nor text, nor no-copy
    @test LK.unavailable_blob.flags & LK.PL_BLOB_UNIQUE == 0
    @test LK.unavailable_blob.flags & LK.PL_BLOB_TEXT == 0
    @test LK.unavailable_blob !== LK.text_atom
    @test LK.unavailable_blob !== LK.unregistered_blob_atom
end

@testset "PL_register_blob_type: one registration per type, whatever thread asks (pl-atom.c:586)" begin
    atoms = _a3_table()
    before = atoms.types
    n0 = length(before)
    kinds = [LK.PL_blob_t(UInt32(0), "s13divthr4_$i") for i in 1:20]
    tasks = [
        Threads.@spawn(
            LK.blob_registration[LK.PL_register_blob_type(atoms, k) for k in kinds]
        )
        for _ in 1:8
    ]
    rs = fetch.(tasks)
    @test length(atoms.types) == n0 + 20
    @test all(r -> all(i -> r[i] === rs[1][i], 1:20), rs)
    @test allunique([r.rank for r in rs[1]])
    @test all(r -> r.atom_name != 0, rs[1])
    @test length(before) == n0                          # a reader's list is not changed under it
end

@testset "newDeadBlob: a new, non-unique `unavailable` blob, registered on first use (pl-atom.c)" begin
    atoms = _a3_table()
    @test LK._blob_registration(atoms, LK.unavailable_blob) === nothing
    n0 = length(atoms.types)
    text = "<stream>(0x55c1e0)"
    w = _a3_dead(atoms, text)
    a = LK.atomValue(atoms, w)
    @test a.type === LK.unavailable_blob
    @test a.length == ncodeunits(text) == 18
    @test a.name == _a3_bytes(text)                              # no padding: the type is not text
    @test LK.ATOM_IS_VALID(@atomic a.references)
    reg = LK._blob_registration(atoms, LK.unavailable_blob)
    @test reg !== nothing
    @test length(atoms.types) == n0 + 1 && atoms.types[end] === reg
    @test reg.rank < 0 && reg.rank == atoms.nontext_rank         # a non-text type counts down
    @test reg.padding == 0
    @test reg.atom_name == LK.lookupAtom(atoms, _a3_bytes("unavailable"))
    @test (@atomic reg.live) == 1 && (@atomic reg.space) == 18
    # not unique: the same text again is another blob (and a text atom of that text is a third)
    w2 = _a3_dead(atoms, text)
    @test w2 != w
    @test LK.indexAtom(w2) > LK.indexAtom(w)
    @test (@atomic reg.live) == 2 && (@atomic reg.space) == 36
    @test LK.lookupAtom(atoms, _a3_bytes(text)) != w
    @test LK.lookupAtom(atoms, _a3_bytes(text)) != w2
    # the text is cut to `len` bytes
    bytes = _a3_bytes("<stream>(0x1)ZZZ")
    w3 = LK.newDeadBlob(atoms, UInt64(0), bytes, 13, false, nothing)
    a3 = LK.atomValue(atoms, w3)
    @test a3.length == 13 && a3.name == bytes[1:13]
    @test (@atomic reg.live) == 3 && (@atomic reg.space) == 36 + 13
    # an empty text is a blob too
    w4 = LK.newDeadBlob(atoms, UInt64(0), UInt8[], 0, false, nothing)
    @test LK.atomValue(atoms, w4).length == 0 &&
        LK.atomValue(atoms, w4).type === LK.unavailable_blob
    @test (@atomic reg.live) == 4
end

@testset "newDeadBlob with `resolve`: a live blob found by the lookup wins (pl-atom.c)" begin
    atoms = _a3_table()
    live = LK.lookupAtom(atoms, _a3_bytes("lk_a3_live_blob"))    # any word: the stub's answer
    bytes = _a3_bytes("<stream>(0x55c1e0)")
    tname = LK.lookupAtom(atoms, _a3_bytes("stream"))
    calls = Any[]
    found(t, text, len) = (push!(calls, (t, copy(text), len)); live)
    highest0 = @atomic atoms.highest
    # resolve: the stub is asked with the type name, the text and its length; no blob is made
    @test LK.newDeadBlob(atoms, tname, bytes, 18, true, found) == live
    @test calls == Any[(tname, bytes, 18)]
    @test (@atomic atoms.highest) == highest0
    @test LK._blob_registration(atoms, LK.unavailable_blob) === nothing   # lookupBlob was not reached
    # resolve, nothing found (0): a new blob
    none(t, text, len) = (push!(calls, (t, copy(text), len)); UInt64(0))
    empty!(calls)
    w = LK.newDeadBlob(atoms, tname, bytes, 18, true, none)
    @test length(calls) == 1
    @test w != live && w != 0
    @test LK.atomValue(atoms, w).type === LK.unavailable_blob
    @test LK.atomValue(atoms, w).name == bytes
    # not `resolve`: the stub is not asked
    empty!(calls)
    w2 = LK.newDeadBlob(atoms, tname, bytes, 18, false, found)
    @test isempty(calls)
    @test w2 != live && w2 != w
    @test LK.atomValue(atoms, w2).type === LK.unavailable_blob
    # `resolve` without a lookup: a new blob (nothing to ask)
    w3 = LK.newDeadBlob(atoms, tname, bytes, 18, true, nothing)
    @test LK.atomValue(atoms, w3).type === LK.unavailable_blob
    # the stub gets `len`, not the length of the vector
    bytes2 = _a3_bytes("<stream>(0x1)ZZZ")
    @test LK.newDeadBlob(atoms, tname, bytes2, 13, true, found) == live
    @test calls[end] == (tname, bytes2, 13)
    @test length(Set([live, w, w2, w3])) == 4
    # the stub's answer is returned as it is, whatever it is
    @test LK.newDeadBlob(atoms, tname, bytes, 18, true, (t, x, n) -> UInt64(0x1234)) ==
        0x1234
end

@testset "write_unavailable: the text, one code point at a time, in the stream's encoding (pl-atom.c)" begin
    atoms = _a3_table()
    # the texts swipl 10.1.20 writes back unchanged (`write(T)` of the term read with blob(dead))
    for text in (
        "<stream>(0x55c1e0)", "<clause>(0x63c0850)", "<foo_bar>(0x1, a, b)",
        "<stream>(0x55c1e0, \"é\")", "<stream>(0x55c1e0, '日本')", "<日本>(0x55c1e0)",
        "<é>(0x1)", "<😀>(0x1)", "a", ""
    )
        ok, out = _a3_written(atoms, _a3_dead(atoms, text))
        @test ok
        @test out == _a3_bytes(text)
    end
    # a one-character text: the loop runs for the last character too
    @test _a3_written(atoms, _a3_dead(atoms, "x")) == (true, UInt8[0x78])
    @test _a3_written(atoms, _a3_dead(atoms, "日")) == (true, UInt8[0xe6, 0x97, 0xa5])
    # code points, not bytes: an ISO Latin-1 stream gets the one byte 0xe9 for `é`
    @test _a3_written(atoms, _a3_dead(atoms, "é"); enc=LK.ENC_ISO_LATIN_1) ==
        (true, UInt8[0xe9])
    @test _a3_written(atoms, _a3_dead(atoms, "<é>"); enc=LK.ENC_ISO_LATIN_1) ==
        (true, UInt8[0x3c, 0xe9, 0x3e])
    # a character the stream cannot represent: false, and the rest is not written
    ok, out = _a3_written(atoms, _a3_dead(atoms, "ab日c"); enc=LK.ENC_ISO_LATIN_1)
    @test !ok
    @test !(UInt8('c') in out)
    # the length of the record is the text: the vector behind it is not read past it
    w = _a3_dead(atoms, "abcdef")
    LK.atomValue(atoms, w).length = 3
    @test _a3_written(atoms, w) == (true, _a3_bytes("abc"))
    # the flags argument is not used
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.write_unavailable(atoms, s, _a3_dead(atoms, "q"), 12345)
    LK.Sclose(s)
    @test bufp[][1:sizep[]] == UInt8[0x71]
end

@testset "_atom_from_utf8: a text atom when every code point is below 256, else a wide one (pl-atom.c)" begin
    atoms = _a3_table()
    w = LK._atom_from_utf8(atoms, _a3_bytes("stream"))
    @test LK.atomValue(atoms, w).type === LK.text_atom
    @test w == LK.lookupAtom(atoms, _a3_bytes("stream"))
    @test LK._atom_from_utf8(atoms, UInt8[]) == LK.lookupAtom(atoms, UInt8[])
    # U+00FF is the last ISO Latin-1 character, U+0100 the first wide one
    w = LK._atom_from_utf8(atoms, _a3_bytes("ÿ"))
    @test LK.atomValue(atoms, w).type === LK.text_atom
    @test w == LK.lookupAtom(atoms, UInt8[0xff])
    w = LK._atom_from_utf8(atoms, _a3_bytes("Ā"))
    @test LK.atomValue(atoms, w).type === LK.ucs_atom
    @test w == LK.lookupUCSAtom(atoms, UInt32[0x100])
    # one wide character makes the whole atom wide
    w = LK._atom_from_utf8(atoms, _a3_bytes("aé日"))
    @test LK.atomValue(atoms, w).type === LK.ucs_atom
    @test w == LK.lookupUCSAtom(atoms, UInt32[0x61, 0xe9, 0x65e5])
    w = LK._atom_from_utf8(atoms, _a3_bytes("😀"))
    @test w == LK.lookupUCSAtom(atoms, UInt32[0x1f600])
end

@testset "deadBlobType: the type name in the text of a dead blob (pl-atom.c, swipl 10.1.20 answers)" begin
    atoms = _a3_table()
    # (text, the type name's characters): the blob(T, Ty) answers measured on swipl 10.1.20
    for (text, ty) in (
        ("<stream>(0x55c1e0)", "stream"),
        ("<clause>(0x63c0850)", "clause"),
        ("<foo_bar>(a,b)", "foo_bar"),
        ("<stream>(0x55c1e0, \"é\")", "stream"),
        ("<stream>(0x55c1e0, '日本')", "stream"),
        ("<unavailable>(0x1)", "unavailable"),
        ("<stream>(0x1)", "stream")
    )
        t = LK.deadBlobType(atoms, _a3_dead(atoms, text))
        @test t != 0
        @test t == LK.lookupAtom(atoms, _a3_bytes(ty))
        @test LK.atomValue(atoms, t).type === LK.text_atom
    end
    # a name above ISO Latin-1 is a wide atom (swipl: `<日本>(0x55c1e0)` has the type 日本)
    t = LK.deadBlobType(atoms, _a3_dead(atoms, "<日本>(0x55c1e0)"))
    @test LK.atomValue(atoms, t).type === LK.ucs_atom
    @test t == LK.lookupUCSAtom(atoms, UInt32[0x65e5, 0x672c])
    # swipl: `<é>(0x1)` has the type é, a text atom of the one byte 0xe9
    t = LK.deadBlobType(atoms, _a3_dead(atoms, "<é>(0x1)"))
    @test LK.atomValue(atoms, t).type === LK.text_atom
    @test t == LK.lookupAtom(atoms, UInt8[0xe9])
    # hand-derived from the C (swipl reads these as no dead blob): the first `>` ends the name; `<>` names the empty atom
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<a>b>(0x1)")) ==
        LK.lookupAtom(atoms, _a3_bytes("a"))
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<>(0x1)")) ==
        LK.lookupAtom(atoms, UInt8[])
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<>")) == LK.lookupAtom(atoms, UInt8[])
    # the name is made into an atom when there is none yet, and the word is the same the next time
    before = @atomic atoms.highest
    t1 = LK.deadBlobType(atoms, _a3_dead(atoms, "<lk_a3_new_type>(0x1)"))
    @test (@atomic atoms.highest) == before + 2                            # the blob, then the atom of the type name
    t2 = LK.deadBlobType(atoms, _a3_dead(atoms, "<lk_a3_new_type>(0x2)"))
    @test t1 == t2
    @test (@atomic atoms.highest) == before + 3                            # only the second blob
end

@testset "deadBlobType: 0 for what is not a dead blob (pl-atom.c)" begin
    atoms = _a3_table()
    # a text atom of the very text: the type is `text`, not `unavailable`
    @test LK.deadBlobType(atoms, LK.lookupAtom(atoms, _a3_bytes("<stream>(0x1)"))) == 0
    # another non-text blob type with the text of a dead blob
    other, _ = LK.lookupBlob(atoms, _a3_bytes("<stream>(0x1)"), 13, _A3_OTHER)
    @test LK.atomValue(atoms, other).type === _A3_OTHER
    @test LK.deadBlobType(atoms, other) == 0
    # a built-in atom
    @test LK.deadBlobType(atoms, LK.builtin_atom("text")) == 0
    # an `unavailable` blob whose text is not `<type>...`
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "stream>(0x1)")) == 0       # no `<` first
    @test LK.deadBlobType(atoms, _a3_dead(atoms, " <stream>(0x1)")) == 0
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<stream(0x1)")) == 0       # no `>`
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<x")) == 0
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<")) == 0                  # shorter than 2
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "")) == 0
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "x")) == 0
    # the shortest dead blob is `<>`: length 2 is enough
    @test LK.deadBlobType(atoms, _a3_dead(atoms, "<>")) != 0
    # no atom was made by the refusals
    before = @atomic atoms.highest
    LK.deadBlobType(atoms, _a3_dead(atoms, "<noclose"))
    @test (@atomic atoms.highest) == before + 1                                        # the blob only
end

@testset "blob_address: the pointer of `<type>(0x..., ...)` (pl-atom.c; hand-written, a static C function)" begin
    ba(s) = LK.blob_address(_a3_bytes(s), ncodeunits(s))
    @test ba("<clause>(0x63c0850)") == 0x63c0850
    @test ba("<stream>(0x55c1e0)") == 0x55c1e0
    @test ba("<stream>(0x55c1e0, \"é\")") == 0x55c1e0               # `,` ends the address too
    @test ba("(0x1)") == 0x1
    @test ba("(0x1,") == 0x1
    @test ba("(0xa)") == 0xa
    @test ba("(0xf)") == 0xf
    @test ba("(0x09af)") == 0x09af                                  # the digit and letter ranges, both ends
    @test ba("(0x0123456789abcdef)") == 0x0123456789abcdef
    # no address
    @test ba("") === nothing
    @test ba("<stream>") === nothing                                # no `(`
    @test ba("<stream>(0x)") === nothing                            # no digit: `d == s+3`
    @test ba("<stream>(0x,") === nothing
    @test ba("<stream>(0x") === nothing                             # `e - s < 4`
    @test ba("(0x1") === nothing                                    # no terminator: `d == e`
    @test ba("(0x12") === nothing
    @test ba("(0x1 )") === nothing                                  # not `,` or `)`
    @test ba("(0x12x)") === nothing
    @test ba("(0xAB)") === nothing                                  # upper-case hex is not read
    @test ba("(0x1A)") === nothing
    @test ba("(0x1/)") === nothing                                  # the characters next to the ranges
    @test ba("(0x1:)") === nothing
    @test ba("(0x1`)") === nothing
    @test ba("(0x1g)") === nothing
    @test ba("(0x0)") === nothing                                   # a zero address
    @test ba("(0x000)") === nothing
    @test ba("(1)") === nothing                                     # no `0x`
    @test ba("(00x1)") === nothing
    @test ba("(1x1234)") === nothing
    @test ba("(0y1234)") === nothing
    @test ba("(0X1234)") === nothing
    @test ba("<a(b)>(0x1)") === nothing                             # the FIRST `(` is the one read
    @test ba("(a)(0x1)") === nothing
    # the length cuts the text: the bytes behind it are not read
    bytes = _a3_bytes("(0x1234)")
    @test LK.blob_address(bytes, 8) == 0x1234
    @test LK.blob_address(bytes, 7) === nothing                     # "(0x1234": no terminator
    @test LK.blob_address(bytes, 6) === nothing
    @test LK.blob_address(bytes, 4) === nothing                     # "(0x1": no terminator
    @test LK.blob_address(bytes, 3) === nothing
    bytes = _a3_bytes("(0x12,34)")
    @test LK.blob_address(bytes, 5) === nothing                     # "(0x12"
    @test LK.blob_address(bytes, 6) == 0x12                         # "(0x12,"
    @test LK.blob_address(_a3_bytes("(0x1)zzz"), 5) == 0x1
    @test LK.blob_address(_a3_bytes("(0x1)zzz"), 4) === nothing     # "(0x1"
    @test LK.blob_address(_a3_bytes("zz(0x1)"), 7) == 0x1           # the `(` is not at the start
    # 16 digits fill the address; the 17th shifts the first out
    @test ba("(0xffffffffffffffff)") == typemax(UInt64)
    @test ba("(0x1ffffffffffffffff)") == typemax(UInt64)
    @test ba("(0x10000000000000000)") === nothing                   # wraps to 0
    @test ba("(0x8000000000000000)") == UInt64(1) << 63
end

@testset "tracking: the text atom whose name is the tracked C string (pl-atom.c, O_DEBUG_ATOMGC)" begin
    atoms = _a3_table()
    a = _a3_text(atoms, "lk_a3_track")
    @test a.name == vcat(_a3_bytes("lk_a3_track"), UInt8[0x00])      # the padding NUL of a text atom
    @test LK.tracking(a, _a3_bytes("lk_a3_track"))
    @test LK.tracking(a, vcat(_a3_bytes("lk_a3_track"), UInt8[0x00]))
    @test LK.tracking(a, vcat(_a3_bytes("lk_a3_track"), UInt8[0x00, 0x00, 0x00]))
    @test LK.tracking(a, vcat(_a3_bytes("lk_a3_track"), UInt8[0x00], _a3_bytes("tail")))   # a C string ends at its NUL
    @test !LK.tracking(a, _a3_bytes("lk_a3_trac"))                  # a prefix
    @test !LK.tracking(a, _a3_bytes("lk_a3_track2"))
    @test !LK.tracking(a, _a3_bytes("lk_a3_trackk"))
    @test !LK.tracking(a, _a3_bytes("Lk_a3_track"))
    @test !LK.tracking(a, _a3_bytes("xlk_a3_track"))
    @test !LK.tracking(a, UInt8[])
    @test !LK.tracking(a, UInt8[0x00])
    @test !LK.tracking(a, nothing)                                  # nothing tracked (strcmp of NULL upstream)
    # the empty atom is tracked by the empty string
    e = _a3_text(atoms, "")
    @test LK.tracking(e, UInt8[])
    @test LK.tracking(e, UInt8[0x00])
    @test !LK.tracking(e, _a3_bytes("x"))
    # the type decides: a blob of another type, a wide atom, with the same text
    other, _ = LK.lookupBlob(atoms, _a3_bytes("lk_a3_track"), 11, _A3_OTHER)
    @test !LK.tracking(LK.atomValue(atoms, other), _a3_bytes("lk_a3_track"))
    u = LK.atomValue(atoms, LK.lookupUCSAtom(atoms, UInt32[0x61]))   # name: 61 00 00 00, then padding
    @test !LK.tracking(u, _a3_bytes("a"))
    dead = LK.atomValue(atoms, _a3_dead(atoms, "lk_a3_track"))
    @test !LK.tracking(dead, _a3_bytes("lk_a3_track"))
end

# upstream reads `GD->atoms.non_garbage`: here the field `atoms.non_garbage`, set to `ng` before each question
_a3_wanted(atoms, ng::Int) = (atoms.non_garbage=ng; LK.AGC_wanted(atoms))
_a3_consider(atoms, ng::Int) = (atoms.non_garbage=ng; LK.considerAGC(atoms))

@testset "AGC_wanted and considerAGC: the global budget (pl-atom.c)" begin
    atoms = _a3_table()
    @test atoms.non_garbage == 0                                    # a fresh table: no collection has run
    @test atoms.margin == 0                                         # KNOWN DIFFERENCE: 10000 in swipl (`do_init_atoms!`; step S13G1B)
    atoms.margin = 10
    @atomic atoms.unregistered = 9
    @test !_a3_wanted(atoms, 0) && !_a3_consider(atoms, 0)
    @atomic atoms.unregistered = 10                                         # `>=`: the edge is wanted
    @test _a3_wanted(atoms, 0) && _a3_consider(atoms, 0)
    @atomic atoms.unregistered = 11
    @test _a3_wanted(atoms, 0) && _a3_consider(atoms, 0)
    # the budget is `non_garbage + margin`
    @atomic atoms.unregistered = 10
    @test !_a3_wanted(atoms, 1) && !_a3_consider(atoms, 1)
    @atomic atoms.unregistered = 11
    @test _a3_wanted(atoms, 1) && _a3_consider(atoms, 1)
    @test !_a3_wanted(atoms, 2) && !_a3_consider(atoms, 2)
    @atomic atoms.unregistered = 1010
    @test _a3_wanted(atoms, 1000) && _a3_consider(atoms, 1000)
    @test !_a3_wanted(atoms, 1001) && !_a3_consider(atoms, 1001)
    # margin 0 disables the collector, whatever was unregistered
    atoms.margin = 0
    @atomic atoms.unregistered = 1000
    @test !_a3_wanted(atoms, 0) && !_a3_consider(atoms, 0)
    @atomic atoms.unregistered = 0
    @test !_a3_wanted(atoms, 0) && !_a3_consider(atoms, 0)     # `0 >= 0 + 0` would say yes
    # the default margin of a fresh table is 0 (KNOWN DIFFERENCE, S13G1B): nothing is wanted; then swipl's 10000
    atoms = _a3_table()
    @atomic atoms.unregistered = 10000
    @test !_a3_wanted(atoms, 0) && !_a3_consider(atoms, 0)
    atoms.margin = 10000
    @atomic atoms.unregistered = 9999
    @test !_a3_wanted(atoms, 0) && !_a3_consider(atoms, 0)
    @atomic atoms.unregistered = 10000
    @test _a3_wanted(atoms, 0) && _a3_consider(atoms, 0)
end

@testset "AGC_wanted: the budget of a type with a gc_margin; considerAGC asks the global one only (pl-atom.c)" begin
    atoms = _a3_table()
    @test length(atoms.types) >= 2                                  # text and reserved_symbol
    first_type, last_type = atoms.types[1], atoms.types[end]
    @test first_type !== last_type
    atoms.margin = 10
    @atomic atoms.unregistered = 0
    # a type without a gc_margin never asks, however much it holds
    @atomic first_type.unregistered = 1000
    @atomic last_type.unregistered = 1000
    @test !_a3_wanted(atoms, 0)
    # the last type of the chain, after one that does not ask
    last_type.gc_margin = 3
    @atomic last_type.unregistered = 2
    @test !_a3_wanted(atoms, 0)
    @atomic last_type.unregistered = 3
    @test _a3_wanted(atoms, 0)
    @test !_a3_consider(atoms, 0)                                 # the global budget is not spent
    last_type.non_garbage = 1                                       # `non_garbage + gc_margin`
    @test !_a3_wanted(atoms, 0)
    @atomic last_type.unregistered = 4
    @test _a3_wanted(atoms, 0)
    # the first type asks too
    last_type.gc_margin = 0
    first_type.gc_margin = 5
    first_type.non_garbage = 0
    @atomic first_type.unregistered = 4
    @test !_a3_wanted(atoms, 0)
    @atomic first_type.unregistered = 5
    @test _a3_wanted(atoms, 0)
    # the global margin 0 disables every budget
    atoms.margin = 0
    @test !_a3_wanted(atoms, 0)
    # the type's budget does not use the global `atoms.non_garbage`
    atoms.margin = 10
    @test _a3_wanted(atoms, 1_000_000)
    # and the global budget does not use the type's
    @atomic first_type.unregistered = 0
    first_type.gc_margin = 0
    @atomic atoms.unregistered = 10
    @test _a3_wanted(atoms, 0)
    @test !_a3_wanted(atoms, 1)
end

@testset "dbgAtomName: the name of an atom for debug messages (pl-atom.c, O_DEBUG)" begin
    atoms = _a3_table()
    nohook(s, w, f) = error("the write hook of a text or wide atom is not called")
    # a text atom: its bytes, encoding 'L'
    t = _a3_text(atoms, "lk_a3_dbg")
    name, enc = LK.dbgAtomName(t, nohook)
    @test enc === 'L'
    @test name === t.name
    @test name[1:(t.length)] == _a3_bytes("lk_a3_dbg")
    # a wide atom: its bytes, encoding 'W'
    u = LK.atomValue(atoms, LK.lookupUCSAtom(atoms, UInt32[0x65e5, 0x672c]))
    name, enc = LK.dbgAtomName(u, nohook)
    @test enc === 'W'
    @test name === u.name
    @test name[1:8] == reinterpret(UInt8, UInt32[0x65e5, 0x672c])
    # any other type: what its write hook prints, no encoding
    d = LK.atomValue(atoms, _a3_dead(atoms, "<stream>(0x55c1e0)"))
    calls = Any[]
    hook(s, w, f) = (push!(calls, (w, f)); LK.write_unavailable(atoms, s, w, f))
    name, enc = LK.dbgAtomName(d, hook)
    @test enc === nothing
    @test name == _a3_bytes("<stream>(0x55c1e0)")                   # exactly the bytes written, no buffer slack
    @test length(name) == 18
    @test calls == Any[(d.atom, 0)]                                 # the atom word and flags 0
    # a hook that writes nothing: an empty name
    name, enc = LK.dbgAtomName(d, (s, w, f) -> nothing)
    @test isempty(name) && enc === nothing
    # a hook that writes more than one buffer holds
    bighook(s, w, f) =
        for _ in 1:5000
            LK.Sputc(Int('x'), s)
        end
    name, enc = LK.dbgAtomName(d, bighook)
    @test length(name) == 5000 && all(==(UInt8('x')), name) && enc === nothing
    # the name of a blob written in UTF-8
    e = LK.atomValue(atoms, _a3_dead(atoms, "<é>(0x1)"))
    name, enc = LK.dbgAtomName(e, hook)
    @test name == _a3_bytes("<é>(0x1)") && enc === nothing
end

@testset "releaseReservedAtoms: the unused reserved slots are freed (pl-atom.c)" begin
    ld = LK.PL_local_data{_A3T}(LK.setupProlog(_A3T))
    atoms = ld.atoms
    r = ld.atoms_reserved
    LK.releaseReservedAtoms(ld)                                     # whatever the set-up left
    @test r.next == length(r.index)
    refs(i) = @atomic LK.fetchAtomArray(atoms, i).references
    # a batch of four slots at the end of the table, two of them handed out
    atoms.no_hole_before = @atomic atoms.highest
    LK.reserveAtomSlots(atoms, 4, r.index)
    idx = copy(r.index)
    r.next = 0
    @test length(idx) == 4 && issorted(idx)
    @test [LK.indexAtom(LK.reserveAtom(atoms, ld).atom) for _ in 1:2] == idx[1:2]
    @atomic LK.fetchAtomArray(atoms, idx[3]).references =
        LK.ATOM_RESERVED_REFERENCE | UInt32(5)    # whatever the word holds becomes 0
    atoms.no_hole_before = @atomic atoms.highest
    @test LK.releaseReservedAtoms(ld) === nothing
    @test r.next == length(r.index) == 4                            # `next = count`: consumed
    @test refs(idx[3]) == 0 && refs(idx[4]) == 0
    @test LK.ATOM_IS_FREE(refs(idx[3])) && LK.ATOM_IS_FREE(refs(idx[4]))
    @test refs(idx[1]) == refs(idx[2]) == LK.ATOM_RESERVED_REFERENCE      # handed out: untouched
    @test atoms.no_hole_before == idx[3]                            # the lowest index released
    # a second release: nothing is left, nothing changes
    atoms.no_hole_before = idx[4] + 1
    @test LK.releaseReservedAtoms(ld) === nothing
    @test atoms.no_hole_before == idx[4] + 1
    # the next batch takes the holes, the lowest first
    atoms.no_hole_before = idx[3]
    @test LK.indexAtom(LK.reserveAtom(atoms, ld).atom) == idx[3]
    @test r.next == 1 && r.index[1:2] == idx[3:4]
    # no_hole_before already lower: unchanged
    atoms.no_hole_before = 2
    LK.releaseReservedAtoms(ld)
    @test refs(idx[4]) == 0 && refs(idx[3]) == LK.ATOM_RESERVED_REFERENCE
    @test atoms.no_hole_before == 2
    # equal to the index: unchanged
    atoms.no_hole_before = idx[4]
    @test LK.reserveAtomSlots(atoms, 1, r.index) == [idx[4]]
    r.next = 0
    atoms.no_hole_before = idx[4]
    LK.releaseReservedAtoms(ld)
    @test refs(idx[4]) == 0 && atoms.no_hole_before == idx[4]
    # a slot of a block past the first
    ws = [LK.lookupAtom(atoms, _a3_bytes("lk_a3_rel_$i")) for i in 1:1100]
    @test LK.indexAtom(ws[end]) > 2048
    atoms.no_hole_before = @atomic atoms.highest
    @test LK.reserveAtomSlots(atoms, 1, r.index) == [(@atomic atoms.highest) - 1]
    fi = r.index[1]
    r.next = 0
    atoms.no_hole_before = @atomic atoms.highest
    LK.releaseReservedAtoms(ld)
    @test refs(fi) == 0 && atoms.no_hole_before == fi
end

@testset "cleanupAtoms: the release hook of every valid atom above the built-ins, then nothing is left (pl-atom.c)" begin
    # a table of two blocks past the built-ins, some atoms not valid
    function filled()
        atoms = _a3_table()
        ws = [LK.lookupAtom(atoms, _a3_bytes("lk_a3_clean_$i")) for i in 1:1500]
        _a3_dead(atoms, "<stream>(0x1)")                            # a blob of another type, valid too
        @test LK.indexAtom(ws[end]) > 2048
        @atomic LK.atomValue(atoms, ws[3]).references = LK.ATOM_DESTROY_REFERENCE          # not valid: skipped
        @atomic LK.atomValue(atoms, ws[100]).references = UInt32(0)                        # free: skipped
        @atomic LK.atomValue(atoms, ws[2047 - LK.indexAtom(ws[1]) + 1]).references =
            LK.ATOM_RESERVED_REFERENCE   # reserved only
        return atoms, ws
    end
    # the valid atoms from the first non-built-in, read off the table by index (not through the sweep under test)
    function expected(atoms)
        return UInt64[
            LK.fetchAtomArray(atoms, i).atom for
            i in atoms.builtin:((@atomic atoms.highest) - 1) if
            LK.ATOM_IS_VALID(@atomic LK.fetchAtomArray(atoms, i).references)
        ]
    end
    atoms, ws = filled()
    want = expected(atoms)
    @test length(want) > 1400
    @test want[1] == LK.fetchAtomArray(atoms, atoms.builtin).atom   # the first non-built-in is valid
    @test !(ws[3] in want) && !(ws[100] in want)
    @test count(w -> LK.indexAtom(w) < atoms.builtin, want) == 0
    nblocks = count(b -> b !== nothing, atoms.array.blocks)
    @test nblocks >= 2
    released = UInt64[]
    gc_called = UInt64[]
    @test LK.cleanupAtoms(atoms, w -> push!(released, w), w -> push!(gc_called, w)) ===
        nothing
    @test released == want                                          # in index order, across the block edge
    @test isempty(gc_called)                                        # the type's release wins over the hook
    @test all(isnothing, atoms.array.blocks)
    @test (@atomic atoms.table).buckets == 0 && isempty((@atomic atoms.table).table)
    @test isempty(atoms.types)
    # no release: the gc hook is asked instead, for the same atoms
    atoms, ws = filled()
    want = expected(atoms)
    gc_called = UInt64[]
    @test LK.cleanupAtoms(atoms, nothing, w -> push!(gc_called, w)) === nothing
    @test gc_called == want
    @test all(isnothing, atoms.array.blocks) && isempty(atoms.types) &&
        (@atomic atoms.table).buckets == 0
    # neither: nothing is asked, and the table is down
    atoms, ws = filled()
    @test LK.cleanupAtoms(atoms, nothing, nothing) === nothing
    @test all(isnothing, atoms.array.blocks) && isempty(atoms.types) &&
        (@atomic atoms.table).buckets == 0
    # a fresh table: the built-ins are not handed to a hook
    atoms = _a3_table()
    one = LK.lookupAtom(atoms, _a3_bytes("lk_a3_one"))
    want = expected(atoms)
    @test !isempty(want) && one in want
    released = UInt64[]
    LK.cleanupAtoms(atoms, w -> push!(released, w), nothing)
    @test released == want
    @test all(w -> LK.indexAtom(w) >= 1, released)
    @test all(isnothing, atoms.array.blocks)
end
