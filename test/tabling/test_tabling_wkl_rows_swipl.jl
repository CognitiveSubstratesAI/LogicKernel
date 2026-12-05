# ORIGINAL: SURGE-S2's gate — the `$tbl_wkl_*` foreign predicates of pl-tabling.c (src/pl-tabling.jl: `$tbl_wkl_done/1`, `$tbl_wkl_is_false/1`,
# `$tbl_wkl_answer_trie/2`, `$tbl_wkl_table/2`, `$tbl_wkl_add_suspension/2`) as white-box rows on hand-built worklists; upstream has no such test.
# test/tabling/test_tabling_wkl_rows_swipl.jl — on every term type (the term interface is reached through term_under_test.jl).
#
# What the rows read, and why white-box: these predicates take the HANDLE of a worklist (an integer, `tbl_pointer!`), and the Prolog rows of
# test_tabling_worklist_swipl.jl / test_tabling_wfs_swipl.jl reach them only through a whole tabled program. The rows here read each branch
# of the C directly on a worklist built by hand (`new_worklist`, `wkl_append_right`), the way test_tabling_worklist_swipl.jl's white-box
# rows read `$tbl_wkl_make_follower`. `$tbl_wkl_add_answer/4`, `$tbl_wkl_negative/1` and `$tbl_propagate_start/end` have Prolog rows
# there (test_tabling_answers_swipl.jl, test_tabling_wfs_swipl.jl, test_tabling_tb7rows_swipl.jl) and are not repeated.
#   * Expected values are read off pl-tabling.c at the pin (swipl-devel 18168e62), each row naming the lines: no goal of swipl reaches a
#     worklist by hand, so no swipl answer exists for them (a hand-written value, with its reason, as the rules ask).
#   * UNVERIFIED on the kernel (nothing was run when the file was written): every expected value; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _WK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data and the foreign context of a first call."
function _wk_env()
    gd = LK.PL_global_data{_WK}()
    ld = LK.PL_local_data{_WK}(gd)
    return gd, ld, LK.foreign_context{_WK}(LK.FRG_FIRST_CALL, UInt(0), nothing)
end

"A worklist for a fresh answer trie of `gd` (the trie is `gd.tries[wl.table]`), in a fresh component, its clusters `kinds` linked in that order."
function _wk_wl(gd, ld, kinds::Vector{Int}=Int[])
    tr = LK.trie_create(_WK)
    LK.trie_serial!(gd, tr)
    wl = LK.new_worklist(ld, tr)
    wl.component = LK.tbl_component{_WK}()
    cs = [LK.cluster{_WK}(k) for k in kinds]
    for c in cs
        LK.wkl_append_right(wl, c)
    end
    return tr, wl, cs
end

"The pending exception's formal term (the first argument of `error/2`) shown as its principal functor's text, cleared; `none` without one."
function _wk_formal(ld)::String
    ld.exception_term == 0 && return "none"
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    f = child(ball, 2)
    return sym_text(child(f, 1))
end

"Call the varargs predicate `f` with `n` argument references; the first is bound to the integer `h`. Returns `(rc, a)` inside the frame `fid`."
function _wk_call(f, ld, ctx, h::Integer, n::Int)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, n)
    LK.PL_put_int64(ld, a, Int(h))
    rc = f(ld, a, n, ctx)
    return rc, a, fid
end

