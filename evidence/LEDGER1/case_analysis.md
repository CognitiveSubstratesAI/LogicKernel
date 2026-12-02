# Declared equivalents accepted by the audit (ledger rows of evidence/equivalents.tsv, step LEDGER-1)

All file:line are AT the gate SHA 2af1d73b74901df19ed0b059a28bb48cd6257c84 (the next gate SHA changes nothing under src/).
The arguments were derived by reading the source; no Julia was run for them. Each section: the real mutated line, the
branch-by-branch argument, the re-open condition. A row's D-entry is the audit's acceptance; the ledger key is the mutant id.

Ids and D-entries: S2A-T14 (D-1179 (1)); D1-4 and D1-117 (D-1179 (2)); Q10-4 and Q10-34 (D-1181 (1)(2));
MK13 and MC19 (D-1181 (3); the lists V9f and V9f2 carry the same two ids, the same `old`/`new` strings and the same TARGETS,
so one ledger row per id serves both: the ledger is keyed by mutant id).

## S2A-T14  (src/os/pl-stream.jl:414)
Real line, Ssetbuffer (:413-416):
    S__setbuf(s, buffer, size) != -1 && (s.flags &= ~SIO_USERBUF)      ->     S__setbuf(s, buffer, size)
The only difference is the SIO_USERBUF bit of s.flags after Ssetbuffer returns. S__setbuf is :372-409.
1. S__setbuf returns -1 (:376, S__removebuf(s) < 0): it leaves before s.flags is stored (:407); the original's clear is skipped by the
   `!= -1` test, the mutant does nothing: same.
2. Returns size with buffer === nothing: newflags = s.flags (:373), the else branch :383-384 clears SIO_USERBUF, :407 stores it. The
   bit is already clear when :414 clears it again: same.
3. Returns size with a buffer: :381 sets SIO_USERBUF and :407 stores it; the original's :414 then clears it, the mutant keeps it. This
   case differs, and it has no Prolog-reachable caller: Ssetbuffer has ONE call site, src/os/pl-file.jl:2974 (set_stream/2
   buffer_size), whose buffer argument is the literal `nothing`; S__setbuf's other caller, test/files/test_blockio.jl:28, calls
   S__setbuf directly with `nothing`.
Verdict: equivalent for every input the kernel produces. A direct Julia call `Ssetbuffer(s, zeros(UInt8, 64), 64)` tells the two apart
(that is the only kill; no Prolog row can reach it).
Re-open when: a caller passes a user buffer to Ssetbuffer (write_size with a limit stream, once the stream layer gives it one).

## D1-4  (src/pl-dbref.jl:110)
Real line, initDBRef!:
    PL_register_blob_type(atoms, clause_blob, builtin_atom("clause"))      ->     UInt64(0)
The only difference is what `r.atom_name` holds after the call. PL_register_blob_type is src/pl-atom.jl:2346-2364; the branch is
`if r.atom_name == 0` (:2359) with `lookupAtom(atoms, codeunits(type.name))` at :2360.
1. Original: atom_name = builtin_atom("clause") = (136 << LMASK_BITS) | TAG_ATOM (src/pl-atom.jl:2593-2596; "clause" is entry 136 of both
   _BUILTIN_ATOM_IDS (:1242) and _BUILTIN_ATOMS (:173)).
2. Mutant: atom_name 0 takes :2359, lookupAtom (:2506) -> lookupBlob (:2451). text_atom is a unique blob type (:2217) registered before
   initDBRef! (src/pl-setup.jl:613 then :617); the unique-chain scan (:2462-2469) finds the built-in "clause" atom that
   registerBuiltinAtoms stored (:2555-2575, word at :2568, same formula as builtin_atom) and returns it at :2469 before reserveAtom or
   any statistics change: the same word as case 1, no new atom.
3. Reach: `atom_name` is read nowhere else in src/ (the field :2236, the constructor :2351, the lines above). Blob type names are read
   through `type.name` (src/pl-fli.jl:1222, :1226; src/pl-inline.jl:341). Two test asserts read atom_name
   (test/db/test_clause_ref_swipl.jl:510, :546; test_record_swipl.jl:608) and compare with builtin_atom("clause"), which the mutant yields too.
Re-open when: initDBRef! runs on a table without the built-in atoms, or a reader of atom_name appears that tells a new atom from ATOM_clause.

## D1-117  (src/pl-rec.jl:1028)   [re-open at FRAMEWATCH]
Real line, instance/2:
    if (clause.flags & GOAL_CLAUSE) != 0 || !visibleClause(ld, clause, generation)      ->     the first operand removed
