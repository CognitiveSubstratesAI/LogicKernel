# ORIGINAL: white-box rows of the pl-atom.c functions ATOMGAP1 ported (`unregister_atom`, `PL_unregister_blob_type`, `reserveAtomSlots`, `atom_generator`,
# `PL_atom_generator`, `PL_atom_generator_w`) — swipl cannot be asked for a C call, so the expected values are read from the C (a comment per row says which
# line's logic), except the atom GENERATOR's set of completions, which `'$atom_completions'/2` of swipl 10.1.20 answers (evidence/ATOMGAP1/probe_atomgen3.out;
# the live check at the end of this file asks a swipl of version 10 when one is installed). NOT RUN when written (edit-only step).
# test/core_lang/test_atomgap1_swipl.jl:
#   * unregister_atom: a count 2 -> 1 is no drop, 1 -> 0 is a drop and joins the unregistered atoms, the table margin (0 never asks, equality asks), the
#     type's own `gc_margin`, the two `OOPS` lines on the standard error (the wording is pl-atom.c's);
#   * PL_unregister_blob_type: every valid atom of the type is retyped to `unregistered_blob_atom` with the text `<discarded blob>`, a hole stays, the
#     registration goes, `true` when nothing was discarded;
#   * reserveAtomSlots: a batch from the end of the array, the holes first (`no_hole_before`), the end of a block, taken slots;
#   * atom_generator / PL_atom_generator / PL_atom_generator_w: the set of completions equals swipl's (probe 3), the order is the table's, the cursor, the
#     exclusions, the end of the table, a signal, the byte and the wide forms; an atom without a reference is not offered.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _AG_REF0 = UInt32(1) | LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
const _AG_VR = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE

"A fresh atom table, as a database's."
_ag_table() = LK.do_init_atoms!(LK.atoms_t())
"A fresh engine without a boot and its database."
_ag_ld() = LK.PL_local_data{_AG}(LK.setupProlog(_AG))
"The ISO Latin-1 bytes of `s` (every character below 256)."
_ag_lat(s::String) = UInt8[UInt8(c) for c in s]
"The code points of `s` as `UInt32` units."
_ag_units(s::String) = UInt32[UInt32(c) for c in s]
"The record of the atom word `w`."
_ag_rec(atoms, w) = LK.fetchAtomArray(atoms, Int(LK.indexAtom(w)))
"The record of the atom of type `type` with the bytes of `s`, made if new."
function _ag_new(atoms, s::String, type=LK.text_atom)
    w, _ = LK.lookupBlob(atoms, _ag_lat(s), length(s), type)
    return _ag_rec(atoms, w)
end
"The record of the wide text atom `s` (made through `textToAtom` from a non-canonical wide text)."
function _ag_wide(atoms, s::String)
    txt = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, _ag_units(s))), length(s), LK.ENC_WCHAR, false
    )
    return _ag_rec(atoms, LK.textToAtom(atoms, txt))
end
"The text of the prefix `s` as `atom_generator` is given it: Latin-1 when it fits, else wide."
function _ag_txt(s::String)
    if all(c -> UInt32(c) < 0x100, s)
        return LK.PL_chars_t(_ag_lat(s), length(s), LK.ENC_ISO_LATIN_1, true)
    end
    return LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, _ag_units(s))), length(s), LK.ENC_WCHAR, true
    )
end
"The string of a hit `h` (a `PL_chars_t`, Latin-1 or wide)."
function _ag_str(h)
    if h.encoding === LK.ENC_WCHAR
        return String(Char.(reinterpret(UInt32, h.text[1:(4 * h.length)])))
    end
    return String(Char.(h.text[1:(h.length)]))
end
"Every hit of `atom_generator` for `prefix`, in table order, the cursor carried; bounded, so a cursor mutant gives a wrong answer, not an endless loop."
function _ag_all(ld, prefix::String)
    cur = Ref(0)
    out = String[]
    state = false
    txt = _ag_txt(prefix)
    for _ in 1:3000
        h = LK.atom_generator(ld, txt, state, cur)
        h === nothing && break
        push!(out, _ag_str(h))
        state = true
    end
    return out
