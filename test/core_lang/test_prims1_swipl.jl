# ORIGINAL: PRIMS1 — eight names of pl-prims.c (src/pl-prims.jl): `initvisited`, `empty_visited`, `visited`, `initCyclic`, `ph_visited`,
# `PL_is_ground`, `PL_is_acyclic`, `append_text_to_buffer`. The five that wrap walks the kernel already has answer what the walk answers; the two
# set-up names have nothing to set; the buffer append is tested against a second route to the same text (`PL_concat_text`). None is a Prolog
# predicate, so swipl is not consulted: the expected values are hand values, each with the line of pl-prims.c (swipl-devel 18168e629eab) it follows.
# test/core_lang/test_prims1_swipl.jl — on every term type:
#   * PL_is_ground (pl-prims.c:897) agrees with `ground_cells(...) == 0` on atoms, ground and open compounds, a shared sub-term, a cyclic ground
#     term; after every call no functor cell is marked and the visited stack is empty;
#   * PL_is_acyclic (pl-prims.c:1212): true on acyclic terms (a shared sub-term too), false on a cyclic one; no mark left;
#   * visited (pl-prims.c:150) / ph_visited (pl-prims.c:847): the first call on a compound answers false and marks it, the second true;
#     `unvisit_cells` clears it; `ph_visited` unmark undoes `ph_visited` mark; `empty_visited` (pl-prims.c:130) tells the stack;
#   * initvisited (pl-prims.c:122) / initCyclic (pl-prims.c:190): answer `nothing`, leave the stacks and heights as they were;
#   * append_text_to_buffer (pl-prims.c:4938): the four encoding pairs, the promotion of the buffer (also by an EMPTY wide text, as the C
#     branch is taken on the encoding), checked against the code points `PL_concat_text` gives for the same pieces;
#   * every name carries its marker line; MUST-FAIL ARMS: the open compound is not ground, the cyclic one not acyclic, a latin-1 append to a
#     latin-1 buffer does NOT widen it.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put (one variable map); `(ld, t)`. Value `i` is in slot `t + i`: the location `-(t + i)`,
the term reference `t + i - 1` (`valTermRef(t)` is slot `t + 1`, pl-fli.c)."
function _p1_engine(vs::Vector{_R})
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

"Functor cells carrying a walk mark, side-vector entries set, cells left on the visited stack: all three zero."
function _p1_clean(ld)
    marked = count(
        p ->
            LK.isFunctor(ld.gstack[p]) &&
            (ld.gstack[p] & (LK.MARK_MASK | LK.FIRST_MASK)) != 0, 1:(ld.gTop)
    )
    return marked == 0 && !any(ld.tv_seen) && isempty(ld.cycle_vstack)
end

"The heights an engine holds (global top, local top, trail top, argument stack) as a tuple."
_p1_heights(ld) = (ld.gTop, ld.lTop, length(ld.trail), ld.aTop)

@testset "PRIMS1 PL_is_ground" begin
    X, Y = _rv(1), _rv(2)
    s = _rf("s", _rg(Int64(1)))
    ld, t = _p1_engine(
        _R[_rs("a"), _rf("f", _rs("a"), _rf("g", _rg(Int64(1)))), _rf("f", X),
            _rf("f", _rs("a"), _rf("f", _rs("b"), Y)), _rints(1:1000),
            _rf("d", s, s, _rf("e", s, s)), X, _rf("f", X, Y)]
    )
    want = (true, true, false, false, true, true, false, false)
    for (i, w) in enumerate(want)
        @test LK.PL_is_ground(ld, t + i - 1) == w
        @test LK.PL_is_ground(ld, t + i - 1) == (LK.ground_cells(ld, -(t + i)) == 0)
        @test _p1_clean(ld)
    end
    # a cyclic term is ground when it holds no variable (pl-prims.c:897 reads `ground(...) == NULL`)
    ld, t = _p1_engine(_R[_rv(1), _rf("f", _rv(1)), _rv(2), _rf("f", _rv(2), _rv(3))])
    @test LK.do_unify_cells(ld, -(t + 1), -(t + 2)) == LK.BOOLEX_TRUE
    @test LK.do_unify_cells(ld, -(t + 3), -(t + 4)) == LK.BOOLEX_TRUE
    @test LK.PL_is_ground(ld, t + 0)
    @test !LK.PL_is_ground(ld, t + 2)
    @test _p1_clean(ld)
end

