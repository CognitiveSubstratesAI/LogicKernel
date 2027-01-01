# ORIGINAL: white-box tests of the stack collector's DRIVER (G1-GC G1-6c: src/pl-gcdriver.jl; upstream's pl-gc.c `garbageCollect`, `gcEnsureSpace`,
# `get_vmi_state`, `restore_vmi_state`, `tight`, `shiftTightStacks`); swipl shows a collection only through its own statistics, so nothing here consults swipl.
# allow-new-artifact: G1-6c, the test of the driver (src/pl-gcdriver.jl), after test/core_lang/test_gc_mark.jl and test_gc_sweep.jl
# test/core_lang/test_gc_driver.jl — `garbageCollect` on live engines, each result compared with an INDEPENDENT reader:
#   * the reader (`_gd_view`) walks the heap words from a root slot with TAGS ONLY (no mark bit, no kernel collector code) and names a variable by its
#     first occurrence, so the view of a term is the same before and after the cells moved; every comparison reads both sides through that ONE extractor,
#     both non-empty (the views have nodes), and a deliberate corruption of a live cell MUST change the view (the comparison can fail);
#   * a term built BELOW the live ones and then dropped is the dead list: `gTop` shrinks by at least its cells, the live views are identical, exactly one
#     statistics record is written (the ring index advances once, one more collection in the totals, `global_after < global_before`), a second collection
#     of the collected heap moves nothing;
#   * the flags: `mark_bar` (`NO_MARK_BAR` restored, a bar below the new top kept, a bar above it clamped), the pending `SIG_GC` cleared and `SIG_TUNE_GC`
#     kept, `blocked`/`active`/`lTop`/the foreign-frame chain as they were, `gc.inferences`;
#   * the declines (blocked, the `gc` flag off, a query inside the VM without G1-2b's `vmi_state_of` callback) answer `BOOLEX_FALSE` and leave every word
#     and the statistics ring as they were; with a callback a live query collects and its answers stay those of a run without a collection;
#   * `gc_force` (FAKE_GC's model) at the audited safe points of a small program: the answers are the same with and without it;
#   * `gcEnsureSpace`, `tight`, `shiftTightStacks!`, `clear_unused_stack` and the VM state, by the numbers of their upstream formulas;
#   * a corrupted engine (an environment frame no query owns) MUST make the driver throw, and the engine stays unblocked.
# No row consults swipl, so no testset can run without an assertion.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_gd_atom(ld, n) = LK._atom_word!(ld, _rs(n))

# ---- the independent reader: tags only, variables numbered by first occurrence ----
"The term the word `w` names, as nested tuples: `(:var, k)`, `(:val, value)`, `(:cmp, functor word, [args])`, `(:w, word)` (an atom or a small integer)."
function _gd_word(ld, w::UInt64, vars::Dict{Int, Int}, depth::Int)
    depth > 400 && error("_gd_word: deeper than 400 (a cycle?)")
    w &= LK.VALUE_MASK
    if LK.isRef(w) && LK.storage(w) == LK.STG_GLOBAL
        return _gd_cell(ld, LK.unRef(w), vars, depth + 1)
    elseif LK._is_vword(w)
        return (:val, lk_value(ld.vtable[LK.valPtr(w)]))
    elseif LK._is_gcompound(w)
        f = LK.valPtr(w)
        fw = ld.gstack[f] & LK.VALUE_MASK
        n = LK.arityFunctor(ld.functors, fw)
        return (:cmp, fw, Any[_gd_cell(ld, f + i, vars, depth + 1) for i in 1:n])
    elseif LK.isAtomW(w) || LK.isTaggedIntW(w)
        return (:w, w)
    end
    return (:other, w)
end

"The term the global cell `p` holds: an unbound cell (zero, or a self reference) is a variable named by its first occurrence."
function _gd_cell(ld, p::Int, vars::Dict{Int, Int}, depth::Int)
    c = ld.gstack[p] & LK.VALUE_MASK
    if c == 0 || c == LK.makeRefG(p)
        return (:var, get!(vars, p, length(vars) + 1))
    end
    return _gd_word(ld, c, vars, depth)
end

"The views of the `n` term references from `t` (slots `t + 1 .. t + n`), one variable numbering over all of them."
function _gd_views(ld, t::Int, n::Int)::Vector{Any}
    vars = Dict{Int, Int}()
    return Any[_gd_word(ld, ld.slots[t + i], vars, 0) for i in 1:n]
end

"The number of nodes of a view."
_gd_nodes(v)::Int = v[1] === :cmp ? 1 + sum(_gd_nodes, v[3]; init=0) : 1

"The stacks as they are: every word, the tops, the bar, the foreign-frame chain."
_gd_snap(ld) = (
    gtop=ld.gTop, g=copy(ld.gstack), s=copy(ld.slots), tr=copy(ld.trail),
    vbox=copy(ld.vbox),
    nvt=length(ld.vtable), ltop=ld.lTop, bar=ld.mark_bar, fli=ld.fli_context,
    nf=ld.nframes
)

"""
An engine with a DEAD term built first (its only root dropped) and the values of `vs` above it: `(ld, t, n0, dead_cells)`.
`dead_cells` are the cells no root reaches: the dead term's (`g0 + 1 .. g1`). A term reference is an unbound frame slot and owns no
global cell (pl-fli.c PL_new_term_refs: `setVar(*t++)` on the local stack), so the references add none.
"""
function _gd_engine(dead::_R, vs::Vector{_R})
    @assert !isempty(vs)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    n0 = length(ld.vtable)
    LK.PL_open_foreign_frame(ld)
    pvm = LK.PutVarMap()
    td = LK.PL_new_term_ref(ld)
    g0 = ld.gTop
    LK.putSlotValue!(ld, td + 1, dead, pvm)
    g1 = ld.gTop
    ld.slots[td + 1] = _gd_atom(ld, "gone")                     # the only root of the dead term dropped
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm2 = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm2)
    end
    return ld, t, n0, (g0 + 1):g1
end

