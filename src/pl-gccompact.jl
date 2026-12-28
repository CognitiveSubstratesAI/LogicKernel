# UPSTREAM: swipl-devel src/pl-gc.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of pl-gc.c at the pin (read via git show 18168e62:src/pl-gc.c; the design is in evidence/G1/g1gc6a_handoff.md)
# G1-GC (G1-6a/6b): the COMPACTION of SWI-Prolog's stack garbage collector (pl-gc.c): `compact_global` (the
# down phase that unwinds the relocation chains and chains the downward references, the up phase that moves
# the marked cells), `downskip_combine_garbage`, `collect_phase`, the `unsweep_*` family, and the three pieces
# that JOIN the trail half (pl-gctrail.jl, G1-4) to the sweep (pl-gcsweep.jl, G1-5): the pass that puts the
# `trailtop` of every mark into the relocation chain of its trail entry, the chain handler `compact_trail`
# calls, and the counter check after it. LEAF file: included after pl-gcsweep.jl. The driver `garbageCollect`
# and `tight`/`shiftTightStacks`/`clear_unused_stack` are G1-6c's.
#
# THE KERNEL ORDER OF ONE COLLECTION (evidence/G1/g1gc4b_handoff.md, INTERFACE CHECK, as extended here):
#   link_attvars, argument_stack_to_term_refs, gvars_to_term_refs, save_grefs      (G1-3, pl-gcmark.jl)
#   mark_phase                                                                      (G1-3, pl-gcwalk.jl)
#   gc_trail_begin!, tag_trail                                                      (G1-4, pl-gctrail.jl)
#   gc_trail_phase = gc_alien_trailtops + compact_trail(gc_trail_chain) + counter check   (THIS FILE)
#   collect_phase = sweep_foreign, sweep_trail, sweep_stacks, [sweep_frozen_bar], compact_global,
#                   unsweep_foreign, unsweep_stacks, the final counter checks       (THIS FILE; G1-5 sweeps)
#   restore_grefs, untag_trail, clean_attvar_chain, gc_trail_end!                   (G1-3, G1-4)
#   term_refs_to_gvars, term_refs_to_argument_stack, restore_attvars                (G1-3)
#
# THE KERNEL'S CELLS (differences to upstream, each repeated at its definition):
#   * positions are 1-BASED and heights, not addresses: the "first free cell" of upstream (`gTop`, `dest`) is
#     here the position of the LAST used cell, so `gTop` itself is a real cell the scans visit, and a mark's
#     height is chained through the last live cell at or below it (G1-5's header). `dest` of the down phase
#     counts the marked cells at or below the cell under the scan: the NEW position of a marked cell, and for
#     any other cell the new height of everything at or below it.
#   * no inline indirects (ruling D1): `offset_cell` is always 0, so every "large cell" arm is dropped; the box
#     of a value-table entry is an ordinary one-cell marked cell, moved like any other, and `ld.vbox[i]` is
#     re-pointed when it moves (`gc_box_index`, G1-5). Upstream frees a dead indirect by moving what lies above
#     it down; so does the table: `gc_renumber_boxes!` moves the live entries to its front before the sweep, and
#     every marked word that names an entry gets the entry's new number (`gc_renumbered`): a slot where it is
#     swept (`_gcs_sweep_marked_slot`), a global cell where the up phase moves it.
#   * the stacks hold INDICES: marks are heights, held in a "mark field" addressed as in pl-gcsweep.jl; the new
#     height of a field is `valPtr` of the pointer word the chain unwinding left in it (global top: the new
#     position of the last live cell; trail top: the new entry index + 1, so the count is `valPtr - 1`).

# ── the join of the trail half and the sweep ────────────────────────────────────────────────────

