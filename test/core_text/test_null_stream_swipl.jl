# ORIGINAL: CHEAPROWS rows 1 and 2 — `open_null_stream/1` with `nullFunctions` (pl-file.c:4650-4712) and `flush_output/0`
# (pl-file.c:5538-5556) at swipl-devel 18168e62 (the pin); the upstream files it unlocks are tests/core_text/test_io.pl
# and test_write.pl (open_null_stream/1) and tests/library/test_ansi_term.pl (flush_output/0).
# test/core_text/test_null_stream_swipl.jl — on every term type: each row is a clause `tN(R) :- ...` consulted into a booted database and
# run through the query API (`_rcall`, test/core_lang/rules_common.jl); the expected answers are swipl 10.1.20's own (the same implementations run
# through `swipl`, answers read from its output on 2026-12-09, see evidence/CHEAPROWS/state.md), except where a row says it is the C:
#   * n01-n03, n06: the position of a null stream (`SIO_RECORDPOS`, `Swrite_null` takes every byte): column and line after writes;
#   * n04, n05: `Sseek_null` (SEEK_SET moves, SEEK_END fails with EINVAL, as seek/4's domain_error shows), `seek(S, 0, current, P)`;
#   * n07: `flush_output/1` on a null stream, n08: use after `close/1`, n09: the stream's properties (`SIO_NBUF` -> buffer(false),
#     mode(write), type(text)), n10: reading from the output stream, n14: no `buffer_size/1` (CR1-O2), n11, n13: `write/2` of a non-ASCII text (a column in characters), n12: two calls, two streams.
#   * f01: `flush_output/0` answers `true` (the current output is flushed).
# Mutation-tested by tools/mutants/CHEAPROWS.py.
# UNVERIFIED on the kernel when this file was written (edit-only step): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

# `catch(G, error(F, _), R = F)`
_ns_catch(g::_R, r::_R) = _rf(
    "catch", g, _rf("error", _rv(40), _rv(41)), _rf("=", r, _rv(40))
)

function _ns_clauses()
    S, R, P, L, X = _rv(1), _rv(2), _rv(3), _rv(4), _rv(5)
    open_ = _rf("open_null_stream", S)
    close_ = _rf("close", S)
    pc(c) = _rf("put_char", S, _rs(c))
    lp = _rf("line_position", S, P)
    return Tuple{_R, Union{Nothing, _R}}[
        # n01: two characters on a line: column 2
        (_rf("n01", P), _rconj(open_, pc("a"), pc("b"), lp, close_)),
        # n02: a newline and one more character: line 2, column 1
        (
            _rf("n02", R),
            _rconj(
                open_, pc("\n"), pc("x"), _rf("line_count", S, L), lp,
                _rf("=", R, _rlist(L, P)), close_
            )
        ),
        # n03: format/3 of ab~ncd: line 2, column 2
        (
            _rf("n03", R),
            _rconj(
                open_, _rf("format", S, _rg("ab~ncd"), _rnil()),
                _rf("line_count", S, L), lp, _rf("=", R, _rlist(L, P)), close_
            )
        ),
        # n04: seek from the start moves (Sseek_null, SIO_SEEK_SET returns the offset)
        (_rf("n04", P), _rconj(open_, _rf("seek", S, _rg(5), _rs("bof"), P), close_)),
        # n05: seek from the end fails (Sseek_null: -1), seek/4 raises domain_error(position, 0)
        (
            _rf("n05", R),
            _rconj(
                open_,
                _ns_catch(_rf("seek", S, _rg(0), _rs("eof"), X), R), close_
            )
        ),
        # n06: tab/2
        (_rf("n06", P), _rconj(open_, _rf("tab", S, _rg(4)), lp, close_)),
        # n07: flush_output/1 on it
        (
            _rf("n07", R),
            _rconj(open_, _rf("flush_output", S), _rf("=", R, _rs("flushed")), close_)
        ),
        # n08: a closed null stream is a stream no more
        (
            _rf("n08", R),
            _rconj(
                open_, close_,
                _rf(
                    "catch", _rf("put_char", S, _rs("a")),
                    _rf("error", _rf("existence_error", R, _rv(14)), _rv(15)), _rs("true")
                )
            )
        ),
        # n09: SIO_NBUF, SIO_OUTPUT, SIO_TEXT
        (
            _rf("n09", R),
            _rconj(
                open_, _rf("stream_property", S, _rf("buffer", _rv(6))),
                _rf("stream_property", S, _rf("mode", _rv(7))),
                _rf("stream_property", S, _rf("type", _rv(8))),
                _rf("=", R, _rlist(_rv(6), _rv(7), _rv(8))), close_
            )
        ),
        # n14: SIO_NBUF: no buffer, so no size of one (`buffer(false)` alone is also the answer for a stream without any of the three flags)
        (
            _rf("n14", R),
            _rconj(
                open_,
                _rite(
                    _rf("stream_property", S, _rf("buffer_size", _rv(6))),
                    _rf("=", R, _rv(6)), _rf("=", R, _rs("none"))
                ),
                close_
            )
        ),
        # n10: no input from an output stream
        (
            _rf("n10", R),
            _rconj(
                open_,
                _rf(
                    "catch",
                    _rf("get_char", S, _rv(9)),
                    _rf(
                        "error", _rf("permission_error", _rv(10), _rv(11), _rv(12)), _rv(13)
                    ),
                    _rf("=", R, _rlist(_rv(10), _rv(11)))
                ),
                close_
            )
        ),
        # n11: five characters (é is one) take five columns, ENC_UTF8 counts characters
        (
            _rf("n11", P),
            _rconj(open_, _rf("write", S, _rs("h\u00e9llo")), lp, close_)
        ),
        # n13: a character above 255 is one column: ENC_UTF8 (set by the C after Snew) can write it, ENC_OCTET could not
        (
            _rf("n13", P),
            _rconj(open_, _rf("write", S, _rs("\u0101")), lp, close_)
        ),
        # n12: every call makes a stream of its own
        (
            _rf("n12", R),
            _rconj(
                open_, _rf("open_null_stream", _rv(16)), _rf("\\==", S, _rv(16)),
                _rf("=", R, _rs("distinct")), close_, _rf("close", _rv(16))
            )
        )
    ]
end

# (row, the answer text `_rcall` gives: `write_canonical` of the goal after the answer), swipl 10.1.20's values (see the header)
const _NS_ROWS = [
    ("n01", "n01(2)"),
    ("n02", "n02([2,1])"),
    ("n03", "n03([2,2])"),
    ("n04", "n04(5)"),
    ("n05", "n05(domain_error(position,0))"),
    ("n06", "n06(4)"),
    ("n07", "n07(flushed)"),
    ("n08", "n08(stream)"),
    ("n09", "n09([false,write,text])"),
    ("n10", "n10([read,stream])"),
    ("n11", "n11(5)"),
    ("n12", "n12(distinct)"),
    ("n13", "n13(1)"),
    ("n14", "n14(none)")
]

@testset "open_null_stream/1 and flush_output/0 (pl-file.c nullFunctions, flush_output)" begin
    db = _RDB()
    for (h, b) in _ns_clauses()
        _radd!(db, h, b)
    end

    @testset "open_null_stream/1 rows $id" for (id, want) in _NS_ROWS
        ans = _rcall(db, _rf(id, _rv(1)))
        @test length(ans) == 1
        @test (isempty(ans) ? "" : first(first(ans))) == want
    end

    @testset "flush_output/0: true, one answer, no output stream argument" begin
        @test first.(_rcall(db, _rs("flush_output"))) == ["flush_output"]
    end
end
