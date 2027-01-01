# ORIGINAL: unit tests of the local stack's primitives (V3), and a live check of its layout against swipl; upstream exercises them only through its VM.
# test/core_lang/test_local_stack.jl — the local stack as V3 builds it (src/pl-incl.jl § the local
# stack, src/pl-wam.jl, src/pl-fli.jl, src/pl-gc.jl, src/pl-setup.jl): one position space of
# swipl's own positions; frame, choice-point and foreign-frame records in pools; the record
# discipline (decision 3 and the user's refinements of 2026-10-05). TERM-GENERIC.
#   * POSITIONS ARE SWIPL'S: a callee's frame lies `8 + variables` above its caller's, and a
#     non-deterministic callee's choice point `8 + variables` above the callee's frame, where the
#     variables are the KERNEL's compiled `clause.variables`. swipl 10.1.16's numbers, read with
#     `prolog_current_frame/1` and `prolog_current_choice/1` as DIFFERENCES (swipl's base holds its
#     own toplevel frames), are pinned here and compared live where swipl runs;
#   * `newChoice`, foreign frames, term references, `copyFrameArguments`, the frame flags, growth;
#   * every lowering of `lTop` drops the records at or above it, and a dropped record stays readable
#     until a push reuses it; a frame being filled above `lTop` is never dropped (asserted); a
#     missed drop is caught at the next push; a reused choice point carries nothing over;
#   * warm, the primitives allocate nothing: growth is the only allocating path (reference type).
# Instruction-level behaviour — an exit popping to its frame, last-call reuse, backtracking, queries
# — is V4a's (port_inventory row V3).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "alloc_pin.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
include(joinpath(@__DIR__, "overflow_ctx_common.jl"))
const _L = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
"The database the clauses of this file are compiled in (its global data)."
const _LGD = LK.PL_global_data{_L}()
const _LLD = LK.PL_local_data{_L}(_LGD)          # the compiler reads its flags
_ls(n) = lk_sym(_L, Symbol(n))
_lf(f, xs::_L...) = mk_expr(_L, _L[_ls(f); collect(_L, xs)])
_lv(k::Integer) = mk_var(_L, UInt64(k))
_lconj(a::_L, bs::_L...) = isempty(bs) ? a : _lf(",", a, _lconj(bs...))

"Clause `head :- body` compiled in this file's database."
function _lclause(head::_L, body::Union{Nothing, _L})::LK.Clause{_L}
    user = LK.MODULE_user(_LGD)
    name, ar = kind(head) === SYM ? (head, 0) : (child(head, 1), nchildren(head) - 1)
    proc = LK.lookupProcedure(name, ar, user)
    return LK.compileClause(_LGD, _LLD, head, body, proc, user)
end

"Whether the global cell at `p` is live (at most `gTop`) and bound."
_lbound(ld, p::Int)::Bool = p <= ld.gTop && ld.gstack[p] != LK.word(0)

"Prolog text of a term built here: variables `V<key>`, symbols by name, `','/2` as written."
function _ltext(t::_L)::String
    kind(t) === VAR && return "V$(var_key(t))"
    kind(t) === GND && return string(lk_value(t))
    kind(t) === SYM && return (s=String(lk_name(t)); s == "," ? "','" : s)
    args = join((_ltext(child(t, i)) for i in 2:nchildren(t)), ", ")
    return "$(_ltext(child(t, 1)))($args)"
end
_ltext(h::_L, b::_L)::String = "$(_ltext(h)) :- $(_ltext(b))."

"Whether `f()` fails the assertion whose message contains `needle` — that guard, not another."
function _lasserts(f, needle::String)::Bool
    try
        f()
    catch e
        return e isa AssertionError && occursin(needle, e.msg)
    end
    return false
end

# ── the cases: swipl 10.1.16's position differences, probed (and re-read live below) ─────────────
const F0, F1, A, B, C, D, F, Ch, X, Y, Z, W = (_lv(k) for k in 1:12)
const X1, X2, X3, X4, X5, X6 = (_lv(k) for k in 21:26)
_lcur(v) = _lf("prolog_current_frame", v)
_lcho(v) = _lf("prolog_current_choice", v)
const _LZ, _LV = _ls("z"), () -> _lv(1000 + rand(1:(10 ^ 6)))   # `_LV()`: a void, met once

"(caller name, caller clause, swipl's `F1 - F0`): the callee `q(F1)`'s frame above the caller's."
const _L_FRAMES = [
    ("p1", _lf("p1", F0, F1), _lconj(_lcur(F0), _lf("q", F1), _LZ), 10),
    ("p2", _lf("p2", F0, F1, A),
        _lconj(
            _lcur(F0),
            _lf("g", A, B, C),
            _lf("g", C, D, _LV()),
            _lf("q", F1),
            _lf("z", B, D)
        ),
        14),
    ("p3", _lf("p3", F0, F1),
        _lconj(_lcur(F0), _lf("g", _LV(), _LV(), _LV()), _lf("q", F1), _LZ),
        10),
    ("p4", _lf("p4", F0, F1, A, B, C, D),
        _lconj(_lcur(F0), _lf("q", F1), _lf("z", A, B), _lf("z", C, D)), 14),
    ("p5", _lf("p5", F0, F1),
        _lconj(_lcur(F0), _lf("g", X1, X2, X3), _lf("g", X4, X5, X6), _lf("g", X1, X2, X3),
            _lf("g", X4, X5, X6), _lf("q", F1), _LZ), 16),
    ("p6", _lf("p6", F0, F1, _lf("f", A, B)),
        _lconj(_lcur(F0), _lf("g", A, B, _lf("h", C, D)), _lf("q", F1), _lf("z", C, D)), 15
    )
]