"The standard heap of the rows: a dead term (a float, a string, nested compounds, a list) below two live roots sharing a variable."
function _gd_heap()
    dead = _rf(
        "dead", _rg(Int64(1)), _rf("dead2", _rg(7.25), _rg("gd-dead-string")), _rints(1:6)
    )
    X = _rv(1)
    live = _R[
        _rf("f", _rs("a"), X, _rf("g", X, _rg(Int64(3))), _rg(1234.5678)),
        _rf("h", _rg("gd-live"), _rints(1:5), X)
    ]
    return _gd_engine(dead, live)
end

"The compound a root word names (through references): its functor cell position."
function _gd_functor_cell(ld, w::UInt64)::Int
    w &= LK.VALUE_MASK
    while LK.isRef(w) && LK.storage(w) == LK.STG_GLOBAL
        w = ld.gstack[LK.unRef(w)] & LK.VALUE_MASK
    end
    @assert LK._is_gcompound(w)
    return LK.valPtr(w)
end

const _GD_GC = Int(LK.GC_USER)

@testset "dead list: gTop shrinks, the live views are identical, one statistics record, the stacks check" begin
    ld, t, n0, dead_cells = _gd_heap()
    @test length(dead_cells) >= 10
    before = _gd_views(ld, t, 2)
    @test length(before) == 2 && all(v -> v[1] === :cmp && _gd_nodes(v) >= 7, before)
    @test any(v -> v[1] === :var, Iterators.flatten(Any[b[3] for b in before]))      # the shared variable is read
    gtop0 = ld.gTop
    ltop0, fli0, nf0 = ld.lTop, ld.fli_context, ld.nframes
    st = ld.gc.stats
    i0, c0 = st.last_index, st.totals.collections
    @test LK.check_stacks!(ld) > 0
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.gTop < gtop0
    @test ld.gTop <= gtop0 - length(dead_cells)                 # every cell of the dropped term is gone
    after = _gd_views(ld, t, 2)
    @test !isempty(after) && after == before                    # the live terms read the same through the moved cells
    @test st.last_index == LK.STAT_NEXT_INDEX(i0)               # one record
    @test st.totals.collections == c0 + 1
    rec = LK.last_gc_stats(st)
    @test rec.global_before > 0 && rec.global_after < rec.global_before
    @test rec.reason == UInt64(LK.GC_USER)
    @test ld.gc.status.blocked == 0 && !ld.gc.status.active
    @test ld.shift_status.blocked == 0
    @test (ld.lTop, ld.fli_context, ld.nframes) == (ltop0, fli0, nf0)       # the frames the collection opened are closed
    @test LK.check_stacks!(ld) > 0                              # the collected heap is well formed
    @test !any(LK.is_marked, view(ld.gstack, 1:(ld.gTop)))      # no mark bit is left
    # a second collection of a collected heap moves nothing and writes its own record
    gtop1 = ld.gTop
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.gTop == gtop1
    @test _gd_views(ld, t, 2) == before
    @test st.last_index == LK.STAT_NEXT_INDEX(LK.STAT_NEXT_INDEX(i0)) &&
        st.totals.collections == c0 + 2
    # the comparison can fail: one live cell changed makes the views differ
    f = _gd_functor_cell(ld, ld.slots[t + 1])
    saved = ld.gstack[f + 1]
    ld.gstack[f + 1] = _gd_atom(ld, "gd-changed")
    @test _gd_views(ld, t, 2) != before
    ld.gstack[f + 1] = saved
    @test _gd_views(ld, t, 2) == before
end

@testset "a dead float and string leave the value table with their box cells, a live one stays readable" begin
    dead = _rf("d", _rg(2.5), _rg("gd-box-dead"), _rg(3.5))
    live = _R[_rf("l", _rg(1234.5678), _rg("gd-box-live"))]
    ld, t, n0, dead_cells = _gd_engine(dead, live)
    nv0 = length(ld.vtable)
    @test nv0 - n0 >= 5                                         # three dead boxes and two live ones
    before = _gd_views(ld, t, 1)
    @test _gd_nodes(before[1]) == 3 && count(a -> a[1] === :val, before[1][3]) == 2
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test length(ld.vtable) <= nv0 - 3                          # the three dead boxes are gone from the table
    @test _gd_views(ld, t, 1) == before                         # the values are read through the (possibly renumbered) table
    @test length(ld.vbox) >= 2                                  # the two live boxes are still listed
    @test all(b -> LK._is_vword(ld.gstack[b] & LK.VALUE_MASK), ld.vbox)           # every box cell is where the table says
    @test LK.check_stacks!(ld) > 0
end

# S13G1D. HAND-WRITTEN: swipl has no value table; a dead string's cells go with `compact_global` (pl-gc.c), so its stack does not grow in such a
# loop. A table that kept an entry for every dead box below a live one held 10^5 entries here, and each collection walked them all.
@testset "10^5 rounds that always hold their newest string leave a table of the live values only" begin
    ld, t, n0, _ = _gd_engine(
        _rs("none"), _R[_rf("old", _rg("gd-oldest"), _rg(2.25)), _rs("x")]
    )
    nlive = length(ld.vtable) - n0 + 1                          # the two old values and the newest string
    @test nlive == 3
    old = _gd_views(ld, t, 1)
    every, peak = 1000, 0
    for i in 1:100_000
        LK.putSlotValue!(ld, t + 2, _rf("new", _rg(string("round ", i))), LK.PutVarMap())
        if i % every == 0
            peak = max(peak, length(ld.vtable))
            LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE ||
                error("round $i: no collection")
        end
    end
    @test peak <= n0 + nlive + every
    @test length(ld.vtable) == length(ld.vbox) == length(ld.vblob) == n0 + nlive
    @test _gd_views(ld, t, 1) == old
    new = _gd_views(ld, t + 1, 1)[1]
    @test new[1] === :cmp && new[3] == Any[(:val, "round 100000")]
    @test ld.gblob == sum(ld.vblob)
    @test LK.check_stacks!(ld) > 0
end

