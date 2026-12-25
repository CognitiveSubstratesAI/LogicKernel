# ORIGINAL: white-box rows of the pl-fli.c functions FLI7 ports (PL_new_atom, uncachedCodeToAtom, PL_get_atom_chars,
# PL_unify_atom_chars, PL_unify_atom_nchars, PL_unify_int64_ex, PL_unify_uint64, initUCSAtoms, isUCSAtom, get_atom_text,
# compareUCSAtom; piece 2: PL_put_functor, _PL_put_atomic, PL_put_blob, PL_unify_blob, PL_get_blob, PL_blob_data,
# blob_write_usc_atom, is_text_value, PL_predicate_info, _PL_unregister_keys, PL_unify_output, PL_version_info, bindExtensions,
# put_xpce_ref_arg) on an unbooted database — no swipl-devel counterpart for a C call of the foreign interface.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _F7 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f7a(x::String) = lk_sym(_F7, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f7_engine()
    gd = LK.setupProlog(_F7)
    ld = LK.PL_local_data{_F7}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A new term reference holding the atom `x`."
function _f7_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _f7a(x))
    return t
end

"A new term reference holding the integer `i`."
function _f7_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding a fresh variable."
function _f7_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"The word of the wide text atom of the code points `cps` (lookupBlob with the type ucs_atom)."
function _f7_wide(atoms, cps::Vector{UInt32})
    bytes = Vector{UInt8}(reinterpret(UInt8, cps))
    return first(LK.lookupBlob(atoms, bytes, length(bytes), LK.ucs_atom))
end

@testset "PL_new_atom (pl-fli.c:692)" begin
    _, ld = _f7_engine()
    # lookupAtom(s, strlen(s)): the bytes up to the first NUL
    @test lk_name(LK.PL_new_atom(ld, collect(codeunits("foo")))) == :foo
    @test lk_name(LK.PL_new_atom(ld, UInt8[0x66, 0x6f, 0x00, 0x62, 0x61, 0x72])) == :fo
    @test lk_name(LK.PL_new_atom(ld, UInt8[0x00, 0x61])) == Symbol("")      # strlen 0
    @test lk_name(LK.PL_new_atom(ld, UInt8[])) == Symbol("")
    # ISO Latin-1: the byte 0xE9 is the character é
    @test lk_name(LK.PL_new_atom(ld, UInt8[0x61, 0xE9])) == Symbol("aé")
    # one atom per text: the atom `PL_new_atom_nchars` makes of the same bytes
    @test lk_eq(
        LK.PL_new_atom(ld, collect(codeunits("abc"))),
        LK.PL_new_atom_nchars(ld, 3, collect(codeunits("abc")))
    )
end

@testset "uncachedCodeToAtom (pl-fli.c:3570)" begin
    # chrcode < 256: lookupAtom of one byte
    @test lk_name(LK.uncachedCodeToAtom(_F7, 97)) == :a
    @test lk_name(LK.uncachedCodeToAtom(_F7, 233)) == Symbol("é")
    # a code above 255: a ucs_text blob of one wide character
    @test lk_name(LK.uncachedCodeToAtom(_F7, 8364)) == Symbol("€")
    @test lk_name(LK.uncachedCodeToAtom(_F7, 128512)) == Symbol("😀")
    # the same atom as codeToAtom's cached one, for every range
    for c in (97, 255, 256, 8364)
        @test lk_eq(LK.uncachedCodeToAtom(_F7, c), LK.codeToAtom(_F7, c))
    end
end

@testset "PL_get_atom_chars (pl-fli.c:2056)" begin
    _, ld = _f7_engine()
    # a text atom: the atom record's bytes, `a->name`
    r = LK.PL_get_atom_chars(ld, _f7_atom(ld, "abc"))
    @test r !== nothing
    @test r[1:3] == UInt8['a', 'b', 'c']
    # an ISO Latin-1 atom: one byte per character
    r = LK.PL_get_atom_chars(ld, _f7_atom(ld, "aé"))
    @test r !== nothing && r[1:2] == UInt8[0x61, 0xE9]
    # `[]` is a reserved symbol, no PL_BLOB_TEXT; an integer and a variable are no atom
    nil = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, nil)
    @test LK.PL_get_atom_chars(ld, nil) === nothing
    @test LK.PL_get_atom_chars(ld, _f7_int(ld, 1)) === nothing
    @test LK.PL_get_atom_chars(ld, _f7_var(ld)) === nothing
    # the same bytes as PL_get_atom_nchars
    t = _f7_atom(ld, "xyz")
    @test LK.PL_get_atom_chars(ld, t) == LK.PL_get_atom_nchars(ld, t)[2]