# KERNEL-ONLY (no upstream counterpart): the `update_relocation_chain` call of `compact_trail` (pl-gc.c:2720) as a NAMED callable type, so
# that `compact_trail(ld, ts, gc_trail_chain(sw))` is one concrete specialisation (the manifest names it).
# `compact_trail` calls `urc(ld, current, dest)` with plain 1-based trail indexes; the chains are addressed by
# `GC_TRAIL_BASE + index` (pl-gcsweep.jl), and the head's value is restored into `ld.trail[current]`.
"The chain handler of `compact_trail`: unwinds the relocation chain headed at trail entry `current` to `dest`."
struct gc_trail_chain
    sw::gc_sweep_counts
end

function (h::gc_trail_chain)(
    ld::PL_local_data{T}, current::Int, dest::Int
)::Nothing where {T}
    update_relocation_chain(ld, h.sw, GC_TRAIL_BASE + current, GC_TRAIL_BASE + dest)
    return nothing
end

# ORIGINAL: the topmost frame of the frame chain of `fr` and the query it belongs to (upstream's
# `unsweep_environments` body, shared with the walk that finds the choicepoints of a collection).
"The index of the query frame that the frame chain of `fr` ends in (the walk of pl-gc.c `unsweep_environments`)."
function gc_top_query(ld::PL_local_data{T}, fr::Int)::Int where {T}
    while ld.frames[fr].parent != 0
        fr = ld.frames[fr].parent
    end
    return queryOfFrame(ld, fr)
end

# ORIGINAL: the choicepoints a collection visits, in the order `unsweep_stacks` visits them: those of the
# safe point's chain, then those of each parent query. It steps the way `mark_stacks`, `sweep_stacks` and
# `unmark_stacks` do (`q.parent == 0` ends the walk), so the three phases see the same marks.
"The indexes of the choicepoints the collection of the safe point `vm` visits."
function gc_choice_indices(ld::PL_local_data{T}, vm::vm_state)::Vector{Int} where {T}
    out = Int[]
    fr = vm.frame
    ch = vm.choice
    while fr != 0
        qf = gc_top_query(ld, fr)
        while ch != 0
            push!(out, ch)
            ch = ld.choices[ch].parent
        end
        q = ld.queries[qf]
        q.parent == 0 && break
        fr = q.saved_environment
        ch = q.saved_bfr
    end
    return out
end

# ORIGINAL: the `needsRelocation(&mark.trailtop); alien_into_relocation_chain(&mark.trailtop, STG_TRAIL,
# STG_LOCAL)` of `mark_foreign_frame` and `early_reset_choicepoint` (pl-gc.c:1695, :2370), left to the sweep
# by G1-3 (`# G1-5:` comments) and by G1-5 to G1-4: ONE pass over the marks after `tag_trail` and before
# `compact_trail`. It cannot run inside the mark phase (the trail is untagged until `tag_trail`, and bits 6-7
# of an untagged entry are its position). Each field holds the plain entry COUNT: `alien_into_relocation_chain`
# chains the entry at index count + 1 itself. `mark_foreign_frame` already counted `needs_relocation` for the
# foreign frames, so only the choicepoints are counted here. The choicepoints are walked in place, as
# `gc_choice_indices` lists them (the same steps; ALLOC-FIX c: no list is built inside a collection):
# chaining a mark's `trailtop` changes no `parent`, `saved_environment` or `saved_bfr` the walk reads.
"Put the `trailtop` of every real foreign-frame mark and of every choicepoint of `vm` into its trail entry's chain."
function gc_alien_trailtops(
    ld::PL_local_data{T}, st::gc_mark_counts, sw::gc_sweep_counts, vm::vm_state
)::Nothing where {T}
    fr = ld.fli_context
    while fr != 0
        f = ld.fliframes[fr]
        if isRealMark(f.mark)
            alien_into_relocation_chain(ld, sw, _gcs_mfield(true, fr, 2), STG_STATIC)
        end
        fr = f.parent
    end
    fr = vm.frame                                       # the walk of gc_choice_indices
    ch = vm.choice
    while fr != 0
        qf = gc_top_query(ld, fr)
        while ch != 0
            st.needs_relocation += 1
            alien_into_relocation_chain(ld, sw, _gcs_mfield(false, ch, 2), STG_STATIC)
            ch = ld.choices[ch].parent
        end
        q = ld.queries[qf]
        q.parent == 0 && break
        fr = q.saved_environment
        ch = q.saved_bfr
    end
    return nothing
