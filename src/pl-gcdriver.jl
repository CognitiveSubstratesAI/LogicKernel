# UPSTREAM: swipl-devel src/pl-gc.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-incl.h @ 18168e629eab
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
# (3) the `assert`s are debug-only upstream and are not kept; (4) `H_SMALLINTW` and the other `CODES_PER_WORD` variants do not exist; (5) as at the pin there is NO case
# for `H_RFUNCTOR`/`H_RLIST`/`B_RFUNCTOR`/`B_RLIST`: they neither change `adepth` nor move `argp` (ported as is). The pure part of `setStartOfVMI`: the walk over one clause's code;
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
            op == H_NIL || op == H_FLOAT || op == H_VOID
            vm.adepth == 0 && (vm.argp += 1)
        elseif op == H_VOID_N
            vm.adepth == 0 && (vm.argp += Int(codes[pc + 1]))
        elseif op == B_UNIFY_VAR || op == B_UNIFY_FIRSTVAR
            vm.argp = varFrameP(base, Int(codes[pc + 1]))
        elseif op == H_FUNCTOR || op == H_LIST
            if vm.adepth == 0
                vm.argp0 = vm.argp
                vm.argp += 1
            end
            vm.adepth += 1
        elseif op == B_FUNCTOR || op == B_LIST
            vm.adepth += 1
        elseif op == H_POP || op == B_POP
            vm.adepth -= 1
            vm.adepth == 0 && (vm.argp0 = 0)
        elseif op == I_ENTER || op == I_SSU_COMMIT || op == I_SSU_CHOICE
            vm.in_body = true
        end                                             # B_UNIFY_EXIT: nothing (an assert upstream)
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
        if pcc === codes
            if pred === (ld.GD::PL_global_data{T}).procedures_dcall1.definition
                vm.in_body = true                       # There is no head code
            end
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

# ORIGINAL: the number of global-stack values of the nb_ variables `gvars_to_term_refs` turns into term references.
"The number of global-stack values in the table of global variables (what `gvars_to_term_refs` protects)."
function gc_count_gvar_refs(ld::PL_local_data{T})::Int where {T}
    n = 0
    for w in values(ld.gvar_nb_vars)
        _gc_is_global_ref(w) && (n += 1)
    end
    return n
end

# PORT: pl-gc.c gcEnsureSpace
# DIVERGES: (1) `lneeded` is in positions; (2) the global variables: upstream counts `LD->gvar.grefs` (a count the
# kernel keeps as a hint, pl-gcmark.jl `gvars_to_term_refs`), here the larger of it and the real number of global
# values plus the two spare slots `gvars_to_term_refs` asks for; (3) the `attvars` frame and the term references of
# the argument stack are counted as upstream does, plus the frame header; (4) a growth never moves anything, so
# the `rc == false` ("shifted") answer only tells the caller to build the VM state again.
"Make room on the local stack for the term references the collection saves; `BOOLEX_TRUE`, `BOOLEX_FALSE` (grown) or an overflow code (pl-gc.c)."
function gcEnsureSpace(ld::PL_local_data{T}, vm::vm_state)::boolex_t where {T}
    rc = BOOLEX_TRUE
    lneeded = 0
    ngv = max(ld.gvar_grefs, gc_count_gvar_refs(ld))
    if ngv != 0
        lneeded += SIZEOF_FLIFRAME + ngv + 2
    end
    if ld.frozen_bar != 0
        lneeded += 1
    end
    if vm.save_argp
        lneeded += SIZEOF_FLIFRAME + ld.aTop + 1
    end
    if ld.attvar_call_residue_vars_count != 0 && ld.attvar_attvars != 0
        lneeded += SIZEOF_FLIFRAME + count_need_protection_attvars(ld) + 2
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
# DIVERGES: only the local stack can be tight. The global stack and the trail have modelled sizes since G1-D
# (`global_size`, `trail_size`, src/pl-gc.jl `grow_stacks!`), but their tight leg (here and in `f_ensureStackSpace`,
# src/pl-alloc.jl `ensureGlobalSpace`) is left for a later piece, so `tight` answers 0 for them. For the local stack
# the sizes are in positions: `sizeStackP` = `lMax + local_spare`, `roomStackP` = `lMax - lTop`, `min_free` =
# `LOCAL_MARGIN` (pl-gc.jl `_stack_reserve`), `def_spare` = `local_def_spare`.
"Is the stack `which` (`:local`, `:global`, `:trail`) too tight after a collection? `GROW_TIGHT` or 0 (pl-gc.c `tight`)."
function tight(ld::PL_local_data{T}, which::Symbol)::Int where {T}
    which === :local || return 0
    size = ld.lMax + ld.local_spare                 # sizeStackP(s)
    min_room = size ÷ 3                             # sizeStackP(s)/3
    spare_gap = ld.local_def_spare - ld.local_spare
    if min_room < LOCAL_MARGIN                      # s->min_free
        min_room = LOCAL_MARGIN
    end
    if ld.lMax - ld.lTop < min_room + spare_gap     # roomStackP(s) < min_room + spare_gap
        return GROW_TIGHT
    end
    return 0