end
"The independent oracle: a scan of the table by the rules of pl-atom.c (valid, referenced or built-in, an ISO Latin-1 text atom, an ASCII identifier, shorter than 80)."
function _ag_oracle(atoms, prefix::String)
    out = String[]
    for i in 1:((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        LK.ATOM_IS_VALID(@atomic a.references) || continue
        (LK.ATOM_REF_COUNT(@atomic a.references) != 0 || i < atoms.builtin) || continue
        a.type === LK.text_atom || continue
        s = String(Char.(a.name[1:(a.length)]))
        occursin(r"^[a-z][A-Za-z0-9_]*$", s) || continue
        length(s) < 80 && startswith(s, prefix) && push!(out, s)
    end
    return out
end

@testset "unregister_atom: a count 2 -> 1 is no drop, 1 -> 0 joins the unregistered atoms" begin
    atoms = _ag_table()
    r = Ref(true)
    atoms.margin = 10000                                          # swipl's default (0 here: step S13G1B)
    @test (@atomic atoms.unregistered) == 0
    a = _ag_new(atoms, "ag_u1")
    @test (@atomic a.references) == _AG_REF0
    @test LK.register_atom(atoms, a) == UInt32(2) | _AG_VR
    @test_logs (r[] = LK.unregister_atom(atoms, a))              # no log: a good drop
    @test r[] === false                                           # count 2 -> 1: not a drop
    @test (@atomic a.references) == _AG_REF0 && (@atomic atoms.unregistered) == 0
    @test_logs (r[] = LK.unregister_atom(atoms, a))
    @test r[] === false                                           # 1 -> 0, margin 10000 not spent
    @test (@atomic a.references) == _AG_VR                                  # the state bits stay
    @test (@atomic atoms.unregistered) == 1                                 # ATOMIC_INC(&GD->atoms.unregistered)
    reg = LK._blob_registration(atoms, LK.text_atom)
    @test (@atomic reg.unregistered) == 0                                   # a type with no gc_margin counts no units
    @test LK.register_atom(atoms, a) == _AG_REF0                  # brought back: the table's count goes down again
    @test (@atomic atoms.unregistered) == 0
end

@testset "unregister_atom: the table margin (0 never asks, the equal count asks)" begin
    r = Ref(true)
    for (m, want) in ((0, false), (1, true), (2, false))
        t = _ag_table()
        t.margin = m
        @atomic t.unregistered = 0
        x = _ag_new(t, "ag_m")
        r[] = !want
        @test_logs (r[] = LK.unregister_atom(t, x))
        @test r[] === want
        @test (@atomic t.unregistered) == 1
    end
    t = _ag_table()                                               # a count 2 -> 1 never asks, whatever the margin
    t.margin = 1
    x = _ag_new(t, "ag_m2")
    LK.register_atom(t, x)
    r[] = true
    @test_logs (r[] = LK.unregister_atom(t, x))
    @test r[] === false
end

@testset "unregister_atom: the type's own gc_margin counts the units of the atom" begin
    r = Ref(true)
    Tg = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "ag_gcm")
    for (gm, want, units) in ((5, true, 7), (8, false, 7), (0, false, 0))
        t = _ag_table()
        t.margin = 10000                                          # a table margin of 0 silences the types
        reg = LK.PL_register_blob_type(t, Tg)
        reg.gc_margin = gm
        x = _ag_new(t, "abcdefg", Tg)
        @test x.length == 7 && (@atomic x.references) == _AG_REF0
        r[] = !want
        @test_logs (r[] = LK.unregister_atom(t, x))
        @test r[] === want                                        # 7 units against the margin of the type
        @test (@atomic reg.unregistered) == units
        @test (@atomic t.unregistered) == 1
    end
    t = _ag_table()                                               # the table margin 0 silences the type
    reg = LK.PL_register_blob_type(t, Tg)
    reg.gc_margin = 1
    t.margin = 0
    x = _ag_new(t, "abcdefg", Tg)
    r[] = true
    @test_logs (r[] = LK.unregister_atom(t, x))
    @test r[] === false
    @test (@atomic reg.unregistered) == 7
    t = _ag_table()                                               # an atom of a type with no registration
    x = _ag_new(t, "ag_nox")
    x.type = LK.PL_blob_t(UInt32(0), "ag_nox_type")
    r[] = true
    @test_logs (r[] = LK.unregister_atom(t, x))
    @test r[] === false
    @test (@atomic t.unregistered) == 1
end

"What `f()` writes on the standard error of the process."
function _ag_stderr(f)
    path, io = mktemp()
    redirect_stderr(f, io)
    close(io)
    return read(path, String)
end

@testset "unregister_atom: the two OOPS lines, in pl-atom.c's words" begin
    atoms = _ag_table()
    r = Ref(true)
    a = _ag_new(atoms, "ag_oops")
    @atomic a.references = UInt32(1) | LK.ATOM_RESERVED_REFERENCE        # a count of 1, not valid
    @test _ag_stderr(() -> r[] = LK.unregister_atom(atoms, a)) ==
        "OOPS: PL_unregister_atom('ag_oops'): invalid atom\n"
    @test (@atomic a.references) == LK.ATOM_RESERVED_REFERENCE &&
        (@atomic atoms.unregistered) == 1 &&
        r[] === false
    @atomic atoms.unregistered = 0
    @atomic a.references = _AG_VR                                         # valid, no reference left: nothing is dropped
    @test _ag_stderr(() -> r[] = LK.unregister_atom(atoms, a)) ==
        "OOPS: PL_unregister_atom('ag_oops'): -1 references\n"
    @test r[] === false
    @test (@atomic a.references) == _AG_VR && (@atomic atoms.unregistered) == 0
    @atomic a.references = UInt32(0)                                      # neither valid nor referenced: both, in this order
    @test _ag_stderr(() -> r[] = LK.unregister_atom(atoms, a)) ==
        "OOPS: PL_unregister_atom('ag_oops'): invalid atom\nOOPS: PL_unregister_atom('ag_oops'): -1 references\n"
    @test r[] === false
    @test (@atomic a.references) == UInt32(0) && (@atomic atoms.unregistered) == 0
    # upstream a55632700: a count at its maximum stays there, whoever registers or unregisters, AGC running or not
    full = _AG_VR | LK.ATOM_REF_COUNT_MASK
    for gc_active in (false, true)
        @atomic atoms.gc_active = gc_active
        @atomic a.references = full
        @test LK.register_atom(atoms, a) == full
        @test LK.registerAtomIfLive(atoms, a.atom) && (@atomic a.references) == full
        @test _ag_stderr(() -> r[] = LK.unregister_atom(atoms, a)) == ""
        @test r[] === false && (@atomic a.references) == full
        # one below the maximum counts up to it and then stays
        @atomic a.references = full - UInt32(1)
        LK.register_atom(atoms, a)
        LK.unregister_atom(atoms, a)
        @test (@atomic a.references) == full
    end
    @atomic atoms.gc_active = false
    @atomic a.references = _AG_VR
end

@testset "PL_unregister_blob_type: every valid atom of the type is discarded" begin
    atoms = _ag_table()
    T = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "ag_blob")
    LK.PL_register_blob_type(atoms, T)
    other = _ag_new(atoms, "ag_other")
    a1 = _ag_new(atoms, "abc", T)
    a2 = _ag_new(atoms, "defg", T)
    a3 = _ag_new(atoms, "hi", T)
    @atomic a3.references = _AG_VR                                        # no reference: a bump takes it off the unregistered count
    @atomic atoms.unregistered = 1
    hole = LK.reserveAtom(atoms)                                  # reserved, not valid
    hole.type = T
    a4 = _ag_new(atoms, "jklmn", T)
    @test Int(LK.indexAtom(a4.atom)) == (@atomic atoms.highest) - 1         # the last atom of the table
    @test LK.PL_unregister_blob_type(atoms, T) === false          # atoms were discarded
    discarded = Vector{UInt8}(codeunits("<discarded blob>\0"))
    for x in (a1, a2, a3, a4)
        @test x.type === LK.unregistered_blob_atom
        @test x.name == discarded && x.length == 16
    end
    @test (@atomic a1.references) == _AG_REF0 && (@atomic a2.references) == _AG_REF0 &&
        (@atomic a4.references) == _AG_REF0
    @test (@atomic a3.references) == _AG_VR && (@atomic atoms.unregistered) == 1
    @test hole.type === T && (@atomic hole.references) == LK.ATOM_RESERVED_REFERENCE   # not valid: left alone
    @test other.type === LK.text_atom && other.name[1:(other.length)] == _ag_lat("ag_other")
    @test LK._blob_registration(atoms, T) === nothing
    @test count(r -> r.type === LK.unregistered_blob_atom, atoms.types) == 1
    @test LK.PL_unregister_blob_type(atoms, T) === true           # nothing left to discard
    @test count(r -> r.type === LK.unregistered_blob_atom, atoms.types) == 1
    @test LK.PL_unregister_blob_type(atoms, LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "ag_never")) ===
        true
    @test LK.unregistered_blob_atom.flags == (LK.PL_BLOB_NOCOPY | LK.PL_BLOB_TEXT)   # pl-atom.c: PL_BLOB_NOCOPY|PL_BLOB_TEXT, "unregistered"
    @test LK.unregistered_blob_atom.name == "unregistered"
    @test LK._blob_registration(atoms, LK.unregistered_blob_atom).rank > 0           # a text type
    atoms = _ag_table()                                           # the scan starts at the first atom
    T = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "ag_blob1")
    LK.PL_register_blob_type(atoms, T)
    f1 = LK.fetchAtomArray(atoms, 1)
    f1.type = T
    @atomic atoms.unregistered = 1
    LK.reserveAtomSlots(atoms, 2048 - (@atomic atoms.highest))              # `highest` is at the end of a block: reading ONE slot past it is an error
    @test LK.PL_unregister_blob_type(atoms, T) === false
    @test f1.type === LK.unregistered_blob_atom && f1.length == 16