@testset "PRIMS1 PL_is_acyclic" begin
    s = _rf("s", _rg(Int64(1)))
    ld, t = _p1_engine(
        _R[_rs("a"), _rf("f", _rs("a"), _rs("b")), _rints(1:1000), _rf("d", s, s, s),
            _rv(7), _rv(1), _rf("f", _rv(1)), _rv(2), _rcons(_rs("a"), _rv(2))]
    )
    for i in 1:5
        @test LK.PL_is_acyclic(ld, t + i - 1)
        @test _p1_clean(ld)
    end
    @test LK.do_unify_cells(ld, -(t + 6), -(t + 7)) == LK.BOOLEX_TRUE
    @test LK.do_unify_cells(ld, -(t + 8), -(t + 9)) == LK.BOOLEX_TRUE
    @test !LK.PL_is_acyclic(ld, t + 5)                      # X = f(X)
    @test !LK.PL_is_acyclic(ld, t + 7)                      # L = [a|L]
    @test !LK.PL_is_acyclic(ld, t + 8)
    for i in 1:9
        @test LK.PL_is_acyclic(ld, t + i - 1) == LK.is_acyclic_cells(ld, -(t + i))
    end
    @test _p1_clean(ld)
end

@testset "PRIMS1 visited, ph_visited, empty_visited" begin
    ld, t = _p1_engine(_R[_rf("f", _rs("a")), _rf("g", _rs("b"), _rs("c"))])
    c1 = LK.valPtr(LK._deref_loc(ld, -(t + 1))[2])          # the functor cell of f(a)
    c2 = LK.valPtr(LK._deref_loc(ld, -(t + 2))[2])          # that of g(b, c)
    @test c1 != c2
    @test LK.empty_visited(ld)
    @test !LK.visited(ld, c1)                               # not yet visited: marks it (pl-prims.c:150)
    @test (ld.gstack[c1] & LK.MARK_MASK) != 0
    @test !LK.empty_visited(ld)                             # pl-prims.c:130: the stack holds it
    @test LK.visited(ld, c1)                                # visited now
    @test !LK.visited(ld, c2)
    @test length(ld.cycle_vstack) == 2
    LK.unvisit_cells(ld)
    @test LK.empty_visited(ld) && _p1_clean(ld)
    @test !LK.visited(ld, c1)                               # after the unvisit it is a fresh cell again
    LK.unvisit_cells(ld)
    @test _p1_clean(ld)
    # ph_visited: the marking phase, then the unmarking one on the same cell (pl-prims.c:847, ph_visitedWord)
    @test !LK.ph_visited(ld, c2, true)
    @test (ld.gstack[c2] & LK.MARK_MASK) != 0
    @test LK.ph_visited(ld, c2, true)
    @test !LK.ph_visited(ld, c2, false)
    @test (ld.gstack[c2] & LK.MARK_MASK) == 0
    @test LK.ph_visited(ld, c2, false)
    @test LK.empty_visited(ld) && _p1_clean(ld)             # the phase functions use no stack
    # the same answers as the walks' own function, over the same four-call sequence (the answers depend on the mark)
    seq(f) = (f(ld, c1, true), f(ld, c1, true), f(ld, c1, false), f(ld, c1, false))
    @test seq(LK.ph_visited) == (false, true, false, true)
    @test seq(LK.ph_visited_cells) == (false, true, false, true)
    @test _p1_clean(ld)
end

@testset "PRIMS1 initvisited, initCyclic" begin
    ld, t = _p1_engine(_R[_rf("f", _rs("a"))])
    h0 = _p1_heights(ld)
    @test LK.initvisited(ld) === nothing
    @test LK.initCyclic(ld) === nothing
    @test _p1_heights(ld) == h0
    @test isempty(ld.cycle_vstack) && isempty(ld.cycle_cells)
    # MUST-FAIL ARM: a function that does work does not answer `nothing`
    @test LK.PL_is_ground(ld, t + 0) !== nothing
end

"The code points of a buffer in `enc`: its bytes (ISO Latin-1) or its native 4-byte words."
_p1_codes(b::Vector{UInt8}, enc) =
    enc === LK.ENC_ISO_LATIN_1 ? UInt32.(b) : Vector{UInt32}(reinterpret(UInt32, b))
"The code points of a canonical text, through `text_get_char` (the other route to a text's characters)."
_p1_text_codes(t) = UInt32[LK.text_get_char(t, i) for i in 0:(t.length - 1)]
"A canonical ISO Latin-1 text of the code points `cs` (each below 256)."
_p1_latin(cs) = LK.PL_chars_t(UInt8.(cs), length(cs), LK.ENC_ISO_LATIN_1, true)
"A canonical wide text of the code points `cs`."
_p1_wide(cs) = LK.PL_chars_t(
    Vector{UInt8}(reinterpret(UInt8, UInt32.(cs))), length(cs), LK.ENC_WCHAR, true
)