end

@testset "PL_unify_atom_chars, PL_unify_atom_nchars (pl-fli.c:3544, :3557)" begin
    _, ld = _f7_engine()
    abc = collect(codeunits("abc"))
    # an unbound variable gets the atom
    v = _f7_var(ld)
    @test LK.PL_unify_atom_chars(ld, v, abc)
    @test lk_eq(LK.PL_get_atom(ld, v), _f7a("abc"))
    # an atom of the same text unifies, another does not
    @test LK.PL_unify_atom_chars(ld, _f7_atom(ld, "abc"), abc)
    @test !LK.PL_unify_atom_chars(ld, _f7_atom(ld, "abd"), abc)
    @test !LK.PL_unify_atom_chars(ld, _f7_int(ld, 1), abc)
    # strlen: the bytes up to the first NUL
    @test LK.PL_unify_atom_chars(ld, _f7_atom(ld, "ab"), UInt8[0x61, 0x62, 0x00, 0x63])
    # nchars: the first len bytes
    @test LK.PL_unify_atom_nchars(ld, _f7_atom(ld, "ab"), 2, abc)
    @test !LK.PL_unify_atom_nchars(ld, _f7_atom(ld, "abc"), 2, abc)
    v = _f7_var(ld)
    @test LK.PL_unify_atom_nchars(ld, v, 0, abc)
    @test lk_eq(LK.PL_get_atom(ld, v), _f7a(""))
    v = _f7_var(ld)
    @test LK.PL_unify_atom_nchars(ld, v, 3, UInt8[0x61, 0xE9, 0x63])
    @test lk_name(LK.PL_get_atom(ld, v)) == Symbol("aéc")
end

@testset "PL_unify_int64_ex (pl-fli.c:3778)" begin
    _, ld = _f7_engine()
    # an unbound variable gets the integer; an equal integer unifies, another does not
    v = _f7_var(ld)
    @test LK.PL_unify_int64_ex(ld, v, 5)
    @test LK.PL_get_int64(ld, v) == 5
    @test LK.PL_unify_int64_ex(ld, v, 5)
    @test !LK.PL_unify_int64_ex(ld, v, 6)
    @test LK.PL_exception(ld, 0) == 0                           # an integer that differs is no error
    # a value past the tagged range (put_int64)
    big = 2^62 + 7
    v = _f7_var(ld)
    @test LK.PL_unify_int64_ex(ld, v, big)
    @test LK.PL_get_int64(ld, v) == big
    @test !LK.PL_unify_int64_ex(ld, v, big + 1)
    # `ex`: a term that is no integer is a type error (the plain PL_unify_int64 only fails)
    a = _f7_atom(ld, "a")
    @test !LK.PL_unify_int64(ld, a, 1)
    @test LK.PL_exception(ld, 0) == 0
    @test !LK.PL_unify_int64_ex(ld, a, 1)
    @test LK.PL_exception(ld, 0) != 0
end

@testset "PL_unify_uint64 (pl-fli.c:3788)" begin
    _, ld = _f7_engine()
    # (int64_t)i >= 0: unify_int64_ex(t, i, true)
    v = _f7_var(ld)
    @test LK.PL_unify_uint64(ld, v, UInt64(42))
    @test LK.PL_get_int64(ld, v) == 42
    @test LK.PL_unify_uint64(ld, v, UInt64(42))
    @test !LK.PL_unify_uint64(ld, v, UInt64(43))
    # zero is on the small branch ((int64_t)0 >= 0)
    v = _f7_var(ld)
    @test LK.PL_unify_uint64(ld, v, UInt64(0))
    @test LK.PL_get_int64(ld, v) == 0
    @test !LK.PL_unify_uint64(ld, v, UInt64(1))
    v = _f7_var(ld)
    @test LK.PL_unify_uint64(ld, v, UInt64(typemax(Int64)))
    @test LK.PL_get_int64(ld, v) == typemax(Int64)
    # `ex` is true on this branch: an atom is a type error
    @test LK.PL_exception(ld, 0) == 0
    @test !LK.PL_unify_uint64(ld, _f7_atom(ld, "a"), UInt64(1))
    @test LK.PL_exception(ld, 0) != 0
