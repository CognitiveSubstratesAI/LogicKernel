# ORIGINAL: FLI-API group 1 (audit D-0777 (4)(a)) — the pl-fli.c API functions foreign code calls that the
# kernel did not carry: PL_put_bool, PL_put_pointer, PL_put_functor, PL_put_list, PL_get_uintptr,
# PL_get_pointer, PL_get_arg (pl-fli.c PL_get_arg_sz), PL_get_compound_name_arity (PL_get_compound_name_arity_sz),
# PL_unify_int64_ex, PL_unify_pointer (src/pl-fli.jl); group 2: PL_new_atom, PL_new_atom_mbchars, PL_new_functor_sz,
# PL_new_functor, PL_functor_name, PL_functor_arity, PL_atom_chars, PL_atom_nchars, PL_atom_wchars, PL_atom_mbchars,
# PL_get_atom_chars; group 3: PL_context, PL_new_module, PL_pred, PL_predicate, PL_predicate_info (`resolveModule` is defined in src/pl-fli.jl and has no row here).
# group E1: PL_put_atom_chars, PL_put_atom_nchars, PL_put_string_chars, PL_put_string_nchars, PL_put_chars,
# PL_put_list_ncodes, PL_put_list_codes, PL_put_list_nchars, PL_put_list_chars, PL_unify_atom_chars, PL_unify_atom_nchars,
# PL_unify_string_chars, PL_unify_string_nchars, PL_unify_list_ncodes, PL_unify_list_codes, PL_unify_list_nchars,
# PL_unify_list_chars (`PL_unify_chars` is defined in src/pl-fli.jl and has no row here); group E2: PL_cvt_i_schar,
# PL_cvt_i_uchar, _PL_cvt_i_short, PL_cvt_i_int64, PL_cvt_i_uint64, PL_get_list_nchars, PL_get_nchars, PL_get_chars,
# PL_cvt_encoding, PL_cvt_set_encoding, PL_cvt_o_address, uncachedCodeToAtom, cleanupCodeToAtom (PL_get_wchars, PL_unify_wchars,
# PL_unify_wchars_diff are defined in src/pl-fli.jl and have no row here); linkValG, bindConsVal, bArgVar, globalizeTermRef.
# group D: initUCSAtoms, isUCSAtom, get_atom_ptr_text, get_atom_text, get_string_text, compareUCSAtom,
# blob_write_usc_atom, is_text_value, get_value_text, PL_get_text_as_atom.
# group F: PL_get_module, _PL_get_atomic, _PL_put_atomic, put_xpce_ref_arg, PL_term_type, PL_unify_output, PL_unify_termv,
# PL_unify_term (their text tags call PL_unify_chars and PL_unify_wchars, defined in src/pl-fli.jl: the text-tag rows run when both are defined).
# group G: PL_unify_blob, PL_put_blob, PL_get_blob, PL_blob_data.
# group I: PL_throw, PL_rethrow, PL_warning, PL_fatal_error.
# group K: SP_set_state, SP_get_state, PL_action, PL_query, PL_version_info (and the constants PL_ACTION_*, PL_VERSION_*, PL_QUERY_*,
# PL_FLI_VERSION, PL_REC_VERSION, PL_QLF_VERSION, PL_QLF_LOADVERSION against the C text of SWI-Prolog.h, T2-generated).
# test/core_lang/test_fli_api1_cells.jl — on every term type.
# LK-ONLY rows: these are C-interface contracts no Prolog goal asks swipl directly (a foreign function calls them;
# the kernel's built-ins reach them only through the writers already compared in test_fli_unify_cells.jl), so each
# expected value is written from pl-fli.c at the pin (swipl-devel 18168e62), the line cited per row. The meter
# row: the readers and writers on terms on the stack make no cold import.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_fa_k(i) = _rg(Int64(i))

"An engine with the values of `vs` put into term references; `(ld, t)` — the value `vs[i]` in reference `t + i - 1`."
function _fa_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return ld, t
end
_fa_counts(ld) = ld.cold_imports

"The functor word of `name/arity` on `ld`."
_fa_functor(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rs(name)), arity)

# LK-ONLY (pl-fli.c:3053-3059): PL_put_bool puts the atom true for a non-zero value, false for zero.
@testset "LK-ONLY: PL_put_bool (pl-fli.c:3053)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2)])
    @test LK.PL_put_bool(ld, t, true)
    @test LK.PL_put_bool(ld, t + 1, false)
    @test lk_name(LK.PL_get_atom(ld, t)) === Symbol("true")
    @test lk_name(LK.PL_get_atom(ld, t + 1)) === Symbol("false")
    @test LK.PL_get_stdbool(ld, t) === true && LK.PL_get_stdbool(ld, t + 1) === false
end

# LK-ONLY (pl-fli.c:3275-3281, :2461-2475, :2376-2394, :3810-3815; pl-inline.h:843-860): a pointer is an integer;
# on a 64-bit platform pointerToInt and intToPointer are the identity, so a pointer's bits are an int64_t.
# PL_get_uintptr refuses a negative integer (:2386); PL_get_pointer does not (the bits of a high address).
@testset "LK-ONLY: the pointer API reads and writes an integer (pl-fli.c PL_put_pointer, PL_get_pointer, PL_unify_pointer)" begin
    hi = -1                                  # the int64_t -1: the bits of typemax(UInt) (fli7's pointer is an Int, as `(int64_t)pointerToInt(ptr)`)
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rs("a"), _fa_k(4096), _fa_k(-5)])
    @test LK.PL_put_pointer(ld, t, 4096)
    @test LK.PL_get_int64(ld, t) == 4096
    @test LK.PL_get_pointer(ld, t) === 4096
    @test LK.PL_put_pointer(ld, t + 1, hi)
    @test LK.PL_get_int64(ld, t + 1) == -1
    @test LK.PL_get_pointer(ld, t + 1) === hi
    @test LK.PL_get_pointer(ld, t + 3) === nothing           # an atom is no pointer
    @test LK.PL_get_pointer(ld, t + 2) === nothing           # nor a variable
    # PL_get_uintptr: a non-negative integer, as size_t
    @test LK.PL_get_uintptr(ld, t) === UInt(4096)
    @test LK.PL_get_uintptr(ld, t + 1) === nothing           # val < 0
    @test LK.PL_get_uintptr(ld, t + 5) === nothing
    @test LK.PL_get_uintptr(ld, t + 3) === nothing
    # PL_unify_pointer: a variable is bound to the pointer integer, a pointer integer must be equal, a plain integer never is
    @test LK.PL_unify_pointer(ld, t + 2, 4096)
    @test LK.PL_get_pointer(ld, t + 2) === 4096
    @test LK.PL_unify_pointer(ld, t + 2, 4096)
    @test !LK.PL_unify_pointer(ld, t + 2, 4097)
    @test !LK.PL_unify_pointer(ld, t + 4, 4096)
    @test !LK.PL_unify_pointer(ld, t + 3, 4096)        # an atom: no unification, no exception
    @test !LK.PL_unify_pointer(ld, t + 5, -5)
end

# LK-ONLY (pl-fli.c:3740-3744, unify_int64_ex at :3690-3735 with ex = true): a non-integer, bound, is a type error
# where PL_unify_int64 (ex = false) just fails; a variable and an equal integer succeed, an unequal one fails.
@testset "LK-ONLY: PL_unify_int64_ex (pl-fli.c:3740)" begin
    ld, t = _fa_engine(_R[_rv(1), _fa_k(7)])
    @test LK.PL_unify_int64_ex(ld, t, 12) && LK.PL_get_integer(ld, t) == 12
    @test LK.PL_unify_int64_ex(ld, t + 1, 7)
    @test !LK.PL_unify_int64_ex(ld, t + 1, 8)
    ld2, t2 = _fa_engine(_R[_rs("a")])
    @test !LK.PL_unify_int64(ld2, t2, 3)
    @test ld2.exception_term == 0                            # PL_unify_int64: no exception
    @test !LK.PL_unify_int64_ex(ld2, t2, 3)
    @test ld2.exception_term != 0                            # type_error(integer, a)
end

# LK-ONLY (pl-fli.c:3298-3319, :3322-3335): PL_put_functor puts a term of the functor with fresh variable
# arguments, or the atom for arity 0; PL_put_list puts a list cell with two fresh variables.
@testset "LK-ONLY: PL_put_functor and PL_put_list put terms of fresh variables (pl-fli.c:3298, :3322)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4)])
    @test LK.PL_put_functor(ld, t, _fa_functor(ld, "f", 3))
    @test LK.PL_is_functor(ld, t, _rs("f"), 3)
    a = LK.PL_new_term_ref(ld)
    for i in 1:3
        @test LK.PL_get_arg(ld, i, t, a) && LK.PL_is_variable(ld, a)
    end
    # the three arguments are three DISTINCT variables: binding the first leaves the others unbound
    b = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, t, a) && LK.PL_unify_atom(ld, a, _rs("x"))
    @test LK.PL_get_arg(ld, 2, t, b) && LK.PL_is_variable(ld, b)
    # arity 0: the atom the functor names (:3306)
    @test LK.PL_put_functor(ld, t + 1, _fa_functor(ld, "g", 0))
    @test LK.PL_is_atom(ld, t + 1) && lk_name(LK.PL_get_atom(ld, t + 1)) === :g
    # a list cell
    @test LK.PL_put_list(ld, t + 2)
    @test LK.PL_is_pair(ld, t + 2) && LK.PL_is_list(ld, t + 2)    # isList || isNil (pl-fli.c:2953): the tail is not read
    h, tl = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_get_list(ld, t + 2, h, tl)
    @test LK.PL_is_variable(ld, h) && LK.PL_is_variable(ld, tl)
    @test LK.PL_unify_nil(ld, tl) && LK.PL_is_list(ld, t + 2)
end

# LK-ONLY (pl-fli.c:2637-2656, :2521-2538): PL_get_arg is false for a term that is no compound, for index 0 and for
# an index past the arity; PL_get_compound_name_arity reads a compound only, where PL_get_name_arity also reads an atom.
@testset "LK-ONLY: PL_get_arg and PL_get_compound_name_arity (pl-fli.c:2637, :2521)" begin
    ld, t = _fa_engine(
        _R[
            _rf("f", _rs("a"), _fa_k(2), _rv(3)),
            _rs("atom"),
            _fa_k(9),
            _rv(4),
            _rlist(_fa_k(1)),
            _rnil()
        ]
    )
    a = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, t, a) && lk_name(LK.PL_get_atom(ld, a)) === :a
    @test LK.PL_get_arg(ld, 2, t, a) && LK.PL_get_integer(ld, a) == 2
    @test LK.PL_get_arg(ld, 3, t, a) && LK.PL_is_variable(ld, a)
    @test !LK.PL_get_arg(ld, 0, t, a)                        # index > 0
    @test !LK.PL_get_arg(ld, 4, t, a)                        # --index < arity
    @test !LK.PL_get_arg(ld, 1, t + 1, a)                    # an atom
    @test !LK.PL_get_arg(ld, 1, t + 2, a) && !LK.PL_get_arg(ld, 1, t + 3, a)
    @test LK.PL_get_arg(ld, 1, t + 4, a) && LK.PL_get_integer(ld, a) == 1    # a list cell: '[|]'(1, [])
    @test LK.PL_get_arg(ld, 2, t + 4, a) && LK.PL_get_nil(ld, a)
    @test !LK.PL_get_arg(ld, 1, t + 5, a)                    # [] is no compound
    n, ar = LK.PL_get_compound_name_arity(ld, t)
    @test lk_name(n) === :f && ar == 3
    @test LK.PL_get_compound_name_arity(ld, t + 1) === nothing       # an atom (PL_get_name_arity reads it)
    @test LK.PL_get_name_arity(ld, t + 1) !== nothing
    @test LK.PL_get_compound_name_arity(ld, t + 2) === nothing
    @test LK.PL_get_compound_name_arity(ld, t + 3) === nothing
    n, ar = LK.PL_get_compound_name_arity(ld, t + 4)
    @test lk_name(n) === Symbol("[|]") && ar == 2
    # (the last row on its engine: with no query open the halt hooks of the process end run in a query_loop that empties the stacks,
    # pl-pro.c resetProlog(LD->query == NULL), so the references are gone)
    @test fatal_text(() -> LK.PL_get_arg(ld, -1, t, a), ld) ==
        "PL_get_arg() negative index: -1"
    # a compound whose head is no symbol (the kernel's `$expr/n`): named $expr, all its children its arguments
    ld2, t2 = _fa_engine(_R[mk_expr(_R, _R[_rv(9), _rs("a")])])
    n, ar = LK.PL_get_compound_name_arity(ld2, t2)
    @test lk_name(n) === Symbol("\$expr") && ar == 2
    a2 = LK.PL_new_term_ref(ld2)
    @test LK.PL_get_arg(ld2, 2, t2, a2) && lk_name(LK.PL_get_atom(ld2, a2)) === :a
    @test !LK.PL_get_arg(ld2, 3, t2, a2)
end

# LK-ONLY (pl-fli.c:683-688): PL_new_atom is lookupAtom(s, strlen(s)) — the text up to the first 0, as ISO Latin-1 bytes;
# one text is one atom, so the atom of the byte 0xe9 is the atom of the character U+00E9 (a text atom of one byte).
@testset "LK-ONLY: PL_new_atom (pl-fli.c:683)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    a = LK.PL_new_atom(ld, Vector{UInt8}("hello"))
    @test lk_name(a) === :hello
    @test LK._atom_word!(ld, a) == LK._atom_word!(ld, _rs("hello"))
    @test lk_name(LK.PL_new_atom(ld, UInt8[0x61, 0x00, 0x62])) === :a           # strlen: cut at the first 0
    @test lk_name(LK.PL_new_atom(ld, UInt8[])) === Symbol("")
    e = LK.PL_new_atom(ld, UInt8[0xe9])
    @test lk_name(e) === Symbol("é")
    @test LK._atom_word!(ld, e) == LK._atom_word!(ld, _rs("é"))
    @test LK.PL_put_atom(ld, t, a) && lk_name(LK.PL_get_atom(ld, t)) === :hello
end

# f() with the C library's LC_CTYPE set to `loc`, restored after.
function _fa_with_ctype(f, loc::String)
    old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
    try
        LK.ansi_locale_init()                               # before the row's locale: the first use sets it from the environment
        LK._libc_setlocale(LK.LC_CTYPE, loc)
        f()
    finally
        old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
    end
end

# LK-ONLY (pl-fli.c:703-722): PL_new_atom_mbchars reads len bytes (len -1: strlen) as UTF-8 with REP_UTF8, else as ISO
# Latin-1 (:712-713); REP_MB is ENC_ANSI, the process locale's multibyte (an illegal sequence or a NUL: 0, no error). textToAtom canonicalises, so the UTF-8
# text of U+00E9 is the atom of the byte 0xe9, and a text with a code point past 0xff is a wide atom.
# A NUL in the text is the kernel's refusal (a symbol cannot hold it), raised before the atom is made.
@testset "LK-ONLY: PL_new_atom_mbchars (pl-fli.c:703)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    u8 = Int(LK.REP_UTF8)
    @test lk_name(LK.PL_new_atom_mbchars(ld, u8, 2, UInt8[0xc3, 0xa9])) === Symbol("é")
    @test LK._atom_word!(ld, LK.PL_new_atom_mbchars(ld, u8, 2, UInt8[0xc3, 0xa9])) ==
        LK._atom_word!(ld, LK.PL_new_atom(ld, UInt8[0xe9]))
    # no REP_UTF8: the same two bytes are two Latin-1 characters
    @test lk_name(LK.PL_new_atom_mbchars(ld, 0, 2, UInt8[0xc3, 0xa9])) === Symbol("Ã©")
    @test lk_name(LK.PL_new_atom_mbchars(ld, u8, 3, UInt8[0xe2, 0x82, 0xac])) ===
        Symbol("€")
    @test lk_name(LK.PL_new_atom_mbchars(ld, u8, 2, Vector{UInt8}("abc"))) === :ab        # len bytes
    @test lk_name(LK.PL_new_atom_mbchars(ld, u8, -1, UInt8[0x61, 0x62, 0x00, 0x63])) === :ab    # len == (size_t)-1: strlen
    @test lk_name(LK.PL_new_atom_mbchars(ld, 0, 0, UInt8[])) === Symbol("")
    @test sym_text(LK.PL_new_atom_mbchars(ld, u8, 3, UInt8[0x61, 0x00, 0x62])) == "a\0b"   # NUL-ATOM-1
    @test sym_text(LK.PL_new_atom_mbchars(ld, 0, 1, UInt8[0])) == "\0"
    _fa_with_ctype("C.utf8") do
        @test lk_name(LK.PL_new_atom_mbchars(ld, Int(LK.REP_MB), 2, UInt8[0xc3, 0xa9])) ===
            Symbol("é")
        @test LK.PL_new_atom_mbchars(ld, Int(LK.REP_MB), 1, UInt8[0xc3]) === nothing   # ends inside a sequence
        @test LK.PL_new_atom_mbchars(ld, Int(LK.REP_MB), 3, UInt8[0x61, 0x00, 0x62]) ===
            nothing
        a = LK.PL_chars_t(UInt8[0xc3, 0xa9], 2, LK.ENC_ANSI, false)          # é fits Latin-1: not a wide text
        @test LK.PL_canonicalise_text(a) == 1
        @test a.encoding === LK.ENC_ISO_LATIN_1 && a.text == UInt8[0xe9] && a.length == 1
        r = LK.PL_chars_t(UInt8[0xc3, 0xa9], 2, LK.ENC_ANSI, true)           # PL_text_recode of an ENC_ANSI source
        @test LK.PL_text_recode(ld, r, LK.ENC_UTF8)
        @test r.encoding === LK.ENC_UTF8 && r.text == UInt8[0xc3, 0xa9]
    end
    # REP_UTF8 wins where both are asked (:712)
    @test lk_name(LK.PL_new_atom_mbchars(ld, u8 | Int(LK.REP_MB), 2, UInt8[0xc3, 0xa9])) ===
        Symbol("é")
end

# LK-ONLY (pl-fli.c:747-788): PL_new_functor_sz and PL_new_functor are lookupFunctorDef (one functor per name and
# arity); PL_new_functor refuses an arity below 0 (:763, fatalError) — here an error, also past INT_MAX (VALID_INT_ARITY,
# :119); PL_functor_name and PL_functor_arity read the name and the arity back.
@testset "LK-ONLY: PL_new_functor_sz, PL_new_functor, PL_functor_name and PL_functor_arity (pl-fli.c:747-788)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    f3 = _fa_functor(ld, "f", 3)
    # PL_new_functor_sz and PL_new_functor answer the functor word, the one of the table
    nf = LK.PL_new_functor_sz(ld, _rs("f"), 3)
    @test nf == f3
    @test lk_name(LK.PL_functor_name(ld, nf)) === :f && LK.PL_functor_arity_sz(ld, nf) == 3
    @test LK.PL_new_functor(ld, _rs("f"), 3) == f3
    @test LK.PL_new_functor(ld, _rs("f"), 2) == _fa_functor(ld, "f", 2)
    @test LK.PL_new_functor(ld, _rs("g"), 3) == _fa_functor(ld, "g", 3)
    @test LK.PL_functor_arity(ld, f3) == 3
    f0 = LK.PL_new_functor(ld, _rs("k"), 0)
    @test lk_name(LK.PL_functor_name(ld, f0)) === :k && LK.PL_functor_arity_sz(ld, f0) == 0
    @test LK.PL_functor_arity(ld, _fa_functor(ld, "k", 0)) == 0
    @test LK.PL_functor_arity(ld, ld.functor_dot2) == 2
    # a functor from PL_new_functor builds the term PL_put_functor puts (the functor word of the same name and arity)
    LK.PL_new_functor(ld, _rs("h"), 2)
    @test LK.PL_put_functor(ld, t, _fa_functor(ld, "h", 2))
    @test LK.PL_is_functor(ld, t, _rs("h"), 2)
    # the last row: the process end empties the stacks
    @test fatal_text(() -> LK.PL_new_functor(ld, _rs("f"), -1), ld) ==
        "Arity out of range: -1"
end

