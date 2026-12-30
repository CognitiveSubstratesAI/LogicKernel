# ORIGINAL: LK-ONLY — the class A functions of pl-write.c WRITE2 added (pin 18168e62). Expected values come from swipl where it can be asked (writeq of an atom, the standard order), else are written by hand from the C text with the reason in a comment.
# allow-new-artifact: WRITE2, the direct-call test of the class A functions of pl-write.c that no Julia caller reaches yet
# test/core_text/test_write_class_a_swipl.jl — what WRITE2 ported, checked on the code:
#   * group 1: `truePrologFlagNoLD`, `PutVarPrefix` (and `PutVarName`, which calls it), `PutWStringN`, `wcs_backskip`, `writing_attvar`;
#   * group 2: `Swrite_lss` and `Sclose_lss`, the write function of `write_size/4`'s limit stream, driven directly;
#   * group 3: `discard_wframe` and `writeDictKey`, the dict frames of `writeTerm`;
#   * group 4: `writeAtomText` (`%As` of `Svfprintf`) and `writeReleasedBlob`.
# The rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-write.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _WA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _WA_GD = LK.PL_global_data{_WA}()
const _WA_LD = LK.PL_local_data{_WA}(_WA_GD)

"Run `f(stream)` on a fresh text memory stream and return `(f's value, the text written)` once the stream is closed."
function _wa_write(f::Function)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    v = f(s)
    LK.Sclose(s)
    b = bufp[]
    return (v, (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]]))
end

"The write options of the shared engine over the stream `s`."
_wa_options(s::LK.IOSTREAM) = LK.write_options(_WA_GD, _WA_LD, s)

# a term reference holding `x`; `pvm` shares the variables of several puts as one record does
function _wa_ref(x::_WA, pvm::LK.PutVarMap=LK.PutVarMap())::Int
    t = LK.PL_new_term_ref(_WA_LD)
    LK.putSlotValue!(_WA_LD, t + 1, x, pvm)
    return t
end

_wa_sym(name) = lk_sym(_WA, Symbol(name))
_wa_list(xs::_WA...) = foldr(
    (h, t) -> mk_expr(_WA, _WA[_wa_sym("[|]"), h, t]), collect(xs); init=mk_nil(_WA)
)

