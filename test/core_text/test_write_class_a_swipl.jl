# ORIGINAL: PORT-Q8's gate — the class-A functions of pl-write.c (src/pl-write.jl: `$needs_quotes/1`, writeAtomText, PutVarPrefix, PutVarName, PutWStringN, wcs_backskip, truePrologFlagNoLD, writeReleasedBlob, discard_wframe, writeDictKey and the dict kinds of writeTermResume, limit_size_stream with Swrite_lss/Sclose_lss); upstream has no such test.
# test/core_text/test_write_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. Where swipl 10.1.20 can be asked, the value is its answer, probed with the `swipl` of the pin:
#   * `$needs_quotes/1` on 21 atoms and its two errors (`type_error(atom, 1)`, `instantiation_error`);
#   * the text and the length of `writeq/1` for the 12 atoms of the writeAtomText rows (writeAtomText is the `%As`
#     of Svfprintf: a name written so that it reads back, which is `writeq/1`'s text for an atom);
#   * `write_size/4`'s width and height for the 6 texts of the Swrite_lss rows, and its failure past a `max_width(3)`
#     (on abcd) and a `max_height(1)` (on "a\nb"); Swrite_lss is the function write_size's stream runs, so the
#     width and the height its `limit_size_stream` leaves are those numbers.
# Hand-written, because no Prolog goal reaches the function (a C-interface helper or a data-structure function):
# PutWStringN, wcs_backskip, truePrologFlagNoLD, PutVarName/PutVarPrefix, writeReleasedBlob, discard_wframe,
# writeDictKey and the dict kinds of writeTermResume: their expected values are written from pl-write.c at the pin
# (each comment names the lines it follows). The one row that is the mechanical result of upstream's code for an
# input swipl never makes (`PutVarPrefix` with the prefix 0) says so where it stands.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-write.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(db, t)` — the value `i` is term reference `t + i - 1`."
function _q8_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db, t
end

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _q8_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

"A UTF-8 memory stream: `(s, bufp, sizep)`."
function _q8_open()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    s.encoding = LK.ENC_UTF8
    return s, bufp, sizep
end

"Close the memory stream and give the text written to it."
function _q8_close(s, bufp, sizep)::String
    LK.Sclose(s)
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

"`f(s)` with a fresh memory stream `s`: the text written to it, and what `f` returned."
function _q8_with_stream(f)
    s, bufp, sizep = _q8_open()
    r = f(s)
    return _q8_close(s, bufp, sizep), r
end

"Whether `f` is `name(args...)`: the functor name and the children after the head, by name or value."
function _q8_is_error(f, name::Symbol, args...)
    f === nothing && return false
    lk_name(child(f, 1)) == name || return false
    for (i, a) in enumerate(args)
        c = child(f, i + 1)
        if a isa Symbol
            lk_name(c) == a || return false
        else
            lk_value(c) == a || return false
        end
    end
    return true
end

@testset "needs_quotes: \$needs_quotes/1 against swipl 10.1.20" begin
    # swipl: '$needs_quotes'(A), one row per atom (probed 2026-12-05)
    rows = Tuple{_R, Bool}[
        (_rs("abc"), false), (_rs("A b"), true), (LK.mk_nil(_R), true), (_rs("{}"), false),
        (_rs("+"), false), (_rs("+a"), true), (_rs(""), true), (_rs("a1"), false),
        (_rs("Abc"), true), (_rs("!"), false), (_rs(";"), false), (_rs(","), true),
        (_rs("|"), true), (_rs("é"), false), (_rs("日本"), false), (_rs("a.b"), true),
        (_rs("[|]"), true), (_rs("\\"), false), (_rs("_x"), true), (_rs("a-b"), true),
        (_rs("Ünï"), true)
    ]
    db, t = _q8_engine(_R[r[1] for r in rows])
    ld = db.ld
    for (i, (v, want)) in enumerate(rows)
        @test LK.needs_quotes(ld, t + i - 1) == want
        @test ld.exception_term == 0
    end

    # an integer: false, with type_error(atom, 1); an unbound variable: instantiation_error (swipl: the same two)
    db2, t2 = _q8_engine(_R[_rg(Int64(1))])
    @test !LK.needs_quotes(db2.ld, t2)
    @test _q8_is_error(_q8_formal(db2.ld), :type_error, :atom, Int64(1))
    v = LK.PL_new_term_ref(db2.ld)
    @test !LK.needs_quotes(db2.ld, v)
    f = _q8_formal(db2.ld)
    @test f !== nothing && lk_name(f) == :instantiation_error

    # registered after `$put_token`, as upstream's table orders them (pl-write.c BeginPredDefs(write))
    names = String[e.predicate_name for e in LK.PL_predicates_from_write]
    i1 = findfirst(==("\$put_token"), names)
    i2 = findfirst(==("\$needs_quotes"), names)
    @test i1 !== nothing && i2 !== nothing && i2 == i1 + 1
    e = LK.PL_predicates_from_write[i2]
    @test e.arity == 1 && e.function_ === LK.pl_needs_quotes1_va
