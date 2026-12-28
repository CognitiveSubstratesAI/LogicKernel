# ORIGINAL: the atom table (L1b stage A, src/pl-atom.jl) against pl-atom.c's rules and src/ATOMS at the pin; upstream has no unit test of its atom table (its tests reach it through atom built-ins, which read the table only from stage C here).
# test/core_lang/test_atom_table.jl — white-box, each case hand-written with its reason:
#   * THE DATA: src/pl-atom.jl's generated region is exactly what tools/gen_atoms.jl makes of
#     src/ATOMS AT THE PIN (`git show <commit>:src/ATOMS`) wherever a checkout is found; without
#     one, the test asserts there is none, so it cannot skip silently;
#   * the built-ins: 1081 atoms (`defatom` writes `ATOM("")` first, then the 1080 `A` lines),
#     index 1 the empty atom, `.` registered as `[|]`, every built-in found again by lookup;
#   * lookup: one atom per (bytes, length, type) — the character 0 is part of the text, so `a\0b`,
#     `a`, `""` and `"\0"` are four atoms (a C-string comparison would merge them);
#   * canonicalisation (`textToAtom`): Latin-1 text is a `text_atom`, wider text a `ucs_atom`; the
#     same text as UTF-8 and as wide characters is one atom;
#   * rehash: 20,000 new atoms (more than `ATOMHASHSIZE * 2`), each found again, every index
#     distinct, the built-ins unmoved;
#   * the reserved symbols: `[]` is a `reserved_symbol`, so the text atom `'[]'` is another atom;
#     the blob types' ranks (text 1, then wide text, reserved 0).
#   * ATOM_RESERVE_BATCH is upstream's 64 (a literal pin; its reader `reserveAtom` is tested by test_s13resatom_wb.jl), and a non-unique blob
#     is never in the hash table (PIN1 step C commit 5, fde0211d).
#   * CLAATOM (end of file): ATOM_REF_COUNT, is_volatile_atom, atom_space, `$atom_hashstat/2`, `$atom_references/2`, is_identifier_text.
# NOT HERE, with stage C (when terms are read through the table): the swipl differentials of the
# L1 plan's A list (`[] == '[]'`, the standard order by text, the character 0 in atom built-ins) and
# the BLOB atoms of grounded host values.
using Test, LogicKernel
const LK = LogicKernel
"The term type of the databases below: most test files' (test/term_under_test.jl), so a process compiles one kernel."
const _AT_T = LK.Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}

const _AT_CHECKOUT = get(
    ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL", joinpath(homedir(), "dev-zone", "swipl-devel")
)

"A fresh atom table, as a database's (`do_init_atoms!`)."
_at_table() = LK.do_init_atoms!(LK.atoms_t())

"The bytes of `s` (its UTF-8 code units)."
_at_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))

"The atom a word names in `atoms`."
_at_atom(atoms, w::UInt64) = LK.atomValue(atoms, w)

"How many atoms the hash table's chains hold."
function _at_chained(atoms)
    n = 0
    for i in 1:((@atomic atoms.table).buckets)
        a = @atomic (@atomic atoms.table).table[i]
        while a !== nothing
            n += 1
            a = @atomic a.next
        end
    end
    return n
end

"Is the atom word `w` on a chain of the hash table?"
function _at_inchain(atoms, w::UInt64)
    for i in 1:((@atomic atoms.table).buckets)
        a = @atomic (@atomic atoms.table).table[i]
        while a !== nothing
            a.atom == w && return true
            a = @atomic a.next
        end
    end
    return false
end

# PLVERSION (what `version`, `version_data` and `statistics` answer) is written in src/os/pl-prologflag.jl by hand, the pin in
# tools/SWIPL_VERSION: a sync must move both.
@testset "PLVERSION is the version tools/SWIPL_VERSION names" begin
    pin = joinpath(@__DIR__, "..", "..", "tools", "SWIPL_VERSION")
    named = String[]
    for l in eachline(pin)
        m = match(r"^version:\s*(\d+\.\d+\.\d+)\s*$", l)
        m === nothing || push!(named, String(m[1]))
    end
    @test length(named) == 1                             # the file's side is non-empty, and one
    @test LK.PLVERSION >= 100000                         # and the kernel's side
    major, minor, patch = parse.(Int, split(only(named), '.'))
    @test LK.PLVERSION == major * 10000 + minor * 100 + patch   # pl-version.h's formula
end