end

@testset "PL_unify_uint64, past Int64 (pl-fli.c:3788)" begin
    _, ld = _f7_engine()
    i = UInt64(typemax(Int64)) + UInt64(5)                      # 2^63 + 4: (int64_t)i < 0
    # an unbound variable: put_uint64, then PL_unify_atomic
    v = _f7_var(ld)
    @test LK.PL_unify_uint64(ld, v, i)
    n = LK.number()
    @test LK.PL_get_number(ld, v, n)
    @test n.type == LK.V_MPZ
    @test n.mpz == BigInt(i)
    # bound to a big integer: compared through mpz_to_uint64
    @test LK.PL_unify_uint64(ld, v, i)
    @test !LK.PL_unify_uint64(ld, v, i + UInt64(1))
    @test !LK.PL_unify_uint64(ld, v, typemax(UInt64))
    # bound to a small integer (V_INTEGER: "we have a too big integer"): false
    @test !LK.PL_unify_uint64(ld, _f7_int(ld, 5), i)
    # bound to a non-number: false, no exception
    @test !LK.PL_unify_uint64(ld, _f7_atom(ld, "a"), i)
    @test LK.PL_exception(ld, 0) == 0
    # the largest value
    v = _f7_var(ld)
    @test LK.PL_unify_uint64(ld, v, typemax(UInt64))
    @test LK.PL_get_number(ld, v, n) && n.mpz == BigInt(typemax(UInt64))
    @test LK.PL_unify_uint64(ld, v, typemax(UInt64))
end

@testset "the wide-character atoms (pl-fli.c:841, :847, :917, :941)" begin
    gd, ld = _f7_engine()
    atoms = gd.atoms
    # initUCSAtoms: registers ucs_text (a second call finds it registered)
    LK.initUCSAtoms(atoms)
    LK.initUCSAtoms(atoms)
    @test LK._blob_registration(atoms, LK.ucs_atom) !== nothing
    wa = _f7_wide(atoms, UInt32[0x20AC, 0x61])
    wb = _f7_wide(atoms, UInt32[0x20AC, 0x62])
    wc = _f7_wide(atoms, UInt32[0x20AC])
    wd = _f7_wide(atoms, UInt32[0x61])
    # isUCSAtom: the type is ucs_atom
    @test LK.isUCSAtom(LK.atomValue(atoms, wa))
    plain = LK.PL_new_atom(ld, collect(codeunits("abc")))
    @test !LK.isUCSAtom(LK.atomValue(atoms, LK._atom_word!(ld, plain)))
    # get_atom_text: a wide text, then an ISO Latin-1 one; the length is in characters
    tx = LK.get_atom_text(atoms, wa)
    @test tx !== nothing && tx.length == 2 && tx.encoding == LK.ENC_WCHAR
    tx = LK.get_atom_text(atoms, LK._atom_word!(ld, plain))
    @test tx !== nothing && tx.length == 3 && tx.encoding == LK.ENC_ISO_LATIN_1
    # compareUCSAtom: code points first, then the lengths in bytes
    @test LK.compareUCSAtom(atoms, wa, wa) == 0
    @test LK.compareUCSAtom(atoms, wa, wb) == -1                # 0x61 < 0x62
    @test LK.compareUCSAtom(atoms, wb, wa) == 1
    @test LK.compareUCSAtom(atoms, wc, wa) == -1                # a prefix is shorter
    @test LK.compareUCSAtom(atoms, wa, wc) == 1
    @test LK.compareUCSAtom(atoms, wc, wd) == 1                 # 0x20AC > 0x61, the length is not read
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# PIECE 2. Expected values written from pl-fli.c at the pin (swipl cannot be asked); NOT RUN when written (edit-only step).

