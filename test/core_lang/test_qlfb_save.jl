# ORIGINAL: white-box rows of the save side of pl-qlf.c that QLFB7a ported: saveUCSAtom (pl-fli.c:950), putAtom, saveXR, saveXRModule,
# saveXRFunctor, saveXRProc, src_file_status, saveXRSourceFile, do_save_qlf_term, saveQlfTerm, push_wlabel, emit_wlabels, put_mpz_size and
# put_mpz_bits. No swipl-devel counterpart for a static C function of pl-qlf.c, so a row calls the Julia function. The expected bytes are
# worked out BY HAND from the C text at the pin 18168e629eab (src/pl-qlf.c 2313-2871), a comment per row naming the line's logic, never taken
# from this kernel's output. The byte forms: qlfPutInt64(n) = the zig-zag of n (n >= 0: 2n; n < 0: -2n-1) in 7-bit groups, the LOW group first,
# 0x80 added to the LAST byte (0 -> 0x80, 1 -> 0x82, 2 -> 0x84, 5 -> 0x8a, 7 -> 0x8e, -5 -> 0x89); a string is its length by qlfPutInt64, then its
# bytes; qlfPutDouble is the eight bytes of the IEEE word, least significant first; qlfPutUInt32(256) (V_LABEL) = 0x00 0x82. The XR codes are
# XR_REF 0, NIL 1, CONS 2, ATOM 3, FUNCTOR 4, PRED 5, INT 6, FLOAT 7, STRING 8, FILE 9, MODULE 10, BLOB 11, BLOB_TYPE 12, STRING_UTF8 13, NULL 14.
# Words to save come from the READER (`loadXR` of hand-made bytes), the one source of words the writer is meant for; a saved stream is read
# back by `loadXR` / `loadQlfTerm` (the round trips). UNVERIFIED on the kernel: the gate decides (nothing in this file was run when written);
# an expected value that is a guess is marked "GUESS".
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rf`, `_rnil`, `_RDB_unbooted`, `_radd!`

"A fresh unbooted database and its engine, of the term type `_R`."
function _qs_db()
    gd = LK.setupProlog(_R)
    return gd, LK.PL_local_data{_R}(gd)
end

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _qs_fd(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"What `f(state)` answers and the bytes it wrote, `state` the writer's state (XR administration started) on a memory stream."
function _qs_run(f)
    return _qs_fd() do w
        st = LK.wic_state{_R}()
        st.wicFd = w
        LK.initXR(st)
        f(st)
    end
end

"The bytes `f(w)` writes."
_qs_bytes(f) = _qs_fd(f)[2]

"A byte vector of the codes `cs` (Int or Char)."
_qs_code(cs...) = UInt8[UInt8(c) for c in cs]

_qs_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")

"A state of `_R` reading `bytes`, with a load state that moved nothing and a fresh XR table (as test_qlfb.jl's `_qx_state`)."
function _qs_rstate(bytes::Vector{UInt8}; version::Int=72)
    st = LK.wic_state{_R}()
    st.wicFd = _qs_in(bytes)
    st.saved_version = version
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    return st
end

_qs_i64(n::Integer) = _qs_bytes(w -> LK.qlfPutInt64(Int64(n), w))
_qs_f64(f::Float64) = _qs_bytes(w -> LK.qlfPutDouble(f, w))
"The XR entry XR_ATOM of `name` (the reader's input)."
_qs_atom(name::String) =
    vcat(_qs_code(LK.XR_ATOM), _qs_bytes(w -> LK.qlfPutString(name, LK.STR_NOLEN, w)))
"The XR entry XR_FUNCTOR of `name/ar` (the reader's input)."
_qs_func(name::String, ar::Integer) =
    vcat(_qs_code(LK.XR_FUNCTOR), _qs_atom(name), _qs_i64(ar))
"An XR_INT entry."
_qs_int(n::Integer) = vcat(_qs_code(LK.XR_INT), _qs_i64(n))
"A compound term of the state file: `t`, the functor entry, the arguments."
_qs_cmp(name::String, args...) = vcat(_qs_code('t'), _qs_func(name, length(args)), args...)
"A variable of the term: `v` and its number."
_qs_var(i::Integer) = vcat(_qs_code('v'), _qs_i64(i))
"The term record of the state file: the variable count, then the term."
_qs_term(nvars::Integer, body) = vcat(_qs_i64(nvars), body)

"The word of the first XR entry in `bytes`."
_qs_word(ld, bytes::Vector{UInt8}) = LK.loadXR(ld, _qs_rstate(bytes))
"The text of the atom word `w`."
_qs_text(ld, w) = String(LK.sym_text(LK._atom_value(ld, w)))

"A new term reference holding the term of the record `nvars` + `body` (read by `loadQlfTerm`)."
function _qs_load(ld, nvars, body)
    t = LK.PL_new_term_ref(ld)
    LK.loadQlfTerm(ld, _qs_rstate(_qs_term(nvars, body)), t) ||
        error("_qs_load: the record did not load")
    return t
end

"The text of the atom (symbol) `a` of the term type."
_qs_atext(a) = String(LK.sym_text(a))

"The bytes of an ASCII text."
_qs_ascii(s::String) = collect(codeunits(s))

@testset "saveXR (pl-qlf.c:2525-2574): tagged integers, floats, strings, [], the list constructor, atoms with ids and references" begin
    gd, ld = _qs_db()
    bytes_of(ws...) =
        _qs_run(st -> (foreach(x -> LK.saveXR(ld, st, x), ws); st.savedXRTableId))
    # isTaggedInt: XR_INT, qlfPutInt64(valInt): 5 -> zig-zag 10 -> 0x8a, -5 -> 9 -> 0x89; no id is taken
    r, bytes = bytes_of(_qs_word(ld, _qs_int(5)), _qs_word(ld, _qs_int(-5)))
    @test bytes == UInt8[6, 0x8a, 6, 0x89] && r == 0
    # the two ends of the tagged range are still XR_INT (a guess at the range's names: PLMINTAGGEDINT/PLMAXTAGGEDINT of the kernel)
    r, bytes = bytes_of(
        _qs_word(ld, _qs_int(LK.PLMAXTAGGEDINT)), _qs_word(ld, _qs_int(LK.PLMINTAGGEDINT))
    )
    @test bytes == vcat(
        UInt8[6], _qs_i64(LK.PLMAXTAGGEDINT), UInt8[6], _qs_i64(LK.PLMINTAGGEDINT)
    ) && r == 0
    # an integer beyond the tagged range is no XR entry: upstream's assert(0), here an `error`
    @test_throws ErrorException _qs_run(
        s -> LK.saveXR(ld, s, _qs_word(ld, _qs_int(Int64(1) << 62)))
    )
    # isFloat: XR_FLOAT and the eight bytes, least significant first: 2.5 = 0x4004000000000000, -0.0 = 0x8000000000000000
    r, bytes = bytes_of(_qs_word(ld, vcat(_qs_code(LK.XR_FLOAT), _qs_f64(2.5))),
        _qs_word(ld, vcat(_qs_code(LK.XR_FLOAT), _qs_f64(-0.0))))
    @test bytes == UInt8[7, 0, 0, 0, 0, 0, 0, 0x04, 0x40, 7, 0, 0, 0, 0, 0, 0, 0, 0x80] &&
        r == 0
    # isString: getCharsString answers (all code points <= 0xff) XR_STRING and the BYTES; else XR_STRING_UTF8 and the code points
    str(code) = _qs_word(ld, code)
    r, bytes = bytes_of(
        str(vcat(_qs_code(LK.XR_STRING), _qs_i64(3), _qs_ascii("abc"))),                       # "abc"
        str(vcat(_qs_code(LK.XR_STRING), _qs_i64(0))),                                          # ""
        str(vcat(_qs_code(LK.XR_STRING), _qs_i64(1), UInt8[0xe9])),                             # U+00E9 is a byte
        str(vcat(_qs_code(LK.XR_STRING), _qs_i64(1), UInt8[0xff])),                             # U+00FF: the last byte one
        str(vcat(_qs_code(LK.XR_STRING_UTF8), _qs_i64(1), UInt8[0xc4, 0x80])),                  # U+0100: the first wide one
        str(vcat(_qs_code(LK.XR_STRING_UTF8), _qs_i64(2), UInt8[0xe2, 0x82, 0xac, 0x61]))      # "€a"
    )
    @test bytes == vcat(
        UInt8[8, 0x86], _qs_ascii("abc"),
        UInt8[8, 0x80],
        UInt8[8, 0x82, 0xe9],
        UInt8[8, 0x82, 0xff],
        UInt8[13, 0x82, 0xc4, 0x80],                    # qlfPutStringW: the count (1), then the UTF-8 text of U+0100
        UInt8[13, 0x84, 0xe2, 0x82, 0xac, 0x61]
    ) && r == 0
    # ATOM_nil is XR_NIL, ATOM_dot XR_CONS: no id, however often
    nilw = _qs_word(ld, _qs_code(LK.XR_NIL))
    dotw = _qs_word(ld, _qs_code(LK.XR_CONS))
    r, bytes = bytes_of(nilw, dotw, nilw)
    @test nilw == ld.atom_nil_w && bytes == UInt8[1, 2, 1] && r == 0
    # a new atom: XR_ATOM and its text, the id 1; the same atom again: XR_REF and qlfPutUInt32(1) = 0x81; the next atom takes the id 2
    foow = _qs_word(ld, _qs_atom("foo"))
    barw = _qs_word(ld, _qs_atom("bar"))
    r, bytes = bytes_of(foow, foow, barw, foow, barw)
    @test bytes == vcat(
        UInt8[3, 0x86],
        _qs_ascii("foo"),
        UInt8[0, 0x81],
        UInt8[3, 0x86],
        _qs_ascii("bar"),
        UInt8[0, 0x81, 0, 0x82]
    ) && r == 2
    # a functor word is no XR entry for saveXR (not an atom): the assert(0)
    @test_throws ErrorException _qs_run(
        s -> LK.saveXR(ld, s, _qs_word(ld, _qs_func("foo", 2)))
    )
end

@testset "saveUCSAtom / putAtom (pl-fli.c:950, pl-qlf.c:2313): the text atom, a wide text blob, another blob type, the identifier map" begin
    gd, ld = _qs_db()
    # saveUCSAtom: qlfPutStringW of the wide text: the count of code points (2 -> 0x84), the UTF-8 of each: U+20AC = e2 82 ac, 'a'
    ucs = LK.lookupUCSAtom(ld.atoms, UInt32[0x20ac, 0x61])
    r, bytes = _qs_fd(w -> LK.saveUCSAtom(ld, ucs, w))
    @test r === true && bytes == UInt8[0x84, 0xe2, 0x82, 0xac, 0x61]
    # putAtom of a text atom: XR_ATOM and the bytes of the text with their count; no id (putAtom asks no table); a UTF-8 text is its bytes
    foow = _qs_word(ld, _qs_atom("foo"))
    ew = _qs_word(ld, _qs_atom("é"))
    r, bytes = _qs_run(
        st -> (
            LK.putAtom(ld, st, foow);
            LK.putAtom(ld, st, foow);
            LK.putAtom(ld, st, ew);
            st.savedXRTableId
        )
    )
    @test bytes == vcat(
        UInt8[3, 0x86],
        _qs_ascii("foo"),
        UInt8[3, 0x86],
        _qs_ascii("foo"),
        UInt8[3, 0x84, 0xc3, 0xa9]
    ) && r == 0
    # a blob of the wide text type: XR_BLOB, its type (XR_BLOB_TYPE and the type's name, the id 1), then the type's save hook; a second one: the type is a reference
    tname = _qs_bytes(w -> LK.qlfPutString(LK.ucs_atom.name, LK.STR_NOLEN, w))
    ucs2 = LK.lookupUCSAtom(ld.atoms, UInt32[0x62])
    r, bytes = _qs_run(
        st -> (LK.putAtom(ld, st, ucs); LK.putAtom(ld, st, ucs2); st.savedXRTableId)
    )
    @test bytes == vcat(
        UInt8[11, 12],
        tname,
        UInt8[0x84, 0xe2, 0x82, 0xac, 0x61],
        UInt8[11, 0, 0x81],
        UInt8[0x82, 0x62]
    ) && r == 1
    # ... and the reader gives the atom back
    @test _qs_word(ld, vcat(UInt8[11, 12], tname, UInt8[0x84, 0xe2, 0x82, 0xac, 0x61])) ==
        ucs
    # a blob of a type with no save hook: XR_BLOB, the type, then qlfPutString of its data
    otype = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "qs_blob")
    ow, _ = LK.lookupBlob(ld.atoms, UInt8[1, 2, 3], 3, otype)
    r, bytes = _qs_run(st -> (LK.putAtom(ld, st, ow); st.savedXRTableId))
    @test bytes == vcat(UInt8[11, 12, 0x8e], _qs_ascii("qs_blob"), UInt8[0x86, 1, 2, 3]) &&
        r == 1
    @test _qs_word(ld, bytes) == ow
    # the identifier map: a word with an entry is written as the word it maps to; saveXR keys its table on the word asked for (not the mapped one)
    barw = _qs_word(ld, _qs_atom("bar"))
    r, bytes = _qs_run() do st
        st.idMap = LK.newHTable(16, nothing, LK.freeMapping)
        LK.addNewHTable(ld, st.idMap, foow, barw)
        LK.putAtom(ld, st, foow)
        LK.saveXR(ld, st, foow)
        LK.saveXR(ld, st, foow)
        LK.putAtom(ld, st, barw)
        st.savedXRTableId
    end
    @test bytes == vcat(
        UInt8[3, 0x86],
        _qs_ascii("bar"),
        UInt8[3, 0x86],
        _qs_ascii("bar"),
        UInt8[0, 0x81],
        UInt8[3, 0x86],
        _qs_ascii("bar")
    ) && r == 1
end

@testset "putAtom / getBlob: the save and load hooks of a blob type (pl-qlf.c:2333, :894)" begin
    gd, ld = _qs_db()
    save(ld, w, fd) = (LK.Sputc(Int('Z'), fd); true)
    loaded = Ref(UInt64(0))
    stype = Ref{LK.PL_blob_t}()
    load(ld, fd) =
        (
            c=LK.Qgetc(fd);
            loaded[]=first(LK.lookupBlob(ld.atoms, UInt8[c % UInt8], 1, stype[]))
        )
    stype[] = LK.PL_blob_t(
        LK.PL_BLOB_UNIQUE, "qs_hooked", nothing, nothing, nothing, nothing, save, load
    )
    w, _ = LK.lookupBlob(ld.atoms, UInt8[1, 2, 3], 3, stype[])
    # XR_BLOB, the type (XR_BLOB_TYPE and its name, 9 bytes), then what the save hook wrote, not the bytes of the atom
    r, bytes = _qs_run(st -> (LK.putAtom(ld, st, w); st.savedXRTableId))
    @test bytes == vcat(UInt8[11, 12, 0x92], _qs_ascii("qs_hooked"), UInt8['Z']) && r == 1
    z = _qs_word(ld, bytes)
    @test z == loaded[] && z != w
    # a save hook that fails with no pending exception: the stream is in error
    bad(ld, w, fd) = false
    btype = LK.PL_blob_t(
        LK.PL_BLOB_UNIQUE, "qs_badsave", nothing, nothing, nothing, nothing, bad, nothing
    )
    b, _ = LK.lookupBlob(ld.atoms, UInt8[4], 1, btype)
    flags, _ = _qs_run(st -> (LK.putAtom(ld, st, b); st.wicFd.flags))
    @test (flags & LK.SIO_FERR) != 0
end

@testset "saveXRModule (pl-qlf.c:2592-2608): NULL is XR_NULL (no id), a module XR_MODULE and its name's entry, then a reference" begin
    gd, ld = _qs_db()
    m = LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod))
    m2 = LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod2))
    r, bytes = _qs_run() do st
        LK.saveXRModule(ld, st, nothing)
        LK.saveXRModule(ld, st, nothing)
        st.savedXRTableId
    end
    @test bytes == UInt8[14, 14] && r == 0
    # the module takes the id 1, its name (saveXR) the id 2: saved again the module is XR_REF 1, the name's atom XR_REF 2; qmod2 takes 3 and 4
    r, bytes = _qs_run() do st
        LK.saveXRModule(ld, st, m)
        LK.saveXRModule(ld, st, m)
        LK.saveXR(ld, st, LK._atom_word!(ld, LK.mk_sym(_R, :qmod)))
        LK.saveXRModule(ld, st, m2)
        st.savedXRTableId
    end
    @test bytes == vcat(
        UInt8[10, 3, 0x88],
        _qs_ascii("qmod"),
        UInt8[0, 0x81, 0, 0x82],
        UInt8[10, 3, 0x8a],
        _qs_ascii("qmod2")
    ) && r == 4
    # the reader gives the module back
    st = _qs_rstate(vcat(UInt8[10, 3, 0x88], _qs_ascii("qmod")))
    @test LK._xr_word2ptr(st, LK.loadXR(ld, st)) === m
end

@testset "saveXRFunctor (pl-qlf.c:2613-2633): the id first, then XR_FUNCTOR, the name's entry, the arity; a mapped functor is written as its image" begin
    gd, ld = _qs_db()
    foo2 = _qs_word(ld, _qs_func("foo", 2))
    cons2 = _qs_word(ld, vcat(_qs_code(LK.XR_FUNCTOR, LK.XR_CONS), _qs_i64(2)))
    # foo/2 takes the id 1, the atom foo the id 2; again: XR_REF 1; the atom: XR_REF 2; '[|]'/2 takes the id 3 and writes the name XR_CONS (no id)
    r, bytes = _qs_run() do st
        LK.saveXRFunctor(ld, st, foo2)
        LK.saveXRFunctor(ld, st, foo2)
        LK.saveXR(ld, st, LK._atom_word!(ld, LK.mk_sym(_R, :foo)))
        LK.saveXRFunctor(ld, st, cons2)
        st.savedXRTableId
    end
    @test bytes == vcat(
        UInt8[4, 3, 0x86],
        _qs_ascii("foo"),
        UInt8[0x84],
        UInt8[0, 0x81, 0, 0x82],
        UInt8[4, 2, 0x84]
    ) && r == 3
    @test LK.nameFunctor(ld.functors, _qs_word(ld, bytes[1:7])) ==
        LK._atom_word!(ld, LK.mk_sym(_R, :foo))     # the reader: foo/2 back
    # the map (functor -> functor): bar/1 is written for foo/2, but the table is keyed on foo/2 (savedXRConstant comes first)
    bar1 = _qs_word(ld, _qs_func("bar", 1))
    r, bytes = _qs_run() do st
        st.idMap = LK.newHTable(16, nothing, LK.freeMapping)
        LK.addNewHTable(ld, st.idMap, foo2, bar1)
        LK.saveXRFunctor(ld, st, foo2)
        LK.saveXRFunctor(ld, st, foo2)
        st.savedXRTableId
    end
    @test bytes == vcat(UInt8[4, 3, 0x86], _qs_ascii("bar"), UInt8[0x82], UInt8[0, 0x81]) &&
        r == 2
end

@testset "saveXRProc (pl-qlf.c:2638-2649): XR_PRED, the functor's entry, the module's entry; a procedure saved before is a reference" begin
    gd, ld = _qs_db()
    m = LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod))
    foo2 = LK.lookupProcedure(LK.mk_sym(_R, :foo), 2, m)
    bar1 = LK.lookupProcedure(LK.mk_sym(_R, :bar), 1, m)
    # foo/2: pred id 1, functor 2, atom foo 3, module 4, atom qmod 5; bar/1: pred 6, functor 7, atom bar 8, the module is XR_REF 4; foo/2 again XR_REF 1
    r, bytes = _qs_run() do st
        LK.saveXRProc(ld, st, foo2)
        LK.saveXRProc(ld, st, bar1)
        LK.saveXRProc(ld, st, foo2)
        st.savedXRTableId
    end
    @test bytes == vcat(
        UInt8[5, 4, 3, 0x86], _qs_ascii("foo"), UInt8[0x84], UInt8[10, 3, 0x88],
        _qs_ascii("qmod"),
        UInt8[5, 4, 3, 0x86], _qs_ascii("bar"), UInt8[0x82], UInt8[0, 0x84],
        UInt8[0, 0x81]
    ) && r == 8
    # the reader gives the procedures back
    st = _qs_rstate(bytes)
    @test LK._xr_word2ptr(st, LK.loadXR(ld, st)) === foo2
    @test LK._xr_word2ptr(st, LK.loadXR(ld, st)) === bar1
    @test LK._xr_word2ptr(st, LK.loadXR(ld, st)) === foo2
end

@testset "src_file_status / saveXRSourceFile (pl-qlf.c:2652-2679): the status letter, the name, the time; NULL is XR_FILE '-'; a reference the second time" begin
    gd, ld = _qs_db()
    file(c, name, time) = vcat(_qs_code(LK.XR_FILE, c), _qs_atom(name), _qs_f64(time))
    st = _qs_rstate(
        vcat(
            file('u', "/q/u.pl", 11.5),
            file('s', "/q/s.pl", 12.5),
            file('U', "/q/U.pl", 13.5),
            file('S', "/q/S.pl", 14.5)
        )
    )
    sfs = [LK._xr_word2ptr(st, LK.loadXR(ld, st)) for _ in 1:4]
    # `isfile ? (system ? 's' : 'u') : (system ? 'S' : 'U')`
    @test [LK.src_file_status(sf) for sf in sfs] == [Int('u'), Int('s'), Int('U'), Int('S')]
    @test [String(LK.sym_text(sf.name)) for sf in sfs] ==
        ["/q/u.pl", "/q/s.pl", "/q/U.pl", "/q/S.pl"]      # GUESS: the reader keeps the path as given
    # per file: XR_FILE (id), the status byte, the name's entry (XR_ATOM, the next id), the mtime; 11.5 = 0x4027..., 12.5 = 0x4029..., 13.5 = 0x402b..., 14.5 = 0x402d...
    entry(c, name, hi) = vcat(
        UInt8[9, UInt8(c), 3, 0x8e], _qs_ascii(name), UInt8[0, 0, 0, 0, 0, 0, hi, 0x40]
    )
    r, bytes = _qs_run() do st2
        foreach(sf -> LK.saveXRSourceFile(ld, st2, sf), sfs)
        LK.saveXRSourceFile(ld, st2, sfs[1])           # saved before: XR_REF 1
        LK.saveXRSourceFile(ld, st2, nothing)          # NULL: a pointer like another (XRNullPointer): the id 9, XR_FILE '-'
        LK.saveXRSourceFile(ld, st2, nothing)          # ... and then XR_REF 9
        st2.savedXRTableId
    end
    @test bytes == vcat(
        entry('u', "/q/u.pl", 0x27), entry('s', "/q/s.pl", 0x29),
        entry('U', "/q/U.pl", 0x2b), entry('S', "/q/S.pl", 0x2d),
        UInt8[0, 0x81], UInt8[9, UInt8('-')], UInt8[0, 0x89]
    ) && r == 9
    # the reader: the same four files (by name, kind, time) and then no file
    st3 = _qs_rstate(bytes)
    back = [LK._xr_word2ptr(st3, LK.loadXR(ld, st3)) for _ in 1:4]
    @test [(String(LK.sym_text(b.name)), b.system, b.isfile, b.mtime) for b in back] ==
        [(String(LK.sym_text(sf.name)), sf.system, sf.isfile, sf.mtime) for sf in sfs]
end

@testset "do_save_qlf_term (pl-qlf.c:2685-2710): `v` and the number of a '\$VAR\$'(N), `t` the functor and the arguments, an atomic by saveXR" begin
    gd, ld = _qs_db()
    # decision 3 of QLFB7a: the atom the writer tests for is the ATOMS entry `dvard` ("$VAR$", NOT "$VAR")
    dvard = LK.builtin_atom("dvard")
    @test _qs_text(ld, dvard) == "\$VAR\$"
    @test dvard == LK._atom_word!(ld, LK.mk_sym(_R, Symbol("\$VAR\$")))
    @test dvard != LK._atom_word!(ld, LK.mk_sym(_R, Symbol("\$VAR")))
    save(t) = _qs_run(st -> (LK.do_save_qlf_term(ld, st, t); st.savedXRTableId))
    # '$VAR$'(7): `v` (0x76) and qlfPutInt64(7) = 0x8e; no XR entry, no id
    r, bytes = save(_qs_load(ld, 0, _qs_cmp("\$VAR\$", _qs_int(7))))
    @test bytes == UInt8[0x76, 0x8e] && r == 0
    # '$VAR'(7) (no trailing $) is an ordinary compound: `t` (0x74), the functor $VAR/1 (id 1, the atom id 2), the argument 7 as XR_INT
    r, bytes = save(_qs_load(ld, 0, _qs_cmp("\$VAR", _qs_int(7))))
    @test bytes ==
          vcat(UInt8[0x74, 4, 3, 0x88], _qs_ascii("\$VAR"), UInt8[0x82, 6, 0x8e]) && r == 2
    # '$VAR$'(1, 2) has the arity 2: not FUNCTOR_dvard1, an ordinary compound
    r, bytes = save(_qs_load(ld, 0, _qs_cmp("\$VAR\$", _qs_int(1), _qs_int(2))))
    @test bytes == vcat(
        UInt8[0x74, 4, 3, 0x8a], _qs_ascii("\$VAR\$"), UInt8[0x84, 6, 0x82, 6, 0x84]
    ) && r == 2
    # '$VAR$'(a): the argument is no tagged integer (the C's valInt of an atom word is garbage): an `error`
    @test_throws ErrorException save(_qs_load(ld, 0, _qs_cmp("\$VAR\$", _qs_atom("a"))))
    # g(a, [], 7): `t`, the functor g/3 and in order the arguments: the atom a (XR_ATOM), [] (XR_NIL), 7 (XR_INT)
    r, bytes = save(
        _qs_load(ld, 0, _qs_cmp("g", _qs_atom("a"), _qs_code(LK.XR_NIL), _qs_int(7)))
    )
    @test bytes == vcat(
        UInt8[0x74, 4, 3, 0x82, UInt8('g'), 0x86],
        UInt8[3, 0x82, UInt8('a')],
        UInt8[1],
        UInt8[6, 0x8e]
    ) && r == 3
    # an atomic top term: the saveXR entry alone
    r, bytes = save(_qs_load(ld, 0, _qs_atom("zz")))
    @test bytes == UInt8[3, 0x84, UInt8('z'), UInt8('z')] && r == 1
    # a variable is no atomic: assert(isAtomic(*t)), here an `error`
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_variable(ld, t)
    @test_throws ErrorException save(t)
end

@testset "saveQlfTerm (pl-qlf.c:2715-2745): the variable count, the term numbered '\$VAR\$'(N) from 0, the bindings undone" begin
    gd, ld = _qs_db()
    arg(n, t) = (a=LK.PL_new_term_ref(ld); LK._PL_get_arg(ld, n, t, a); a)
    # f(A, A, a, 7, g(B)): two variables, numbered in order of their first occurrence: A is 0 (twice), B is 1
    t = _qs_load(
        ld,
        2,
        _qs_cmp(
            "f", _qs_var(0), _qs_var(0), _qs_atom("a"), _qs_int(7), _qs_cmp("g", _qs_var(1))
        )
    )
    r, bytes = _qs_run(st -> (LK.saveQlfTerm(ld, st, t), st.savedXRTableId))
    @test bytes == vcat(
        UInt8[0x84],                                                    # nvars 2
        UInt8[0x74, 4, 3, 0x82, UInt8('f'), 0x8a],                      # t, f/5 (id 1, atom id 2)
        UInt8[0x76, 0x80, 0x76, 0x80],                                  # v 0, v 0
        UInt8[3, 0x82, UInt8('a')], UInt8[6, 0x8e],                     # a (id 3), 7
        UInt8[0x74, 4, 3, 0x82, UInt8('g'), 0x82, 0x76, 0x82]          # g/1 (ids 4, 5), v 1
    )
    @test r == (true, 5)
    # numberVars ran inside a foreign frame that was discarded: the variables are free again, and still ONE variable twice
    @test LK.PL_is_variable(ld, arg(1, t)) && LK.PL_is_variable(ld, arg(2, t))
    @test LK.PL_unify_atom(ld, arg(1, t), LK.mk_sym(_R, :zz)) &&
        _qs_atext(LK.PL_get_atom(ld, arg(2, t))) == "zz"
    # a ground term: the count 0 (0x80); a list [a]: the functor '[|]'/2 with the name XR_CONS, then a and XR_NIL
    lst = _qs_load(
        ld,
        0,
        vcat(
            _qs_code('t', LK.XR_FUNCTOR, LK.XR_CONS),
            _qs_i64(2),
            _qs_atom("a"),
            _qs_code(LK.XR_NIL)
        )
    )
    r, bytes = _qs_run(st -> LK.saveQlfTerm(ld, st, lst))
    @test r === true && bytes == UInt8[0x80, 0x74, 4, 2, 0x84, 3, 0x82, UInt8('a'), 1]
    # atomic top terms: a float, an integer, a string
    r, bytes = _qs_run(
        st -> LK.saveQlfTerm(
            ld, st, _qs_load(ld, 0, vcat(_qs_code(LK.XR_FLOAT), _qs_f64(2.5)))
        )
    )
    @test bytes == UInt8[0x80, 7, 0, 0, 0, 0, 0, 0, 0x04, 0x40]
    r, bytes = _qs_run(st -> LK.saveQlfTerm(ld, st, _qs_load(ld, 0, _qs_int(5))))
    @test bytes == UInt8[0x80, 6, 0x8a]
    r, bytes = _qs_run(
        st -> LK.saveQlfTerm(
            ld,
            st,
            _qs_load(ld, 0, vcat(_qs_code(LK.XR_STRING), _qs_i64(2), _qs_ascii("hi")))
        )
    )
    @test bytes == UInt8[0x80, 8, 0x84, UInt8('h'), UInt8('i')]
    # the round trip: loadQlfTerm of what was saved is the same term (the variable count is read by qlfGetInt32 as the C does)
    t2 = _qs_load(ld, 2, _qs_cmp("f", _qs_var(0), _qs_var(1), _qs_var(0)))
    _, bytes = _qs_run(st -> LK.saveQlfTerm(ld, st, t2))
    t3 = LK.PL_new_term_ref(ld)
    @test LK.loadQlfTerm(ld, _qs_rstate(bytes), t3)
    name, arity = LK.PL_get_name_arity(ld, t3)
    @test _qs_atext(name) == "f" && arity == 3
    @test LK.PL_unify_atom(ld, arg(3, t3), LK.mk_sym(_R, :yy)) &&
        _qs_atext(LK.PL_get_atom(ld, arg(1, t3))) == "yy"
    @test LK.PL_is_variable(ld, arg(2, t3))
end

@testset "push_wlabel / emit_wlabels (pl-qlf.c:2777-2836): labels in order of position, ids in order of creation, V_LABEL when the code reaches them" begin
    @test LK.V_LABEL == 256
    L(st) = [(e.address, e.id) for e in st.buf]
    st = LK.vm_wlabel_state()
    # no current label: the first becomes `current` with the id 1
    a = LK.push_wlabel(st, 10)
    @test a === st.current && (a.address, a.id) == (10, 1) && st.next_id == 1
    # the same address: the same label, no new id
    @test LK.push_wlabel(st, 10) === st.current && st.next_id == 1
    # a LOWER address: the old current is COPIED to the buffer, current becomes (5, 2)
    b = LK.push_wlabel(st, 5)
    @test b === st.current && (b.address, b.id) == (5, 2) && L(st) == [(10, 1)]
    c = LK.push_wlabel(st, 3)
    @test c === st.current && (c.address, c.id) == (3, 3) && L(st) == [(10, 1), (5, 2)]
    # a HIGHER address between the buffered ones: inserted so the buffer stays in descending order of address (bottom to top)
    d = LK.push_wlabel(st, 7)
    @test d === st.buf[2] && (d.address, d.id) == (7, 4) &&
        L(st) == [(10, 1), (7, 4), (5, 2)]
    @test LK.push_wlabel(st, 7) === d && st.next_id == 4          # found, not made again
    @test LK.push_wlabel(st, 10) === st.buf[1] && st.next_id == 4  # the bottom one found
    @test LK.push_wlabel(st, 5) === st.buf[3] && st.next_id == 4   # the top one found
    @test LK.push_wlabel(st, 3) === st.current && st.next_id == 4
    # above every buffered label: inserted at the bottom
    e = LK.push_wlabel(st, 20)
    @test e === st.buf[1] && (e.address, e.id) == (20, 5) &&
        L(st) == [(20, 5), (10, 1), (7, 4), (5, 2)]
    # emit_wlabels: V_LABEL (256: 0x00 0x82) and the id for the label AT `here`, then the next one in order comes in; none at `here`: nothing
    r, bytes = _qs_fd() do w
        LK.emit_wlabels(st, 2, w)
        LK.emit_wlabels(st, 4, w)
    end
    @test bytes == UInt8[] && (st.current.address, st.current.id) == (3, 3)
    emitted(here) = _qs_fd(w -> LK.emit_wlabels(st, here, w))[2]
    @test emitted(3) == UInt8[0x00, 0x82, 0x83] &&
        (st.current.address, st.current.id) == (5, 2) && L(st) == [(20, 5), (10, 1), (7, 4)]
    @test emitted(5) == UInt8[0x00, 0x82, 0x82] &&
        (st.current.address, st.current.id) == (7, 4)
    @test emitted(7) == UInt8[0x00, 0x82, 0x84] &&
        (st.current.address, st.current.id) == (10, 1)
    @test emitted(10) == UInt8[0x00, 0x82, 0x81] &&
        (st.current.address, st.current.id) == (20, 5)
    # the last one: the buffer is empty, current becomes NULL (address 0)
    @test emitted(20) == UInt8[0x00, 0x82, 0x85] && st.current.address == 0 &&
        isempty(st.buf)
    @test emitted(20) == UInt8[]                                   # nothing more
    # a label pushed after the pop reuses `current` (the same object) with a fresh id
    f = LK.push_wlabel(st, 30)
    @test f === st.current && (f.address, f.id) == (30, 6)
end

@testset "put_mpz_size / put_mpz_bits (pl-qlf.c:2841-2871): the size in bytes with the sign, then the magnitude, most significant first" begin
    # size = (bits of |n| + 7) div 8 (mpz_sizeinbase(0, 2) is 1); the header is qlfPutInt64(size), negative for a negative n
    sz(n) = _qs_fd(w -> LK.put_mpz_size(w, BigInt(n)))
    @test sz(0) == (1, UInt8[0x82])                                    # 1 -> zig-zag 2
    @test sz(255) == (1, UInt8[0x82])                                  # 8 bits
    @test sz(256) == (2, UInt8[0x84])                                  # 9 bits
    @test sz(-256) == (2, UInt8[0x83])                                 # -2 -> zig-zag 3
    @test sz(BigInt(2)^63) == (8, UInt8[0x90])                         # 64 bits: 8 -> 16
    @test sz(BigInt(2)^64) == (9, UInt8[0x92])                         # 65 bits: 9 -> 18
    @test sz(-(BigInt(2)^64)) == (9, UInt8[0x91])                      # -9 -> 17
    # the bits: the bytes of the absolute value, none of the sign
    bits(n, size) = _qs_bytes(w -> LK.put_mpz_bits(w, BigInt(n), size))
    @test bits(255, 1) == UInt8[0xff]
    @test bits(256, 2) == UInt8[0x01, 0x00]
    @test bits(-256, 2) == UInt8[0x01, 0x00]
    @test bits(parse(BigInt, "0102030405060708090a"; base=16), 10) ==
        UInt8[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
    @test bits(parse(BigInt, "0f"; base=16), 1) == UInt8[0x0f]          # an odd count of hex digits
    # assert(count == size): 0 exports no byte (the size 1 of put_mpz_size is then wrong, as in the C), and a wrong size
    @test_throws AssertionError bits(0, 1)
    @test_throws AssertionError bits(255, 2)
    @test_throws AssertionError bits(256, 1)
    # round trip with qlf_mpz_load (header, then the bytes)
    _, ld = _qs_db()
    for n in (
        BigInt(1),
        BigInt(-1),
        BigInt(255),
        BigInt(-256),
        BigInt(2)^64,
        -(BigInt(2)^64) - 1,
        BigInt(10)^40
    )
        _, bytes = _qs_fd() do w
            size = LK.put_mpz_size(w, n)
            LK.put_mpz_bits(w, n, size)
        end
        @test LK.qlf_mpz_load(ld, _qs_in(bytes)) == n
    end
end

# KILL3 row for QLFB7-X2 (`saveXR`: `PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT` -> `PLMINTAGGEDINT <= i`). The line `i = _untagged_int(ld, xr)` answers `nothing` on every term
# type whose payload holds an Int64 (src/pl-fli.jl:673-680: `_holds_payload(T, Int64)`), so the rows above (on `_R`) never reach the bound. The fixture
# `Term{Union{BigInt, Float64, String}}` holds an integer as a value-table word even for 5: there `isTaggedInt` (pl-qlf.c:2529) is false for every integer, and the
# C's `assert(0)` (pl-qlf.c:2570-2573; here an `error`) is reached for a number outside the tagged range, while a number inside it is written as XR_INT (the kernel's
# rule for a type that tags none: it stands for the tagged integer the C would hold).
@testset "saveXR on a term type that tags no integer: the tagged range bounds the XR_INT (pl-qlf.c:2525-2574; QLFB7-X2)" begin
    TB = LK.Term{Union{BigInt, Float64, String}}
    @test !LK._holds_payload(TB, Int64)
    gd = LK.PL_global_data{TB}()
    ld = LK.PL_local_data{TB}(gd)
    # the word of the XR_INT entry `n`, read by `loadXR`
    function intword(n::Integer)
        st = LK.wic_state{TB}()
        st.wicFd = _qs_in(_qs_int(n))
        st.saved_version = 72
        st.wicFile = "x.qlf"
        st.load_state = LK.qlf_state{TB}("", "", false, nothing, nothing)
        LK.pushXrIdTable(st)
        return LK.loadXR(ld, st)
    end
    # what `saveXR` writes for the word `w`: (table id, bytes)
    function saved(w)
        return _qs_fd() do fd
            st = LK.wic_state{TB}()
            st.wicFd = fd
            LK.initXR(st)
            LK.saveXR(ld, st, w)
            st.savedXRTableId
        end
    end
    # inside the tagged range: no tag on this type (the row is not vacuous), yet XR_INT and the number
    for n in (5, -5, Int64(LK.PLMAXTAGGEDINT), Int64(LK.PLMINTAGGEDINT))
        w = intword(n)
        @test !LK.isTaggedIntW(w)
        r, bytes = saved(w)
        @test bytes == vcat(UInt8[6], _qs_i64(n)) && r == 0
    end
    # outside it, above and below: upstream's assert(0), here an `error`; the mutant writes the upper ones as XR_INT
    for n in (
        Int64(LK.PLMAXTAGGEDINT) + 1,
        Int64(1) << 62,
        typemax(Int64),
        Int64(LK.PLMINTAGGEDINT) - 1,
        typemin(Int64)
    )
        w = intword(n)
        @test !LK.isTaggedIntW(w)
        @test_throws ErrorException saved(w)
    end
end