if isdir(joinpath(_AT_CHECKOUT, ".git"))
    @testset "src/pl-atom.jl's built-in atoms are src/ATOMS at the pin (tools/gen_atoms.jl)" begin
        m = Module(:GenAtomsCheck)
        Base.include(m, joinpath(pkgdir(LogicKernel), "tools", "gen_atoms.jl"))
        commit = Base.invokelatest(m.atoms_commit, pkgdir(LogicKernel))
        ids, texts = Base.invokelatest(m.atoms_at_pin, _AT_CHECKOUT, commit)
        dst = joinpath(pkgdir(LogicKernel), "src", "pl-atom.jl")
        reg = Base.invokelatest(m.region, ids, texts, commit)
        @test Base.invokelatest(m.rewrite, dst, reg) == read(dst, String)
        @test Tuple(texts) == LK._BUILTIN_ATOMS && Tuple(ids) == LK._BUILTIN_ATOM_IDS
        # defatom.c numbers both from 1: `int atom=1; int functor=1;` — the empty atom is index 1;
        # the 340 functors (stage B) each name an atom of the table
        src = read(`git -C $_AT_CHECKOUT show $commit:src/ATOMS`, String)
        fs = Base.invokelatest(m.parse_functors, src)
        @test length(fs) == 340 && all(f -> f[1] in ids, fs)
        @test count(l -> startswith(l, 'A'), split(src, '\n')) == 1080 == length(texts) - 1
        # the generator refuses an escape it does not handle, and reads `\\` as one backslash
        @test_throws ErrorException Base.invokelatest(m.c_unescape, "a\\nb", "fixture")
        @test Base.invokelatest(m.c_unescape, "\\\\=", "fixture") == "\\="
    end
else
    @info "ATOM TABLE DATA CHECK NOT RUN: no swipl-devel checkout at $_AT_CHECKOUT."
    @testset "the atom data check is skipped only where there is no checkout" begin
        @test !isdir(joinpath(_AT_CHECKOUT, ".git"))
    end
end

@testset "the built-in atoms: 1081, index 1 the empty atom, `.` as `[|]`" begin
    atoms = _at_table()
    @test length(LK._BUILTIN_ATOMS) == 1081 == length(LK._BUILTIN_ATOM_IDS)
    @test LK._BUILTIN_ATOMS[1] == "" && LK._BUILTIN_ATOM_IDS[1] == ""
    @test LK._BUILTIN_ATOMS[2] == "UTF-8" && LK._BUILTIN_ATOM_IDS[2] == "UTF_8"
    @test (@atomic atoms.highest) == 1082 && atoms.builtin == 1082 &&
        atoms.no_hole_before == 1082
    @test (@atomic atoms.statistics_atoms) == 1081        # no atom made at start-up beyond the built-ins
    dot = LK.builtin_atom("dot")
    @test _at_atom(atoms, dot).name == _at_bytes("[|]")          # SWI-7: not "."
    @test LK.lookupAtom(atoms, _at_bytes("[|]")) == dot
    # every built-in text atom is found again by lookup, at its own index
    for (i, s) in enumerate(LK._BUILTIN_ATOMS)
        a = LK.fetchAtomArray(atoms, i)
        a.type === LK.text_atom || continue
        @test LK.lookupAtom(atoms, a.name, a.length) ==
            (UInt64(i) << LK.LMASK_BITS) | LK.TAG_ATOM
    end
    @test LK.indexAtom(LK.builtin_atom("text")) ==
        findfirst(==("text"), LK._BUILTIN_ATOM_IDS)
    @test_throws ArgumentError LK.builtin_atom("no_such_atom_id")
end

@testset "lookup: one atom per (bytes, length, type); the character 0 is text" begin
    atoms = _at_table()
    a1 = LK.lookupAtom(atoms, _at_bytes("hello"))
    @test LK.lookupAtom(atoms, _at_bytes("hello")) == a1                    # the same atom
    a0b = LK.lookupAtom(atoms, UInt8[0x61, 0x00, 0x62])                     # "a\0b", 3 bytes
    a = LK.lookupAtom(atoms, _at_bytes("a"))
    @test a0b != a && _at_atom(atoms, a0b).length == 3                      # not a C string
    @test LK.lookupAtom(atoms, UInt8[0x61, 0x00, 0x62]) == a0b
    nul = LK.lookupAtom(atoms, UInt8[0x00])
    empty = LK.lookupAtom(atoms, UInt8[])
    @test nul != empty && _at_atom(atoms, nul).length == 1 &&
        _at_atom(atoms, empty).length == 0
    @test empty == (UInt64(1) << LK.LMASK_BITS) | LK.TAG_ATOM                # `ATOM_`: index 1
    # a prefix of the bytes passed (`length`) is the key, as upstream's (s, length)
    @test LK.lookupAtom(atoms, _at_bytes("hello world"), 5) == a1
    # a new atom (a name src/ATOMS does not have): the next index, its name padded with one 0
    # byte (`text_atom`'s padding)
    h = @atomic atoms.highest
    n = LK.lookupAtom(atoms, _at_bytes("lk_not_a_builtin_atom"))
    @test LK.indexAtom(n) == h && (@atomic atoms.highest) == h + 1
    @test _at_atom(atoms, n).name == UInt8[_at_bytes("lk_not_a_builtin_atom"); 0x00]
    @test (@atomic _at_atom(atoms, n).references) ==
        UInt32(1) | LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
end