# pl-tabling.c:5361-5367: `get_worklist(A1, &wl) && worklist_work_done(wl)`; worklist_work_done (:4069-4072) is
# `!wl->riac || !wl->riac->next`.
@testset "\$tbl_wkl_done/1 follows worklist_work_done (pl-tabling.c:5361-5367)" begin
    gd, ld, ctx = _wk_env()
    # no cluster at all: no riac, so the work is done
    _, wl0, _ = _wk_wl(gd, ld)
    h0 = LK.tbl_pointer!(ld, wl0)
    rc, _, fid = _wk_call(LK.pl_tbl_wkl_done1_va, ld, ctx, h0, 1)
    @test rc == LK.FTRUE
    LK.PL_close_foreign_frame(ld, fid)
    # an answer cluster left of a suspension cluster, riac on it: work left, the predicate fails
    _, wl1, (acp, scp) = _wk_wl(gd, ld, [LK.CLUSTER_ANSWERS, LK.CLUSTER_SUSPENSIONS])
    wl1.riac = acp
    @test LK.wl_has_work(wl1)
    rc, _, fid = _wk_call(LK.pl_tbl_wkl_done1_va, ld, ctx, LK.tbl_pointer!(ld, wl1), 1)
    @test rc == LK.FFALSE
    LK.PL_close_foreign_frame(ld, fid)
    # the same clusters, riac on the rightmost answer cluster with nothing to its right: done
    _, wl2, (a2,) = _wk_wl(gd, ld, [LK.CLUSTER_ANSWERS])
    wl2.riac = a2
    rc, _, fid = _wk_call(LK.pl_tbl_wkl_done1_va, ld, ctx, LK.tbl_pointer!(ld, wl2), 1)
    @test rc == LK.FTRUE
    LK.PL_close_foreign_frame(ld, fid)
    # a handle that names no worklist: `get_worklist` raises type_error(worklist, _) and the predicate fails (pl-tabling.c:4409-4422)
    rc, _, fid = _wk_call(LK.pl_tbl_wkl_done1_va, ld, ctx, 987654, 1)
    @test rc == LK.FFALSE
    @test _wk_formal(ld) == "type_error"
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-tabling.c:5392-5405: `if get_worklist(A1, &wl) { assert(wl->negative); return wl->neg_delayed && !wl->has_answers; } return false`.
@testset "\$tbl_wkl_is_false/1 reads neg_delayed and has_answers (pl-tabling.c:5392-5405)" begin
    gd, ld, ctx = _wk_env()
    _, wl, _ = _wk_wl(gd, ld)
    wl.negative = true                       # the assert of the C
    h = LK.tbl_pointer!(ld, wl)
    for (nd, ha, want) in (
        (true, false, LK.FTRUE),             # the negation was delayed, no unconditional answer: true
        (true, true, LK.FFALSE),             # an unconditional answer: false
        (false, false, LK.FFALSE),           # the negation was not delayed: false
        (false, true, LK.FFALSE)
    )
        wl.neg_delayed = nd
        wl.has_answers = ha
        rc, _, fid = _wk_call(LK.pl_tbl_wkl_is_false1_va, ld, ctx, h, 1)
        @test rc == want
        LK.PL_close_foreign_frame(ld, fid)
    end
    rc, _, fid = _wk_call(LK.pl_tbl_wkl_is_false1_va, ld, ctx, 987654, 1)
    @test rc == LK.FFALSE && _wk_formal(ld) == "type_error"
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-tabling.c:5411-5419 and :6935-6942: both unify A2 with the symbol of `wl->table` (`$tbl_wkl_answer_trie/2`, `$tbl_wkl_table/2`).
@testset "\$tbl_wkl_answer_trie/2 and \$tbl_wkl_table/2 unify the answer trie of the worklist (pl-tabling.c:5411-5419, 6935-6942)" begin
    gd, ld, ctx = _wk_env()
    for f in (LK.pl_tbl_wkl_answer_trie2_va, LK.pl_tbl_wkl_table2_va)
        tr, wl, _ = _wk_wl(gd, ld)
        other, _, _ = _wk_wl(gd, ld)
        h = LK.tbl_pointer!(ld, wl)
        rc, a, fid = _wk_call(f, ld, ctx, h, 2)       # `a + 1` unbound: unified with the trie's symbol
        @test rc == LK.FTRUE
        @test LK.get_trie(gd, ld, a + 1) === tr
        LK.PL_close_foreign_frame(ld, fid)
        # A2 bound to the symbol of ANOTHER trie: the unification fails
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_int64(ld, a, h)
        @test LK.unify_trie(gd, ld, a + 1, other)
        @test f(ld, a, 2, ctx) == LK.FFALSE
        LK.PL_close_foreign_frame(ld, fid)
        # a handle that names no worklist
        rc, _, fid = _wk_call(f, ld, ctx, 987654, 2)
        @test rc == LK.FFALSE && _wk_formal(ld) == "type_error"
        LK.PL_close_foreign_frame(ld, fid)
    end