Equivalent only if no Prolog-visible term ever holds the blob of a goal clause.
1. A GOAL_CLAUSE is made only by _compileGoalClause! (flags = GOAL_CLAUSE, src/pl-comp.jl:3480), whose only caller is i_metacall_clause
   (src/pl-wam.jl:4900). It joins no definition's clause list, so no list walker hands it out (nth_clause, the clause/3 loop at
   src/pl-comp.jl:3947 and :3964; the event, transaction, wrap, trie and tabling producers take clauses of a definition or of a list:
   pl-event.jl:614, :636, :679; pl-transaction.jl:540; pl-wrap.jl:428; pl-trie.jl:3728; pl-tabling.jl:8705; pl-coverage.jl:77, :111 are
   handed an existing ref by the caller; assert and '$record_clause'/4 reference the clause they just added: pl-comp.jl:4261, :4275, :4313).
2. The one reader that takes a FRAME's clause is put_environment (src/pl-cont.jl:123 `cl = f.clause.clause`, :132 lookup_clref), reached only
   from put_continuation (:271) for the frames from shift/1's caller up to but excluding the reset frame (`while fr != resetfr`,
   :241-274). prolog_frame_attribute is refused (src/pl-trace.jl:130), so no other frame reader exists.
3. Those frames carry FR_INRESET: reset/3 sets it (src/pl-wam.jl:3988), children copy it (src/pl-incl.jl:2220-2224; the flag, :1832, is in
   none of the clear sets :1805-1844, :1858-1869); only a callback frame clears it (src/pl-wam.jl:2684, where shift/1 cannot pass).
4. A goal clause is compiled only by I_USERCALL0 in a frame WITHOUT FR_INRESET: for a CONTROL_F goal or call/N with N > 8
   src/pl-wam.jl:4872-4875 sends an FR_INRESET frame to '$meta_call'/1 (mcall_cont) instead. So a goal-clause frame, and all its
   descendants (flags copied), lack the flag and can never lie between a shift/1 and its reset/3 frame; one above a reset/3 is outside the loop.
Verdict: no goal clause reaches Prolog; the test at :1028 never fires. It is a reading argument; no killing row can be built (no path).
Re-open at FRAMEWATCH, and when a producer hands out a frame's clause (prolog_frame_attribute(F, clause, R), a debugger frame clause),
shift/1 crosses a frame without FR_INRESET (engines, threads), or a goal clause is erased through an event.

## Q10-4  (src/pl-variant.jl:422)
Real line, pl_not_variant2_va (:415-423):
    return PL_exception(ld, 0) == 0 ? FTRUE : FFALSE        ->        return FTRUE
Reached only when is_variant_ptr_cells (:419) answered false. PL_exception(ld, 0) is ld.exception_term (src/pl-wam.jl:2847-2864).
The mutant differs only if a ball is pending there: (a) the check raised, or (b) a ball was already pending at entry.
(a) closed: the call tree of is_variant_ptr_cells (:364-395: _deref_loc in src/pl-prims.jl:699-730, _vt_same_atomic :238, variant_cells :298,
    isomorphic_cells :247) writes exception_term nowhere (git grep of PL_error, outOfStack, PL_raise, exception_term in the file finds
    comments only: :356, :400, :412); its only failure exits are Julia throws (:709, :725, the @assert at :390) that never reach :422;
    variant_cells and isomorphic_cells return 0 or 1 only.
(b) closed under one invariant: no Prolog runs while exception_term != 0. Per route: a foreign call from compiled Prolog jumps to b_throw
    with a pending ball (pl-wam.jl:4670, :5274, :6120), and helper_I_FEXITDET (:6369-6385) clears a false alarm; every place that runs
    Prolog with a ball pending first sets it aside with saveWakeup (src/pl-attvar.jl:44-65, the clear at :57): pl-wam.jl:665, :1241, the
    event hooks pl-event.jl:607, :676, :703, :729, pl-error.jl:1106, pl-pro.jl:565, the portray hooks pl-write.jl:1188, :1377; the
    debugger exit and exception_hook paths that would run Prolog with the ball pending are refused (pl-wam.jl:6872-6877, :6844, :6865).
    The five query-opening sites read in the follow-up: pl-init.jl:88 (_query_run_at_halt), pl-pro.jl:93 (callProlog and its callers),
    pl-wam.jl:983 and :1040 (call1/call_term, only under saveWakeup at :1241-1258), pl-wam.jl:1124 (query_answers, host entry): a ball
    is never pending at entry (b_throw ends an uncaught query with resumeAfterException clearing it, pl-wam.jl:6966-6969, :2510-2517).