end

@testset "reserveAtomSlots: a batch at the end, the holes first, the end of a block" begin
    atoms = _ag_table()
    h0 = @atomic atoms.highest
    @test h0 + 5 < 2047
    atoms.no_hole_before = 1
    s = LK.reserveAtomSlots(atoms, 5)
    @test s == collect(h0:(h0 + 4))
    @test (@atomic atoms.highest) == h0 + 5 && atoms.no_hole_before == h0
    refs_of(i) = @atomic LK.fetchAtomArray(atoms, i).references
    @test all(i -> refs_of(i) == LK.ATOM_RESERVED_REFERENCE, s)
    for i in (h0 + 1, h0 + 3)                                     # two holes
        @atomic LK.fetchAtomArray(atoms, i).references = UInt32(0)
    end
    atoms.no_hole_before = h0
    @test LK.reserveAtomSlots(atoms, 5) == [h0 + 1, h0 + 3]       # the holes only: the array is not extended
    @test (@atomic atoms.highest) == h0 + 5 && atoms.no_hole_before == h0 + 5
    for i in (h0 + 1, h0 + 3)
        @atomic LK.fetchAtomArray(atoms, i).references = UInt32(0)
    end
    atoms.no_hole_before = h0
    @test LK.reserveAtomSlots(atoms, 1) == [h0 + 1]               # stops at `max`
    @test atoms.no_hole_before == h0 + 2
    @test (@atomic LK.fetchAtomArray(atoms, h0 + 3).references) == UInt32(0)
    @test LK.reserveAtomSlots(atoms, 1) == [h0 + 3]
    @test atoms.no_hole_before == h0 + 4
    @atomic LK.fetchAtomArray(atoms, h0 + 1).references = UInt32(0)       # a free slot BELOW `no_hole_before` is not looked at
    @test LK.reserveAtomSlots(atoms, 1) == [h0 + 5]
    @test (@atomic atoms.highest) == h0 + 6

    atoms = _ag_table()                                           # the end of a block
    h0 = @atomic atoms.highest
    @test h0 + 5 < 2047
    @test LK.reserveAtomSlots(atoms, 2047 - h0) == collect(h0:2046)
    @test (@atomic atoms.highest) == 2047 && (@atomic atoms.array.blocks[12]) === nothing
    @test LK.reserveAtomSlots(atoms, 5) == [2047]                 # clamped to the end of block 10
    @test (@atomic atoms.highest) == 2048 && (@atomic atoms.array.blocks[12]) === nothing
    @test LK.reserveAtomSlots(atoms, 5) == collect(2048:2052)     # the next block is allocated
    @test (@atomic atoms.highest) == 2053 && (@atomic atoms.array.blocks[12]) !== nothing
    @atomic LK.fetchAtomArray(atoms, 2053).references = LK.ATOM_RESERVED_REFERENCE      # taken slots are passed over
    @atomic LK.fetchAtomArray(atoms, 2054).references = LK.ATOM_RESERVED_REFERENCE
    @test LK.reserveAtomSlots(atoms, 2) == [2055, 2056]
    @test (@atomic atoms.highest) == 2057
