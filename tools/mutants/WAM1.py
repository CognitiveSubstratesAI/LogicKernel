# ORIGINAL: WAM1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/WAM1.py - the mutation battery of pl-wam.c's grow_trail_ptr, protect_var, unify_gl and put_call_goal
# (src/pl-wam.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`, optional `equivalent`.
# TARGETS (audit D-0238): the four functions have no caller yet (callBreakHook, their only upstream caller, is left for a later
# piece), so the one test file that calls them is the whole list.
T = ["test/core_lang/test_wam1_swipl.jl"]
TARGETS = T
F = "src/pl-wam.jl"


def m(i, old, new, **kw):
    d = dict(id=i, file=F, targets=T, old=old, new=new)
    d.update(kw)
    return d


GT = "    rc = ensureGlobalSpace(ld, 0, 0, :grow_trail_ptr)   # PushPtr(p); rc = ensureGlobalSpace(0, ALLOW_GC); PopPtr(p)\n"
GT_RET = "    _trail_push!(ld, _trail_addr(p, TRAIL_GLOBAL))  # (tTop++)->address = p\n    return true\n"
PV_COPY = "    _slot_copy!(ld, t + 1, l)                       # *valTermRef(t) = makeRefLok(v)\n    return t\n"
UG_FIRST = "    if has_firstvar\n        ld.slots[l] == 0 && _slot_new_var!(ld, l)   # (a firstvar slot: no variable yet)\n        protect_var(ld, l)                          # protect_var(l)\n    end\n"
UG_LOOP = "            if isVar(c)                             # if ( isVar(*l) )\n                ld.gstack[g] = word(0)              #   setVar(*g)\n                _bind_const!(ld, q, makeRefG(g))    #   *l = makeRefG(g); LTrail(l)\n                return nothing\n            elseif isRef(c)\n                q = unRef(c)\n"
PCG_TAIL = "        ld.slots[t + 1] = name                      # *valTermRef(t) = fd->name\n    end\n    return true\nend\n"