@testset "canonicalisation: Latin-1 is a text atom, wider text a wide one, one atom per text" begin
    atoms = _at_table()
    utf8(s) = LK.PL_chars_t(_at_bytes(s), length(s), LK.ENC_UTF8, false)
    wide(s) = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32[UInt32(c) for c in s])), length(s),
        LK.ENC_WCHAR,
        false
    )
    e = LK.textToAtom(atoms, utf8("é"))                         # U+00E9: Latin-1
    @test _at_atom(atoms, e).type === LK.text_atom && _at_atom(atoms, e).name[1:1] == [0xe9]
    ā = LK.textToAtom(atoms, utf8("ā"))                         # U+0101: wide
    @test _at_atom(atoms, ā).type === LK.ucs_atom && _at_atom(atoms, ā).length == 4
    @test LK.textToAtom(atoms, wide("ā")) == ā                  # the same text: one atom
    @test LK.textToAtom(atoms, wide("é")) == e                  # demoted to Latin-1
    @test LK.textToAtom(atoms, utf8("abc")) == LK.lookupAtom(atoms, _at_bytes("abc"))
    a0ā = LK.textToAtom(atoms, utf8("a\0ā"))
    @test _at_atom(atoms, a0ā).type === LK.ucs_atom && _at_atom(atoms, a0ā).length == 12
    @test LK.textToAtom(atoms, wide("a\0ā")) == a0ā
    # ONE ATOM PER TEXT, whatever the encoding it arrives in (the user's review, 2026-10-14: UTF-8
    # is never canonical, so a text above ASCII cannot hash as two encodings): the same atom WORD
    # from UTF-8, ISO Latin-1 and wide characters — for a Latin-1 character, for one above 0xFF
    # (no Latin-1 form), and for texts holding the character 0
    latin1(bs::Vector{UInt8}) =
        LK.PL_chars_t(copy(bs), length(bs), LK.ENC_ISO_LATIN_1, false)
    @test LK.textToAtom(atoms, utf8("é")) == LK.textToAtom(atoms, latin1(UInt8[0xe9])) ==
        LK.textToAtom(atoms, wide("é")) == e
    @test LK.textToAtom(atoms, utf8("ā")) == LK.textToAtom(atoms, wide("ā")) == ā
    a0e = LK.textToAtom(atoms, latin1(UInt8[0x61, 0x00, 0xe9]))
    @test LK.textToAtom(atoms, utf8("a\0é")) == LK.textToAtom(atoms, wide("a\0é")) == a0e
    @test _at_atom(atoms, a0e).type === LK.text_atom && _at_atom(atoms, a0e).length == 3
    @test LK.textToAtom(atoms, utf8("a\0ā")) == LK.textToAtom(atoms, wide("a\0ā"))
    # a UTF-8 text is never canonical: canonicalising it gives ISO Latin-1 or wide text
    for s in ("abc", "é", "ā", "a\0é")
        t = utf8(s)
        @test LK.PL_canonicalise_text(t) == 1 && t.canonical
        @test t.encoding in (LK.ENC_ISO_LATIN_1, LK.ENC_WCHAR)
    end
    # wide text must be Unicode: a surrogate is refused (0, ERR_TEXT_INVALID_CODE_POINT)
    bad = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32[0xd800])), 1, LK.ENC_WCHAR, false
    )
    @test LK.PL_canonicalise_text(bad) == LK.ERR_TEXT_INVALID_CODE_POINT
    @test LK.textToAtom(
        atoms,
        LK.PL_chars_t(
            Vector{UInt8}(reinterpret(UInt8, UInt32[0xd800])), 1, LK.ENC_WCHAR, false
        )
    ) == 0
    # the blob types' ranks: text 1, wide text 2 once registered, reserved symbols 0
    ranks = Dict(r.type.name => r.rank for r in atoms.types)
    @test ranks["text"] == 1 && ranks["ucs_text"] == 2 && ranks["reserved_symbol"] == 0
    @test atoms.nontext_rank == 0
    pads = Dict(r.type.name => r.padding for r in atoms.types)
    @test pads["text"] == 1 && pads["ucs_text"] == 4 && pads["reserved_symbol"] == 1
end

@testset "rehash: 20,000 new atoms, each found again; the built-ins unmoved" begin
    atoms = _at_table()
    builtins = [LK.fetchAtomArray(atoms, i) for i in 1:length(LK._BUILTIN_ATOMS)]
    @test (@atomic atoms.table).buckets == LK.ATOMHASHSIZE
    ws = [LK.lookupAtom(atoms, _at_bytes("atom_$i")) for i in 1:20_000]
    @test allunique(ws)
    @test (@atomic atoms.table).buckets > LK.ATOMHASHSIZE                    # it rehashed
    @test (@atomic atoms.table).buckets * 2 >= (@atomic atoms.statistics_atoms)
    @test all(i -> LK.lookupAtom(atoms, _at_bytes("atom_$i")) == ws[i], 1:20_000)
    @test all(i -> LK.fetchAtomArray(atoms, i) === builtins[i], eachindex(builtins))
    @test LK.lookupAtom(atoms, _at_bytes("text")) == LK.builtin_atom("text")