@testset "PL_put_functor, _PL_put_atomic (pl-fli.c:3298, :4362)" begin
    _, ld = _f7_engine()
    fd(name::String, arity::Int) =
        LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f7a(name)), arity)
    # arity 0: setHandle(t, nameFunctor(f)): the atom itself
    t = _f7_int(ld, 9)
    @test LK.PL_put_functor(ld, t, fd("f7c", 0))
    @test lk_eq(LK.PL_get_atom(ld, t), _f7a("f7c"))
    # arity 2: a compound of the functor whose arguments are fresh, distinct variables
    t = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_put_functor(ld, t, fd("f7f", 2))
    na = LK.PL_get_name_arity(ld, t)
    @test na !== nothing && lk_name(na[1]) == :f7f && na[2] == 2
    @test LK._PL_get_arg(ld, 1, t, t + 1)
    @test LK._PL_get_arg(ld, 2, t, t + 2)
    @test LK.PL_is_variable(ld, t + 1) && LK.PL_is_variable(ld, t + 2)
    @test LK.PL_unify_integer(ld, t + 1, 7)
    @test LK.PL_is_variable(ld, t + 2)                           # the other argument stays a variable
    @test LK.PL_get_integer(ld, t + 1) == 7
    # arity 3: every argument is a variable; the compound is a compound
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_functor(ld, t, fd("f7g", 3))
    @test LK.PL_is_compound(ld, t)
    na = LK.PL_get_name_arity(ld, t)
    @test na !== nothing && lk_name(na[1]) == :f7g && na[2] == 3
    a = LK.PL_new_term_refs(ld, 1)
    for i in 1:3
        @test LK._PL_get_arg(ld, i, t, a)
        @test LK.PL_is_variable(ld, a)
    end
    # _PL_put_atomic: an atom is put as PL_put_atom does, another atomic term as a float is laid
    t = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_put_atomic(ld, t, _f7a("f7atom")) === nothing
    @test lk_eq(LK.PL_get_atom(ld, t), _f7a("f7atom"))
    @test LK._PL_put_atomic(ld, t, LK.mk_gnd(_F7, 2.5)) === nothing
    @test LK.PL_get_float(ld, t) == 2.5
    @test LK.PL_get_atom(ld, t) === nothing
end

@testset "PL_put_blob, PL_unify_blob, PL_get_blob, PL_blob_data (pl-fli.c:4375, :4389, :4403, :4430)" begin
    _, ld = _f7_engine()
    uty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "f7_unique")
    nty = LK.PL_blob_t(UInt32(0), "f7_plain")                    # neither PL_BLOB_UNIQUE nor PL_BLOB_TEXT
    # PL_put_blob: `new` is true where the atom is made, false where lookupBlob finds it (a PL_BLOB_UNIQUE type)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_blob(ld, t, UInt8[1, 2, 3], 3, uty)
    @test !LK.PL_put_blob(ld, t, UInt8[1, 2, 3], 3, uty)
    @test !LK.PL_put_blob(ld, t, UInt8[1, 2, 3, 9], 3, uty)      # only len bytes are the data
    @test LK.PL_put_blob(ld, t, UInt8[1, 2, 4], 3, uty)
    # a type that is not unique makes a new atom for every call
    @test LK.PL_put_blob(ld, t, UInt8[5, 6], 2, nty)
    @test LK.PL_put_blob(ld, t, UInt8[5, 6], 2, nty)
    # the term reference holds the blob: PL_get_blob reads its data, length and type back
    @test LK.PL_put_blob(ld, t, UInt8[7, 8, 9, 10], 4, uty)
    r = LK.PL_get_blob(ld, t)
    @test r !== nothing
    @test r[1][1:4] == UInt8[7, 8, 9, 10] && r[2] == 4
    @test r[3].name == "f7_unique" && r[3].flags == LK.PL_BLOB_UNIQUE
    # PL_blob_data: the same triple through the atom's word
    b = LK.PL_new_blob(ld, UInt8[7, 8, 9, 10], 4, uty)
    d = LK.PL_blob_data(ld.atoms, LK.blob_handle(b))
    @test d[1] !== nothing && d[1][1:4] == UInt8[7, 8, 9, 10]
    @test d[2] == 4
    @test d[3] !== nothing && d[3].name == "f7_unique"
    # PL_blob_data of a text atom: its bytes, its length, a PL_BLOB_TEXT type (the ATOM_TYPE_INVALID branch is
    # unreachable without a reserved atom record that has no type: left to the mutant list as equivalent)
    abc = LK._atom_word!(ld, _f7a("abc"))
    d = LK.PL_blob_data(ld.atoms, abc)
    @test d[1] !== nothing && d[1][1:3] == UInt8['a', 'b', 'c'] && d[2] == 3
    @test d[3] !== nothing && (d[3].flags & LK.PL_BLOB_TEXT) != 0
    # PL_get_blob: any atom, text included, and `[]`; an integer, a variable and a compound are no atom
    r = LK.PL_get_blob(ld, _f7_atom(ld, "xyz"))
    @test r !== nothing && r[1][1:3] == UInt8['x', 'y', 'z'] && r[2] == 3
    @test (r[3].flags & LK.PL_BLOB_TEXT) != 0
    nil = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, nil)
    r = LK.PL_get_blob(ld, nil)
    @test r !== nothing && (r[3].flags & LK.PL_BLOB_TEXT) == 0
    @test LK.PL_get_blob(ld, _f7_int(ld, 1)) === nothing
    @test LK.PL_get_blob(ld, _f7_var(ld)) === nothing
    c = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_functor(
        ld, c, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f7a("f7f")), 1)
    )
    @test LK.PL_get_blob(ld, c) === nothing
    # PL_unify_blob: an unbound variable gets the blob, the same data unify, other data and a non-atom do not
    v = _f7_var(ld)
    @test LK.PL_unify_blob(ld, v, UInt8[1, 2, 3], 3, uty)
    r = LK.PL_get_blob(ld, v)
    @test r !== nothing && r[1][1:3] == UInt8[1, 2, 3] && r[2] == 3
    @test LK.PL_unify_blob(ld, v, UInt8[1, 2, 3], 3, uty)
    @test !LK.PL_unify_blob(ld, v, UInt8[1, 2, 4], 3, uty)
    @test !LK.PL_unify_blob(ld, _f7_int(ld, 1), UInt8[1, 2, 3], 3, uty)
    # the text type text_atom is PL_new_atom_nchars's: the atom of the bytes
    v = _f7_var(ld)
    @test LK.PL_unify_blob(ld, v, collect(codeunits("abc")), 3, LK.text_atom)
    @test lk_eq(LK.PL_get_atom(ld, v), _f7a("abc"))
    # any other PL_BLOB_TEXT type: an atom of its own
    tty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_TEXT, "f7_text")
    @test LK.PL_put_blob(ld, t, UInt8[0x61], 1, tty)            # new
    @test LK.PL_unify_blob(ld, t, UInt8[0x61], 1, tty)          # the same atom
    @test !LK.PL_unify_atom(ld, t, _f7a("a"))