"(caller name, caller clause, the callee's FIRST clause, swipl's `C - F`): its choice point above the caller's frame."
const _L_CHOICES = [
    ("c1", _lf("c1", F, Ch), _lconj(_lcur(F), _lf("m1", X), _lcho(Ch), _lf("z", X)),
        (_lf("m1", lk_gnd(_L, 1)), nothing), 20),
    ("c2", _lf("c2", F, Ch, A),
        _lconj(_lcur(F), _lf("g", A, B, _LV()), _lf("m2", B, Y), _lcho(Ch), _lf("z", Y)),
        (_lf("m2", X, Y), _lconj(_lf("g", X, Z, W), _lf("g", Z, Y, W))), 25),
    ("c3", _lf("c3", F, Ch),
        _lconj(_lcur(F), _lf("m3", X, Y, Z), _lcho(Ch), _lf("z", X), _lf("z", Y, Z)),
        (_lf("m3", _ls("a"), _ls("b"), _ls("c")), nothing), 24)
]

"The callee's frame above the caller's, by the primitives: the caller's clause selected, then a call."
function _l_frame_diff(caller::LK.Clause{_L})::Int
    ld = LK.PL_local_data{_L}(_LGD)
    fr = LK.pushFrame!(ld, ld.lTop)                         # the caller's frame (normal_call)
    base = ld.frames[fr].base
    ld.lTop = LK.argFrameP(base, Int(caller.variables))     # TRUST_CLAUSE (vmi:159)
    nfr = LK.pushFrame!(ld, ld.lTop)                        # NFR = lTop (I_CALL, vmi:1887)
    return ld.frames[nfr].base - base
end

"The callee's choice point above the caller's frame: `S_STATIC` selects its first clause, then `newChoice`."
function _l_choice_diff(caller::LK.Clause{_L}, first::LK.Clause{_L})::Int
    ld = LK.PL_local_data{_L}(_LGD)
    fr = LK.pushFrame!(ld, ld.lTop)
    base = ld.frames[fr].base
    ld.lTop = LK.argFrameP(base, Int(caller.variables))
    m = LK.pushFrame!(ld, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[m].base, Int(first.variables))   # vmi:3458
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, m)                            # vmi:3462
    return ld.choices[ch].base - base
end

# the first clauses of m1..m3 come with the cases; their alternatives follow them
const _L_SWIPL_HEAD = raw"""
:- style_check(-singleton).
:- discontiguous m1/1, m2/2, m3/3.
"""
const _L_SWIPL_TAIL = raw"""
q(F1) :- prolog_current_frame(F1), z.
g(_, _, _).
z. z(_). z(_, _).
m1(2). m2(_, _). m3(_, _, _).
"""

"swipl's differences for the cases, in order: frames, then choice points."
function _l_swipl()::Vector{Int}
    mktempdir() do d
        f = joinpath(d, "ls.pl")
        lines = String[_L_SWIPL_HEAD]
        calls = String[]
        for (n, h, b, _) in _L_FRAMES
            push!(lines, _ltext(h, b))
            args = join(("_" for _ in 1:(nchildren(h) - 3)), ", ")
            push!(
                calls,
                "$n(P0$n, P1$n$(isempty(args) ? "" : ", " * args)), D$n is P1$n - P0$n, writeln(D$n)"
            )
        end
        for (n, h, b, (mh, mb), _) in _L_CHOICES
            push!(lines, _ltext(h, b))
            push!(lines, mb === nothing ? _ltext(mh) * "." : _ltext(mh, mb))
            args = join(("_" for _ in 1:(nchildren(h) - 3)), ", ")
            push!(
                calls,
                "$n(P0$n, P1$n$(isempty(args) ? "" : ", " * args)), D$n is P1$n - P0$n, writeln(D$n)"
            )
        end
        write(
            f,
            join(lines, "\n") * "\n" * _L_SWIPL_TAIL *
            "main :- " * join(("($c)" for c in calls), ", ") * ".\n"
        )
        out = read(
            pipeline(ignorestatus(`swipl -q -g main -t halt $f`); stdin=devnull), String
        )
        return [parse(Int, l) for l in split(strip(out), '\n') if !isempty(l)]
    end
end

const _L_SWIPL_BIN = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _L_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

@testset "positions are swipl's: frame and choice-point placement" begin
    @test LK.SIZEOF_LOCALFRAME == 8 && LK.SIZEOF_CHOICE == 9 && LK.SIZEOF_FLIFRAME == 6
    @test LK.ARGOFFSET == 8 && LK.VAROFFSET(0) == 8 && LK.VARNUM(LK.VAROFFSET(5)) == 5
    @test LK.argFrameP(100, 2) == 110 == LK.varFrameP(100, Int(LK.VAROFFSET(2)))
    @test LK.refFliP(100, 3) == 109
    @test LK.LOCAL_MARGIN == 8 + 1024 + 9
    ours = vcat(
        [_l_frame_diff(_lclause(h, b)) for (_, h, b, _) in _L_FRAMES],
        [
            _l_choice_diff(_lclause(h, b), _lclause(mh, mb)) for
            (_, h, b, (mh, mb), _) in _L_CHOICES
        ]
    )
    pinned = vcat([d for (_, _, _, d) in _L_FRAMES], [d for (_, _, _, _, d) in _L_CHOICES])
    @test ours == pinned
    if _L_SWIPL_BIN !== nothing
        @testset "identical to swipl, live" begin
            @test _l_swipl() == pinned
        end
    elseif _L_SWIPL_REQUIRED
        error(
            "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the layout check would be skipped"
        )
    else
        @info "LOCAL-STACK LAYOUT vs swipl NOT RUN LIVE: `swipl` is not on PATH (the pinned numbers ran)."
    end