end

@testset "ATOM_RESERVE_BATCH is upstream's 64; a non-unique blob is never in the table (fde0211d)" begin
    # PIN: pl-incl.h:1431 `#define ATOM_RESERVE_BATCH 64` at swipl-devel 18168e62 (fde0211d, "Threads
    # reserve atom slots in batches of ATOM_RESERVE_BATCH (64)"). A C constant: no swipl answers it, so this is a literal. Its reader
    # is `reserveAtom(atoms, ld)` (S13RESATOM): the rows of test_s13resatom_wb.jl count the slots of a batch.
    @test LK.ATOM_RESERVE_BATCH == 64
    # lookupBlob for a non-unique blob (pl-atom.c, fde0211d: "other blobs are not in the table"): the table is neither searched nor
    # extended, so the same bytes give a NEW atom each time, `new` is true each time, and no bucket chain holds it.
    atoms = _at_table()
    ntype = LK.PL_blob_t(UInt32(0), "lk_nonunique")                 # neither PL_BLOB_UNIQUE nor PL_BLOB_TEXT
    LK.PL_register_blob_type(atoms, ntype)                          # registering makes the type's NAME a (text) atom: chained
    before = _at_chained(atoms)
    w1, new1 = LK.lookupBlob(atoms, _at_bytes("same bytes"), 10, ntype)
    w2, new2 = LK.lookupBlob(atoms, _at_bytes("same bytes"), 10, ntype)
    @test new1 && new2 && w1 != w2
    @test _at_chained(atoms) == before && !_at_inchain(atoms, w1) && !_at_inchain(atoms, w2)
    @test _at_atom(atoms, w1).type === ntype &&
        _at_atom(atoms, w2).name == _at_bytes("same bytes")
    # a unique blob of the same bytes is its own atom, and IS found again (the control: the walk above sees chained atoms)
    wt, newt = LK.lookupBlob(atoms, _at_bytes("same bytes"), 10, LK.text_atom)
    @test newt && wt != w1 && wt != w2 && _at_inchain(atoms, wt)
    @test LK.lookupBlob(atoms, _at_bytes("same bytes"), 10, LK.text_atom) == (wt, false)
end

@testset "the reserved symbols: `[]` is not the text atom '[]'" begin
    atoms = _at_table()
    nil = LK.builtin_atom("nil")
    @test _at_atom(atoms, nil).type === LK.reserved_symbol
    @test _at_atom(atoms, nil).name == _at_bytes("[]")
    for id in ("dict", "trienode", "no_value", "term_t_free")
        @test _at_atom(atoms, LK.builtin_atom(id)).type === LK.reserved_symbol
    end
    quoted = LK.lookupAtom(atoms, _at_bytes("[]"))                 # the text atom '[]'
    @test quoted != nil && _at_atom(atoms, quoted).type === LK.text_atom
    @test first(LK.lookupBlob(atoms, _at_bytes("[]"), 2, LK.reserved_symbol)) == nil
end

@testset "a database holds its own atom table" begin
    gd1 = LK.PL_global_data{_AT_T}()
    gd2 = LK.PL_global_data{_AT_T}()
    @test gd1.atoms.initialised && gd1.atoms !== gd2.atoms
    w = LK.lookupAtom(gd1.atoms, _at_bytes("only_in_one"))
    # gd2 has not got it: the slot is free there (the boot's collected atoms leave free slots, and the first one is taken)
    other = LK.fetchAtomArray(gd2.atoms, LK.indexAtom(w))
    @test !LK.ATOM_IS_VALID(@atomic other.references)
    @test LK.lookupAtom(gd1.atoms, _at_bytes("only_in_one")) == w
end

@testset "PL_get_text: a wide code list is UTF-8 and NOT canonical; its atom is the wide text's" begin
    T = _AT_T
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    cons(h, t) = mk_expr(T, T[mk_sym(T, Symbol("[|]")), h, t])
    codes = foldr(cons, [mk_gnd(T, Int64(c)) for c in (0x61, 0x101)]; init=mk_nil(T))
    fid = LK.PL_open_foreign_frame(ld)
    l = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, l + 1, codes)
    text = LK.PL_get_text(ld, l, LK.CVT_LIST)
    @test text !== nothing && text.encoding === LK.ENC_UTF8 && !text.canonical
    w = LK.textToAtom(gd.atoms, text)
    @test text.canonical && text.encoding === LK.ENC_WCHAR
    wide = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32[0x61, 0x101])), 2, LK.ENC_WCHAR, false
    )
    @test w == LK.textToAtom(gd.atoms, wide) && _at_atom(gd.atoms, w).type === LK.ucs_atom
    LK.PL_close_foreign_frame(ld, fid)
end