@testset "WRITE2 group 1: the small statics" begin
    @testset "truePrologFlagNoLD is truePrologFlag of the engine's mask" begin
        ld = _WA_LD
        old = ld.prolog_flag_mask
        LK.setPrologFlagMask!(ld, LK.PLFLAG_ISO)
        @test LK.truePrologFlagNoLD(ld, LK.PLFLAG_ISO)
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_ISO)
        @test !LK.truePrologFlagNoLD(ld, LK.PLFLAG_ISO)
        # a second bit is not read as the first: only `dot_in_atom` is set
        LK.setPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        @test LK.truePrologFlagNoLD(ld, LK.PLFLAG_DOT_IN_ATOM)
        @test !LK.truePrologFlagNoLD(ld, LK.PLFLAG_ISO)
        ld.prolog_flag_mask = old
    end

    @testset "PutVarPrefix: the prefix character, then no space after it" begin
        # Expected by hand from pl-write.c PutVarPrefix: in module `user` `var_prefix` is 0 (unset), so the prefix
        # written is the character 0, as the C does (its callers test the prefix first).
        r, txt = _wa_write() do s
            o = _wa_options(s)
            ok = LK.PutVarPrefix(o)
            (ok, s.lastc)
        end
        @test r[1]
        @test r[2] == LK.EOF            # `options->out->lastc = EOF`: the next token gets no space
        @test txt == "\0"
    end

    @testset "PutVarName writes the name as a token" begin
        # swipl prints an unbound variable as `_` and a number (`_123`); the name text is the caller's, written as one token
        r, txt = _wa_write() do s
            LK.PutVarName("_123", _wa_options(s))
        end
        @test r
        @test txt == "_123"
    end

    @testset "PutWStringN writes the first `length` wide characters" begin
        wide = Int32[0x61, 0x20ac, 0x62, 0x1f600]
        r, txt = _wa_write(s -> LK.PutWStringN(wide, 2, s))
        @test r
        @test txt == "a€"                    # UTF-8 of U+0061 U+20AC
        r, txt = _wa_write(s -> LK.PutWStringN(wide, 4, s))
        @test r
        @test txt == "a€b😀"
        r, txt = _wa_write(s -> LK.PutWStringN(wide, 0, s))
        @test r
        @test txt == ""
    end

    @testset "wcs_backskip steps back `len` characters" begin
        # SIZEOF_WCHAR_T is 4: `s-len`, no surrogate pair to skip (pl-write.c:1141-1143)
        @test LK.wcs_backskip(10, 3) == 7
        @test LK.wcs_backskip(5, 0) == 5
        @test LK.wcs_backskip(5, 4) == 1
    end

    @testset "writing_attvar: is `av` in the list `attvars`" begin
        ld = _WA_LD
        fid = LK.PL_open_foreign_frame(ld)
        pvm = LK.PutVarMap()
        v = mk_var(_WA, LK.fresh_var_keys!(1))
        w = mk_var(_WA, LK.fresh_var_keys!(1))
        lst = _wa_ref(_wa_list(_wa_sym("a"), v), pvm)    # [a, V]
        # the oracle is the standard order (swipl `compare(=, X, Y)`): the same variable and the same atom are equal
        @test LK.writing_attvar(ld, _wa_ref(v, pvm), lst)        # V is in [a, V]
        @test LK.writing_attvar(ld, _wa_ref(_wa_sym("a"), pvm), lst)
        @test !LK.writing_attvar(ld, _wa_ref(w, pvm), lst)       # W is not
        @test !LK.writing_attvar(ld, _wa_ref(_wa_sym("b"), pvm), lst)
        @test !LK.writing_attvar(ld, _wa_ref(v, pvm), 0)         # no list: nothing is being written
        @test !LK.writing_attvar(ld, _wa_ref(v, pvm), _wa_ref(mk_nil(_WA), pvm))
        LK.PL_close_foreign_frame(ld, fid)
    end
end

"The height `write_size/4` answers: 0 when nothing was written, else the lines seen plus the current one."
_wa_height(lss) = (lss.width > 0 || lss.position.lineno > 0) ? lss.position.lineno + 1 : 0

# The wide characters of `text` as the bytes `Swrite_lss` gets for a `ENC_WCHAR` stream (4 bytes each, the host's order).
_wa_wbytes(text::String)::Vector{UInt8} = reinterpret(UInt8, Int32[Int32(c) for c in text])