end

@testset "a new local data: emptyStacks leaves one foreign frame at the base" begin
    ld = LK.PL_local_data{_L}(_LGD)
    # allocStacks (since V5d): LOCAL_INITIAL positions, the spare reserved above `max`
    @test ld.lMax == LK.LOCAL_INITIAL - LK.LOCAL_SPARE
    @test ld.local_spare == ld.local_def_spare == LK.LOCAL_SPARE
    @test LK.LOCAL_SPARE == 512 + LK.LOCAL_MARGIN                    # pl-setup.c:1631-1632
    @test ld.nfliframes == 1 && ld.fli_context == 1 && ld.fliframes[1].base == 0
    # the engine's permanent references, in upstream's order, so no term_t and no fid_t is 0
    perm = LK.SIZEOF_FLIFRAME
    @test (
        ld.exception_bin, ld.exception_printed, ld.exception_tmp, ld.exception_pending
    ) ==
        (perm, perm + 1, perm + 2, perm + 3)
    # then `trim.dummy` (pl-setup.c:1639; all that follows moved by one: `tmp_h` was perm + 9, the frame's size 9 + TMP_PTR_SIZE)
    @test ld.trim_dummy == perm + 4
    # then the wakeup list's head and tail (AV1, pl-setup.c:1552-1553; D-0083: they move what follows by
    # two — `tmp_h` was perm + 4, the frame's size 4 + TMP_PTR_SIZE, lTop perm + 4 + TMP_PTR_SIZE)
    @test (ld.attvar_head, ld.attvar_tail) == (perm + 5, perm + 6)
    # then upstream's TMP_PTR_SIZE temporary handles (pl-setup.c:1565, f3b-4; was size 4, lTop perm+4)
    # then `tabling.delay_list` and the reference of its `[]` argument (TAB1 TB4, pl-setup.c:1558; D-0083: two more, so `tmp_h`
    # was perm + 6, the frame's size 6 + TMP_PTR_SIZE, lTop perm + 6 + TMP_PTR_SIZE)
    @test ld.tabling.delay_list == perm + 7
    # then `tabling.idg_current` (TAB1 TB6, pl-setup.c:1559; D-0083: one more, so `tmp_h` was perm + 8, the frame's size 8 + TMP_PTR_SIZE)
    @test ld.tabling.idg_current == perm + 9
    @test ld.tmp_h == perm + 10 && ld.tmp_top == 0
    @test ld.fliframes[1].size == 10 + LK.TMP_PTR_SIZE &&
        ld.lTop == perm + 10 + LK.TMP_PTR_SIZE && ld.exception_term == 0
    @test ld.nframes == 0 && ld.nchoices == 0 && ld.BFR == 0 && ld.environment_frame == 0
    # the pools of a new engine hold their least number of records (S13POOL; until then as many as fit in the stack)
    @test length(ld.frames) == LK._pool_least(ld.frames) == 64
    @test length(ld.choices) == LK._pool_least(ld.choices) == 64
    @test length(ld.fliframes) == LK._pool_least(ld.fliframes) == 32
    r = LK.PL_new_term_ref(ld)
    @test r == perm + 10 + LK.TMP_PTR_SIZE           # (was perm + 4 before f3b-4; + 4 + TMP before AV1; + 6 + TMP before TB4; + 8 + TMP before TB6)
    LK._bind_const!(ld, LK._slot_new_var!(ld, r + 1), LK._atom_word!(ld, _ls("a")))   # its cell bound
    LK.pushFrame!(ld, ld.lTop)
    ld.lTop += 20
    LK.newChoice(ld, LK.CHP_JUMP, 1)
    LK.emptyStacks!(ld)
    @test ld.lTop == perm + 10 + LK.TMP_PTR_SIZE && ld.nfliframes == 1 && ld.nframes == 0 &&
        ld.nchoices == 0
    @test ld.BFR == 0 && isempty(ld.trail) && lk_no_bindings(ld)
end

@testset "newChoice: at lTop, linked to BFR, with a mark" begin
    ld = LK.PL_local_data{_L}(_LGD)
    fr = LK.pushFrame!(ld, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[fr].base, 3)
    top = ld.lTop
    p = LK.allocGlobalCells!(ld, 1)             # a cell older than the choice points, so trailed
    c1 = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    c = ld.choices[c1]
    @test c.base == top && ld.lTop == top + LK.SIZEOF_CHOICE
    @test c.type == LK.CHP_CLAUSE && c.frame == fr && c.parent == 0 && ld.BFR == c1
    # the choice point's mark is at the current heights, and set the bar (L1a-2) — not compared with a
    # second `Mark`, whose `saved_bar` is the bar the first one set
    @test c.mark.trailtop == length(ld.trail) && c.mark.globaltop == ld.gTop &&
        ld.mark_bar == ld.gTop
    LK._bind_const!(ld, p, LK._atom_word!(ld, _ls("a")))
    c2 = LK.newChoice(ld, LK.CHP_JUMP, fr)
    @test ld.choices[c2].parent == c1 && ld.BFR == c2
    @test ld.choices[c2].mark.trailtop == 1 && ld.choices[c2].base == top + LK.SIZEOF_CHOICE
    # BFR must be older than the new choice point (upstream's DEBUG(0) assertion): c2 popped, but
    # BFR left on it, so the new choice point reuses c2's record AT c2's position
    LK.lowerLTop!(ld, ld.choices[c2].base)
    @test _lasserts(() -> LK.newChoice(ld, LK.CHP_JUMP, fr), "BFR is not older")
