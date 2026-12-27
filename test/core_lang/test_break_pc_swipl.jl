# ORIGINAL: CHEAPROWS row 4 — `'$break_pc'/3` (pl-comp.c:8874-8921 at swipl-devel 18168e62, the pin; PRED_DEF :9278).
# test/core_lang/test_break_pc_swipl.jl — on every term type: each row is a clause `pN(R) :- ...` consulted into a booted database and run
# through the query API (`_rcall`, test/core_lang/rules_common.jl); the expected offsets are swipl 10.1.20's own (probe
# evidence/CHEAPROWS/break_pc_probe.pl, its output break_pc_probe.out, 2026-12-09), the VM code stream being the one the kernel's compiler
# makes (a faithful port: a different offset is a finding in the compiler or in `codeTable`'s `VIF_BREAK` flags, not in the predicate):
#   * p01: `bp2(X) :- foo(X), bar.`  -> [0-1,2-4,8-10,10-11] (I_ENTER, the two calls, I_EXIT: each a break-point);
#   * p02: `bp3(X, Y) :- X = f(Y), Y == 1, !.` -> [7-8,8-11,11-12,12-13] (the range 8-11 is the B_UNIFY_VAR..B_UNIFY_EXIT run);
#   * p03: `bp4(X) :- X > 1, Y is X + 1, call(Y).` -> [0-1,4-6,6-10,11-12,12-13];
#   * p04: a fact has no break-point: [];  p05: the first solution (once: the foreign's pruned call); p06: the end of the break-point at 0
#     (the start argument given); p07: a start that is no break-point fails; p08: a non-reference is a type_error(db_reference, _).
# Mutation-tested by tools/mutants/CHEAPROWS.py (ids CR4-*).
# UNVERIFIED on the kernel when this file was written (edit-only step): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# the program: the four clauses the rows ask about, and the rows themselves
function _bp_program!(db)
    X, Y = _rv(1), _rv(2)
    # bp2(X) :- foo(X), bar.
    _radd!(db, _rf("bp2", X), _rconj(_rf("foo", X), _rs("bar")))
    # bp3(X, Y) :- X = f(Y), Y == 1, !.
    _radd!(
        db, _rf("bp3", X, Y),
        _rconj(_rf("=", X, _rf("f", Y)), _rf("==", Y, _rg(1)), _rs("!"))
    )
    # bp4(X) :- X > 1, Y is X + 1, call(Y).
    _radd!(
        db, _rf("bp4", X),
        _rconj(
            _rf(">", X, _rg(1)), _rf("is", Y, _rf("+", X, _rg(1))), _rf("call", Y)
        )
    )
    # bp5(a).
    _radd!(db, _rf("bp5", _rs("a")))
    return nothing
end

function _bp_rows()
    R, S, E, L, G = _rv(1), _rv(2), _rv(3), _rv(4), _rv(5)
    bp = _rf("\$break_pc", R, S, E)
    all_(head) = _rconj(
        _rf("clause", head, _rv(6), R),
        _rf("findall", _rf("-", S, E), bp, L)
    )
    one_ = _rconj(
        _rf("clause", _rf("bp2", _rv(6)), _rv(7), R),
        _rf("once", bp), _rf("=", L, _rf("-", S, E))
    )
    return Tuple{_R, _R}[
        (_rf("p01", L), all_(_rf("bp2", _rv(7)))),
        (_rf("p02", L), all_(_rf("bp3", _rv(7), _rv(8)))),
        (_rf("p03", L), all_(_rf("bp4", _rv(7)))),
        (_rf("p04", L), all_(_rf("bp5", _rv(7)))),
        (_rf("p05", L), one_),
        (
            _rf("p06", E),
            _rconj(
                _rf("clause", _rf("bp2", _rv(6)), _rv(7), R),
                _rf("\$break_pc", R, _rg(0), E)
            )
        ),
        (
            _rf("p07", G),
            _rconj(
                _rf("clause", _rf("bp2", _rv(6)), _rv(7), R),
                _rf(
                    ";",
                    _rf(
                        "->", _rf("\$break_pc", R, _rg(99), _rv(8)), _rf("=", G, _rs("yes"))
                    ),
                    _rf("=", G, _rs("no"))
                )
            )
        ),
        (
            _rf("p08", G),
            _rf(
                "catch", _rf("\$break_pc", _rs("notref"), _rv(6), _rv(7)),
                _rf("error", G, _rv(8)), _rs("true")
            )
        )
    ]
end

# (row, the answer text `_rcall` gives: `write_canonical` of the goal after the answer), swipl 10.1.20's values (see the header)
# write_canonical/1 writes an operator term in functional form: swipl 10.1.20 answers `write_canonical(p([0-1]))` with `p([-(0,1)])` (queried 2026-12-21), and `_rcanonical` (rules_common.jl) does the same;
# the header's `0-1` names the offsets, the rows below are the written text.
const _BP_ROWS = [
    ("p01", "p01([-(0,1),-(2,4),-(8,10),-(10,11)])"),
    ("p02", "p02([-(7,8),-(8,11),-(11,12),-(12,13)])"),
    ("p03", "p03([-(0,1),-(4,6),-(6,10),-(11,12),-(12,13)])"),
    ("p04", "p04([])"),
    ("p05", "p05(-(0,1))"),
    ("p06", "p06(1)"),
    ("p07", "p07(no)"),
    ("p08", "p08(type_error(db_reference,notref))")
]

@testset "'\$break_pc'/3 (pl-comp.c break_pc)" begin
    db = _RDB()
    _bp_program!(db)
    for (h, b) in _bp_rows()
        _radd!(db, h, b)
    end

    @testset "'\$break_pc'/3 rows $id" for (id, want) in _BP_ROWS
        ans = _rcall(db, _rf(id, _rv(1)))
        @test length(ans) == 1
        @test (isempty(ans) ? "" : first(first(ans))) == want
    end
end