end

# pl-tabling.c:5265-5276 with wkl_add_suspension (:4173-4193): `potentially_add_to_global_worklist`; the tail suspension cluster takes the new
# suspension, else a new suspension cluster goes to the right and, when its left neighbour is an answer cluster, riac is that neighbour.
@testset "\$tbl_wkl_add_suspension/2 appends to the tail suspension cluster or makes one (pl-tabling.c:5265-5276, 4173-4193)" begin
    gd, ld, ctx = _wk_env()
    function add!(wl, build)
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 2)
        build(a)
        rc = LK.pl_tbl_wkl_add_suspension2_va(ld, a, 2, ctx)
        LK.PL_close_foreign_frame(ld, fid)
        return rc
    end
    # an empty worklist: a suspension cluster is made, the worklist is scheduled on its component, riac stays unset
    _, wl, _ = _wk_wl(gd, ld)
    h = LK.tbl_pointer!(ld, wl)
    @test !wl.in_global_wl
    @test add!(wl, a -> (LK.PL_put_int64(ld, a, h); LK.PL_put_int64(ld, a + 1, 7))) == LK.FTRUE
    @test wl.tail !== nothing && wl.tail.type == LK.CLUSTER_SUSPENSIONS && length(wl.tail.suspensions) == 1
    @test wl.head === wl.tail && wl.riac === nothing
    @test wl.in_global_wl && length(wl.component.worklist.members) == 1
    @test !wl.tail.suspensions[1].is_tnot
    # a second suspension joins the same tail cluster
    c1 = wl.tail
    @test add!(wl, a -> (LK.PL_put_int64(ld, a, h); LK.PL_put_int64(ld, a + 1, 8))) == LK.FTRUE
    @test wl.tail === c1 && length(c1.suspensions) == 2
    @test length(wl.component.worklist.members) == 1          # scheduled once
    # the `tnot(Handle)` form marks the suspension as a tnot one (tnot_get_worklist, pl-tabling.c:4425-4453)
    function tnot!(a)
        LK.PL_unify_functor(ld, a, lk_sym(_WK, :tnot), 1)
        x = LK.PL_new_term_ref(ld)
        LK._PL_get_arg(ld, 1, a, x)
        LK.PL_unify_integer(ld, x, h)
        LK.PL_put_int64(ld, a + 1, 9)
    end
    @test add!(wl, tnot!) == LK.FTRUE
    @test length(c1.suspensions) == 3 && c1.suspensions[3].is_tnot
    # an answer cluster alone: the suspension cluster goes to its right and riac is the answer cluster (:4188-4191)
    _, wl2, (acp,) = _wk_wl(gd, ld, [LK.CLUSTER_ANSWERS])
    h2 = LK.tbl_pointer!(ld, wl2)
    @test add!(wl2, a -> (LK.PL_put_int64(ld, a, h2); LK.PL_put_int64(ld, a + 1, 5))) == LK.FTRUE
    @test wl2.head === acp && wl2.tail !== acp && wl2.tail.type == LK.CLUSTER_SUSPENSIONS && acp.next === wl2.tail
    @test wl2.riac === acp && LK.wl_has_work(wl2)
    # a handle that names no worklist: type_error(worklist, _), the predicate fails
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_int64(ld, a, 987654)
    LK.PL_put_int64(ld, a + 1, 5)
    @test LK.pl_tbl_wkl_add_suspension2_va(ld, a, 2, ctx) == LK.FFALSE
    @test _wk_formal(ld) == "type_error"
    LK.PL_close_foreign_frame(ld, fid)
end