# LK-ONLY (pl-fli.c:1033-1081, :2074-2102, :871-893): PL_atom_chars is the atom's name bytes (stringAtom), a wide atom's
# being 4 bytes a code point; PL_atom_nchars is NULL for a wide atom; PL_atom_wchars widens a narrow text atom with a
# terminating 0 and is NULL for a non-textual atom (the reserved `[]`).
@testset "LK-ONLY: PL_atom_chars, PL_atom_nchars and PL_atom_wchars (pl-fli.c:1033-1081)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    abc, e, euro, empty, nil = _rs("abc"), _rs("é"), _rs("€"), _rs(""), _rnil()
    # the vector is the record's `a->name`: the text and its NUL padding (lookupBlob, pl-atom.c:988-992; one byte for a
    # narrow text, sizeof(pl_wchar_t) for a wide one), which `len` does not count
    @test LK.PL_atom_chars(ld, abc) == UInt8[0x61, 0x62, 0x63, 0x00]
    @test LK.PL_atom_nchars(ld, abc) == (3, UInt8[0x61, 0x62, 0x63, 0x00])  # the kept bodies answer (length, bytes)
    @test LK.PL_atom_wchars(ld, abc) == (3, UInt32[0x61, 0x62, 0x63])        # (length, chars), no terminating 0
    @test LK.PL_atom_chars(ld, e) == UInt8[0xe9, 0x00]                      # ISO Latin-1, one byte
    @test LK.PL_atom_nchars(ld, e) == (1, UInt8[0xe9, 0x00])
    @test LK.PL_atom_wchars(ld, e) == (1, UInt32[(0xe9 % Cchar) % UInt32])   # a `char` converted to a wchar_t
    @test LK.PL_atom_chars(ld, euro) == collect(reinterpret(UInt8, UInt32[0x20ac, 0]))  # wide: the wchar_t bytes
    @test LK.PL_atom_nchars(ld, euro) === nothing                           # type == &ucs_atom
    @test LK.PL_atom_wchars(ld, euro) == (1, UInt32[0x20ac])                # length in wchars
    @test LK.PL_atom_chars(ld, empty) == UInt8[]
    @test LK.PL_atom_nchars(ld, empty) == (0, UInt8[])
    @test LK.PL_atom_wchars(ld, empty) == (0, UInt32[])
    @test LK.PL_atom_wchars(ld, nil) === nothing                            # not PL_BLOB_TEXT
    @test LK.PL_atom_nchars(ld, nil) == (2, Vector{UInt8}("[]"))                # NULL only for ucs_atom
end

# LK-ONLY (pl-fli.c:2035-2050): PL_get_atom_chars reads the name of an atom of a PL_BLOB_TEXT type — a wide atom too,
# as its wchar_t bytes — and refuses anything else: an integer, a variable, a compound, the reserved `[]`.
@testset "LK-ONLY: PL_get_atom_chars (pl-fli.c:2035)" begin
    ld, t = _fa_engine(
        _R[_rs("abc"), _fa_k(5), _rv(1), _rnil(), _rf("f", _rs("a")), _rs("€"), _rs("")]
    )
    @test LK.PL_get_atom_chars(ld, t) == UInt8[0x61, 0x62, 0x63, 0x00]     # `a->name`, NUL-padded (pl-atom.c:992)
    @test LK.PL_get_atom_chars(ld, t + 1) === nothing
    @test LK.PL_get_atom_chars(ld, t + 2) === nothing
    @test LK.PL_get_atom_chars(ld, t + 3) === nothing
    @test LK.PL_get_atom_chars(ld, t + 4) === nothing
    @test LK.PL_get_atom_chars(ld, t + 5) == collect(reinterpret(UInt8, UInt32[0x20ac, 0]))
    @test LK.PL_get_atom_chars(ld, t + 6) == UInt8[]
end

# LK-ONLY (pl-fli.c:2075-2102): PL_atom_mbchars recodes the atom's text (REP_UTF8) and answers the bytes and their count;
# for an atom that is no text it is false, with type_error(atom, A) raised where CVT_EXCEPTION is set (:2081-2086).
# A target without REP_UTF8 or REP_MB is ISO Latin-1 (PL_demote_text); REP_MB is the locale's multibyte; a character the
# target cannot hold is false, with representation_error(encoding) where CVT_EXCEPTION is set.
@testset "LK-ONLY: PL_atom_mbchars (pl-fli.c:2075)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    u8 = LK.REP_UTF8
    @test LK.PL_atom_mbchars(ld, _rs("abc"), u8) == (3, Vector{UInt8}("abc"))   # the kept body answers (length, bytes)
    @test LK.PL_atom_mbchars(ld, _rs("é"), u8) == (2, UInt8[0xc3, 0xa9])     # the length is in bytes
    @test LK.PL_atom_mbchars(ld, _rs("€"), u8) == (3, UInt8[0xe2, 0x82, 0xac])
    @test LK.PL_atom_mbchars(ld, _rs(""), u8) == (0, UInt8[])
    @test LK.PL_atom_mbchars(ld, _rnil(), u8) === nothing
    @test ld.exception_term == 0                                             # no CVT_EXCEPTION: no exception
    @test LK.PL_atom_mbchars(ld, _rs("abc"), UInt32(0)) == (3, Vector{UInt8}("abc"))
    @test LK.PL_atom_mbchars(ld, _rs("é"), UInt32(0)) == (1, UInt8[0xe9])    # the Latin-1 byte
    @test LK.PL_atom_mbchars(ld, _rs("€"), UInt32(0)) === nothing
    _fa_with_ctype("C.utf8") do
        @test LK.PL_atom_mbchars(ld, _rs("é"), LK.REP_MB) == (2, UInt8[0xc3, 0xa9])
    end
    _fa_with_ctype("C") do
        ld3, _ = _fa_engine(_R[_rv(1)])
        @test LK.PL_atom_mbchars(ld3, _rs("é"), LK.REP_MB) === nothing
        @test ld3.exception_term == 0                                        # no CVT_EXCEPTION: no exception
        @test LK.PL_atom_mbchars(ld3, _rs("é"), LK.REP_MB | LK.CVT_EXCEPTION) === nothing
        @test ld3.exception_term != 0                                        # representation_error(encoding)
    end
    ld2, _ = _fa_engine(_R[_rv(1)])
    @test LK.PL_atom_mbchars(ld2, _rnil(), u8 | LK.CVT_EXCEPTION) === nothing
    @test ld2.exception_term != 0                                            # type_error(atom, [])
    # the atom of PL_new_atom_mbchars reads back
    a = LK.PL_new_atom_mbchars(ld, Int(u8), 3, UInt8[0xe2, 0x82, 0xac])
    @test LK.PL_atom_mbchars(ld, a, u8) == (3, UInt8[0xe2, 0x82, 0xac])
end

"The UTF-8 bytes of `s`."
_fa_b(s::String) = Vector{UInt8}(s)
"The message of the error `f` raises, \"\" where it raises none."
_fa_msg(f) =
    try
        f()
        ""
    catch e
        e isa ErrorException ? e.msg : "not an ErrorException: $(typeof(e))"
    end
"A fresh database: `(gd, ld)`."
function _fa_db()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    return db.gd, db.ld
end

# The kept PL_context, PL_new_module, PL_pred, PL_predicate and PL_predicate_info (FLI10 bodies) take the local data only: the
# database is `_query_gd(ld)`'s; PL_pred takes the functor word, a module is the module
# table's record, PL_predicate's texts Julia strings, and PL_api_error's message carries the
# prefix below.
# LK-ONLY (pl-fli.c:4692-4709): PL_context is the context module — `user` outside a frame (:4696) — and PL_new_module is
# lookupModule: the module named, created if new, the one record for one name; the reserved `user` and `system` exist.
@testset "LK-ONLY: PL_context and PL_new_module (pl-fli.c:4692, :4704)" begin
    gd, ld = _fa_db()
    @test ld.environment_frame == 0
    @test LK.PL_context(ld) === LK.MODULE_user(gd)
    @test LK.PL_new_module(ld, _rs("user")) === LK.MODULE_user(gd)
    @test LK.PL_new_module(ld, _rs("system")) === LK.MODULE_system(gd)
    m1 = LK.PL_new_module(ld, _rs("m1"))
    @test m1.index != LK.MODULE_user(gd).index && m1.index != LK.MODULE_system(gd).index &&
        m1.index > 0
    @test LK.PL_new_module(ld, _rs("m1")) === m1                             # created once
    @test LK.PL_new_module(ld, _rs("m2")) !== m1
    @test lk_name(m1.atom) === :m1
end

# LK-ONLY (pl-fli.c:4733-4744): PL_pred is lookupProcedure of the functor in the module, the context module for NULL (`nothing`);
# one procedure for one name, arity and module; an arity above MAXARITY is an error (:4738-4739), MAXARITY itself is not.
@testset "LK-ONLY: PL_pred (pl-fli.c:4733)" begin
    gd, ld = _fa_db()
    um = LK.MODULE_user(gd)
    u = um.index
    m1 = LK.PL_new_module(ld, _rs("m1"))
    f = _fa_functor(ld, "p", 2)
    pr = LK.PL_pred(ld, f, nothing)                                          # NULL: PL_context()
    @test pr.definition.module_ == u && pr.definition.arity == 2 &&
        lk_name(pr.definition.name) === :p
    @test LK.PL_pred(ld, f, um) === pr && LK.PL_pred(ld, f, nothing) === pr  # one procedure per functor and module
    pm = LK.PL_pred(ld, f, m1)
    @test pm !== pr && pm.definition.module_ == m1.index && pm.definition.arity == 2
    @test LK.PL_pred(ld, _fa_functor(ld, "p", 3), m1) !== pm    # another arity
    @test LK.PL_pred(ld, _fa_functor(ld, "k", 0), nothing).definition.arity == 0
    pb = LK.PL_pred(ld, _fa_functor(ld, "b", LK.MAXARITY), nothing)
    @test pb.definition.arity == LK.MAXARITY
    fb = _fa_functor(ld, "b", LK.MAXARITY + 1)
    @test system_text(() -> LK.PL_pred(ld, fb, nothing), ld) ==
        "API error: invalid arity $(LK.MAXARITY + 1) (out of range)"
end

# LK-ONLY (pl-fli.c:4747-4776): PL_predicate takes a name and a module (NULL module: the context, :4773), an arity out of
# 0..MAXARITY is an error (:4751-4752). The kept body takes Julia strings (UTF-8; upstream's flag word ENC_UTF8 read as ISO
# Latin-1 by PL_new_atom_mbchars is the replaced replay's reading, FLI10's body does not have it) and finds the procedure
# PL_pred finds. A NUL in a name and the byte-string cases of the replay are not rows of the kept body.
@testset "LK-ONLY: PL_predicate (pl-fli.c:4747)" begin
    gd, ld = _fa_db()
    u = LK.MODULE_user(gd).index
    pr = LK.PL_predicate(ld, "p", 2, nothing)
    @test pr === LK.PL_pred(ld, _fa_functor(ld, "p", 2), nothing)
    @test pr.definition.module_ == u
    pm = LK.PL_predicate(ld, "p", 2, "m1")
    @test pm !== pr && lk_name(gd.modules[pm.definition.module_].atom) === :m1
    @test pm === LK.PL_pred(ld, _fa_functor(ld, "p", 2), LK.PL_new_module(ld, _rs("m1")))
    @test LK.PL_predicate(ld, "p", 2, "user") === pr
    pe = LK.PL_predicate(ld, "é€", 1, "ü")
    @test lk_name(pe.definition.name) === Symbol("é€")
    @test lk_name(gd.modules[pe.definition.module_].atom) === Symbol("ü")
    @test LK.PL_predicate(ld, "b", LK.MAXARITY, nothing).definition.arity == LK.MAXARITY
    api(args...) = system_text(() -> LK.PL_predicate(ld, args...), ld)
    @test api("p", -1, nothing) == "API error: invalid arity -1 (out of range)"
    @test api("p", LK.MAXARITY + 1, nothing) ==
        "API error: invalid arity $(LK.MAXARITY + 1) (out of range)"
    @test api(String(UInt8[0xff, 0xfe]), 1, nothing) ==
        "API error: invalid predicate name \u00ff\u00fe (invalid UTF-8)"
    @test api("p", 1, String(UInt8[0xff])) ==
        "API error: invalid module name \u00ff (invalid UTF-8)"
    @test ld.exception_term == 0
end

# LK-ONLY (pl-fli.c:4782-4794): PL_predicate_info answers the name, the arity and the module of the definition (the kept body
# answers the triple, upstream's `true` is not a value of it).
@testset "LK-ONLY: PL_predicate_info (pl-fli.c:4782)" begin
    gd, ld = _fa_db()
    m1 = LK.PL_new_module(ld, _rs("m1"))
    name, arity, m = LK.PL_predicate_info(gd, LK.PL_pred(ld, _fa_functor(ld, "p", 3), m1))
    @test lk_name(name) === :p && arity == 3 && m === m1
    name, arity, m = LK.PL_predicate_info(gd, LK.PL_predicate(ld, "q", 0, nothing))
    @test lk_name(name) === :q && arity == 0 && m === LK.MODULE_user(gd)
end


"The text the term reference `t` holds as an atom, a string or a code/character list, `nothing` for none."
function _fa_text(ld, t)
    x = LK.PL_get_text(ld, t, LK.CVT_ATOM | LK.CVT_STRING | LK.CVT_LIST)
    return x === nothing ? nothing : LK._text_string(x)
end
"The elements of the list term reference `t` holds, each read by `read1(ld, ref)`; `nothing` if it is no proper list."
function _fa_list(ld, t, read1)
    out = Any[]
    h = LK.PL_new_term_ref(ld)
    l = LK.PL_copy_term_ref(ld, t)
    while LK.PL_get_list(ld, l, h, l)
        push!(out, read1(ld, h))
    end
    return LK.PL_get_nil(ld, l) ? out : nothing
end
_fa_codes(ld, t) = _fa_list(ld, t, (ld, h) -> LK.PL_get_integer(ld, h))
_fa_chars(ld, t) = _fa_list(ld, t, (ld, h) -> lk_name(LK.PL_get_atom(ld, h)))
"The name of the atom term reference `t` holds."
_fa_atom(ld, t) = lk_name(LK.PL_get_atom(ld, t))

# LK-ONLY (pl-fli.c:3063-3088): PL_put_atom_chars puts the atom of the bytes before the first 0 (ISO Latin-1); PL_put_atom_nchars
# the atom of `len` bytes: -1 is strlen; a 0 byte inside `len` is a character of the atom.
@testset "LK-ONLY: PL_put_atom_chars and PL_put_atom_nchars (pl-fli.c:3063, :3076)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5)])
    @test LK.PL_put_atom_chars(ld, t, _fa_b("abc"))
    @test LK.PL_is_atom(ld, t) && _fa_atom(ld, t) === :abc
    @test LK.PL_put_atom_chars(ld, t + 1, UInt8[0x61, 0x62, 0x00, 0x63])          # strlen: cut at the first 0
    @test _fa_atom(ld, t + 1) === :ab
    @test LK.PL_put_atom_chars(ld, t + 2, UInt8[0xe9])                            # Latin-1, not UTF-8
    @test _fa_atom(ld, t + 2) === Symbol("é")
    @test LK.PL_put_atom_nchars(ld, t + 3, 2, _fa_b("abcd"))
    @test _fa_atom(ld, t + 3) === :ab
    @test LK.PL_put_atom_nchars(ld, t + 4, 0, _fa_b("abcd"))
    @test _fa_atom(ld, t + 4) === Symbol("")
    @test LK.PL_put_atom_nchars(ld, t, -1, UInt8[0x61, 0x62, 0x00, 0x63])         # -1: strlen
    @test _fa_atom(ld, t) === :ab
    @test LK.PL_put_atom_nchars(ld, t, 3, _fa_b("€")) &&
        _fa_atom(ld, t) === Symbol("â\u0082¬")
    @test LK.PL_put_atom_nchars(ld, t, 3, UInt8[0x61, 0x00, 0x63]) &&
        _fa_atom(ld, t) === LK._sym_of_text("a\0c")
end

# LK-ONLY (pl-fli.c:3092-3118): PL_put_string_chars puts the string of the bytes before the first 0, PL_put_string_nchars
# the string of `len` bytes (ISO Latin-1, globalString); a string is no atom.
@testset "LK-ONLY: PL_put_string_chars and PL_put_string_nchars (pl-fli.c:3092, :3106)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4)])
    @test LK.PL_put_string_chars(ld, t, _fa_b("abc"))
    @test LK.PL_is_string(ld, t) && !LK.PL_is_atom(ld, t) && _fa_text(ld, t) == "abc"
    @test LK.PL_put_string_chars(ld, t + 1, UInt8[0x61, 0x00, 0x62])
    @test _fa_text(ld, t + 1) == "a"
    @test LK.PL_put_string_chars(ld, t + 2, UInt8[0xe9])
    @test _fa_text(ld, t + 2) == "é"
    @test LK.PL_put_string_nchars(ld, t + 3, 2, _fa_b("abcd"))
    @test LK.PL_is_string(ld, t + 3) && _fa_text(ld, t + 3) == "ab"
    @test LK.PL_put_string_nchars(ld, t, 3, UInt8[0x61, 0x00, 0x62, 0x63])        # the 0 byte is a character
    @test _fa_text(ld, t) == "a\0b"
    @test LK.PL_put_string_nchars(ld, t, 0, _fa_b("abcd"))
    @test LK.PL_is_string(ld, t) && _fa_text(ld, t) == ""
    # (size_t)-1: upstream hands `len` to globalString (pl-fli.c:3110; pl-alloc.c:893), which takes no strlen; here the
    # whole vector (src/pl-fli.jl `_latin1_string`)
    @test LK.PL_put_string_nchars(ld, t, -1, UInt8[0x61, 0x00, 0x62])
    @test _fa_text(ld, t) == "a\0b"
end

# LK-ONLY (pl-fli.c:3122-3161): PL_put_chars puts the text as the type in the flags says (PL_ATOM, PL_STRING, PL_CODE_LIST,
# PL_CHAR_LIST) read in the representation they say (ISO Latin-1, REP_UTF8, REP_MB); -1 is strlen (:3129).
@testset "LK-ONLY: PL_put_chars (pl-fli.c:3122)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4)])
    euro = _fa_b("€")                                                             # e2 82 ac
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM, 3, _fa_b("abc"))
    @test LK.PL_is_atom(ld, t) && _fa_atom(ld, t) === :abc
    @test LK.PL_put_chars(ld, t + 1, Int(LK.PL_ATOM | LK.REP_UTF8), 3, euro)
    @test _fa_atom(ld, t + 1) === Symbol("€")
    @test LK.PL_put_chars(ld, t + 1, LK.PL_ATOM, 3, euro)                         # Latin-1: three characters
    @test _fa_atom(ld, t + 1) === Symbol("â\u0082¬")
    @test LK.PL_put_chars(ld, t + 2, LK.PL_STRING, 3, _fa_b("abc"))
    @test LK.PL_is_string(ld, t + 2) && !LK.PL_is_atom(ld, t + 2) &&
        _fa_text(ld, t + 2) == "abc"
    @test LK.PL_put_chars(ld, t + 2, Int(LK.PL_STRING | LK.REP_UTF8), 3, euro)
    @test LK.PL_is_string(ld, t + 2) && _fa_text(ld, t + 2) == "€"
    @test LK.PL_put_chars(ld, t + 3, LK.PL_CODE_LIST, 2, _fa_b("hi"))
    @test _fa_codes(ld, t + 3) == [104, 105]
    @test LK.PL_put_chars(ld, t + 3, LK.PL_CHAR_LIST, 2, _fa_b("hi"))
    @test _fa_chars(ld, t + 3) == [:h, :i]
    @test LK.PL_put_chars(ld, t + 3, Int(LK.PL_CODE_LIST | LK.REP_UTF8), 3, euro)
    @test _fa_codes(ld, t + 3) == [0x20ac]
    @test LK.PL_put_chars(ld, t + 3, LK.PL_CODE_LIST, 0, _fa_b("hi"))             # the empty text: []
    @test LK.PL_get_nil(ld, t + 3)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM, -1, UInt8[0x61, 0x62, 0x00, 0x63])   # -1: strlen
    @test _fa_atom(ld, t) === :ab
    @test LK.PL_put_chars(ld, t, LK.PL_STRING, -1, UInt8[0x61, 0x62, 0x00, 0x63])
    @test _fa_text(ld, t) == "ab"
    @test LK.PL_put_chars(ld, t, Int(LK.PL_ATOM | LK.REP_MB), 3, _fa_b("abc"))
    @test _fa_atom(ld, t) === :abc
    _fa_with_ctype("C.utf8") do
        @test LK.PL_put_chars(ld, t, Int(LK.PL_ATOM | LK.REP_MB), 2, UInt8[0xc3, 0xa9])
        @test _fa_atom(ld, t) === Symbol("é")
    end
    @test _fa_msg(() -> LK.PL_put_chars(ld, t, 0, 3, _fa_b("abc"))) ==
        "PL_put_chars: unknown type 0"
end

# LK-ONLY (pl-fli.c:3165-3189, :3193): PL_put_list_ncodes puts the list of the `len` bytes as integer codes, [] for 0; the
# bytes are read unsigned (`& 0xff`); PL_put_list_codes is strlen of it. The last tail is [] (a proper list).
@testset "LK-ONLY: PL_put_list_ncodes and PL_put_list_codes (pl-fli.c:3165, :3193)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4)])
    @test LK.PL_put_list_ncodes(ld, t, 2, _fa_b("hi"))
    @test LK.PL_is_pair(ld, t) && _fa_codes(ld, t) == [104, 105]
    @test LK.PL_put_list_ncodes(ld, t + 1, 3, _fa_b("hello"))
    @test _fa_codes(ld, t + 1) == [104, 101, 108] &&
        LK.PL_skip_list(ld, t + 1) == (LK.PL_LIST, 3)
    @test LK.PL_put_list_ncodes(ld, t + 2, 0, _fa_b("hello"))
    @test LK.PL_get_nil(ld, t + 2)
    @test LK.PL_put_list_ncodes(ld, t + 2, 3, UInt8[0x00, 0xe9, 0xff])            # unsigned bytes
    @test _fa_codes(ld, t + 2) == [0, 233, 255]
    @test LK.PL_put_list_codes(ld, t + 3, _fa_b("hello"))
    @test _fa_codes(ld, t + 3) == [104, 101, 108, 108, 111]
    @test LK.PL_put_list_codes(ld, t + 3, UInt8[0x61, 0x00, 0x62])                # strlen
    @test _fa_codes(ld, t + 3) == [97]
    @test LK.PL_put_list_codes(ld, t + 3, UInt8[])
    @test LK.PL_get_nil(ld, t + 3)
