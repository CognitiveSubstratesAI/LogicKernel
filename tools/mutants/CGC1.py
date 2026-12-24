# ORIGINAL: OWN-S99A's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/CGC1.py - the mutation battery of pl-proc.c considerClauseGC (src/pl-proc.jl `considerClauseGC!`, the total `clauses_dirty`, the
# `erased_size_last` update of `pl_garbage_collect_clauses!`), the counter of pl-inline.h visibleClauseCNT, the reset of pl-gc.c
# markPredicatesInEnvironments, and the three factors of pl-setup.c.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the testset of
# test/core_lang/test_cgc_consider_swipl.jl EXPECTED to fail: nothing was compiled or run, the verdicts are the battery's.
# TARGETS (audit D-0238): the new file runs everything; `visibleClauseCNT`'s `ld` form is run by every clause search, so the widened files
# are those that retract and search (test_pr1_swipl.jl, test_proc1_swipl.jl, test_update_view_gc.jl); `pl_garbage_collect_clauses!` and
# `markPredicatesInEnvironments!` are run by the clause-GC files (test_proc1_swipl.jl, test_proc6_swipl.jl, test_update_view_gc.jl).
# The three `cgc_thread_stats` rows (src/pl-thread.jl, S02's function with S09's counter added) run in test/core_lang/test_thr_a19_swipl.jl (r04).
# NOT LISTED: the stack factor of the arm-2 sum (`local_size * stack_factor`): the rows cannot fix `local_size`, a local stack that may be
# empty at the call; the kernel's value decides.
T = ["test/core_lang/test_cgc_consider_swipl.jl"]
WIDE = T + [
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_proc1_swipl.jl",
    "test/core_lang/test_proc6_swipl.jl",
    "test/db/test_update_view_gc.jl",
    "test/core_lang/test_thr_a19_swipl.jl",
]
TA19 = ["test/core_lang/test_thr_a19_swipl.jl"]
TARGETS = WIDE                      # the union of the mutants' targets
P = "src/pl-proc.jl"
N = "src/pl-inline.jl"
G = "src/pl-gc.jl"
S = "src/pl-setup.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent is not None:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("CGC1-arm1-factor-zero-on (KILL arm 1: factor 0 switches it off)", P,
      "    if gd.clauses_cgc_space_factor > 0\n", "    if gd.clauses_cgc_space_factor >= 0\n"),
    m("CGC1-arm1-sub-to-add (KILL arm 1: pending is erased minus last)", P,
      "(gd.clauses_erased_size % UInt) - (gd.clauses_erased_size_last % UInt)", "(gd.clauses_erased_size % UInt) + (gd.clauses_erased_size_last % UInt)"),
    m("CGC1-arm1-nonstrict (KILL arm 1: pending > codesize/factor is strict)", P,
      "pending > codesize ÷ UInt(gd.clauses_cgc_space_factor)", "pending >= codesize ÷ UInt(gd.clauses_cgc_space_factor)"),
    m("CGC1-arm1-cleaning-inverted (KILL arm 1: only while halt is normal)", P,
      "UInt(gd.clauses_cgc_space_factor) &&\n            gd.halt_cleaning == CLN_NORMAL", "UInt(gd.clauses_cgc_space_factor) &&\n            gd.halt_cleaning != CLN_NORMAL"),
    m("CGC1-arm1-cleaning-dropped (KILL arm 1: only while halt is normal)", P,
      "UInt(gd.clauses_cgc_space_factor) &&\n            gd.halt_cleaning == CLN_NORMAL", "UInt(gd.clauses_cgc_space_factor)"),
    m("CGC1-arm1-codesize-words (KILL arm 1: codesize is words times sizeof(code))", P,
      "(gd.statistics_codes % UInt) * UInt(sizeof(code))", "(gd.statistics_codes % UInt)"),
    m("CGC1-arm2-nonstrict-inferences (KILL arm 2 not entered: inferences > mark is strict)", P,
      "ld.statistics.inferences > ld.clauses_cgc_inferences", "ld.statistics.inferences >= ld.clauses_cgc_inferences"),
    m("CGC1-arm2-mark-499 (KILL arm 2: the mark moves 500 inferences)", P,
      "ld.statistics.inferences + 500", "ld.statistics.inferences + 499"),
    m("CGC1-arm2-mark-not-set (KILL arm 2: the mark moves before the decision)", P,
      "        ld.clauses_cgc_inferences = ld.statistics.inferences + 500\n", ""),
    m("CGC1-arm2-dirty-zero (KILL arm 2: dirty clauses are in the sum)", P,
      "        stats.dirty_pred_clauses = gd.clauses_dirty\n", "        stats.dirty_pred_clauses = 0\n"),
    m("CGC1-arm2-threadstats-ignored (KILL arm 2: false while clause GC is active)", P,
      "        cgc_thread_stats(ld, stats) || return false\n", "        cgc_thread_stats(ld, stats)\n"),
    m("CGC1-arm2-nonstrict-sum (KILL arm 2: skipped > the sum is strict)", P,
      "        rgc =\n            Float64(stats.erased_skipped) >\n", "        rgc =\n            Float64(stats.erased_skipped) >=\n"),
    m("CGC1-arm2-clause-factor-one (KILL arm 2: the clause factor scales the dirty clauses)", P,
      "Float64(stats.dirty_pred_clauses) * gd.clauses_cgc_clause_factor", "Float64(stats.dirty_pred_clauses) * 1.0"),
    m("CGC1-arm2-cleaning-dropped (KILL arm 2: only while halt is normal)", P,
      "        return rgc && gd.halt_cleaning == CLN_NORMAL\n", "        return rgc\n"),
    m("CGC1-dirty-count-one (KILL GD->clauses.dirty: the clauses, not the predicates)", P,
      "ATOMIC_ADD(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))", "ATOMIC_ADD(gd, Val(:clauses_dirty), 1)"),
    m("CGC1-gc-last-plus-one (KILL pl_garbage_collect_clauses!: the size left)", P,
      "gd.clauses_erased_size_last = gd.clauses_erased_size     #", "gd.clauses_erased_size_last = gd.clauses_erased_size + 1     #", WIDE),
    m("CGC1-gc-last-dropped (KILL pl_garbage_collect_clauses!: the size left)", P,
      "        gd.clauses_erased_size_last = gd.clauses_erased_size     # GD->clauses.erased_size_last = GD->clauses.erased_size\n", "", WIDE),
    m("CGC1-cnt-not-counted (KILL visibleClauseCNT: a miss is counted)", N,
      "    ld.clauses_erased_skipped += 1                  # LD->clauses.erased_skipped++\n", "", WIDE),
    m("CGC1-cnt-twice (KILL visibleClauseCNT: a miss is counted once)", N,
      "    ld.clauses_erased_skipped += 1                  # LD->", "    ld.clauses_erased_skipped += 2                  # LD->", WIDE),
    m("CGC1-cnt-hit-counted (KILL visibleClauseCNT: a visible clause is not counted)", N,
      "    visibleClause(ld, cl, gen) && return true\n    ld.clauses_erased_skipped += 1", "    ld.clauses_erased_skipped += 1\n    visibleClause(ld, cl, gen) && return true\n    ld.clauses_erased_skipped += 0", WIDE),
    m("CGC1-reset-dropped (KILL markPredicatesInEnvironments!: the count is reset)", G,
      "    ld.clauses_erased_skipped = 0                   # ld->clauses.erased_skipped = 0\n", "", WIDE),
    m("CGC1-reset-to-one (KILL markPredicatesInEnvironments!: the count is reset to 0)", G,
      "    ld.clauses_erased_skipped = 0                   # ld->", "    ld.clauses_erased_skipped = 1                   # ld->", WIDE),
    m("CGC1-init-space-factor (KILL the counters: pl-setup.c:180)", S,
      "        8,                                      # clauses_cgc_space_factor: pl-setup.c:180", "        7,                                      # clauses_cgc_space_factor: pl-setup.c:180"),
    m("CGC1-init-stack-factor (KILL the counters: pl-setup.c:181)", S,
      "        0.03,                                   # clauses_cgc_stack_factor: pl-setup.c:181", "        0.3,                                    # clauses_cgc_stack_factor: pl-setup.c:181"),
    m("CGC1-init-clause-factor (KILL the counters: pl-setup.c:182)", S,
      "        1.0,                                    # clauses_cgc_clause_factor: pl-setup.c:182", "        2.0,                                    # clauses_cgc_clause_factor: pl-setup.c:182"),
    m("CGC1-threadstats-skipped-dropped (KILL r04: the sum of erased_skipped over the threads)", "src/pl-thread.jl",
      "                    stats.erased_skipped += tld.clauses_erased_skipped   # stats->erased_skipped += ld->clauses.erased_skipped\n", "", targets=TA19),
    m("CGC1-threadstats-skipped-replaced (KILL r04: the sums accumulate over the threads)", "src/pl-thread.jl",
      "stats.erased_skipped += tld.clauses_erased_skipped   # stats->", "stats.erased_skipped = tld.clauses_erased_skipped   # stats->", targets=TA19),
    m("CGC1-threadstats-skipped-outside-guard (KILL r04: an empty stack adds nothing)", "src/pl-thread.jl",
      "                    stats.threads += 1\n                    stats.erased_skipped += tld.clauses_erased_skipped   # stats->erased_skipped += ld->clauses.erased_skipped\n                end\n",
      "                    stats.threads += 1\n                end\n                stats.erased_skipped += tld.clauses_erased_skipped\n", targets=TA19),
]