@testset "the global variables are roots: an nb_ value survives and is relocated" begin
    ld, t, n0, dead_cells = _gd_heap()
    key = _gd_atom(ld, "gd_var")
    ld.gvar_nb_vars[key] = ld.slots[t + 2] & LK.VALUE_MASK       # the value of the second root is also a global variable's value
    ld.gvar_grefs = 1                                            # as nb_setval/2 counts it
    before = _gd_views(ld, t, 2)
    gv0 = _gd_word(ld, ld.gvar_nb_vars[key], Dict{Int, Int}(), 0)
    @test gv0[1] === :cmp && _gd_nodes(gv0) >= 5
    gtop0 = ld.gTop
    # drop the root: only the global variable keeps the term alive
    ld.slots[t + 2] = _gd_atom(ld, "dropped")
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.gTop < gtop0
    gv1 = _gd_word(ld, ld.gvar_nb_vars[key], Dict{Int, Int}(), 0)
    @test gv1[1] === :cmp && gv1[2] == gv0[2] && _gd_nodes(gv1) == _gd_nodes(gv0)
    @test _gd_views(ld, t, 1)[1] == before[1]                   # root 1's variable is numbered first, so it reads the same once the second root goes
    @test LK.check_stacks!(ld) > 0
end

@testset "mark_bar: NO_MARK_BAR is restored; a bar is a HEIGHT relocated to its rank (the marked cells at or below it)" begin
    # A bar is relocated through the saved bar of the foreign frame the collection opens (`gvars_to_term_refs`): `sweep_mark`
    # gives it the new height of the highest MARKED cell at or below it (pl-gc.c sweep_global_mark), so the expectation is
    # the RANK of the bar among the live cells, here computed from the build positions alone: every cell of the dropped
    # term (`dead_cells`) lies below the bar and every other cell of the heap is live.
    # NO_MARK_BAR before and after
    ld, t, n0, dead_cells = _gd_heap()
    ld.mark_bar = LK.NO_MARK_BAR
    before = _gd_views(ld, t, 2)
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.mark_bar == LK.NO_MARK_BAR
    @test _gd_views(ld, t, 2) == before
    # a bar of 1 stays 1
    ld, t, n0, dead_cells = _gd_heap()
    ld.mark_bar = 1
    before = _gd_views(ld, t, 2)
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.gTop > 1 && ld.mark_bar == 1
    @test _gd_views(ld, t, 2) == before
    # a bar at the old top: its rank is the new top (every live cell is at or below it)
    ld, t, n0, dead_cells = _gd_heap()
    gtop0 = ld.gTop
    ld.mark_bar = gtop0
    before = _gd_views(ld, t, 2)
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.gTop < gtop0
    @test ld.gTop == gtop0 - length(dead_cells)                 # the model: the dead cells are exactly the dropped term's
    @test ld.mark_bar == gtop0 - length(dead_cells)             # its rank: all dead cells are below it
    @test ld.mark_bar == ld.gTop && ld.mark_bar < gtop0
    @test _gd_views(ld, t, 2) == before
    # a bar one cell below the old top: its rank is one below the new top (the top cell is live and above the bar)
    ld, t, n0, dead_cells = _gd_heap()
    gtop0 = ld.gTop
    bar_in = gtop0 - 1
    @test bar_in > last(dead_cells)                             # the dropped term lies wholly below the bar
    ld.mark_bar = bar_in
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test ld.gTop == gtop0 - length(dead_cells)
    @test ld.mark_bar == bar_in - length(dead_cells)            # the rank (was `min(bar, gTop)`: a clamp is not what the collector does)
    @test ld.mark_bar == ld.gTop - 1
    @test ld.mark_bar <= ld.gTop
    @test ld.gc.status.blocked == 0 && !ld.gc.status.active
end

# G1GC6C-B1 (the driver's own bar for the NO_MARK_BAR case). pl-gc.c garbageCollect sets `LD->mark_bar = gTop` when the bar is NO_MARK_BAR
# ("otherwise we cannot relocate"); the value is read in ONE place, the saved bar of the first foreign frame the collection opens, which
# `sweep_mark` hands to `sweep_global_mark`: the bar names the cell `gTop` itself, and the sweep puts it into the relocation chain of the highest
# MARKED cell at or below it (`needs_relocation` and `alien_relocations` count +1). A bar one below the top (the mutant `gTop - 1`) gives the same
# answer whenever some marked cell lies at or below `gTop - 1`, which the base prefix of an engine always provides (`mark_base_cells`, and the
# permanent term references). So the heap here has NO marked cell but the top one: `tmp_cells = 0` turns the base-prefix root off (as the
# collector's own guard reads: "emptyStacks! has not run") and every slot below the new reference is overwritten with an atom; the one live root
# is the cell of the last term reference, which is the top cell. Then the bar `gTop` finds a marked cell (the top: one alien relocation more) and
# the bar `gTop - 1` finds none (gm = 0, no chain, no count). The expectation is a DIFFERENTIAL against the bar `gTop` set by hand: with an
# explicit bar the driver does not touch it, so both collections run the same code on the same heap and every counter must agree.
function _gd_top_only(explicit_bar::Bool)
    ld, t, n0, dead_cells = _gd_heap()
    gone = _gd_atom(ld, "gone")
    for i in 1:(t + 2)                                           # the two live roots of the standard heap, and every slot below them
        ld.slots[i] = gone
    end
    ld.tmp_cells = 0                                             # no base prefix to mark
    # `garbageCollect` clears SIG_GC through `updateAlerted` (pl-gcdriver.jl:409 -> pl-gc.jl:1318 -> pl-wam.jl:215), which reads
    # `gstack[unRef(slots[attvar_head + 1])]` whenever `attvar_head != 0`: the slot is now an atom word, so the position is garbage (probe v2:
    # BoundsError index 7809). `attvar_head == 0` is the engine state "no stacks set up", which that guard skips; the collector reads no other
    # field of the head (grep src/pl-gc*.jl: none), so the wakeup head cannot be a root here and nothing else changes.
    ld.attvar_head = 0
    top = LK.PL_new_term_ref(ld)                                 # an unbound frame slot, no global cell (pl-fli.c new_term_ref)
    ld.slots[top + 1] = LK.makeRefG(LK.allocGlobalCells!(ld, 1)) # it names a variable, the new top cell
    ld.mark_bar = explicit_bar ? ld.gTop : LK.NO_MARK_BAR
    return ld, top