end

# LK-ONLY (pl-fli.c:3199-3226, :3231): PL_put_list_nchars puts the list of the bytes as one-character atoms; PL_put_list_chars
# is strlen of it.
@testset "LK-ONLY: PL_put_list_nchars and PL_put_list_chars (pl-fli.c:3199)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3)])
    @test LK.PL_put_list_nchars(ld, t, 2, _fa_b("hi"))
    @test LK.PL_is_pair(ld, t) && _fa_chars(ld, t) == [:h, :i]
    @test LK.PL_put_list_nchars(ld, t + 1, 3, _fa_b("hello"))
    @test _fa_chars(ld, t + 1) == [:h, :e, :l] &&
        LK.PL_skip_list(ld, t + 1) == (LK.PL_LIST, 3)
    @test LK.PL_put_list_nchars(ld, t + 2, 0, _fa_b("hello"))
    @test LK.PL_get_nil(ld, t + 2)
    @test LK.PL_put_list_nchars(ld, t + 2, 1, UInt8[0xe9])                        # Latin-1
    @test _fa_chars(ld, t + 2) == [Symbol("é")]
    @test LK.PL_put_list_chars(ld, t + 2, UInt8[0x61, 0x62, 0x00, 0x63])          # strlen
    @test _fa_chars(ld, t + 2) == [:a, :b]
end

# LK-ONLY (pl-fli.c:3506-3528): PL_unify_atom_chars and PL_unify_atom_nchars unify with the atom of the bytes: a variable
# is bound, an atom must be the same one, anything else fails.
@testset "LK-ONLY: PL_unify_atom_chars and PL_unify_atom_nchars (pl-fli.c:3506, :3519)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rs("abc"), _fa_k(5), _rg("abc")])
    @test LK.PL_unify_atom_chars(ld, t, _fa_b("abc")) && _fa_atom(ld, t) === :abc
    @test LK.PL_unify_atom_chars(ld, t + 3, _fa_b("abc"))
    @test !LK.PL_unify_atom_chars(ld, t + 3, _fa_b("abd"))
    @test !LK.PL_unify_atom_chars(ld, t + 4, _fa_b("abc"))                        # an integer
    @test !LK.PL_unify_atom_chars(ld, t + 5, _fa_b("abc"))                        # a string is no atom
    @test LK.PL_unify_atom_chars(ld, t + 1, UInt8[0x61, 0x00, 0x62]) &&
        _fa_atom(ld, t + 1) === :a   # strlen
    @test LK.PL_unify_atom_nchars(ld, t + 2, 2, _fa_b("abc")) && _fa_atom(ld, t + 2) === :ab
    @test LK.PL_unify_atom_nchars(ld, t + 3, 3, _fa_b("abcd"))
    @test !LK.PL_unify_atom_nchars(ld, t + 3, 2, _fa_b("abcd"))
    @test LK.PL_unify_atom_nchars(ld, t + 3, -1, _fa_b("abc"))                    # -1: strlen
end

# LK-ONLY (pl-fli.c:3003-3024): PL_unify_string_chars and PL_unify_string_nchars unify with the string of the bytes: a
# variable is bound, a string must be equal, an atom of the same text is no string.
@testset "LK-ONLY: PL_unify_string_chars and PL_unify_string_nchars (pl-fli.c:3003, :3015)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rg("abc"), _rs("abc")])
    @test LK.PL_unify_string_chars(ld, t, _fa_b("abc"))
    @test LK.PL_is_string(ld, t) && _fa_text(ld, t) == "abc"
    @test LK.PL_unify_string_chars(ld, t + 3, _fa_b("abc"))
    @test !LK.PL_unify_string_chars(ld, t + 3, _fa_b("abd"))
    @test !LK.PL_unify_string_chars(ld, t + 4, _fa_b("abc"))                      # an atom
    @test LK.PL_unify_string_chars(ld, t + 1, UInt8[0x61, 0x00, 0x62]) &&
        _fa_text(ld, t + 1) == "a"   # strlen
    @test LK.PL_unify_string_nchars(ld, t + 2, 2, _fa_b("abc"))
    @test LK.PL_is_string(ld, t + 2) && _fa_text(ld, t + 2) == "ab"
    @test LK.PL_unify_string_nchars(ld, t + 3, 3, _fa_b("abcd"))
    @test !LK.PL_unify_string_nchars(ld, t + 3, 2, _fa_b("abcd"))
end

# LK-ONLY (pl-fli.c:3599-3629): PL_unify_list_ncodes unifies with the list of the bytes as codes: a variable is bound to it
# (put + unify, :3602-3606), a partial or a proper list is unified cell by cell (:3608-3621); PL_unify_list_codes is strlen.
@testset "LK-ONLY: PL_unify_list_ncodes and PL_unify_list_codes (pl-fli.c:3599, :3627)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5)])
    @test LK.PL_unify_list_ncodes(ld, t, 2, _fa_b("hi"))                          # a variable
    @test _fa_codes(ld, t) == [104, 105]
    @test LK.PL_unify_list_ncodes(ld, t, 2, _fa_b("hi"))                          # the same list
    @test !LK.PL_unify_list_ncodes(ld, t, 2, _fa_b("ho"))                         # another element
    @test !LK.PL_unify_list_ncodes(ld, t, 1, _fa_b("hi"))                         # a shorter list
    @test !LK.PL_unify_list_ncodes(ld, t, 3, _fa_b("hij"))                        # a longer list
    h, tl = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_unify_list(ld, t + 1, h, tl)                                      # t+1 is now [A|B], A, B variables
    @test LK.PL_unify_list_ncodes(ld, t + 1, 2, _fa_b("hi"))                      # a partial list
    @test _fa_codes(ld, t + 1) == [104, 105]
    @test LK.PL_put_nil(ld, t + 4)
    @test LK.PL_unify_list_ncodes(ld, t + 4, 0, _fa_b("hi"))                      # [] with the empty text
    @test !LK.PL_unify_list_ncodes(ld, t + 4, 1, _fa_b("hi"))
    @test LK.PL_unify_list_ncodes(ld, t + 2, 0, _fa_b("hi")) && LK.PL_get_nil(ld, t + 2)   # a variable: []
    @test LK.PL_put_list_codes(ld, t + 3, _fa_b("ab"))
    @test LK.PL_unify_list_codes(ld, t + 3, _fa_b("ab")) &&
        !LK.PL_unify_list_codes(ld, t + 3, _fa_b("abc"))
    @test LK.PL_unify_list_codes(ld, t + 3, UInt8[0x61, 0x62, 0x00, 0x63])        # strlen
end

# LK-ONLY (pl-fli.c:3633-3663): PL_unify_list_nchars unifies with the list of the bytes as one-character atoms, as
# PL_unify_list_ncodes does with codes; PL_unify_list_chars is strlen.
@testset "LK-ONLY: PL_unify_list_nchars and PL_unify_list_chars (pl-fli.c:3633, :3661)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4)])
    @test LK.PL_unify_list_nchars(ld, t, 2, _fa_b("hi"))
    @test _fa_chars(ld, t) == [:h, :i]
    @test LK.PL_unify_list_nchars(ld, t, 2, _fa_b("hi"))
    @test !LK.PL_unify_list_nchars(ld, t, 2, _fa_b("ho"))
    @test !LK.PL_unify_list_nchars(ld, t, 1, _fa_b("hi"))
    @test !LK.PL_unify_list_nchars(ld, t, 3, _fa_b("hij"))
    h, tl = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_unify_list(ld, t + 1, h, tl)
    @test LK.PL_unify_list_nchars(ld, t + 1, 2, _fa_b("hi"))
    @test _fa_chars(ld, t + 1) == [:h, :i]
    @test LK.PL_unify_list_chars(ld, t + 2, _fa_b("ab"))
    @test _fa_chars(ld, t + 2) == [:a, :b]
    @test LK.PL_unify_list_chars(ld, t + 2, UInt8[0x61, 0x62, 0x00, 0x63])        # strlen
    @test !LK.PL_unify_list_chars(ld, t + 2, _fa_b("abc"))
end

"The error `f(ld, t)` raises on an engine holding `v` in `t`: `(result, nothing)` for none, else `(result, (formal name, atom of its first argument or nothing))`."
function _fa_err(v::_R, f)
    ld, t = _fa_engine(_R[v])
    r = f(ld, t)
    ex = ld.exception_term
    ex == 0 && return (r, nothing)
    fm, a = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, fm) || return (r, :malformed)          # error(Formal, Context)
    na = LK.PL_get_name_arity(ld, fm)
    na === nothing && return (r, :malformed)
    n, ar = na
    if ar >= 1 && LK.PL_get_arg(ld, 1, fm, a) && LK.PL_is_atom(ld, a)
        return (r, (lk_name(n), _fa_atom(ld, a)))
    end
    c = ar >= 1 ? lk_culprit_text(ld, a) : ""                       # int(I) of representation_error(int(I)), 10.1.21
    isempty(c) || return (r, (lk_name(n), Symbol(c)))
    return (r, (lk_name(n), nothing))
end

# LK-ONLY (pl-fli.c:1166-1205): _PL_cvt_i_char reads an integer in the range (:1172) or a one-character ISO Latin-1 text — an
# atom, a string, a code or a character list (:1178) — as the byte; PL_cvt_i_schar reads the byte signed, PL_cvt_i_uchar unsigned;
# an integer X out of range is representation_error(char(X)) / (uchar(X)), a negative one for uchar domain_error (10.1.21), anything else type_error(integer, X) (:1193).
@testset "LK-ONLY: PL_cvt_i_schar and PL_cvt_i_uchar (pl-fli.c:1166, :1198, :1203)" begin
    ld, t = _fa_engine(
        _R[_fa_k(-5), _fa_k(200), _fa_k(-128), _fa_k(127), _fa_k(255), _fa_k(0)]
    )
    @test LK.PL_cvt_i_schar(ld, t) === Int8(-5)
    @test LK.PL_cvt_i_schar(ld, t + 2) === Int8(-128) &&
        LK.PL_cvt_i_schar(ld, t + 3) === Int8(127)
    @test LK.PL_cvt_i_uchar(ld, t + 1) === 0xc8 && LK.PL_cvt_i_uchar(ld, t + 4) === 0xff
    @test LK.PL_cvt_i_uchar(ld, t + 5) === 0x00 && LK.PL_cvt_i_schar(ld, t + 5) === Int8(0)
    @test ld.exception_term == 0
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5)])
    @test LK.PL_put_atom_chars(ld, t, _fa_b("a")) && LK.PL_cvt_i_uchar(ld, t) === 0x61
    @test LK.PL_put_string_chars(ld, t + 1, _fa_b("b")) &&
        LK.PL_cvt_i_uchar(ld, t + 1) === 0x62
    @test LK.PL_put_list_codes(ld, t + 2, _fa_b("c")) &&
        LK.PL_cvt_i_uchar(ld, t + 2) === 0x63
    @test LK.PL_put_list_chars(ld, t + 3, _fa_b("d")) &&
        LK.PL_cvt_i_schar(ld, t + 3) === Int8(100)
    @test LK.PL_put_atom_chars(ld, t + 4, UInt8[0xe9])                            # Latin-1 byte 0xe9
    @test LK.PL_cvt_i_uchar(ld, t + 4) === 0xe9 &&
        LK.PL_cvt_i_schar(ld, t + 4) === Int8(-23)
    @test ld.exception_term == 0
    schar(ld, t) = LK.PL_cvt_i_schar(ld, t)
    uchar(ld, t) = LK.PL_cvt_i_uchar(ld, t)
    @test _fa_err(_fa_k(128), schar) ==
        (nothing, (:representation_error, Symbol("char(128)")))
    @test _fa_err(_fa_k(-129), schar) ==
        (nothing, (:representation_error, Symbol("char(-129)")))
    @test _fa_err(_fa_k(256), uchar) ==
        (nothing, (:representation_error, Symbol("uchar(256)")))
    @test _fa_err(_fa_k(-1), uchar) == (nothing, (:domain_error, :not_less_than_zero))
    @test _fa_err(_fa_k(1 << 40), schar) ==
        (nothing, (:representation_error, Symbol("char(1099511627776)")))   # not a C int: still an integer
    @test _fa_err(_rs("ab"), schar) == (nothing, (:type_error, :integer))                # two characters
    @test _fa_err(_rs("€"), uchar) == (nothing, (:type_error, :integer))                 # one character, not Latin-1
    @test _fa_err(_rg(1.5), uchar) == (nothing, (:type_error, :integer))
    @test _fa_err(_rv(1), uchar) == (nothing, (:instantiation_error, nothing))
end

# LK-ONLY (pl-fli.c:1215-1230): _PL_cvt_i_short reads an integer in mn..mx (the C int range first: :1220), an integer out of it is
# representation_error(short(X)) (mn < 0) or (ushort(X)), a negative one for ushort domain_error (10.1.21), anything else type_error(integer, X).
@testset "LK-ONLY: _PL_cvt_i_short (pl-fli.c:1215)" begin
    ld, t = _fa_engine(_R[_fa_k(7), _fa_k(-32768), _fa_k(32767), _fa_k(65535), _fa_k(0)])
    @test LK._PL_cvt_i_short(ld, t, -32768, 32767) === 7
    @test LK._PL_cvt_i_short(ld, t + 1, -32768, 32767) === -32768
    @test LK._PL_cvt_i_short(ld, t + 2, -32768, 32767) === 32767
    @test LK._PL_cvt_i_short(ld, t + 3, 0, 65535) === 65535
    @test LK._PL_cvt_i_short(ld, t + 4, 0, 65535) === 0
    @test ld.exception_term == 0
    short(ld, t) = LK._PL_cvt_i_short(ld, t, -32768, 32767)
    ushort(ld, t) = LK._PL_cvt_i_short(ld, t, 0, 65535)
    @test _fa_err(_fa_k(32768), short) ==
        (nothing, (:representation_error, Symbol("short(32768)")))
    @test _fa_err(_fa_k(-32769), short) ==
        (nothing, (:representation_error, Symbol("short(-32769)")))
    @test _fa_err(_fa_k(65536), ushort) ==
        (nothing, (:representation_error, Symbol("ushort(65536)")))
    @test _fa_err(_fa_k(-1), ushort) == (nothing, (:domain_error, :not_less_than_zero))
    @test _fa_err(_fa_k(1 << 40), short) ==
        (nothing, (:representation_error, Symbol("short(1099511627776)")))
    @test _fa_err(_rs("a"), short) == (nothing, (:type_error, :integer))               # no text conversion, unlike char
    @test _fa_err(_rg(2.0), ushort) == (nothing, (:type_error, :integer))
end

# LK-ONLY (pl-fli.c:1291-1299): PL_cvt_i_int64 is PL_get_int64_ex, PL_cvt_i_uint64 is PL_get_uint64_ex: the value in range,
# else an error. The pin's PL_get_uint64_ex (pl-error.c) is not in the kernel: the negative / too large / not an integer
# errors are written as PL_get_size_ex's with uint64_t's range.
@testset "LK-ONLY: PL_cvt_i_int64 and PL_cvt_i_uint64 (pl-fli.c:1291, :1296)" begin
    ld, t = _fa_engine(
        _R[_fa_k(7), _fa_k(-7), _fa_k(typemax(Int64)), _fa_k(typemin(Int64)), _fa_k(0)]
    )
    @test LK.PL_cvt_i_int64(ld, t) === 7 && LK.PL_cvt_i_int64(ld, t + 1) === -7
    @test LK.PL_cvt_i_int64(ld, t + 2) === typemax(Int64) &&
        LK.PL_cvt_i_int64(ld, t + 3) === typemin(Int64)
    @test LK.PL_cvt_i_uint64(ld, t) === UInt64(7) &&
        LK.PL_cvt_i_uint64(ld, t + 4) === UInt64(0)
    @test LK.PL_cvt_i_uint64(ld, t + 2) === UInt64(typemax(Int64))
    @test ld.exception_term == 0
    i64(ld, t) = LK.PL_cvt_i_int64(ld, t)
    u64(ld, t) = LK.PL_cvt_i_uint64(ld, t)
    @test _fa_err(_rs("a"), i64) == (nothing, (:type_error, :integer))
    @test _fa_err(_rg(big(2)^64), i64) ==
        (nothing, (:representation_error, Symbol("int64_t(18446744073709551616)")))
    @test _fa_err(_rs("a"), u64) == (nothing, (:type_error, :integer))
    @test _fa_err(_rg(1.5), u64) == (nothing, (:type_error, :integer))
    @test _fa_err(_rv(1), u64) == (nothing, (:instantiation_error, nothing))
    @test _fa_err(_fa_k(-1), u64) == (nothing, (:domain_error, :not_less_than_zero))
    @test _fa_err(_fa_k(typemin(Int64)), u64) ==
        (nothing, (:domain_error, :not_less_than_zero))
    @test _fa_err(_rg(-big(2)^70), u64) == (nothing, (:domain_error, :not_less_than_zero))
    @test _fa_err(_rg(big(2)^64), u64) ==
        (nothing, (:representation_error, Symbol("uint64_t(18446744073709551616)")))
    ld2, t2 = _fa_engine(_R[_rg(big(2)^64 - 1), _rg(big(2)^63)])
    @test LK.PL_cvt_i_uint64(ld2, t2) === typemax(UInt64)
    @test LK.PL_cvt_i_uint64(ld2, t2 + 1) === UInt64(2)^63
    @test ld2.exception_term == 0
end

# LK-ONLY (pl-fli.c:2126-2151): PL_get_list_nchars reads a code or character list of Latin-1 characters as its bytes (the kept body answers the bytes only: their
# count is their length), nothing for a partial list, a wide character, or no list.
@testset "LK-ONLY: PL_get_list_nchars (pl-fli.c:2126)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rv(7)])
    @test LK.PL_put_list_codes(ld, t, _fa_b("hi"))
    @test LK.PL_get_list_nchars(ld, t) == _fa_b("hi")
    @test LK.PL_put_list_chars(ld, t + 1, _fa_b("abc"))
    @test LK.PL_get_list_nchars(ld, t + 1) == _fa_b("abc")
    @test LK.PL_put_list_ncodes(ld, t + 2, 0, _fa_b("x"))                         # []
    @test LK.PL_get_list_nchars(ld, t + 2) == UInt8[]
    @test LK.PL_put_list_ncodes(ld, t + 3, 2, UInt8[0xe9, 0xff])                  # codes up to 255
    @test LK.PL_get_list_nchars(ld, t + 3) == UInt8[0xe9, 0xff]
    @test LK.PL_put_atom_chars(ld, t + 4, _fa_b("hi"))                            # an atom is no list
    @test LK.PL_get_list_nchars(ld, t + 4) === nothing
    @test LK.PL_put_list(ld, t + 5)                                               # [_|_]: partial
    @test LK.PL_get_list_nchars(ld, t + 5) === nothing
    h, tl = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)                        # the code list [0x20ac]
    @test LK.PL_unify_list(ld, t + 6, h, tl) && LK.PL_unify_integer(ld, h, 0x20ac % Int) &&
        LK.PL_unify_nil(ld, tl)
    @test LK.PL_get_list_nchars(ld, t + 6) === nothing                 # a code above 255: wide = false
end