Residual: query_answers has no Prolog caller; a Julia host that leaves a ball pending and then calls it would run Prolog with it pending
(a host-API contract, not a Prolog route), and transaction_discard's callees were not read to their leaves.
Verdict: equivalent for every input a Prolog program supplies. The only kill is a unit call that first raises a ball
(PL_raise_exception then pl_not_variant2_va on two non-variants: FFALSE vs FTRUE), an input the kernel never produces.
Re-open when: a port adds a path that runs Prolog with exception_term pending (a debugger exception hook), a host entry is given a
pending-ball guard that differs, or is_variant_ptr_cells gains an out-of-memory exit (the DIVERGES at :356 lifted).

## Q10-34  (src/pl-alloc.jl:714)
Real line, the PL_extension row:
    PL_extension("thread_idle", 2, pl_thread_idle2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS)      ->      the same without PL_FA_TRANSPARENT
The flag word differs only between registration and the spec call of ONE initBuildIns! run.
1. registerBuiltins! (src/pl-ext.jl:186-200) stores def.flags = builtin_pred_flags(regflags, 0) (:195-196); builtin_pred_flags :168-177
   sets P_TRANSPARENT from the flag (:171). Original: set; mutant: clear (P_FOREIGN, P_VARARG, HIDE_CHILDS, P_LOCKED the same).
2. initBuildIns! (:222-229, its only caller src/pl-setup.jl:714) registers every table (:225), then setBuiltinPredicateProperties! (:227,
   defined :242) runs the spec table; the row ("thread_idle", 2, "0+") (:278) reaches isCurrentProcedure (:285) and PL_meta_predicate(proc, "0+") (:286).
3. PL_meta_predicate (src/pl-proc.jl:2070-2107): spec '0' satisfies MA_NEEDS_TRANSPARENT (src/pl-incl.jl:363, m < 0x0a), so
   `transparent = true` (:2097) and :2100-2101 set P_TRANSPARENT in both (the else at :2102-2103 would clear it only for a spec
   without a transparent argument); :2105 sets P_META in both. Final flag word identical.
Readers inside the window (pl-ext.jl:196 to :286): the rest of registerBuiltins!, createForeignSupervisor! (src/pl-supervisor.jl:351-372:
reads P_FOREIGN, P_NONDET, P_VARARG and the arity only; chainPredicateSupervisor, :265, which reads P_META with P_TRANSPARENT, is not
called for a foreign definition), lookupProcedure, isCurrentProcedure, setDynamicDefinition!, the procedures_* caches. No Prolog runs
in the window (boot-time Julia only). Every other reader (pl-wam.jl:952, :2742; pl-proc.jl:1601; pl-srcfile.jl:481-620;
boot_image.jl:81) runs after initBuildIns! returns; every later writer is a constant set or clear or a copy of the same bit
(pl-proc.jl:1954-1962, :1933; pl-srcfile.jl:566-620). The list's engine-counter run (reached 11, diverged 0) agrees.
swipl: predicate_property(system:thread_idle(_,_), transparent) is true and the meta declaration is thread_idle(0,+): no Prolog-visible kill row.
Re-open when: (i) a reader of P_TRANSPARENT appears inside pl-ext.jl:196-286 (a Prolog call, or chainPredicateSupervisor ported onto
foreign definitions in initBuildIns!), (ii) a second caller of registerBuiltins! for this table skips the spec table, (iii) the
("thread_idle", 2, "0+") row is removed or changed, (iv) PL_meta_predicate stops setting P_TRANSPARENT for spec '0'.

## MK13  (src/pl-wam.jl:5206; lists V9f and V9f2)
Real line, I_EXITCATCH (:5197-5209):
    ld.choices[iec_b].unlinked = true      ->      removed
