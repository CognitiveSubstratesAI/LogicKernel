# TIDY1 handoff (wip/kill4-s04e, base e0833d483 = KILL4)

Edit-only, no Julia run. Only tools/mutants/*.py lists and this file. Every `old` of an edited row recounted with `python3 -I`
(text count in the row's file, once each, `new` differs from `old`); every list file still loads with `runpy`.

## Table

| Row id | List file | What was edited | Commit | Risk |
|---|---|---|---|---|
| TR1-M42 | tools/mutants/THR-REST1.py | id text names the time-out as the kill; fields `expect` (the time-out value) and `site="thread_wait_signal"` | c2a71c640 | the site must be in the last EVIDENCE_LINES of the SIGQUIT stack dump; an inlined frame could miss it, then the verdict stays a blocking TIMEOUT |
| A7-M32 | tools/mutants/THR-A7.py | same; `site="prolog_choice_attribute"` | c2a71c640 | same (the loop is in that function, the stack of the spinning task should name it) |
| A19-M41 | tools/mutants/THR-A19.py | same; `site="get_cpuset"` | c2a71c640 | same |
| A19-M45 | tools/mutants/THR-A19.py | same; `site="get_cpuset"` | c2a71c640 | same |
| A18-M54 | tools/mutants/THR-A18.py | same; `site="pl_gc_wait1_va"` | c2a71c640 | same; the busy loop takes and releases a lock, the dump can land in the lock helper, then the site is not in the tail |
| QLFB9-L10 | tools/mutants/QLFB9.py | `(equivalent)` text and the `equivalent` field removed; id names KILL2's testset | 52f180b34 | the KILL2 test is unrun; if it does not kill, the row SURVIVES and blocks until it is fixed or declared again |
| QLFB9-L11 | tools/mutants/QLFB9.py | same | 52f180b34 | same (first-run risks in evidence/KILL2/handoff.md) |
| QLFB9-Q6 | tools/mutants/QLFB9.py | same | 52f180b34 | same |
| QLFB9-Q7 | tools/mutants/QLFB9.py | same | 52f180b34 | same |
| QLFB9-C6 | tools/mutants/QLFB9.py | id says EQUIVALENT, declared, pending audit; field `equivalent` carries the reason: src/pl-comp.jl:4541 (the only use of `where_`, after the consult-path return), src/pl-qlf.jl:1405-1407 (always a non-nothing `loc`), pl-comp.c:5067 and the O_PROLOG_HOOK `#ifdef` at 4927 | 52f180b34 | holds only while addClauseWic passes a `loc` and no module hook is ported; a test that catches it makes the driver report "CAUGHT BUT DECLARED EQUIVALENT" (blocking, which is the intended alarm) |
| T10-M2 | tools/mutants/THR-T10.py | id says EQUIVALENT, declared, pending audit; `equivalent` carries the reason with the race named (src/pl-thread.jl:6761-6776, 7034) | 52f180b34 | the window is real: a target on another Julia thread can turn the surviving typeassert into a TypeError; a CAUGHT there is that race, not a kill |
| LB4B2-E6 | tools/mutants/LB4B2.py | NOT edited (see item 3) | none | still runs 146 targets under timeout-minutes 45: a survivor stays at "Baseline cancelled" |

## Item 1: does the driver count the time-out row as a pass?

Yes, with a condition. tools/mutate_drive.py `verdict`: a cut run of a row that carries the `expect` time-out value is "caught" in its own words, and
`blocks()` does not block a verdict that starts with "caught". The CI path is tools/mutate_ci.py `hang_verdict` (name as in the file): it books the
catch ONLY when `expect` is that value AND a `site="<substring>"` is declared AND the substring appears in the last EVIDENCE_LINES lines of the
cut's output (the SIGQUIT stack dump); with no site, or the site missing from the tail, the verdict is a blocking TIMEOUT. So the five rows carry both
fields (CT1C.py is the precedent: its CT1c-A8 row, `site="write_normalize_space"`). No driver edit. The value itself is the driver's own literal
(see the header of mutate_drive.py, line 14) and is written in the five rows only.
The arguments of each row (why the time-out is the kill, why smaller TARGETS do not help) are in evidence/KILL4/handoff.md and are cut into the ids.

## Item 2: QLFB9 and T10-M2

L10, L11, Q6, Q7: the KILL2 testsets are test/core_lang/test_qlfb9_load.jl:427, 454, 479, 512 (commit 8ca2edd7c); the ids now name them and say
"unrun". C6 and T10-M2: reasons as in the table, from ~/code/lk-channel-tool/evidence/EQUIV1/arguments.md, re-read against the source lines
(pl-comp.jl:4541 `assertProcedure!(..., where_)`; pl-qlf.jl:1407; pl-thread.jl:6768, 6776). Both are declared pending the audit's ruling, as briefed.

## Item 3: LB4B2-E6 left as it is

`git grep -lw message_hook test/` lists 18 files. Eight are in E6's 146 targets (test_compiler_warnings_swipl.jl, test_det_swipl.jl,
test_set_flag_swipl.jl, test_canonical_readatom_swipl.jl, test_boot_messages_swipl.jl, test_nth_clause_swipl.jl, test_load_swipl.jl,
test_exceptions_swipl.jl); ten are not (test_autoload_flag_swipl.jl, test_autoload_swipl.jl, test_autoload_trap.jl, test_debug_flag_swipl.jl,
test_dwim_swipl.pl, test_pr1_swipl.jl, test_tabling_worklist_swipl.jl, test_top1_pro.jl, test_top1b_swipl.jl, term_under_test.jl).
printMessage is called from 18 src files (39 call sites outside pl-error.jl), so the site is reached by any test that prints a message; the
mutant differs only when print_message/2 itself raises, and a hook is one road to that, not the only one (a raising translation or portray goal is
another, found by no grep for message_hook). The grep therefore does not show that a narrowed set is complete (D-0238), and the 8 hook files of the
list are not a subset I can defend. Left alone. Two findings for the dispatcher: (a) ten hook-using files are outside E6's targets today; (b) the
real fix is a job limit (a matrix entry with its own timeout-minutes, as TB5-E8/E9 have) or splitting the list, both outside this step (.github).