end

# PORT: pl-gc.c growStacks as growStacks_tight!
# DIVERGES: the GROW_TIGHT request of `shiftTightStacks` alone, for the local stack (the others never ask):
# the stack grows to `nextStackSize` of the request (`growStacks!` → `grow_stacks!`, within the one limit). GROW_TIGHT
# is one POSITION here where upstream's is one BYTE: the two `nextStackSizeAbove` answers differ only when the need
# plus one position is a power of two. Upstream's answer is the overflow id of the stack when it cannot grow; here it
# is `LOCAL_OVERFLOW` when the size did not update.
"Grow the local stack to its next size when `l` (a `tight` answer) asks for it; `BOOLEX_TRUE` or `LOCAL_OVERFLOW` (pl-gc.c)."
function growStacks_tight!(ld::PL_local_data{T}, l::Int)::boolex_t where {T}
    l == 0 && return BOOLEX_TRUE
    before = ld.lMax + ld.local_spare
    growStacks!(ld, l)                              # rc = growStacks(l, g, t);
    after = ld.lMax + ld.local_spare
    return after > before ? BOOLEX_TRUE : LOCAL_OVERFLOW
end

# PORT: pl-gc.c shiftTightStacks as shiftTightStacks!
# DIVERGES: see `tight` and `growStacks_tight!`.
"Grow the stacks that are tight after a collection: `BOOLEX_TRUE` or an overflow code (pl-gc.c `shiftTightStacks`)."
function shiftTightStacks!(ld::PL_local_data{T})::boolex_t where {T}
    l = tight(ld, :local)
    g = tight(ld, :global)
    t = tight(ld, :trail)
    if (l | g | t) != 0
        return growStacks_tight!(ld, l)
    else
        clear_unused_stack(ld)
    end
    return BOOLEX_TRUE
end

# ORIGINAL: upstream keeps the procedure in `GD->procedures.dgarbage_collect1` (pl-proc.c `initProcedures`). The kernel's database has no
# such field, so the collector looks it up, and only while the profiler is active.
"The procedure `system:'\$garbage_collect'/1`, the node the profiler charges a garbage collection to."
_dgarbage_collect1(ld::PL_local_data{T}) where {T} =
    lookupProcedure(
        mk_sym(T, Symbol("\$garbage_collect")), 1, MODULE_system(_query_gd(ld))
    )