end

# ORIGINAL: the check at the end of `compact_trail` (pl-gc.c:2748, `relocated_cells != relocation_cells`):
# it needs the sweep's counters, which G1-4 does not have. Only trail chains exist at this point (the global
# chains come in the sweep after it), so none may be left.
"Check that every relocation chain made for a trail entry has been unwound (the check closing `compact_trail`)."
function gc_check_trail_chains(ld::PL_local_data, sw::gc_sweep_counts)::Nothing
    if sw.relocated_cells != sw.relocation_cells
        sysError_noreturn(
            ld,
            "After trail: relocation cells = $(sw.relocation_cells); relocated_cells = $(sw.relocated_cells)\n"
        )
    end
    sw.relocation_chains == 0 ||
        error("GC: after compact_trail: relocation chains = $(sw.relocation_chains)")
    return nothing
end

"""
    gc_trail_phase(ld, st, sw, ts, vm) -> Int

The trail step of a collection, between `tag_trail` and `collect_phase`: chain the marks' `trailtop`s, run
`compact_trail` with the relocation-chain handler and check the counters. Returns the new sentinel index.
"""
function gc_trail_phase(
    ld::PL_local_data{T}, st::gc_mark_counts, sw::gc_sweep_counts, ts::gc_trail_state,
    vm::vm_state
)::Int where {T}
    gc_alien_trailtops(ld, st, sw, vm)
    top = compact_trail(ld, ts, gc_trail_chain(sw))
    gc_check_trail_chains(ld, sw)
    return top
end

# ── the value table (ruling D1, option (b)) ─────────────────────────────────────────────────────

# ORIGINAL: an entry whose box cell is not marked is dead: its box is garbage. Upstream has no table: the bytes of a dead indirect are cells
# like any other, and `compact_global` moves the live cells down over them. Here the live ENTRIES move down in the table, in their order (the
# boxes stay ascending, `_check_vbox!`), so after a collection the table is as long as the live boxes are many, as upstream's stack is as
# high as its live cells. `sw.box_index` is EMPTY when no entry is dead: every number stays and no word is rewritten. `vbox` holds the OLD
# positions still; the up phase re-points them. Runs after the mark phase and before the first sweep.
# A MINOR collection (V10.1.21) neither moves nor frees a cell at or below `young_base`, marks none of them, and does not walk them: so with
# the table. The boxes ascend, so the entries of the old boxes are its first `ld.gc.old_boxes` (`gen_young_base!`): alive without a mark,
# they keep their numbers and are not looked at. `sw.box_index[i - old_boxes]` is the new number of the entry `i` above them, 0 for a dead one.
"Move the live entries of the value table to its front and note their new numbers in `sw.box_index`; the number of entries dropped."
function gc_renumber_boxes!(ld::PL_local_data{T}, sw::gc_sweep_counts)::Int where {T}
    index = sw.box_index
    old = ld.gc.old_boxes
    n = length(ld.vbox)
    resize!(index, n - old)
    live = old
    for i in (old + 1):n
        if is_marked(ld.gstack[ld.vbox[i]])
            live += 1
            index[i - old] = live
            if live < i
                ld.vbox[live] = ld.vbox[i]
                ld.vtable[live] = ld.vtable[i]
                ld.vblob[live] = ld.vblob[i]
            end
        else
            index[i - old] = 0
            ld.gblob -= ld.vblob[i]             # its blob's cells are garbage with its box
        end
    end
    if live == n
        empty!(index)
        return 0
    end
    resize!(ld.vbox, live)
    resize!(ld.vtable, live)
    resize!(ld.vblob, live)
    return n - live
end

# ── the compaction ──────────────────────────────────────────────────────────────────────────────