# LK-ONLY (pl-fli.c:2184-2209): PL_get_nchars reads the text the CVT_* flags allow (PL_get_text), recoded as REP_UTF8 asks
# (PL_mb_text), as their count and bytes (the kept body answers (length, bytes)); PL_get_chars the bytes. A flag that does not allow the term's type gives
# nothing; CVT_EXCEPTION raises. No REP_UTF8 and no REP_MB is the ISO Latin-1 target.
@testset "LK-ONLY: PL_get_nchars and PL_get_chars (pl-fli.c:2184, :2207)" begin
    ld, t = _fa_engine(_R[_rv(1), _rs("€"), _rv(3), _rv(4), _rv(5), _fa_k(42)])
    u8 = LK.CVT_ATOM | LK.CVT_STRING | LK.CVT_LIST | LK.REP_UTF8
    @test LK.PL_put_atom_chars(ld, t, _fa_b("abc"))
    @test LK.PL_get_nchars(ld, t, u8) == (3, _fa_b("abc"))
    @test LK.PL_get_chars(ld, t, u8) == _fa_b("abc")
    @test LK.PL_get_nchars(ld, t + 1, u8) == (3, _fa_b("€"))                      # three bytes, one character
    @test LK.PL_put_atom_chars(ld, t + 2, UInt8[0xe9])
    @test LK.PL_get_nchars(ld, t + 2, u8) == (2, UInt8[0xc3, 0xa9])               # Latin-1 é recoded as UTF-8
    @test LK.PL_put_string_chars(ld, t + 3, _fa_b("hi"))
    @test LK.PL_get_nchars(ld, t + 3, LK.CVT_STRING | LK.REP_UTF8) == (2, _fa_b("hi"))
    @test LK.PL_get_nchars(ld, t + 3, LK.CVT_ATOM | LK.REP_UTF8) === nothing      # a string is no atom for the flags
    @test LK.PL_get_chars(ld, t + 3, LK.CVT_ATOM | LK.REP_UTF8) === nothing
    @test LK.PL_put_list_codes(ld, t + 4, _fa_b("ok"))
    @test LK.PL_get_nchars(ld, t + 4, u8) == (2, _fa_b("ok"))
    @test LK.PL_get_nchars(ld, t + 4, LK.CVT_ATOM | LK.REP_UTF8) === nothing
    @test LK.PL_get_nchars(ld, t + 5, LK.CVT_INTEGER | LK.REP_UTF8) == (2, _fa_b("42"))
    @test LK.PL_get_nchars(ld, t + 5, u8) === nothing
    @test ld.exception_term == 0
    @test LK.PL_get_nchars(ld, t, LK.CVT_ATOM) == (3, _fa_b("abc"))               # REP_ISO_LATIN_1
    @test LK.PL_get_nchars(ld, t + 2, LK.CVT_ATOM) == (1, UInt8[0xe9])
    @test LK.PL_get_chars(ld, t, LK.CVT_ATOM | LK.REP_MB) == _fa_b("abc")
    _fa_with_ctype("C.utf8") do
        @test LK.PL_get_chars(ld, t + 2, LK.CVT_ATOM | LK.REP_MB) == UInt8[0xc3, 0xa9]
    end
    r, e = _fa_err(
        _fa_k(7),
        (ld, t) -> LK.PL_get_nchars(ld, t, LK.CVT_ATOM | LK.CVT_EXCEPTION | LK.REP_UTF8)
    )
    @test r === nothing && e !== nothing
end

# LK-ONLY (pl-fli.c:1132-1134, :1113): PL_cvt_encoding is sp_encoding, REP_UTF8 until PL_cvt_set_encoding sets another.
@testset "LK-ONLY: PL_cvt_encoding (pl-fli.c:1132)" begin
    @test LK.PL_cvt_encoding() === LK.REP_UTF8
    @test LK.PL_cvt_encoding() != LK.REP_ISO_LATIN_1 && LK.PL_cvt_encoding() != LK.REP_MB
end

# LK-ONLY (pl-fli.c:1137-1148): PL_cvt_set_encoding stores REP_ISO_LATIN_1, REP_UTF8 or REP_MB in sp_encoding and answers true;
# any other value leaves it and answers false. PL_cvt_o_address (:1413-1417) is PL_unify_pointer(p, address). The encoding is
# restored to REP_UTF8 at the end: it is process state.
@testset "LK-ONLY: PL_cvt_set_encoding and PL_cvt_o_address (pl-fli.c:1137, :1413)" begin
    try
        @test LK.PL_cvt_set_encoding(LK.REP_ISO_LATIN_1)
        @test LK.PL_cvt_encoding() === LK.REP_ISO_LATIN_1
        @test LK.PL_cvt_set_encoding(LK.REP_MB)
        @test LK.PL_cvt_encoding() === LK.REP_MB
        @test !LK.PL_cvt_set_encoding(LK.REP_UTF8 | LK.REP_MB)  # no such encoding: refused, left as it was
        @test LK.PL_cvt_encoding() === LK.REP_MB
        @test !LK.PL_cvt_set_encoding(0x00000007)
        @test LK.PL_cvt_encoding() === LK.REP_MB
        @test LK.PL_cvt_set_encoding(LK.REP_UTF8)
        @test LK.PL_cvt_encoding() === LK.REP_UTF8
    finally
        LK.PL_cvt_set_encoding(LK.REP_UTF8)
    end
    ld, t = _fa_engine(_R[_rv(1), _rs("a"), _fa_k(4096)])
    @test LK.PL_cvt_o_address(ld, 4096, t)                 # a variable is bound to the integer
    @test LK.PL_get_pointer(ld, t) === 4096
    @test LK.PL_cvt_o_address(ld, 4096, t)                 # an equal pointer integer
    @test !LK.PL_cvt_o_address(ld, 4097, t)
    # a plain integer is another term than the pointer integer of the same value (consPtrInt has VARIANT_BIT); swipl 11.1.0: false
    @test !LK.PL_cvt_o_address(ld, 4096, t + 2)
    @test !LK.PL_cvt_o_address(ld, 4097, t + 2)            # an unequal one
    @test !LK.PL_cvt_o_address(ld, 4096, t + 1)            # an atom: no unification
end

# LK-ONLY (pl-fli.c:320-362, :367-385, :429-447, :579-596, :1457-1472): the link functions of the cells the API lays out.
# linkValG and linkValNoG store the word a dereferenced location holds (a variable: a reference to its cell);
# bindConsVal and bArgVar do it into a new compound's cell; globalizeTermRef has nothing to do, and answers true.
@testset "LK-ONLY: linkValG, bindConsVal, bArgVar and globalizeTermRef (pl-fli.c:320, :1457, :429, :579)" begin
    ld, t = _fa_engine(_R[_rs("a"), _rv(1), _rs("b"), _rv(2)])
    @test LK.globalizeTermRef(ld, t)
    @test LK.globalizeTermRef(ld, t + 1)
    LK.linkValG(ld, t + 3, LK._deref_loc(ld, -(t + 1)))       # term reference t + 2 now holds what t holds
    @test ld.slots[t + 3] == ld.slots[t + 1]
    @test lk_name(LK.PL_get_atom(ld, t + 2)) === Symbol("a")
    LK.linkValG(ld, t + 4, LK._deref_loc(ld, -(t + 2)))       # a variable: a reference to its cell
    @test LK.isRef(ld.slots[t + 4])
    a = LK._alloc_compound!(ld, ld.functor_dot2, 2)
    LK.bindConsVal(ld, a + 1, t + 1)                          # an atom: its word
    LK.bindConsVal(ld, a + 2, t + 2)                          # a variable: a reference to its cell
    @test ld.gstack[a + 1] == ld.slots[t + 1]
    @test LK.isRef(ld.gstack[a + 2])
    @test LK.isVar(ld.gstack[LK.unRef(ld.gstack[a + 2])])
    b = LK._alloc_compound!(ld, ld.functor_dot2, 2)
    LK.bArgVar(ld, b + 1, t + 3)                              # the other atom: its word
    LK.bArgVar(ld, b + 2, t + 4)                              # the other variable: a reference to its cell
    @test ld.gstack[b + 1] == ld.slots[t + 3]
    @test LK.isRef(ld.gstack[b + 2])
    @test LK.isVar(ld.gstack[LK.unRef(ld.gstack[b + 2])])
end

# LK-ONLY (pl-fli.c:3531-3595): uncachedCodeToAtom makes the one-character atom of a code (a byte below 256: Latin-1; above: the
# wide character); codeToAtom is end_of_file for EOF (:3555) and else that atom — the code cache (:3560-3577) is a named DIVERGES
# (Symbol atoms, see the PORT comment in src/pl-fli.jl) and cleanupCodeToAtom (:3584) has nothing to free.
@testset "LK-ONLY: uncachedCodeToAtom, codeToAtom and cleanupCodeToAtom (pl-fli.c:3532, :3552, :3584)" begin
    @test lk_name(LK.uncachedCodeToAtom(_R, 97)) === :a
    @test lk_name(LK.uncachedCodeToAtom(_R, 233)) === Symbol("é")
    @test lk_name(LK.uncachedCodeToAtom(_R, Int(0x20ac))) === Symbol("€")
    @test lk_name(LK.uncachedCodeToAtom(_R, Int(0x1f600))) === Symbol("😀")              # past the BMP
    @test lk_name(LK.codeToAtom(_R, 97)) === :a &&
        lk_name(LK.codeToAtom(_R, Int(0x20ac))) === Symbol("€")
    @test lk_name(LK.codeToAtom(_R, Int(0x1f600))) === Symbol("😀")
    @test lk_name(LK.codeToAtom(_R, -1)) === :end_of_file
    @test LK.cleanupCodeToAtom() === nothing
    @test lk_name(LK.codeToAtom(_R, 98)) === :b                                   # still the same atom after the cleanup
end

"The atom value (`atom`) of the symbol `s` on `ld`."
_fa_av(ld, s) = LK.atomValue(ld.atoms, LK._atom_word!(ld, _rs(s)))
"The atom word of the text `s` on `ld` (compareUCSAtom takes the table and two words)."
_fa_aw(ld, s) = LK._atom_word!(ld, _rs(s))

# LK-ONLY (pl-fli.c:832-840, :877-901): initUCSAtoms registers the blob type of wide text atoms (once, whatever the number of
# calls); isUCSAtom tells a wide atom from a narrow or a reserved one; get_atom_ptr_text and get_atom_text give the canonical text
# of a text atom — a wide one ENC_WCHAR with its length in code points, any other ISO Latin-1 — and nothing for a non-text atom.
@testset "LK-ONLY: initUCSAtoms, isUCSAtom, get_atom_ptr_text and get_atom_text (pl-fli.c:832, :838, :877, :897)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    @test LK.initUCSAtoms(ld.atoms) === nothing
    @test LK.initUCSAtoms(ld.atoms) === nothing                              # registering again adds nothing
    reg = LK._blob_registration(ld.atoms, LK.ucs_atom)
    @test reg !== nothing && reg.type === LK.ucs_atom && reg.padding == 4
    @test count(r -> r.type === LK.ucs_atom, ld.atoms.types) == 1
    wide, narrow, e = _fa_av(ld, "€"), _fa_av(ld, "abc"), _fa_av(ld, "é")
    nilw = LK._atom_word!(ld, _rnil())
    @test LK.isUCSAtom(wide) && !LK.isUCSAtom(narrow) && !LK.isUCSAtom(e)
    @test !LK.isUCSAtom(LK.atomValue(ld.atoms, nilw))                        # the reserved [] is no wide atom
    tx = LK.get_atom_ptr_text(wide)
    @test tx.encoding === LK.ENC_WCHAR && tx.length == 1 && tx.canonical &&
        collect(reinterpret(UInt32, tx.text)) == UInt32[0x20ac]
    tx = LK.get_atom_ptr_text(narrow)
    @test tx.encoding === LK.ENC_ISO_LATIN_1 && tx.length == 3 && tx.canonical &&
        tx.text == Vector{UInt8}("abc")
    tx = LK.get_atom_text(ld.atoms, LK._atom_word!(ld, _rs("é")))
    @test tx.encoding === LK.ENC_ISO_LATIN_1 && tx.length == 1 && tx.text == UInt8[0xe9]
    tx = LK.get_atom_text(ld.atoms, LK._atom_word!(ld, _rs("")))
    @test tx.encoding === LK.ENC_ISO_LATIN_1 && tx.length == 0
    @test LK.get_atom_ptr_text(LK.atomValue(ld.atoms, nilw)) === nothing     # not PL_BLOB_TEXT
    @test LK.get_atom_text(ld.atoms, nilw) === nothing
end

# LK-ONLY (pl-fli.c:905-917): get_string_text is the canonical text of a string: ISO Latin-1 where every character is below
# 0x100 (isBString), else ENC_WCHAR; the length is in characters (swipl: string_length("a€", 2)).
@testset "LK-ONLY: get_string_text (pl-fli.c:905)" begin
    tx = LK.get_string_text(_rg("abc"))
    @test tx.encoding === LK.ENC_ISO_LATIN_1 && tx.length == 3 && tx.canonical &&
        tx.text == Vector{UInt8}("abc")
    tx = LK.get_string_text(_rg("é"))
    @test tx.encoding === LK.ENC_ISO_LATIN_1 && tx.length == 1 && tx.text == UInt8[0xe9]
    tx = LK.get_string_text(_rg("a€"))
    @test tx.encoding === LK.ENC_WCHAR && tx.length == 2 && tx.canonical
    @test collect(reinterpret(UInt32, tx.text)) == UInt32[0x61, 0x20ac]
    tx = LK.get_string_text(_rg(""))
    @test tx.encoding === LK.ENC_ISO_LATIN_1 && tx.length == 0
    @test_throws ErrorException LK.get_string_text(_rs("abc"))               # no string: an error (DIVERGES, forced)
end

# LK-ONLY (pl-fli.c:921-947): compareUCSAtom orders two wide atoms by code point, then by length. Each expected sign is
# swipl's compare/3 (10.1.20) on the same atoms; the last row is decided by the first code point, not by the lengths.
@testset "LK-ONLY: compareUCSAtom (pl-fli.c:921)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "€a"), _fa_aw(ld, "€b")) == -1
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "€b"), _fa_aw(ld, "€a")) == 1
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "€a"), _fa_aw(ld, "€a")) == 0
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "€"), _fa_aw(ld, "€a")) == -1         # a prefix is the smaller
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "€a"), _fa_aw(ld, "€")) == 1
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "Ā"), _fa_aw(ld, "€")) == -1          # U+0100 < U+20AC
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "😀"), _fa_aw(ld, "€")) == 1          # U+1F600 > U+20AC
    @test LK.compareUCSAtom(ld.atoms, _fa_aw(ld, "€z"), _fa_aw(ld, "😀")) == -1        # the first code point, not the length
end

"`(rc, text)` of `blob_write_usc_atom(name, options)` with write `flags` on a memory stream (`rc`, the bytes written)."
function _fa_ucs_out(gd, ld, name::String, flags::Int)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    opts = LK.write_options(gd, ld, s)
    opts.flags = flags
    rc = LK.blob_write_usc_atom(name, opts)
    LK.Sclose(s)
    return rc, String(copy(buf[][1:sz[]]))
end

# LK-ONLY (pl-fli.c:809-814): blob_write_usc_atom is writeUCSAtom with 1 for success and -1 for failure. The texts are those of
# swipl 10.1.20: write/1 gives a€, writeq/1 gives 'a€', '€a' and 'ab c€'. A stream opened for input only is still written to
# (pl-stream.c:616-639: `S__flushbufc` allocates a write buffer), so it answers 1; the failure is a write the stream refuses
# (an unbuffered stream on /dev/full).
@testset "LK-ONLY: blob_write_usc_atom (pl-fli.c:809)" begin
    gd, ld = _fa_db()
    @test _fa_ucs_out(gd, ld, "a€", 0) == (1, "a€")
    @test _fa_ucs_out(gd, ld, "a€", LK.PL_WRT_QUOTED) == (1, "'a€'")
    @test _fa_ucs_out(gd, ld, "€a", LK.PL_WRT_QUOTED) == (1, "'€a'")
    @test _fa_ucs_out(gd, ld, "ab c€", LK.PL_WRT_QUOTED) == (1, "'ab c€'")
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(UInt8[0x61]), Ref(1), "r")     # an input stream
    s.encoding = LK.ENC_UTF8
    @test LK.blob_write_usc_atom("a€", LK.write_options(gd, ld, s)) == 1
    full, _ = LK.Sopen_file("/dev/full", "w")
    full.flags |= LK.SIO_NBUF                                            # unbuffered: the first byte is refused
    full.encoding = LK.ENC_UTF8
    @test LK.blob_write_usc_atom("a€", LK.write_options(gd, ld, full)) == -1
    LK.Sclose(full)
end

# LK-ONLY (pl-fli.c:1721-1733): is_text_value is true for a string, for an atom where CVT_ATOM is set, and for an integer or a
# rational where CVT_FLOAT is not set; false for any other type (a float is 5, a variable 1).
@testset "LK-ONLY: is_text_value (pl-fli.c:1721)" begin
    f0, fa, ff = UInt32(0), LK.CVT_ATOM, LK.CVT_FLOAT
    @test LK.is_text_value(LK.PL_STRING, f0) && LK.is_text_value(LK.PL_STRING, ff)
    @test !LK.is_text_value(LK.PL_ATOM, f0) && LK.is_text_value(LK.PL_ATOM, fa) &&
        !LK.is_text_value(LK.PL_ATOM, ff)
    @test LK.is_text_value(LK.PL_INTEGER, f0) && LK.is_text_value(LK.PL_INTEGER, fa) &&
        !LK.is_text_value(LK.PL_INTEGER, ff)
    @test LK.is_text_value(LK.PL_RATIONAL, f0) && !LK.is_text_value(LK.PL_RATIONAL, ff | fa)
    @test !LK.is_text_value(5, f0 | fa) && !LK.is_text_value(1, fa | LK.CVT_INTEGER)   # PL_FLOAT, PL_VARIABLE
    @test !LK.is_text_value(7, f0)                                           # PL_TERM
end

# LK-ONLY (pl-fli.c:1739-1753): get_value_text converts the term reference as the flags with the CVT bits REPLACED by `cvt` say
# (`(flags & ~CVT_MASK) | cvt`): the CVT bits the caller's flags carry are dropped, REP_UTF8 stays. The answer is the UTF-8 bytes
# and their count; nothing where the type is not among `cvt`.
@testset "LK-ONLY: get_value_text (pl-fli.c:1739)" begin
    ld, t = _fa_engine(
        _R[_rs("abc"), _rg("héllo"), _fa_k(42), _rf("f", _rs("a")), _rs("é")]
    )
    u8 = LK.REP_UTF8
    both = LK.CVT_ATOM | LK.CVT_STRING | u8
    @test LK.get_value_text(ld, t, LK.CVT_ATOM, u8) == (Vector{UInt8}("abc"), 3)
    @test LK.get_value_text(ld, t, LK.CVT_STRING, both) === nothing          # the caller's CVT_ATOM is dropped
    @test LK.get_value_text(ld, t + 1, LK.CVT_STRING, u8) == (Vector{UInt8}("héllo"), 6)   # the length is in bytes
    @test LK.get_value_text(ld, t + 1, LK.CVT_ATOM, both) === nothing        # a string is no atom
    @test LK.get_value_text(ld, t + 2, LK.CVT_INTEGER, u8) == (Vector{UInt8}("42"), 2)
    @test LK.get_value_text(ld, t + 2, LK.CVT_ATOM, both) === nothing
    @test LK.get_value_text(ld, t + 3, LK.CVT_ATOM | LK.CVT_STRING | LK.CVT_INTEGER, u8) ===
        nothing   # a compound
    @test LK.get_value_text(ld, t + 4, LK.CVT_ATOM, u8) == (UInt8[0xc3, 0xa9], 2)
    @test LK.get_value_text(ld, t + 4, LK.CVT_ATOM, UInt32(0)) == (UInt8[0xe9], 1)   # no REP_*: Latin-1
end

# LK-ONLY (pl-fli.c:2213-2236): PL_get_text_as_atom is the atom itself for an atom (whatever the flags), else the atom of the
# text the flags allow — one text, one atom, a wide one above 0xff — and nothing for a variable, a compound or a type the
# flags do not allow; a text with the character 0 is an atom like any other.
@testset "LK-ONLY: PL_get_text_as_atom (pl-fli.c:2213)" begin
    ld, t = _fa_engine(
        _R[
            _rs("abc"),
            _rg("xyz"),
            _fa_k(42),
            _rv(1),
            _rf("f", _rs("a")),
            _rg("a€"),
            _rnil(),
            _rv(2),
            _rv(3)
        ]
    )
    @test LK.PL_put_list_codes(ld, t + 7, _fa_b("hi"))
    @test LK.PL_put_string_nchars(ld, t + 8, 3, UInt8[0x61, 0x00, 0x62])
    f0 = UInt32(0)
    @test lk_name(LK.PL_get_text_as_atom(ld, t, f0)) === :abc                # an atom: itself, no flag needed
    nil = LK.PL_get_text_as_atom(ld, t + 6, f0)                              # [] too (`==` on terms throws on some types)
    @test LK.is_nil(nil) && LK.compareStandard(nil, LK.PL_get_atom(ld, t + 6), true) == 0
    @test lk_name(LK.PL_get_text_as_atom(ld, t + 1, LK.CVT_STRING)) === :xyz
    @test LK.PL_get_text_as_atom(ld, t + 1, LK.CVT_ATOM) === nothing         # a string, CVT_STRING not set
    @test lk_name(LK.PL_get_text_as_atom(ld, t + 1, LK.CVT_STRING)) ===
        lk_name(LK.PL_new_atom(ld, _fa_b("xyz")))   # one text, one atom
    @test lk_name(LK.PL_get_text_as_atom(ld, t + 2, LK.CVT_INTEGER)) === Symbol("42")
    @test LK.PL_get_text_as_atom(ld, t + 2, LK.CVT_ATOM | LK.CVT_STRING) === nothing
    @test LK.PL_get_text_as_atom(ld, t + 3, LK.CVT_ALL) === nothing          # a variable
    @test LK.PL_get_text_as_atom(ld, t + 4, LK.CVT_ALL) === nothing          # a compound
    w = LK.PL_get_text_as_atom(ld, t + 5, LK.CVT_STRING)
    @test lk_name(w) === Symbol("a€") &&
        LK.isUCSAtom(LK.atomValue(ld.atoms, LK._atom_word!(ld, w)))
    @test lk_name(LK.PL_get_text_as_atom(ld, t + 7, LK.CVT_LIST)) === :hi    # a code list
    @test LK.PL_get_text_as_atom(ld, t + 7, LK.CVT_STRING) === nothing
    @test sym_text(LK.PL_get_text_as_atom(ld, t + 8, LK.CVT_STRING)) == "a\0b"   # NUL-ATOM-1
