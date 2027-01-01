# UPSTREAM: swipl-devel src/pl-gc.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-inline.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-debug.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of pl-gc.c at the pin (read via git show 18168e62:src/pl-gc.c; the design is in evidence/G1/g1gc6c_handoff.md)
# G1-GC (G1-6c): THE DRIVER of SWI-Prolog's stack garbage collector (pl-gc.c): `garbageCollect` (:4413-4568), the
# space check before it (`gcEnsureSpace` :4355), the VM state at the safe point (`get_vmi_state` :3725,
# `restore_vmi_state` :3800) and the tightness check after it (`tight` :5700, `shiftTightStacks` :5724,
# `clear_unused_stack` :5617). LEAF file: included after pl-gccompact.jl; it calls the phases the other G1-GC
# files hold and owns no phase of its own. `pl_garbage_collect` (pl-gc.jl) calls it with `GC_USER`.
#
# THE KERNEL ORDER OF ONE COLLECTION (the table in pl-gccompact.jl's header; evidence/G1/g1gc4b_handoff.md):
#   gc_stat_start!, the VM state, gcEnsureSpace, blockGC, clear SIG_GC, the mark_bar fix,
#   link_attvars, argument_stack_to_term_refs, gvars_to_term_refs, save_grefs,
#   mark_phase, gc_trail_begin!, tag_trail, gc_trail_phase, collect_phase,
#   restore_grefs, untag_trail, clean_attvar_chain, gc_trail_end!,
#   term_refs_to_gvars, term_refs_to_argument_stack, restore_attvars,
#   the mark_bar restore, unblockGC, `gc.inferences`, trimStacks!, gc_stat_end!, shiftTightStacks!.
# Upstream runs `tag_trail` BEFORE `mark_phase` and `compact_trail` as its own call: the kernel marks first (early
# reset reads the untagged trail) and `gc_trail_phase` is the alien pass + `compact_trail` + counter check (see
# pl-gctrail.jl and pl-gccompact.jl).
#
# THE VM STATE (`vmi_state_of`): the state of a query that is INSIDE the VM (`registers.fr != 0`) is built by
# the callback `vmi_state_of(ld, query_index) -> vm_state` (as `mark_stacks` takes it): `get_vmi_state` below
# (G1-2b), which the engine's safe points (`considerGC`, `pl_garbage_collect`) pass. The state of the
# other case — no query, or one whose registers hold no frame (upstream's `else` arm, :3779-3786) — is built
# here. A collection that needs the callback and has none (a caller that passes none: the driver alone) DECLINES (`BOOLEX_FALSE`, nothing touched, no
# statistics record): upstream's own answer for a blocked collector.

# PORT: pl-incl.h GROW_TIGHT
"The request of `shiftTightStacks` for a stack that is tight: grow it to the next size (pl-incl.h `GROW_TIGHT`)."
const GROW_TIGHT = 1

# PORT: pl-gc.c get_vmi_state as gc_get_vmi_state
# DIVERGES: (1) the registers are positions and indices (`vm_state`, pl-gcmark.jl); (2) the arm of a query inside
# the VM (`qf->registers.fr != 0`, :3735-3789: the frame, the pc, `setStartOfVMI`, the body-mode `lTop`) is the
# `vmi_state_of` callback (`get_vmi_state`, G1-2b); without one the answer is `nothing` and `garbageCollect` declines; (3) `state->frame
# = environment_frame` and the argument position are the frame's index and its base position.
"The `vm_state` of the safe point, `nothing` when the query is inside the VM and no `vmi_state_of` was given (pl-gc.c `get_vmi_state`)."
function gc_get_vmi_state(
    ld::PL_local_data{T}, qi::Int, vmi_state_of
)::Union{Nothing, vm_state} where {T}
    if qi != 0 && ld.queries[qi].registers_fr != 0
        vmi_state_of === nothing && return nothing
        return vmi_state_of(ld, qi)::vm_state
    end
    vm = ld.gc.vm                                   # ALLOC-FIX d: the collection's record (upstream: a stack local)
    vm.frame = 0                                    # ALLOC-FIX d: every field as `vm_state()` makes it
    vm.choice = 0
    vm.pc = 0
    vm.pc_start_vmi = 0
    vm.argp = 0
    vm.argp0 = 0
    vm.adepth = 0
    vm.lSave = 0
    vm.lNext = 0
    vm.new_args = 0
    vm.uwrite_count = 0
    vm.save_argp = false
    vm.in_body = false
    vm.choice = ld.BFR                              # state->choice = LD->choicepoints
    vm.lSave = ld.lTop                              # state->lSave = lTop
    vm.in_body = false
    vm.adepth = 0
    vm.new_args = 0
    vm.lNext = 0                                    # state->lNext = NULL
    vm.frame = ld.environment_frame                 # state->frame = environment_frame
    vm.pc = 0                                       # state->pc = NULL
    vm.pc_start_vmi = 0
    vm.save_argp = false
    if vm.frame != 0
        vm.argp = argFrameP(ld.frames[vm.frame].base, 0)
    end
    return vm
end

# PORT: pl-gc.c restore_vmi_state as gc_restore_vmi_state
# DIVERGES: `lTop = state->lSave`: lowering goes through `lowerLTop!` (it drops the records above), raising
# (a body-mode state that put `lTop` above the saved value) assigns.
"Put `lTop` back to the value the VM state saved (pl-gc.c `restore_vmi_state`)."
function gc_restore_vmi_state(ld::PL_local_data{T}, vm::vm_state)::Nothing where {T}
    if vm.lSave < ld.lTop
        lowerLTop!(ld, vm.lSave)
    elseif vm.lSave > ld.lTop
        ld.lTop = vm.lSave
    end
    return nothing
end

# PORT: pl-gc.c setStartOfVMI as gc_walk_start_of_vmi!
# DIVERGES: (1) the code is the clause's `codes` vector, `vm.pc`/`vm.pc_start_vmi` are 1-based indexes into it (0 = NULL), `argp`/`argp0` positions
# (`argp` only a slot of the frame here: a write-mode ARGP on the global stack is never read at `adepth > 0`); (2) `stepPC` is `pc + 1 + codeTable(op).arguments`;
# (3) SYNC: 10.1.21:
# `H_RFUNCTOR` and `H_RLIST` at `adepth` 0 open the last head argument; elsewhere they, and `B_RFUNCTOR`/`B_RLIST`, change nothing (as in the C). The pure part of `setStartOfVMI`: the walk over one clause's code;
# `as`: the C function is split in two, and `setStartOfVMI` below (the finder, which picks the clause's code) carries the C name.
"Walk the clause code from its start to the instruction that holds `vm.pc`, tracking `argp`, `argp0`, `adepth`, `in_body`; sets `vm.pc_start_vmi` (0 when none holds it) (pl-gc.c `setStartOfVMI`)."
function gc_walk_start_of_vmi!(
    gd::PL_global_data{T}, vm::vm_state, codes::Vector{code}, base::Int
)::Nothing where {T}
    pc = 1
    ep = length(codes)
    while pc <= ep
        op = fetchop(gd, codes, pc)
        nxt = pc + 1 + codeTable(op).arguments          # next = stepPC(PC)
        if nxt >= vm.pc
            vm.pc_start_vmi = pc
            return nothing
        end
        if op == H_STRING || op == H_MPZ || op == H_MPQ || op == H_LIST_FF ||
            op == H_FIRSTVAR || op == H_VAR || op == H_ATOM || op == H_SMALLINT ||
            op == H_NIL || op == H_FLOAT || op == H_VOID || op == H_PTRINT ||
            op == H_SMALLINTW
            vm.adepth == 0 && (vm.argp += 1)
        elseif op == H_VOID_N
            vm.adepth == 0 && (vm.argp += Int(codes[pc + 1]))
        elseif op == B_UNIFY_VAR || op == B_UNIFY_FIRSTVAR
            vm.argp = varFrameP(base, Int(codes[pc + 1]))
            @assert vm.adepth == 0
        elseif op == H_FUNCTOR || op == H_LIST
            if vm.adepth == 0
                vm.argp0 = vm.argp
                vm.argp += 1
            end
            vm.adepth += 1
        elseif op == B_FUNCTOR || op == B_LIST
            vm.adepth += 1
        elseif op == H_RFUNCTOR || op == H_RLIST        # last head argument: no H_POP (10.1.21)
            if vm.adepth == 0
                vm.argp0 = vm.argp
                vm.argp += 1
                vm.adepth = GC_NO_ADEPTH                # no H_POP follows
            end
        elseif op == H_POP || op == B_POP
            vm.adepth -= 1
            vm.adepth == 0 && (vm.argp0 = 0)
        elseif op == B_UNIFY_EXIT
            @assert vm.adepth == 0
        elseif op == I_ENTER || op == I_SSU_COMMIT || op == I_SSU_CHOICE
            vm.in_body = true
            @assert vm.adepth == 0 || vm.adepth == GC_NO_ADEPTH
            vm.adepth = 0
            vm.argp0 = 0
        end
        pc = nxt
    end
    vm.pc_start_vmi = 0
    return nothing
