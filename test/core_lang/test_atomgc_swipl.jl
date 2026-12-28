# ORIGINAL: ATOMGC — the agc_margin flag write side (pl-prologflag.c set_flag_value, FT_INTEGER branch for ATOM_agc_margin), swipl-devel 18168e62:
# test/core_lang/test_atomgc_swipl.jl (S12B: the margin rules AGC_wanted, considerAGC are ATOM3's and test_atom3_swipl.jl runs them; considerAGCType is CLBATOM's)
#   * DIFFERENTIAL against swipl, through the rules harness (rules_common.jl): rows ag1-ag7 set and read the flag; both sides non-empty,
#     the kernel's lines equal swipl's live (when `swipl` is on PATH) and equal the pinned lines below.
#   * WHITE-BOX, no swipl: the table's margin after the flag is set (gd.atoms.margin).
# UNVERIFIED on the kernel: gate decides (nothing was run when these rows were written): every kernel answer.
# KNOWN DIFFERENCE (pinned, not hidden): swipl lowers `statistics(agc, _)` after a margin is spent; the kernel's agc statistic stays 0 (no collector),
# so no row here asks for a collection to happen.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"`set_prolog_flag(agc_margin, V)`."
_ag_set(v) = _rf("set_prolog_flag", _rs("agc_margin"), v)
"`current_prolog_flag(agc_margin, V)`."
_ag_cur(v) = _rf("current_prolog_flag", _rs("agc_margin"), v)
"`catch(Goal, error(E, _), R = E)` with R the variable `r` and E, `_` the variables 5 and 6."
_ag_catch(g::_R, r::Int=1) =
    _rf("catch", g, _rf("error", _rv(5), _rv(6)), _rf("=", _rv(r), _rv(5)))
_ag_row(n::Int, body::_R) = (_rf("ag$n", _rv(1)), body)

const _AG_CLAUSES = Tuple{_R, Union{Nothing, _R}}[
    # ag1: the default, from the atom table's margin (pl-atom.c initAtoms: 10000; KNOWN DIFFERENCE: 0 here, step S13G1B)
    _ag_row(1, _ag_cur(_rv(1))),
    # ag2: a set value is read back (GD->atoms.margin = i); the flag is restored
    _ag_row(2, _rconj(_ag_set(_rg(5)), _ag_cur(_rv(1)), _ag_set(_rg(10000)))),
    # ag3: a negative value is domain_error(not_less_than_zero,-1) (10.1.21, pl-prologflag.c; 10.1.20: representation_error(size_t)) and leaves the flag as it was
    _ag_row(3, _ag_catch(_ag_set(_rg(-1)))),
    _ag_row(4, _rconj(_ag_catch(_ag_set(_rg(-1)), 2), _ag_cur(_rv(1)))),
    # ag5: 0 is accepted (it disables all AGC) and read back; restored
    _ag_row(5, _rconj(_ag_set(_rg(0)), _ag_cur(_rv(1)), _ag_set(_rg(10000)))),
    # ag6: a non-integer is a type error before anything is stored
    _ag_row(6, _ag_catch(_ag_set(_rs("a")))),
    # ag7: the second set wins; restored
    _ag_row(
        7,
        _rconj(_ag_set(_rg(7)), _ag_set(_rg(123456)), _ag_cur(_rv(1)), _ag_set(_rg(10000)))
    ),
    # ag8 leaves the flag at 77 (ag9 restores it): the white-box testset reads the atom table between the two
    _ag_row(8, _rconj(_ag_set(_rg(77)), _rf("=", _rv(1), _rs("ok")))),
    _ag_row(9, _rconj(_ag_set(_rg(10000)), _rf("=", _rv(1), _rs("ok"))))
]
const _AG_GOALS = _R[_rf("ag$n", _rv(1)) for n in 1:7]
# swipl 10.1.20 (probed): 10000; 5; representation_error(size_t); 10000 (after the refused -1); 0; type_error(integer,a); 123456
const _AG_PINNED_SCALARS = Dict(
    1 => "ag1(0) det", 2 => "ag2(5) det", 5 => "ag5(0) det", 7 => "ag7(123456) det"
)

@testset "ATOMGC: agc_margin is settable and read back (pl-prologflag.c set_flag_value)" begin
    kl = _rlines(_rdb(_AG_CLAUSES), _AG_GOALS)
    @test length(kl) == 2 * length(_AG_GOALS)          # one answer and `end` per row
    for (n, line) in _AG_PINNED_SCALARS
        @test kl[2n - 1] == line
        @test kl[2n] == "end"
    end
    @test occursin("domain_error(not_less_than_zero,-1)", kl[5])    # ag3 (10.1.21)
    @test kl[8] == "end"
    @test kl[7] == "ag4(10000) det"                           # the refused -1 stored nothing
    @test occursin("type_error(integer,a)", kl[11])           # ag6
    if !_R_SWIPL
        @info "ATOMGC DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        sl = _rswipl(_AG_CLAUSES, _AG_GOALS)
        @test !isempty(sl)
        @test sl[1] == "ag1(10000) det"                       # the default margin, the known difference
        live = setdiff(2:length(sl), 5)                       # ag3 changed in 10.1.21
        @test length(sl) == length(kl) && sl[live] == kl[live]
    end
end

@testset "ATOMGC: set_prolog_flag(agc_margin) stores GD->atoms.margin" begin
    db = _rdb(_AG_CLAUSES)
    gd = db.gd
    @test gd.atoms.margin == 0
    kl = _rlines(db, _R[_rf("ag8", _rv(1))])
    @test kl == ["ag8(ok) det", "end"]
    @test gd.atoms.margin == 77                         # the table's margin, not only the flag's record
    kl = _rlines(db, _R[_rf("ag9", _rv(1))])
    @test kl == ["ag9(ok) det", "end"]
    @test gd.atoms.margin == 10000
end