end

@testset "writeAtomText: the text writeq/1 gives, and its length" begin
    # (text, writeq's text, its length) — all from swipl 10.1.20: format("~q", [A]), atom_length of that
    rows = Tuple{String, String, Int}[
        ("abc", "abc", 3),
        ("A b", "'A b'", 5),
        ("it's", "'it\\'s'", 7),
        ("a\nb", "'a\\nb'", 6),
        ("é", "é", 1),
        ("日本", "日本", 2),
        ("", "''", 2),
        ("+", "+", 1),
        ("x\\y", "'x\\\\y'", 6),
        ("a\tb", "'a\\tb'", 6),
        ("a\u007fb", "'a\\x7F\\b'", 9),
        ("ab́", "'ab́'", 5)
    ]
    for (text, want, n) in rows
        got, printed = _q8_with_stream(s -> LK.writeAtomText(s, text))
        @test got == want
        @test printed == n
        @test length(got) == n
    end
end

@testset "limit_size_stream, Swrite_lss, Sclose_lss against write_size/4" begin
    # the buffer an ENC_WCHAR stream hands Swrite_lss: the code points, 4 bytes each, native order
    wbuf(s::String) = collect(reinterpret(UInt8, UInt32[UInt32(c) for c in s]))

    # (text, width, height) — swipl 10.1.20: write_size(T, W, H, []); a 0/0 row writes nothing
    rows = Tuple{String, Int, Int}[
        ("abc", 3, 1), ("a\nb", 1, 2), ("日本", 4, 1), ("a\tb", 9, 1), ("", 0, 0),
        ("ab\ncdef\n", 4, 3)
    ]
    for (text, w, h) in rows
        lss = LK.limit_size_stream()
        b = wbuf(text)
        @test LK.Swrite_lss(lss, b, length(b)) == length(b)
        @test lss.width == w
        @test h == 0 ? (lss.width == 0 && lss.position.lineno == 0) :
              lss.position.lineno + 1 == h
        @test lss.errno == 0
        @test LK.Sclose_lss(lss) == 0
    end

    # the same text in two buffers leaves the same position (the stream is written in pieces)
    lss = LK.limit_size_stream()
    b1, b2 = wbuf("ab\n"), wbuf("cdef\n")
    @test LK.Swrite_lss(lss, b1, length(b1)) == length(b1)
    @test LK.Swrite_lss(lss, b2, length(b2)) == length(b2)
    @test lss.width == 4 && lss.position.lineno + 1 == 3

    # a limit that is passed: -1 and errno EINVAL (swipl: write_size fails on abcd with max_width(3) and on
    # "a\nb" with max_height(1); abc with max_width(3) and "a\nb" with max_height(2) fit)
    lss = LK.limit_size_stream()
    lss.max_width = 3
    b = wbuf("abcd")
    @test LK.Swrite_lss(lss, b, length(b)) == -1
    @test lss.errno == LK.EINVAL

    lss = LK.limit_size_stream()
    lss.max_width = 3
    b = wbuf("abc")
    @test LK.Swrite_lss(lss, b, length(b)) == length(b)
    @test lss.errno == 0

    lss = LK.limit_size_stream()
    lss.max_height = 1
    b = wbuf("a\nb")
    @test LK.Swrite_lss(lss, b, length(b)) == -1
    @test lss.errno == LK.EINVAL

    lss = LK.limit_size_stream()
    lss.max_height = 2
    @test LK.Swrite_lss(lss, b, length(b)) == length(b)
    @test lss.errno == 0
end