end

@testset "a reused choice-point record carries nothing of the previous enumeration" begin
    ld = LK.PL_local_data{_L}(_LGD)
    fr = LK.pushFrame!(ld, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[fr].base, 1)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    cc = ld.choices[ch].value_clause
    @test cc.cref === nothing && cc.key == 0
    cc.cref = LK.ClauseRef{_L}(nothing, LK.word(5), nothing, nothing)
    cc.key = LK.word(42)
    LK.lowerLTop!(ld, ld.choices[ch].base)                  # the choice point is popped
    ld.BFR = ld.choices[ch].parent
    @test ld.nchoices == 0
    ch2 = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    @test ch2 == ch && ld.choices[ch2].value_clause === cc  # the same record, the same object …
    @test cc.cref === nothing && cc.key == 0                # … reset
end

@testset "foreign frames: open, close, rewind, discard" begin
    ld = LK.PL_local_data{_L}(_LGD)
    top = ld.lTop
    fid = LK.PL_open_foreign_frame(ld)
    @test fid == top && ld.lTop == fid + LK.SIZEOF_FLIFRAME
    f = ld.fli_context
    @test ld.fliframes[f].base == fid && ld.fliframes[f].parent == 1 &&
        ld.fliframes[f].size == 0
    @test ld.fliframes[f].no_free_before == -1 &&
        ld.fliframes[f].mark.trailtop == length(ld.trail) &&
        ld.fliframes[f].mark.globaltop == ld.gTop && ld.mark_bar == ld.gTop     # (see newChoice's)
    @test LK.fliFrameOfFid(ld, fid) == f && LK.fliFrameOfFid(ld, 0) == 1
    @test LK.fliFrameOfFid(ld, fid + 1) == 0

    # close: the bindings are KEPT, the frame and its references are gone
    r = LK.PL_new_term_ref(ld)
    p = LK._slot_new_var!(ld, r + 1)                           # the reference's cell
    LK._bind_const!(ld, p, LK._atom_word!(ld, _ls("a")))
    LK.PL_close_foreign_frame(ld, fid)
    @test ld.lTop == fid && ld.fli_context == 1 && ld.nfliframes == 1
    @test _lbound(ld, p)

    # rewind: the bindings are UNDONE, the references dropped, the frame stays open
    fid = LK.PL_open_foreign_frame(ld)
    r = LK.PL_new_term_refs(ld, 2)
    p = LK._slot_new_var!(ld, r + 1)
    LK._bind_const!(ld, p, LK._atom_word!(ld, _ls("b")))
    inner = LK.PL_open_foreign_frame(ld)
    LK.PL_rewind_foreign_frame(ld, fid)
    @test ld.lTop == fid + LK.SIZEOF_FLIFRAME && ld.fliframes[ld.fli_context].base == fid
    @test ld.fliframes[ld.fli_context].size == 0 && !_lbound(ld, p)
    @test LK.fliFrameOfFid(ld, inner) == 0 && ld.nfliframes == 2      # the inner one dropped

    # discard: the bindings are undone and the frame is closed
    r = LK.PL_new_term_ref(ld)
    p = LK._slot_new_var!(ld, r + 1)
    LK._bind_const!(ld, p, LK._atom_word!(ld, _ls("c")))
    LK.PL_discard_foreign_frame(ld, fid)
    @test ld.lTop == fid && ld.fli_context == 1 && !_lbound(ld, p)

    # a handle that names no open frame is refused
    @test startswith(
        system_text(() -> LK.PL_close_foreign_frame(ld, 0), ld), "system error: "
    )
    @test startswith(
        system_text(() -> LK.PL_close_foreign_frame(ld, fid), ld), "system error: "
    )
    # a frame opened at the stack's end grows it
    at = ld.lMax - 3
    ld.lTop = at
    @test LK.PL_open_foreign_frame(ld) == at &&
        ld.lMax + ld.local_spare == 2 * LK.LOCAL_INITIAL &&
        ld.local_spare == LK.LOCAL_SPARE                              # reserved again on top
end