@testset "WRITE2 group 2: Swrite_lss and Sclose_lss against swipl's write_size/4" begin
    # Each row is `write_size(Atom, W, H, Options)` of swipl 10.1.20 (run for this file): the atom is written unquoted, so
    # its text is what the stream sees. `nothing` is swipl's failure (a limit passed); otherwise (width, height).
    rows = [
        ("foo", typemax(Int64), typemax(Int64)) => (3, 1),
        ("foo\nbarbaz\nx", typemax(Int64), typemax(Int64)) => (6, 3),
        ("foo\nbarbaz\nx", 6, typemax(Int64)) => (6, 3),     # max_width(6): the width 6 is allowed
        ("foo\nbarbaz\nx", 5, typemax(Int64)) => nothing,    # max_width(5)
        ("foo\nbarbaz\nx", typemax(Int64), 3) => (6, 3),     # max_height(3)
        ("foo\nbarbaz\nx", typemax(Int64), 2) => nothing,    # max_height(2)
        ("", typemax(Int64), typemax(Int64)) => (0, 0),      # nothing written: height 0
        ("a\tb", typemax(Int64), typemax(Int64)) => (9, 1),  # a tab goes to the next multiple of 8
        ("\n", typemax(Int64), typemax(Int64)) => (0, 2),    # width 0, but a line break was seen
        ("€€€", typemax(Int64), typemax(Int64)) => (3, 1),   # characters, not bytes
        ("€€€", 2, typemax(Int64)) => nothing,
        ("ab\rcd", typemax(Int64), typemax(Int64)) => (2, 1)    # a carriage return resets the line position, not the width
    ]
    for ((text, mw, mh), want) in rows
        @testset "$(repr(text)) max_width=$mw max_height=$mh" begin
            lss = LK.limit_size_stream(nothing, mw, mh, 0, LK.IOPOS())
            b = _wa_wbytes(text)
            rc = LK.Swrite_lss(lss, b, 1, length(b))
            if want === nothing
                @test rc == -1                      # a limit passed breaks the write
            else
                @test rc == length(b)               # `return size`
                @test lss.width == want[1]
                @test _wa_height(lss) == want[2]
            end
        end
    end

    @testset "the position is kept between two calls (a buffer boundary inside a line)" begin
        lss = LK.limit_size_stream(nothing, typemax(Int64), typemax(Int64), 0, LK.IOPOS())
        b1 = _wa_wbytes("foo\nbar")
        b2 = _wa_wbytes("baz\nx")
        @test LK.Swrite_lss(lss, b1, 1, length(b1)) == length(b1)
        @test LK.Swrite_lss(lss, b2, 1, length(b2)) == length(b2)
        @test lss.width == 6                      # swipl: write_size('foo\nbarbaz\nx', 6, 3, [])
        @test _wa_height(lss) == 3
        # the second call alone starts from the first call's line: `from` and `size` select a slice
        lss = LK.limit_size_stream(nothing, typemax(Int64), typemax(Int64), 0, LK.IOPOS())
        both = vcat(b1, b2)
        @test LK.Swrite_lss(lss, both, 1, length(b1)) == length(b1)
        @test LK.Swrite_lss(lss, both, length(b1) + 1, length(b2)) == length(b2)
        @test (lss.width, _wa_height(lss)) == (6, 3)
    end

    @testset "Sclose_lss closes without error" begin
        lss = LK.limit_size_stream(nothing, 1, 1, 0, LK.IOPOS())
        @test LK.Sclose_lss(lss) == 0
    end
end

# a dict `_{ka: ka_value, kz: kz_value}` of `_WA_LD`, its keys made in the order given (the words, so the stored order, grow
# in it), the values the integers `vals`: `(dict term reference, key atoms)`
function _wa_dict(names::Vector{String}, vals::Vector{Int})
    ld = _WA_LD
    keys = [_wa_sym(n) for n in names]
    for k in keys
        LK._atom_word!(ld, k)
    end
    r = LK.PL_new_term_refs(ld, length(vals))
    for (i, v) in enumerate(vals)
        @test LK.PL_put_integer(ld, r + i - 1, v)
    end
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t, nothing, length(vals), _WA[k for k in keys], r)
    return t, keys
end