@testset "PutWStringN, wcs_backskip, truePrologFlagNoLD" begin
    # pl-write.c PutWStringN: `length` characters from the start, each through Putc
    cps = UInt32[0x61, 0x65e5, 0x62]
    got, rc = _q8_with_stream(s -> LK.PutWStringN(cps, 1, 3, s))
    @test got == "a日b" && rc
    got, rc = _q8_with_stream(s -> LK.PutWStringN(cps, 2, 1, s))
    @test got == "日" && rc
    got, rc = _q8_with_stream(s -> LK.PutWStringN(cps, 1, 0, s))
    @test got == "" && rc
    got, rc = _q8_with_stream(s -> LK.PutWStringN(['a', '日', 'b'], 2, 2, s))
    @test got == "日b" && rc

    # wcs_backskip is `s - len` where wchar_t is 4 bytes (pl-write.c, SIZEOF_WCHAR_T == 4)
    @test LK.wcs_backskip(10, 3) == 7
    @test LK.wcs_backskip(5, 0) == 5

    # truePrologFlagNoLD(flag) is truePrologFlag(flag), the local data an argument
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    before = LK.truePrologFlagNoLD(ld, LK.PLFLAG_ISO)
    @test before == LK.truePrologFlag(ld, LK.PLFLAG_ISO)
    try
        LK.setPrologFlagMask!(ld, LK.PLFLAG_ISO)
        @test LK.truePrologFlagNoLD(ld, LK.PLFLAG_ISO)
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_ISO)
        @test !LK.truePrologFlagNoLD(ld, LK.PLFLAG_ISO)
    finally
        before ? LK.setPrologFlagMask!(ld, LK.PLFLAG_ISO) : LK.clearPrologFlagMask!(ld, LK.PLFLAG_ISO)
    end
end

@testset "PutVarName, PutVarPrefix" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])

    # a variable name is a token: written as it is (the var_prefix of the output module is 0 here, so no prefix)
    got, rc = _q8_with_stream() do s
        LK.PutVarName("_G1", LK.write_options(db.gd, db.ld, s))
    end
    @test got == "_G1" && rc

    # HAND-WRITTEN: PutVarPrefix with the prefix 0 is the mechanical result of pl-write.c's code, `PutOpenToken(0)`,
    # `Putc(0)`, `lastc = EOF`: one NUL character is written and the stream keeps no last character, so the next
    # token needs no space. swipl never makes this call with the prefix 0 (it is guarded by `prefix != 0`).
    s, bufp, sizep = _q8_open()
    options = LK.write_options(db.gd, db.ld, s)
    @test LK.PutVarPrefix(options)
    @test s.lastc == LK.EOF
    LK.Sclose(s)
    @test sizep[] >= 1 && bufp[][1] == 0x00
end

@testset "writeReleasedBlob: <Type>(freed)" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    # pl-write.c writeReleasedBlob: `<` type name `>(freed)`; the type of a text atom is `text`
    for (a, want) in (
        (_rs("foo"), "<text>(freed)"),
        (LK.mk_blob(_R, UInt64(5), :stream, -3), "<stream>(freed)"),
        (LK.mk_nil(_R), "<reserved_symbol>(freed)")
    )
        got, rc = _q8_with_stream() do s
            LK.writeReleasedBlob(a, LK.write_options(db.gd, db.ld, s))
        end
        @test got == want && rc
    end
end

@testset "discard_wframe: a dict level's order is released, no other level's" begin
    for k in (LK.WF_DICT_TAG, LK.WF_DICT_KEY, LK.WF_DICT_VALUE)
        f = LK.wframe{_R}(LK.mk_nil(_R))
        f.kind = k
        f.dict_order = [1, 0]
        @test LK.discard_wframe(f) === nothing
        @test isempty(f.dict_order)
    end
    f = LK.wframe{_R}(LK.mk_nil(_R))
    f.kind = LK.WF_LEAF
    f.dict_order = [1, 0]
    LK.discard_wframe(f)
    @test f.dict_order == [1, 0]
    f.kind = LK.WF_LIST_ELEM
    LK.discard_wframe(f)
    @test f.dict_order == [1, 0]
end