@testset "term references" begin
    ld = LK.PL_local_data{_L}(_LGD)
    base = ld.fliframes[ld.fli_context].base
    nrefs(ld) = ld.fliframes[ld.fli_context].size
    n0 = nrefs(ld)                                          # the engine's permanent ones
    r = LK.PL_new_term_refs(ld, 3)
    @test r == LK.SIZEOF_FLIFRAME + n0 && ld.lTop == r + 3
    vs = lk_answers(ld, r, r + 1, r + 2)                   # one export: three distinct cells
    @test all(v -> kind(v) === VAR, vs) && length(unique(var_key.(vs))) == 3
    @test all(v -> var_key(v) >= KERNEL_VAR_BASE, vs)       # the kernel's own variables
    @test nrefs(ld) == n0 + 3 && ld.lTop == LK.refFliP(base, nrefs(ld))   # O_CHECK_TERM_REFS
    t = LK.new_term_ref(ld)
    @test t == r + 3 && nrefs(ld) == n0 + 4
    u = LK.PL_new_term_ref(ld)
    @test u == r + 4 && nrefs(ld) == n0 + 5 && ld.lTop == LK.refFliP(base, nrefs(ld))
    @test LK.PL_new_term_refs(ld, 0) == ld.lTop && nrefs(ld) == n0 + 5

    # copy and put: the new reference holds the term the other one references, dereferenced
    LK._bind_const!(ld, LK._slot_new_var!(ld, r + 1), LK._word_of!(ld, _lf("f", _ls("a"))))
    c = LK.PL_copy_term_ref(ld, r)
    @test c == r + 5 && nrefs(ld) == n0 + 6 &&
        lk_eq(lk_answer(ld, c), _lf("f", _ls("a")))                              # L1c: cells
    @test LK.PL_put_term(ld, t, r + 1)
    vt, vr = lk_answers(ld, t, r + 1)                   # ONE export: one cell, one variable
    @test vt === vr                                     # an unbound variable: itself

    # reset: lTop back to `r`, the count recomputed
    LK.PL_reset_term_refs(ld, r + 1)
    @test ld.lTop == r + 1 && nrefs(ld) == n0 + 1
    LK.PL_reset_term_refs(ld, r)
    @test ld.lTop == r && nrefs(ld) == n0

    # ENG3-9: PL_new_term_ref makes room first (pl-fli.c:503-508 `if ( !ensureLocalSpace(sizeof(word)) )
    # return 0;`), like PL_open_foreign_frame above: a reference made at the stack's end grows it
    ld2 = LK.PL_local_data{_L}(_LGD)
    top = ld2.lMax
    ld2.lTop = top
    t2 = LK.PL_new_term_ref(ld2)
    @test t2 == top && ld2.lTop == top + 1 && ld2.lMax >= ld2.lTop &&
        ld2.lMax + ld2.local_spare == 2 * LK.LOCAL_INITIAL

    # and no room, no growth (the stack limit reached): 0, the stack overflow pending as an error ball
    # (the limit row of "growing the local stack" below: error(resource_error(stack), Ctx), Ctx the
    # `stack_overflow` dict; no query is open, so six keys and both counts 0)
    ld3 = LK.PL_local_data{_L}(_LGD)
    ld3.stacks_limit = ld3.lMax + ld3.local_spare
    ld3.lTop = ld3.lMax
    @test LK.PL_new_term_ref(ld3) == 0
    @test ld3.environment_frame == 0
    @test ovf_is_noframe_ball(lk_answer(ld3, ld3.exception_term), ld3)

    # pl_nat_sort asks for its reference's room before it reads the list (pl-list.c: `if ( !ensureLocalSpace(sizeof(word)) )
    # return false;`): on a full stack sort/2 of `[]` fails with the overflow pending
    ld4 = LK.PL_local_data{_L}(_LGD)
    r4 = LK.PL_new_term_refs(ld4, 2)
    @test LK.PL_unify_nil(ld4, r4)
    ld4.stacks_limit = ld4.lMax + ld4.local_spare
    ld4.lTop = ld4.lMax
    @test !LK.pl_nat_sort(ld4, r4, r4 + 1, true, LK.SORT_ASC, false)
    @test ovf_is_noframe_ball(lk_answer(ld4, ld4.exception_term), ld4)
    @test LK.PL_is_variable(ld4, r4 + 1)
end

@testset "every lowering of lTop drops the records above it; a dropped record stays readable" begin
    ld = LK.PL_local_data{_L}(_LGD)
    def = LK.lookupProcedure(_ls("p"), 0, LK.MODULE_user(_LGD)).definition
    a = LK.pushFrame!(ld, ld.lTop)                          # frame A, then its clause's slots
    fa = ld.frames[a]
    fa.parent, fa.level, fa.flags = 0, UInt32(4), LK.FR_MAGIC
    LK.setFramePredicate(fa, def)
    ld.lTop = LK.argFrameP(fa.base, 3)
    b = LK.pushFrame!(ld, ld.lTop)                          # a child B of A, with a choice point
    ld.frames[b].parent = a
    ld.lTop = LK.argFrameP(ld.frames[b].base, 2)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, b)
    fid = LK.PL_open_foreign_frame(ld)
    @test (ld.nframes, ld.nchoices, ld.nfliframes) == (2, 1, 2)

    # a deterministic exit of A: lTop = FR (vmi:2214) drops A and everything above it …
    LK.lowerLTop!(ld, fa.base)
    ld.BFR = 0                                              # (its choice point is gone with it)
    @test (ld.nframes, ld.nchoices, ld.nfliframes) == (0, 0, 1)
    # … and A is still read after it, as exit_continue reads FR->programPointer and FR->parent
    @test ld.frames[a] === fa && fa.parent == 0 && fa.level == 4 && fa.predicate === def
    @test ld.frames[b].parent == a && ld.choices[ch].frame == b
    # the next push at that position reuses the record
    @test LK.pushFrame!(ld, ld.lTop) == a && ld.frames[a].base == fa.base

    # PL_close_foreign_frame drops what was pushed inside the foreign frame
    ld.lTop = LK.argFrameP(fa.base, 1)
    fid = LK.PL_open_foreign_frame(ld)
    c = LK.pushFrame!(ld, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[c].base, 0)
    LK.newChoice(ld, LK.CHP_JUMP, c)
    @test (ld.nframes, ld.nchoices, ld.nfliframes) == (2, 1, 2)
    LK.PL_close_foreign_frame(ld, fid)
    ld.BFR = 0
    @test (ld.nframes, ld.nchoices, ld.nfliframes) == (1, 0, 1)

    # a drop at a position keeps the records below it
    LK.dropRecords!(ld, fa.base + 1)
    @test ld.nframes == 1
    LK.dropRecords!(ld, fa.base)
    @test ld.nframes == 0
    @test _lasserts(() -> LK.lowerLTop!(ld, ld.lTop + 1), "above lTop")  # lowering only
