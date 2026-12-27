# ORIGINAL: S13BUFRING: the entries of `LD->fli.string_buffers` the text functions take and release (pl-text.c, pl-codelist.c, pl-fli.c).
# test/core_lang/test_s13bufring.jl. Written UNRUN (an edit-only lane): the first run is the queue's.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
# Part 1: how deep each conversion goes. `string_stack_tripwire` N makes the push of entry N print a line; `_BR_ROWS` holds the number
# of lines swipl 10.1.20 prints for N = 1, 2, 3 (measured; asked again when `swipl` is on PATH).
# Part 2, the rows no predicate reaches: read from the C at the pin (18168e62: src/os/pl-text.c:70-160, :896-1150, :1200-1530).
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R_PAYLOAD = Union{Int64, Float64, String, BigInt, Rational{BigInt}}
include(joinpath(@__DIR__, "rules_common.jl"))

const _BR_BIG = "123456789012345678901234567890"
const _BR_LONG = '"' * "abcdefghij"^10 * '"'
"The Prolog text of a string of `n` times the character `c`."
_br_s(c::String, n::Int) = '"' * c^n * '"'

# (name, goal, (lines at depth 1, at depth 2, at depth 3))
const _BR_ROWS = [
    ("small", "atom_length(12345, _)", (0, 0, 0)),
    ("big", "atom_length($(_BR_BIG), _)", (1, 0, 0)),
    ("rat", "atom_length(1r3, _)", (1, 0, 0)),
    ("float", "atom_length(1.5, _)", (0, 0, 0)),
    ("al_long", "atom_length($(_BR_LONG), _)", (0, 0, 0)),
    ("sl_big", "string_length($(_BR_BIG), _)", (1, 0, 0)),
    ("sl_codes", "string_length([0'a, 0'b], _)", (1, 0, 0)),
    ("ac_int", "atom_codes(12, _)", (0, 0, 0)),
    ("ac_big", "atom_codes($(_BR_BIG), _)", (1, 0, 0)),
    ("ac_long", "atom_codes($(_BR_LONG), _)", (1, 0, 0)),
    ("ac_rev", "atom_codes(_, [0'a, 0'b])", (1, 0, 0)),
    ("ac_wide", "atom_codes(_, [0'a, 0x4e00])", (2, 0, 0)),
    ("ac_wide1", "atom_codes(_, [0x4e00, 0'a])", (1, 0, 0)),
    ("sc_codes", "string_codes(_, [0'a, 0'b])", (1, 0, 0)),
    ("sc_wide", "string_codes(_, [0'a, 0x4e00])", (2, 0, 0)),
    ("sc_nil", "string_codes(_, [])", (1, 0, 0)),
    ("sc_partial", "string_codes(_, [0'a|_])", (1, 0, 0)),
    ("sc_partarg", "string_codes(_, [0'a, _])", (1, 0, 0)),
    ("sc_nocode", "string_codes(_, [0'a, b])", (1, 0, 0)),
    ("sc_unbound", "string_codes(_, _)", (0, 0, 0)),
    ("as_l98", "atom_string(_, $(_br_s("a", 98)))", (0, 0, 0)),
    ("as_l99", "atom_string(_, $(_br_s("a", 99)))", (1, 0, 0)),
    ("as_e98", "atom_string(_, $(_br_s("\\u00e9", 98)))", (0, 0, 0)),
    ("as_e99", "atom_string(_, $(_br_s("\\u00e9", 99)))", (1, 0, 0)),
    ("as_w23", "atom_string(_, $(_br_s("\\u4e00", 23)))", (0, 0, 0)),
    ("as_w24", "atom_string(_, $(_br_s("\\u4e00", 24)))", (1, 0, 0)),
    ("up_long", "string_upper($(_BR_LONG), _)", (1, 0, 0)),
    ("up_atom", "upcase_atom(abc, _)", (0, 0, 0)),
    ("ts_list", "text_to_string([0'a, 0'b], _)", (1, 0, 0)),
    ("ts_wide", "text_to_string([0'a, 0x4e00], _)", (2, 0, 0)),
    ("ca_atoms", "atom_concat(a, b, _)", (0, 0, 0)),
    ("ca_bigs", "atom_concat($(_BR_BIG), $(_BR_BIG), _)", (1, 1, 0)),
    ("cs_long", "string_concat($(_BR_LONG), $(_BR_LONG), _)", (1, 1, 0)),
    ("li_atoms", "atomic_list_concat([a, 1, \"x\"], _)", (0, 0, 0)),
    ("li_bigs", "atomic_list_concat([$(_BR_BIG), $(_BR_BIG)], _)", (2, 0, 0)),
    (
        "li_long",
        "atomic_list_concat([$(_BR_LONG), $(_BR_LONG), $(_BR_LONG)], _)",
        (3, 0, 0)
    ),
    ("li_sepbig", "atomic_list_concat([a, b], $(_BR_BIG), _)", (1, 0, 0)),
    ("li_split", "atomic_list_concat(_, ',', 'a,b')", (0, 0, 0)),
    ("sub_long", "sub_string($(_BR_LONG), 0, 1, _, _)", (0, 0, 0)),
    ("sub_big", "sub_atom($(_BR_BIG), 0, 1, _, _)", (1, 0, 0)),
    ("ns_long", "number_string(_, $(_BR_LONG))", (1, 0, 0)),
    ("split", "split_string(\"a b\", \" \", \"\", _)", (0, 0, 0)),
    ("split_long", "split_string($(_BR_LONG), \" \", \"\", _)", (1, 0, 0)),
    ("op_long", "(open_string($(_BR_LONG), X), close(X))", (1, 0, 0)),
    ("dm_ss", "sub_string(\"\\u4e00abc\", 1, 2, _, _)", (1, 0, 0)),
    ("dm_ss_wide", "sub_string(\"ab\\u4e00c\", 1, 2, _, _)", (0, 0, 0)),
    ("dm_sa", "sub_atom('\\u4e00abc', 1, 2, _, _)", (1, 0, 0)),
    ("dm_sa1", "sub_atom('\\u4e00abc', 1, 1, _, _)", (0, 0, 0)),
    ("dm_ss1", "sub_string(\"\\u4e00abc\", 1, 1, _, _)", (1, 0, 0)),
    ("dm_split", "split_string(\"\\u4e00,ab\", \",\", \"\", _)", (1, 0, 0)),
    ("dm_split3", "split_string(\"ab,\\u4e00,cd,ef\", \",\", \"\", _)", (3, 0, 0)),
    ("dm_alc", "atomic_list_concat(_, ',', '\\u4e00,ab')", (1, 0, 0)),
    ("dm_cat", "atom_concat(_, ab, '\\u4e00ab')", (0, 0, 0)),
    ("dm_nd", "forall(atom_concat(_, _, '\\u4e00ab'), true)", (3, 0, 0)),
    ("dm_lsplit", "forall(sub_atom('\\u4e00ab', _, 2, 0, _), true)", (1, 0, 0)),
    ("cc_list", "char_code(_, 0'a)", (0, 0, 0)),
    ("nc", "number_codes(_, \"12\")", (0, 0, 0)),
    ("ncl", "number_codes(_, [0'1, 0'2])", (1, 0, 0)),
    ("acl", "atom_chars(_, ['1', '2'])", (1, 0, 0)),
    ("tl", "atom_length([a,b], _)", (1, 0, 0)),
    ("sc", "string_code(1, [0'a, 0'b], _)", (1, 0, 0))
]