@testset "WRITE2 group 3: discard_wframe and writeDictKey" begin
    @testset "discard_wframe drops the order of a dict level only" begin
        # Expected by hand from pl-write.c:2615-2628: the three dict kinds free `u.dict.order` and set it NULL, every other kind
        # keeps the union as it is (swipl has no Prolog view of a writer frame).
        for k in (LK.WF_DICT_TAG, LK.WF_DICT_KEY, LK.WF_DICT_VALUE)
            f = LK.wframe{_WA}(_wa_sym("x"))
            f.kind = k
            f.dict_order = [1, 0]
            @test LK.discard_wframe(f) === nothing
            @test f.dict_order === nothing
        end
        for k in (LK.WF_LEAF, LK.WF_LIST_ELEM, LK.WF_CANON_ARG, LK.WF_INFIX_ARG2)
            f = LK.wframe{_WA}(_wa_sym("x"))
            f.kind = k
            f.dict_order = [1, 0]
            @test LK.discard_wframe(f) === nothing
            @test f.dict_order == [1, 0]
        end
        # a dict level with no order (NULL) stays as it is
        f = LK.wframe{_WA}(_wa_sym("x"))
        f.kind = LK.WF_DICT_KEY
        @test LK.discard_wframe(f) === nothing
        @test f.dict_order === nothing
    end

    @testset "writeDictKey: the next key, then the closing brace" begin
        ld = _WA_LD
        fid = LK.PL_open_foreign_frame(ld)
        # kz is made before ka: the dict stores kz first (word order), the standard order of the keys is ka < kz
        d, keys = _wa_dict(["wdk_kz", "wdk_ka"], [10, 20])
        order = LK.pl_dict_sort_indexes(ld, d, 2)
        @test order == [1, 0]                               # swipl: dict_pairs(_{wdk_kz:10, wdk_ka:20}, _, P) gives wdk_ka first
        av = LK.PL_new_term_refs(ld, 2)
        for (dict_order, first_key, first_val, second_key, second_val) in (
            (order, keys[2], 20, keys[1], 10),               # in the standard order, `pl_dict_sort_indexes`
            (nothing, keys[1], 10, keys[2], 20)             # NULL order: the pairs as stored
        )
            f = LK.wframe{_WA}(_wa_sym("x"))
            f.kind = LK.WF_DICT_TAG
            f.t = d
            f.dict_order = dict_order
            f.dict_pairs = 2
            f.dict_av = av
            sub = LK.wsub(0, 0, -1)
            # pair 0: the key is asked for, the level resumes as WF_DICT_KEY
            f.n = 0
            @test _wa_write(st -> LK.writeDictKey(_wa_options(st), f, sub))[1] == LK.WF_SUB
            @test f.kind == LK.WF_DICT_KEY
            @test sub.t == av + 0
            @test sub.prec == 1200
            @test sub.flags == LK.W_KEY
            @test lk_eq(LK.PL_get_atom(ld, av), first_key)
            @test LK.PL_get_integer(ld, av + 1) == first_val
            # pair 1
            f.n = 1
            f.kind = LK.WF_DICT_TAG
            @test _wa_write(st -> LK.writeDictKey(_wa_options(st), f, sub))[1] == LK.WF_SUB
            @test f.kind == LK.WF_DICT_KEY
            @test lk_eq(LK.PL_get_atom(ld, av), second_key)
            @test LK.PL_get_integer(ld, av + 1) == second_val
        end
        # n >= pairs: the closing `}`, answered 1; the level and the sub-request are left as they were
        f = LK.wframe{_WA}(_wa_sym("x"))
        f.kind = LK.WF_DICT_VALUE
        f.t = d
        f.dict_pairs = 2
        f.dict_av = av
        f.n = 2
        sub = LK.wsub(7, 8, 9)
        r, txt = _wa_write(s -> LK.writeDictKey(_wa_options(s), f, sub))
        @test r == 1
        @test txt == "}"
        @test f.kind == LK.WF_DICT_VALUE
        @test (sub.t, sub.prec, sub.flags) == (7, 8, 9)
        # no pairs at all: `}` at once
        f.dict_pairs = 0
        f.n = 0
        r, txt = _wa_write(s -> LK.writeDictKey(_wa_options(s), f, sub))
        @test (r, txt) == (1, "}")
        LK.PL_close_foreign_frame(ld, fid)
    end

    @testset "writeTerm drops the order of a dict level when the level is complete" begin
        # Expected by hand from pl-write.c:2672-2699: every level that leaves the stack passes `discard_wframe`.
        ld = _WA_LD
        fid = LK.PL_open_foreign_frame(ld)
        d, _ = _wa_dict(["wdl_kz", "wdl_ka"], [10, 20])
        frames = Ref{Any}(nothing)
        r, txt = _wa_write() do s
            o = _wa_options(s)
            frames[] = o.frames
            LK.writeTerm(d, 1200, o, LK.W_TOP)
        end
        @test r
        @test endswith(txt, "{wdl_ka:20,wdl_kz:10}")
        @test !isempty(frames[]) && all(f -> f.dict_order === nothing, frames[])
        LK.PL_close_foreign_frame(ld, fid)
    end

    @testset "a write that fails drops the order of the dict level it leaves" begin
        # Expected by hand from pl-write.c:2702-2707: the unwind loop passes `discard_wframe`. The stream refuses the text once
        # its buffer of 100 characters is full: inside the long key, the dict level is on the stack.
        ld = _WA_LD
        fid = LK.PL_open_foreign_frame(ld)
        d, _ = _wa_dict(["wdf_" * "x"^400, "wdf_b"], [10, 20])
        lss = LK.limit_size_stream(nothing, 1, 1, 0, LK.IOPOS())
        s = LK.Snew(
            lss, LK.SIO_FBUF | LK.SIO_RECORDPOS | LK.SIO_OUTPUT | LK.SIO_TEXT,
            LK.Sfilterfunctions
        )
        s.encoding = LK.ENC_WCHAR
        LK.Ssetbuffer(s, nothing, 400)
        o = _wa_options(s)
        @test !LK.writeTerm(d, 1200, o, LK.W_TOP)
        @test lss.width >= 100
        @test !isempty(o.frames) && all(f -> f.dict_order === nothing, o.frames)
        LK.Sclose(s)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