end

function _gd_sweep_counts(ld)
    st, sw = ld.gc.mark_counts, ld.gc.sweep_counts
    return (
        total_marked=st.total_marked, needs_relocation=st.needs_relocation,
        relocation_cells=sw.relocation_cells, alien_relocations=sw.alien_relocations,
        marks_swept=sw.marks_swept, relocated_cells=sw.relocated_cells
    )
end

# The result of the two collections as ONE line of text (an exception is caught and named with its first frames): the driver of the CI battery
# shows only the summary rows of the testsets that PASS, not the failure details, so the probe testset below carries the line in its NAME.
function _gd_b1_probe()::String
    out = String[]
    for explicit in (true, false)
        stage = "build"                                          # which call threw: the surgery or the collection
        try
            ld, top = _gd_top_only(explicit)
            g0 = ld.gTop
            stage = "garbageCollect"
            rc = LK.garbageCollect(ld, _GD_GC)
            push!(
                out,
                "bar=$(explicit ? "gTop" : "NO_MARK_BAR") gTop $(g0)->$(ld.gTop) rc=$(rc) $(_gd_sweep_counts(ld)) bar_after=$(ld.mark_bar == LK.NO_MARK_BAR ? "NO_MARK_BAR" : ld.mark_bar)"
            )
        catch e
            bt = catch_backtrace()
            # the first 10 frames of the kernel or of this file (Base's `throw_boundserror`/`getindex` frames dropped), as `function@file:line`
            kept = filter(
                f -> (
                    b=basename(string(f.file));
                    startswith(b, "pl-") || b == "test_gc_driver.jl"
                ),
                stacktrace(bt)
            )
            fr = join(
                map(
                    f -> "$(f.func)@$(basename(string(f.file))):$(f.line)", first(kept, 10)
                ),
                " <- "
            )
            push!(
                out,
                "bar=$(explicit ? "gTop" : "NO_MARK_BAR") THREW IN $(stage) $(typeof(e)): $(first(sprint(showerror, e), 120)) AT $(fr)"
            )
        end
    end
    return replace(join(out, " || "), r"\s+" => " ")
end

const _GD_B1_PROBE = _gd_b1_probe()

@testset "G1GC6C-B1 probe (the name is the result): $(_GD_B1_PROBE)" begin
    @test !isempty(_GD_B1_PROBE)
end

@testset "G1GC6C-B1: NO_MARK_BAR is collected with the bar at the old top (the same counters as an explicit bar at the top)" begin
    ld_bar, top_bar = _gd_top_only(true)                         # the bar `gTop`, set by hand: the driver leaves it alone
    gtop0 = ld_bar.gTop
    @test (ld_bar.slots[top_bar + 1] & LK.VALUE_MASK) == LK.makeRefG(gtop0)   # the one live root names the top cell
    @test gtop0 >= 10
    @test ld_bar.mark_bar == gtop0
    @test LK.garbageCollect(ld_bar, _GD_GC) == LK.BOOLEX_TRUE
    c_bar = _gd_sweep_counts(ld_bar)
    @test ld_bar.gTop == 1 && c_bar.total_marked == 1            # the premise: the top cell was the only live cell, so no cell at or below gTop - 1 was marked
    @test c_bar.alien_relocations >= 1 && c_bar.needs_relocation >= 1   # the bar's own alien relocation is among them (the counts are not empty)
    ld_nb, top_nb = _gd_top_only(false)                          # NO_MARK_BAR: the driver gives the bar the value `gTop`
    @test ld_nb.gTop == gtop0 && ld_nb.mark_bar == LK.NO_MARK_BAR
    @test LK.garbageCollect(ld_nb, _GD_GC) == LK.BOOLEX_TRUE
    @test ld_nb.mark_bar == LK.NO_MARK_BAR                       # restored
    @test ld_nb.gTop == 1
    c_nb = _gd_sweep_counts(ld_nb)
    @test c_nb.total_marked == 1
    @test c_nb.alien_relocations == c_bar.alien_relocations      # a bar at gTop - 1 reaches no marked cell: one alien relocation fewer
    @test c_nb.needs_relocation == c_bar.needs_relocation
    @test c_nb == c_bar
end

# The base prefix of the global stack is a root class (audit D-0966 (1), `mark_base_cells`, src/pl-gcmark.jl; G1GC3-S5). The undo list's cell (global
# cell 1) is named by NO slot, so only that rule keeps it; and every cell below it that a slot used to name and no longer names (the two cells of
# `init_delay_list`'s references) too. Without the rule the first collection frees cells 1, 8 and 9, the bin slot is relocated to cell 1 (the engine
# still caches `exception_cells` = 2), the tmp_h slot to 10 (cached `tmp_cells` = 13) and `gstack[undo_list]` is the bin cell's word, no longer `[]`.
@testset "the base prefix is a root: the cells the engine caches by position do not move, the undo cell stays []" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    ul, ec, tc = ld.undo_list, ld.exception_cells, ld.tmp_cells
    @test ul == 1 && ec > ul && tc > ec                         # the layout of `emptyStacks!`: the undo cell first, then the exception's cells, then tmp's
    @test ld.gstack[ul] == ld.atom_nil_w
    @test LK.unRef(ld.slots[ld.exception_bin + 1]) == ec
    @test LK.unRef(ld.slots[ld.tmp_h + 1]) == tc
    @test ld.gTop >= tc + LK.TMP_PTR_SIZE - 1
    # non-vacuity: no slot names the undo cell, so no reference keeps it (only the rule roots it) ...
    @test !any(
        i -> (
            w=ld.slots[i] & LK.VALUE_MASK;
            LK.isRef(w) && LK.storage(w) == LK.STG_GLOBAL && LK.unRef(w) == ul
        ),
        1:(ld.lTop)
    )
    @test ld.lTop > 0
    # ... and some prefix cell is named by no slot besides it (cells 8 and 9 of `init_delay_list`: slots there hold other words)
    named = Set{Int}()
    for i in 1:(ld.lTop)
        w = ld.slots[i] & LK.VALUE_MASK
        LK.isRef(w) && LK.storage(w) == LK.STG_GLOBAL && push!(named, LK.unRef(w))
    end
    @test count(p -> !(p in named), 1:(tc + LK.TMP_PTR_SIZE - 1)) >= 3
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test (ld.undo_list, ld.exception_cells, ld.tmp_cells) == (ul, ec, tc)
    @test LK.unRef(ld.slots[ld.exception_bin + 1]) == ld.exception_cells     # the slots still name the cached positions
    @test LK.unRef(ld.slots[ld.tmp_h + 1]) == ld.tmp_cells
    @test ld.gstack[ld.undo_list] == ld.atom_nil_w
    @test ld.gTop >= tc + LK.TMP_PTR_SIZE - 1
    @test LK.check_stacks!(ld) > 0