end

# ── group F (pl-fli.c): PL_get_module, _PL_get_atomic, _PL_put_atomic, put_xpce_ref_arg, PL_term_type, PL_unify_output,
# PL_unify_termv, PL_unify_term ─────────────────────────────────────────────────────────────────────────────────

"An engine with a database: `(gd, ld, t)` — the value `vs[i]` in term reference `t + i - 1` (as `_fa_engine`)."
function _fa_gengine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db.gd, ld, t
end

"Whether `t` holds the text atom `name`."
_fa_is_atom(ld, t, name::Symbol) = LK.PL_is_atom(ld, t) && _fa_atom(ld, t) === name

# LK-ONLY (pl-fli.c:2588-2599): PL_get_module is lookupModule of the atom the term reference holds — the module the name gives
# (created if new, one index for one name) — and fails for anything but an atom.
@testset "LK-ONLY: PL_get_module (pl-fli.c:2588)" begin
    gd, ld, t = _fa_gengine(
        _R[_rs("m9"), _rs("user"), _fa_k(5), _rf("f", _rs("a")), _rv(1)]
    )
    m = LK.PL_get_module(ld, t)                                              # the kept body answers the module record
    @test m isa LK.module_t && m.index > 0 && m === LK.PL_new_module(ld, _rs("m9"))
    @test lk_name(gd.modules[m.index].atom) === :m9
    @test LK.PL_get_module(ld, t) === m                                      # the same module again
    @test LK.PL_get_module(ld, t + 1) === LK.MODULE_user(gd)
    @test LK.PL_get_module(ld, t + 2) === nothing                            # an integer
    @test LK.PL_get_module(ld, t + 3) === nothing                            # a compound
    @test LK.PL_get_module(ld, t + 4) === nothing                            # a variable
end

# LK-ONLY (pl-fli.c:4347-4366): _PL_get_atomic is the word the term reference holds (valHandle), _PL_put_atomic makes another
# reference hold that word: the atom or the integer comes back from the second reference.
@testset "LK-ONLY: _PL_get_atomic and _PL_put_atomic (pl-fli.c:4347, :4362)" begin
    ld, t = _fa_engine(_R[_rs("abc"), _fa_k(77), _rv(1), _rv(2)])
    w = LK._PL_get_atomic(ld, t)
    @test w == LK._atom_word!(ld, _rs("abc"))
    # the kept _PL_put_atomic takes the atomic TERM (upstream's atomic word is the replaced replay's reading)
    @test LK._PL_put_atomic(ld, t + 2, _rs("abc")) === nothing
    @test _fa_is_atom(ld, t + 2, :abc)
    @test LK._PL_put_atomic(ld, t + 3, _fa_k(77)) === nothing
    @test LK.PL_get_integer(ld, t + 3) == 77
    @test LK._PL_get_atomic(ld, t + 1) isa LK.word
end

# LK-ONLY (pl-fli.c:4278-4289): put_xpce_ref_arg is the tagged integer of an integer reference, the word of the atom of an
# atom reference; an integer the tag cannot hold raises representation_error(pce_reference) and gives `nothing` (the kept body; upstream the word 0).
@testset "LK-ONLY: put_xpce_ref_arg (pl-fli.c:4278)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    @test LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, 5)) == LK.consInt(Int64(5))
    @test LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, -3)) == LK.consInt(Int64(-3))
    @test LK.put_xpce_ref_arg(ld, (LK.PL_ATOM, _rs("obj"))) ==
        LK._atom_word!(ld, _rs("obj"))
    @test ld.exception_term == 0
    @test LK.put_xpce_ref_arg(ld, (LK.PL_INTEGER, typemax(Int64))) === nothing
    @test ld.exception_term != 0
    fm = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, ld.exception_term, fm)
    @test LK.PL_get_name_arity(ld, fm) !== nothing &&
        lk_name(LK.PL_get_name_arity(ld, fm)[1]) === :representation_error
end

# LK-ONLY (pl-fli.c:4539-4569): PL_term_type — a variable PL_VARIABLE, a text atom PL_ATOM, `[]` PL_NIL, an integer PL_INTEGER
# (a big one too), a float PL_FLOAT, a string PL_STRING, a compound PL_TERM, a list cell PL_LIST_PAIR, a `dict` compound PL_DICT.
@testset "LK-ONLY: PL_term_type (pl-fli.c:4539)" begin
    ld, t = _fa_engine(
        _R[_rv(1), _rs("abc"), _rnil(), _fa_k(5), _rg(2.5), _rg("s"), _rf("f", _rs("a")),
            _rlist(_fa_k(1)),
            mk_expr(_R, _R[LK.mk_reserved_symbol(_R, :dict), _rs("t"), _fa_k(1), _rs("k")]),   # C: fd->name == ATOM_dict (pl-fli.c:4562)
            _rg(big(2)^70)]
    )
    @test LK.PL_term_type(ld, t) == LK.PL_VARIABLE == 1
    @test LK.PL_term_type(ld, t + 1) == LK.PL_ATOM == 2
    @test LK.PL_term_type(ld, t + 2) == LK.PL_NIL == 8
    @test LK.PL_term_type(ld, t + 3) == LK.PL_INTEGER == 3
    @test LK.PL_term_type(ld, t + 4) == LK.PL_FLOAT == 5
    @test LK.PL_term_type(ld, t + 5) == LK.PL_STRING == 6
    @test LK.PL_term_type(ld, t + 6) == LK.PL_TERM == 7
    @test LK.PL_term_type(ld, t + 7) == LK.PL_LIST_PAIR == 10
    @test LK.PL_term_type(ld, t + 8) == LK.PL_DICT == 44
    @test LK.PL_term_type(ld, t + 9) == LK.PL_INTEGER
end

# LK-ONLY (pl-fli.c:4601-4614): PL_unify_output binds a variable to a bound value (an atom, a compound, an integer) and
# otherwise is PL_unify: equal values unify, different ones do not, two variables become one.
@testset "LK-ONLY: PL_unify_output (pl-fli.c:4601)" begin
    ld, t = _fa_engine(
        _R[
            _rv(1),
            _rs("a"),
            _rv(2),
            _rf("f", _rs("x")),
            _rv(3),
            _fa_k(42),
            _rs("b"),
            _rv(4),
            _rv(5)
        ]
    )
    @test LK.PL_unify_output(ld, t, t + 1) && _fa_atom(ld, t) === :a
    @test LK.PL_unify_output(ld, t + 2, t + 3)
    @test LK.PL_get_name_arity(ld, t + 2) !== nothing &&
        lk_name(LK.PL_get_name_arity(ld, t + 2)[1]) === :f
    @test LK.PL_unify_output(ld, t + 4, t + 5) && LK.PL_get_integer(ld, t + 4) == 42
    @test LK.PL_unify_output(ld, t, t + 1)                                   # bound to the same atom
    @test !LK.PL_unify_output(ld, t, t + 6)                                  # bound to another
    @test LK.PL_unify_output(ld, t + 7, t + 8) && LK.PL_unify_atom(ld, t + 8, _rs("z")) &&
        _fa_atom(ld, t + 7) === :z
end

"The elements of the integer list term reference `t` holds (`nothing` for no proper list)."
_fa_ints(ld, t) = _fa_codes(ld, t)

# LK-ONLY (pl-fli.c:4009-4070): PL_unify_termv reads each tag and its values in order: PL_VARIABLE leaves the term alone, PL_ATOM,
# PL_BOOL (any non-zero is true), the integer tags, PL_POINTER, PL_FLOAT/PL_DOUBLE, PL_STRING, PL_CHARS, PL_NCHARS, PL_TERM.
@testset "LK-ONLY: PL_unify_term, atomic tags (pl-fli.c:4009)" begin
    gd, ld, t = _fa_gengine(_R[_rv(i) for i in 1:14])
    U = LK.PL_unify_term
    @test U(gd, ld, t, LK.PL_VARIABLE) && LK.PL_is_variable(ld, t)
    @test U(gd, ld, t + 1, LK.PL_ATOM, _rs("a")) && _fa_atom(ld, t + 1) === :a
    @test U(gd, ld, t + 2, LK.PL_BOOL, 7) && _fa_atom(ld, t + 2) === Symbol("true")
    @test U(gd, ld, t + 3, LK.PL_BOOL, 0) && _fa_atom(ld, t + 3) === Symbol("false")
    @test U(gd, ld, t + 4, LK.PL_LIST, 7, LK.PL_SHORT, 1, LK.PL_INT, 2, LK.PL_LONG, 3,
        LK.PL_INTEGER, 4,
        LK.PL_INT64, 5, LK.PL_INTPTR, 6, LK.PL_SWORD, 7) && _fa_ints(ld, t + 4) == [1, 2, 3, 4, 5, 6, 7]
    @test U(gd, ld, t + 5, LK.PL_POINTER, 4096) && LK.PL_get_pointer(ld, t + 5) === 4096
    @test U(gd, ld, t + 6, LK.PL_FLOAT, 2.5) && LK.PL_get_float(ld, t + 6) == 2.5
    @test U(gd, ld, t + 7, LK.PL_DOUBLE, -0.5) && LK.PL_get_float(ld, t + 7) == -0.5
    @test U(gd, ld, t + 8, LK.PL_STRING, _fa_b("abc")) && LK.PL_is_string(ld, t + 8) &&
        _fa_text(ld, t + 8) == "abc"
    @test U(gd, ld, t + 9, LK.PL_CHARS, _fa_b("abc")) && _fa_atom(ld, t + 9) === :abc
    @test U(gd, ld, t + 10, LK.PL_NCHARS, 2, _fa_b("abc")) && _fa_atom(ld, t + 10) === :ab
    @test LK.PL_unify_atom(ld, t + 11, _rs("q"))
    @test U(gd, ld, t + 12, LK.PL_TERM, t + 11) && _fa_atom(ld, t + 12) === :q
    @test U(gd, ld, t + 13, LK.PL_INT64, typemax(Int64)) &&
        LK.PL_get_integer(ld, t + 13) === nothing
end

# LK-ONLY (pl-fli.c:4065-4140): the text tags — UTF-8 atom and string, UTF-8 with a length (atom, code list, string), wide
# characters with a length (atom, code list, string); the multibyte tags are PL_unify_chars with REP_MB.
@testset "LK-ONLY: PL_unify_term, text tags (pl-fli.c:4065)" begin
    if !(isdefined(LK, :PL_unify_chars) && isdefined(LK, :PL_unify_wchars))
        # the text tags call PL_unify_chars and PL_unify_wchars, which this branch SKIPS (wip/clib-uri, wip/clib1 define
        # them): the rows run once a clib branch is merged under this one; until then they are visibly Broken, not absent.
        @test_broken false
    else
        gd, ld, t = _fa_gengine(_R[_rv(i) for i in 1:11])
        U = LK.PL_unify_term
        e = Vector{UInt8}("é")
        @test U(gd, ld, t, LK.PL_UTF8_CHARS, e) && LK.PL_is_atom(ld, t) &&
            _fa_atom(ld, t) === Symbol("é")
        @test U(gd, ld, t + 1, LK.PL_UTF8_STRING, e) && LK.PL_is_string(ld, t + 1) &&
            _fa_text(ld, t + 1) == "é"
        @test U(gd, ld, t + 2, LK.PL_NUTF8_CHARS, 2, _fa_b("abc")) &&
            _fa_atom(ld, t + 2) === :ab
        @test U(gd, ld, t + 3, LK.PL_NUTF8_CODES, 3, _fa_b("abc")) &&
            _fa_codes(ld, t + 3) == [97, 98, 99]
        @test U(gd, ld, t + 4, LK.PL_NUTF8_STRING, 1, _fa_b("abc")) &&
            LK.PL_is_string(ld, t + 4) && _fa_text(ld, t + 4) == "a"
        w = UInt32[0x61, 0x20ac, 0x62]
        @test U(gd, ld, t + 5, LK.PL_NWCHARS, 2, w) && _fa_atom(ld, t + 5) === Symbol("a€")
        @test U(gd, ld, t + 6, LK.PL_NWCODES, 3, w) &&
            _fa_codes(ld, t + 6) == [0x61, 0x20ac, 0x62]
        @test U(gd, ld, t + 7, LK.PL_NWSTRING, -1, w) && LK.PL_is_string(ld, t + 7) &&
            _fa_text(ld, t + 7) == "a€b"
        @test U(gd, ld, t + 8, LK.PL_MBCHARS, _fa_b("abc")) &&
            _fa_atom(ld, t + 8) === :abc
        @test U(gd, ld, t + 9, LK.PL_MBCODES, _fa_b("abc")) &&
            _fa_codes(ld, t + 9) == [97, 98, 99]
        @test U(gd, ld, t + 10, LK.PL_MBSTRING, _fa_b("abc")) &&
            LK.PL_is_string(ld, t + 10) && _fa_text(ld, t + 10) == "abc"
        _fa_with_ctype("C") do                              # REP_MB: the bytes of é are no character of the C locale
            v = LK.PL_new_term_ref(ld)
            @test !U(gd, ld, v, LK.PL_MBCHARS, e) && LK.PL_is_variable(ld, v)
        end
    end
end

# LK-ONLY (pl-fli.c:4141-4233): PL_FUNCTOR_CHARS (name and arity) and PL_FUNCTOR (a functor word) unify the functor and the
# following tags fill its arguments left to right, a nested functor's arguments before the next argument of its parent;
# PL_LIST n takes n elements and ends in []; a term already bound is compared, not rebuilt.
@testset "LK-ONLY: PL_unify_term, functors and lists (pl-fli.c:4141)" begin
    gd, ld, t = _fa_gengine(_R[_rv(i) for i in 1:8])
    U = LK.PL_unify_term
    a1, a2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test U(
        gd, ld, t, LK.PL_FUNCTOR_CHARS, _fa_b("f"), 2, LK.PL_ATOM, _rs("a"), LK.PL_INT, 5
    )
    na = LK.PL_get_name_arity(ld, t)
    @test na !== nothing && lk_name(na[1]) === :f && na[2] == 2
    @test LK.PL_get_arg(ld, 1, t, a1) && _fa_atom(ld, a1) === :a
    @test LK.PL_get_arg(ld, 2, t, a2) && LK.PL_get_integer(ld, a2) == 5
    ft = _fa_functor(ld, "g", 2)
    @test U(gd, ld, t + 1, LK.PL_FUNCTOR, ft, LK.PL_VARIABLE, LK.PL_ATOM, _rs("x"))
    @test LK.PL_get_arg(ld, 1, t + 1, a1) && LK.PL_is_variable(ld, a1)
    @test LK.PL_get_arg(ld, 2, t + 1, a2) && _fa_atom(ld, a2) === :x
    @test U(
        gd,
        ld,
        t + 2,
        LK.PL_FUNCTOR_CHARS,
        _fa_b("f"),
        2,
        LK.PL_FUNCTOR_CHARS,
        _fa_b("g"),
        1,
        LK.PL_INT,
        1,
        LK.PL_INT,
        2
    )
    @test LK.PL_get_arg(ld, 1, t + 2, a1) && LK.PL_get_arg(ld, 1, a1, a2) &&
        LK.PL_get_integer(ld, a2) == 1
    @test LK.PL_get_arg(ld, 2, t + 2, a2) && LK.PL_get_integer(ld, a2) == 2
    @test U(gd, ld, t + 3, LK.PL_LIST, 3, LK.PL_INT, 1, LK.PL_INT, 2, LK.PL_INT, 3) &&
        _fa_ints(ld, t + 3) == [1, 2, 3]
    @test U(gd, ld, t + 4, LK.PL_LIST, 0) && LK.PL_get_nil(ld, t + 4)
    @test U(
        gd,
        ld,
        t + 5,
        LK.PL_FUNCTOR_CHARS,
        _fa_b("f"),
        2,
        LK.PL_LIST,
        2,
        LK.PL_INT,
        1,
        LK.PL_INT,
        2,
        LK.PL_ATOM,
        _rs("x")
    )
    @test LK.PL_get_arg(ld, 1, t + 5, a1) && _fa_ints(ld, a1) == [1, 2]
    @test LK.PL_get_arg(ld, 2, t + 5, a2) && _fa_atom(ld, a2) === :x
    @test U(gd, ld, t + 6, LK.PL_FUNCTOR_CHARS, _fa_b("c"), 0) && _fa_atom(ld, t + 6) === :c    # arity 0: the atom
    @test U(
        gd, ld, t, LK.PL_FUNCTOR_CHARS, _fa_b("f"), 2, LK.PL_ATOM, _rs("a"), LK.PL_INT, 5
    )   # compared, not rebuilt
    @test !U(
        gd, ld, t, LK.PL_FUNCTOR_CHARS, _fa_b("f"), 2, LK.PL_ATOM, _rs("a"), LK.PL_INT, 6
    )
    @test !U(
        gd, ld, t, LK.PL_FUNCTOR_CHARS, _fa_b("g"), 2, LK.PL_ATOM, _rs("a"), LK.PL_INT, 5
    )
end

# LK-ONLY (pl-fli.c:4189-4247): a _PL_PREDICATE_INDICATOR is Name/Arity of the predicate (qualified when its module is not user);
# a failure resets the term references made on the way (4231, 4237); an unknown tag fails (4196-4198); a list longer than the
# bound one fails. DIVERGES (forced): upstream's PL_LIST with a failing PL_unify_list repeats the call; here it fails.
@testset "LK-ONLY: PL_unify_term, predicates, failure (pl-fli.c:4189)" begin
    gd, ld, t = _fa_gengine(
        _R[_rv(1), _rv(2), _rs("a"), _rlist(_fa_k(1)), _rv(3), _rlist(_fa_k(1), _fa_k(2))]
    )
    U = LK.PL_unify_term
    a1, a2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    p = LK.PL_pred(ld, _fa_functor(ld, "p", 2), nothing)
    @test U(gd, ld, t, LK._PL_PREDICATE_INDICATOR, p)
    na = LK.PL_get_name_arity(ld, t)
    @test na !== nothing && lk_name(na[1]) === :/ && na[2] == 2
    @test LK.PL_get_arg(ld, 1, t, a1) && _fa_atom(ld, a1) === :p
    @test LK.PL_get_arg(ld, 2, t, a2) && LK.PL_get_integer(ld, a2) == 2
    m = LK.PL_new_module(ld, _rs("m1"))
    q = LK.PL_pred(ld, _fa_functor(ld, "p", 2), m)
    @test U(gd, ld, t + 1, LK._PL_PREDICATE_INDICATOR, q)
    na = LK.PL_get_name_arity(ld, t + 1)
    @test na !== nothing && lk_name(na[1]) === :(:) && na[2] == 2
    before = LK.PL_new_term_refs(ld, 0)
    @test !U(gd, ld, t + 2, LK.PL_ATOM, _rs("b"))
    @test !U(gd, ld, t + 2, LK.PL_FUNCTOR_CHARS, _fa_b("f"), 1, LK.PL_ATOM, _rs("a"))
    @test !U(gd, ld, t + 3, LK.PL_LIST, 2, LK.PL_INT, 1, LK.PL_INT, 2)
    @test !U(gd, ld, t + 5, LK.PL_LIST, 1, LK.PL_INT, 1)                     # the list is longer: the tail is not []
    @test !U(gd, ld, t + 4, 999)
    @test LK.PL_new_term_refs(ld, 0) == before
    @test LK.PL_is_variable(ld, t + 4)
end

# LK-ONLY: PL_unify_termv takes the vector the variadic call collects; PL_unify_term is its variadic form.
@testset "LK-ONLY: PL_unify_termv (pl-fli.c:3997)" begin
    gd, ld, t = _fa_gengine(_R[_rv(1), _rv(2), _rv(3)])
    @test LK.PL_unify_termv(gd, ld, t, Any[LK.PL_ATOM, _rs("v")]) && _fa_atom(ld, t) === :v
    @test LK.PL_unify_termv(gd, ld, t + 1, [LK.PL_INT, 9]) &&
        LK.PL_get_integer(ld, t + 1) == 9
    # a wide text may be a range of a longer one (sgml's local name after the colon)
    w = UInt32[0x78, 0x3a, 0x61, 0x20ac]
    @test LK.PL_unify_termv(gd, ld, t + 2, (LK.PL_NWCHARS, 2, view(w, 3:4))) &&
        _fa_atom(ld, t + 2) === Symbol("a€")
end

# PL_unify_blob, PL_put_blob, PL_get_blob, PL_blob_data (group G) ──────────────────────────────────────────────────

"A unique non-text blob type."
_fa_ut() = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "fa_blob")
"A non-unique non-text blob type."
_fa_pt() = LK.PL_blob_t(UInt32(0), "fa_plain")
"`(payload, length, type)` of the blob `t` holds (the payload cut to its length), `nothing` for a term that is no atom."
function _fa_blob(ld, t)
    r = LK.PL_get_blob(ld, t)
    r === nothing && return nothing
    return (r[1][1:r[2]], r[2], r[3])
end