MUTANTS = [
    # ---- grow_trail_ptr
    m("WAM1-trail-no-space-check (KILL the refused-limit row)", GT, "    rc = true\n"),
    m("WAM1-trail-space-one (KILL the row with the limit AT the use)", GT, GT.replace("ld, 0, 0,", "ld, 1, 0,")),
    m("WAM1-trail-refusal-ignored (KILL the refused-limit row)",
      "    rc || return false                              # if ( !rc ) return false\n", "    false && return false\n"),
    m("WAM1-trail-refusal-true (KILL the refused-limit row: the answer)",
      "    rc || return false                              # if ( !rc ) return false\n", "    rc || return true\n"),
    m("WAM1-trail-no-push (KILL the length rows)", GT_RET,
      GT_RET.replace("    _trail_push!(ld, _trail_addr(p, TRAIL_GLOBAL))  # (tTop++)->address = p\n", "")),
    m("WAM1-trail-next-cell (KILL the position rows)", GT_RET, GT_RET.replace("_trail_addr(p,", "_trail_addr(p + 1,")),
    m("WAM1-trail-answer-false (KILL the answer rows)", GT_RET, GT_RET.replace("return true", "return false")),
    # ---- protect_var
    m("WAM1-protect-copies-itself (KILL the rows that compare the new reference with the slot)",
      PV_COPY, PV_COPY.replace("_slot_copy!(ld, t + 1, l)", "_slot_copy!(ld, t + 1, t + 1)")),
    m("WAM1-protect-no-copy (KILL the same rows)",
      PV_COPY, PV_COPY.replace("    _slot_copy!(ld, t + 1, l)                       # *valTermRef(t) = makeRefLok(v)\n", "")),
    m("WAM1-protect-word-only (KILL the side-value row)",
      PV_COPY, PV_COPY.replace("_slot_copy!(ld, t + 1, l)", "ld.slots[t + 1] = ld.slots[l]")),
    m("WAM1-protect-handle-off (KILL the handle rows)", PV_COPY, PV_COPY.replace("return t\n", "return t + 1\n")),
    m("WAM1-protect-refs-the-slot-word (EQUIVALENT)",
      "    t = gc_new_term_ref!(ld, word(0))               # term_t t = PL_new_term_ref_noshift()\n",
      "    t = gc_new_term_ref!(ld, ld.slots[l])           # term_t t = PL_new_term_ref_noshift()\n",
      equivalent="src/pl-wam.jl protect_var — read, not run: `gc_new_term_ref!` stores its word in the new slot (src/pl-gcmark.jl:224-232, the store at :228) and `_slot_copy!` then writes the slot again with slot `l`'s word, overwriting the first."),
    # ---- unify_gl
    m("WAM1-unify-firstvar-inverted (KILL the firstvar rows)", UG_FIRST, UG_FIRST.replace("if has_firstvar", "if !has_firstvar")),
    m("WAM1-unify-firstvar-never (KILL the firstvar rows)", UG_FIRST, UG_FIRST.replace("if has_firstvar", "if false")),
    m("WAM1-unify-firstvar-always (KILL the row without has_firstvar)", UG_FIRST, UG_FIRST.replace("if has_firstvar", "if true")),
    m("WAM1-unify-fresh-cell-for-written (KILL the firstvar row with a written slot)",
      UG_FIRST, UG_FIRST.replace("ld.slots[l] == 0 &&", "ld.slots[l] != 0 &&")),
    m("WAM1-unify-no-fresh-cell (KILL the firstvar row with the unwritten slot)",
      UG_FIRST, UG_FIRST.replace("        ld.slots[l] == 0 && _slot_new_var!(ld, l)   # (a firstvar slot: no variable yet)\n", "")),
    m("WAM1-unify-no-protect (KILL the firstvar rows: lTop and the frame's size)",
      UG_FIRST, UG_FIRST.replace("        protect_var(ld, l)                          # protect_var(l)\n", "")),
    m("WAM1-unify-no-setvar (KILL the leftover row)",
      UG_LOOP, UG_LOOP.replace("                ld.gstack[g] = word(0)              #   setVar(*g)\n", "")),
    m("WAM1-unify-untrailed-bind (KILL the trailed-binding row)",
      UG_LOOP, UG_LOOP.replace("_bind_const!(ld, q, makeRefG(g))", "ld.gstack[q] = makeRefG(g)")),
    m("WAM1-unify-binds-next-cell (KILL the bound-to-g rows)", UG_LOOP, UG_LOOP.replace("makeRefG(g))", "makeRefG(g + 1))")),
    m("WAM1-unify-not-var (KILL the variable rows and the constants)", UG_LOOP, UG_LOOP.replace("if isVar(c) ", "if !isVar(c)")),
    m("WAM1-unify-no-chain (KILL the chain-to-a-variable row)",
      UG_LOOP, UG_LOOP.replace("            elseif isRef(c)\n", "            elseif false\n")),
    m("WAM1-unify-chain-skips (KILL the chain rows)",
      UG_LOOP, UG_LOOP.replace("                q = unRef(c)\n", "                q = unRef(c) + 1\n")),
    m("WAM1-unify-falls-through (KILL the variable rows: the second store makes g refer to itself)",
      UG_LOOP, UG_LOOP.replace("                return nothing\n            elseif", "                break\n            elseif")),
    m("WAM1-unify-no-deref (KILL the variable rows)",
      "    if isRef(w)\n        q = unRef(w)\n        while true\n            c = ld.gstack[q]\n            if isVar(c) ",
      "    if false\n        q = unRef(w)\n        while true\n            c = ld.gstack[q]\n            if isVar(c) "),
    m("WAM1-unify-copies-slot-word (KILL the chain-to-an-atom row)",
      "    _cell_link!(ld, g, l)                           # needsRef(*l) ? *g = makeRefG(l) : *g = *l\n",
      "    ld.gstack[g] = ld.slots[l]\n"),
    m("WAM1-unify-no-store (KILL the constant rows)",
      "    _cell_link!(ld, g, l)                           # needsRef(*l) ? *g = makeRefG(l) : *g = *l\n    return nothing\n",
      "    return nothing\n"),
    # ---- put_call_goal
    m("WAM1-goal-arity-zero-compound (KILL the arity-0 row)",
      "    if arity > 0\n        fd = lookupFunctorDef(", "    if arity >= 0\n        fd = lookupFunctorDef("),
    m("WAM1-goal-arity-one-atom (KILL the arity-1 row)",
      "    if arity > 0\n        fd = lookupFunctorDef(", "    if arity > 1\n        fd = lookupFunctorDef("),
    m("WAM1-goal-short-functor (KILL the arity rows)",
      "        fd = lookupFunctorDef(ld.functors, name, arity)\n", "        fd = lookupFunctorDef(ld.functors, name, arity - 1)\n"),
    m("WAM1-goal-lTop-frame (KILL the rows: the frame is 8 above lTop in the fixture)",
      "        nfr = ld.queries[ld.query].next_environment # LocalFrame NFR = LD->query->next_environment\n",
      "        nfr = ld.lTop                               # LocalFrame NFR = LD->query->next_environment\n"),
    m("WAM1-goal-second-argument-first (KILL the arity-3 row)",
      "        ap = argFrameP(nfr, 0)                      # Word ap = argFrameP(NFR, 0)\n",
      "        ap = argFrameP(nfr, 1)                      # Word ap = argFrameP(NFR, 0)\n"),
    m("WAM1-goal-firstvar (KILL the row that reads lTop after the call)",
      "            unify_gl(ld, gt + i, ap + i, false)     # unify_gl(gp++, ap++, false)  (slot = position + 1)\n",
      "            unify_gl(ld, gt + i, ap + i, true)      # unify_gl(gp++, ap++, false)  (slot = position + 1)\n"),
    m("WAM1-goal-cell-shift (KILL the arity-3 row)",
      "            unify_gl(ld, gt + i, ap + i, false)", "            unify_gl(ld, gt + i - 1, ap + i, false)"),
    m("WAM1-goal-slot-shift (KILL the arity-3 row)",
      "            unify_gl(ld, gt + i, ap + i, false)", "            unify_gl(ld, gt + i, ap + i - 1, false)"),
    m("WAM1-goal-compound-off (KILL the compound rows)",
      "    ld.slots[t + 1] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)    # *valTermRef(t) = consCompound(gt)\n",
      "    ld.slots[t + 1] = consPtr(gt + 1, TAG_COMPOUND | STG_GLOBAL)    # *valTermRef(t) = consCompound(gt)\n"),
    m("WAM1-goal-compound-local (KILL the rows that read the compound word)",
      "consPtr(gt, TAG_COMPOUND | STG_GLOBAL)    # *valTermRef(t) = consCompound(gt)",
      "consPtr(gt, TAG_COMPOUND | STG_LOCAL)    # *valTermRef(t) = consCompound(gt)"),
    m("WAM1-goal-atom-zero (KILL the arity-0 row)", PCG_TAIL, PCG_TAIL.replace("= name   ", "= word(0)")),
    m("WAM1-goal-answer-false (KILL the answer of every row)", PCG_TAIL, PCG_TAIL.replace("return true", "return false")),
]