end

@testset "signals and counters: SIG_GC is cleared, SIG_TUNE_GC kept, gc.inferences is the inference count" begin
    ld, t, n0, dead_cells = _gd_heap()
    LK.raiseSignal(ld, LK.SIG_GC)
    LK.raiseSignal(ld, LK.SIG_TUNE_GC)
    @test LK.pendingGcSignal(ld, LK.SIG_GC) && LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)
    ld.statistics.inferences = 424242
    ld.gc.inferences = 0
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE
    @test !LK.pendingGcSignal(ld, LK.SIG_GC)
    @test LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)                # only SIG_GC is cleared
    @test ld.gc.inferences == ld.statistics.inferences == 424242
    # a collection that declines clears nothing
    ld2, t2, _, _ = _gd_heap()
    ld2.gc.status.blocked = 1
    LK.raiseSignal(ld2, LK.SIG_GC)
    ld2.gc.inferences = 7
    ld2.statistics.inferences = 99
    @test LK.garbageCollect(ld2, _GD_GC) == LK.BOOLEX_FALSE
    @test LK.pendingGcSignal(ld2, LK.SIG_GC) && ld2.gc.inferences == 7
end

@testset "declines: blocked and the gc flag off leave every word and the statistics ring as they were" begin
    ld, t, n0, dead_cells = _gd_heap()
    sn = _gd_snap(ld)
    st = ld.gc.stats
    i0, c0 = st.last_index, st.totals.collections
    @test !isempty(sn.g) && sn.gtop > 0 && !isempty(sn.s)
    ld.gc.status.blocked = 1
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_FALSE
    @test _gd_snap(ld) == sn
    @test st.last_index == i0 && st.totals.collections == c0
    @test ld.gc.status.blocked == 1                              # not unblocked by the decline
    ld.gc.status.blocked = 0
    mask0 = ld.prolog_flag_mask
    @test LK.truePrologFlag(ld, LK.PLFLAG_GC)
    ld.prolog_flag_mask &= ~LK.prologFlagMask(LK.PLFLAG_GC)     # flag `gc` off: never
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_FALSE
    @test _gd_snap(ld) == sn
    @test st.last_index == i0 && st.totals.collections == c0
    ld.prolog_flag_mask = mask0
    @test LK.garbageCollect(ld, _GD_GC) == LK.BOOLEX_TRUE        # flag back on and unblocked: it collects
    @test ld.gTop < sn.gtop && st.last_index == LK.STAT_NEXT_INDEX(i0)
end

# a live query: the three clauses of n/1 of the sweep tests, the callback of G1-2b stood in for by the vm_state of the first choicepoint's frame
const _GD_CLAUSES = Tuple{_R, Union{Nothing, _R}}[
    (_rf("n", _rf("p", _rg(Int64(1)), _rg(2.25))), nothing),
    (_rf("n", _rf("p", _rg(Int64(2)), _rg(3.25))), nothing),
    (_rf("n", _rf("p", _rg(Int64(3)), _rg(4.25))), nothing)
]

"Run `n(V)` and call `f(ld)` at the first answer (the query open): `(ld, answers, f's result)`."
function _gd_live_run(f)
    db = _rdb(copy(_GD_CLAUSES))
    ld = db.ld
    res = Ref{Any}(nothing)
    ans = _rcall(db, _rf("n", _rv(90)); at=(qid, k) -> (k == 1 && (res[] = f(ld)); nothing))
    return ld, ans, res[]
end

"The vm_state of the frame of the innermost clause choicepoint, as the sweep tests build it (`G1-2b`'s callback stand-in)."
function _gd_vm_of_clause(ld)
    cl = 0
    ch = ld.BFR
    while ch != 0
        c = ld.choices[ch]
        (c.type == LK.CHP_CLAUSE && cl == 0) && (cl = ch)
        ch = c.parent
    end
    cl == 0 && error("_gd_vm_of_clause: no clause choicepoint")
    vm = LK.vm_state()
    vm.frame = ld.choices[cl].frame
    vm.choice = ld.BFR
    vm.pc_start_vmi = 0
    vm.lSave = ld.lTop
    return vm
end