# PORT: pl-gc.c garbageCollect
# DIVERGES: (1) the VM state comes from `gc_get_vmi_state` and the callback `vmi_state_of` (G1-2b): a query inside the
# VM without the callback DECLINES (`BOOLEX_FALSE`) before anything is touched, no statistics record is written;
# (2) one thread: `blockSignals`/`unblockSignals` and `save_backtrace` have no body here, `enterGC`/`leaveGC` are the no-ops of the MARK1 section below;
# (3) `setVar(*gTop)` ("always one space") is not needed: a position is a height, the cell above the top is not part of
# the heap; (4) the kernel order of the trail half (`mark_phase` before `tag_trail`, `gc_trail_phase` for the
# `compact_trail` call: see the header); (5) `assert(LD->mark_bar <= gTop)` (:4517, a debug assertion that would fail
# for the `NO_MARK_BAR` case upstream restores right after) is a CLAMP: a bar above the new top is lowered to it (every
# cell above a lowered bar is newer than the choicepoint, so only trailing becomes more eager, never less);
# (6) the flags (`blocked`, `active`, the bar) are restored by a `finally`: a collection that throws (a corrupted
# heap, `error`) leaves the engine unblocked; (7) `trimStacks` takes `LD->trim_stack_requested` (G1-A; set by `outOfStack!`, cleared by `trimStacks!`;
# the writers of pl-wam.c:1976 and :1995 are the resumeAfterException/exceptionUnwindGC edits of G1-C/D, thread_idle(long) is not a kernel predicate); (8) the `trace_gc` message (`verbose`) and the
# `CHK_SECURE` checks are not kept; (9) `collect_phase`'s count of references to value-table boxes (ruling D1) is
# non-negative by construction; the driver does not use it.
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
    vm0 = gc_get_vmi_state(ld, ld.query, vmi_state_of)
    vm0 === nothing && return BOOLEX_FALSE          # DIVERGES (1): the callback of G1-2b is missing
    vm = vm0

    gc_stat_start!(ld, ld.gc.stats, UInt64(reason))

    @assert ld.fast_condition == 0

    safeLTop = ld.lTop                              # include ARGP in body mode
    rc = gcEnsureSpace(ld, vm)
    if Int(rc) < 0
        return rc
    elseif rc == BOOLEX_FALSE                       # grown; reload
        vm1 = gc_get_vmi_state(ld, ld.query, vmi_state_of)
        vm1 === nothing && return BOOLEX_FALSE
        vm = vm1
    end

    blockGC(ld, 0)                                  # avoid recursion due to
    clearGcSignal!(ld, SIG_GC)                      # PL_clearsig(SIG_GC)
    ld.gc.status.active = true

    no_mark_bar = ld.mark_bar == NO_MARK_BAR
    if no_mark_bar
        ld.mark_bar = ld.gTop                       # otherwise we cannot relocate
    end

    prof_node = 0                                   # #ifdef O_PROFILE (pl-gc.c:4459-4462)
    if ld.profile.active != PROF_INACTIVE
        prof_node = profCall(ld, _dgarbage_collect1(ld).definition)
    end

    try
        st = ld.gc.mark_counts                      # needs_relocation = 0, total_marked = 0, ... (LD->gc; ALLOC-FIX d)
        st.total_marked = 0
        st.needs_relocation = 0
        st.local_marked = 0
        st.trailcells_deleted = 0
        attvars = link_attvars(ld)
        astack = argument_stack_to_term_refs(ld, vm)
        gvar_saves, saved_bar_at = gvars_to_term_refs(ld)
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

        term_refs_to_gvars(ld, gvar_saves, saved_bar_at)
        term_refs_to_argument_stack(ld, vm, astack)
        restore_attvars(ld, attvars)

        if !no_mark_bar && ld.mark_bar > ld.gTop    # DIVERGES (5): assert(LD->mark_bar <= gTop)
            ld.mark_bar = ld.gTop
        end

        if prof_node != 0 && ld.profile.active != PROF_INACTIVE     # #ifdef O_PROFILE (pl-gc.c:4532-4535)
            profExit(ld, prof_node)
        end

        gc_restore_vmi_state(ld, vm)                # restore_vmi_state(&state)
    finally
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

    gc_stat_end!(ld, ld.gc.stats)

    return shiftTightStacks!(ld)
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