end

# PORT: pl-gc.c setStartOfVMI
# DIVERGES: `registers.pc` is an index into THAT clause's code only when `pcc` is the same vector (upstream compares addresses; a pc outside the clause finds no
# instruction): a pc in other code (a supervisor) leaves `pc_start_vmi` 0.
"Find the start of the VMI the registers of a saved query point into (pl-gc.c `setStartOfVMI`)."
function setStartOfVMI(
    ld::PL_local_data{T}, vm::vm_state, pcc::Vector{code}
)::Nothing where {T}
    fr = ld.frames[vm.frame]
    cref = fr.clause
    pred = fr.predicate::Definition{T}
    if cref !== nothing && (pred.flags & P_FOREIGN) == 0 && vm.pc != 0
        codes = (cref::ClauseRef{T}).clause.codes
        if pred === (ld.GD::PL_global_data{T}).procedures_dcall1.definition
            vm.in_body = true                           # There is no head code
        end
        if pcc === codes
            gc_walk_start_of_vmi!(_query_gd(ld), vm, codes, fr.base)
            return nothing
        end
    end
    vm.pc_start_vmi = 0
    return nothing
end

# PORT: pl-gc.c get_vmi_state
# DIVERGES: (1) the arm of a query inside the VM only (:3746-3792); the other arm is `gc_get_vmi_state`; (2) positions and indexes (`next_environment` a position as upstream's `LocalFrame`, 0 = NULL,
# `registers_argp` an `argp_t`: ARGP_SLOT is upstream's `ap > lBase`; the argument-stack entries are records); (3) `lTop` is raised through `ld.lTop`
# (only upward: `ap.pos > lTop`); `gc_restore_vmi_state` lowers it again. FOR A FOREIGN CALL (functor/3, =../2, '$length'/2: `I_FCALLDET*` saves the registers with
# FR the foreign frame): frame = that frame, argp its first slot, `save_argp` false, `pc_start_vmi` 0, `in_body` false, no new arguments.
"The `vm_state` of a query inside the VM (`registers_fr != 0`): the `vmi_state_of(ld, query_index)` callback of the collector (pl-gc.c `get_vmi_state`)."
function get_vmi_state(ld::PL_local_data{T}, qi::Int)::vm_state where {T}
    qf = ld.queries[qi]
    # ALLOC-FIX d (audit D-0971 (4)): the safe point's own state is the collection's record; a PARENT query's state is
    # a fresh object (mark_stacks / sweep_stacks build it while the record is live)
    vm = qi == ld.query ? ld.gc.vm : vm_state()
    vm.frame = 0                                    # ALLOC-FIX d: every field as `vm_state()` makes it
    vm.choice = 0
    vm.pc = 0
    vm.pc_start_vmi = 0
    vm.argp = 0
    vm.argp0 = 0
    vm.adepth = 0
    vm.lSave = 0
    vm.lNext = 0
    vm.new_args = 0
    vm.uwrite_count = 0
    vm.save_argp = false
    vm.in_body = false
    vm.choice = ld.BFR
    vm.lSave = ld.lTop
    vm.in_body = false
    vm.adepth = 0
    vm.new_args = 0
    vm.lNext = 0
    vm.frame = qf.registers_fr
    fr = ld.frames[vm.frame]
    qlTop = qf.next_environment != 0 ? qf.next_environment : ld.lTop
    if qlTop <= fr.base
        qlTop = argFrameP(fr.base, (fr.predicate::Definition{T}).arity)
    end
    vm.argp = argFrameP(fr.base, 0)
    vm.argp0 = 0
    vm.pc = qf.registers_pc.pc
    vm.save_argp = fr.clause !== nothing
    setStartOfVMI(ld, vm, qf.registers_pc.codes)
    if vm.in_body
        ap = qf.registers_argp
        at = ld.aTop
        ab = qf.aSave
        while true
            if ap.form == ARGP_SLOT                     # ap > (Word)lBase: a cell of the local stack
                newbase = argFrameP(qlTop, 0)
                if ap.pos > newbase
                    vm.new_args = ap.pos - newbase
                    vm.lNext = qlTop
                    ap.pos > ld.lTop && (ld.lTop = ap.pos)
                end
                break
            end
            if at > ab
                ap = ld.astack[at].argp                 # ap = *--at (the UWRITE bit is a field)
                at -= 1
            else
                break
            end
        end
    end
    return vm
end

# PORT: pl-gc.c clearLocalVariablesFrame
# DIVERGES: (1) the frame is its index (`ld.frames[fr]`), the slots are positions `argFrameP(f.base, i)` (+1 into `ld.slots`); (2) `setVar(*sp)` writes the word 0, the "never
# written" state, as `clear_frame_var_gc` (pl-gcwalk.jl) does: the kernel's variable of a slot is a cell on the global stack that a `*FIRSTVAR` instruction makes, and
# a collector-side helper must not allocate. Callers upstream: B_THROW (pl-vmi.c:5148) and deep_backtrack (:6959), G1-C/D.
"Set the non-argument slots of frame `fr` (`arity` up to `clause->prolog_vars`) to variables; a frame without a clause or of a foreign predicate is left alone (pl-gc.c `clearLocalVariablesFrame`)."
function clearLocalVariablesFrame(ld::PL_local_data{T}, fr::Int)::Nothing where {T}
    f = ld.frames[fr]
    pred = f.predicate::Definition{T}
    if f.clause !== nothing && (pred.flags & P_FOREIGN) == 0
        i = pred.arity                                  # size_t i = def->functor->arity
        slots = Int((f.clause::ClauseRef{T}).clause.prolog_vars)
        sp = argFrameP(f.base, i)                       # Word sp = argFrameP(fr, i)
        while i < slots                                 # for( ; i<slots; i++, sp++) setVar(*sp)
            ld.slots[sp + 1] = word(0)
            i += 1
            sp += 1
        end
    end
    return nothing
end

# PORT: pl-gc.c setLTopInBody
# DIVERGES: the state is built by `gc_get_vmi_state` with the callback `get_vmi_state` (as the engine's safe points pass it) and DROPPED, as upstream does: the only effect kept is
# the raise of `lTop` over the argument frame under construction (the in-body arm of `get_vmi_state`); `restore_vmi_state` is NOT called.
"Raise `lTop` over the argument frame of the running query's body, by building its VM state and keeping only that side effect (pl-gc.c `setLTopInBody`)."
function setLTopInBody(ld::PL_local_data{T})::Nothing where {T}
    gc_get_vmi_state(ld, ld.query, get_vmi_state)  # get_vmi_state(LD->query, &state)
    return nothing
end

# ── GENERATIONAL COLLECTION (pl-gc.c:4607-4912 at V10.1.21; doc/gc-generational.md) ──────────────
#
# Generational GC, enabled by the flag gc_generational. After each GC `ld.gen_bar` is set to `gTop`. The old generation is the
# positions `1:gen_bar`. Old cells that may point into the young generation are found on the trail (bindings at or below `mark_bar`) and in
# the remembered set. The latter holds all other stores into old cells: untrailed bindings (`_bind_const!`, `TrailAssignment!`), nb_setarg/3
# and friends and `gen_assign`. Note that the barrier must not change what is trailed, as that would change what is undone on backtracking.
#
# A minor GC only marks and compacts the young generation. The old cells that point into the young generation are copied into term references
# before marking and their relocated values are written back after the GC.
#
# THE KERNEL'S WORDS: `gen_bar` and `young_base` are HEIGHTS, so C's `p < bar` is `p <= bar` and `p >= young_base` is `p > young_base`; 0 is
# `gBase`, no old generation. A value-table word points to its box: the entries of the old
# boxes are the first `ld.gc.old_boxes` of the table (`gen_young_base!`), the minor collection's bound for such words. A position stays valid when a stack grows, so `gen_bar` and the
# remembered cells keep their values there (upstream's `update_stacks` relocates both). The BASE PREFIX (`mark_base_cells`, src/pl-gcmark.jl) is written
# in place by the engine without a barrier (upstream's are cells of the local stack): `gen_scan_roots` looks at its old cells every time.

# PORT: pl-gc.c GEN_REMEMBERED_MAX
# SYNC: 10.1.21 25ebf765d
"The size the remembered set never passes: the next collection is a major one (pl-gc.c)."
const GEN_REMEMBERED_MAX = 1 << 20

# ORIGINAL: upstream's own function of this name in pl-gc.c after our target (11.1.3, 44fbc2f64), taken with the repair it belongs to.
# SYNC: 11.1.3 44fbc2f64
# `QuickSort`, which sorts in place as `qsort` does here (the default algorithm takes a scratch vector).
"""
Sort the remembered set and delete duplicates: repeated stores into the same few old cells, e.g. by nb_setarg/3, add an
entry for each store (pl-gc.c).
"""
function gen_compact_remembered(ld::PL_local_data)::Nothing
    r = ld.gc.remembered
    n = r.count

    if n > 1
        a = r.addrs
        sort!(view(a, 1:n); alg=QuickSort)
        o = 1
        for i in 2:n
            if a[i] != a[o]
                o += 1
                a[o] = a[i]
            end
        end
        r.count = o
    end
    return nothing