end

@testset "a frame being filled above lTop is never dropped (asserted)" begin
    ld = LK.PL_local_data{_L}(_LGD)
    nfr = LK.pushFrame!(ld, ld.lTop)                        # normal_call: NFR = lTop
    @test ld.frames[nfr].base == ld.lTop
    @test _lasserts(() -> LK.lowerLTop!(ld, ld.lTop), "being filled above lTop")
    @test _lasserts(
        () -> LK.dropRecords!(ld, ld.frames[nfr].base), "being filled above lTop"
    )
    @test ld.nframes == 1
    # once clause selection raises lTop over it, an exit may drop it
    ld.lTop = LK.argFrameP(ld.frames[nfr].base, 2)
    LK.lowerLTop!(ld, ld.frames[nfr].base)
    @test ld.nframes == 0
end

@testset "a missed drop is caught at the next push" begin
    ld = LK.PL_local_data{_L}(_LGD)
    fr = LK.pushFrame!(ld, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[fr].base, 1)
    ld.lTop = ld.frames[fr].base                            # `lTop = FR` WITHOUT the drop
    @test _lasserts(() -> LK.pushFrame!(ld, ld.lTop), "pushFrame!: a live frame")
    ld = LK.PL_local_data{_L}(_LGD)
    fr = LK.pushFrame!(ld, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[fr].base, 1)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    ld.lTop = ld.choices[ch].base                           # a pop that forgot its record
    ld.BFR = 0
    @test _lasserts(
        () -> LK.newChoice(ld, LK.CHP_CLAUSE, fr), "pushChoice!: a live choice point"
    )
    ld = LK.PL_local_data{_L}(_LGD)
    fid = LK.PL_open_foreign_frame(ld)
    ld.lTop = fid                                           # a close that forgot its records
    @test _lasserts(
        () -> LK.PL_open_foreign_frame(ld), "pushFliFrame!: a live foreign frame"
    )
end

@testset "copyFrameArguments: the last call's arguments into the frame below" begin
    ld = LK.PL_local_data{_L}(_LGD)
    to = ld.lTop
    from = LK.argFrameP(to, 5)                              # the arguments pushed above lTop
    xs = [_ls("a"), _lf("f", _lv(1)), lk_gnd(_L, 3)]
    # the values the puts made (a put copies, its variables fresh: the L1b boundary, user
    # 2026-10-14) are what the frame below must then hold. f3b-1: a put returns nothing and a
    # compound is cells — the value is read through its slot (one level deep), and "the same
    # objects" is what copyFrameArguments does: it copies the argument WORDS
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(xs)
        LK.putSlotValue!(ld, LK.argFrameP(from, i - 1) + 1, x, pvm)
    end
    fr = [LK.argFrameP(from, i - 1) for i in 1:3]           # the arguments' term references
    ys = lk_answers(ld, fr...)
    @test lk_eq(ys[1], xs[1]) && lk_eq(ys[3], xs[3]) && kind(child(ys[2], 2)) === VAR
    LK.copyFrameArguments(ld, from, to, 3)
    @test all(
        i ->
            ld.slots[LK.argFrameP(to, i - 1) + 1] ==
            ld.slots[LK.argFrameP(from, i - 1) + 1],
        1:3
    )
    # both frames read with ONE export (`lk_answers`): f(_)'s variable is one cell, one variable
    zs = lk_answers(ld, fr..., (LK.argFrameP(to, i - 1) for i in 1:3)...)
    @test all(i -> lk_eq(zs[3 + i], zs[i]), 1:3) && lk_eq(zs[1], ys[1]) &&
        lk_eq(zs[3], ys[3])
    LK.copyFrameArguments(ld, from, to + 100, 0)            # argc 0: nothing
    @test ld.slots[LK.argFrameP(to + 100, 0) + 1] == 0      # never written (the word 0, L1b C5)
end

@testset "frame flags and fields" begin
    ld = LK.PL_local_data{_L}(_LGD)
    p, n = ld.frames[LK.pushFrame!(ld, ld.lTop)], ld.frames[2]
    p.level = UInt32(7)
    p.flags = LK.FR_MAGIC | LK.FR_DET | LK.FR_CONTEXT | LK.FR_INBOX | LK.FR_HIDE_CHILDS
    LK.setNextFrameFlags(n, p)
    @test LK.levelFrame(n) == 8 && n.flags == LK.FR_MAGIC | LK.FR_INBOX
    LK.lcoSetNextFrameFlags2(n, p)
    @test LK.levelFrame(n) == 8 && n.flags == LK.FR_MAGIC | LK.FR_DET | LK.FR_INBOX
    p.flags |= LK.FR_DETGUARD_SET
    LK.tcallSetNextFrameFlags(p)
    @test LK.levelFrame(p) == 8 &&
        p.flags == LK.FR_MAGIC | LK.FR_DET | LK.FR_CONTEXT | LK.FR_INBOX
    LK.lcoSetNextFrameFlags(p)
    @test LK.levelFrame(p) == 9 && p.flags == LK.FR_MAGIC | LK.FR_DET | LK.FR_INBOX
    LK.setLevelFrame(p, UInt32(1))
    @test LK.levelFrame(p) == 1
    @test LK.FR_WATCHED == LK.FR_CLEANUP | LK.FR_NOTIFY &&
        LK.FR_MAGIC & LK.FR_MAGIC_MASK == LK.FR_MAGIC
end