# PORT: pl-gc.c downskip_combine_garbage
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `current` is the position of the first (topmost) garbage cell the down scan met and the result the
# position of the BOTTOM of the garbage (the scan then steps below it); no large-cell arm (ruling D1);
# `dest` is the count of marked cells at or below the cell, as in `compact_global`; the bottom of the stack is
# position 1 (upstream's dummy marked cell below it is not needed: the loop stops at 0); the hole is made by
# `make_gc_hole` (G1-5) over `bottom..current` inclusive. A minor collection's bottom is `young_base + 1` (V10.1.21: a sentinel cell).
"""
    downskip_combine_garbage(ld, sw, current, dest) -> Int

Skip down from the garbage cell `current` to the bottom of the garbage, unwinding the chain of every unmarked
cell with the FIRST bit met on the way, and make the run a hole; returns the bottom position (pl-gc.c).
"""
function downskip_combine_garbage(
    ld::PL_local_data{T}, sw::gc_sweep_counts, current::Int, dest::Int
)::Int where {T}
    top_gc = current
    cur = current - 1
    yb = ld.gc.young_base
    while cur > yb
        w = ld.gstack[cur]
        # DIVERGES (TAG1): af9e2e7e stops at `isMarkedOrIndHdr(*current)` (pl-gc.c:3105, 3552), a MARK or FIRST bit or the header of an indirect
        # (STG_LOCAL with the indirect tags). The kernel's stacks hold no indirect header (a value is a word of the side table, docs/tag1_design.md
        # section 4, item 6), so the test is the two bits; `isMarkedOrIndHdr` itself is pinned in test_words.jl and has no kernel reader.
        # The walk is over one thread's global stack during its own collection.
        if (w & (MARK_MASK | FIRST_MASK)) != 0
            is_marked(w) && return make_gc_hole(ld, cur + 1, top_gc)
            update_relocation_chain(ld, sw, cur, dest)          # is_first
        end
        cur -= 1
    end
    return make_gc_hole(ld, yb + 1, top_gc)
end

# PORT: pl-gc.c compact_global
# SYNC: 10.1.21 25ebf765d
# DIVERGES: heights and 1-based positions (header): the down scan starts at the last used cell `gTop`, `dest`
# starts at `total_marked` and a marked cell has the new position `dest` BEFORE the decrement; the end of the
# down phase must find `dest == 0`; no large cells (ruling D1); a cell that moves and is a value-table box
# re-points `ld.vbox` (`gc_box_index`), after the word of a cell that names a value-table entry has got the entry's
# new number (`gc_renumbered`; `collect_phase` has dropped the entries of the dead boxes); the checks are
# `sysError`, the `CHK_SECURE` dumps are not kept; `gTop` becomes the new height.
# V10.1.21: `base` is `young_base`, a height: the scans cover `base+1..gTop` and the marked cells land above it.
"""
    compact_global(ld, st, sw)

Compact the marked cells of the global stack to its bottom, keeping their order (pl-gc.c): the down phase
unwinds the relocation chains and chains the downward references, the up phase moves the cells and chains the
upward ones. Sets `ld.gTop` to `ld.gc.young_base + st.total_marked`.
"""
function compact_global(
    ld::PL_local_data{T}, st::gc_mark_counts, sw::gc_sweep_counts
)::Nothing where {T}
    top = ld.gTop
    base = ld.gc.young_base
    dest = base + st.total_marked                               # the new position of the topmost marked cell
    current = top
    while current > base                                        # scanning global stack downwards
        w = ld.gstack[current]
        if is_marked(w)
            is_first(w) && update_relocation_chain(ld, sw, current, dest)
            if is_downward_ref(ld, current)
                into_relocation_chain(ld, sw, current, STG_GLOBAL)
            end
            dest -= 1
        elseif is_first(w)
            update_relocation_chain(ld, sw, current, dest)      # gTop refs from marks
        else
            current = downskip_combine_garbage(ld, sw, current, dest)
        end
        current -= 1
    end
    if dest != base
        sysError_noreturn(ld, "Mismatch in down phase: dest = $dest, base = $base\n")
    end
    if sw.relocation_cells != sw.relocated_cells
        sysError_noreturn(
            ld,
            "After down phase: relocation_cells = $(sw.relocation_cells); relocated_cells = $(sw.relocated_cells)"
        )
    end

    dest = base + 1                                             # scanning global stack upwards
    for current in (base + 1):top
        w = ld.gstack[current]
        is_marked(w) || continue                                # garbage: skipped cell by cell
        if is_first(w)
            update_relocation_chain(ld, sw, current, dest)
            w = ld.gstack[current]
        end
        if _is_vword(w)                                         # its entry has moved in the table
            w = gc_renumbered(ld, sw, w)
            ld.gstack[current] = w
        end
        bi = gc_box_index(ld, current)
        ld.gstack[dest] = w
        bi != 0 && (ld.vbox[bi] = dest)
        if is_upward_ref(ld, current)
            into_relocation_chain(ld, sw, dest, STG_GLOBAL)
        end
        ld.gstack[dest] = clear_marked(ld.gstack[dest])
        dest += 1
    end
    if dest - 1 != base + st.total_marked
        sysError_noreturn(
            ld,
            "Mismatch in up phase: dest = $(dest - 1), base+total_marked = $(base + st.total_marked)\n"
        )
    end
    ld.gTop = dest - 1
    return nothing