@testset "a live query: the decline without a callback, the VM state, the collection with one" begin
    _, base, _ = _gd_live_run(ld -> nothing)
    @test length(base) == 3 && all(a -> !isempty(a[1]), base)

    # (1) inside the VM, no callback: BOOLEX_FALSE, nothing touched, no record
    ld, ans, res = _gd_live_run(
        function (ld)
            @test ld.query != 0
            q = ld.queries[ld.query]
            old = q.registers_fr
            q.registers_fr = 1                                    # the query is inside the VM
            sn = _gd_snap(ld)
            st = ld.gc.stats
            i0, c0 = st.last_index, st.totals.collections
            r = LK.garbageCollect(ld, _GD_GC)
            ok =
                r == LK.BOOLEX_FALSE && _gd_snap(ld) == sn && st.last_index == i0 &&
                st.totals.collections == c0 &&
                ld.gc.status.blocked == 0 && !ld.gc.status.active
            nostate = LK.gc_get_vmi_state(ld, ld.query, nothing) === nothing
            sv = LK.vm_state()
            same = LK.gc_get_vmi_state(ld, ld.query, (l, qi) -> sv) === sv      # the callback's own object
            other = LK.gc_get_vmi_state(ld, 0, (l, qi) -> sv)                  # no query: the else arm, never the callback
            q.registers_fr = old
            return (
                ok,
                nostate,
                same,
                other !== sv && other.lSave == ld.lTop && other.choice == ld.BFR &&
                    !other.save_argp && !other.in_body
            )
        end
    )
    @test res !== nothing && res == (true, true, true, true)
    @test ans == base                                             # the query was not disturbed

    # (2) inside the VM with the callback: the collection runs, the answers stay those of the run without one
    called = Ref(0)
    ld, ans, res = _gd_live_run(
        function (ld)
            q = ld.queries[ld.query]
            old = q.registers_fr
            q.registers_fr = 1
            st = ld.gc.stats
            i0, c0 = st.last_index, st.totals.collections
            cb = (l, qi) -> (called[] += 1; _gd_vm_of_clause(l))
            r = LK.garbageCollect(ld, _GD_GC; vmi_state_of=cb)
            q.registers_fr = old
            return (r == LK.BOOLEX_TRUE, st.last_index == LK.STAT_NEXT_INDEX(i0),
                st.totals.collections == c0 + 1,
                ld.gc.status.blocked == 0 && !ld.gc.status.active)
        end
    )
    @test called[] >= 1
    @test res !== nothing && res == (true, true, true, true)
    @test ans == base                                             # answers 2 and 3 are read after the collection
    @test length(ans) == 3
end

@testset "gc_force at the audited safe points of a small program: the answers are the same (the safe points pass G1-2b's `get_vmi_state`, so the collector runs inside the VM too)" begin
    prog = Tuple{_R, Union{Nothing, _R}}[
        (
            _rf("gd8", _rv(1)),
            _rconj(_rf("functor", _rv(2), _rs("foo"), _rg(3)), _rf("=", _rv(1), _rv(2)))
        ),
        (
            _rf("gd10", _rv(1)),
            _rconj(
                _rf("=..", _rv(2), _rlist(_rs("f"), _rs("a"), _rs("b"))),
                _rf("=", _rv(1), _rv(2))
            )
        ),
        (
            _rf("gd12", _rv(1)),
            _rconj(_rf("\$length", _rv(2), _rg(3)), _rf("=", _rv(1), _rv(2)))
        )
    ]
    names = ["gd8", "gd10", "gd12"]
    function _run(force::Bool)
        db = _rdb(copy(prog))
        db.ld.gc_force = force
        out = Vector{Tuple{String, Bool}}[_rcall(db, _rf(n, _rv(90))) for n in names]
        return out,
        copy(db.ld.gc_safe_hits), db.ld.gc.status.blocked, db.ld.gc.status.active,
        db.ld.gc.stats.totals.collections
    end
    off, hits_off, b0, a0, coll_off = _run(false)
    on, hits_on, b1, a1, coll_on = _run(true)
    @test all(a -> length(a) == 1 && !isempty(a[1][1]), off)
    @test on == off
    @test isempty(hits_off)
    @test !isempty(hits_on)                                       # the sites were reached
    @info "gc_force program row" coll_on coll_off hits_on          # diagnostic only (D-0644: the two assertions below stay strict)
    @test coll_on > 0                                             # G1GC2-E5: a foreign safe point (I_FCALLDET* saves the registers, `registers_fr != 0`: the `get_vmi_state` arm of G1-2b) really collects: the totals of the statistics moved
    @test coll_on >= coll_off
    @test b0 == 0 && b1 == 0 && !a0 && !a1
end

# G1GC2-E5 (tools/mutants/G1GC2.py): `ensureGlobalSpace` reads `fits` AGAIN after a collection that ran (pl-gc.c:4714-4719, `hasGlobalSpace(n)` after `considerGC`).
# The engine has no query, so `registers_fr == 0`: the foreign safe point of functor/3, =../2 and '$length'/2 (the driver's else arm), where the real collector runs.
# `hasGlobalSpace_(n)` is `gTop + n <= gMax` (pl-incl.h:2662-2668), the stack limit is read only when the stack must grow (pl-gc.c `grow_stacks`). The request is one cell
# more than the room under the modelled size and the limit refuses every growth, so the call fits only if the collection really freed room: the answer `true`, the statistics record,
# the moved `gTop` and the independent reader's views are the observables; the control (a limit nothing could meet) answers false from the SAME code path.
@testset "ensureGlobalSpace at a foreign safe point: a collection that gains room lets the call through the limit (G1GC2-E5)" begin
    ld, t, n0, dead_cells = _gd_heap()
    before = _gd_views(ld, t, 2)
    @test length(dead_cells) >= 10 && !isempty(before) &&
        all(v -> _gd_nodes(v) >= 7, before)
    @test ld.query == 0                                          # no query: registers_fr is not even read, the else arm of get_vmi_state
    gtop0 = ld.gTop
    n = LK._globalMax(ld) - ld.gTop + 1                          # one cell more than the room: the request does not fit as the stacks are
    ld.stacks_limit = 1                                          # no growth is within the limit
    @test ld.gTop + n > LK._globalMax(ld) && !ld.exception_processing
    ld.gc_force = true
    st = ld.gc.stats
    i0, c0 = st.last_index, st.totals.collections
    r = LK.ensureGlobalSpace(ld, n, LK.ALLOW_GC, :probe_regain)
    @test ld.gc_safe_hits == [:probe_regain]                     # the hook was reached
    @test st.last_index == LK.STAT_NEXT_INDEX(i0) && st.totals.collections == c0 + 1    # and collected: one record
    rec = LK.last_gc_stats(st)
    @test rec.global_before > 0 && rec.global_after < rec.global_before
    @test ld.gTop <= gtop0 - length(dead_cells)                  # the dead term's cells are gone: the room that was gained
    @test ld.gTop + n <= LK._globalMax(ld)                       # fits now ...
    @test r === true                                             # ... and the re-check says so (the mutant keeps the stale `fits` and raises)
    @test !ld.exception_processing && ld.outofstack === nothing
    @test !isempty(_gd_views(ld, t, 2)) && _gd_views(ld, t, 2) == before

    # the control: the SAME call with a limit no collection could meet collects, still does not fit, and raises the overflow
    ld2, t2, _, dead2 = _gd_heap()
    n2 = LK._globalMax(ld2) + 1                                  # over the room even with an empty global stack
    ld2.stacks_limit = 1
    ld2.gc_force = true
    st2 = ld2.gc.stats
    c2 = st2.totals.collections
    r2 = LK.ensureGlobalSpace(ld2, n2, LK.ALLOW_GC, :probe_nogain)
    @test ld2.gc_safe_hits == [:probe_nogain] && st2.totals.collections == c2 + 1
    @test r2 === false && ld2.outofstack === :stack && ld2.exception_processing   # growStacks: STACK_OVERFLOW, the combined limit (pl-gc.c:5414)
