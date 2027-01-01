# ORIGINAL: AV3's mutant list — no swipl-devel counterpart.
# tools/mutants/AV3.py — the mutation battery of AV3 (binding an attributed variable and waking its hooks: pl-attvar.c's
# registerWakeup, assignAttVar, bind_attvar_const, restore_wakeup, saveWakeup/restoreWakeup's list, pl-wam.c's
# updateAlerted, pl-vmi.c's CHECK_WAKEUP sites, VMH(wakeup) and exit_checking_wakeup, pl-prims.c's occurs-check trail walk
# and unifiable's attvar restore, the AV4 refusals; since its first run the attvar branches of compare_primitives,
# B_EQ_VC's identity, pl-variant.c's variant and the answer export), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). Format: tools/mutate_drive.py's. One mutant per run-loop CHECK_WAKEUP site, per assignAttVar
# branch, per registerWakeup / trail decision, per refusal; killed by test/core_lang/test_attvar_wakeup.jl (the
# white-box testsets, the hk rows and the VM-site rows — whose goals are followed by a FOREIGN call so that a hook run
# late shows in the log's order) — and, for the unify_simple_cells branches, by test_attvar_store.jl.
# AV3-C2 (survived run 46736801872, so LISTED) is NOT equivalent: without its DU_ATTVAR check `_identical_atomic` reads the
#   attributed variable's word as an atom word (index = its attribute list's position, `_atom_value`), which differs
#   from the constant (answer unchanged) unless no symbol is recorded at that index (the `_atom_value` error); killed
#   by the rows c2a-c2e of test_attvar_wakeup.jl (100000 list cells first, so the index has no symbol).
# NOT LISTED (equivalent, with the code reason):
#   * dropping the `ld.alerted &= ~ALERT_WAKEUP` of `check_wakeup` or of `exit_checking_wakeup`: a stale bit with an
#     empty list is harmless — every check point tests the head cell before it wakes (src/pl-wam.jl `check_wakeup`,
#     the block at `exit_checking_wakeup`) and `updateAlerted` recomputes it; only the fast path's saving is lost;
#   * dropping `ld.attvar_head != 0 &&` in `updateAlerted`: every engine's `emptyStacks` makes the head (the guard is
#     upstream's `stacks.local.base` test, for an engine without stacks, which this one never is);
#   * dropping the occurs-check trail walk's skip of the wakeup list's entries (src/pl-prims.jl): the entries come in
#     address/value PAIRS, so the walk stays aligned and checks the head and tail cells as two more "bindings" — a
#     cell holding a compound or [] whose variable (itself) does not occur in it: no answer changes. (The skip is
#     upstream's saving; a skip that goes TOO FAR is the mutant P3.);
#   * `updateAlerted` at `PL_open_query` / `restore_after_query` (src/pl-wam.jl): the same stale-bit argument.
#   * AV3-P7 (survived run 40257336728) — dropping the address-entry branch (`setVar`) of unifiable's wakeup-cell
#     restore (src/pl-prims.jl `_unifiable_restore_wakeup_cell!`, `else _untrail!(ld, e)`): it is
#     never taken. unifiable's bindings are made under `unify_all_trail_ptrs_cells`, which sets `mark_bar =
#     NO_MARK_BAR` (= typemax(Int), src/pl-incl.jl), and every wakeup-list cell is changed by `registerWakeup`
#     through `TrailAssignment!` (src/pl-attvar.jl), which for `p <= mark_bar` (src/pl-wam.jl) ALWAYS pushes the
#     address entry AND its value entry — so the entry on top at each restore is a value entry. (Upstream's branch
#     is dead the same way: TrailAssignment pushes the pair or nothing, pl-wam.c; kept as upstream's.)
# The `old` strings were written BEFORE `tools/warm.sh fmt`: re-check them after it (mutate_drive.py refuses a string
# that does not occur exactly once).
T = ["test/core_lang/test_attvar_wakeup.jl"]
TS = ["test/core_lang/test_attvar_wakeup.jl", "test/core_lang/test_attvar_store.jl"]
TARGETS = T
# each mutant's own targets are in TARGETS: the baseline runs them unmutated (mutate_ci.py plan refuses the list else)
TARGETS = TARGETS + [
    "test/core_lang/test_attvar_store.jl",
]
A = "src/pl-attvar.jl"
P = "src/pl-prims.jl"
W = "src/pl-wam.jl"
MUTANTS = [
    # ── the run loop's check points (pl-vmi.c CHECK_WAKEUP) ──────────────────────────────────────────────
    dict(id="AV3-W1 B_UNIFY_EXIT does not check for a wakeup", file=W, targets=T,
         old="    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP: only for non-first-var\n",
         new=""),
    dict(id="AV3-W2 B_UNIFY_VV does not check for a wakeup", file=W, targets=T,
         old="        if buvv_try == BOOLEX_TRUE\n            ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup     # CHECK_WAKEUP\n",
         new="        if buvv_try == BOOLEX_TRUE\n"),
    dict(id="AV3-W3 B_UNIFY_VC does not check after a word constant", file=W, targets=T,
         old="    if buvc_r == H_CONST_MATCH                      # *k == c, or bindConst(k, c)\n        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP (AV3)\n",
         new="    if buvc_r == H_CONST_MATCH                      # *k == c, or bindConst(k, c)\n"),
    dict(id="AV3-W4 B_UNIFY_VC does not check after an indirect constant (float, string)", file=W, targets=T,
         old="    if _unify_const_loc(ld, -(buvc_k + 1), buvc_c)\n        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP (AV3)\n",
         new="    if _unify_const_loc(ld, -(buvc_k + 1), buvc_c)\n"),
    dict(id="AV3-W5 I_ENTER does not look at the alert", file=W, targets=T,
         old="    (@atomic :monotonic ld.alerted) != 0 && @goto i_enter_alerted   # if ( unlikely(LD->alerted) )\n",
         new=""),
    dict(id="AV3-W6 i_enter_alerted does not check for a wakeup", file=W, targets=T,
         old="    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP\n    @goto next_instruction\n\n    # PORT: pl-vmi.c I_CONTEXT",
         new="    @goto next_instruction\n\n    # PORT: pl-vmi.c I_CONTEXT"),
    dict(id="AV3-W7 check_wakeup wakes with an empty list (a stale bit)", file=W, targets=T,
         old="    ld.gstack[_attvar_head_cell(ld)] != 0 && @goto wakeup   # if ( *valTermRef(LD->attvar.head) ) ATTVAR_WAKEUP\n",
         new="    @goto wakeup\n"),
    dict(id="AV3-W8 exit_checking_wakeup wakes with an empty list (a stale bit)", file=W, targets=T,
         old="        if ld.gstack[_attvar_head_cell(ld)] != 0    #   if ( *valTermRef(LD->attvar.head) )\n",
         new="        if true\n"),
    dict(id="AV3-W9 exit_checking_wakeup does not wake", file=W, targets=T,
         old="            @goto wakeup                            #     ATTVAR_WAKEUP\n",
         new="            @goto I_EXIT\n"),
    dict(id="AV3-W10 the wakeup call leaves the head cell set", file=W, targets=T,
         old="    ld.gstack[wk_h] = word(0)                       # setVar(*valTermRef(LD->attvar.head))\n",
         new=""),
    dict(id="AV3-W11 the wakeup call leaves the tail cell set", file=W, targets=T,
         old="    ld.gstack[wk_h + 1] = word(0)                   # setVar(*valTermRef(LD->attvar.tail))\n",
         new=""),
    dict(id="AV3-W12 the wakeup call passes the tail cell as its argument", file=W, targets=T,
         old="    ld.slots[ARGP.pos + 1] = ld.gstack[wk_h]        # ARGP[0] = *valTermRef(LD->attvar.head)\n",
         new="    ld.slots[ARGP.pos + 1] = ld.gstack[wk_h + 1]\n"),
    # ── assignAttVar ────────────────────────────────────────────────────────────────────────────────────
    dict(id="AV3-S1 assignAttVar binds the OLDER of two attributed variables", file=A, targets=T,
         old="        if vp > av                                          #   if ( value > av ): swap\n",
         new="        if vp < av"),
    dict(id="AV3-S2 assignAttVar of an attvar to itself registers a wakeup", file=A, targets=T,
         old="            return nothing                                  #     return\n",
         new="            nothing\n"),
    dict(id="AV3-S3 assignAttVar registers no wakeup", file=A, targets=T,
         old="    registerWakeup(ld, a, vw)                               # registerWakeup(a, value)\n",
         new=""),
    dict(id="AV3-S4 assignAttVar assigns untrailed", file=A, targets=T,
         old="    TrailAssignment!(ld, av)                                # TrailAssignment(av)\n",
         new=""),
    dict(id="AV3-S5 assignAttVar leaves the cell as it was", file=A, targets=T,
         old="    ld.gstack[av] = vw                                      # *av = makeRefG(value) (two attvars) or *value\n",
         new=""),
    dict(id="AV3-S6 assignAttVar copies an attvar word, not a reference to it", file=A, targets=T,
         old="    vw = _link_val_loc!(ld, value)                          # (*value, or makeRefG(value) for an attvar)\n",
         new="    vw = value[2]\n"),
    dict(id="AV3-B1 bindConst assigns an attributed variable untrailed, with no wakeup", file=A, targets=T,
         old="        return bind_attvar_const(ld, p, c, flags)   # else return bind_attvar_const(p, c);\n",
         new="        _bind_const!(ld, p, c)\n"),
    # ── registerWakeup ──────────────────────────────────────────────────────────────────────────────────
    dict(id="AV3-R1 wake[2] is [] and not the value", file=A, targets=T,
         old="    ld.gstack[wake + 2] = vw                                # wake[2] = needsRef(*value) ? … : *value\n",
         new="    ld.gstack[wake + 2] = ld.atom_nil_w\n"),
    dict(id="AV3-R2 wake[1] is a reference to the attribute-list cell, not its word", file=A, targets=T,
         old="    ld.gstack[wake + 1] = needsRef(nw) ? makeRefG(name) : nw    # wake[1] = needsRef(*name) ? … : *name\n",
         new="    ld.gstack[wake + 1] = makeRefG(name)\n"),
    dict(id="AV3-R3 wake[3] is not []", file=A, targets=T,
         old="    ld.gstack[wake + 3] = ld.atom_nil_w                     # wake[3] = ATOM_nil\n",
         new="    ld.gstack[wake + 3] = word(0)\n"),
    dict(id="AV3-R4 the list is always taken for empty", file=A, targets=T,
         old="    if ld.gstack[tail] != 0                                 # if ( *tail ): non-empty list\n",
         new="    if false\n"),
    dict(id="AV3-R5 the appended wakeup's old closing cell is assigned untrailed", file=A, targets=T,
         old="        TrailAssignment!(ld, t)                             #   TrailAssignment(t)\n",
         new=""),
    dict(id="AV3-R6 the tail is assigned untrailed (appending)", file=A, targets=T,
         old="        ld.gstack[t] = consPtr(wake, TAG_COMPOUND | STG_GLOBAL)  # *t = consPtr(wake, TAG_COMPOUND|…)\n        TrailAssignment!(ld, tail)                          #   TrailAssignment(tail)\n",
         new="        ld.gstack[t] = consPtr(wake, TAG_COMPOUND | STG_GLOBAL)\n"),
    dict(id="AV3-R7 the head is assigned untrailed (empty list)", file=A, targets=T,
         old="        TrailAssignment!(ld, h)                             #   TrailAssignment(head)\n",
         new=""),
    dict(id="AV3-R8 the tail is assigned untrailed (empty list)", file=A, targets=T,
         old="        ld.gstack[h] = consPtr(wake, TAG_COMPOUND | STG_GLOBAL)  # *head = consPtr(wake, …)\n        TrailAssignment!(ld, tail)                          #   TrailAssignment(tail)\n",
         new="        ld.gstack[h] = consPtr(wake, TAG_COMPOUND | STG_GLOBAL)\n"),
    dict(id="AV3-R9 the first wakeup does not set ALERT_WAKEUP", file=A, targets=T,
         old="        @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | ALERT_WAKEUP   #   LD->alerted |= ALERT_WAKEUP\n",
         new=""),
    # ── updateAlerted ───────────────────────────────────────────────────────────────────────────────────
    dict(id="AV3-U1 updateAlerted always sets the wakeup bit", file=W, targets=T,
         old="            (ld.attvar_head != 0 && ld.gstack[_attvar_head_cell(ld)] != 0) &&\n                (mask |= ALERT_WAKEUP)                  # !isVar(*valTermRef(ld->attvar.head)); 0: the head is not made yet\n",
         new="    mask |= ALERT_WAKEUP\n"),
    dict(id="AV3-U2 updateAlerted never sets the wakeup bit", file=W, targets=T,
         old="            (ld.attvar_head != 0 && ld.gstack[_attvar_head_cell(ld)] != 0) &&\n                (mask |= ALERT_WAKEUP)                  # !isVar(*valTermRef(ld->attvar.head)); 0: the head is not made yet\n",
         new="    nothing\n"),
    # ── saveWakeup / restoreWakeup ──────────────────────────────────────────────────────────────────────
    dict(id="AV3-V1 saveWakeup opens no frame for a pending wakeup alone", file=A, targets=T,
         old="    if ld.gstack[h] != 0 || ld.exception_term != 0 || forceframe   # *valTermRef(LD->attvar.head) || …\n",
         new="    if ld.exception_term != 0 || forceframe\n"),
    dict(id="AV3-V2 saveWakeup does not flag the wakeup", file=A, targets=T,
         old="            flags |= WAKEUP_STATE_WAKEUP\n",
         new=""),
    dict(id="AV3-V3 saveWakeup leaves the head set", file=A, targets=T,
         old="            ld.gstack[h] = word(0)              # setVar(*h)\n",
         new=""),
    dict(id="AV3-V4 restoreWakeup reads the wakeup where the exception is", file=A, targets=T,
         old="                p += 1\n",
         new=""),
    dict(id="AV3-V5 restoreWakeup does not recompute the alert", file=A, targets=T,
         old="        PL_discard_foreign_frame(ld, state.fid)\n        updateAlerted(ld)\n",
         new="        PL_discard_foreign_frame(ld, state.fid)\n"),
    dict(id="AV3-V6 restore_wakeup puts the head back as the tail", file=A, targets=T,
         old="    ld.gstack[h + 1] = ld.slots[p + 2]          # *valTermRef(LD->attvar.tail) = p[1]\n",
         new="    ld.gstack[h + 1] = ld.slots[p + 1]\n"),
    # ── the AV4 refusals ────────────────────────────────────────────────────────────────────────────────
    # AV3-X1 removed with the code it mutated (d361e5e0); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # AV3-X2 removed with the code it mutated (d361e5e0); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # AV3-X3 removed with the code it mutated (d361e5e0); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # AV3-X4 removed with the code it mutated (d361e5e0); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # AV3-X5 removed with the code it mutated (d361e5e0); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # ── pl-prims.c: unify_simple_cells, the occurs-check trail walk, unifiable ─────────────────────────
    dict(id="AV3-P1 Attvar = value binds the value's cell", file=P, targets=TS,
         old="        assignAttVar(ld, p1, (k2, w2, p2))          # assignAttVar(t1, t2)\n",
         new="        assignAttVar(ld, p2, (k1, w1, p1))\n"),
    dict(id="AV3-P2 Value = Attvar binds the value's cell", file=P, targets=TS,
         old="        assignAttVar(ld, p2, (k1, w1, p1))          # assignAttVar(t2, t1)\n",
         new="        assignAttVar(ld, p1, (k2, w2, p2))\n"),
    dict(id="AV3-P3 the occurs-check trail walk skips one entry too many after an attvar assignment", file=P, targets=T,
         old="                tt -= 1                                 # if ( isTrailVal((--tt)->address) ) tt--\n                isTrailVal(ld.trail[tt]) && (tt -= 1)   #   head of wakeup list\n",
         new="                tt -= 1                                 # if ( isTrailVal((--tt)->address) ) tt--\n                isTrailVal(ld.trail[tt]) && (tt -= 1)   #   head of wakeup list\n                tt -= 1\n"),
    dict(id="AV3-P4 unifiable's count loop forgets the wakeup list's tail entries", file=P, targets=T,
         old="            i -= 1\n            isTrailVal(ld.trail[i]) && (i -= 1)       # the wakeup list's tail\n",
         new=""),
    dict(id="AV3-P5 unifiable does not re-insert the attributed variable", file=P, targets=T,
         old="            ld.gstack[p2] = ld.gstack[trailValP(e)]           # re-insert the attvar: *tt->address = trailVal(p)\n",
         new=""),
    dict(id="AV3-P6 unifiable restores the wakeup list's tail only", file=P, targets=T,
         old="            _unifiable_restore_wakeup_cell!(ld)               # restore head of wakeup list\n",
         new=""),
    dict(id="AV3-P8 unifiable does not give a restored cell its old value (value entry)", file=P, targets=T,
         old="        _untrail_value!(ld, a, ld.gstack[trailValP(e)])       #   *tt->address = trailVal(p)\n",
         new="        nothing\n"),
    # ── added in AV3's first run: compare, ==, variant and the answer export on an attributed variable ──
    dict(id="AV3-C1 compare_primitives_cells takes an attributed variable for an atomic", file=P, targets=T,
         old="    if (k1 == DU_CELL || k1 == DU_ATTVAR) && (k2 == DU_CELL || k2 == DU_ATTVAR)   # TAG_VAR, TAG_ATTVAR\n",
         new="    if k1 == DU_CELL && k2 == DU_CELL\n"),
    dict(id="AV3-C2 B_EQ_VC's identity reads an attributed variable as atomic", file=P, targets=T,
         old="    (k == DU_CELL || k == DU_ATTVAR) && return false   # an attributed variable too (AV3): never `*v1 == c`\n",
         new="    k == DU_CELL && return false\n"),
    dict(id="AV3-Q1 is_variant_ptr does not step into the attribute lists", file="src/pl-variant.jl", targets=T,
         old="    (k1 == DU_ATTVAR) == (k2 == DU_ATTVAR) || return false  # different type (AV3)\n",
         new="    (k1 == DU_ATTVAR) == (k2 == DU_ATTVAR) || return false  # different type (AV3)\n    k1 == DU_ATTVAR && return true\n"),
    dict(id="AV3-Q2 variant does not compare the attribute lists of a fresh pair", file="src/pl-variant.jl", targets=T,
         old="            av = k1 == DU_ATTVAR                # al = valPAttVar(wl), ar = valPAttVar(wr) (AV3)\n",
         new="            av = false\n"),
    dict(id="AV3-E1 the answer export reads an attributed variable as a compound", file="src/pl-comp.jl", targets=T,
         old="    if k == DU_ATTVAR       # an attributed variable: a variable outside (AV3)",
         new="    if false       # an attributed variable: a variable outside (AV3)"),
]