end

@testset "blob_write_usc_atom (pl-fli.c:810)" begin
    gd, ld = _f7_engine()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test s !== nothing
    opts = LK.write_options(gd, ld, s)
    # rc = writeUCSAtom(a, context): 1 where it wrote the text
    @test LK.blob_write_usc_atom("abc", opts) == 1
    LK.Sflush(s)
    @test sizep[] == 3 && String(bufp[][1:sizep[]]) == "abc"
    # quoted(true): the atom that needs quotes is written in them
    opts.flags |= LK.PL_WRT_QUOTED
    @test LK.blob_write_usc_atom("a b", opts) == 1
    LK.Sflush(s)
    @test String(bufp[][1:sizep[]]) == "abc'a b'"
    # (the -1 of a failed write needs a stream that refuses a write: no row makes one)
    LK.Sclose(s)
end

@testset "is_text_value (pl-fli.c:1721)" begin
    f0 = UInt32(0)
    # PL_STRING is text under any flags
    @test LK.is_text_value(LK.PL_STRING, f0)
    @test LK.is_text_value(LK.PL_STRING, LK.CVT_ATOM)
    # PL_ATOM: !!(flags&CVT_ATOM)
    @test LK.is_text_value(LK.PL_ATOM, LK.CVT_ATOM)
    @test LK.is_text_value(LK.PL_ATOM, LK.CVT_ATOM | LK.CVT_INTEGER)
    @test !LK.is_text_value(LK.PL_ATOM, f0)
    @test !LK.is_text_value(LK.PL_ATOM, LK.CVT_INTEGER | LK.CVT_FLOAT)
    # PL_INTEGER and PL_RATIONAL: !(flags&CVT_FLOAT)
    for ty in (LK.PL_INTEGER, LK.PL_RATIONAL)
        @test LK.is_text_value(ty, f0)
        @test LK.is_text_value(ty, LK.CVT_ATOM | LK.CVT_INTEGER)
        @test !LK.is_text_value(ty, LK.CVT_FLOAT)
        @test !LK.is_text_value(ty, LK.CVT_FLOAT | LK.CVT_ATOM)
    end
    # anything else (a float, a compound, a variable) is not text
    @test !LK.is_text_value(LK.PL_FLOAT, f0)
    @test !LK.is_text_value(LK.PL_FLOAT, LK.CVT_ATOM | LK.CVT_FLOAT)
    @test !LK.is_text_value(LK.PL_VARIABLE, LK.CVT_ATOM)
    @test !LK.is_text_value(LK.PL_TERM, LK.CVT_ATOM)