end

# The atoms of swipl's probe 3 (evidence/ATOMGAP1/probe_atomgen3.pl), in creation order, and the prefix atoms of its `main`.
const _AG_N79 = "zzgen_" * "m"^73
const _AG_N80 = "zzgen_" * "m"^74
const _AG_N81 = "zzgen_" * "m"^75
const _AG_WIDE = "zzgen3_wide_ā"
const _AG_KNOWN = [
    "zzgen3_a", _AG_WIDE, "zzgen3_1x", "zzgen3_Up", "Zzgen3_start", "zzgen3_dash_x",
    "zzgen3-dash",
    "zzgen3_É", _AG_N79, _AG_N80, _AG_N81, "zzgen4_x", "zzgen4_y"
]
const _AG_PREFIX_ATOMS = ["zzgen3_", "zzgen3_wide_", "Zzgen3", "zzgen_mm", "zzgen4_"]
# swipl 10.1.20's `msort` of `'$atom_completions'(Prefix, L)` for each prefix of its `main` (probe_atomgen3.out), the prefix of each row first.
const _AG_EXPECT = [
    (
        "zzgen3_",
        [
            "zzgen3_",
            "zzgen3_1x",
            "zzgen3_Up",
            "zzgen3_a",
            "zzgen3_dash_x",
            "zzgen3_wide_",
            _AG_WIDE,
            "zzgen3_É"
        ]
    ),
    ("zzgen3_wide_", ["zzgen3_wide_", _AG_WIDE]),
    ("Zzgen3", String[]),
    (_AG_WIDE, [_AG_WIDE]),
    ("zzgen_mm", ["zzgen_mm", _AG_N79]),
    ("zzgen4_", ["zzgen4_", "zzgen4_x", "zzgen4_y"])
]

