# ORIGINAL: CIRESUME — no swipl-devel counterpart.
# tools/mutants/CIRESUME.py — the mutation list of test/ci_resume.jl (a CI file group goes on after a file that ended the process).
TARGETS = ["test/test_ci_resume.jl"]
R = "test/ci_resume.jl"
U = "test/runtests.jl"
MUTANTS = [
    dict(id="CIRESUME-1 the last child's status alone is the group's (KILL: st == 1)", file=R, targets=TARGETS,
         old="return (status == 0 ? 1 : status, ended)", new="return (status, ended)"),
    dict(id="CIRESUME-2 a unit that ended the process runs again (KILL: runs, each unit once)", file=R, targets=TARGETS,
         old='            lk_note(progress, "ended", label)\n', new=""),
    dict(id="CIRESUME-3 no further child after the first (KILL: runs)", file=R, targets=TARGETS,
         old="        isempty(open_units) && break\n", new="        break\n"),
    dict(id="CIRESUME-4 a signal is no failure (KILL: status 137)", file=R, targets=TARGETS,
         old="p.termsignal != 0 ? 128 + p.termsignal : Int(p.exitcode)", new="Int(p.exitcode)"),
    dict(id="CIRESUME-5 a partial unit list is written (KILL: the last testset)", file=U, targets=TARGETS,
         old="isempty(out) || !isempty(LK_FINISHED) ||\n", new="isempty(out) ||\n"),
]