# ── CLAATOM: the class-A rows of pl-atom.c (ATOM_REF_COUNT, is_volatile_atom, atom_space,
# `$atom_hashstat/2`, `$atom_references/2`) and `is_identifier_text` (os/pl-text.jl). Expected values come from swipl
# 10.1.20 (the pin's build) where it can be asked; what it cannot answer is said in the testset. ──────────────────

@testset "ATOM_REF_COUNT masks the state bits off the references word (pl-incl.h)" begin
    flags = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
    @test LK.ATOM_REF_COUNT(UInt32(1) | flags) == 1
    @test LK.ATOM_REF_COUNT(flags) == 0
    @test LK.ATOM_REF_COUNT(UInt32(0)) == 0
    @test LK.ATOM_REF_COUNT(UInt32(12345) | flags) == 12345
    @test LK.ATOM_REF_COUNT_MASK == ~LK.ATOM_STATE_MASK
    atoms = _at_table()
    text = _at_atom(atoms, LK.builtin_atom("text"))
    @test LK.ATOM_REF_COUNT(@atomic text.references) == 0         # built-in: no count
    n = LK.lookupAtom(atoms, _at_bytes("lk_ref_count_probe"))
    @test LK.ATOM_REF_COUNT(@atomic _at_atom(atoms, n).references) == 1                           # looked up: one
end

@testset "is_volatile_atom: only an atom above the built-ins with no references (pl-atom.c)" begin
    atoms = _at_table()
    @test !LK.is_volatile_atom(atoms, LK.builtin_atom("text"))
    @test !LK.is_volatile_atom(atoms, LK.builtin_atom("nil"))
    @test !LK.is_volatile_atom(atoms, (UInt64(1) << LK.LMASK_BITS) | LK.TAG_ATOM)         # the empty atom, index 1
    # `index >= builtin` is the test: the first atom past the built-ins
    n = LK.lookupAtom(atoms, _at_bytes("lk_volatile_probe"))
    @test LK.indexAtom(n) >= atoms.builtin
    @test !LK.is_volatile_atom(atoms, n)                                    # references != 0
    a = _at_atom(atoms, n)
    saved = @atomic a.references
    @atomic a.references = UInt32(0)
    @test LK.is_volatile_atom(atoms, n)
    @atomic a.references = saved
    @test !LK.is_volatile_atom(atoms, n)
    # the word is compared whole (`p->references == 0`): a count of 0 with the state bits set is not volatile
    @atomic a.references = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
    @test !LK.is_volatile_atom(atoms, n)
    @atomic a.references = saved
    # a built-in atom with references 0 is still not volatile (index < builtin)
    b = _at_atom(atoms, LK.builtin_atom("text"))
    bsaved = @atomic b.references
    @atomic b.references = UInt32(0)
    @test !LK.is_volatile_atom(atoms, LK.builtin_atom("text"))
    @atomic b.references = bsaved
end