"The program of the rows: `t_NAME/0` runs a goal and leaves nothing behind."
_br_program() = join(
    (
    "t_$name :- ( catch(($goal), _, true) -> true ; true ).\n" for
    (name, goal, _) in _BR_ROWS
)
)

_br_count(text) = count("String stack reached tripwire at", text)

"Everything `f()` writes to stderr, read back from a file."
function _br_stderr(f)::String
    path, io = mktemp()
    close(io)
    Base.redirect_stdio(f; stderr=path)
    text = read(path, String)
    rm(path)
    return text
end

"The first answer of `name/0`, no text made of it; true if there is one."
function _br_run(db::_RDB, name::Symbol)::Bool
    gd, ld = db.gd, db.ld
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, 0)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS,
        _rproc(db, _rs(name)), args
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_cut_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

@testset "the depth of the string buffers per conversion (swipl's tripwire)" begin
    db = _RDB()
    mktempdir() do dir
        file = joinpath(dir, "s13bufring.pl")
        write(file, _br_program())
        @test LK.load_file!(db.gd, db.ld, file)[1] === :ok
    end
    stack = db.ld.fli.string_buffers
    base = stack.top
    for (name, _, hits) in _BR_ROWS
        ours = map((1, 2, 3)) do n
            stack.tripwire = base + n
            text = _br_stderr(() -> (@test _br_run(db, Symbol("t_", name))))
            stack.tripwire = 0
            return _br_count(text)
        end
        @test (name, ours) == (name, hits)
        @test (name, stack.top) == (name, base)             # every entry went with its mark or its frame
    end