end

# ── unsweeping the marks ────────────────────────────────────────────────────────────────────────

# PORT: pl-gc.c unsweep_mark
# DIVERGES: the mark is named by (`isfli`, `i`) as in `sweep_mark` (pl-gcsweep.jl); the three fields hold the
# pointer words the chain unwinding left in them (`valPtr`): the global top and the saved bar the new position
# of the last live cell at or below the old height (0: none), the trail top the new entry index + 1 (the
# chain head of a trail height is the entry AFTER the last one, `alien_into_relocation_chain`), so the new
# count is `valPtr - 1`; a field that is no pointer word of a chain is an error.
"Turn the swept fields of the mark of choicepoint (`isfli == false`) or foreign frame `i` back into heights (pl-gc.c)."
function unsweep_mark(ld::PL_local_data{T}, isfli::Bool, i::Int)::Nothing where {T}
    m = isfli ? ld.fliframes[i].mark : ld.choices[i].mark
    tt = Int(valPtr(reinterpret(UInt64, m.trailtop))) - 1
    tt >= 0 || error(
        "GC: unsweep_mark: the trail top of mark $(i) was not relocated (field $(m.trailtop))"
    )
    nm = mark(
        tt,
        Int(valPtr(reinterpret(UInt64, m.globaltop))),
        Int(valPtr(reinterpret(UInt64, m.saved_bar)))
    )
    if isfli
        ld.fliframes[i].mark = nm
    else
        ld.choices[i].mark = nm
    end
    return nothing
end

# PORT: pl-gc.c unsweep_foreign
# DIVERGES: returns the number of marks unswept (upstream's `marks_unswept` global).
"Unsweep the marks of the foreign frames (pl-gc.c); the number of marks unswept."
function unsweep_foreign(ld::PL_local_data{T})::Int where {T}
    n = 0
    fr = ld.fli_context
    while fr != 0
        f = ld.fliframes[fr]
        if isRealMark(f.mark)
            unsweep_mark(ld, true, fr)
            n += 1
        end
        fr = f.parent
    end
    return n
end

# PORT: pl-gc.c unsweep_choicepoints
# DIVERGES: returns the number of marks unswept.
"Unsweep the marks of the choicepoints `ch` (an index) and their parents (pl-gc.c); the number of marks unswept."
function unsweep_choicepoints(ld::PL_local_data{T}, ch::Int)::Int where {T}
    n = 0
    while ch != 0
        unsweep_mark(ld, false, ch)
        n += 1
        ch = ld.choices[ch].parent
    end
    return n
end