end

@testset "clear_unused_stack writes nothing (a release build of swipl)" begin
    ld, t, n0, dead_cells = _gd_heap()
    sn = _gd_snap(ld)
    @test !isempty(sn.g) && !isempty(sn.s)
    @test LK.clear_unused_stack(ld) === nothing
    @test _gd_snap(ld) == sn
end

@testset "gc_get_vmi_state and gc_restore_vmi_state: the state of no query, lTop put back" begin
    ld, t, n0, dead_cells = _gd_heap()
    @test ld.query == 0
    vm = LK.gc_get_vmi_state(ld, 0, nothing)
    @test vm isa LK.vm_state
    @test vm.choice == ld.BFR && vm.lSave == ld.lTop && vm.frame == ld.environment_frame
    @test !vm.save_argp && !vm.in_body && vm.pc == 0 && vm.pc_start_vmi == 0 &&
        vm.adepth == 0 && vm.lNext == 0 && vm.new_args == 0
    lt0 = ld.lTop
    # lSave below lTop: lowered; above: raised; equal: unchanged
    ld.lTop = lt0 + 5
    vm.lSave = lt0
    LK.gc_restore_vmi_state(ld, vm)
    @test ld.lTop == lt0
    vm.lSave = lt0 + 3
    LK.gc_restore_vmi_state(ld, vm)
    @test ld.lTop == lt0 + 3
    LK.gc_restore_vmi_state(ld, vm)
    @test ld.lTop == lt0 + 3
    ld.lTop = lt0
end

@testset "gvars_to_term_refs: one reference for each value on the global stack, as many as gvar_grefs" begin
    ld, t, n0, dead_cells = _gd_heap()
    v = _gd_atom(ld, "gd_v1")
    ld.gvar_nb_vars[v] = w = ld.slots[t + 1] & LK.VALUE_MASK                    # a compound (or a reference to one)
    ld.gvar_nb_vars[_gd_atom(ld, "gd_v2")] = _gd_atom(ld, "plain")              # an atom: not on the global stack
    for grefs in (0, 1)                                                         # 0: the table is not looked at
        ld.gvar_grefs = grefs
        fid, sb = LK.gvars_to_term_refs(ld)
        @test ld.fliframes[ld.fli_context].size == grefs
        LK.term_refs_to_gvars(ld, fid, sb)
        @test ld.gvar_nb_vars[v] == w
    end
    ld.gvar_grefs = 2                                                           # assert(LD->gvar.grefs == found)
    @test_throws ErrorException LK.gvars_to_term_refs(ld)
end

@testset "gcEnsureSpace: the terms of lneeded, the spare arm, the growing arm, the overflow" begin
    scratch() = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld
    # nothing needed: untouched
    ld = scratch()
    lm0, sp0 = ld.lMax, ld.local_spare
    @test sp0 > 0
    vm = LK.gc_get_vmi_state(ld, 0, nothing)
    @test LK.gcEnsureSpace(ld, vm) == LK.BOOLEX_TRUE
    @test (ld.lMax, ld.local_spare) == (lm0, sp0)
    # always: a foreign frame with its MINFOREIGNSIZE room (upstream 440cb8e15), and the global variables' references;
    # exact fit uses nothing, one more uses the spare
    base = LK.MINFOREIGNSIZE + LK.SIZEOF_FLIFRAME
    for n in (5, 1, 0)
        need = base + n
        for (extra, spare_used) in ((0, false), (1, true))
            ld = scratch()
            ld.gvar_grefs = n
            lm0, sp0 = ld.lMax, ld.local_spare
            ld.lTop = lm0 - need + extra
            vm = LK.gc_get_vmi_state(ld, 0, nothing)
            @test LK.gcEnsureSpace(ld, vm) == LK.BOOLEX_TRUE
            @test (ld.local_spare == 0) == spare_used
            @test ld.lMax == (spare_used ? lm0 + sp0 : lm0)
        end
    end
    # the frozen bar: one more position
    for (fb, spare_used) in ((0, false), (1, true))
        ld = scratch()
        ld.frozen_bar = fb
        lm0, sp0 = ld.lMax, ld.local_spare
        ld.lTop = lm0 - base
        vm = LK.gc_get_vmi_state(ld, 0, nothing)
        @test LK.gcEnsureSpace(ld, vm) == LK.BOOLEX_TRUE
        @test (ld.local_spare == 0) == spare_used
    end
    # the argument stack: SIZEOF_FLIFRAME + aTop + 1 when the VM state saves ARGP
    for (sa, spare_used) in ((false, false), (true, true))
        ld = scratch()
        lm0, sp0 = ld.lMax, ld.local_spare
        ld.lTop = lm0 - (base + LK.SIZEOF_FLIFRAME + ld.aTop)
        vm = LK.gc_get_vmi_state(ld, 0, nothing)
        vm.save_argp = sa
        @test LK.gcEnsureSpace(ld, vm) == LK.BOOLEX_TRUE
        @test (ld.local_spare == 0) == spare_used
    end
    # past the spare: the stack grows, the caller is told to build the VM state again (BOOLEX_FALSE), and lTop is kept
    ld = scratch()
    ld.gvar_grefs = 100_000
    lt0 = ld.lTop
    vm = LK.gc_get_vmi_state(ld, 0, nothing)
    @test LK.gcEnsureSpace(ld, vm) == LK.BOOLEX_FALSE
    @test ld.lMax + ld.local_spare > 100_000 && ld.lTop == lt0
    # past the limit: the overflow code
    ld = scratch()
    ld.gvar_grefs = 100_000
    ld.stacks_limit = 1000
    vm = LK.gc_get_vmi_state(ld, 0, nothing)
    @test LK.gcEnsureSpace(ld, vm) == LK.LOCAL_OVERFLOW