"An engine whose table holds the atoms of probe 3: the known ones first, then the prefix atoms of its `main`."
function _ag_probe_engine()
    ld = _ag_ld()
    atoms = ld.atoms
    for s in _AG_KNOWN
        s == _AG_WIDE ? _ag_wide(atoms, s) : _ag_new(atoms, s)
    end
    for s in _AG_PREFIX_ATOMS
        _ag_new(atoms, s)
    end
    return ld
end

@testset "atom_generator: the set of completions is swipl's, in the table's order" begin
    ld = _ag_probe_engine()
    for (p, want) in _AG_EXPECT
        @test sort(_ag_all(ld, p)) == want
    end
    @test _ag_all(ld, "zzgen3-") == String[]                      # '-' is no identifier character
    @test _ag_all(ld, "zzgen4_x") == ["zzgen4_x"]                 # the whole prefix is compared, not all but its last character
    @test _ag_all(ld, "zzgen3_") ==
        [
        "zzgen3_a",
        _AG_WIDE,
        "zzgen3_1x",
        "zzgen3_Up",
        "zzgen3_dash_x",
        "zzgen3_É",
        "zzgen3_",
        "zzgen3_wide_"
    ]
    @test _ag_all(ld, "zzgen_mm") == [_AG_N79, "zzgen_mm"]        # 79 characters are offered, 80 and 81 are not
    @test length(_AG_N79) == 79 && length(_AG_N80) == 80
    @test _ag_all(ld, "zzgen_") == [_AG_N79, "zzgen_mm"]