# LK-ONLY (pl-fli.c:4389-4400, :4403-4420): PL_put_blob is lookupBlob and puts the atom, answering whether the blob was NEW;
# a unique type gives one atom to one payload and `len` bytes; PL_get_blob reads the payload, its length and its type back,
# the atom's own name vector (so two puts of one payload read one vector). The blob is an atom of its type's name.
@testset "LK-ONLY: PL_put_blob and PL_get_blob (pl-fli.c:4389, :4403)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4)])
    ty = _fa_ut()
    @test LK.PL_put_blob(ld, t, UInt8[1, 2, 3], 3, ty) === true
    @test _fa_blob(ld, t) == (UInt8[1, 2, 3], 3, ty)
    @test LK.PL_put_blob(ld, t + 1, UInt8[1, 2, 3], 3, ty) === false                 # the same atom: not new
    @test LK.PL_get_blob(ld, t + 1)[1] === LK.PL_get_blob(ld, t)[1]
    @test LK.PL_put_blob(ld, t + 2, UInt8[1, 2, 4], 3, ty) === true                  # another payload: another atom
    @test LK.PL_get_blob(ld, t + 2)[1] !== LK.PL_get_blob(ld, t)[1]
    @test LK.PL_put_blob(ld, t + 3, UInt8[1, 2, 3, 9], 3, ty) === false              # `len` cuts the payload
    a = LK.PL_get_atom(ld, t)
    @test LK.is_blob(a) && LK.blob_type(a) === :fa_blob
    @test LK.blob_handle(LK.PL_get_atom(ld, t + 1)) == LK.blob_handle(a)
    @test LK.blob_handle(LK.PL_get_atom(ld, t + 2)) != LK.blob_handle(a)
    @test LK.PL_is_blob(ld, t) == "fa_blob"
end

# LK-ONLY (pl-fli.c:4375-4386, lookupBlob without PL_BLOB_UNIQUE): a type without the unique flag gives a new atom for
# every put, even for one payload.
@testset "LK-ONLY: PL_put_blob, a non-unique type (pl-fli.c:4389)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2)])
    ty = _fa_pt()
    @test LK.PL_put_blob(ld, t, UInt8[7], 1, ty) === true
    @test LK.PL_put_blob(ld, t + 1, UInt8[7], 1, ty) === true
    @test LK.PL_get_blob(ld, t)[1] !== LK.PL_get_blob(ld, t + 1)[1]
    @test LK.blob_handle(LK.PL_get_atom(ld, t)) != LK.blob_handle(LK.PL_get_atom(ld, t + 1))
    @test _fa_blob(ld, t + 1) == (UInt8[7], 1, ty)
end

# LK-ONLY (pl-fli.c:4375-4386): PL_unify_blob unifies the term with the blob's atom (PL_unify_atom): a variable is bound, a
# bound equal blob succeeds, another payload, another type, an atom and an integer fail; the atom it made is the one a put finds.
@testset "LK-ONLY: PL_unify_blob (pl-fli.c:4375)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rs("abc"), _fa_k(5)])
    ty = _fa_ut()
    @test LK.PL_unify_blob(ld, t, UInt8[1, 2, 3], 3, ty)
    @test _fa_blob(ld, t) == (UInt8[1, 2, 3], 3, ty)
    @test LK.PL_unify_blob(ld, t, UInt8[1, 2, 3], 3, ty)                             # bound, the same blob
    @test !LK.PL_unify_blob(ld, t, UInt8[1, 2, 4], 3, ty)                            # another payload
    @test !LK.PL_unify_blob(
        ld, t, UInt8[1, 2, 3], 3, LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "fa_other")
    )  # another type
    @test LK.PL_put_blob(ld, t + 1, UInt8[1, 2, 3], 3, ty) === false                 # the atom unify made
    @test LK.PL_get_blob(ld, t + 1)[1] === LK.PL_get_blob(ld, t)[1]
    @test LK.PL_unify_atom(ld, t + 2, LK.PL_get_atom(ld, t))                         # a blob's symbol unifies as an atom
    @test LK.PL_get_blob(ld, t + 2)[1] === LK.PL_get_blob(ld, t)[1]
    @test !LK.PL_unify_blob(ld, t + 3, UInt8[1, 2, 3], 3, ty)                        # the text atom abc
    @test !LK.PL_unify_blob(ld, t + 4, UInt8[1, 2, 3], 3, ty)                        # the integer 5
end

# LK-ONLY (pl-fli.c:4403-4417): PL_get_blob is false for a term that is no atom — an integer, a variable, a compound, a
# string — and for a text atom answers its bytes, its length and the text blob type.
@testset "LK-ONLY: PL_get_blob of non-blobs and text atoms (pl-fli.c:4403)" begin
    ld, t = _fa_engine(_R[_fa_k(5), _rv(1), _rf("f", _rs("a")), _rg("abc"), _rs("abc")])
    @test LK.PL_get_blob(ld, t) === nothing
    @test LK.PL_get_blob(ld, t + 1) === nothing
    @test LK.PL_get_blob(ld, t + 2) === nothing
    @test LK.PL_get_blob(ld, t + 3) === nothing
    @test _fa_blob(ld, t + 4) == (UInt8[0x61, 0x62, 0x63], 3, LK.text_atom)
end

# LK-ONLY (pl-fli.c:4375-4400 with text_atom): a text atom is an atom of the text blob type, so a blob of that type is a plain
# text atom (ISO Latin-1 bytes, `len` of them); a payload with a 0 byte raises, as every text atom with the character 0 does.
@testset "LK-ONLY: PL_put_blob and PL_unify_blob of the text blob type (pl-fli.c:4375, :4389)" begin
    ld, t = _fa_engine(_R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5)])
    @test LK.PL_unify_blob(ld, t, _fa_b("abc"), 3, LK.text_atom) && _fa_atom(ld, t) === :abc
    LK.PL_new_atom(ld, _fa_b("xyz"))
    @test LK.PL_put_blob(ld, t + 1, _fa_b("xyz"), 3, LK.text_atom) === false         # the atom exists
    @test _fa_atom(ld, t + 1) === :xyz
    @test LK.PL_put_blob(ld, t + 2, _fa_b("abcd"), 3, LK.text_atom) === false        # `len`: abc again
    @test _fa_atom(ld, t + 2) === :abc
    LK.PL_put_blob(ld, t + 3, UInt8[0xe9], 1, LK.text_atom)
    @test _fa_atom(ld, t + 3) === Symbol("é")
    @test LK.PL_put_blob(ld, t + 4, UInt8[0x61, 0, 0x62], 3, LK.text_atom) === true   # a new atom
    @test _fa_atom(ld, t + 4) === LK._sym_of_text("a\0b")
    @test LK.PL_unify_blob(ld, t + 4, UInt8[0x61, 0, 0x62], 3, LK.text_atom)
    LK.PL_put_blob(ld, t + 4, UInt8[0x61, 0, 0x62], 1, LK.text_atom)                 # the 0 is past `len`
    @test _fa_atom(ld, t + 4) === :a
end

# LK-ONLY: a text type of its own, and a wide text atom of Latin-1 code points, make an atom distinct from the text's (pl-atom.c
# lookupBlob); more rows: test/foreign/test_s13fblob_swipl.jl.
@testset "LK-ONLY: PL_put_blob and PL_unify_blob of another text type (pl-fli.c:4375, :4389)" begin
    ld, t = _fa_engine(_R[_rv(1)])
    own = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_TEXT, "fa_text")
    @test LK.PL_put_blob(ld, t, UInt8[0x61], 1, own)            # new
    @test !LK.PL_put_blob(ld, t, UInt8[0x61], 1, own)           # found
    @test LK.PL_is_blob(ld, t) == "fa_text"
    @test !LK.PL_unify_blob(ld, t, UInt8[0x61, 0, 0, 0], 4, LK.ucs_atom)
end

# LK-ONLY (pl-fli.c:4430-4446): PL_blob_data of an atom answers the payload (the atom's own vector), its length and its type;
# a text atom is of the text blob type; a slot that holds no atom (ATOM_TYPE_INVALID, :4436) answers a NULL payload and
# type with the slot's length.
@testset "LK-ONLY: PL_blob_data (pl-fli.c:4430)" begin
    ld, t = _fa_engine(_R[_rv(1), _rs("abc")])
    ty = _fa_ut()
    @test LK.PL_put_blob(ld, t, UInt8[1, 2, 3], 3, ty) === true
    d, n, tp = LK.PL_blob_data(ld.atoms, LK._atom_word!(ld, LK.PL_get_atom(ld, t)))
    @test d[1:3] == UInt8[1, 2, 3] && n == 3 && tp === ty
    @test d === LK.PL_get_blob(ld, t)[1]
    d, n, tp = LK.PL_blob_data(ld.atoms, LK._atom_word!(ld, LK.PL_get_atom(ld, t + 1)))
    @test String(copy(d[1:n])) == "abc" && n == 3 && tp === LK.text_atom
    gd2, ld2 = _fa_db()                                                              # a throwaway engine: the symbol is recorded
    at = ld2.atoms
    LK.allocateAtomBlock(at, LK.MSB(@atomic at.highest))
    w = (UInt64(@atomic at.highest) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test LK.atomValue(at, w).type === LK.ATOM_TYPE_INVALID
    LK.atomValue(at, w).length = 5                                                   # the slot's own length
    @test LK.PL_blob_data(ld2.atoms, w) == (nothing, 5, nothing)
end

# PL_throw, PL_rethrow, PL_warning, PL_fatal_error (group I) ───────────────────────────────────────────────────────

"`(rc, text)` of `f()` with `user_error` and the process's `Serror` a memory stream: `rc`, and what was written to it."
function _fa_uerr(ld, f)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old, oldp = ld.IO_streams[LK.SNO_USER_ERROR + 1], ld.S__iob[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s                       # Sdprintf writes to Serror (S__iob), not to user_error
    rc = try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = oldp
    end
    LK.Sclose(s)
    return rc, buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
end

"`f()` with the local stack marked out of stack (the print_message/2 call of `vwarning` is skipped)."
function _fa_outofstack(ld, f)
    ld.outofstack = :local
    try
        return f()
    finally
        ld.outofstack = nothing
    end
end

# LK-ONLY (pl-fli.c:5023-5033, :5035-5041; decision 1 of docs/architecture.md): PL_throw is PL_raise_exception and false — the ball is
# pending afterwards, a compound kept whole — and a variable is refused as by PL_raise_exception (:4989); PL_rethrow is false and leaves
# the pending exception as it was (none stays none).
@testset "LK-ONLY: PL_throw and PL_rethrow (pl-fli.c:5023, :5035)" begin
    gd, ld, t = _fa_gengine(_R[_rf("err", _fa_k(7)), _rv(1)])
    @test LK.PL_rethrow(ld) === false
    @test ld.exception_term == 0
    @test LK.PL_throw(ld, t) === false
    ex = ld.exception_term
    @test ex != 0
    a = LK.PL_new_term_ref(ld)
    na = LK.PL_get_name_arity(ld, ex)
    @test na !== nothing && lk_name(na[1]) === :err && na[2] == 1
    @test LK.PL_get_arg(ld, 1, ex, a) && LK.PL_get_integer(ld, a) == 7
    @test LK.PL_rethrow(ld) === false
    @test ld.exception_term == ex
    # the last row: the process end empties the stacks
    @test fatal_text(() -> LK.PL_throw(ld, t + 1), ld) == "Cannot throw variable exception"     # pl-fli.c:4995
end

# LK-ONLY (pl-init.c:2348-2399, pl-fli.c:5886): PL_warning returns false whatever it prints. With the local stack out of stack, or a
# message that starts with a dollar sign, print_message/2 is not called and "ERROR: " and the message and a newline go to user_error
# (the newlines of the message kept); the flag report_error off prints nothing; a message through print_message/2 leaves the term
# references and the foreign frame as they were and no exception pending.
@testset "LK-ONLY: PL_warning (pl-fli.c:5886)" begin
    gd, ld, t = _fa_gengine(_R[_rv(1)])
    W = LK.PL_warning
    @test _fa_uerr(ld, () -> _fa_outofstack(ld, () -> W(gd, ld, "a b"))) ==
        (false, "ERROR: a b\n")
    @test _fa_uerr(ld, () -> _fa_outofstack(ld, () -> W(gd, ld, "x\ny"))) ==
        (false, "ERROR: x\ny\n")
    @test _fa_uerr(ld, () -> W(gd, ld, "\$raw")) == (false, "ERROR: \$raw\n")
    before = LK.PL_new_term_refs(ld, 0)
    @test W(gd, ld, "plain") === false
    @test LK.PL_new_term_refs(ld, 0) == before
    @test ld.exception_term == 0
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_REPORT_ERROR)
    @test _fa_uerr(ld, () -> W(gd, ld, "\$raw")) == (false, "")
end

# LK-ONLY (pl-fli.c:4197): an unknown tag of PL_unify_term is PL_warning("Format error in PL_unify_term()") and the call fails.
@testset "LK-ONLY: PL_unify_term unknown tag warns (pl-fli.c:4197)" begin
    gd, ld, t = _fa_gengine(_R[_rv(1)])
    rc, text = _fa_uerr(
        ld, () -> _fa_outofstack(ld, () -> LK.PL_unify_term(gd, ld, t, 999))
    )
    @test rc === false
    @test text == "ERROR: Format error in PL_unify_term()\n"
    @test LK.PL_is_variable(ld, t)
end

# LK-ONLY (pl-init.c:2305-2336, pl-fli.c:5908): PL_fatal_error writes "[FATAL ERROR: at <ctime>", a newline and a tab, the message and
# "]" and a newline to user_error, then ends the process (pl-init.c:2332, the seam: status 134); a second fatal error while one is
# being reported only ends the process (pl-init.c:2311).
@testset "LK-ONLY: PL_fatal_error (pl-fli.c:5908)" begin
    gd, ld = _fa_db()
    gd.halt_exit = false
    rc, text = _fa_uerr(ld, () -> LK.PL_fatal_error(gd, ld, "disk gone"))
    @test rc === nothing
    @test occursin(
        r"^\[FATAL ERROR: at \w{3} \w{3} [ \d]\d \d\d:\d\d:\d\d \d{4}\n\tdisk gone\]\n$",
        text
    )
    @test gd.halt_exited == [134]
    gd2, ld2 = _fa_db()
    gd2.halt_exit = false
    gd2.vfatalError_active = 1
    rc, text = _fa_uerr(ld2, () -> LK.PL_fatal_error(gd2, ld2, "again"))
    @test text == ""
    @test gd2.halt_exited == [134]
end

# group K (FLI-API16): SP_set_state, SP_get_state, PL_action, PL_query, PL_version_info (pl-fli.c) ──────────────────────────
# UNVERIFIED on the kernel: the gate decides. Expected values: from the C at 18168e62 (the line per row); where swipl itself answers
# (the version, the tagged-integer limits, the encoding: swipl 18168e62 `current_prolog_flag/2`, `--abi-version`) its answer is the value.

"`(rc, text)` of `f()` with `current_output` a memory stream (UTF-8): `rc`, and what was written to it."
function _fa_cout(ld, f)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1]
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = s
    rc = try
        f()
    finally
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = old
    end
    LK.Sclose(s)
    return rc, buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
end

"""
A database (with the clauses `rows`) with the seam off (`halt_exit` false) and the three standard streams in memory, so that a mutant
reaching `PL_halt` or `sysError` neither ends the test process nor a mutant reaching `pl_break` or PL_QUERY_GETC reads the real stdin.
"""
function _fa_hdb0(
    rows::Vector{Tuple{_R, Union{Nothing, _R}}}=Tuple{_R, Union{Nothing, _R}}[];
    booted::Bool=true
)
    db = booted ? _rdb(rows) : _rdb_unbooted(rows)
    db.gd.halt_exit = false
    LK.set_standard_stream!(db.ld, LK.SNO_USER_INPUT, IOBuffer())
    LK.set_standard_stream!(db.ld, LK.SNO_USER_OUTPUT, IOBuffer())
    LK.set_standard_stream!(db.ld, LK.SNO_USER_ERROR, IOBuffer())
    return db
end

"`(gd, ld)` of `_fa_hdb0()`."
function _fa_hdb()
    db = _fa_hdb0()
    return db.gd, db.ld
end

"`name :- body` (a fact for `body` nothing) in the module `system`, as `_tb_sys!` of test_top1b_swipl.jl."
function _fa_sys!(db, name::Symbol, body::Union{Nothing, _R}=nothing)
    head = _rs(name)
    sys = LK.MODULE_system(db.gd)
    pr = LK.lookupProcedure(head, 0, sys)
    cl = LK.compileClause(db.gd, db.ld, head, body, pr, sys)
    LK.assertDefinition!(db.gd, pr.definition, cl, LK.CL_END)
    return nothing
end

# LK-ONLY (pl-fli.c:1116-1128): SP_set_state stores LD->fli.SP_state, SP_get_state reads it: 0 on a fresh engine; one slot per engine.
@testset "LK-ONLY: SP_set_state and SP_get_state (pl-fli.c:1116, :1124)" begin
    gd, ld = _fa_db()
    gd2, ld2 = _fa_db()
    @test LK.SP_get_state(ld) === 0
    @test LK.SP_set_state(ld, 7) === nothing
    @test LK.SP_get_state(ld) === 7
    LK.SP_set_state(ld, -3)
    @test LK.SP_get_state(ld) === -3
    @test LK.SP_get_state(ld2) === 0
end

# LK-ONLY (pl-fli.c:6167-6178): PL_version_info answers the five numbers; the VM and built-in signatures are hashes of upstream's
# tables, here of the kernel's (other numbers); any other selector 0; C returns `unsigned int` (pl-fli.c:6166). swipl: flag version 100120, `--abi-version` swipl-abi-2-68-af434211-e5ee110c.
@testset "LK-ONLY: PL_version_info (pl-fli.c:6167)" begin
    V = LK.PL_version_info
    @test V(LK.PL_VERSION_SYSTEM) === UInt32(110100)
    @test V(LK.PL_VERSION_FLI) === UInt32(2)
    @test V(LK.PL_VERSION_REC) === UInt32(3)
    @test V(LK.PL_VERSION_QLF) === UInt32(73)
    @test V(LK.PL_VERSION_QLF_LOAD) === UInt32(68)
    @test V(LK.PL_VERSION_VM) === LK.vm_signature()                  # the kernel's own numbers
    @test V(LK.PL_VERSION_BUILT_IN) === LK._foreign_signature()
    for w in (0, 8, -1, 100)
        @test V(w) === UInt32(0)
    end
end

# LK-ONLY (pl-fli.c:6046-6098): PL_query, arm by arm. swipl: max_tagged_integer 72057594037927935, min_tagged_integer
# -72057594037927936 (10.1.20 has LMASK_BITS 7; the kernel has 8, swipl-devel bb4ccf71, src/pl-incl.jl), version 100120, encoding utf8. The USER_CPU row is a sandwich (the clock moves between two reads).
@testset "LK-ONLY: PL_query (pl-fli.c:6046)" begin
    gd, ld = _fa_hdb()
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = nothing                                   # no user_input and no Sinput unless a row sets one
    ld.S__iob[LK.SNO_USER_INPUT + 1] = nothing
    Q = (q) -> LK.PL_query(gd, ld, q)
    gd.cmdline.appl_argv = ["a", "b", "c"]
    @test Q(LK.PL_QUERY_ARGC) === 3
    @test Q(LK.PL_QUERY_ARGV) === gd.cmdline.appl_argv              # pl-fli.c:6050, the vector itself
    @test Q(LK.PL_QUERY_MAX_INTEGER) === 0
    @test Q(LK.PL_QUERY_MIN_INTEGER) === 0
    @test Q(LK.PL_QUERY_MAX_TAGGED_INT) === 36028797018963967
    @test Q(LK.PL_QUERY_MIN_TAGGED_INT) === -36028797018963968
    @test Q(LK.PL_QUERY_VERSION) === 110100
    @test Q(LK.PL_QUERY_ENCODING) === Int(LK.ENC_UTF8)
    ld.encoding = LK.ENC_ISO_LATIN_1                                # LD->encoding, what the flag `encoding` sets
    @test Q(LK.PL_QUERY_ENCODING) === Int(LK.ENC_ISO_LATIN_1)
    ld.encoding = LK.ENC_UTF8
    a = trunc(Int, LK.CpuTime(LK.CPU_USER) * 1000.0)
    v = Q(LK.PL_QUERY_USER_CPU)
    b = trunc(Int, LK.CpuTime(LK.CPU_USER) * 1000.0)
    @test a <= v <= b && v > 0
    @test Q(LK.PL_QUERY_HALTING) === 0
    gd.halt_cleaning = LK.CLN_ATEXIT
    @test Q(LK.PL_QUERY_HALTING) === 1
    gd.halt_cleaning = LK.CLN_NORMAL
    # PL_QUERY_MAX_THREADS: the O_PLMT arm of the pin: the message on user_error (Sdprintf), the answer 100000 (:6072-6075)
    @test _fa_uerr(ld, () -> Q(LK.PL_QUERY_MAX_THREADS)) ==
        (100000, "PL_query(PL_QUERY_MAX_THREADS) is no longer supported\n")
    # PL_QUERY_GETC: Sgetchar() on Sinput (S__iob): the bytes, then -1 at the end; no Sinput: -1 (DIVERGES (c))
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(UInt8[0x61, 0x62]), Ref(2), "r")
    ld.S__iob[LK.SNO_USER_INPUT + 1] = s
    LK.Sset_ttymode(s, LK.TTY_RAW)                                  # PopTty(Sinput, &ttytab, false): the recorded mode again
    gd.os_tty.tab.state = LK.Termios()                              # what is saved is kept (no terminal: nothing is restored)
    @test (Q(LK.PL_QUERY_GETC), Q(LK.PL_QUERY_GETC), Q(LK.PL_QUERY_GETC)) === (97, 98, -1)
    @test LK.Sttymode(s) == LK.TTY_COOKED && gd.os_tty.tab.state !== nothing
    gd.os_tty.tab.state = nothing
    ld.S__iob[LK.SNO_USER_INPUT + 1] = nothing
    @test Q(LK.PL_QUERY_GETC) === -1
    # no arm above is the default arm: no system error was reported, the seam recorded no exit
    @test isempty(gd.halt_exited)
    @test gd.vsysError_active == 0
