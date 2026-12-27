# ORIGINAL: TAG1G's mutant list; the mutated code is the range-edge guard of the test tree (test/term_under_test.jl, audit D-1501 item 2) and its seven call sites.
# tools/mutants/TAG1G.py — the mutation battery of TAG1G: the helpers `lk_range_name`, `lk_range_edge_reason`, `lk_range_edge_skip`, `lk_range_edge_in_band`,
# `lk_range_edge_drop_rows` at the end of test/term_under_test.jl, the pin table of test/core_lang/test_tagged_range_guard_count.jl (CT), and the guard call of
# each of the 8 live-swipl differentials (a guard that never skips must fail ITS file at the old pin: swipl 10.1.20 answers +-2^56, the pins expect +-2^55).
# Written with no Julia run (edit-only step): the kills below are read off the rows, the CI battery is the verdict.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as TRIEBUF1.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Each id names its KILL: CT = test/core_lang/test_tagged_range_guard_count.jl (the first testset is pure: reason text, skip, name, band, drop; the second reads the pin
# table; the third scans the 8 files; the fourth counts the skips against the live swipl); the guarded file itself for the K rows (its own differential, live swipl).
# TARGETS (audit D-0238): the helper block is included by all 8 files, so the H rows list all 8; a K row lists the file it mutates and CT.
# No row is declared equivalent. Not listed on purpose: the live reads (`lk_swipl_tagged_range`, the live `lk_range_edge_reason()`); a mutant there gives the same
# answer at the old pin (every guard skips either way) and is read only by CT's fourth testset at the new pin, when the guards come out with the pin move.
# Every `old` was counted EXACTLY once in its file by a python3 -I script when this file was written; `new` != `old`; no duplicate id.
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
CT = "test/core_lang/test_tagged_range_guard_count.jl"
BC = "test/compile/test_body_code_swipl.jl"
FL = "test/db/test_flag_swipl.jl"
HC = "test/compile/test_head_code_swipl.jl"
NV = "test/core_lang/test_numbervars_cells.jl"
PS = "test/compile/test_portable_smallint_swipl.jl"
RD = "test/core_lang/test_read_dict_swipl.jl"
RC = "test/db/test_record_swipl.jl"
AR = "test/core_lang/test_arith_random_swipl.jl"
TARGETS = [CT, AR, BC, FL, HC, NV, PS, RD, RC]
U = "test/term_under_test.jl"
ALL = TARGETS