end

@testset "tight, shiftTightStacks!: the formula of pl-gc.c tight()" begin
    scratch() = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld
    sizes(ld) = (ld.lMax + ld.local_spare, ld.global_size, ld.trail_size)
    ld = scratch()
    @test LK.tight(ld, :local) == 0 && LK.tight(ld, :global) == 0 &&
        LK.tight(ld, :trail) == 0
    @test LK.GROW_TIGHT != 0
    # the local stack, small: a third of its size is below LOCAL_MARGIN (min_free), which decides; the size is without the spare
    gap = ld.local_def_spare - ld.local_spare
    @test ld.lMax ÷ 3 < LK.LOCAL_MARGIN
    ld.lTop = ld.lMax - (LK.LOCAL_MARGIN + gap)
    @test LK.tight(ld, :local) == 0
    ld.lTop += 1
    @test LK.tight(ld, :local) == LK.GROW_TIGHT
    # the spare gap moves the boundary
    ld = scratch()
    ld.local_spare = ld.local_def_spare - 7
    ld.lTop = ld.lMax - (LK.LOCAL_MARGIN + 7)
    @test LK.tight(ld, :local) == 0
    ld.lTop += 1
    @test LK.tight(ld, :local) == LK.GROW_TIGHT
    # grown: a third of the size, in bytes as upstream's
    ld = scratch()
    @test LK.growStacks(ld, 100_000, 0, 0) == LK.BOOLEX_TRUE
    room = cld((8 * ld.lMax) ÷ 3, 8)
    @test room > LK.LOCAL_MARGIN && ld.local_spare == ld.local_def_spare
    ld.lTop = ld.lMax - room
    @test LK.tight(ld, :local) == 0
    ld.lTop += 1
    @test LK.tight(ld, :local) == LK.GROW_TIGHT
    # the global stack: a third of its size
    ld = scratch()
    room = cld((8 * LK._globalMax(ld)) ÷ 3, 8)
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - room - ld.gTop)
    @test LK.tight(ld, :global) == 0
    LK.allocGlobalCells!(ld, 1)
    @test LK.tight(ld, :global) == LK.GROW_TIGHT && LK.tight(ld, :trail) == 0
    before = sizes(ld)
    @test LK.shiftTightStacks!(ld) == LK.BOOLEX_TRUE
    @test sizes(ld) == (before[1], 2 * before[2], before[3])      # that stack alone
    # the trail: a third of its size and a sixth of the global stack's (GLOBAL_TRAIL_RATIO), so a large global stack makes an empty trail tight
    @test LK.tight(ld, :trail) == 0
    @test LK.growStacks(ld, 0, LK.GROW_TIGHT, 0) == LK.BOOLEX_TRUE
    @test isempty(ld.trail) ||
        8 * length(ld.trail) < (8 * LK._trailMax(ld)) ÷ 3
    @test (8 * LK._trailMax(ld)) ÷ 3 < 8 * LK._trailMax(ld) <
        (8 * LK._trailMax(ld)) ÷ 3 + (8 * LK._globalMax(ld)) ÷ 6
    @test LK.tight(ld, :trail) == LK.GROW_TIGHT && LK.tight(ld, :global) == 0
    before = sizes(ld)
    shifts = ld.shift_status.trail_shifts
    @test LK.shiftTightStacks!(ld) == LK.BOOLEX_TRUE
    @test sizes(ld) == (before[1], before[2], 2 * before[3])
    @test ld.shift_status.trail_shifts == shifts + 1              # pl-gc.c grow_stacks: the trail's shift is counted
    # nothing tight: nothing changes
    ld = scratch()
    before = sizes(ld)
    @test LK.shiftTightStacks!(ld) == LK.BOOLEX_TRUE
    @test sizes(ld) == before
    # tight: the stack grows to the next size
    ld = scratch()
    before = sizes(ld)
    ld.lTop = ld.lMax - 10
    @test LK.tight(ld, :local) == LK.GROW_TIGHT
    @test LK.shiftTightStacks!(ld) == LK.BOOLEX_TRUE
    @test sizes(ld) == (2 * before[1], before[2], before[3])
    @test LK.tight(ld, :local) == 0                              # no longer tight
    # tight and the limit refuses: the overflow code of the limit, nothing grown, the spare still reserved
    ld = scratch()
    before = sizes(ld)
    spares = (ld.local_spare, ld.global_spare, ld.trail_spare)
    ld.lTop = ld.lMax - 10
    ld.stacks_limit = 1
    @test LK.shiftTightStacks!(ld) == LK.STACK_OVERFLOW
    @test sizes(ld) == before
    @test (ld.local_spare, ld.global_spare, ld.trail_spare) == spares
end

@testset "a corrupted engine MUST make the driver throw, and the flags are put back" begin
    ld, t, n0, dead_cells = _gd_heap()
    @test ld.query == 0 && ld.environment_frame == 0
    ld.environment_frame = 1                                       # an environment frame no query owns: the walk reaches no query frame
    ld.mark_bar = LK.NO_MARK_BAR
    @test_throws Exception LK.garbageCollect(ld, _GD_GC)
    @test ld.gc.status.blocked == 0 && !ld.gc.status.active       # the finally ran
    @test ld.shift_status.blocked == 0
    @test ld.mark_bar == LK.NO_MARK_BAR                            # and restored the bar
    ld.environment_frame = 0
    # the same engine, uncorrupted, collects: the throw was the corruption's
    ld2, t2, _, _ = _gd_heap()
    @test LK.garbageCollect(ld2, _GD_GC) == LK.BOOLEX_TRUE
end