end

@testset "swipl's own counts" begin
    if _R_SWIPL
        text = mktempdir() do dir
            file = joinpath(dir, "s13bufring.pl")
            names = join(("t_$name" for (name, _, _) in _BR_ROWS), ", ")
            write(
                file,
                _br_program(),
                "w(N) :- set_prolog_flag(string_stack_tripwire, N), set_prolog_flag(string_stack_tripwire, N).\n",
                "r(P, N) :- w(1000), format(user_error, \"@~w ~w~n\", [P, N]), w(N), call(P), w(1000).\n",
                # each goal once before it is measured: an autoloaded predicate reads its library then
                "main :- forall(member(P, [$names]), (call(P), forall(member(N, [1, 2, 3]), r(P, N)))).\n"
            )
            err = joinpath(dir, "err.txt")
            run(
                pipeline(
                    ignorestatus(`swipl -q -f none -F none -g main -t halt $file`);
                    stdin=devnull, stdout=devnull, stderr=err
                )
            )
            read(err, String)
        end
        got = Dict{Tuple{String, Int}, Int}()
        for part in split(text, r"^@"m)[2:end]
            name, n = split(first(split(part, '\n')))
            got[(String(name)[3:end], parse(Int, n))] = _br_count(part)
        end
        @test length(got) == 3 * length(_BR_ROWS)
        for (name, _, hits) in _BR_ROWS
            @test (name, map(n -> get(got, (name, n), -1), (1, 2, 3))) == (name, hits)
        end
    else
        @test !_R_SWIPL_REQUIRED
    end
end

_br_atom(ld, s) = (t=LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, _rs(s)); t)
_br_big(ld) = (t=LK.PL_new_term_ref(ld); LK.PL_unify_atomic(ld, t, _rg(big(10)^30)); t)
"An `ENC_WCHAR` text of the code points `cs`, not canonical, stored as `storage`."
_br_wide(cs, storage) = LK.PL_chars_t(
    Vector{UInt8}(reinterpret(UInt8, UInt32.(cs))), length(cs), LK.ENC_WCHAR, false,
    storage
)

@testset "PL_save_text: who owns the bytes, and which class takes an entry (pl-text.c:88)" begin
    ld = _RDB_unbooted().ld
    stack = ld.fli.string_buffers
    # an atom's text: BUF_MALLOC gives the caller bytes of its own, a write to them does not reach the atom
    a = _br_atom(ld, "hello")
    text = LK.PL_get_text(ld, a, LK.CVT_ATOM)
    @test text.storage == LK.PL_CHARS_HEAP && stack.top == 0
    before = text.text
    @test LK.PL_save_text(ld, text, LK.BUF_MALLOC)
    @test text.storage == LK.PL_CHARS_MALLOC && text.text !== before && text.text == before
    text.text[1] = UInt8('j')
    @test String(copy(LK.PL_get_text(ld, a, LK.CVT_ATOM).text)) == "hello"
    @test stack.top == 0
    # malloced already: BUF_MALLOC leaves it, without the flag it goes to a string buffer
    mine = text.text
    @test LK.PL_save_text(ld, text, LK.BUF_MALLOC) && text.text === mine && stack.top == 0
    @test LK.PL_save_text(ld, text, 0) && text.storage == LK.PL_CHARS_STACK &&
        stack.top == 1
    @test LK.PL_save_text(ld, text, 0) && stack.top == 1    # in a string buffer already
    # a heap text stays where it is, a local one moves
    heap = LK.PL_get_text(ld, a, LK.CVT_ATOM)
    @test LK.PL_save_text(ld, heap, 0) && heap.storage == LK.PL_CHARS_HEAP && stack.top == 1
    i = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, i, 12)
    small = LK.PL_get_text(ld, i, LK.CVT_INTEGER)
    @test small.storage == LK.PL_CHARS_LOCAL && stack.top == 1
    @test LK.PL_save_text(ld, small, 0) && small.storage == LK.PL_CHARS_STACK &&
        stack.top == 2