"`Int32` wide characters of `text`, as `writeAtomText` and `text_next_char` take them for `ENC_WCHAR`."
_wa_wchars(text::String)::Vector{Int32} = Int32[Int32(c) for c in text]

"`writeAtomText(s, bytes, len, enc)` on a fresh stream: `(printed, the text written)`."
_wa_atom_text(bytes::AbstractVector, len::Int, enc::LK.IOENC) =
    _wa_write(s -> LK.writeAtomText(s, bytes, len, enc))

@testset "WRITE2 group 4: text_next_char, writeAtomText and writeReleasedBlob" begin
    @testset "text_next_char reads one character per encoding" begin
        # Expected by hand from pl-utf8.h:222-253 (swipl cannot be asked for a C inline function)
        @test LK.text_next_char(UInt8[0xe9, 0x41], 1, LK.ENC_ISO_LATIN_1) == (2, 0xe9)   # unsigned char
        @test LK.text_next_char(UInt8[0xe9, 0x41], 1, LK.ENC_ANSI) == (2, 0xe9)
        @test LK.text_next_char(collect(codeunits("€x")), 1, LK.ENC_UTF8) == (4, 0x20ac)
        @test LK.text_next_char(collect(codeunits("€x")), 4, LK.ENC_UTF8) == (5, Int('x'))
        @test LK.text_next_char(_wa_wchars("€x"), 1, LK.ENC_WCHAR) == (2, 0x20ac)
        @test LK.text_next_char(_wa_wchars("€😀"), 2, LK.ENC_WCHAR) == (3, 0x1f600)
        # the encodings that cannot hold every code point: -1, no move
        @test LK.text_next_char(UInt8[0x41, 0x00], 1, LK.ENC_UTF16BE) == (1, -1)
        @test LK.text_next_char(UInt8[0x41], 1, LK.ENC_OCTET) == (1, -1)
    end

    # Each row is `write_term(Atom, [quoted(true), character_escapes(true)])` of swipl 10.1.20 (run for this file): `%As`
    # of Svfprintf, which this function implements, is not callable from Prolog, and the quoting it applies (`flags` =
    # PL_WRT_CHARESCAPES, no other flag) is that of writeq. The row `'[]'` is left out: swipl quotes it in `writeAtom`
    # (the text atom `[]` against the reserved symbol), a rule `writeAtomText` has not (it gets a text, not an atom).
    rows = [
        "foo" => "foo",
        "Foo" => "'Foo'",
        "hello world" => "'hello world'",
        "" => "''",
        "a\nb" => "'a\\nb'",
        "don't" => "'don\\'t'",
        "é" => "é",
        "a\u0301" => "'a\u0301'",               # a combining mark: quoted (`text_has_combining`)
        "€" => "€",
        "a\\b" => "'a\\\\b'",
        "x\ty" => "'x\\ty'",
        "a\ab" => "'a\\ab'",
        "日本" => "日本",
        "_x" => "'_x'",
        "a\u200db" => "'a\u200db'",             # a zero-width joiner: quoted
        "a\u00a0b" => "'a\\xA0\\b'"            # U+00A0 is escaped: swipl 11.0.4 (11.1.0 writes the character)
    ]
    for (text, want) in rows
        @testset "$(repr(text)) as UTF-8" begin
            b = collect(codeunits(text))
            rc, txt = _wa_atom_text(b, length(b), LK.ENC_UTF8)
            @test txt == want
            @test rc == length(want)                # the number of characters written
        end
        @testset "$(repr(text)) as ENC_WCHAR" begin
            b = _wa_wchars(text)
            rc, txt = _wa_atom_text(b, length(b), LK.ENC_WCHAR)
            @test txt == want
            @test rc == length(want)
        end
        if all(c -> Int(c) <= 0xff, text)
            @testset "$(repr(text)) as ISO Latin-1" begin
                b = UInt8[UInt8(c) for c in text]
                rc, txt = _wa_atom_text(b, length(b), LK.ENC_ISO_LATIN_1)
                @test txt == want
                @test rc == length(want)
            end
        end
    end

    @testset "len = -1: up to the first 0, or the first wide 0" begin
        # hand values from pl-write.c:1367-1370 (strlen / wcslen; the wide text is counted in elements, not bytes)
        rc, txt = _wa_atom_text(UInt8[0x66, 0x6f, 0x6f, 0x00, 0x78, 0x79], -1, LK.ENC_UTF8)
        @test (rc, txt) == (3, "foo")
        rc, txt = _wa_atom_text(
            vcat(_wa_wchars("Foo"), Int32[0], _wa_wchars("x")), -1, LK.ENC_WCHAR
        )
        @test (rc, txt) == (5, "'Foo'")
        # a wide character with a 0 byte in it is no end of the text
        rc, txt = _wa_atom_text(_wa_wchars("a\u0100b"), -1, LK.ENC_WCHAR)
        @test (rc, txt) == (3, "a\u0100b")
        # no 0 at all: the whole vector
        @test _wa_atom_text(UInt8[0x66, 0x6f, 0x6f], -1, LK.ENC_UTF8) == (3, "foo")
        # an explicit length cuts the text
        @test _wa_atom_text(collect(codeunits("foobar")), 3, LK.ENC_UTF8) == (3, "foo")
        @test _wa_atom_text(UInt8[], 0, LK.ENC_UTF8) == (2, "''")
    end

    @testset "an encoding that cannot be read is an ArgumentError" begin
        # DIVERGES (see writeAtomText)
        @test_throws ArgumentError _wa_atom_text(
            UInt8[0x66, 0x00, 0x6f, 0x00], 4, LK.ENC_UTF16LE
        )
    end

    @testset "writeReleasedBlob writes <Type>(freed)" begin
        # Expected by hand from pl-write.c:1123-1130: "<", the type's name, ">(freed)". Prolog cannot release a blob's data, so
        # swipl has no run for it; the type name is the one `blob/2` answers (swipl: `open(f,read,S), blob(S,T)` gives `stream`).
        for (type, handle, rank) in ((:stream, 5, -1), (:clause, 9, -2))
            a = LK.mk_blob(_WA, UInt64(handle), type, rank)
            r, txt = _wa_write(s -> LK.writeReleasedBlob(a, _wa_options(s)))
            @test r
            @test txt == "<$(type)>(freed)"
        end
        # a text atom is no blob: it has no type name to write
        @test_throws ArgumentError _wa_write(
            s -> LK.writeReleasedBlob(_wa_sym("foo"), _wa_options(s))
        )
    end