# PORT: pl-gc.c PrintStackParms
# DIVERGES: the body exists only under `O_DEBUG || O_MAINTENANCE` (or `DEBUG(CHK_SECURE, ...)`), which a release build
# of swipl (the pin) leaves out: it does nothing there, and so does this.
"`PrintStackParms(s, newbase, newsize)` (pl-gc.c): prints the old and new stack ranges under `MSG_SHIFT` verbose."
function PrintStackParms(ld::PL_local_data, s::Int, newbase::Int, newsize::Int)::Nothing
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

# PORT: pl-gc.c include_spare_stack
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. One signed-integer height per stack, so no pointer and no `size_t *`.
"`include_spare_stack(ptr, request)` (pl-gc.c): releases the spare area and adds `def_spare - spare` to a positive request."
function include_spare_stack(ld::PL_local_data, ptr::Int, request::Int)::Nothing
    return nothing
end

# PORT: pl-gc.c reenable_spare_stack
# DIVERGES: the work is done INLINE at its call sites (below); this function is a no-op placeholder that carries the
# marker and must not be called for an effect. The upstream `Could not reenable` message is a stderr diagnostic.
"`reenable_spare_stack(ptr, rc)` (pl-gc.c): re-reserves the spare after a shift when room allows."
function reenable_spare_stack(ld::PL_local_data, ptr::Int, rc::Bool)::Nothing
    return nothing
end

# ── MARK1 / O_PLMT locks of a collecting thread ──

# PORT: pl-gc.c enterGC
# DIVERGES: `O_PLMT` only: upstream locks `LD->thread.scan_lock` on the first `LD->gc.active++`, so that the atom GC
# does not scan a thread that is collecting. One thread here: no other thread scans this engine's stacks while it
# collects, so there is nothing to hold. `gc.status.active` (src/pl-gcdriver.jl) is the kernel's own flag.
"`enterGC()` (pl-gc.c): O_PLMT lock of the collecting thread's stacks against the atom GC; nothing to hold with one thread."
function enterGC(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-gc.c leaveGC
# DIVERGES: `O_PLMT` only: the matching unlock when `--LD->gc.active == 0`. One thread here: nothing was locked, so
# nothing is released.
"`leaveGC()` (pl-gc.c): the matching O_PLMT unlock; nothing to release with one thread."
function leaveGC(ld::PL_local_data)::Nothing
    return nothing
end

# ── MARK1 / atom GC (left out of the kernel as a whole) ──

# PORT: pl-gc.c markAtomsOnGlobalStack
# DIVERGES: the kernel has no atom GC (atoms are interned and never freed; `garbage_collect_atoms/0` succeeds and
# reclaims nothing, src/pl-fli.jl), so there is nothing to mark: the function does nothing. The port arrives with the
# atom GC step (`unmarkAtoms`, `collectAtoms`, ...).
"`markAtomsOnGlobalStack(ld, mark, safe)` (pl-gc.c): atom GC marks every atom word on the global stack."
function markAtomsOnGlobalStack(ld::PL_local_data, safe::Bool)::Nothing
    return nothing
end

# PORT: pl-gc.c markAtomsOnLocalStack
# DIVERGES: the kernel has no atom GC (atoms are interned and never freed; `garbage_collect_atoms/0` succeeds and
# reclaims nothing, src/pl-fli.jl), so there is nothing to mark: the function does nothing. The port arrives with the
# atom GC step (`unmarkAtoms`, `collectAtoms`, ...).
"`markAtomsOnLocalStack(ld, mark)` (pl-gc.c): atom GC marks the atoms of the local stack."
function markAtomsOnLocalStack(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-gc.c markAtomsOnStacks
# DIVERGES: the kernel has no atom GC (atoms are interned and never freed; `garbage_collect_atoms/0` succeeds and
# reclaims nothing, src/pl-fli.jl), so there is nothing to mark: the function does nothing. The port arrives with the
# atom GC step (`unmarkAtoms`, `collectAtoms`, ...).
"`markAtomsOnStacks(ld)` (pl-gc.c): atom GC entry: marks the atoms of all stacks, findall bags and the message queue."
function markAtomsOnStacks(ld::PL_local_data)::Nothing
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