end

@testset "PL_version_info (pl-fli.c:6167)" begin
    @test LK.PL_version_info(LK.PL_VERSION_SYSTEM) == LK.PLVERSION
    @test LK.PL_version_info(LK.PL_VERSION_FLI) == 2
    @test LK.PL_version_info(LK.PL_VERSION_REC) == 3
    @test LK.PL_version_info(LK.PL_VERSION_QLF) == 72
    @test LK.PL_version_info(LK.PL_VERSION_QLF_LOAD) == 68
    # SWI-Prolog.h's selector numbers
    @test (
        LK.PL_VERSION_SYSTEM, LK.PL_VERSION_FLI, LK.PL_VERSION_REC, LK.PL_VERSION_QLF,
        LK.PL_VERSION_QLF_LOAD, LK.PL_VERSION_VM, LK.PL_VERSION_BUILT_IN
    ) == (1, 2, 3, 4, 5, 6, 7)
    # the VM and the built-in signatures (rebuilt from the tables in test_s13flirest_wb.jl)
    @test LK.PL_version_info(LK.PL_VERSION_VM) === LK.vm_signature()
    @test LK.PL_version_info(LK.PL_VERSION_BUILT_IN) === LK._foreign_signature()
    # default: 0
    @test LK.PL_version_info(0) == 0
    @test LK.PL_version_info(8) == 0
    @test LK.PL_version_info(-1) == 0
end

@testset "_PL_unregister_keys (pl-fli.c:4525)" begin
    _, ld = _f7_engine()
    keys = LK.word[
        LK._atom_word!(ld, _f7a("k1")), LK.consInt(3), LK._atom_word!(ld, _f7a("k2"))
    ]
    # an atom key, an integer key: only the atoms are looked at, each call drops one reference per atom key within `len`;
    # the references dropped here are taken first
    r1 = LK.fetchAtomArray(ld.atoms, LK.indexAtom(keys[1]))
    r2 = LK.fetchAtomArray(ld.atoms, LK.indexAtom(keys[3]))
    n1, n2 = (@atomic r1.references), (@atomic r2.references)
    LK.PL_register_atom(ld.atoms, keys[1])
    LK.PL_register_atom(ld.atoms, keys[1])
    LK.PL_register_atom(ld.atoms, keys[3])
    @test (@atomic r1.references) == n1 + 2 && (@atomic r2.references) == n2 + 1
    @test LK._PL_unregister_keys(ld, 3, keys) === nothing
    @test (@atomic r1.references) == n1 + 1 && (@atomic r2.references) == n2
    @test LK._PL_unregister_keys(ld, 0, keys) === nothing
    @test (@atomic r1.references) == n1 + 1 && (@atomic r2.references) == n2
    @test LK._PL_unregister_keys(ld, 2, keys) === nothing        # len smaller than the vector
    @test (@atomic r1.references) == n1 && (@atomic r2.references) == n2
    @test LK.PL_exception(ld, 0) == 0
    # the keys stay valid atoms
    @test lk_eq(LK.PL_get_atom(ld, _f7_atom(ld, "k1")), _f7a("k1"))
end