end

_wa_app(f, args::_WA...) = mk_expr(_WA, _WA[_wa_sym(f), args...])
_wa_var(n) = _wa_app("\$VAR", n)

# The term of the swipl script: `X = f('Abc','aB',?,'ABC'('X'),'_a','?x','?A','$VAR'(1),'$VAR'('N'),'$VAR'('?y'),
# '$VAR'('_Z'),?(a,x),'A b')`
function _wa_vp_term()
    return _wa_app(
        "f", _wa_sym("Abc"), _wa_sym("aB"), _wa_sym("?"), _wa_app("ABC", _wa_sym("X")),
        _wa_sym("_a"),
        _wa_sym("?x"), _wa_sym("?A"), _wa_var(lk_gnd(_WA, 1)), _wa_var(_wa_sym("N")),
        _wa_var(_wa_sym("?y")),
        _wa_var(_wa_sym("_Z")), _wa_app("?", _wa_sym("a"), _wa_sym("x")), _wa_sym("A b")
    )
end

"`x` written with `flags` in module `m` (`write_term/2`'s `module` option)."
function _wa_write_in(x::_WA, m, flags::Int)::String
    t = _wa_ref(x)
    _, txt = _wa_write() do s
        o = _wa_options(s)
        o.flags = flags
        o.m = m
        LK.writeTopTerm(t, 1200, o)
    end
    return txt
