# ORIGINAL: S13DIVDICT1: the overflow codes of pl-dict.c's unifying helpers and the flags of its `unify_ptrs` calls (swipl-devel 18168e629eab).
# allow-new-artifact: S13DIVDICT1, white-box rows no Prolog goal can ask: what a dict predicate does when a unification finds the global stack full
# test/core_lang/test_s13divdict1_wb.jl
#   Expected values: the C text. `unify_tags`, `partial_unify_dict`, `unify_left_dict` and `select_dict` unify with ALLOW_RETCODE and answer the
#   overflow; their predicates call `makeMoreStackSpace(rc, ALLOW_GC|ALLOW_SHIFT)` and retry. is_dict/2, get_dict/3, get_dict/5 and del_dict/4 unify
#   with ALLOW_GC|ALLOW_SHIFT. So each predicate here collects once and then succeeds; swipl has no goal that shows it.
# UNVERIFIED: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-dict.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _DD_CTX = LK.control_t{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_dd_atom(ld, s::String) = LK._atom_word!(ld, _rs(s))

"A fresh engine with a foreign frame open."
function _dd_engine()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    LK.PL_open_foreign_frame(db.ld)
    return db.ld
end

"The slot word of a fresh attributed variable."
function _dd_attvar(ld)
    t = LK.PL_new_term_ref(ld)
    x = LK._slot_new_var!(ld, t + 1)
    LK.put_new_attvar(ld, x, _dd_atom(ld, "a"), (LK.DU_WORD, _dd_atom(ld, "v"), 0))
    return ld.slots[t + 1]
end

"The word of the dict `tag{k: value}`; `tag` and `value` are cell words (0: an unbound cell)."
function _dd_dict(ld, tag, value)
    q = LK.allocGlobalCells!(ld, 4)
    ld.gstack[q] = LK.dict_functor(ld, 1)
    ld.gstack[q + 1] = tag
    ld.gstack[q + 2] = value
    ld.gstack[q + 3] = _dd_atom(ld, "k")
    return LK.consPtr(q, LK.TAG_COMPOUND | LK.STG_GLOBAL)
end

"Fill the global stack: one cell less is left than the binding of an attributed variable asks for."
function _dd_fill!(ld)::Nothing
    room = LK.BIND_GLOBAL_SPACE - 1
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - room)
    @assert LK._globalMax(ld) - ld.gTop == room
    return nothing
end

_dd_word(ld, t) = LK._deref_loc(ld, -(t + 1))[2]
_dd_collections(ld) = ld.gc.stats.totals.collections

@testset "S13DIVDICT1: a dict helper answers the overflow of a unification" begin
    for helper in (
        LK.unify_left_dict, LK.partial_unify_dict,
        (ld, d1, d2) -> LK.select_dict(ld, d1, d2, false)
    )
        ld = _dd_engine()
        v = _dd_attvar(ld)
        d1 = _dd_dict(ld, 0, v)
        d2 = _dd_dict(ld, 0, _dd_atom(ld, "c"))
        e1 = _dd_dict(ld, v, _dd_atom(ld, "c"))             # the tags do it: a{k:c} against V{k:c}
        e2 = _dd_dict(ld, _dd_atom(ld, "a"), _dd_atom(ld, "c"))
        _dd_fill!(ld)
        @test helper(ld, d1, d2) === LK.GLOBAL_OVERFLOW
        @test helper(ld, e1, e2) === LK.GLOBAL_OVERFLOW
        @test ld.exception_term == 0
    end
end

@testset "S13DIVDICT1: $name collects and unifies again" for (name, args, call, v) in (
    # (the arguments from the words V, k, c, the dicts c{k:c} and _{k:V}; the argument that holds V, or 0)
    ("is_dict/2", (V, k, c, dc, dv) -> (dc, V), LK.pl_is_dict2_va, 2),
    ("get_dict/3", (V, k, c, dc, dv) -> (k, dc, V), LK.pl_get_dict3_va, 3),
    ("get_dict/3 (key unbound)", (V, k, c, dc, dv) -> (0, dc, V), LK.pl_get_dict3_va, 3),
    ("get_dict/5", (V, k, c, dc, dv) -> (k, dc, V, 0, k), LK.pl_get_dict5_va, 3),
    ("del_dict/4", (V, k, c, dc, dv) -> (k, dc, V, 0), LK.pl_del_dict4_va, 3),
    ("select_dict/3", (V, k, c, dc, dv) -> (dv, dc, 0), LK.pl_select_dict3_va, 0),
    (":</2", (V, k, c, dc, dv) -> (dv, dc), LK.pl_unify_left_dict2_va, 0),
    (">:</2", (V, k, c, dc, dv) -> (dc, dv), LK.pl_punify_dict2_va, 0)
)
    ld = _dd_engine()
    V = _dd_attvar(ld)
    k, c = _dd_atom(ld, "k"), _dd_atom(ld, "c")
    ws = args(V, k, c, _dd_dict(ld, c, c), _dd_dict(ld, 0, V))
    vt = LK.PL_new_term_ref(ld)
    ld.slots[vt + 1] = V
    a = LK.PL_new_term_refs(ld, length(ws))
    for (i, w) in enumerate(ws)
        w == 0 || (ld.slots[a + i] = w)
    end
    _dd_fill!(ld)
    ld.statistics.inferences += 1                           # makeMoreStackSpace: no second collection at one inference count
    n = _dd_collections(ld)
    @test call(ld, a, length(ws), _DD_CTX) == LK.FTRUE
    @test _dd_collections(ld) == n + 1
    @test _dd_word(ld, vt) == c
    v == 0 || @test _dd_word(ld, a + v - 1) == c
    @test ld.exception_term == 0
end