end

# LK-ONLY (pl-fli.c:6093, pl-init.c:2241-2284): an unknown query is sysError("PL_query: Illegal query: %d"): "ERROR: system error: " and the
# message on user_error, then ends the process (the seam: status 134), answer 0 where the seam returns; a second system error while one is
# reported only ends the process (pl-init.c:2245).
@testset "LK-ONLY: PL_query, an illegal query is a system error (pl-fli.c:6093)" begin
    gd, ld = _fa_hdb()
    rc = Ref(-1)
    @test system_text(() -> (rc[] = LK.PL_query(gd, ld, 99)), ld) ==
        "system error: PL_query: Illegal query: 99"
    @test rc[] == 0 && gd.halt_exited == [134]
    gd2, ld2 = _fa_hdb()
    gd2.vsysError_active = 1
    @test _fa_uerr(ld2, () -> LK.PL_query(gd2, ld2, 99)) == (0, "")
    @test gd2.halt_exited == [134]
end

# LK-ONLY (pl-fli.c:5935-6039, PL_ACTION_TRACE/DEBUG :5942-5947): TRACE is pl_trace(): trace and debug mode on; DEBUG is debug mode only.
@testset "LK-ONLY: PL_action TRACE and DEBUG (pl-fli.c:5942)" begin
    gd, ld = _fa_hdb()
    @test LK.PL_action(gd, ld, LK.PL_ACTION_DEBUG) === true
    @test ld.debugstatus_debugging && !ld.debugstatus_tracing
    gd2, ld2 = _fa_hdb()
    @test LK.PL_action(gd2, ld2, LK.PL_ACTION_TRACE) === true
    @test ld2.debugstatus_debugging && ld2.debugstatus_tracing
end

# LK-ONLY (pl-fli.c:5948-5972): BACKTRACE while booting prints "\n[Cannot print stack while initialising]\n" to user_error and is false;
# likewise before initialisation and during a collection; otherwise it is PL_backtrace(depth, 0).
@testset "LK-ONLY: PL_action BACKTRACE (pl-fli.c:5948)" begin
    gd, ld = _fa_hdb()
    gd.initialised = true
    bt() = LK.PL_action(gd, ld, LK.PL_ACTION_BACKTRACE, 5)
    initialising = (false, "\n[Cannot print stack while initialising]\n")
    gd.bootsession = true
    @test _fa_uerr(ld, bt) == initialising
    gd.bootsession = false
    gd.initialised = false
    @test _fa_uerr(ld, bt) == initialising
    gd.initialised = true
    ld.gc.status.active = true
    ld.gc.stats.totals.collections = 3
    @test _fa_uerr(ld, bt) ==
        (false, "\n[Cannot print stack while in 3-th garbage collection]\n")
    ld.gc.status.active = false
    # outside those, PL_backtrace(a, 0); PL_get_context answers true with no Prolog frame (pl-trace.c:1671-1689), so
    # `_PL_backtrace` walks no frame and writes nothing
    @test _fa_uerr(ld, bt) == (true, "")
end

# BREAK in a query that is running, as break/0 is reached. With no query at all query_loop empties the stacks (pl-pro.c:151, :77-79), so the
# frame pl_break's saveWakeup opened is gone when restoreWakeup looks for it, there as here. The query stays open: the database is the row's own.
function _fa_break(db)
    gd, ld = db.gd, db.ld
    proc = LK.lookupProcedure(_rs(Symbol("\$query_loop")), 0, LK.MODULE_system(gd))
    @test LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, 0) != 0
    fid = LK.PL_open_foreign_frame(ld)
    rc = LK.PL_action(gd, ld, LK.PL_ACTION_BREAK)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

# LK-ONLY (pl-fli.c:5973-5975, pl-pro.c:285): BREAK is pl_break(): the answer of the nested `$query_loop` goal in `system` (a fact: true, fail: false).
@testset "LK-ONLY: PL_action BREAK (pl-fli.c:5973)" begin
    for (body, want) in ((nothing, true), (_rs(:fail), false))
        db = _fa_hdb0(; booted=false)                   # the stand-in is the only `$query_loop`: a booted database has the toplevel's
        _fa_sys!(db, Symbol("\$query_loop"), body)
        @test _fa_break(db) === want
    end
end

# the toplevel's own `$query_loop` at the end of the input: swipl 10.1.20, `swipl -g "(break->X=t;X=f),writeln(X)" </dev/null`, prints t
@testset "PL_action BREAK of a booted database ends with the input" begin
    db = _fa_hdb0()
    @test _fa_break(db) === true
    @test db.ld.exception_term == 0
end

# LK-ONLY (pl-fli.c:5983-5985, pl-pro.c abortProlog): the action is abortProlog(): false, with unwind(abort) pending.
@testset "LK-ONLY: PL_action, unwind(abort) (pl-fli.c:5983)" begin
    gd, ld = _fa_hdb()
    @test LK.PL_action(gd, ld, LK.PL_ACTION_ABORT) === false
    ex = ld.exception_term
    @test ex != 0
    na = LK.PL_get_name_arity(ld, ex)
    @test na !== nothing && lk_name(na[1]) === :unwind && na[2] == 1
    a = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, ex, a) && _fa_atom(ld, a) === Symbol("abort")
end

# LK-ONLY (pl-fli.c:5986-5993, :6014-6029): GUIAPP stores a Win32 flag: true; TRADITIONAL is setTraditional(): NotPortedError on a finished SWI-7 database;
# PL_GMP_SET_ALLOC_FUNCTIONS: initGMP ran at setupProlog (pl-setup.c:166), so `else { rval = false; }` whatever the argument.
@testset "LK-ONLY: PL_action GUIAPP, TRADITIONAL, GMP_SET_ALLOC_FUNCTIONS (pl-fli.c:5986)" begin
    gd, ld = _fa_hdb()
    @test gd.os_gui_app == 0
    @test LK.PL_action(gd, ld, LK.PL_ACTION_GUIAPP, 1) === true
    @test gd.os_gui_app == 1
    @test LK.PL_action(gd, ld, LK.PL_ACTION_GUIAPP, 0) === true
    @test gd.os_gui_app == 0
    @test_throws LK.NotPortedError LK.PL_action(gd, ld, LK.PL_ACTION_TRADITIONAL)
    @test LK.PL_action(gd, ld, LK.PL_GMP_SET_ALLOC_FUNCTIONS, 1) === false
    @test LK.PL_action(gd, ld, LK.PL_GMP_SET_ALLOC_FUNCTIONS, 0) === false
    @test isempty(gd.halt_exited)                                                   # no arm of this testset is the default (system error) arm
end

# LK-ONLY (pl-fli.c:5382-5411): PL_open_resource answers the stream the third argument of `$rc:c_open_resource/3` names; a goal that fails and an
# answer that is no stream give NULL (`nothing`), errno ENOENT. The predicate is a stand-in, on a database without boot/rc.pl: the clause of
# that file would be the first.
@testset "LK-ONLY: PL_open_resource sets errno (pl-fli.c:5383)" begin
    for (third, body, found) in (
        (_rv(3), _rs(:fail), false), (_rs("fa_no_stream"), nothing, false),
        (_rs("user_error"), nothing, true)
    )
        db = _fa_hdb0(; booted=false)
        rc = LK.lookupModule(db.gd, _rs(Symbol("\$rc")))
        pr = LK.lookupProcedure(_rs(:c_open_resource), 3, rc)
        cl = LK.compileClause(
            db.gd,
            db.ld,
            _rf("c_open_resource", _rs("fa_name"), _rs("r"), third),
            body,
            pr,
            rc
        )
        LK.assertDefinition!(db.gd, pr.definition, cl, LK.CL_END)
        Libc.errno(0)
        s = LK.PL_open_resource(db.gd, db.ld, nothing, "fa_name", "", "r")
        e = Libc.errno()
        LK.PL_clear_exception(db.ld)                        # the error of the name that is no stream
        if found
            @test s === LK.Suser_error(db.ld)
        else
            @test (s, e) == (nothing, LK.ENOENT)
        end
        @test LK.PL_open_resource(db.gd, db.ld, nothing, "fa_other", "", "r") === nothing    # the name is the first argument
        @test LK.PL_open_resource(db.gd, db.ld, nothing, "fa_name", "", "w") === nothing     # the mode the second
    end
end

# LK-ONLY (pl-fli.c:5994-6004; Sfputs, pl-stream.c:2395-2402): WRITE is Sfputs(s, Scurout) == 0: every byte up to the first 0 is a code point written
# by Sputcode (so the two UTF-8 bytes of "é", C3 A9, are two characters, "Ã©": the row that tells Sputcode from Sputc); FLUSH is
# Sflush(Scurout) == 0; with no current output both are false (kernel-only).
@testset "LK-ONLY: PL_action WRITE and FLUSH (pl-fli.c:5994)" begin
    gd, ld = _fa_hdb()
    W = (s) -> _fa_cout(ld, () -> LK.PL_action(gd, ld, LK.PL_ACTION_WRITE, s))
    @test W("ab") == (true, "ab")
    @test W("") == (true, "")
    @test W("é") == (true, "Ã©")
    @test W("a\0b") == (true, "a")
    # a stream error ends it: an ASCII stream cannot represent C3 (put_code -> reperror, no SIO_REP* flag on a memory stream:
    # Sputcode -1, Sfputs EOF, pl-stream.c:2395-2402); the byte before it was written
    @test _fa_cout(
        ld, () -> begin
            ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1].encoding = LK.ENC_ASCII
            LK.PL_action(gd, ld, LK.PL_ACTION_WRITE, "aé")
        end
    ) == (false, "a")
    # _fli_sfputs itself answers -1 (EOF) on the error, and writes what came before it
    @test _fa_cout(ld, () -> begin
        s = ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1]
        s.encoding = LK.ENC_ASCII
        LK._fli_sfputs(s, "aé")
    end) == (-1, "a")
    @test _fa_cout(
        ld, () -> LK._fli_sfputs(ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1], "ab\0c")
    ) == (0, "ab")
    # Sfputs of a missing stream (kernel-only) is EOF, -1
    @test LK._fli_sfputs(nothing, "a") === -1
    @test LK._fli_sfputs(nothing, "") === -1
    @test _fa_cout(ld, () -> LK.PL_action(gd, ld, LK.PL_ACTION_FLUSH)) == (true, "")
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = nothing
    @test LK.PL_action(gd, ld, LK.PL_ACTION_WRITE, "ab") === false
    @test LK.PL_action(gd, ld, LK.PL_ACTION_FLUSH) === false
end

# LK-ONLY (pl-fli.c:6005-6012, pl-thread.c:7027): ATTACH_CONSOLE (O_PLMT) is attachConsole(): user:attach_console/0 called with PL_Q_NODEBUG; its answer.
@testset "LK-ONLY: PL_action ATTACH_CONSOLE (pl-fli.c:6005)" begin
    for (body, want) in ((nothing, true), (_rs(:fail), false))
        db = _fa_hdb0(Tuple{_R, Union{Nothing, _R}}[(_rs("attach_console"), body)])
        before = LK.PL_new_term_refs(db.ld, 0)
        @test LK.PL_action(db.gd, db.ld, LK.PL_ACTION_ATTACH_CONSOLE) === want
        @test LK.PL_new_term_refs(db.ld, 0) == before                                # the foreign frame is discarded (pl-thread.c:7035)
        @test isempty(db.gd.halt_exited)
    end
end

# LK-ONLY (pl-fli.c:6030-6033, pl-init.c:2241-2284): an unknown action (7 is the obsolete one) is sysError("PL_action(): Illegal action: %d"):
# the message on user_error, the process ends (the seam: 134), false where the seam returns.
@testset "LK-ONLY: PL_action, an illegal action is a system error (pl-fli.c:6030)" begin
    for act in (99, 7)
        gd, ld = _fa_hdb()
        rc = Ref(true)
        @test system_text(() -> (rc[] = LK.PL_action(gd, ld, act)), ld) ==
            "system error: PL_action(): Illegal action: $act"
        @test !rc[] && gd.halt_exited == [134]
    end
end

# LK-ONLY (pl-fli.c:5976-5981): HALT is PL_halt(a) and false: with the seam off the clean-up runs on this engine, the seam records the status,
# the halt state is reset. Last of the group: PL_cleanup ran on its database.
@testset "LK-ONLY: PL_action HALT (pl-fli.c:5976)" begin
    gd, ld = _fa_hdb()
    @test LK.PL_action(gd, ld, LK.PL_ACTION_HALT, 3) === false
    @test length(gd.halt_exited) == 1 && gd.halt_exited[1] & 0xffff == 3
    @test gd.halt_cleaning == LK.CLN_NORMAL
end

# The constants of group K against the C text: T2-generated (t2_table_from_c.py; `python3 -I t2_table_from_c.py --rev 18168e62 --file src/SWI-Prolog.h
# --lines R --name 'PL_*' --skip-unparsed`, R = 79-82, 1333-1345, 1364-1370, 1380-1393; not 1333-1393: it includes PL_BT_SAFE/PL_BT_USER, DBG1's).
# GENERATED by t2_table_from_c.py from swipl-devel@18168e62 src/SWI-Prolog.h lines 79-82 (define `PL_*`, C text sha256/12 9a54c50a004c). Do not edit by hand.
# Needs `using Test` and the module alias LK in scope. Cell kinds: S = C string, E = C integer expression (text as in C, evaluated below), N = NULL.
@testset "PL_*: every row against the C text (swipl-devel@18168e62 src/SWI-Prolog.h)" begin
    # (name, kind, C text of the value)
    rows = [
        ("PL_FLI_VERSION", "E", "2"),
        ("PL_REC_VERSION", "E", "3"),
        ("PL_QLF_LOADVERSION", "E", "68"),
        ("PL_QLF_VERSION", "E", "73")         # by hand: 11.1.0 (af9e2e7e), line 82; the other rows are the same there
    ]
    # C integer expressions (+ - * / % << >> & | ^ ~ ( ), integer literals, names looked up in the module): parsed here from the C
    # text, independently of the python that wrote the table; results compare modulo the width of the Julia value.
    function ceval(M::Module, s::AbstractString)
        toks = [
            m.match for m in eachmatch(
                r"0[xX][0-9a-fA-F]+[uUlL]*|0[bB][01]+[uUlL]*|[0-9]+[uUlL]*|[A-Za-z_][A-Za-z_0-9]*|<<|>>|[-+*/%&|^~()]",
                s
            )
        ]
        join(toks) == replace(s, r"\s+" => "") || error("unparsed C text: $s")
        pos = 1
        levels = (("|",), ("^",), ("&",), ("<<", ">>"), ("+", "-"), ("*", "/", "%"))
        function lvl(lv)
            if lv > length(levels)
                t = toks[pos]
                pos += 1
                if t == "(" && toks[pos] in (
                    "unsigned",
                    "signed",
                    "int",
                    "long",
                    "short",
                    "char",
                    "uint8_t",
                    "uint16_t",
                    "uint32_t",
                    "uint64_t",
                    "int8_t",
                    "int16_t",
                    "int32_t",
                    "int64_t",
                    "size_t"
                )
                    j = findnext(==(")"), toks, pos)
                    ty = toks[pos:(j - 1)]
                    pos = j + 1
                    bits = if any(w -> w in ("char", "int8_t", "uint8_t"), ty)
                        8
                    elseif any(w -> w in ("short", "int16_t", "uint16_t"), ty)
                        16
                    elseif any(w -> w in ("long", "int64_t", "uint64_t", "size_t"), ty)
                        64
                    else
                        32
                    end
                    sgn =
                        !any(
                            w -> w in (
                                "unsigned",
                                "uint8_t",
                                "uint16_t",
                                "uint32_t",
                                "uint64_t",
                                "size_t"
                            ),
                            ty
                        )
                    x = lvl(lv) & ((Int128(1) << bits) - 1)
                    return sgn && x >= Int128(1) << (bits - 1) ? x - (Int128(1) << bits) : x
                elseif t == "("
                    local v = lvl(1)
                    toks[pos] == ")" || error("missing ) in $s")
                    pos += 1
                    return v
                elseif t == "~"
                    return ~lvl(lv)
                elseif t == "-"
                    return -lvl(lv)
                elseif t == "+"
                    return lvl(lv)
                elseif isdigit(t[1])
                    d = rstrip(t, ['u', 'U', 'l', 'L'])
                    return if startswith(d, "0x") || startswith(d, "0X")
                        Base.parse(Int128, d[3:end]; base=16)
                    elseif startswith(d, "0b") || startswith(d, "0B")
                        Base.parse(Int128, d[3:end]; base=2)
                    elseif length(d) > 1 && d[1] == '0'
                        Base.parse(Int128, d; base=8)
                    else
                        Base.parse(Int128, d)
                    end
                else
                    return Int128(Integer(getfield(M, Symbol(t))))
                end
            end
            local v = lvl(lv + 1)   # `local`: the outer `v` below is shared by every closure call otherwise (the T2 bug)
            while pos <= length(toks) && toks[pos] in levels[lv]
                op = toks[pos]
                pos += 1
                w = lvl(lv + 1)
                v = if op == "|"
                    v | w
                elseif op == "^"
                    xor(v, w)
                elseif op == "&"
                    v & w
                elseif op == "<<"
                    v << w
                elseif op == ">>"
                    v >> w
                elseif op == "+"
                    v + w
                elseif op == "-"
                    v - w
                elseif op == "*"
                    v * w
                elseif op == "/"
                    v ÷ w
                else
                    rem(v, w)
                end
            end
            return v
        end
        res = lvl(1)
        pos == length(toks) + 1 || error("trailing C text in $s")
        return res
    end
    ceq(v, c) = (m=(Int128(1) << (8 * sizeof(v))) - 1; (Int128(Integer(v)) & m) == (c & m))
    # ROW-COUNT GUARD (D-0984/T2): the C extractor found 4 name(s); each must exist in LK and carry the C value
    @test !isempty(rows) && length(rows) == 4 && allunique(first.(rows))
    for (nm, k, c) in rows
        sym = Symbol(nm)
        @test isdefined(LK, sym)
        isdefined(LK, sym) || continue
        v = getfield(LK, sym)
        ok = k == "S" ? v == c : ceq(v, ceval(LK, c))
        ok || @info "constant mismatch" name = nm julia = v c_text = c
        @test ok
    end
end