# PORT: pl-gc.c unsweep_environments
# DIVERGES: `fr` is a frame index and the result a QUERY index (`queryOfFrame`).
"The query frame the frame chain of `fr` ends in (pl-gc.c)."
function unsweep_environments(ld::PL_local_data{T}, fr::Int)::Int where {T}
    return gc_top_query(ld, fr)
end

# PORT: pl-gc.c unsweep_stacks
# DIVERGES: `vm.frame` and `vm.choice` are indexes; the walk also ends at a query without a parent, where
# `mark_stacks`, `sweep_stacks` and `unmark_stacks` end (upstream ends it at `saved_environment == NULL`,
# which a top query has); returns the number of marks unswept.
"Unsweep the marks of the choicepoints of every query from the safe point `vm` outward (pl-gc.c); the count."
function unsweep_stacks(ld::PL_local_data{T}, vm::vm_state)::Int where {T}
    n = 0
    fr = vm.frame
    ch = vm.choice
    while fr != 0
        qf = unsweep_environments(ld, fr)
        n += unsweep_choicepoints(ld, ch)
        q = ld.queries[qf]
        q.parent == 0 && break
        fr = q.saved_environment
        ch = q.saved_bfr
    end
    return n
end

# ── the collect phase ───────────────────────────────────────────────────────────────────────────

# PORT: pl-gc.c collect_phase
# SYNC: 10.1.21 25ebf765d
# DIVERGES: the three counters live in `sw` (`marks_swept`, `relocation_chains`, `relocation_cells`,
# `relocated_cells`) and in `st` (`needs_relocation`); `saved_bar_at` is the SLOT POSITION of the saved frozen
# bar `gvars_to_term_refs` returned (0 = NULL), swept by `sweep_frozen_bar`; the trail has been compacted
# before this (`gc_trail_phase`), as upstream's `garbageCollect` does, so the trail chains are gone when the
# sweep starts. The check `relocated_cells == needs_relocation` holds only after subtracting the references to
# value-table boxes (ruling D1: the cell holds a table index, `_gcs_chainable` refuses it), which `mark_variable` counts in both
# `needs_relocation` and `vword_referrers`, once for a marked cell; that count is RETURNED. No pass over the stacks counts them:
# the C has none here, and the local stack's vector is as long as the deepest recursion made it. The other checks are
# upstream's `sysError`; `marks_swept` is upstream's assert.
"""
    collect_phase(ld, st, sw, vm; vmi_state_of = nothing, saved_bar_at = 0) -> Int

Sweep the foreign frames, the trail and the local stack, compact the global stack, unsweep the marks and
check the counters (pl-gc.c). Returns the number of references to value-table boxes (`st.vword_referrers`).
"""
function collect_phase(
    ld::PL_local_data{T}, st::gc_mark_counts, sw::gc_sweep_counts, vm::vm_state;
    vmi_state_of=nothing, saved_bar_at::Int=0
)::Int where {T}
    nvword = st.vword_referrers
    gc_renumber_boxes!(ld, sw)
    sweep_foreign(ld, st, sw)
    sweep_trail(ld, st, sw)
    sweep_stacks(ld, st, sw, vm; vmi_state_of=vmi_state_of)
    saved_bar_at != 0 && sweep_frozen_bar(ld, st, sw, saved_bar_at)
    compact_global(ld, st, sw)
    unswept = unsweep_foreign(ld) + unsweep_stacks(ld, vm)
    unswept == sw.marks_swept ||
        error("GC: marks_swept = $(sw.marks_swept) but marks_unswept = $(unswept)")
    if sw.relocation_chains != 0
        sysError_noreturn(ld, "relocation chains = $(sw.relocation_chains)")
    end
    if sw.relocated_cells != sw.relocation_cells ||
        sw.relocated_cells != st.needs_relocation - nvword
        sysError_noreturn(
            ld,
            "relocation cells = $(sw.relocation_cells); relocated_cells = $(sw.relocated_cells), " *
            "needs_relocation = $(st.needs_relocation - nvword)\n\t"
        )
    end
    return nvword
end