@testset "PL_unify_output (pl-fli.c:4601)" begin
    _, ld = _f7_engine()
    # an unbound t1 with an atom: the binding, no unification
    v = _f7_var(ld)
    @test LK.PL_unify_output(ld, v, _f7_atom(ld, "f7o"))
    @test lk_eq(LK.PL_get_atom(ld, v), _f7a("f7o"))
    # with a compound
    c = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_functor(
        ld, c, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f7a("f7p")), 2)
    )
    v = _f7_var(ld)
    @test LK.PL_unify_output(ld, v, c)
    na = LK.PL_get_name_arity(ld, v)
    @test na !== nothing && lk_name(na[1]) == :f7p && na[2] == 2
    # with an integer: PL_unify's route
    v = _f7_var(ld)
    @test LK.PL_unify_output(ld, v, _f7_int(ld, 5))
    @test LK.PL_get_integer(ld, v) == 5
    # a variable with a variable: unified, so a binding of one is seen in the other
    v1 = _f7_var(ld)
    v2 = _f7_var(ld)
    @test LK.PL_unify_output(ld, v1, v2)
    @test LK.PL_unify_integer(ld, v1, 11)
    @test LK.PL_get_integer(ld, v2) == 11
    # a bound t1: PL_unify's answer
    @test LK.PL_unify_output(ld, _f7_atom(ld, "f7o"), _f7_atom(ld, "f7o"))
    @test !LK.PL_unify_output(ld, _f7_atom(ld, "f7o"), _f7_atom(ld, "f7q"))
    @test !LK.PL_unify_output(ld, _f7_int(ld, 1), _f7_int(ld, 2))
    @test LK.PL_unify_output(ld, _f7_int(ld, 1), _f7_int(ld, 1))
    # a bound t1 with an unbound t2: t2 is bound (PL_unify, not the first-argument rule)
    w = _f7_var(ld)
    @test LK.PL_unify_output(ld, _f7_atom(ld, "f7r"), w)
    @test lk_eq(LK.PL_get_atom(ld, w), _f7a("f7r"))
    # (an attributed t1 takes the first branch of the C test: no attributed variable is built here)
end

@testset "bindExtensions, PL_predicate_info (pl-fli.c:5186, :4783)" begin
    gd, ld = _f7_engine()
    ext = (LK.PL_extension("f7_ext", 2, LK.pl_get_flag2_va, LK.PL_FA_VARARGS),)
    # module NULL: resolveModule gives user (no environment frame)
    @test LK.bindExtensions(gd, ld, nothing, ext, 100) === nothing
    user = LK.MODULE_user(gd)
    p = LK.isCurrentProcedure(LK.sym_key(_f7a("f7_ext")), 2, user)
    @test p !== nothing
    @test p.definition.impl_foreign_function == 101              # entry k at first + k
    @test (p.definition.flags & LK.P_FOREIGN) != 0
    @test (p.definition.flags & LK.P_VARARG) != 0
    @test LK.isCurrentProcedure(LK.sym_key(_f7a("f7_ext")), 3, user) === nothing
    # PL_predicate_info: the functor's name and arity, the module of the definition
    info = LK.PL_predicate_info(gd, p)
    @test lk_name(info[1]) == :f7_ext && info[2] == 2
    @test info[3].index == user.index
    # a table of two entries in a named module: indices first + 1, first + 2; the flags of each
    ext2 = (
        LK.PL_extension("f7_a", 1, LK.pl_get_flag2_va, LK.PL_FA_VARARGS),
        LK.PL_extension("f7_b", 0, LK.pl_get_flag2_va, LK.PL_FA_TRANSPARENT)
    )
    @test LK.bindExtensions(gd, ld, "f7_mod", ext2, 200) === nothing
    m = LK.resolveModule(gd, ld, "f7_mod")
    @test m.index != user.index
    pa = LK.isCurrentProcedure(LK.sym_key(_f7a("f7_a")), 1, m)
    pb = LK.isCurrentProcedure(LK.sym_key(_f7a("f7_b")), 0, m)
    @test pa !== nothing && pb !== nothing
    @test pa.definition.impl_foreign_function == 201
    @test pb.definition.impl_foreign_function == 202
    @test (pa.definition.flags & LK.P_VARARG) != 0 &&
        (pa.definition.flags & LK.P_TRANSPARENT) == 0
    @test (pb.definition.flags & LK.P_TRANSPARENT) != 0 &&
        (pb.definition.flags & LK.P_VARARG) == 0
    @test LK.isCurrentProcedure(LK.sym_key(_f7a("f7_a")), 1, user) === nothing
    ib = LK.PL_predicate_info(gd, pb)
    @test lk_name(ib[1]) == :f7_b && ib[2] == 0 && ib[3].index == m.index
    # an empty table binds nothing
    @test LK.bindExtensions(gd, ld, nothing, (), 300) === nothing
end

