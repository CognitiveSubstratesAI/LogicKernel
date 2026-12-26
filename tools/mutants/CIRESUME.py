# ORIGINAL: CIRESUME — no swipl-devel counterpart.
# tools/mutants/CIRESUME.py — the mutation list of test/ci_resume.jl (a CI file group goes on after a file that ended the process).
TARGETS = ["test/test_ci_resume.jl", "test/test_junit_report.jl"]
R = "test/ci_resume.jl"
U = "test/runtests.jl"
MUTANTS = [
    dict(id="CIRESUME-1 the last child's status alone is the group's (KILL: st == 1)", file=R, targets=TARGETS,
         old="return (failed == 0 ? 1 : failed, ended)", new="return (status, ended)"),
    dict(id="CIRESUME-2 a unit that ended the process runs again (KILL: runs, each unit once)", file=R, targets=TARGETS,
         old='            lk_note(progress, "ended", label)\n', new=""),
    dict(id="CIRESUME-3 no further child after the first (KILL: runs)", file=R, targets=TARGETS,
         old="        if isempty(open_units)\n", new="        break\n        if isempty(open_units)\n"),
    dict(id="CIRESUME-4 a signal is no failure (KILL: status 137)", file=R, targets=TARGETS,
         old="p.termsignal != 0 ? 128 + p.termsignal : Int(p.exitcode)", new="Int(p.exitcode)"),
    dict(id="CIRESUME-5 a partial unit list is written (KILL: the last testset)", file=U, targets=TARGETS,
         old="isempty(out) || handed_over[] || lk_any_ended(LK_PROGRESS) ||\n", new="isempty(out) ||\n"),
    dict(id="CIRESUME-6 a handover ends the group (KILL: runs of the grown child)", file=R, targets=TARGETS,
         old="through = !(lk_notes(progress) > before && lk_handed_over(progress))", new="through = true"),
    dict(id="CIRESUME-7 an old handover is read again (KILL: n[] == 2)", file=R, targets=TARGETS,
         old="lk_notes(progress) > before && lk_handed_over(progress)", new="lk_handed_over(progress)"),
    dict(id="CIRESUME-8 the status of a child that handed over is lost (KILL: group(grown, [1, 0]))", file=R, targets=TARGETS,
         old="            failed == 0 && (failed = status)\n", new=""),
    dict(id="CIRESUME-9 units left after the last child, status 0 (KILL: most=2 with handovers)", file=R, targets=TARGETS,
         old="    failed == 0 && !through && (failed = 1) ", new="    nothing "),
    dict(id="CIRESUME-10 no second look after the collection (KILL: sizes 200, 50)", file=R, targets=TARGETS,
         old="    now > limit || return false\n", new=""),
    dict(id="CIRESUME-11 the first process's suites are lost (KILL: tests=6)", file="test/junit_report.jl",
         targets=["test/test_junit_report.jl"], old="    if go_on && isfile(path)\n", new="    if false\n"),
    dict(id="CIRESUME-12 the counts of the last child alone (KILL: 1001, 25, 306)", file=R, targets=TARGETS,
         old="(sums .+= parse.(", new="(sums .= parse.("),
]