@testset "growing the local stack; the limit; the spare (since V5d)" begin
    ld = LK.PL_local_data{_L}(_LGD)
    region(ld) = ld.lMax + ld.local_spare
    @test LK.hasLocalSpace(ld, ld.lMax - ld.lTop) &&
        !LK.hasLocalSpace(ld, ld.lMax - ld.lTop + 1)
    @test LK.growLocalSpace(ld, 10_000, 0) == LK.LOCAL_OVERFLOW &&
        region(ld) == LK.LOCAL_INITIAL
    @test LK.ensureLocalSpace(ld, 10_000)
    # nextStackSize (pl-gc.c:5271-5290): the power of two above size + request + min_free (LOCAL_MARGIN) + def_spare =
    # 4096 + 10000 + 1041 + 1553 = 16690; the spare is then reserved again (reenable_spare_stack)
    @test LK.LOCAL_INITIAL + 10_000 + LK.LOCAL_MARGIN + LK.LOCAL_SPARE == 16_690
    @test region(ld) == 32_768 && ld.local_spare == LK.LOCAL_SPARE
    @test ld.lTop + 10_000 + LK.LOCAL_SPARE <= region(ld)
    @test length(ld.slots) == length(ld.slot_values) == region(ld)
    # the record pools do not follow the size (S13POOL): they grow where a record is taken
    @test (length(ld.frames), length(ld.choices), length(ld.fliframes)) == (64, 64, 32)
    @test LK.growLocalSpace(ld, 10, LK.ALLOW_SHIFT) == LK.BOOLEX_TRUE
    # the limit: the overflow is the pending resource_error, its context the `stack_overflow` dict
    # (six keys: no query is open);
    # near the top, so the free room is below the spare's size and outOfStack enables it
    ld.stacks_limit = region(ld)
    ld.lTop = ld.lMax - 10
    @test !LK.ensureLocalSpace(ld, 20)
    @test ld.environment_frame == 0
    @test ovf_is_noframe_ball(lk_answer(ld, ld.exception_term), ld)
    @test ld.outofstack === :local && ld.exception_processing
    @test ld.local_spare == 0 && ld.lMax == region(ld)                 # the spare enabled
    # while the exception is processed the limit stretches to 1 MiB above the need, which the three stacks share by
    # what each needs (grow_stacks, pl-gc.c:5361-5404): needStack is use + min_free + def_spare, the local stack's part
    # has the request and the spare that is lacking (include_spare_stack) with it, and is rounded up to 4096 bytes
    full = region(ld)
    ulocal =
        ld.lTop + LK.LOCAL_MARGIN + LK.LOCAL_SPARE + (ld.lMax - ld.lTop + 1) +
        LK.LOCAL_SPARE
    uglobal = ld.gTop + 1 + ld.gblob + 256 + LK.GLOBAL_SPARE
    utrail = length(ld.trail) + 256 + LK.TRAIL_SPARE
    need = 8 * (ulocal + uglobal + utrail)
    share = trunc(Int, Float64(8 * ulocal) * (Float64(need + 1024 * 1024) / Float64(need)))
    @test LK.ensureLocalSpace(ld, ld.lMax - ld.lTop + 1)
    @test region(ld) == 512 * cld(share, 4096) > full
    # recovery gives the spare back (resumeAfterException → trimStacks)
    LK.PL_clear_exception(ld)
    @test ld.outofstack === nothing && !ld.exception_processing &&
        ld.local_spare == LK.LOCAL_SPARE
    @test LK.raiseStackOverflow(ld, LK.BOOLEX_FALSE) == false
    # exception.processing: set by PL_error and PL_raise_exception, cleared by the recovery; while
    # it is set, growLocalSpace takes the spare before growing (pl-gc.c growLocalSpace)
    ld3 = LK.PL_local_data{_L}(_LGD)
    @test !ld3.exception_processing
    LK.PL_error(ld3, LK.ERR_INSTANTIATION)
    @test ld3.exception_processing
    LK.PL_clear_exception(ld3)
    @test !ld3.exception_processing && ld3.local_spare == LK.LOCAL_SPARE
    ld3.lTop = ld3.lMax - 10
    @test LK.growLocalSpace(ld3, 20, 0) == LK.LOCAL_OVERFLOW         # no growth, no spare
    # room for copy_exception!'s foreign frame (L1f f1b, as upstream's): near the top the frame itself takes
    # the spare while processing — what is tested below is the ball's class alone
    ld3.lTop = ld3.lMax - 100
    fid3 = LK.PL_open_foreign_frame(ld3)            # a handle is in a frame (pl-fli.c:240 check_term_t)
    b = LK.PL_new_term_ref(ld3)
    # a ball classify_exception ranks EXCEPT_RESOURCE enables the spare: error(resource_error(_), _)
    # (since upstream's fix 85d0cc2; the bare atom `resource_error`, the class until then, does not)
    LK.putSlotValue!(ld3, b + 1, _lf("error", _ls("resource_error"), _ls("c")))
    LK.PL_raise_exception(ld3, b)
    @test ld3.exception_processing && ld3.local_spare == LK.LOCAL_SPARE
    LK.PL_clear_exception(ld3)
    LK.putSlotValue!(
        ld3, b + 1, _lf("error", _lf("resource_error", _ls("memory")), _ls("c"))
    )
    LK.PL_raise_exception(ld3, b)
    @test ld3.exception_processing && ld3.local_spare == 0
    LK.PL_clear_exception(ld3)
    @test ld3.local_spare == LK.LOCAL_SPARE
    LK.PL_close_foreign_frame(ld3, fid3)
    ld3.lTop = ld3.lMax - 10
    ld3.exception_processing = true                 # (as PL_error leaves it)
    @test LK.growLocalSpace(ld3, 20, 0) == LK.BOOLEX_TRUE && ld3.local_spare == 0
    # PL_error sets exception.processing BEFORE it opens its foreign frame (pl-error.c:138), so near
    # the limit the frame takes the spare and the error raised is the one asked for
    ld4 = LK.PL_local_data{_L}(_LGD)
    ld4.stacks_limit = ld4.lMax + ld4.local_spare
    ld4.lTop = ld4.lMax - 2
    LK.PL_error(ld4, LK.ERR_INSTANTIATION)
    @test ld4.exception_term != 0 && ld4.local_spare == 0
    @test lk_eq(
        child(lk_answer(ld4, ld4.exception_term), 2),
        _ls("instantiation_error")
    )
    # has_emergency_space_local takes what is lacking from the spare, and no more
    ld2 = LK.PL_local_data{_L}(_LGD)
    ld2.lTop = ld2.lMax - 2
    @test LK.has_emergency_space_local(ld2, 10) && ld2.local_spare == LK.LOCAL_SPARE - 8 &&
        ld2.lMax == ld2.lTop + 10
    @test !LK.has_emergency_space_local(ld2, 10 + ld2.local_spare)
    # trim_stack reserves the spare only within the free room
    ld2.lTop = ld2.lMax - 3
    LK.trim_stack!(ld2)
    @test ld2.local_spare == LK.LOCAL_SPARE - 5 && ld2.lMax == ld2.lTop
    # upstream's quirk: `here` above `top` reads as space (the distance converts to unsigned)
    @test LK.f_hasSpace(10, 5, 1, 1) && !LK.f_hasSpace(5, 6, 2, 1) &&
        LK.f_hasSpace(5, 6, 1, 1)
    ld.lTop = ld.lMax + 4
    @test LK.hasLocalSpace(ld, 1)