end

@testset "PL_get_nchars: BUF_MALLOC gives the entries back, else they wait for the caller's mark (pl-fli.c:2184)" begin
    ld = _RDB_unbooted().ld
    stack = ld.fli.string_buffers
    b = _br_big(ld)
    digits = codeunits(string(big(10)^30))
    mark = LK.PL_STRINGS_MARK(ld)
    @test LK.PL_get_nchars(ld, b, LK.CVT_INTEGER | UInt32(LK.BUF_MALLOC))[2] == digits
    @test stack.top == mark
    @test LK.PL_get_nchars(ld, b, LK.CVT_INTEGER | UInt32(LK.BUF_MALLOC) | LK.REP_UTF8)[2] ==
        digits
    @test stack.top == mark
    kept = LK.PL_get_nchars(ld, b, LK.CVT_INTEGER)[2]
    @test stack.top == mark + 1                             # the digits (PL_get_text)
    LK.PL_get_nchars(ld, b, LK.CVT_INTEGER | LK.REP_UTF8)
    @test stack.top == mark + 3                             # the digits, then the recoded text (PL_mb_text)
    LK.PL_STRINGS_RELEASE(ld, mark)
    @test stack.top == mark
    # the difference src/os/pl-buffer.jl names: a text stays readable when its entry is gone and taken again
    LK.addMultipleBuffer!(LK.findBuffer(ld, LK.BUF_STACK), fill(0x7a, 40))
    @test kept == digits
    # PL_STRINGS_MARK_IF_MALLOC makes a mark for BUF_MALLOC only
    LK.PL_STRINGS_RELEASE(ld, mark)
    LK.findBuffer(ld, LK.BUF_STACK)
    @test LK.PL_STRINGS_MARK_IF_MALLOC(ld, LK.BUF_MALLOC) == 1
    none = LK.PL_STRINGS_MARK_IF_MALLOC(ld, 0)
    LK.PL_STRINGS_RELEASE_IF_MALLOC(ld, none)
    @test stack.top == 1
end

@testset "the demotion of a wide text: which class takes an entry (pl-text.c:949, :1200)" begin
    ld = _RDB_unbooted().ld
    stack = ld.fli.string_buffers
    for (storage, class, taken) in (
        (LK.PL_CHARS_HEAP, LK.PL_CHARS_STACK, 1),
        (LK.PL_CHARS_PROLOG_STACK, LK.PL_CHARS_STACK, 1),
        (LK.PL_CHARS_LOCAL, LK.PL_CHARS_LOCAL, 0),
        (LK.PL_CHARS_MALLOC, LK.PL_CHARS_MALLOC, 0)
    )
        mark = LK.PL_STRINGS_MARK(ld)
        t = _br_wide([0x61, 0xe9], storage)
        @test LK.PL_canonicalise_text(t, ld) == 1
        @test (t.encoding, t.text, t.storage) == (LK.ENC_ISO_LATIN_1, [0x61, 0xe9], class)
        @test stack.top == mark + taken
        LK.PL_STRINGS_RELEASE(ld, mark)
    end
    # a text that stays wide takes none, nor does the form with no engine
    w = _br_wide([0x61, 0x4e00], LK.PL_CHARS_HEAP)
    @test LK.PL_canonicalise_text(w, ld) == 1 && w.encoding === LK.ENC_WCHAR &&
        w.storage == LK.PL_CHARS_HEAP
    @test LK.PL_canonicalise_text(_br_wide([0x61], LK.PL_CHARS_HEAP)) == 1
    @test stack.top == 0
    # PL_mb_text to ISO Latin-1: its own entry stays, PL_demote_text's goes back when a character is above 0xff
    @test !LK.PL_mb_text(ld, _br_wide([0x61, 0x4e00], LK.PL_CHARS_HEAP), LK.REP_ISO_LATIN_1)
    @test stack.top == 1
    @test LK.PL_mb_text(ld, _br_wide([0x61, 0xe9], LK.PL_CHARS_HEAP), LK.REP_ISO_LATIN_1)
    @test stack.top == 3
    LK.PL_STRINGS_RELEASE(ld, 0)
    @test LK.PL_mb_text(
        ld, LK.PL_chars_t([0xe9], 1, LK.ENC_ISO_LATIN_1, true), LK.REP_ISO_LATIN_1
    )
    @test stack.top == 0                                    # nothing to recode