@testset "put_xpce_ref_arg (pl-fli.c:4278)" begin
    _, ld = _f7_engine()
    # an integer in the tagged range: consInt(i) where the term type holds the payload, else a value-table word
    w = LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, 5))
    @test w !== nothing
    if LK._holds_payload(_F7, Int64)
        @test w == LK.consInt(5)
    else
        @test w != LK.consInt(5) && w != 0
    end
    @test LK.PL_exception(ld, 0) == 0
    w0 = LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, 0))
    @test w0 !== nothing && w0 != w
    wm = LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, -3))
    @test wm !== nothing && wm != w
    # the same word as _PL_put_xpce_reference_i stores in @/1
    t = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_put_xpce_reference_i(ld, t, 5)
    @test LK._PL_get_xpce_reference(ld, t) == (LK.PL_INTEGER, 5)
    # an atom: its word
    @test LK.put_xpce_ref_arg(ld, (LK.PL_ATOM, _f7a("object"))) ==
        LK._atom_word!(ld, _f7a("object"))
    @test LK.PL_exception(ld, 0) == 0
    # an integer outside the tagged range: representation_error(pce_reference), no word
    @test LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, typemax(Int))) === nothing
    @test LK.PL_exception(ld, 0) != 0
end

# swipl 10.1.20 (the pin): on_signal('int\0\', O, O), on_signal('SIGint\0\xxxxx', O, O) and on_signal(X, O, O) with X the atom of the code
# points [0x6f69, 0x4e00] (the bytes `io` and two 0 bytes) answer default; on_signal('\0\int', O, O) is domain_error(signal, _);
# '$cmd_option_val'('compileout\0\zz', V) answers as compileout, 'xx\0\zz' is existence_error(cmd_option, _).
@testset "a caller that reads the text of PL_get_atom_chars as a C string: up to the first 0 byte (pl-setup.c, pl-prims.c)" begin
    gd, ld = _f7_engine()
    ld.GD = gd
    "A new term reference holding the atom of `bytes`, 0 bytes included."
    function text(bytes)
        t = _f7_var(ld)
        @test LK.PL_unify_atom_nchars(ld, t, length(bytes), Vector{UInt8}(bytes))
        return t
    end
    @test LK._atom_cstring(ld, text(b"int")) == "int"
    @test LK._atom_cstring(ld, text(b"int\0x")) == "int"
    @test LK._atom_cstring(ld, text(b"\0int")) == ""
    @test LK._atom_cstring(ld, text(UInt8[0x61, 0xE9])) == "aé"
    @test LK._atom_cstring(ld, _f7_int(ld, 1)) === nothing
    @test LK._atom_cstring(ld, _f7_var(ld)) === nothing
    @test LK._atom_cstring(ld, _f7_atom(ld, "\u6f69\u4e00")) == "io"

    ctx = LK.control_t{_F7}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    "`'\$on_signal'(S, name, user:default, user:default)`: the result, `S` and whether an error was raised (and cleared)."
    function signal(name)
        t = LK.PL_new_term_refs(ld, 4)
        LK.PL_put_variable(ld, t)
        LK.PL_put_term(ld, t + 1, name)
        colon = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f7a(":")), 2)
        for i in 2:3
            @test LK.PL_cons_functor(
                ld, t + i, colon, _f7_atom(ld, "user"), _f7_atom(ld, "default")
            )
        end
        rc = LK.pl_on_signal4_va(ld, t, 4, ctx)
        raised = LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
        return rc, LK.PL_get_integer(ld, t), raised
    end
    @test signal(text(b"int")) == (LK.FTRUE, 2, false)
    @test signal(text(b"int\0")) == (LK.FTRUE, 2, false)
    @test signal(text(b"SIGint\0xxxxx")) == (LK.FTRUE, 2, false)
    @test signal(_f7_atom(ld, "\u6f69\u4e00")) == (LK.FTRUE, 29, false)      # SIGIO
    @test signal(text(b"\0int")) == (LK.FFALSE, nothing, true)
    @test signal(_f7_int(ld, 1)) == (LK.FFALSE, nothing, true)

    "`'\$cmd_option_val'(key, V)`: the result, the name of `V` and whether an error was raised (and cleared)."
    function option(key)
        t = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_term(ld, t, key)
        LK.PL_put_variable(ld, t + 1)
        rc = LK.pl_cmd_option_val2_va(ld, t, 2, ctx)
        raised = LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
        a = LK.PL_get_atom(ld, t + 1)
        return rc, a === nothing ? nothing : lk_name(a), raised
    end
    gd.defaults_home = "s13home"
    @test option(text(b"home")) == (LK.FTRUE, :s13home, false)
    @test option(text(b"home\0zz")) == (LK.FTRUE, :s13home, false)
    @test option(text(b"xx\0zz")) == (LK.FFALSE, nothing, true)
end