end

# A PERFORMANCE property, so the REFERENCE type's only (the second implementation boxes by design).
LK_TERM_IMPL == "reference" &&
    @testset "warm, the primitives allocate nothing: growth is the only allocating path" begin
        ld = LK.PL_local_data{_L}(_LGD)
        @test LK.ensureLocalSpace(ld, 50_000)               # (the pools grow at the first `deep!` below)
        cycle!(ld) = begin
            fr = LK.pushFrame!(ld, ld.lTop)
            base = ld.frames[fr].base
            ld.lTop = LK.argFrameP(base, 4)
            LK.newChoice(ld, LK.CHP_CLAUSE, fr)
            fid = LK.open_foreign_frame(ld)
            LK.PL_close_foreign_frame(ld, fid)
            LK.copyFrameArguments(ld, base, base, 2)
            ld.BFR = 0
            LK.lowerLTop!(ld, base)
            nothing
        end
        deep!(ld, n) = begin
            base = ld.lTop
            for _ in 1:n
                fr = LK.pushFrame!(ld, ld.lTop)
                ld.lTop = LK.argFrameP(ld.frames[fr].base, 3)
                LK.newChoice(ld, LK.CHP_CLAUSE, fr)
            end
            ld.BFR = 0
            LK.lowerLTop!(ld, base)
            nothing
        end
        pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
        LK.putSlotValue!(ld, LK.argFrameP(ld.lTop, 0) + 1, _ls("a"), pvm)
        LK.putSlotValue!(ld, LK.argFrameP(ld.lTop, 1) + 1, _ls("b"), pvm)
        cycle!(ld), deep!(ld, 1000)
        @test @lk_least_allocated(cycle!(ld)) == 0
        @test @lk_least_allocated(deep!(ld, 1000)) == 0                # 1000 frames and choice points deep
        @test ld.nframes == 0 && ld.nchoices == 0 && ld.nfliframes == 1
        @test @allocated(LK.growStacks(ld, 2 * ld.lMax, 0, 0)) > 0  # growing does allocate
    end

# ── L1f f1b, audit D-0049: trimStacks(resize) → growStacks(GROW_TRIM): the local stack shrinks to its use ─────
@testset "growStacks(GROW_TRIM, ...): the local stack back to the next size above its use, the spares reserved" begin
    ld = LK.PL_local_data{_L}(_LGD)
    LK.growStacks(ld, 100_000, 0, 0)                     # grown, as an overflow grows it
    big = ld.lMax + ld.local_spare
    @test big > 100_000
    n = ld.lTop + LK.LOCAL_MARGIN + ld.local_def_spare
    LK.growStacks(ld, LK.GROW_TRIM, LK.GROW_TRIM, LK.GROW_TRIM)
    want = max(2 << LK.MSB64(Int64(n)), LK.LOCAL_INITIAL)    # nextStackSizeAbove(used + min_free + def_spare)
    @test ld.lMax + ld.local_spare == want < big
    @test ld.local_spare == ld.local_def_spare && ld.global_spare == ld.global_def_spare &&
        ld.trail_spare == ld.trail_def_spare
    # never above the stack's size: a stack already at its use stays
    LK.growStacks(ld, LK.GROW_TRIM, LK.GROW_TRIM, LK.GROW_TRIM)
    @test ld.lMax + ld.local_spare == want
    # less room than the spare: grown by it instead (include_spare_stack's request)
    ld.lTop = ld.lMax + ld.local_spare - 10
    LK.growStacks(ld, LK.GROW_TRIM, LK.GROW_TRIM, LK.GROW_TRIM)
    @test ld.lMax - ld.lTop >= 0 && ld.local_spare == ld.local_def_spare &&
        ld.lMax + ld.local_spare > want
end