end

# Expected values: swipl 9/10 with `set_prolog_flag(var_prefix, P)` in `user`, `write/1`, `writeq/1`, and
# `write_term(X, [quoted(true), numbervars(true), module(system)])`.
@testset "S13VP1: the write module's var_prefix" begin
    user = LK.MODULE_user(_WA_GD)
    system = LK.MODULE_system(_WA_GD)
    quoted = LK.PL_WRT_QUOTED | LK.PL_WRT_NUMBERVARS
    x = _wa_vp_term()
    try
        user.var_prefix = Int('?')
        @test _wa_write_in(x, user, LK.PL_WRT_NUMBERVARS) ==
            "f(Abc,aB,?,ABC(X),_a,?x,?A,?B,?N,?y,?_Z,?(a,x),A b)"
        @test _wa_write_in(x, user, quoted) ==
            "f(Abc,aB,?,ABC(X),_a,'?x','?A',?B,?N,?y,?_Z,?(a,x),'A b')"
        @test _wa_write_in(x, system, quoted) ==
            "f('Abc',aB,?,'ABC'('X'),'_a','?x','?A',B,N,?y,_Z,?(a,x),'A b')"
        # an unbound variable gets the prefix before its `_123`
        @test startswith(_wa_write_in(lk_var(_WA, UInt64(7)), user, quoted), "?_")
        @test startswith(_wa_write_in(lk_var(_WA, UInt64(7)), system, quoted), "_")

        user.var_prefix = Int('_')
        @test _wa_write_in(x, user, quoted) ==
            "f(Abc,aB,?,ABC(X),'_a','?x','?A',_B,_N,?y,_Z,?(a,x),'A b')"
        @test !startswith(_wa_write_in(lk_var(_WA, UInt64(7)), user, quoted), "__")

        # `$needs_quotes('Abc')` asks module `user`
        a = _wa_ref(_wa_sym("Abc"))
        @test !LK.needs_quotes(_WA_LD, a)
        user.var_prefix = 0
        @test LK.needs_quotes(_WA_LD, a)
    finally
        user.var_prefix = 0
    end

    # pl-write.c needSpace: avoid `?(a,x)` -> `a?x`
    r, _ = _wa_write() do s
        s.lastc = Int('?')
        with = LK.needSpace(Int('a'), s, 0, Int('?'))
        s.lastc = Int('?')
        (with, LK.needSpace(Int('a'), s, 0))
    end
    @test r == (true, false)
end