end

@testset "atom_generator: the cursor" begin
    ld = _ag_probe_engine()
    atoms = ld.atoms
    txt = _ag_txt("zzgen3_")
    cur = Ref(0)
    h = LK.atom_generator(ld, txt, false, cur)
    ia = Int(LK.indexAtom(LK.lookupAtom(atoms, _ag_lat("zzgen3_a"))))
    @test _ag_str(h) == "zzgen3_a" && cur[] == ia + 1             # one past the hit
    h = LK.atom_generator(ld, txt, true, cur)
    @test _ag_str(h) == _AG_WIDE
    iw = Int(LK.indexAtom(_ag_wide(atoms, _AG_WIDE).atom))
    @test cur[] == iw + 1
    for _ in 1:6                                                  # to the last hit
        LK.atom_generator(ld, txt, true, cur)
    end
    ilast = Int(LK.indexAtom(LK.lookupAtom(atoms, _ag_lat("zzgen3_wide_"))))
    @test cur[] == ilast + 1
    @test LK.atom_generator(ld, txt, true, cur) === nothing       # exhausted: the cursor is left
    @test cur[] == ilast + 1
    h = LK.atom_generator(ld, txt, false, cur)                    # state false restarts
    @test _ag_str(h) == "zzgen3_a"
    iy = Int(LK.indexAtom(LK.lookupAtom(atoms, _ag_lat("zzgen3_1x"))))
    cur[] = iy                                                    # a cursor at an atom offers that atom
    h = LK.atom_generator(ld, txt, true, cur)
    @test _ag_str(h) == "zzgen3_1x" && cur[] == iy + 1
end

@testset "atom_generator: what is not offered, the built-ins, the oracle" begin
    ld = _ag_ld()
    atoms = ld.atoms
    e1 = _ag_new(atoms, "zzgen5_a")
    @atomic e1.references = UInt32(1) | LK.ATOM_RESERVED_REFERENCE        # a count, but not valid
    e2 = _ag_new(atoms, "zzgen5_b")
    r = Ref(false)
    @test_logs (r[] = LK.unregister_atom(atoms, e2))              # count 0: not global
    _ag_new(atoms, "zzgen5_c", LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "ag_nt"))   # a non-text blob with a text's bytes
    e4 = LK.reserveAtom(atoms)                                    # reserved, with a name, not valid
    e4.name = Vector{UInt8}(codeunits("zzgen5_d\0"))
    e4.length = 8
    e4.type = LK.text_atom
    _ag_new(atoms, "zzgen5_ok")
    @test _ag_all(ld, "zzgen5_") == ["zzgen5_ok"]
    LK.register_atom(atoms, e2)                                   # referenced again: offered, in table order
    @test _ag_all(ld, "zzgen5_") == ["zzgen5_b", "zzgen5_ok"]
    tw = _ag_rec(atoms, LK.lookupAtom(atoms, _ag_lat("text")))    # a built-in atom has no reference and is offered
    @test LK.ATOM_REF_COUNT(@atomic tw.references) == 0 &&
        Int(LK.indexAtom(tw.atom)) < atoms.builtin
    @test "text" in _ag_all(ld, "text")
    for p in ("text", "a", "zz", "s", "")
        want = _ag_oracle(atoms, p)
        @test !isempty(want)
        @test _ag_all(ld, p) == want
    end