@testset "writeDictKey and the dict kinds of writeTermResume" begin
    # the dict _{a:1, b:2}, made from the pairs [a-1, b-2] (pl-dict.c PL_get_dict_ex)
    pairs = _rcons(_rf("-", _rs("a"), _rg(Int64(1))), _rcons(_rf("-", _rs("b"), _rg(Int64(2))), LK.mk_nil(_R)))
    db, t = _q8_engine(_R[pairs])
    ld = db.ld
    tag = LK.PL_new_term_ref(ld)
    dict = LK.PL_new_term_ref(ld)
    @test LK.PL_get_dict_ex(ld, t, tag, dict, LK.DICT_GET_PAIRS)
    @test LK.PL_is_dict(ld, dict)

    # a frame over the dict, at pair `n`, of kind `kind`
    function level(kind, n)
        f = LK.wframe{_R}(LK.mk_nil(_R))
        f.t = dict
        f.kind = kind
        f.n = n
        f.dict_pairs = 2
        f.dict_order = LK.pl_dict_sort_indexes(ld, dict, 2)
        f.dict_av = LK.PL_new_term_refs(ld, 2)
        return f
    end

    f = level(LK.WF_LEAF, 0)
    @test f.dict_order == [0, 1]                  # the keys a < b in the standard order

    # writeDictKey: ask for the key of pair n, at 1200, kind WF_DICT_KEY; the value is read in av+1
    for (n, key, val) in ((0, :a, Int64(1)), (1, :b, Int64(2)))
        f = level(LK.WF_LEAF, n)
        sub = LK.wsub(0, 0, 0)
        got, rc = _q8_with_stream() do s
            LK.writeDictKey(LK.write_options(db.gd, db.ld, s), f, sub)
        end
        @test got == "" && rc == LK.WF_SUB
        @test f.kind == LK.WF_DICT_KEY
        @test sub.t == f.dict_av && sub.prec == 1200 && sub.flags == LK.W_KEY
        @test lk_name(lk_answer(ld, f.dict_av)) == key
        @test lk_value(lk_answer(ld, f.dict_av + 1)) == val
    end

    # past the last pair: the closing `}` and 1 (pl-write.c: `if (f->u.dict.n >= f->u.dict.pairs) return Putc('}')`)
    f = level(LK.WF_LEAF, 2)
    sub = LK.wsub(0, 0, 0)
    got, rc = _q8_with_stream() do s
        LK.writeDictKey(LK.write_options(db.gd, db.ld, s), f, sub)
    end
    @test got == "}" && rc == 1

    # writeTermResume, after the tag: `{`, then the first key
    f = level(LK.WF_DICT_TAG, 0)
    sub = LK.wsub(0, 0, 0)
    got, rc = _q8_with_stream() do s
        LK.writeTermResume(LK.write_options(db.gd, db.ld, s), f, sub)
    end
    @test got == "{" && rc == LK.WF_SUB && f.kind == LK.WF_DICT_KEY
    @test lk_name(lk_answer(ld, sub.t)) == :a

    # after a key: `:`, then the value (av+1) at 999 as WF_DICT_VALUE
    f = level(LK.WF_DICT_KEY, 0)
    sub = LK.wsub(0, 0, 0)
    got, rc = _q8_with_stream() do s
        LK.writeTermResume(LK.write_options(db.gd, db.ld, s), f, sub)
    end
    @test got == ":" && rc == LK.WF_SUB && f.kind == LK.WF_DICT_VALUE
    @test sub.t == f.dict_av + 1 && sub.prec == 999 && sub.flags == LK.W_VALUE

    # after a value with a pair left: `,`, then the next key
    f = level(LK.WF_DICT_VALUE, 0)
    sub = LK.wsub(0, 0, 0)
    got, rc = _q8_with_stream() do s
        LK.writeTermResume(LK.write_options(db.gd, db.ld, s), f, sub)
    end
    @test got == "," && rc == LK.WF_SUB && f.n == 1 && f.kind == LK.WF_DICT_KEY
    @test lk_name(lk_answer(ld, sub.t)) == :b

    # after the last value: no comma, the closing `}`
    f = level(LK.WF_DICT_VALUE, 1)
    sub = LK.wsub(0, 0, 0)
    got, rc = _q8_with_stream() do s
        LK.writeTermResume(LK.write_options(db.gd, db.ld, s), f, sub)
    end
    @test got == "}" && rc == 1 && f.n == 2
end