# The independent computation: swipl's formula (pl-atom.c atom_space) written afresh in the test from the table's own
# fields, with `1 << (63 - leading_zeros(h))` for `MSB(h)`. swipl's own `statistics(atom_space, N)` is NOT comparable: it
# counts its C layout over a different atom set (its 10.1.20 build holds more atoms), so only the formula is pinned.
function _at_space(atoms)
    top = 1 << (63 - leading_zeros(@atomic atoms.highest))
    data = 0
    for i in 1:((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        ((@atomic a.references) & LK.ATOM_VALID_REFERENCE) != 0 && (data += a.length)
    end
    return 2 * top * 48 + (@atomic atoms.table).buckets * 8 + data
end

@testset "atom_space: the C layout's byte count over the table's own atoms (pl-atom.c)" begin
    atoms = _at_table()
    @test LK.ATOM_STRUCT_SIZE == 48 && LK.ATOM_POINTER_SIZE == 8
    @test LK.atom_space(atoms) == _at_space(atoms) > 0
    # one new atom of a 21-byte name, no block boundary (highest 1082 -> 1083 stays in 1024..2047) and no rehash
    name = "lk_atom_space_probe_ab"
    before = LK.atom_space(atoms)
    buckets = (@atomic atoms.table).buckets
    h = @atomic atoms.highest
    n = LK.lookupAtom(atoms, _at_bytes(name))
    @test (@atomic atoms.highest) == h + 1 && (@atomic atoms.table).buckets == buckets
    @test _at_atom(atoms, n).length == ncodeunits(name)
    @test LK.atom_space(atoms) == before + ncodeunits(name)                 # grows by exactly the text's length
    @test LK.atom_space(atoms) == _at_space(atoms)
    # an atom that is no longer valid is not counted
    a = _at_atom(atoms, n)
    saved = @atomic a.references
    @atomic a.references = UInt32(0)
    @test LK.atom_space(atoms) == before
    @atomic a.references = saved
    # past a block boundary the array term doubles: fill up to highest = 2048 (each fill name is 20+ bytes)
    for i in 1:(2048 - (@atomic atoms.highest))
        LK.lookupAtom(atoms, _at_bytes("lk_atom_space_fill_$i"))
    end
    @test (@atomic atoms.highest) == 2048 && LK.atom_space(atoms) == _at_space(atoms)
    @test LK.atom_space(atoms) > before + 980 * 20                  # grew by the texts and the doubled array
end

# $atom_hashstat/2, called directly on the engine and through its `system` procedure. swipl 10.1.20:
# `'$atom_hashstat'(0, N)` gives an integer; -1 fails; `a` fails; its bucket layout (and so each N) differs from this
# table's, so only the invariants of the table are pinned: the chain lengths are the table's own.
function _at_call2(gd, ld, name::String, put1::Function)
    T = _AT_T
    proc = LK.isCurrentProcedure(
        LK.sym_key(mk_sym(T, Symbol(name))), 2, LK.MODULE_system(gd)
    )
    proc === nothing && return (:noproc, nothing, nothing)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    put1(a)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    n = rc == LK.PL_S_LAST ? LK.PL_get_integer(ld, a + 1) : nothing
    ex = if rc == LK.PL_S_EXCEPTION
        LK.export_cells(ld, LK.cell_export{T}(), -(LK.PL_exception(ld, qid) + 1))
    else
        nothing
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return (rc, n, ex)
end

@testset "\$atom_hashstat/2: every bucket's chain length; they sum to the atom count" begin
    T = _AT_T
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    for i in 1:50                                                   # some non-built-in atoms too
        LK.lookupAtom(gd.atoms, _at_bytes("lk_hashstat_probe_$i"))
    end
    atoms = gd.atoms
    buckets = (@atomic atoms.table).buckets
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    total = 0
    allmatch = true
    for i in 0:(buckets - 1)
        LK.PL_put_integer(ld, t, i)
        LK.PL_put_variable(ld, t + 1)
        rc = LK.pl_atom_hashstat(ld, t, t + 1)
        n = LK.PL_get_integer(ld, t + 1)
        len = 0
        a = @atomic (@atomic atoms.table).table[i + 1]
        while a !== nothing
            len += 1
            a = @atomic a.next
        end
        allmatch &= rc == LK.FTRUE && n == len
        total += n === nothing ? 0 : n
    end
    @test allmatch                                                  # each N is that bucket's chain length
    # every atom of a unique blob type is on a chain (a database's start-up may add atoms beyond the 1081 built-ins and
    # the 50 above, hence no literal total)
    @test total == _at_chained(atoms) &&
        1081 + 50 <= total <= (@atomic atoms.statistics_atoms)
    # out of range and not an integer: fail (swipl 10.1.20: -1 fails, `a` fails)
    for put in (t -> LK.PL_put_integer(ld, t, -1), t -> LK.PL_put_integer(ld, t, buckets),
        t -> LK.PL_put_atom(ld, t, mk_sym(T, :a)))
        put(t)
        LK.PL_put_variable(ld, t + 1)
        @test LK.pl_atom_hashstat(ld, t, t + 1) == LK.FFALSE
    end
    LK.PL_close_foreign_frame(ld, fid)
    # through the system procedure: the registration `FRG("$atom_hashstat", 2, ...)` of pl-ext.c:167
    rc, n, _ = _at_call2(gd, ld, "\$atom_hashstat", a -> LK.PL_put_integer(ld, a, 0))
    @test rc == LK.PL_S_LAST && n isa Int && n >= 0
    @test n == (
        let k = 0, a = @atomic (@atomic atoms.table).table[1]
            while a !== nothing
                k += 1
                a = @atomic a.next
            end
            k
        end
    )
    rc, _, _ = _at_call2(gd, ld, "\$atom_hashstat", a -> LK.PL_put_integer(ld, a, -1))
    @test rc == LK.PL_S_FALSE
end

# $atom_references/2. swipl 10.1.20: `catch('$atom_references'(f(x),_),error(E,_),true)` gives type_error(atom,f(x)); an
# unbound atom gives instantiation_error; a string gives type_error(atom,"s"). An atom that only a term
# reference holds has no registered reference: 0, as swipl's answer for a fresh atom of the query.
@testset "\$atom_references/2: the references word; type_error(atom, X) for a non-atom (pl-atom.c)" begin
    T = _AT_T
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, mk_sym(T, :lk_refs_probe))
    @test LK.pl_atom_references2_va(ld, t, 2, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, t + 1) == 0
    LK.PL_register_atom(ld, mk_sym(T, :lk_refs_probe))              # one registered reference
    LK.PL_put_variable(ld, t + 1)
    @test LK.pl_atom_references2_va(ld, t, 2, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, t + 1) == 1
    LK.PL_unregister_atom(ld, mk_sym(T, :lk_refs_probe))
    LK.PL_put_variable(ld, t + 1)
    LK.PL_put_atom(ld, t, mk_sym(T, :text))                         # a built-in atom: no count
    @test LK.pl_atom_references2_va(ld, t, 2, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, t + 1) == 0
    LK.PL_close_foreign_frame(ld, fid)
    # through the system procedure (registration in `PL_predicates_from_atom`) and the error cases, read as swipl's
    rc, n, _ = _at_call2(
        gd, ld, "\$atom_references", a -> LK.PL_put_atom(ld, a, mk_sym(T, :lk_refs_probe))
    )
    @test rc == LK.PL_S_LAST && n == 0
    fx = mk_expr(T, T[mk_sym(T, :f), mk_sym(T, :x)])
    rc, _, ex = _at_call2(gd, ld, "\$atom_references", a -> LK.putSlotValue!(ld, a + 1, fx))
    @test rc == LK.PL_S_EXCEPTION && ex !== nothing
    formal = LK.child(ex, 2)                                        # error(Formal, _)
    @test LK.nchildren(formal) == 3
    @test LK.sym_key(LK.child(formal, 1)) == LK.sym_key(mk_sym(T, :type_error))
    @test LK.sym_key(LK.child(formal, 2)) == LK.sym_key(mk_sym(T, :atom))
    @test LK.nchildren(LK.child(formal, 3)) == 2                    # f(x)
    rc, _, ex = _at_call2(gd, ld, "\$atom_references", a -> LK.PL_put_variable(ld, a))
    @test rc == LK.PL_S_EXCEPTION                                   # swipl: instantiation_error
    @test LK.sym_key(LK.child(ex, 2)) == LK.sym_key(mk_sym(T, :instantiation_error))
end

# is_identifier_text. Expected values: swipl's `code_type(C, prolog_atom_start)` / `prolog_identifier_continue` (the two
# tables this function walks): 0'a y y, 0'A n y, 0'_ n y, 0'1 n y, 0'  n n, 0x101 y y, 0xE9 y y, 0xC9 n y (asked
# of swipl 10.1.20). swipl has no predicate for `is_identifier_text` itself (static, used by atom completion).
@testset "is_identifier_text: atom-start first, identifier-continue after, empty is false (pl-atom.c)" begin
    latin1(s) =
        LK.PL_chars_t(Vector{UInt8}(codeunits(s)), ncodeunits(s), LK.ENC_ISO_LATIN_1, true)
    latin1(b::Vector{UInt8}) = LK.PL_chars_t(b, length(b), LK.ENC_ISO_LATIN_1, true)
    wide(cs) = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32[cs...])), length(cs), LK.ENC_WCHAR, true
    )
    @test LK.is_identifier_text(latin1("abc_1"))
    @test LK.is_identifier_text(latin1("a"))
    @test !LK.is_identifier_text(latin1("Abc"))                     # upper case starts a variable
    @test !LK.is_identifier_text(latin1("_a"))                      # so does _
    @test !LK.is_identifier_text(latin1(""))                        # length 0
    @test !LK.is_identifier_text(latin1("a b"))                     # a blank is no continue character
    @test !LK.is_identifier_text(latin1("ab "))                     # the last character counts
    @test !LK.is_identifier_text(latin1("a "))                      # so does the only one after the first
    @test !LK.is_identifier_text(latin1("1a"))                      # a digit does not start
    @test LK.is_identifier_text(latin1("aA_1"))                     # upper case continues
    @test LK.is_identifier_text(latin1(UInt8[0xe9, 0x61]))          # U+00E9 starts, as swipl says
    @test !LK.is_identifier_text(latin1(UInt8[0xc9, 0x61]))         # U+00C9 is upper case: no start
    @test LK.is_identifier_text(wide([0x61, 0x101]))
    @test LK.is_identifier_text(wide([0x101]))
    @test LK.is_identifier_text(wide([0x101, 0x41, 0x5f]))
    @test !LK.is_identifier_text(wide([0x41, 0x101]))
    @test !LK.is_identifier_text(wide([0x61, 0x20, 0x101]))
    @test !LK.is_identifier_text(wide(UInt32[]))
    # the same chars through the callees the C text calls, so the pin is the table and not the loop
    for c in (0x61, 0x41, 0x5f, 0x31, 0x20, 0x101, 0xe9, 0xc9)
        @test LK.is_identifier_text(wide([c, 0x61])) == LK.f_is_prolog_atom_start(Int(c))
        @test LK.is_identifier_text(wide([0x61, c])) ==
            LK.f_is_prolog_identifier_continue(Int(c))
    end
    # a UTF-8 text is not canonical (PL_chars_t): upstream asserts
    @test_throws AssertionError LK.is_identifier_text(
        LK.PL_chars_t(UInt8[0x61], 1, LK.ENC_UTF8, false)
    )
