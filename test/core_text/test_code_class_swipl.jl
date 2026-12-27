# ORIGINAL: pl-read.c `$code_class/2` (PRED_IMPL "$code_class", 2) and PL_toupper, PL_tolower, PL_totitle (class-A/B rows of the
# frozen port queue, audit D-1331 row 25) against a LIVE swipl; upstream's own tests of these run when plunit runs (R2), so this
# file shadows no upstream path.
# test/core_text/test_code_class_swipl.jl — on every term type:
#   * a differential against swipl for `'$code_class'(+Code, +Category)`: the 32 code points of `_CC_TABLE` (layout, symbol, solo,
#     punct, upper, id_start, id_continue, invalid: the classes of each, in that order) and the 16 error rows (an unbound or
#     non-code first argument, a negative, too large and surrogate code, a float, an atom of two characters, `end_of_file`, an
#     unbound, non-atom or unknown category), and the one-character atom, string and list that are accepted as a code.
#   * the kernel's side alone (also where swipl is absent: Pkg.test): the answers of swipl 10.1.20, probed 2026-12-08 (the pin is
#     18168e62; the class predicates are the same table). The row with a string in the error ball is in the differential only.
#   * `PL_toupper`/`PL_tolower` on 18 code points against swipl's `upcase_atom/2`/`downcase_atom/2` (pins from 10.1.20), and
#     `PL_totitle` (not queryable from swipl: pinned against upstream's titlecase letters 0x1c4..0x1cc and the uppercase elsewhere).
#   * UNRUN: written without a Julia run (edit-only lane); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _CC_PROG = """
cct(C, Ks) :- findall(K, ( member(K, [layout, symbol, solo, punct, upper, id_start, id_continue, invalid]), '\$code_class'(C, K) ), Ks).
cce(G, R) :- catch(( G -> R = true ; R = false ), error(F, _), R = F).
ce_atom(R) :- cce('\$code_class'(foo, layout), R).
ce_cat(R) :- cce('\$code_class'(0'a, foo), R).
ce_cat_int(R) :- cce('\$code_class'(0'a, 1), R).
ce_code_var(R) :- cce('\$code_class'(_, layout), R).
ce_cat_var(R) :- cce('\$code_class'(0'a, _), R).
ce_both(R) :- cce('\$code_class'(_, 1), R).
ce_both2(R) :- cce('\$code_class'(ab, 1), R).
ce_neg(R) :- cce('\$code_class'(-1, layout), R).
ce_big(R) :- cce('\$code_class'(1114112, layout), R).
ce_float(R) :- X is 1.5, cce('\$code_class'(X, layout), R).
ce_string1(R) :- cce('\$code_class'("a", layout), R).
ce_atom1(R) :- cce('\$code_class'(a, layout), R).
ce_atom2(R) :- cce('\$code_class'(ab, layout), R).
ce_surrogate(R) :- cce('\$code_class'(55296, layout), R).
ce_cat_nil(R) :- cce('\$code_class'(0'a, []), R).
ce_eof(R) :- cce('\$code_class'(end_of_file, layout), R).
ce_list1(R) :- cce('\$code_class'([0'a], layout), R).
ce_cat_string(R) :- cce('\$code_class'(0'a, "layout"), R).
"""

# the classes of each code, swipl 10.1.20 (probed 2026-12-08, `'$code_class'(C, K)` over the 8 classes)
const _CC_TABLE = (
    (0, "[invalid]"),
    (10, "[layout]"),
    (32, "[layout]"),
    (33, "[solo]"),
    (34, "[]"),
    (36, "[symbol]"),
    (37, "[solo]"),
    (39, "[]"),
    (40, "[punct]"),
    (43, "[symbol]"),
    (44, "[punct]"),
    (45, "[symbol]"),
    (46, "[symbol]"),
    (49, "[id_continue]"),
    (59, "[solo]"),
    (65, "[upper,id_start,id_continue]"),
    (92, "[symbol]"),
    (95, "[upper,id_start,id_continue]"),
    (96, "[]"),
    (97, "[id_start,id_continue]"),
    (124, "[punct]"),
    (127, "[invalid]"),
    (160, "[invalid]"),
    (201, "[upper,id_start,id_continue]"),
    (233, "[id_start,id_continue]"),
    (945, "[id_start,id_continue]"),
    (1632, "[id_continue]"),
    (8232, "[layout]"),
    (8704, "[solo]"),
    (12288, "[invalid]"),
    (66560, "[upper,id_start,id_continue]"),
    (128512, "[solo]")
)

# the error rows (the formal of `error(F, _)`); `ce_cat_string` has a string in its ball: the differential only
const _CC_ERR_PINS = (
    ("ce_atom", "type_error(character,foo)"),
    ("ce_cat", "domain_error(category,foo)"),
    ("ce_cat_int", "type_error(atom,1)"),
    ("ce_code_var", "instantiation_error"),
    ("ce_cat_var", "instantiation_error"),
    ("ce_both", "instantiation_error"),             # the code is asked for first, the category not at all
    ("ce_both2", "type_error(character,ab)"),
    ("ce_neg", "type_error(character_code,-1)"),
    ("ce_big", "type_error(character_code,1114112)"),
    ("ce_float", "type_error(character,1.5)"),
    ("ce_string1", "false"),
    ("ce_atom1", "false"),
    ("ce_atom2", "type_error(character,ab)"),
    ("ce_surrogate", "type_error(character_code,55296)"),
    ("ce_cat_nil", "domain_error(category,[])"),
    ("ce_eof", "type_error(character,end_of_file)"),
    ("ce_list1", "false")
)
const _CC_ERR_GOALS = (first.(_CC_ERR_PINS)..., "ce_cat_string")

"A database holding `_CC_PROG` ."
function _cc_db()::_RDB
    db = _RDB()
    f = joinpath(mktempdir(), "cc.pl")
    write(f, _CC_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @assert st === :ok "test_code_class_swipl: the program did not load: $st"
    return db
end

_cc_tab_goals() = _R[_rf("cct", _rg(c), _rv(60)) for (c, _) in _CC_TABLE]

@testset "\$code_class/2 on 32 code points, as swipl" begin
    goals = _cc_tab_goals()
    ours = _rlines(_cc_db(), goals)
    @test count(==("end"), ours) == length(goals)
    @test !any(l -> startswith(l, "exception("), ours)
    for (c, ks) in _CC_TABLE
        @test "cct($c,$ks) det" in ours
    end
    if _R_SWIPL
        theirs = _rswipl(Tuple{_R, Union{Nothing, _R}}[], goals; extra=_CC_PROG)
        @test ours == theirs
        ours == theirs || @info "\$code_class table differential" ours theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

@testset "\$code_class/2 errors, as swipl" begin
    goals = _R[_rf(n, _rv(60)) for n in _CC_ERR_GOALS]
    ours = _rlines(_cc_db(), goals)
    @test count(==("end"), ours) == length(goals)
    @test !any(l -> startswith(l, "exception("), ours)
    for (g, r) in _CC_ERR_PINS
        @test "$g($r) det" in ours
    end
    if _R_SWIPL
        theirs = _rswipl(Tuple{_R, Union{Nothing, _R}}[], goals; extra=_CC_PROG)
        @test ours == theirs
        ours == theirs || @info "\$code_class error differential" ours theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# PL_toupper / PL_tolower: (code, upper, lower) from swipl 10.1.20's upcase_atom/2 and downcase_atom/2 (probed 2026-12-08)
const _CC_CASE = (
    (97, 65, 97), (122, 90, 122), (65, 65, 97), (49, 49, 49), (233, 201, 233),
    (223, 223, 223),
    (454, 452, 454), (453, 452, 454), (452, 452, 454), (963, 931, 963), (962, 931, 962),
    (305, 73, 305), (66600, 66560, 66600), (66560, 66560, 66600), (8560, 8544, 8560),
    (255, 376, 255), (376, 376, 255), (7838, 7838, 223)
)

@testset "PL_toupper, PL_tolower, PL_totitle" begin
    for (c, u, l) in _CC_CASE
        @test LK.PL_toupper(c) == u
        @test LK.PL_tolower(c) == l
        @test LK.PL_toupper(c) == LK.pl_toupper(c)
        @test LK.PL_tolower(c) == LK.pl_tolower(c)
        @test LK.PL_totitle(c) == LK.pl_totitle(c)
    end
    # titlecase: the digraph letters have their own (upstream's UnicodeData: 1C4 DZ-caron, 1C5 Dz-caron, 1C6 dz-caron)
    @test LK.PL_totitle(Int(0x1c4)) == 0x1c5
    @test LK.PL_totitle(Int(0x1c5)) == 0x1c5
    @test LK.PL_totitle(Int(0x1c6)) == 0x1c5
    # elsewhere the title case is the upper case
    @test LK.PL_totitle(97) == 65
    @test LK.PL_totitle(49) == 49
    @test LK.PL_totitle(233) == 201
    if _R_SWIPL
        codes = join((string(c) for (c, _, _) in _CC_CASE), ", ")
        main_text = """
        main :- forall(member(C, [$codes]),
                       ( char_code(A, C), upcase_atom(A, U), downcase_atom(A, D), char_code(U, UC), char_code(D, DC),
                         format("~d ~d ~d~n", [C, UC, DC]) )).
        """
        theirs = _rswipl(Tuple{_R, Union{Nothing, _R}}[], _R[]; main_text)
        @test theirs ==
            ["$c $(LK.PL_toupper(c)) $(LK.PL_tolower(c))" for (c, _, _) in _CC_CASE]
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end