end

@testset "atom_generator: the end of the table and a signal" begin
    ld = _ag_ld()
    atoms = ld.atoms
    _ag_new(atoms, "zzgen6_a")
    n = @atomic atoms.highest
    @test n < 2048
    LK.reserveAtomSlots(atoms, 2048 - n)                          # the table ends at the end of block 10
    @test (@atomic atoms.highest) == 2048 && (@atomic atoms.array.blocks[12]) === nothing
    @test _ag_all(ld, "zzgen_none") == String[]                   # a scan past the last atom reads no further block
    @test _ag_all(ld, "zzgen6_") == ["zzgen6_a"]
    txt = _ag_txt("zzgen6_")
    cur = Ref(77)
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.raiseSignal(ld, 14)                                  # SIGALRM's entry of initSignals raises (PLSIG_THROW)
    @test LK.atom_generator(ld, txt, false, cur) === nothing      # `PL_handle_signals` < 0: the scan stops, the cursor is not written
    @test cur[] == 77 && ld.exception_term != 0
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
    @atomic ld.gc.sig_pending = UInt64(1)
    ld.critical = 1                                               # 0: signals are blocked, the scan goes on
    h = LK.atom_generator(ld, txt, false, cur)
    ld.critical = 0
    @atomic ld.gc.sig_pending = UInt64(0)
    @test _ag_str(h) == "zzgen6_a"
    @test cur[] != 77
end

@testset "PL_atom_generator: ISO Latin-1 answers as bytes, a wide atom is passed over" begin
    ld = _ag_ld()
    atoms = ld.atoms
    _ag_wide(atoms, "zzgen7_w_ā")                            # the wide atom comes first
    _ag_new(atoms, "zzgen7_w_")
    _ag_new(atoms, "zzgen7_w_b")
    _ag_new(atoms, "zzgen7_w_É")
    pre = _ag_lat("zzgen7_w_")
    out = Vector{Vector{UInt8}}()
    cur = Ref(0)
    state = false
    for _ in 1:10
        h = LK.PL_atom_generator(ld, pre, state, cur)
        h === nothing && break
        push!(out, h)
        state = true
    end
    @test out == [_ag_lat("zzgen7_w_"), _ag_lat("zzgen7_w_b"), _ag_lat("zzgen7_w_É")]
    cur = Ref(0)
    h = LK.PL_atom_generator(ld, pre, false, cur)                 # the first call passes the wide atom
    iw = Int(LK.indexAtom(LK.lookupAtom(atoms, pre)))
    @test h == pre && cur[] == iw + 1
    cut = vcat(pre, UInt8[0x00], _ag_lat("junk"))                 # the prefix ends at its first NUL
    @test LK.PL_atom_generator(ld, cut, false, Ref(0)) == pre
    ib = Int(LK.indexAtom(LK.lookupAtom(atoms, _ag_lat("zzgen7_w_b"))))
    @test LK.PL_atom_generator(ld, pre, true, Ref(ib + 1)) == _ag_lat("zzgen7_w_É")
end