def m(id, file, old, new, targets=ALL, eq=None):
    d = dict(id=id, file=file, old=old, new=new, targets=targets)
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    # ---- lk_range_name
    m("TAG1G-N1 lk_range_name: the exponent is one too high (KILL CT first testset: `+-2^55`, `+-2^56`)",
      U, '"+-2^$(trailing_zeros(h))"', '"+-2^$(trailing_zeros(h) + 1)"'),
    m("TAG1G-N2 lk_range_name: -lo need not equal hi + 1 (KILL CT: [-5, 7] is not +-2^3)",
      U, "(Int128(lo) == -h && ispow2(h))", "ispow2(h)"),
    m("TAG1G-N3 lk_range_name: hi + 1 need not be a power of two (KILL CT: [-10, 9] is not +-2^1)",
      U, "(Int128(lo) == -h && ispow2(h))", "(Int128(lo) == -h)"),
    # ---- lk_range_edge_reason (pure)
    m("TAG1G-R1 lk_range_edge_reason: always the branch's range (never a reason; KILL CT: the 10.1.20 range gives a String)",
      U, "    (lo == blo && hi == bhi) && return nothing\n", "    true && return nothing\n"),
    m("TAG1G-R2 lk_range_edge_reason: one differing bound is enough to be equal (`||`; KILL CT: ('x', blo, bhi + 1) gives a String)",
      U, "(lo == blo && hi == bhi) && return nothing", "(lo == blo || hi == bhi) && return nothing"),
    m("TAG1G-R3 lk_range_edge_reason: the upper bound is not compared (KILL CT: ('x', blo, bhi + 1) gives a String)",
      U, "(lo == blo && hi == bhi) && return nothing", "(lo == blo) && return nothing"),
    m("TAG1G-R4 lk_range_edge_reason: the lower bound is not compared (KILL CT: ('x', blo - 1, bhi) gives a String)",
      U, "(lo == blo && hi == bhi) && return nothing", "(hi == bhi) && return nothing"),
    m("TAG1G-R5 lk_range_edge_reason: the text does not name the version (KILL CT: `10.1.20 tagged range +-2^56`)",
      U, 'return "swipl $v tagged range', 'return "swipl tagged range'),
    m("TAG1G-R6 lk_range_edge_reason: the text names the range seen twice, not the expected one (KILL CT: `+-2^55` in the text)",
      U, "($(lk_range_name(blo, bhi)), swipl af9e2e7e)", "($(lk_range_name(lo, hi)), swipl af9e2e7e)"),
    # ---- lk_range_edge_skip (pure, given a reason)
    m("TAG1G-S1 lk_range_edge_skip: the reason is not read (KILL CT: `!lk_range_edge_skip(..., nothing)`)",
      U, "(edge && reason !== nothing) || return false", "edge || return false"),
    m("TAG1G-S2 lk_range_edge_skip: the row's own `edge` is not read (KILL CT: `edge=false` gives false)",
      U, "(edge && reason !== nothing) || return false", "reason !== nothing || return false"),
    m("TAG1G-S3 lk_range_edge_skip: always skips (KILL CT: `isempty(LK_RANGE_EDGE_SKIPS)` after the two non-skips)",
      U, "(edge && reason !== nothing) || return false", "true || return false"),
    m("TAG1G-S4 lk_range_edge_skip: the record is keyed by the row, not the file (KILL CT: keys == [x.jl, y.jl]; the count of files)",
      U, "get!(LK_RANGE_EDGE_SKIPS, basename(file), String[])", "get!(LK_RANGE_EDGE_SKIPS, String(row), String[])"),
    m("TAG1G-S5 lk_range_edge_skip: the record is keyed by the whole path (KILL CT: a/x.jl and b/x.jl are one file)",
      U, "get!(LK_RANGE_EDGE_SKIPS, basename(file), String[])", "get!(LK_RANGE_EDGE_SKIPS, String(file), String[])"),
    m("TAG1G-S6 lk_range_edge_skip: a row seen twice is listed twice (KILL CT: x.jl == [r1, r2] after r1 again)",
      U, "    row in rows || push!(rows, String(row))\n", "    push!(rows, String(row))\n"),
    m("TAG1G-S7 lk_range_edge_skip: the row is not recorded (KILL CT: the keys of the record, the row lists)",
      U, "    row in rows || push!(rows, String(row))\n", "    row in rows || push!(rows, \"\")\n"),
    m("TAG1G-S8 lk_range_edge_skip (no reason given): never asks the live swipl (KILL CT fourth testset: 0 files skip, 8 expected at the old pin; needs swipl on PATH)",
      U, "lk_range_edge_skip(file, row, edge ? lk_range_edge_reason() : nothing; edge)",
      "lk_range_edge_skip(file, row, nothing; edge)"),
    # ---- lk_range_edge_in_band (pure form)
    m("TAG1G-B1 lk_range_edge_in_band: an integer in both ranges is a band integer (`==`; KILL CT: 2^55-1 is not in the band, 2^55 is)",
      U, "((lo <= i <= hi) != (blo <= i <= bhi)) && return true", "((lo <= i <= hi) == (blo <= i <= bhi)) && return true"),
    m("TAG1G-B2 lk_range_edge_in_band: the answer is never the band (KILL CT: 2^55 is in the band)",
      U, "((lo <= i <= hi) != (blo <= i <= bhi)) && return true", "((lo <= i <= hi) != (blo <= i <= bhi)) && return false"),
    m("TAG1G-B3 lk_range_edge_in_band: the minus sign is not read (KILL CT: -2^56 is in the band, +2^56 is in neither)",
      U, '(?<![\\w.])-?\\d+', '(?<![\\w.])\\d+'),
    m("TAG1G-B4 lk_range_edge_in_band: a word's digits count (KILL CT: `a36028797018963968` is not an integer literal)",
      U, '(?<![\\w.])-?\\d+', '(?<![.])-?\\d+'),
    m("TAG1G-B5 lk_range_edge_in_band: a float's digits count (KILL CT: `1.36028797018963968` is not an integer literal)",
      U, '(?<![\\w.])-?\\d+', '(?<![\\w])-?\\d+'),
    m("TAG1G-B6 lk_range_edge_in_band: a clause's full stop hides the literal (KILL CT: `X = 36028797018963968.` is in the band)",
      U, '(?!\\w|\\.\\d)', '(?![\\w.])'),
    m("TAG1G-B7 lk_range_edge_in_band: a literal that a word or a fraction follows still counts (KILL CT: `36028797018963968x`, `...968.5`)",
      U, '(?!\\w|\\.\\d)', '(?!\\d)'),
    # ---- lk_range_edge_drop_rows
    m("TAG1G-D1 lk_range_edge_drop_rows: the id is a prefix of the line, not the first word (KILL CT: t_r1 does not drop t_r17)",
      U, 'startswith(l, string(id, " "))', "startswith(l, string(id))"),
    m("TAG1G-D2 lk_range_edge_drop_rows: drops nothing (KILL CT: the dropped rows are gone; the guarded files' two sides)",
      U, 'if !any(id -> startswith(l, string(id, " ")), ids)', 'if !any(id -> false, ids)'),
    # ---- the pin table of CT
    m("TAG1G-P1 CT _tg_expected: the old pin expects one file fewer (KILL CT second testset: `== 8`)",
      CT, "startswith(commit, _TG_OLD_PIN) && return length(_TG_GUARDED)",
      "startswith(commit, _TG_OLD_PIN) && return length(_TG_GUARDED) - 1", targets=[CT]),
    m("TAG1G-P2 CT _tg_expected: the new pin expects one skipped file (KILL CT second testset: `== 0`)",
      CT, "startswith(commit, _TG_NEW_PIN) && return 0", "startswith(commit, _TG_NEW_PIN) && return 1", targets=[CT]),
    m("TAG1G-P3 CT _tg_expected: an unknown pin passes with 0 (KILL CT second testset: `=== nothing` for 0123456789ab)",
      CT, "    return nothing\nend\n\n\"The test files under", "    return 0\nend\n\n\"The test files under", targets=[CT]),
    # ---- a guard call that never skips: its own file fails at the old pin (live swipl 10.1.20)
    m("TAG1G-K1 test_portable_smallint_swipl.jl: the guard never skips (KILL its own `parse(Int64, lo) == PLMINTAGGEDINT`: swipl says -2^56)",
      PS, 'if !lk_range_edge_skip(@__FILE__, "min_tagged_integer, max_tagged_integer")',
      'if !(false && lk_range_edge_skip(@__FILE__, "min_tagged_integer, max_tagged_integer"))', targets=[PS, CT]),
    m("TAG1G-K2 test_flag_swipl.jl: the guard never skips (KILL its own `live == _FG_PINNED`: fg29 and fg31 differ)",
      FL, 'if lk_range_edge_skip(@__FILE__, "fg29 and fg31', 'if false && lk_range_edge_skip(@__FILE__, "fg29 and fg31', targets=[FL, CT]),
    m("TAG1G-K3 test_record_swipl.jl: the guard never skips (KILL its own `live == _RC_PINNED`: r17 and r19 differ)",
      RC, 'if lk_range_edge_skip(@__FILE__, "r17 and r19', 'if false && lk_range_edge_skip(@__FILE__, "r17 and r19', targets=[RC, CT]),
    m("TAG1G-K4 test_read_dict_swipl.jl: the guard never skips (KILL its own `live == _RDD_PINNED`: rd135 and rd138 differ)",
      RD, 'if lk_range_edge_skip(@__FILE__, "rd135 and rd138', 'if false && lk_range_edge_skip(@__FILE__, "rd135 and rd138', targets=[RD, CT]),
    m("TAG1G-K5 test_numbervars_cells.jl: the guard never skips (KILL its own `ours_c == theirs_c`: the edge goal differs)",
      NV, 'if lk_range_edge_skip(@__FILE__, "numbervars(f(A,B), 2^55-1, E)', 'if false && lk_range_edge_skip(@__FILE__, "numbervars(f(A,B), 2^55-1, E)', targets=[NV, CT]),
    m("TAG1G-K6 test_head_code_swipl.jl: the pinned heads are always compared whole (KILL its own `theirs_l == want`: heads 6 and 7 differ)",
      HC, 'if lk_range_edge_skip(@__FILE__, "pinned heads 6 and 7', 'if false && lk_range_edge_skip(@__FILE__, "pinned heads 6 and 7', targets=[HC, CT]),
    m("TAG1G-K7 test_head_code_swipl.jl: no random head is an edge head (KILL its own `isempty(bad)`: the heads with 2^55 .. 2^56 differ)",
      HC, "edge=(!isempty(edge_rows))", "edge=false", targets=[HC, CT]),
    m("TAG1G-K8 test_body_code_swipl.jl: no -O arithmetic row is an edge row (KILL its own `ours[k] == theirs[k]`: a_mpz against a_integer)",
      BC, '"-O arithmetic row: $(_BC_ARITH_O[k][1])";\n                edge=lk_range_edge_in_band(ours[k]) || lk_range_edge_in_band(theirs[k])',
      '"-O arithmetic row: $(_BC_ARITH_O[k][1])";\n                edge=false', targets=[BC, CT]),
    m("TAG1G-K9 test_body_code_swipl.jl: no is/2 cell row is an edge row (KILL its own `ours[k] == theirs[k]`: a_mpz against a_integer)",
      BC, '"is/2 cell row: $shape";\n                    edge=lk_range_edge_in_band(mine) || lk_range_edge_in_band(theirs[k])',
      '"is/2 cell row: $shape";\n                    edge=false', targets=[BC, CT]),
    m("TAG1G-K10 test_arith_random_swipl.jl: the guard never skips (KILL its own `sw == expected`: t132, t134, t138 and t141 differ)",
      AR, 'if lk_range_edge_skip(\n            @__FILE__, "t132, t134', 'if false && lk_range_edge_skip(\n            @__FILE__, "t132, t134', targets=[AR, CT]),
]