end

# statistics(atom_space, N): `swi_statistics` reads `atom_space` over the database's atom table (pl-prims.c; CLAATOM). The
# number is the C layout's byte count (MEMORY-DIVERGES, src/pl-atom.jl), not swipl's, so it is pinned against `atom_space`.
@testset "swi_statistics(:atom_space): the key reads atom_space over the table (CLAATOM)" begin
    T = _AT_T
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    v = LK.number()
    @test LK.swi_statistics(ld, :atom_space, v) == 1
    @test v.i == LK.atom_space(ld.atoms) > 0
    before = v.i
    LK.lookupAtom(ld.atoms, _at_bytes("lk_statistics_atom_space_probe"))
    @test LK.swi_statistics(ld, :atom_space, v) == 1
    @test v.i == LK.atom_space(ld.atoms) && v.i > before
end

# The static buffer and byte-order helpers of pl-text.c (bufsize_text,
# globalSpaceRequirement, ui64toa, i64toa, flip_shorts, native_byte_order, utf8tobuffer,
# addUTF16Buffer*). They are `static` in C, so swipl cannot be asked: the expected values
# are written by hand from the C source (the digits of a number, the bytes of an encoding,
# `2 + (len+8)/8` words).
@testset "pl-text.c buffer helpers: sizes, digits, byte order, UTF-8 and UTF-16 units" begin
    chars(enc, n) = LK.PL_chars_t(UInt8[], n, enc, false)
    str(v) = String(copy(v))
    # bufsize_text: one byte a unit, four for ENC_WCHAR, no other encoding
    for enc in (
        LK.ENC_ISO_LATIN_1, LK.ENC_ASCII, LK.ENC_UTF8, LK.ENC_UTF16BE,
        LK.ENC_UTF16LE, LK.ENC_ANSI
    )
        @test LK.bufsize_text(chars(enc, 0), 5) == 5
    end
    @test LK.bufsize_text(chars(LK.ENC_WCHAR, 0), 5) == 20
    @test_throws ErrorException LK.bufsize_text(chars(LK.ENC_UNKNOWN, 0), 5)
    # globalSpaceRequirement: 2 + (len+8)/8 words, len = bytes with the terminator
    @test LK.globalSpaceRequirement(chars(LK.ENC_ISO_LATIN_1, 0)) == 3
    @test LK.globalSpaceRequirement(chars(LK.ENC_ISO_LATIN_1, 7)) == 4
    @test LK.globalSpaceRequirement(chars(LK.ENC_WCHAR, 1)) == 4
    # ui64toa and i64toa append the digits to `out`
    @test str(LK.ui64toa(typemax(UInt64), UInt8[], 16)) == "ffffffffffffffff"
    @test str(LK.ui64toa(UInt64(0), UInt8[], 10)) == "0"
    @test str(LK.ui64toa(UInt64(5), UInt8[], 2)) == "101"
    @test str(LK.ui64toa(UInt64(7), UInt8[0x78], 10)) == "x7"           # appended
    @test str(LK.i64toa(typemin(Int64), UInt8[], 10)) == "-9223372036854775808"
    @test str(LK.i64toa(Int64(-255), UInt8[], 16)) == "-ff"
    @test str(LK.i64toa(Int64(255), UInt8[], 16)) == "ff"
    @test_throws AssertionError LK.ui64toa(UInt64(1), UInt8[], 17)
    # flip_shorts!: the two bytes of each 16-bit unit of the range, in place
    s = UInt8[1, 2, 3, 4]
    LK.flip_shorts!(s, 1, 4)
    @test s == UInt8[2, 1, 4, 3]
    s = UInt8[1, 2, 3, 4, 5, 6]
    LK.flip_shorts!(s, 3, 2)
    @test s == UInt8[1, 2, 4, 3, 5, 6]
    # native_byte_order: the order of this machine (little-endian: UTF-16LE)
    little = Base.ENDIAN_BOM == 0x04030201
    @test LK.native_byte_order(LK.ENC_UTF16LE) == little
    @test LK.native_byte_order(LK.ENC_UTF16BE) == !little
    @test !LK.native_byte_order(LK.ENC_UTF8) && !LK.native_byte_order(LK.ENC_WCHAR)
    # utf8tobuffer: ASCII one byte, é two, U+1F600 four
    b = UInt8[]
    LK.utf8tobuffer(65, b)
    @test b == UInt8[0x41]
    LK.utf8tobuffer(233, b)
    @test b == UInt8[0x41, 0xc3, 0xa9]
    b = UInt8[]
    LK.utf8tobuffer(128512, b)
    @test b == UInt8[0xf0, 0x9f, 0x98, 0x80]
    # addUTF16Buffer: one unit in the encoding's byte order, a surrogate pair above 0xffff
    for (enc, order) in ((LK.ENC_UTF16LE, identity), (LK.ENC_UTF16BE, reverse))
        b = UInt8[]
        LK.addUTF16Buffer(b, 65, enc)
        @test b == order(UInt8[0x41, 0x00])
        b = UInt8[]
        LK.addUTF16Buffer(b, 128512, enc)                              # D83D DE00
        @test b == vcat(order(UInt8[0x3d, 0xd8]), order(UInt8[0x00, 0xde]))
        b = UInt8[]
        LK.addUTF16Buffer_unit(b, 4660, enc)
        @test b == order(UInt8[0x34, 0x12])
    end
end