@testset "PL_atom_generator_w: the buffer holds the hit and its 0" begin
    ld = _ag_ld()
    atoms = ld.atoms
    _ag_wide(atoms, "zzgen7_w_ā")
    _ag_new(atoms, "zzgen7_w_")
    _ag_new(atoms, "zzgen7_w_É")
    pre = _ag_units("zzgen7_w_")
    function all_w(prefix, buflen)
        out = Vector{Vector{UInt32}}()
        cur = Ref(0)
        state = false
        for _ in 1:10
            h = LK.PL_atom_generator_w(ld, prefix, buflen, state, cur)
            h === nothing && break
            push!(out, h)
            state = true
        end
        return out
    end
    z(s) = vcat(_ag_units(s), UInt32[0])
    @test all_w(pre, 12) == [z("zzgen7_w_ā"), z("zzgen7_w_"), z("zzgen7_w_É")]
    @test all_w(pre, 11) == [z("zzgen7_w_")]                      # 9 characters need 11, 10 characters need 12
    @test all_w(pre, 10) == Vector{UInt32}[]
    cur = Ref(0)
    h = LK.PL_atom_generator_w(ld, pre, 11, false, cur)           # the wide atom does not fit: passed over
    iw = Int(LK.indexAtom(LK.lookupAtom(atoms, _ag_lat("zzgen7_w_"))))
    @test h == z("zzgen7_w_") && cur[] == iw + 1
    @test all_w(_ag_units("zzgen7_w_ā"), 12) == [z("zzgen7_w_ā")]
    @test all_w(vcat(pre, UInt32[0], _ag_units("junk")), 12) ==
        [z("zzgen7_w_ā"), z("zzgen7_w_"), z("zzgen7_w_É")]
end

@testset "an atom without a reference is not offered (global_atom, pl-atom.c)" begin
    # `lookupAtom` takes a reference for its caller, as `PL_new_atom`: such an atom is offered. An atom that a built-in puts on the stack keeps
    # none (test_s13fdmove_swipl.jl asks each one as swipl does), and `PL_unregister_atom` is what gives it back.
    ld = _ag_ld()
    atoms = ld.atoms
    held = [LK.lookupAtom(atoms, _ag_lat(s)) for s in ("zzgen_a", "zzgen_b", "zzgen_cc")]
    LK.lookupAtom(atoms, _ag_lat("zzgen_"))
    @test _ag_all(ld, "zzgen_") == ["zzgen_a", "zzgen_b", "zzgen_cc", "zzgen_"]
    LK.PL_unregister_atom(atoms, held[2], ld)
    @test _ag_all(ld, "zzgen_") == ["zzgen_a", "zzgen_cc", "zzgen_"]
end

@testset "swipl 10 (when installed) answers the same completions for the atoms of the program" begin
    q(s::String) =
        "'" *
        join([
            UInt32(c) < 0x80 ? string(c) : "\\x" * string(UInt32(c), base=16) * "\\" for
            c in s
        ]) * "'"
    ac = "'\$atom_completions'"
    prefixes = [p for (p, _) in _AG_EXPECT]
    lines = String[]
    for s in _AG_KNOWN
        push!(lines, "known(" * q(s) * ").")
    end
    push!(
        lines, "main :- forall(member(P, [" * join([q(p) for p in prefixes], ", ") * "]),"
    )
    push!(
        lines,
        "    ( " * ac *
        "(P, L), msort(L, S), atom_codes(P, PC), maplist(atom_codes, S, SC), format('~w ~w~n', [PC, SC]) ))."
    )
    program = join(lines, "\n") * "\n"
    codes(s::String) = "[" * join([Int(UInt32(c)) for c in s], ",") * "]"
    expect = [
        codes(p) * " [" * join([codes(a) for a in want], ",") * "]" for
        (p, want) in _AG_EXPECT
    ]
    live = nothing
    if Sys.which("swipl") !== nothing
        v = try
            read(Cmd(["swipl", "--version"]), String)
        catch
            ""
        end
        if occursin("version 10.", v)
            dir = mktempdir()
            file = joinpath(dir, "probe.pl")
            write(file, program)
            live = split(
                strip(
                    read(
                        pipeline(
                            Cmd(["swipl", "-q", "-g", "main", "-t", "halt", file]);
                            stderr=devnull
                        ),
                        String
                    )
                ),
                '\n'
            )
        end
    end
    @test live === nothing || live == expect
    @test !isempty(expect) && length(expect) == length(prefixes)
end