@testset "PRIMS1 append_text_to_buffer" begin
    # latin buffer, latin texts: bytes, no widening (pl-prims.c:4939-4944)
    b = UInt8[]
    enc = Ref(LK.ENC_ISO_LATIN_1)
    LK.append_text_to_buffer(b, _p1_latin(UInt32[0x61, 0x62]), enc)
    LK.append_text_to_buffer(b, _p1_latin(UInt32[0xe9]), enc)
    @test b == UInt8[0x61, 0x62, 0xe9]
    @test enc[] === LK.ENC_ISO_LATIN_1                      # MUST-FAIL ARM: not widened
    # an empty latin text updates nothing
    LK.append_text_to_buffer(b, _p1_latin(UInt32[]), enc)
    @test b == UInt8[0x61, 0x62, 0xe9] && enc[] === LK.ENC_ISO_LATIN_1
    # a wide text on a latin buffer: the buffer is promoted (pl-prims.c:4954-4973), then the text is added
    LK.append_text_to_buffer(b, _p1_wide(UInt32[0x20ac, 0x1f600]), enc)
    @test enc[] === LK.ENC_WCHAR
    @test _p1_codes(b, enc[]) == UInt32[0x61, 0x62, 0xe9, 0x20ac, 0x1f600]
    @test length(b) == 5 * 4
    # a latin text on the wide buffer: each byte widened (pl-prims.c:4945-4953)
    LK.append_text_to_buffer(b, _p1_latin(UInt32[0x78, 0xff]), enc)
    @test enc[] === LK.ENC_WCHAR
    @test _p1_codes(b, enc[]) == UInt32[0x61, 0x62, 0xe9, 0x20ac, 0x1f600, 0x78, 0xff]
    # a wide text on the wide buffer: appended as it is (pl-prims.c:4939-4944)
    LK.append_text_to_buffer(b, _p1_wide(UInt32[0x263a]), enc)
    all_codes = UInt32[0x61, 0x62, 0xe9, 0x20ac, 0x1f600, 0x78, 0xff, 0x263a]
    @test _p1_codes(b, enc[]) == all_codes
    # the second route: the same pieces through PL_concat_text give the same code points
    pieces = LK.PL_chars_t[
        _p1_latin(UInt32[0x61, 0x62]),
        _p1_latin(UInt32[0xe9]),
        _p1_wide(UInt32[0x20ac, 0x1f600]),
        _p1_latin(UInt32[0x78, 0xff]),
        _p1_wide(UInt32[0x263a])
    ]
    @test _p1_codes(b, enc[]) == _p1_text_codes(LK.PL_concat_text(pieces))
    @test !isempty(_p1_codes(b, enc[]))
    # an EMPTY wide text on a latin buffer still takes the promotion branch (the test is on the encodings)
    b2 = UInt8[0x41, 0x42]
    enc2 = Ref(LK.ENC_ISO_LATIN_1)
    LK.append_text_to_buffer(b2, _p1_wide(UInt32[]), enc2)
    @test enc2[] === LK.ENC_WCHAR
    @test _p1_codes(b2, enc2[]) == UInt32[0x41, 0x42]
    # a wide text on an EMPTY latin buffer: promoted, nothing to widen
    b3 = UInt8[]
    enc3 = Ref(LK.ENC_ISO_LATIN_1)
    LK.append_text_to_buffer(b3, _p1_wide(UInt32[0x20ac]), enc3)
    @test enc3[] === LK.ENC_WCHAR && _p1_codes(b3, enc3[]) == UInt32[0x20ac]
    # only canonical texts reach the function, as upstream's (UTF-8 never is canonical): the guard refuses the rest
    utf8 = LK.PL_chars_t(UInt8[0x61], 1, LK.ENC_UTF8, false)
    @test_throws AssertionError LK.append_text_to_buffer(
        UInt8[], utf8, Ref(LK.ENC_ISO_LATIN_1)
    )
end

@testset "PRIMS1 every name has its marker" begin
    src = read(joinpath(dirname(pathof(LK)), "pl-prims.jl"), String)
    names = (
        "initvisited", "empty_visited", "visited", "initCyclic", "ph_visited",
        "PL_is_ground", "PL_is_acyclic", "append_text_to_buffer"
    )
    @test length(unique(names)) == 8
    for n in names
        @test occursin("# PORT: pl-prims.c $(n)\n", src)
    end
    @test !occursin("# PORT: pl-prims.c nothing_of_the_sort\n", src)   # MUST-FAIL ARM: the match is on the whole name
end