Context: :5203 tests that the newest choice point is the catch frame's CHP_CATCH; :5205 sets BFR to its parent; :5206 is the mark;
:5207 sets FR_CAUGHT; :5209 jumps to I_EXIT. The mutant leaves the record off the chain with unlinked == false. Readers of the mark:
(a) src/pl-gc.jl:1108 (pool check: a marked record ON the chain; the mutant's record is off it); (b) dropUnlinkedChoices!
    (src/pl-wam.jl:1618), which asserts the mark on every record above a point, called only where a region is REUSED without lowering
    lTop (I_DEPART, L_NOLCO, shallow_backtrack: :1630-1635, :4741); (c) the test helpers _rpools_live (test_rules_swipl.jl) and
    _cr_pools_live (test_cont_run_swipl.jl), run at answers.
After :5206:
1. @goto I_EXIT reaches exit_continue (:5284-5291) with no wakeup, alert or GC test between. BFR is the CHP_CATCH's parent, made before the
   catch frame (catch/3 is boot/init.pl:564 `catch(_Goal,_Catcher,_Recover) :- '$catch'.`, compiled to I_ENTER I_CATCH I_EXITCATCH
   I_EXIT, src/pl-comp.jl:2483-2486), so choices[BFR].base <= the frame base: the deterministic exit branch (:5293).
2. The FR_WATCHED test (:5294) is not taken (catch/3's frame carries FR_CLEANUP only for call_cleanup frames; FR_NOTIFY is set nowhere in
   this tree's src/, but src/pl-trace.jl:403 sets it at wip/framewatch b6e95de7; D-1184 (2) amendment: with it the taken variant (exit_watched :5343) runs,
   and it also lowers lTop, at :5349 before frameFinished :5358 (b6e95de7: :5411, :5420); lowerLTop! :156 reads no `unlinked`, so the conclusion stands).
3. lowerLTop!(ld, ec_f.base) (:5299 -> :156 -> dropRecords! :122) drops every record with base >= the frame base, the CHP_CATCH record
   (base = argFrameP(FR, 3)) included, without reading `unlinked`.
So the mark is read by nothing before the record is gone: readers (a)-(c) are unreachable between :5206 and :5299. The exit cannot
turn non-deterministic after the unlink, so exit_det_error (:5302) is not reached either.
V9f2: same ids, same `old`/`new` strings, same TARGETS, same line; it differs from V9f only in the wording of MK2's equivalent= text.
Re-open when: an instruction, event hook or debugger exit port sits between I_EXITCATCH and I_EXIT; I_EXITCATCH gains upstream's
debugging branch (the record then stays on the chain as CHP_DEBUG; the comment at :5191-5196 says that branch is refused here); a pool
check runs at exit_continue; or catch/3's clause (boot/init.pl:564) gets more than '$catch'.

## MC19  (src/pl-wam.jl:4833; lists V9f and V9f2)
Real line, i_metacall_common (:4822-4833):
    mc_ok || @goto b_throw      ->      if !mc_ok; setLTop!(ld, argFrameP(mc_nb, 1)); @goto b_throw; end
NFR is pushed at the callers (:4807 I_CALL1, :4815 I_CALLN); mc_nb is its base, the old lTop (:4829). stripModule_cells fails for a goal
whose module part is unbound or not an atom (call(1:foo), call(M:foo)) and jumps to b_throw. Upstream does not move lTop there; the
mutant raises it over the frame's first argument slot (as max_arity_overflow does, :5164). After the jump, b_throw (:6845-6873):
the clamp `if ld.lTop < bt_low` (:6854) is a no-op in both; open_foreign_frame (:6860) opens the catcher search's frame at lTop;
findCatcher (:6868) runs; PL_close_foreign_frame (:6870) lowers lTop to the fli frame's base.
1. Original: the fli frame sits at NFR's base, so the close drops the unfilled NFR record (the assertion base < top holds, the fli record
   raised lTop). Mutant: the fli frame sits one slot higher, the close does not drop NFR; the first setLTop! of b_throw_unwind (:6895,
   per frame left) or of b_throw_resume (:6934, argFrameP(catch/3 frame, 3), used when the caller IS the catching frame:
   catch(1:foo, E, true)) lowers below NFR and drops it (base < top holds: NFR.base+1 > NFR.base). Same end state and same lTop after the unwind.
2. The error term and its context are built by PL_error before the jump from environment_frame (the caller); neither reads lTop.
3. Frame and term references made DURING findCatcher (a wakeup goal run by the catcher unification) lie one slot higher in the mutant;
   no swipl answer compares them. A local-stack limit hit by exactly one slot would differ (bt_fid's has_emergency_space_local test, :6857).
Verdict: the visible answer (error term, caught or not, bindings) does not depend on lTop here: equivalent up to the position of the
catcher-search foreign frame by one slot and the local-stack boundary.
Re-open when: a test pins a term or frame reference position (prolog_current_frame/1, a term_t number) from a wakeup or hook run inside the
catcher search after a stripModule failure; a local-stack boundary row (cf. OVFCTX2) covers b_throw's fli frame; or findCatcher/b_throw
starts to read lTop for anything other than the frame position.
V9f2: same ids, same lines, same verdicts as V9f.