end

"The formal of the pending exception, cleared; `nothing` when there is none."
function _br_formal(ld)::Union{Nothing, String}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    ok = LK.PL_get_arg(ld, 1, ex, formal)
    arg = LK.PL_new_term_ref(ld)
    ok = ok && LK.PL_get_arg(ld, 1, formal, arg)
    a = ok ? LK.PL_get_atom(ld, arg) : nothing
    f = ok ? LK.PL_get_name_arity(ld, formal) : nothing
    LK.PL_clear_exception(ld)
    return (a === nothing || f === nothing) ? "?" : "$(sym_text(f[1]))($(sym_text(a)))"
end

@testset "textToAtom raises the error of a text that cannot be canonicalised (pl-text.c:471)" begin
    ld = _RDB_unbooted().ld
    stack = ld.fli.string_buffers
    bad = UInt32[0x61, 0xd800]
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_new_atom_wchars(ld, 2, bad) === nothing
    @test _br_formal(ld) == "representation_error(code_point)"
    @test !LK.PL_unify_wchars(ld, t, LK.PL_ATOM, 2, bad)
    @test _br_formal(ld) == "representation_error(code_point)"
    @test !LK.PL_unify_wchars(ld, t, LK.PL_STRING, 2, bad)
    @test _br_formal(ld) == "representation_error(code_point)"
    @test LK.textToAtom(ld.atoms, _br_wide(bad, LK.PL_CHARS_HEAP), ld) == 0
    @test _br_formal(ld) == "representation_error(code_point)"
    # with no engine there is nowhere to raise it
    @test LK.textToAtom(ld.atoms, _br_wide(bad, LK.PL_CHARS_HEAP)) == 0
    @test _br_formal(ld) === nothing
    # a good text: the atom, the entry of the demotion given back
    @test lk_eq(LK.textToAtom(ld, _br_wide([0x61, 0xe9], LK.PL_CHARS_HEAP)), _rs("a\u00e9"))
    @test LK.textToString(ld, _br_wide([0x61, 0xe9], LK.PL_CHARS_HEAP)) !== nothing
    @test LK.textToAtom(ld.atoms, _br_wide([0x61, 0xe9], LK.PL_CHARS_HEAP), ld) != 0
    @test lk_eq(
        LK.PL_get_text_as_atom(ld, _br_big(ld), LK.CVT_INTEGER), _rs(string(big(10)^30))
    )
    @test stack.top == 0
end

@testset "PL_cvt_i_string, PL_cvt_i_codes, PL_cvt_o_string, PL_cvt_o_codes use PL_cvt_set_encoding's encoding (pl-fli.c:1347-1402)" begin
    ld = _RDB_unbooted().ld
    a = _br_atom(ld, "a\u00e9")
    latin = String(UInt8[0x61, 0xe9])
    saved = LK.PL_cvt_encoding()
    try
        @test LK.PL_cvt_set_encoding(LK.REP_ISO_LATIN_1)
        @test LK.PL_cvt_i_string(ld, a) == [0x61, 0xe9]
        l = LK.PL_new_term_ref(ld)
        @test LK.PL_cvt_o_codes(ld, latin, l)
        @test LK.PL_cvt_i_codes(ld, l) == [0x61, 0xe9]
        @test LK.PL_cvt_o_string(ld, latin, a)              # the same atom
        @test LK.PL_cvt_i_string(ld, _br_atom(ld, "\u4e00")) === nothing
        @test _br_formal(ld) == "representation_error(encoding)"
        @test LK.PL_cvt_set_encoding(LK.REP_UTF8)
        @test LK.PL_cvt_i_string(ld, a) == codeunits("a\u00e9")
        @test LK.PL_cvt_i_codes(ld, l) == codeunits("a\u00e9")
    finally
        LK.PL_cvt_set_encoding(saved)
    end
end