# GENERATED by t2_table_from_c.py from swipl-devel@18168e62 src/SWI-Prolog.h lines 1333-1345 (define `PL_*`, C text sha256/12 5eaa303d0186). Do not edit by hand.
# Needs `using Test` and the module alias LK in scope. Cell kinds: S = C string, E = C integer expression (text as in C, evaluated below), N = NULL.
@testset "PL_*: every row against the C text (swipl-devel@18168e62 src/SWI-Prolog.h)" begin
    # (name, kind, C text of the value)
    rows = [
        ("PL_ACTION_TRACE", "E", "1"),
        ("PL_ACTION_DEBUG", "E", "2"),
        ("PL_ACTION_BACKTRACE", "E", "3"),
        ("PL_ACTION_BREAK", "E", "4"),
        ("PL_ACTION_HALT", "E", "5"),
        ("PL_ACTION_ABORT", "E", "6"),
        ("PL_ACTION_WRITE", "E", "8"),
        ("PL_ACTION_FLUSH", "E", "9"),
        ("PL_ACTION_GUIAPP", "E", "10"),
        ("PL_ACTION_ATTACH_CONSOLE", "E", "11"),
        ("PL_GMP_SET_ALLOC_FUNCTIONS", "E", "12"),
        ("PL_ACTION_TRADITIONAL", "E", "13")
    ]
    # C integer expressions (+ - * / % << >> & | ^ ~ ( ), integer literals, names looked up in the module): parsed here from the C
    # text, independently of the python that wrote the table; results compare modulo the width of the Julia value.
    function ceval(M::Module, s::AbstractString)
        toks = [
            m.match for m in eachmatch(
                r"0[xX][0-9a-fA-F]+[uUlL]*|0[bB][01]+[uUlL]*|[0-9]+[uUlL]*|[A-Za-z_][A-Za-z_0-9]*|<<|>>|[-+*/%&|^~()]",
                s
            )
        ]
        join(toks) == replace(s, r"\s+" => "") || error("unparsed C text: $s")
        pos = 1
        levels = (("|",), ("^",), ("&",), ("<<", ">>"), ("+", "-"), ("*", "/", "%"))
        function lvl(lv)
            if lv > length(levels)
                t = toks[pos]
                pos += 1
                if t == "(" && toks[pos] in (
                    "unsigned",
                    "signed",
                    "int",
                    "long",
                    "short",
                    "char",
                    "uint8_t",
                    "uint16_t",
                    "uint32_t",
                    "uint64_t",
                    "int8_t",
                    "int16_t",
                    "int32_t",
                    "int64_t",
                    "size_t"
                )
                    j = findnext(==(")"), toks, pos)
                    ty = toks[pos:(j - 1)]
                    pos = j + 1
                    bits = if any(w -> w in ("char", "int8_t", "uint8_t"), ty)
                        8
                    elseif any(w -> w in ("short", "int16_t", "uint16_t"), ty)
                        16
                    elseif any(w -> w in ("long", "int64_t", "uint64_t", "size_t"), ty)
                        64
                    else
                        32
                    end
                    sgn =
                        !any(
                            w -> w in (
                                "unsigned",
                                "uint8_t",
                                "uint16_t",
                                "uint32_t",
                                "uint64_t",
                                "size_t"
                            ),
                            ty
                        )
                    x = lvl(lv) & ((Int128(1) << bits) - 1)
                    return sgn && x >= Int128(1) << (bits - 1) ? x - (Int128(1) << bits) : x
                elseif t == "("
                    local v = lvl(1)
                    toks[pos] == ")" || error("missing ) in $s")
                    pos += 1
                    return v
                elseif t == "~"
                    return ~lvl(lv)
                elseif t == "-"
                    return -lvl(lv)
                elseif t == "+"
                    return lvl(lv)
                elseif isdigit(t[1])
                    d = rstrip(t, ['u', 'U', 'l', 'L'])
                    return if startswith(d, "0x") || startswith(d, "0X")
                        Base.parse(Int128, d[3:end]; base=16)
                    elseif startswith(d, "0b") || startswith(d, "0B")
                        Base.parse(Int128, d[3:end]; base=2)
                    elseif length(d) > 1 && d[1] == '0'
                        Base.parse(Int128, d; base=8)
                    else
                        Base.parse(Int128, d)
                    end
                else
                    return Int128(Integer(getfield(M, Symbol(t))))
                end
            end
            local v = lvl(lv + 1)   # `local`: the outer `v` below is shared by every closure call otherwise (the T2 bug)
            while pos <= length(toks) && toks[pos] in levels[lv]
                op = toks[pos]
                pos += 1
                w = lvl(lv + 1)
                v = if op == "|"
                    v | w
                elseif op == "^"
                    xor(v, w)
                elseif op == "&"
                    v & w
                elseif op == "<<"
                    v << w
                elseif op == ">>"
                    v >> w
                elseif op == "+"
                    v + w
                elseif op == "-"
                    v - w
                elseif op == "*"
                    v * w
                elseif op == "/"
                    v ÷ w
                else
                    rem(v, w)
                end
            end
            return v
        end
        res = lvl(1)
        pos == length(toks) + 1 || error("trailing C text in $s")
        return res
    end
    ceq(v, c) = (m=(Int128(1) << (8 * sizeof(v))) - 1; (Int128(Integer(v)) & m) == (c & m))
    # ROW-COUNT GUARD (D-0984/T2): the C extractor found 12 name(s); each must exist in LK and carry the C value
    @test !isempty(rows) && length(rows) == 12 && allunique(first.(rows))
    for (nm, k, c) in rows
        sym = Symbol(nm)
        @test isdefined(LK, sym)
        isdefined(LK, sym) || continue
        v = getfield(LK, sym)
        ok = k == "S" ? v == c : ceq(v, ceval(LK, c))
        ok || @info "constant mismatch" name = nm julia = v c_text = c
        @test ok
    end
end

# GENERATED by t2_table_from_c.py from swipl-devel@18168e62 src/SWI-Prolog.h lines 1364-1370 (define `PL_*`, C text sha256/12 2dd12ced9e48). Do not edit by hand.
# Needs `using Test` and the module alias LK in scope. Cell kinds: S = C string, E = C integer expression (text as in C, evaluated below), N = NULL.
@testset "PL_*: every row against the C text (swipl-devel@18168e62 src/SWI-Prolog.h)" begin
    # (name, kind, C text of the value)
    rows = [
        ("PL_VERSION_SYSTEM", "E", "1"),
        ("PL_VERSION_FLI", "E", "2"),
        ("PL_VERSION_REC", "E", "3"),
        ("PL_VERSION_QLF", "E", "4"),
        ("PL_VERSION_QLF_LOAD", "E", "5"),
        ("PL_VERSION_VM", "E", "6"),
        ("PL_VERSION_BUILT_IN", "E", "7")
    ]
    # C integer expressions (+ - * / % << >> & | ^ ~ ( ), integer literals, names looked up in the module): parsed here from the C
    # text, independently of the python that wrote the table; results compare modulo the width of the Julia value.
    function ceval(M::Module, s::AbstractString)
        toks = [
            m.match for m in eachmatch(
                r"0[xX][0-9a-fA-F]+[uUlL]*|0[bB][01]+[uUlL]*|[0-9]+[uUlL]*|[A-Za-z_][A-Za-z_0-9]*|<<|>>|[-+*/%&|^~()]",
                s
            )
        ]
        join(toks) == replace(s, r"\s+" => "") || error("unparsed C text: $s")
        pos = 1
        levels = (("|",), ("^",), ("&",), ("<<", ">>"), ("+", "-"), ("*", "/", "%"))
        function lvl(lv)
            if lv > length(levels)
                t = toks[pos]
                pos += 1
                if t == "(" && toks[pos] in (
                    "unsigned",
                    "signed",
                    "int",
                    "long",
                    "short",
                    "char",
                    "uint8_t",
                    "uint16_t",
                    "uint32_t",
                    "uint64_t",
                    "int8_t",
                    "int16_t",
                    "int32_t",
                    "int64_t",
                    "size_t"
                )
                    j = findnext(==(")"), toks, pos)
                    ty = toks[pos:(j - 1)]
                    pos = j + 1
                    bits = if any(w -> w in ("char", "int8_t", "uint8_t"), ty)
                        8
                    elseif any(w -> w in ("short", "int16_t", "uint16_t"), ty)
                        16
                    elseif any(w -> w in ("long", "int64_t", "uint64_t", "size_t"), ty)
                        64
                    else
                        32
                    end
                    sgn =
                        !any(
                            w -> w in (
                                "unsigned",
                                "uint8_t",
                                "uint16_t",
                                "uint32_t",
                                "uint64_t",
                                "size_t"
                            ),
                            ty
                        )
                    x = lvl(lv) & ((Int128(1) << bits) - 1)
                    return sgn && x >= Int128(1) << (bits - 1) ? x - (Int128(1) << bits) : x
                elseif t == "("
                    local v = lvl(1)
                    toks[pos] == ")" || error("missing ) in $s")
                    pos += 1
                    return v
                elseif t == "~"
                    return ~lvl(lv)
                elseif t == "-"
                    return -lvl(lv)
                elseif t == "+"
                    return lvl(lv)
                elseif isdigit(t[1])
                    d = rstrip(t, ['u', 'U', 'l', 'L'])
                    return if startswith(d, "0x") || startswith(d, "0X")
                        Base.parse(Int128, d[3:end]; base=16)
                    elseif startswith(d, "0b") || startswith(d, "0B")
                        Base.parse(Int128, d[3:end]; base=2)
                    elseif length(d) > 1 && d[1] == '0'
                        Base.parse(Int128, d; base=8)
                    else
                        Base.parse(Int128, d)
                    end
                else
                    return Int128(Integer(getfield(M, Symbol(t))))
                end
            end
            local v = lvl(lv + 1)   # `local`: the outer `v` below is shared by every closure call otherwise (the T2 bug)
            while pos <= length(toks) && toks[pos] in levels[lv]
                op = toks[pos]
                pos += 1
                w = lvl(lv + 1)
                v = if op == "|"
                    v | w
                elseif op == "^"
                    xor(v, w)
                elseif op == "&"
                    v & w
                elseif op == "<<"
                    v << w
                elseif op == ">>"
                    v >> w
                elseif op == "+"
                    v + w
                elseif op == "-"
                    v - w
                elseif op == "*"
                    v * w
                elseif op == "/"
                    v ÷ w
                else
                    rem(v, w)
                end
            end
            return v
        end
        res = lvl(1)
        pos == length(toks) + 1 || error("trailing C text in $s")
        return res
    end
    ceq(v, c) = (m=(Int128(1) << (8 * sizeof(v))) - 1; (Int128(Integer(v)) & m) == (c & m))
    # ROW-COUNT GUARD (D-0984/T2): the C extractor found 7 name(s); each must exist in LK and carry the C value
    @test !isempty(rows) && length(rows) == 7 && allunique(first.(rows))
    for (nm, k, c) in rows
        sym = Symbol(nm)
        @test isdefined(LK, sym)
        isdefined(LK, sym) || continue
        v = getfield(LK, sym)
        ok = k == "S" ? v == c : ceq(v, ceval(LK, c))
        ok || @info "constant mismatch" name = nm julia = v c_text = c
        @test ok
    end
end

# GENERATED by t2_table_from_c.py from swipl-devel@18168e62 src/SWI-Prolog.h lines 1380-1393 (define `PL_*`, C text sha256/12 580f5d57db14). Do not edit by hand.
# Needs `using Test` and the module alias LK in scope. Cell kinds: S = C string, E = C integer expression (text as in C, evaluated below), N = NULL.
@testset "PL_*: every row against the C text (swipl-devel@18168e62 src/SWI-Prolog.h)" begin
    # (name, kind, C text of the value)
    rows = [
        ("PL_QUERY_ARGC", "E", "1"),
        ("PL_QUERY_ARGV", "E", "2"),
        ("PL_QUERY_GETC", "E", "5"),
        ("PL_QUERY_MAX_INTEGER", "E", "6"),
        ("PL_QUERY_MIN_INTEGER", "E", "7"),
        ("PL_QUERY_MAX_TAGGED_INT", "E", "8"),
        ("PL_QUERY_MIN_TAGGED_INT", "E", "9"),
        ("PL_QUERY_VERSION", "E", "10"),
        ("PL_QUERY_MAX_THREADS", "E", "11"),
        ("PL_QUERY_ENCODING", "E", "12"),
        ("PL_QUERY_USER_CPU", "E", "13"),
        ("PL_QUERY_HALTING", "E", "14")
    ]
    # C integer expressions (+ - * / % << >> & | ^ ~ ( ), integer literals, names looked up in the module): parsed here from the C
    # text, independently of the python that wrote the table; results compare modulo the width of the Julia value.
    function ceval(M::Module, s::AbstractString)
        toks = [
            m.match for m in eachmatch(
                r"0[xX][0-9a-fA-F]+[uUlL]*|0[bB][01]+[uUlL]*|[0-9]+[uUlL]*|[A-Za-z_][A-Za-z_0-9]*|<<|>>|[-+*/%&|^~()]",
                s
            )
        ]
        join(toks) == replace(s, r"\s+" => "") || error("unparsed C text: $s")
        pos = 1
        levels = (("|",), ("^",), ("&",), ("<<", ">>"), ("+", "-"), ("*", "/", "%"))
        function lvl(lv)
            if lv > length(levels)
                t = toks[pos]
                pos += 1
                if t == "(" && toks[pos] in (
                    "unsigned",
                    "signed",
                    "int",
                    "long",
                    "short",
                    "char",
                    "uint8_t",
                    "uint16_t",
                    "uint32_t",
                    "uint64_t",
                    "int8_t",
                    "int16_t",
                    "int32_t",
                    "int64_t",
                    "size_t"
                )
                    j = findnext(==(")"), toks, pos)
                    ty = toks[pos:(j - 1)]
                    pos = j + 1
                    bits = if any(w -> w in ("char", "int8_t", "uint8_t"), ty)
                        8
                    elseif any(w -> w in ("short", "int16_t", "uint16_t"), ty)
                        16
                    elseif any(w -> w in ("long", "int64_t", "uint64_t", "size_t"), ty)
                        64
                    else
                        32
                    end
                    sgn =
                        !any(
                            w -> w in (
                                "unsigned",
                                "uint8_t",
                                "uint16_t",
                                "uint32_t",
                                "uint64_t",
                                "size_t"
                            ),
                            ty
                        )
                    x = lvl(lv) & ((Int128(1) << bits) - 1)
                    return sgn && x >= Int128(1) << (bits - 1) ? x - (Int128(1) << bits) : x
                elseif t == "("
                    local v = lvl(1)
                    toks[pos] == ")" || error("missing ) in $s")
                    pos += 1
                    return v
                elseif t == "~"
                    return ~lvl(lv)
                elseif t == "-"
                    return -lvl(lv)
                elseif t == "+"
                    return lvl(lv)
                elseif isdigit(t[1])
                    d = rstrip(t, ['u', 'U', 'l', 'L'])
                    return if startswith(d, "0x") || startswith(d, "0X")
                        Base.parse(Int128, d[3:end]; base=16)
                    elseif startswith(d, "0b") || startswith(d, "0B")
                        Base.parse(Int128, d[3:end]; base=2)
                    elseif length(d) > 1 && d[1] == '0'
                        Base.parse(Int128, d; base=8)
                    else
                        Base.parse(Int128, d)
                    end
                else
                    return Int128(Integer(getfield(M, Symbol(t))))
                end
            end
            local v = lvl(lv + 1)   # `local`: the outer `v` below is shared by every closure call otherwise (the T2 bug)
            while pos <= length(toks) && toks[pos] in levels[lv]
                op = toks[pos]
                pos += 1
                w = lvl(lv + 1)
                v = if op == "|"
                    v | w
                elseif op == "^"
                    xor(v, w)
                elseif op == "&"
                    v & w
                elseif op == "<<"
                    v << w
                elseif op == ">>"
                    v >> w
                elseif op == "+"
                    v + w
                elseif op == "-"
                    v - w
                elseif op == "*"
                    v * w
                elseif op == "/"
                    v ÷ w
                else
                    rem(v, w)
                end
            end
            return v
        end
        res = lvl(1)
        pos == length(toks) + 1 || error("trailing C text in $s")
        return res
    end
    ceq(v, c) = (m=(Int128(1) << (8 * sizeof(v))) - 1; (Int128(Integer(v)) & m) == (c & m))
    # ROW-COUNT GUARD (D-0984/T2): the C extractor found 12 name(s); each must exist in LK and carry the C value
    @test !isempty(rows) && length(rows) == 12 && allunique(first.(rows))
    for (nm, k, c) in rows
        sym = Symbol(nm)
        @test isdefined(LK, sym)
        isdefined(LK, sym) || continue
        v = getfield(LK, sym)
        ok = k == "S" ? v == c : ceq(v, ceval(LK, c))
        ok || @info "constant mismatch" name = nm julia = v c_text = c
        @test ok
    end
end

@testset "the meter: the readers and writers on terms on the stack make no cold traffic" begin
    ld, t = _fa_engine(_R[_rf("f", _rs("a"), _rv(1)), _rv(2), _rv(3), _rv(4), _fa_k(77)])
    a = LK.PL_new_term_ref(ld)
    fk = _fa_functor(ld, "k", 2)
    c0 = _fa_counts(ld)
    @test LK.PL_get_arg(ld, 1, t, a) && LK.PL_get_compound_name_arity(ld, t) !== nothing
    @test LK.PL_put_functor(ld, t + 1, fk)
    @test LK.PL_put_list(ld, t + 2)
    @test LK.PL_put_bool(ld, t + 3, true)
    @test LK.PL_put_pointer(ld, a, 4096) && LK.PL_get_pointer(ld, a) === 4096
    @test LK.PL_get_uintptr(ld, t + 4) === UInt(77)
    @test LK.PL_unify_pointer(ld, a, 4096) && LK.PL_unify_int64_ex(ld, t + 4, 77)
    @test LK.PL_functor_arity(ld, fk) == 2 && lk_name(LK.PL_functor_name(ld, fk)) === :k
    @test _fa_counts(ld) == c0
end

# LK-ONLY (pl-files.c:440, get_file_name): a file name is read and unified as `REP_FN` (the locale's multibyte on Unix).
# swipl under LC_ALL=C: exists_file of an atom holding U+00E9 raises representation_error(encoding); under C.UTF-8 it works.
# A caller naming a `REP_*` flag gets ISO Latin-1 (upstream's `chflags` then has no `REP_*`), so U+0101 raises there.
# LK-ONLY (pl-glob.c:404-405): wildcard_match reads both texts as REP_UTF8, so wide text matches. swipl 10.1.20: all true.
@testset "LK-ONLY: wildcard_match takes wide texts" begin
    for (p, s) in (("a*", "a\u101"), ("é?", "é\u101"), ("é*", "éx"))
        ld, t = _fa_engine(_R[lk_sym(_R, Symbol(p)), lk_sym(_R, Symbol(s))])
        @test LK.wildcard_match(ld, t, t + 1, nothing)
    end
end

# LK-ONLY (pl-qlf.c:3346, :4710): qlfError's file is unified as REP_FN, compileFile's path as REP_MB.
@testset "LK-ONLY: pl-qlf.c takes its file names as REP_FN / REP_MB" begin
    _fa_with_ctype("C") do
        ld, _ = _fa_engine(_R[_rv(1)])
        st = LK.wic_state{_R}()
        st.wicFile = "é"
        @test !LK.qlfError(ld, st, "bad")
        # the && chain stops at PL_unify_chars: the error pending is textToAtom's text_error (pl-text.c:476-483), not a qlf_format_error
        ex = ld.exception_term
        @test ex != 0
        a = LK.PL_new_term_ref(ld)
        @test LK.PL_get_arg(ld, 1, ex, a)
        na = LK.PL_get_name_arity(ld, a)
        @test na !== nothing && lk_name(na[1]) === :syntax_error && na[2] == 1
        @test LK.PL_get_arg(ld, 1, a, a) &&
            _fa_atom(ld, a) === :illegal_multibyte_sequence
        gd = LK.PL_global_data{_R}()
        ld2 = LK.PL_local_data{_R}(gd)
        LK.PL_open_foreign_frame(ld2)
        @test fatal_text(() -> LK.compileFile(gd, ld2, nothing, "é"), ld2) ==
            "Could not unify path"
    end
end

@testset "LK-ONLY: file names are REP_FN (pl-files.c get_file_name)" begin
    e_acute = lk_sym(_R, Symbol("é"))
    _fa_with_ctype("C") do
        ld, t = _fa_engine(_R[e_acute])
        @test LK.get_file_name(ld, t, Int(LK.PL_FILE_NOERRORS)) === nothing
        @test ld.exception_term == 0
        @test LK.get_file_name(ld, t, 0) === nothing
        @test ld.exception_term != 0
        env = lk_sym(_R, Symbol("é"))
        ld3, a = _fa_engine(_R[env])                    # pl-sys.c: CVT_ALL|REP_FN|CVT_EXCEPTION
        @test LK._sys_chars(ld3, a) === nothing
        @test ld3.exception_term != 0
        @test LK._fn_string("é") === nothing && LK._fn_string("a") == "a"
        mktempdir() do d                                # pl-glob.c utf8_exists_file, utf8_opendir: REP_FN fails
            mkdir(joinpath(d, "é"))
            @test !LK.utf8_exists_file(joinpath(d, "é"))
            @test LK.utf8_opendir(joinpath(d, "é")) === nothing
        end
    end
    mktempdir() do d
        mkdir(joinpath(d, "é"))
        _fa_with_ctype("C.utf8") do
            ld4, a = _fa_engine(_R[lk_sym(_R, Symbol("é"))])
            @test LK._sys_chars(ld4, a) == "é" && LK._fn_string("é") == "é"
            @test LK.utf8_exists_file(joinpath(d, "é"))
            @test sort!(LK.utf8_opendir(joinpath(d, "é"))) == [".", ".."]
        end
    end
    _fa_with_ctype("C.utf8") do
        ld, t = _fa_engine(_R[e_acute])
        @test LK.get_file_name(ld, t, 0) == "é"
        v = LK.PL_new_term_ref(ld)
        @test LK._unify_atom_chars(ld, v, "é")
        @test lk_name(LK.PL_get_atom(ld, v)) === Symbol("é")
        @test codeunits(something(LK.get_file_name(ld, t, Int(LK.REP_UTF8)))) == UInt8[0xe9]
        ld2, w = _fa_engine(_R[lk_sym(_R, Symbol("ā"))])
        @test LK.get_file_name(ld2, w, Int(LK.REP_UTF8)) === nothing
        @test ld2.exception_term != 0
    end
end

# LK-ONLY (pl-prims.c:6394, `$cmd_option_val`): a string option is unified with `PL_ATOM|REP_FN`, so under C.UTF-8 the UTF-8
# bytes of U+00E9 are the atom of that one character.
@testset "LK-ONLY: \$cmd_option_val reads its value as REP_FN (pl-prims.c)" begin
    _fa_with_ctype("C.utf8") do
        ld, t = _fa_engine(_R[lk_sym(_R, Symbol("home")), _rv(1)])
        LK._query_gd(ld).defaults_home = "é"
        ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.pl_cmd_option_val2_va(ld, t, 2, ctx) == LK.FTRUE
        @test lk_name(LK.PL_get_atom(ld, t + 1)) === Symbol("é")
    end
end