end

# PORT: pl-gc.c gen_remember
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `p` is a position; the array is a vector that `resize!` grows (upstream's failing `realloc` is an error of the process here).
"Remember that the old global cell at position `p` is written without a trail entry (pl-gc.c)."
@noinline function gen_remember(ld::PL_local_data, p::Int)::Nothing
    r = ld.gc.remembered
    c = r.count

    c > 0 && r.addrs[c] == p && return nothing
    if c == length(r.addrs)
        size = c

        if c > 0                                    # SYNC: 11.1.3 44fbc2f64
            gen_compact_remembered(ld)
            c = r.count
        end
        if size == 0 || c > size >> 1               # compaction did not pay off
            nsize = size != 0 ? size * 2 : 256

            if nsize > GEN_REMEMBERED_MAX
                if c == size
                    r.overflow = true
                    return nothing
                end
            else
                resize!(r.addrs, nsize)
            end
        end
    end
    r.addrs[c + 1] = p
    r.count = c + 1
    return nothing
end

# PORT: pl-inline.h gen_assign
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `p` is a position: `p < LD->gen_bar` is `p <= ld.gen_bar`.
"""
    gen_assign(ld, p, w)

Write `w` into the global cell `p` without trailing (pl-inline.h). This is used to fill cells of a term under construction. If GC was called
between allocating the cell and filling it, the cell may have been promoted to the old generation and we must tell the GC about the
old-to-young pointer we create.
"""
@inline function gen_assign(ld::PL_local_data, p::Int, w::word)::Nothing
    p <= ld.gen_bar && gen_remember(ld, p)
    ld.gstack[p] = w
    return nothing
end

# PORT: pl-gc.c gen_forget
# SYNC: 10.1.21 25ebf765d
"Empty the remembered set (pl-gc.c)."
function gen_forget(ld::PL_local_data)::Nothing
    ld.gc.remembered.count = 0
    ld.gc.remembered.overflow = false
    return nothing
end

# ORIGINAL: `LD->gc.young_base = p` (pl-gc.c `garbageCollect`) with its count of value-table entries (ruling D1). A new entry's box is the new top
# cell, a lowered `gTop` takes the entries above it away, and a collection keeps the order: the boxes ascend (`_check_vbox!`), so the entries
# boxed at or below `h` are the first ones of the table.
"Set the height `h` of the generation this collection leaves alone (0: none), and the number of value-table entries boxed in it."
function gen_young_base!(ld::PL_local_data, h::Int)::Nothing
    ld.gc.young_base = h
    ld.gc.old_boxes = h == 0 ? 0 : searchsortedlast(ld.vbox, h)
    return nothing
end

# PORT: pl-gc.c gen_minor_gc
# SYNC: 10.1.21 25ebf765d
"Decide on a minor GC. Called before `gcEnsureSpace` (pl-gc.c)."
function gen_minor_gc(ld::PL_local_data, reason::Int)::Bool
    if ld.gc.force_major
        ld.gc.force_major = false
        return false
    end
    if !truePrologFlag(ld, PLFLAG_GC_GENERATIONAL) || reason == GC_USER ||
        ld.gc.remembered.overflow || ld.trim_stack_requested
        return false
    end
    (ld.gen_bar <= 0 || ld.gen_bar > ld.gTop) && return false
    old = ld.gen_bar                                # LD->gen_bar - gBase
    old > 2 * ld.gc.major_live + 1024 * 1024 ÷ 8 && return false
    ld.gc.minor_count >= 50 && return false

    return true
end

# PORT: pl-gc.c gen_points_young
# SYNC: 10.1.21 25ebf765d
# DIVERGES: a value-table word names an entry (`_gc_is_global_ref`); one the table no longer has is upstream's pointer above `gTop`: a
# remembered old cell may hold a word that has died.
"Does the global cell at position `p` point into the young generation (pl-gc.c)?"
@inline function gen_points_young(ld::PL_local_data, p::Int)::Bool
    w = ld.gstack[p]
    _gc_is_global_ptr(w) || return false
    _is_vword(w) && return ld.gc.old_boxes < valPtr(w) <= length(ld.vbox)
    return ld.gc.young_base < valPtr(w) <= ld.gTop
end

# PORT: pl-gc.c gen_scan_roots
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `ld.gc.gen_roots` is a vector, filled by `push!`; the old cells of the base prefix are looked at too (the head of this section).
"""
    gen_scan_roots(ld, collect) -> Int

Scan the trail and remembered set for old cells pointing into the young generation. If `collect` is true, add the positions to
`ld.gc.gen_roots`. Returns the count (pl-gc.c).
"""
function gen_scan_roots(ld::PL_local_data, collect::Bool)::Int
    count = 0
    yb = ld.gc.young_base

    collect && empty!(ld.gc.gen_roots)
    yb == 0 && return 0                             # if ( yb == gBase ) return 0

    if ld.tmp_cells != 0                            # DIVERGES: the base prefix
        for p in 1:min(ld.tmp_cells + TMP_PTR_SIZE - 1, yb)
            if gen_points_young(ld, p)
                collect && push!(ld.gc.gen_roots, p)
                count += 1
            end
        end
    end
    for e in ld.trail                               # for(TrailEntry te = tBase; te < tTop; te++)
        (e == 0 || isTrailVal(e)) && continue
        p = _trail_loc(e)
        if 0 < p <= yb && gen_points_young(ld, p)
            collect && push!(ld.gc.gen_roots, p)
            count += 1
        end
    end
    for i in 1:(ld.gc.remembered.count)
        p = ld.gc.remembered.addrs[i]

        if p <= yb && gen_points_young(ld, p)
            collect && push!(ld.gc.gen_roots, p)
            count += 1
        end
    end

    return count
end

# PORT: pl-gc.c gen_verify
# SYNC: 10.1.21 25ebf765d
# DIVERGES: upstream has it in a debug build only (`O_DEBUG`), where it prints the first ten and reports the system error. Here it
# answers the positions, prints none of them, and its caller reports the system error (the topic `MSG_GC_GEN_VERIFY`, `gen_verify_enabled`).
"""
    gen_verify(ld) -> Vector{Int}

The old cells that point into the young generation and are not in `ld.gc.gen_roots`; none, if the barrier is complete. Must be called after
collecting the roots and before marking (pl-gc.c).
"""
function gen_verify(ld::PL_local_data)::Vector{Int}
    sorted = sort(ld.gc.gen_roots)                  # qsort(sorted, n, sizeof(Word), cmp_word_ptr)
    missing_roots = Int[]
    for p in 1:(ld.gc.young_base)
        if gen_points_young(ld, p) && isempty(searchsorted(sorted, p))
            push!(missing_roots, p)
        end
    end
    return missing_roots
end

# PORT: pl-debug.h MSG_GC_GEN_VERIFY
const MSG_GC_GEN_VERIFY = 130

# PORT: pl-gc.c gen_verify_enabled
# SYNC: 10.1.21 25ebf765d
# `#define gen_verify_enabled() DEBUGGING(MSG_GC_GEN_VERIFY)` (swipl-devel af9e2e7e, src/pl-gc.c:4795; `DEBUGGING`: src/pl-builtin.h:510,
# the topic's bit of `GD->debug_topics`).
# DIVERGES: upstream has it in a debug build only (`O_DEBUG`, else false: pl-gc.c:4818); here it is read at run time, only read. Off until
# `prolog_debug('MSG_GC_GEN_VERIFY')`; false for an engine with no database.
"Is the check of the generational barrier on (pl-gc.c): the debug topic `MSG_GC_GEN_VERIFY`?"
function gen_verify_enabled(ld::PL_local_data{T})::Bool where {T}
    gd = ld.GD
    return gd !== nothing && MSG_GC_GEN_VERIFY in gd.debug_topics
end

# PORT: pl-gc.c gen_check_no_marks
# SYNC: 10.1.21 25ebf765d
# DIVERGES: as `gen_verify`: the number of cells with a mark or first bit, none printed; its caller reports the system error.
"The number of global cells that still have a GC mark bit (pl-gc.c); 0 outside a collection."
function gen_check_no_marks(ld::PL_local_data)::Int
    return count(p -> (ld.gstack[p] & GC_MASK) != 0, 1:(ld.gTop))
end

# PORT: pl-gc.c gen_roots_to_term_refs
# SYNC: 10.1.21 25ebf765d
"""
    gen_roots_to_term_refs(ld) -> Int

Copy the values of the old cells that point into the young generation into term references, so the normal machinery marks and relocates
them. The frame's handle, 0 for a major collection (pl-gc.c).
"""
function gen_roots_to_term_refs(ld::PL_local_data{T})::Int where {T}
    if gen_verify_enabled(ld)
        bad = gen_check_no_marks(ld)
        bad == 0 || sysError(ld, "GEN: $bad cells with mark bits")
    end
    ld.gc.young_base == 0 && return 0
    n = gen_scan_roots(ld, true)

    if gen_verify_enabled(ld)
        missing_count = length(gen_verify(ld))
        missing_count == 0 ||
            sysError(ld, "GEN: $missing_count missing old-to-young pointers")
    end

    fid = PL_open_foreign_frame(ld)
    fid == 0 && error("GC: no local space for gen_roots_to_term_refs")
    for i in 1:n
        gc_new_term_ref!(ld, ld.gstack[ld.gc.gen_roots[i]])
    end

    return fid
end

# PORT: pl-gc.c gen_remember_trailed_assignments
# SYNC: 10.1.21 25ebf765d
"""
    gen_remember_trailed_assignments(ld)

If survivors are not promoted, backtracking may restore a young saved value of a trailed assignment into an old cell. Such cells must be in
the remembered set. Called after `untag_trail` (pl-gc.c).
"""
function gen_remember_trailed_assignments(ld::PL_local_data)::Nothing
    trail = ld.trail
    for i in 2:length(trail)                        # for(TrailEntry te = tBase+1; te < tTop; te++)
        if isTrailVal(trail[i])
            gp = trailValP(trail[i])
            p = _trail_loc(trail[i - 1])

            isOldCell(ld, p) && gen_points_young(ld, gp) && gen_remember(ld, p)
        end
    end
    return nothing
end

# PORT: pl-gc.c gen_term_refs_to_roots
# SYNC: 10.1.21 25ebf765d
"""
    gen_term_refs_to_roots(ld, fid, keep)

Write the relocated values back into the old cells. If the young generation is not promoted (`keep`), the GC may have deleted the trail
entries for some of these cells. Hence, we must add them to the remembered set (pl-gc.c).
"""
function gen_term_refs_to_roots(
    ld::PL_local_data{T}, fid::Int, keep::Bool
)::Nothing where {T}
    if fid != 0
        f = ld.fliframes[fliFrameOfFid(ld, fid)]
        n = length(ld.gc.gen_roots)

        f.size == n ||                              # assert(fr->size == n)
            error("GC: gen_term_refs_to_roots: $(n) roots for a frame of $(f.size)")
        # SYNC: 11.1.3 44fbc2f64: the roots hold every old cell of the remembered set that points young: rebuild it
        keep && gen_forget(ld)
        for i in 1:n
            p = ld.gc.gen_roots[i]

            ld.gstack[p] = gc_get_value(ld.slots[_gc_fli_slot(f, i - 1)])
            keep && gen_points_young(ld, p) && gen_remember(ld, p)
        end
        keep && gen_compact_remembered(ld)

        PL_close_foreign_frame(ld, fid)
    end
    empty!(ld.gc.gen_roots)
    return nothing
end

# PORT: pl-gc.c gcEnsureSpace
# SYNC: 10.1.21 25ebf765d
# DIVERGES: (1) `lneeded` is in positions; (2) the frame `save_grefs` opens is counted (upstream's `LD->attvar.gc_attvars` is a term
# reference that always exists); (3) a growth never moves anything, so the `rc == false` ("shifted") answer only tells the caller to build
# the VM state again.
"Make room on the local stack for the term references the collection saves; `BOOLEX_TRUE`, `BOOLEX_FALSE` (grown) or an overflow code (pl-gc.c)."
function gcEnsureSpace(ld::PL_local_data{T}, vm::vm_state)::boolex_t where {T}
    rc = BOOLEX_TRUE
    # SYNC: 11.1.3 440cb8e15
    lneeded = MINFOREIGNSIZE                        # PL_open_foreign_frame() demands this above the frame itself
    lneeded += SIZEOF_FLIFRAME + ld.gvar_grefs      # gvars_to_term_refs() always opens a frame
    if ld.frozen_bar != 0
        lneeded += 1
    end
    if ld.gc.young_base > 0                         # if ( LD->gc.young_base > gBase )
        lneeded += SIZEOF_FLIFRAME + gen_scan_roots(ld, false)
    end
    if vm.save_argp
        lneeded += SIZEOF_FLIFRAME + ld.aTop + 1
    end
    if ld.attvar_call_residue_vars_count != 0 && ld.attvar_attvars != 0
        lneeded += SIZEOF_FLIFRAME + count_need_protection_attvars(ld)
    end
    if ld.attvar_attvars != 0                       # DIVERGES (2)
        lneeded += SIZEOF_FLIFRAME + 1
    end

    if ld.lTop + lneeded > ld.lMax
        if ld.lTop + lneeded > ld.lMax + ld.local_spare
            gc_restore_vmi_state(ld, vm)
            rc2 = growLocalSpace(ld, lneeded, ALLOW_SHIFT)
            rc2 != BOOLEX_TRUE && return rc2
            rc = BOOLEX_FALSE
        else
            enableSpareStack!(ld, true)
        end
    end
    return rc
end

# PORT: pl-gc.c clear_unused_stack
# DIVERGES: the body is `DEBUG(CHK_SECURE, ...)`, which a release build of swipl (the pin) leaves out: it writes
# nothing, and so does this.
"Write illegal values in the unused part of the stacks: a debug-build action, nothing in a release build (pl-gc.c)."
function clear_unused_stack(ld::PL_local_data{T})::Nothing where {T}
    return nothing
end

# PORT: pl-gc.c tight
# DIVERGES: the stack is named; the sizes are `_size_stack` and `_used_stack` (src/pl-prims.jl), in bytes. The room is the C's `(size_t)roomStackP(s)`:
# a stack past its size (an unchecked allocation, `allocGlobalCells!`) has a room no margin reaches, so it is not tight.
"Is the stack `which` (`:local`, `:global`, `:trail`) too tight after a collection? `GROW_TIGHT` or 0 (pl-gc.c `tight`)."
function tight(ld::PL_local_data{T}, which::Symbol)::Int where {T}
    size = _size_stack(ld, which)                   # sizeStackP(s)
    min_room = size ÷ 3
    spare_gap = 8 * _spare_gap(ld, which)           # s->def_spare - s->spare

    if which === :trail                             # if ( s == (Stack)&LD->stacks.trail )  See (*) upstream
        min_room += _size_stack(ld, :global) ÷ GLOBAL_TRAIL_RATIO
    end

    min_free = 8 * _min_free(ld, which)
    if min_room < min_free                          # if ( min_room < s->min_free )
        min_room = min_free
    end

    room = size - _used_stack(ld, which)            # roomStackP(s)
    if 0 <= room < min_room + spare_gap             # if ( (size_t)roomStackP(s) < min_room + spare_gap )
        return GROW_TIGHT
    end

    return 0
end

# PORT: pl-gc.c shiftTightStacks as shiftTightStacks!
"Grow the stacks that are tight after a collection: `BOOLEX_TRUE` or an overflow code (pl-gc.c `shiftTightStacks`)."
function shiftTightStacks!(ld::PL_local_data{T})::boolex_t where {T}
    l = tight(ld, :local)
    g = tight(ld, :global)
    t = tight(ld, :trail)

    if (l | g | t) != 0
        return growStacks(ld, l, g, t)
    else
        clear_unused_stack(ld)
    end

    return BOOLEX_TRUE
end

# ── TRACE_GC FLAG (pl-gc.c:4091-4170 at V10.1.21) ──
#
# With the flag trace_gc, stack GC and stack shifts report what they did. They cannot do so immediately: printing a message calls Prolog, which is
# not allowed while the stacks are being collected or shifted, and writing to user_error may call Prolog if this is a Prolog defined stream.
# Therefore they queue an event and raise SIG_TRACE_GC, which calls `print_gc_trace` at a safe point.

# PORT: pl-gc.c queue_gc_trace
# SYNC: 10.1.21 ef5d47a01
"Queue the `trace_gc` event `ev` and ask for the signal that prints it (pl-gc.c)."
function queue_gc_trace(ld::PL_local_data, ev::gc_trace_event)::Nothing
    q = ld.gc.trace

    if length(q.events) < GC_TRACE_QUEUE_SIZE
        push!(q.events, ev)
    else
        q.dropped += 1
    end

    raiseSignal(ld, SIG_TRACE_GC)                   # PL_raise(SIG_TRACE_GC)
    return nothing
end

# ORIGINAL: one `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, outer, 1, PL_FUNCTOR_CHARS, inner, N, ...)` of `print_gc_trace`: the
# first `n` integers of `v`, the time (when `at` is not 0) as argument `at` between them.
"Print the informational message `outer(inner(...))` of the `trace_gc` flag; false when that raised."
function _gc_trace_message(
    ld::PL_local_data{T}, outer::Symbol, inner::Symbol, v::NTuple{6, Int}, n::Int, at::Int,
    time::Float64
)::Bool where {T}
    msg = PL_new_term_ref(ld)
    t = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    arity = at == 0 ? n : n + 1
    PL_unify_functor(ld, msg, mk_sym(T, outer), 1) && _PL_get_arg(ld, 1, msg, t) &&
    PL_unify_functor(ld, t, mk_sym(T, inner), arity) || return false
    k = 0
    for i in 1:arity
        _PL_get_arg(ld, i, t, a) || return false
        if i == at
            PL_unify_float(ld, a, time) || return false
        else
            k += 1
            PL_unify_int64(ld, a, v[k]) || return false
        end
    end
    return printMessage(ld, :informational, msg)
end

# PORT: pl-gc.c print_gc_trace
# SYNC: 10.1.21 ef5d47a01, 25ebf765d
# DIVERGES: the queue is a vector (`popfirst!` is upstream's `memmove`).
"Print the queued events of the flag `trace_gc`: `gc(done(...))`, `gc(minor(...))`, `shift(done(...))`; false with an exception (pl-gc.c)."
function print_gc_trace(ld::PL_local_data{T})::Bool where {T}
    q = ld.gc.trace
    rc = true

    while rc && !isempty(q.events)
        ev = popfirst!(q.events)

        rc = if ev.type == GC_TRACE_GC || ev.type == GC_TRACE_MINOR_GC
            # global gained, trail gained, the time, global used, trail used, global free, trail free
            inner = ev.type == GC_TRACE_GC ? :done : :minor
            _gc_trace_message(ld, :gc, inner, ev.v, 6, 3, ev.time)
        else                                        # GC_TRACE_SHIFT: local size, global size, trail size, the time
            _gc_trace_message(ld, :shift, :done, ev.v, 3, 4, ev.time)
        end
    end

    if !rc                                          # exception: discard the rest; the caller propagates it
        empty!(q.events)
        q.dropped = 0
    elseif q.dropped != 0
        dropped = Int(q.dropped)

        q.dropped = 0
        rc = _gc_trace_message(ld, :gc, :dropped, (dropped, 0, 0, 0, 0, 0), 1, 0, 0.0)
    end

    return rc
end

# PORT: pl-gc.c garbageCollect
# DIVERGES: (1) the VM state comes from `gc_get_vmi_state` and the callback `vmi_state_of` (G1-2b): a query inside the
# VM without the callback DECLINES (`BOOLEX_FALSE`) before anything is touched, no statistics record is written;
# (2) `LD->gc.saved_sigmask` is a `Ref` in `ld.gc` and the set to block is the engine's memo of `allSignalMask` (`blockSignals(ld, old)`);
# (3) `setVar(*gTop)` ("always one space") is not needed: a position is a height, the cell above the top is not part of
# the heap; (4) the kernel order of the trail half (`mark_phase` before `tag_trail`, `gc_trail_phase` for the
# `compact_trail` call: see the header); (5) the bar that was `NO_MARK_BAR` is not lowered to the new top, since the
# `finally` gives it that value back (upstream lowers it and restores it too);
# (6) the flags (`blocked`, `active`, the bar) are restored by a `finally`: a collection that throws (a corrupted
# heap, `error`) leaves the engine unblocked; (7) `trimStacks` takes `LD->trim_stack_requested` (G1-A; set by `outOfStack!`, cleared by `trimStacks!`;
# the writers of pl-wam.c:1976 and :1995 are the resumeAfterException/exceptionUnwindGC edits of G1-C/D, that of thread_idle/2 is in src/pl-alloc.jl); (8) the `CHK_SECURE`
# checks are not kept; (9) `collect_phase`'s count of references to value-table boxes (ruling D1) is
# non-negative by construction; the driver does not use it; (10) what the C does between `enterGC()` and `leaveGC()` is
# `_garbageCollect_entered!`, so that `leaveGC` is a `finally` (a collection that throws gives the lock back).
# SYNC: 10.1.21 ef5d47a01, 25ebf765d (the minor collection; the `trace_gc` messages; `profExit` after `gc_stat_end`)
# DIVERGES: (11) a collection that throws leaves no old generation behind (`gen_bar` 0, `young_base` 0): the next one is a major one.
"""
    garbageCollect(ld, reason; vmi_state_of = nothing) -> boolex_t

Run the stack garbage collector (pl-gc.c): `BOOLEX_TRUE` when it ran and the stacks are not too tight,
`BOOLEX_FALSE` when it is blocked, turned off (`gc` flag) or needs a `vmi_state_of` it was not given, or an
overflow code. `reason` is a `GC_*` word; `vmi_state_of(ld, query_index) -> vm_state` builds the VM state of a
query that is inside the VM (G1-2b), and the state of every parent query the walk meets.
"""
function garbageCollect(
    ld::PL_local_data{T}, reason::Int; vmi_state_of=nothing
)::boolex_t where {T}
    if ld.gc.status.blocked != 0 || !truePrologFlag(ld, PLFLAG_GC)
        return BOOLEX_FALSE
    end
    if vmi_state_of === nothing && ld.query != 0 && ld.queries[ld.query].registers_fr != 0
        return BOOLEX_FALSE                         # DIVERGES (1): the callback of G1-2b is missing
    end
    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0

    gc_stat_start!(ld, ld.gc.stats, UInt64(reason))

    @assert ld.fast_condition == 0
    save_backtrace("GC")

    vm = gc_get_vmi_state(ld, ld.query, vmi_state_of)::vm_state
    safeLTop = ld.lTop                              # include ARGP in body mode
    minor = gen_minor_gc(ld, reason)
    minor && gen_compact_remembered(ld)             # SYNC: 11.1.3 44fbc2f64
    gen_young_base!(ld, minor ? ld.gen_bar : 0)
    rc = gcEnsureSpace(ld, vm)
    if Int(rc) < 0
        gen_young_base!(ld, 0)
        return rc
    elseif rc == BOOLEX_FALSE                       # grown; reload
        vm = gc_get_vmi_state(ld, ld.query, vmi_state_of)::vm_state
    end
    gen_young_base!(ld, minor ? ld.gen_bar : 0)
    old_size = ld.gc.young_base                     # LD->gc.young_base - gBase
    minor || (ld.gen_bar = 0)                       # a major GC moves everything: gen_bar is invalid during GC
    prof_def = if ld.profile.active != PROF_INACTIVE        # GD->procedures.dgarbage_collect1->definition
        _query_gd(ld).procedures_dgarbage_collect1.definition
    else
        nothing
    end

    prof_node = 0
    saved_sigmask = ld.gc.saved_sigmask
    enterGC(ld)
    try
        blockSignals(ld, saved_sigmask)             # blockSignals(&LD->gc.saved_sigmask)
        try
            prof_node = _garbageCollect_entered!(
                ld, vm, safeLTop, prof_def, minor, vmi_state_of
            )
        finally
            unblockSignals(saved_sigmask)           # unblockSignals(&LD->gc.saved_sigmask)
        end
    finally
        leaveGC(ld)
    end

    stats = gc_stat_end!(ld, ld.gc.stats, minor)

    if prof_node != 0 && ld.profile.active != PROF_INACTIVE     # #ifdef O_PROFILE: after gc_stat_end(): the
        profExit(ld, prof_node)                     # profiler adds the gained memory
    end

    if verbose
        queue_gc_trace(
            ld,
            gc_trace_event(
                minor ? GC_TRACE_MINOR_GC : GC_TRACE_GC,
                (
                    stats.global_before - stats.global_after,
                    stats.trail_before - stats.trail_after,
                    stats.global_after, stats.trail_after,
                    8 * (_globalMax(ld) - ld.gTop),             # roomStack(global)
                    8 * (_trailMax(ld) - length(ld.trail))      # roomStack(trail)
                ),
                stats.gc_time
            )
        )
    end

    if minor &&                                     # minor GC did not free enough
        old_size > ld.gc.major_live + ld.gc.major_live ÷ 4 &&
        (tight(ld, :global) != 0 || tight(ld, :trail) != 0)
        ld.gc.force_major = true                    # avoid growing the stacks
        return garbageCollect(ld, reason; vmi_state_of=vmi_state_of)
    end

    return shiftTightStacks!(ld)
end

# ORIGINAL: the statements of upstream's `garbageCollect` between `enterGC()` and `leaveGC()` (pl-gc.c:4448-4554), see its DIVERGES (10).
"The part of `garbageCollect` that runs with the engine's `scan_lock` held: mark, compact, collect, trim the stacks. The profile node it entered, or 0."
function _garbageCollect_entered!(
    ld::PL_local_data{T}, vm::vm_state, safeLTop::Int,
    prof_def::Union{Nothing, Definition{T}},
    minor::Bool, vmi_state_of::F
)::Int where {T, F}
    blockGC(ld, 0)                                  # avoid recursion due to
    clearGcSignal!(ld, SIG_GC)                      # PL_clearsig(SIG_GC)
    ld.gc.status.active = true

    no_mark_bar = ld.mark_bar == NO_MARK_BAR
    if no_mark_bar
        ld.mark_bar = ld.gTop                       # otherwise we cannot relocate
    end

    prof_node = 0                                   # #ifdef O_PROFILE (pl-gc.c:4459-4462)
    if prof_def !== nothing
        prof_node = profCall(ld, prof_def)
    end

    done = false
    try
        st = ld.gc.mark_counts                      # needs_relocation = 0, total_marked = 0, ... (LD->gc; ALLOC-FIX d)
        st.total_marked = 0
        st.needs_relocation = 0
        st.local_marked = 0
        st.trailcells_deleted = 0
        st.vword_referrers = 0
        attvars = link_attvars(ld)
        astack = argument_stack_to_term_refs(ld, vm)
        gvar_saves, saved_bar_at = gvars_to_term_refs(ld)
        genroots = gen_roots_to_term_refs(ld)
        grefs = save_grefs(ld)
        mark_phase(ld, st, vm; vmi_state_of=vmi_state_of)

        ts = gc_trail_begin!(ld)                    # tTop->address = 0
        tag_trail(ld, ts)
        sw = ld.gc.sweep_counts                     # relocation_chains = 0, ... (LD->gc; ALLOC-FIX d)
        sw.relocation_chains = 0
        sw.relocation_cells = 0
        sw.alien_relocations = 0
        sw.marks_swept = 0
        sw.relocated_cells = 0
        gc_trail_phase(ld, st, sw, ts, vm)          # compact_trail()
        collect_phase(ld, st, sw, vm; vmi_state_of=vmi_state_of, saved_bar_at=saved_bar_at)
        restore_grefs(ld, grefs)
        untag_trail(ld, ts)
        clean_attvar_chain(ld)
        gc_trail_end!(ld, ts)

        gen_term_refs_to_roots(ld, genroots, vm.global_argp)
        if minor && vm.global_argp
            gen_remember_trailed_assignments(ld)
        end
        if gen_verify_enabled(ld)
            bad = gen_check_no_marks(ld)
            bad == 0 || sysError(ld, "GEN: $bad cells with mark bits")
        end
        term_refs_to_gvars(ld, gvar_saves, saved_bar_at)
        term_refs_to_argument_stack(ld, vm, astack)
        restore_attvars(ld, attvars)

        if !no_mark_bar && ld.mark_bar > ld.gTop    # LD->mark_bar is not relocated: keep it safe
            ld.mark_bar = ld.gTop
        end

        if minor
            ld.gc.minor_count += 1
        else
            ld.gc.minor_count = 0
            ld.gc.major_live = ld.gTop              # gTop-gBase
        end
        if !truePrologFlag(ld, PLFLAG_GC_GENERATIONAL)
            ld.gen_bar = 0                          # no old generation: no barrier
            gen_forget(ld)
        elseif !vm.global_argp                      # promote all survivors
            ld.gen_bar = ld.gTop
            gen_forget(ld)
        elseif !minor
            ld.gen_bar = 0
            gen_forget(ld)
        end

        gc_restore_vmi_state(ld, vm)                # restore_vmi_state(&state)
        done = true
    finally
        gen_young_base!(ld, 0)                      # LD->gc.young_base = NULL
        done || (ld.gen_bar = 0)                    # DIVERGES (11)
        if no_mark_bar
            ld.mark_bar = NO_MARK_BAR
        end
        ld.gc.status.active = false
        unblockGC(ld, 0)
    end
    ld.gc.inferences = ld.statistics.inferences

    preShiftLTop = ld.lTop                          # see (*) above: safe over trimStacks() (shift)
    ld.lTop = safeLTop
    trimStacks!(ld, ld.trim_stack_requested)        # trimStacks(LD->trim_stack_requested)
    ld.lTop = preShiftLTop
    return prof_node
end

# ── MARK1: the names of pl-gc.c that a release build or the vector stacks leave without work ──
# Each is a PORT marker, a DIVERGES line and a real no-op body, as `clear_unused_stack` above and `PL_check_stacks` (src/pl-gc.jl) do; the table with the
# reason per name and what Julia does instead is evidence/MARK1/table.md. A no-op does not count in the port inventory until the audit rules so.

# ── MARK1 / debug-only checks and prints (O_DEBUG / O_MAINTENANCE / CHK_SECURE) ──

# PORT: pl-gc.c recordMark
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`recordMark(p)` (pl-gc.c): pushes a global address on the mark list under `CHK_SECURE`; empty in a release build."
function recordMark(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c print_addr
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`print_addr(adr, buf)` (pl-gc.c): formats an address as `global(n)`/`local(n)`/`trail(n)` for debug output."
function print_addr(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c print_val
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`print_val(w, buf)` (pl-gc.c): formats a cell value with its mark bits, for debug output."
function print_val(ld::PL_local_data, w::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c do_check_relocation
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`do_check_relocation(p, file, line)` (pl-gc.c): `CHK_SECURE` check that an address was announced and not chained twice."
function do_check_relocation(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c do_relocated_cell
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`do_relocated_cell(p)` (pl-gc.c): `CHK_SECURE` check that an address is updated once; `relocated_cells++`."
function do_relocated_cell(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c printNotRelocated
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`printNotRelocated()` (pl-gc.c): dumps the cells still `RELOC_CHAINED`."
function printNotRelocated(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-gc.c cmp_address
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`cmp_address(vp1, vp2)` (pl-gc.c): `qsort` comparator of `mark_base`, used by the debug check after the mark phase."
function cmp_address(ld::PL_local_data, a::Int, b::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c check_marked
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_marked(s)` (pl-gc.c): re-counts the marked cells against `total_marked` after a mark step."
function check_marked(ld::PL_local_data, s::AbstractString)::Nothing
    return nothing
end

# PORT: pl-gc.c startOfVMI
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`startOfVMI(qf)` (pl-gc.c): builds a `vm_state` from a query frame and calls `setStartOfVMI`."
function startOfVMI(ld::PL_local_data, qf::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c alloc_start_map
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`alloc_start_map()` (pl-gc.c): allocates the bitmap of cell starts used by the debug checks."
function alloc_start_map(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-gc.c set_start
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`set_start(m)` (pl-gc.c): sets one bit of the cell-start bitmap."
function set_start(ld::PL_local_data, m::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c is_start
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`is_start(m)` (pl-gc.c): reads the cell-start bitmap; false here, as no bitmap is built."
function is_start(ld::PL_local_data, m::Int)::Bool
    return false
end

# PORT: pl-gc.c scan_global
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`scan_global(flags)` (pl-gc.c): walks the global stack and reports illegal marks and references; false here, as a release build answers."
function scan_global(ld::PL_local_data, flags::Int)::Bool
    return false
end

# PORT: pl-gc.c check_mark
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_mark(m)` (pl-gc.c): asserts that a `mark` lies in the trail and global areas."
function check_mark(ld::PL_local_data, m::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c check_environments
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_environments(fr, PC, key)` (pl-gc.c): walks the frames and sums `checkData` over their arguments."
function check_environments(ld::PL_local_data, fr::Int, pc::Int, key::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c check_choicepoints
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_choicepoints(ch)` (pl-gc.c): walks the choicepoints calling `check_mark` and `check_environments`."
function check_choicepoints(ld::PL_local_data, ch::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c check_foreign
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_foreign()` (pl-gc.c): walks the foreign frames' term references."
function check_foreign(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-gc.c check_trail
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_trail()` (pl-gc.c): checks every trail entry."
function check_trail(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-gc.c check_new_arguments
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`check_new_arguments(state)` (pl-gc.c): `checkData` over the arguments of a frame being built."
function check_new_arguments(ld::PL_local_data, state::vm_state)::Nothing
    return nothing
end

# ── MARK1 / ported inline at the call sites; marker rows ──

# PORT: pl-gc.c needsRelocation
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. The debug variant (hash-table check) is a release no-op.
"`needsRelocation(p)` (pl-gc.c): release macro `needs_relocation++`."
function needsRelocation(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c markLocal
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. The debug variant (hash-table check) is a release no-op.
"`markLocal(p)` (pl-gc.c): release macro `local_marked++`."
function markLocal(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c processLocal
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. The debug variant (hash-table check) is a release no-op.
"`processLocal(p)` (pl-gc.c): release macro `local_marked--`."
function processLocal(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c push_marked
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. The vector `marked` is a local of that function.
"`push_marked(p)` (pl-gc.c): pushes a FIRST-marked address on `LD->cycle.vstack`."
function push_marked(ld::PL_local_data, p::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c popall_marked
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. The vector `marked` is a local of that function.
"`popall_marked()` (pl-gc.c): pops all pushed addresses, clearing the FIRST bit of each."
function popall_marked(ld::PL_local_data)::Nothing
    return nothing
end

# ── MARK1 / O_PLMT locks of a collecting thread ──

# PORT: pl-gc.c enterGC
# DIVERGES: called with the engine whose stacks change, by the task that runs it. The callers are upstream's two (`garbageCollect`,
# `grow_stacks!`) and the places where a vector that another thread scans is replaced outside `grow_stacks!`: `_growGlobalStack!`,
# `_resize_local!`, `register_term_stack!`, `alloc_term` (upstream's stacks are one block, moved by `grow_stacks` alone).
# LOCK ORDER: `scan_lock` is taken last. Between `enterGC` and `leaveGC` no lock is waited for that a scanning thread may hold
# (`forThreadLocalDataUnsuspended`). The lock is counting (`popPredicateAccess!` may take it inside), upstream's is not.
# A scan takes `L_TABLE` while it holds another engine's `scan_lock` (`markPredicatesInEnvironments!`), so a path that may hold
# `L_TABLE` takes no `scan_lock`. Opening a foreign frame is such a path: `pushFliFrame!` grows its pool without the lock
# (`_more_records!`, src/pl-gc.jl; test/core_lang/test_s13pool_wb.jl holds `L_TABLE` there).
"The stacks of `ld` are about to change: hold its `scan_lock`, taken by the outermost call, against atom and clause GC (pl-gc.c `enterGC`)."
function enterGC(ld::PL_local_data)::Nothing
    if ld.gc.active == 0                                # if ( !LD->gc.active )
        lock(ld.scan_lock)                              #   simpleMutexLock(&LD->thread.scan_lock);
    end
    ld.gc.active += 1                                   # LD->gc.active++;
    return nothing
end

# PORT: pl-gc.c leaveGC
# DIVERGES: every caller calls it in a `finally` (forced: a Julia exception must not leave the lock held).
"The stacks of `ld` can be read again: the outermost call gives the `scan_lock` back (pl-gc.c `leaveGC`)."
function leaveGC(ld::PL_local_data)::Nothing
    ld.gc.active -= 1
    if ld.gc.active == 0                                # if ( --LD->gc.active == 0 )
        unlock(ld.scan_lock)                            #   simpleMutexUnlock(&LD->thread.scan_lock);
    end
    return nothing
end

# ── ATOM-GC: the marks of the stacks (pl-gc.c:5740-5870; S13AGM1) ──
# `pl_garbage_collect_atoms` (src/pl-fli.jl, pl-atom.c:1448) calls `markAtomsOnStacks`. A mark is the bit
# `ATOM_MARKED_REFERENCE` of the atom's `references` (`markAtom`, src/pl-atom.jl).

# A RUNNING THREAD'S STACKS ARE READ, AS UPSTREAM DOES (S13STACKW). The scanned thread is not stopped: it stores words on its stacks, plainly,
# while they are walked. What upstream relies on, and so do we:
#   * the stacks are replaced, and a stack collection runs, only under `scan_lock` (`enterGC`), which the scanning thread holds;
#   * a word is read whole, old or new (`_scan_word`). A stale one marks an atom too many, which is allowed;
#   * an atom that is new on the stacks is announced by its thread (`pushVolatileAtom`), and `atoms_unregistering` is marked first;
#   * an atom that moves between the stacks is found by the ORDER: the local stack, then the read of `gTop`, then the global stack.
# ORIGINAL: upstream's stacks hold words only. The kernel has two vectors of TERMS beside them, `ld.vtable` (the values of the global
# stack) and `ld.slot_values` (the values of local cells). They are NOT read here: a term is several words, which its thread may be
# storing. Nothing is missed: both hold grounded values only (`_word_of!`, `_slot_store!` and the import of a compound give a symbol, so a
# blob too, its atom word), and a grounded value names no atom. `_check_vbox!` and `_check_side_values!` (src/pl-gc.jl) check it.

# ORIGINAL: `*current` of the scans: one whole load of a word another thread may be storing, not repeated by the compiler.
"The word at `i` of a stack whose `scan_lock` is held; `i` is not above the length the vector had under the lock."
@inline _scan_word(v::Vector{word}, i::Int)::word =
    GC.@preserve v unsafe_load(pointer(v), i, :monotonic)

# PORT: pl-gc.c markAtomsOnGlobalStack
# DIVERGES: the stack has no indirect header (a string, a float, a big integer is an entry of the value table `ld.vtable`, its word on the
# stack is no atom), so there is no `isIndirectHdr` skip. The fence keeps the read of `gTop` behind the scan of the local stack (see above).
# LEFT OUT: the O_DEBUG_ATOMGC log line.
# SYNC: 10.1.21. `functors` is upstream's `mark == markAtom`: a global AGC also marks functors.
"Mark every atom on the global stack of `ld`, up to its top, and with `functors` every functor (pl-gc.c)."
function markAtomsOnGlobalStack(
    ld::PL_local_data{T}, mark::F=a -> markAtom(ld.atoms, a), functors::Bool=false
)::Nothing where {T, F}
    Threads.atomic_fence()
    gtop = ld.gTop
    gstack = ld.gstack

    for current in 1:min(gtop, length(gstack))          # for(current = gbase; current < gtop; current++ )
        w = _scan_word(gstack, current)

        if isAtomW(w)
            mark(w)                                     # (*mark)(word2atom(w))
        elseif functors && isFunctor(w)
            markFunctor(ld.functors, w)
        end
    end
    return nothing
end

# PORT: pl-gc.c AGC_LOCAL_MARGIN
"The words above `lTop` that atom GC scans too: the header and the arguments of a frame a call is building there (pl-gc.c)."
const AGC_LOCAL_MARGIN = SIZEOF_LOCALFRAME + MAXARITY

# PORT: pl-gc.c markAtomsOnLocalStack
# DIVERGES: the cells are `ld.slots`, 1-based (`lTop` is the number of positions in use); a frame's header is a record of
# `ld.frames` and its positions here hold what an earlier frame left (a mark too many, as upstream allows; `clear_header_cells!`) or 0, an
# unbound variable, no atom. A cell that is `SLOT_VALUE` has a grounded value in `ld.slot_values`: no atom (see above).
"Mark every atom on the local stack of `ld`, up to `AGC_LOCAL_MARGIN` words above its top (pl-gc.c)."
function markAtomsOnLocalStack(
    ld::PL_local_data{T}, mark::F=a -> markAtom(ld.atoms, a), functors::Bool=false
)::Nothing where {T, F}
    ltop = ld.lTop
    lmax = ld.lMax
    lend = (lmax - ltop) % UInt > AGC_LOCAL_MARGIN ? ltop + AGC_LOCAL_MARGIN : lmax     # (size_t)(lmax-ltop)

    slots = ld.slots

    for current in 1:min(lend, length(slots))           # for(current = lbase; current < lend; current++ )
        w = _scan_word(slots, current)

        if isAtomW(w)
            mark(w)                                     # (*mark)(word2atom(w))
        elseif functors && isFunctor(w)
            markFunctor(ld.functors, w)                 # clauses compiled on the stack (SYNC: 10.1.21)
        end
    end
    return nothing
end

# ORIGINAL (S13UPROWS2): the words of the local stack that upstream has overwritten and the kernel has not. A frame, a choice point and a foreign
# frame are records here (src/pl-incl.jl, ONE POSITION SPACE), so making one leaves in its header positions the words of an earlier, deeper call,
# where upstream's struct writes pointers over them; `markAtomsOnLocalStack` would keep the atoms among them alive. Nobody reads a header position.
# The words above `lTop` are cleared too, up to the margin the scan covers: the headers of the calls that ended are there, and which
# positions they had is not known any more. For the calling thread, inside a foreign predicate, none of those words is in use: the margin is for a
# thread that is stopped at any instruction (`AGC_LOCAL_MARGIN`). So an engine calls this for itself only, at a safe point: `garbage_collect_atoms/0`,
# the sweep of its local atoms (`collectLocalAtoms`) and `agc_handler`. At the last two no word above `lTop` is in use either: the C opens a foreign
# frame at `lTop` for the handler of the same signal check (pl-setup.c `dispatch_signal`, `PL_open_signal_foreign_frame(sync)`).
# A query frame too (S13UPROWS12): its choice point and its two frames are records of their own, the other words are the query record's.
"Clear the local stack's words no one can read: the header positions of the live records and the margin above `lTop`, for the engine `ld` of the caller."
function _clear_unread_words!(ld::PL_local_data{T})::Nothing where {T}
    clear_header_cells!(ld)
    slots = ld.slots
    ltop = ld.lTop
    for i in (ltop + 1):min(ltop + AGC_LOCAL_MARGIN, ld.lMax, length(slots))
        slots[i] = word(0)
    end
    return nothing
end

# ORIGINAL (S13UP7): the first half of `_clear_unread_words!`. An atom collection does it for the stack of its own engine (`_agc_run`); on the
# stack of a running thread the words are read as before (a mark too many, which is allowed).
"Clear the positions of the local stack of `ld` that the headers of its live records span; `ld` is the calling engine."
function clear_header_cells!(ld::PL_local_data{T})::Nothing where {T}
    slots = ld.slots
    ltop = ld.lTop
    for i in 1:(ld.nframes)
        _clear_header!(slots, ld.frames[i].base, SIZEOF_LOCALFRAME, ltop)
    end
    for i in 1:(ld.nchoices)
        _clear_header!(slots, ld.choices[i].base, SIZEOF_CHOICE, ltop)
    end
    for i in 1:(ld.nfliframes)
        _clear_header!(slots, ld.fliframes[i].base, SIZEOF_FLIFRAME, ltop)
    end
    for i in 1:(ld.nqueries)
        _clear_header!(slots, ld.queries[i].base, SIZEOF_QUERYFRAME, ltop)
    end
    return nothing
end

# ORIGINAL: one record of `clear_header_cells!`.
"Clear the `size` positions from `base`, the header of a record that lies below `ltop`."
function _clear_header!(slots::Vector{word}, base::Int, size::Int, ltop::Int)::Nothing
    base + size <= ltop || return nothing
    for i in (base + 1):(base + size)
        slots[i] = word(0)
    end
    return nothing
end

# ORIGINAL: the part of `markAtomsOnLocalStack` whose cells are not on the local stack here: the parser's term stack (`term_stack.words`,
# src/pl-read.jl), whose entries are term references upstream. An entry above `top` is a cell the parser may use again: marked too.
# The vector grows under `scan_lock` (`alloc_term`). `init_term_stack` and `clear_term_stack` empty it without the lock: `empty!` lowers the
# length and leaves the memory, so a scan that has read the length goes on over the old words. The scan comes before the global stack's,
# where the parser puts the term it built from them.
"Mark every atom in the term stacks of the reads the engine `ld` runs (see `register_term_stack!`)."
function markAtomsOnReadTerms(
    ld::PL_local_data, mark::F=a -> markAtom(ld.atoms, a)
)::Nothing where {F}
    for (_, words) in ld.read_terms
        for i in 1:length(words)
            w = _scan_word(words, i)
            isAtomW(w) && mark(w)
        end
    end
    return nothing
end

# ORIGINAL: the engine's current source file and those its input contexts save (`LD->read_source.file`, `input_context.term_file`). Upstream's
# hold no reference and are not marked: after `'$set_source_location'(Ref, Line)` with a blob the C reads whatever has the slot later. Here the
# holder is the blob's TERM, which would record its name on a slot that is free or has another atom (S13STALE), so the atom stays while it
# is held. A file name that is text holds no word: its atom is looked up again when it is read.
"Mark the blobs that the source locations of the engine `ld` name."
function markAtomsOnSourceLocations(
    ld::PL_local_data, mark::F=a -> markAtom(ld.atoms, a)
)::Nothing where {F}
    f = ld.read_source.file                             # read once: the field is mutable
    f === nothing || _mark_held_blob(f, mark)
    for i in 1:length(ld.input_context_stack)
        c = _context_file(ld, i)
        c === nothing || _mark_held_blob(c, mark)
    end
    return nothing
end

# ORIGINAL: another engine may pop its context while a collection reads it: that context names nothing any more.
"The source file that input context `i` of the engine `ld` saves, or `nothing`."
function _context_file(ld::PL_local_data{T}, i::Int)::Union{Nothing, T} where {T}
    try
        return ld.input_context_stack[i].term_file
    catch e
        e isa Union{BoundsError, UndefRefError} || rethrow()
        return nothing
    end
end

# ORIGINAL: see `markAtomsOnSourceLocations`.
"Mark the atom of the symbol `f` when `f` names it by its word (a blob or a text blob)."
function _mark_held_blob(f::T, mark::F)::Nothing where {T, F}
    has_blob_handle(f) && mark(_held_atom_word(f))
    return nothing
end

# PORT: pl-gc.c markAtomsOnStacks
# SYNC: 10.1.21
# DIVERGES: `mark` is the function of upstream's `ctx` (`atom_mark_ctx`): `markAtom`, or `markLocalAtom` for the local sweep (`collectLocalAtoms`), which calls
# this for its own engine at a safe point. The context's `safe` lets the scan trust the size of an indirect; the stack here has none.
# Not in a release build, so not here: `save_backtrace("AGC")` (`DEBUG(MSG_AGC, ...)`, O_MAINTENANCE) and the O_DEBUG_ATOMGC log line.
"Mark every atom the engine `ld` can reach: the one it is unregistering, its stacks, its findall bags and its message queue (pl-gc.c)."
# `functors` is upstream's `mark == markAtom`: without a marking function the functors are marked too.
markAtomsOnStacks(ld::PL_local_data)::Nothing =
    markAtomsOnStacks(ld, a -> markAtom(ld.atoms, a), true)
function markAtomsOnStacks(
    ld::PL_local_data{T}, mark::F, functors::Bool=false
)::Nothing where {T, F}
    @assert !ld.gc.status.active                        # assert(!ld->gc.status.active)

    if (@atomic ld.magic) == 0                          # if ( !ld->magic )
        return nothing                                  # avoid AGC on finished threads
    end

    mark(@atomic ld.atoms_unregistering)                # see PL_unregister_atom()
    if functors                                         # if ( mark == markAtom && ld->atoms.volatile_functor )
        w = @atomic ld.volatile_functor
        w == 0 || markFunctor(ld.functors, w)
    end
    markAtomsOnLocalStack(ld, mark, functors)
    markAtomsOnReadTerms(ld, mark)                      # the parser's term references: on the local stack upstream
    markAtomsOnSourceLocations(ld, mark)                # ORIGINAL: held as terms here
    markAtomsOnGlobalStack(ld, mark, functors)
    markAtomsFindall(ld, mark, functors)
    markAtomsThreadMessageQueue(
        ld, r -> markAtomsRecord(ld, r::record{T}, mark, functors)
    )
    return nothing
end

# ── MARK1 / the stack shifter (`update_*` after a `realloc`) ──

# PORT: pl-gc.c update_wpointer
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_wpointer(p, offset)` (pl-gc.c): adds an offset to the pointer part of a tagged word."
function update_wpointer(ld::PL_local_data, p::Int, offset::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_gpointer
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_gpointer(p, gs)` (pl-gc.c): `update_wpointer` for a word with a global pointer."
function update_gpointer(ld::PL_local_data, p::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_lgpointer
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_lgpointer(p, ls, gs)` (pl-gc.c): the same for a local or global pointer."
function update_lgpointer(ld::PL_local_data, p::Int, ls::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_mark
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_mark(m, gs, ts)` (pl-gc.c): relocates `trailtop`, `globaltop` and `saved_bar` of a `mark`."
function update_mark(ld::PL_local_data, m::Int, gs::Int, ts::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_local_pointer
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_local_pointer(p, ls)` (pl-gc.c): relocates a PC that points into a clause compiled on the local stack."
function update_local_pointer(ld::PL_local_data, p::Int, ls::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_lg_pointer
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_lg_pointer(p, ls, gs)` (pl-gc.c): relocates a pointer into the local or the global stack."
function update_lg_pointer(ld::PL_local_data, p::Int, ls::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_arguments
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_arguments(fr, gs)` (pl-gc.c): `update_gpointer` over the argument slots of a frame."
function update_arguments(ld::PL_local_data, fr::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_trie_gen
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_trie_gen(fr, gs)` (pl-gc.c): the same over `prolog_vars` of a trie-gen frame."
function update_trie_gen(ld::PL_local_data, fr::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_environments
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_environments(fr, ls, gs)` (pl-gc.c): walks the frames: parent, clause, the `FR_MARKED` bit, arguments and variables."
function update_environments(ld::PL_local_data, fr::Int, ls::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_choicepoints
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_choicepoints(ch, ls, gs, ts)` (pl-gc.c): relocates choice frames, marks and the `value` PCs."
function update_choicepoints(ld::PL_local_data, ch::Int, ls::Int, gs::Int, ts::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_new_arguments
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_new_arguments(state, gs)` (pl-gc.c): the arguments of the frame under construction."
function update_new_arguments(ld::PL_local_data, state::vm_state, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_argument
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_argument(ls, gs)` (pl-gc.c): relocates the argument-stack entries."
function update_argument(ld::PL_local_data, ls::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_trail
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_trail(tb, ls, gs)` (pl-gc.c): adds the offset to every trail address."
function update_trail(ld::PL_local_data, tb::Int, ls::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_global
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_global(tb, gs)` (pl-gc.c): `update_gpointer` over every cell of the global stack."
function update_global(ld::PL_local_data, tb::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_foreign
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_foreign(ts, ls, gs)` (pl-gc.c): relocates the foreign frames: parent, marks, term references."
function update_foreign(ld::PL_local_data, ts::Int, ls::Int, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_gvars
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_gvars(gs)` (pl-gc.c): relocates `frozen_bar`, `attvar.attvars` and the `nb_vars` values."
function update_gvars(ld::PL_local_data, gs::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c update_stacks
# DIVERGES: the stack shifter after a `realloc` of the three stacks: every stack here is a Julia vector addressed by
# position/index, so growing one moves nothing and there is no pointer to relocate; the function does nothing.
"`update_stacks(state, lb, gb, tb)` (pl-gc.c): entry point after the `realloc` of the stacks: computes the three offsets and calls the `update_*` functions."
function update_stacks(
    ld::PL_local_data, state::vm_state, lb::Int, gb::Int, tb::Int
)::Nothing
    return nothing
end
