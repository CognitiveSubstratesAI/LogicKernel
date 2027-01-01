# ORIGINAL: S13TOOL1's mutant list — no swipl-devel counterpart.
# tools/mutants/S13TOOL1.py — the mutation battery of the step that gave the mutation drivers' children a limit that ends
# all they started, and mutants a build without the precompile workload (audit D-1714 items 1 and 3). The format is
# tools/mutate_drive.py's. The first two targets start no Julia: the driver's self-test and the CI driver's python tests
# (`${IFS}` for a blank: a target holds none, the workflow splits TARGETS at them). test/test_gate_split.jl runs
# both drivers and the shard runner on planted trees.
SELF = "sh:python3${IFS}tools/mutate_drive.py${IFS}--selftest"
CI = "sh:python3${IFS}-I${IFS}tools/test_mutate_ci.py"
GATE = "test/test_gate_split.jl"
TARGETS = [SELF, CI, GATE]
D = "tools/mutate_drive.py"
C = "tools/mutate_ci.py"
MUTANTS = [
    dict(id="L1 past the limit the direct child alone is ended", file=D, targets=[SELF, GATE],
         old="os.killpg(p.pid, signal.SIGKILL)", new="p.kill()"),
    dict(id="L2 the daemon's restart after a hang has no limit", file=D, targets=[SELF, GATE],
         old="""restart_limit, cwd=tree)
            if again != 0:                              #""",
         new="""None, cwd=tree)
            if again != 0:                              #"""),
    dict(id="L3 a target past its limit is no hang", file=D, targets=[SELF, GATE],
         old="if rc is None or (rc == 2", new="if (rc == 2"),
    dict(id="W1 an ordinary mutant is built with the workload", file=D, targets=[CI, GATE],
         old='== WORKLOAD_FILE else "off")', new='== WORKLOAD_FILE else "on")'),
    dict(id="W2 the workload file's mutant is built without it", file=D, targets=[CI, GATE],
         old='return forced or own or ("on" if', new='return forced or own or ("off" if'),
    dict(id="W2b a row that asks for the workload is built without it", file=D, targets=[CI],
         old='return forced or own or (', new='return forced or ('),
    dict(id="W3 the preference file is not put back", file=D, targets=[CI, GATE],
         old="                f.write(kept)", new="                f.write(kept[:0])"),
    dict(id="W4 a preference file that was not there stays", file=D, targets=[CI, GATE],
         old="""        elif os.path.isfile(path):
            os.remove(path)
""", new=""),
    dict(id="W5 the preference is written whatever the file reads back as", file=D, targets=[CI, GATE],
         old="        ok = tomllib.loads(new) == expected", new="        ok = True"),
    dict(id="W6 the local driver keeps the daemon of the other configuration", file=D, targets=[CI, GATE],
         old="                if changed:                             #", new="                if False:                               #"),
    dict(id="C1 a verdict counts without a baseline of its configuration", file=C, targets=[CI, GATE],
         old='if mode and mode not in (base or {}).get("configs", {}):', new="if False:"),
    dict(id="C2 the workload's own mutant counts with it off", file=C, targets=[CI, GATE],
         old='elif mode == "off" and workload_of', new='elif mode == "none" and workload_of'),
    dict(id="C3 the baseline does not read its list", file=C, targets=[CI, GATE],
         old='path = os.environ.get("MUTANTS", "")', new='path = ""'),
    dict(id="C4 the mutants of the workload file stand among the others", file=C, targets=[CI, GATE],
         old='(apart if os.path.normpath(m["file"]) == WORKLOAD_FILE else rows)', new="rows"),
    dict(id="C5 the comparison calls every pair the same", file=C, targets=[CI, GATE],
         old='same = bool(x and y) and x["verdict"] == y["verdict"]', new="same = bool(x and y)"),
    dict(id="C6 a name one side lacks is no difference", file=C, targets=[CI, GATE],
         old='same = bool(x and y) and x["verdict"] == y["verdict"]', new='same = not (x and y) or x["verdict"] == y["verdict"]'),
    dict(id="C7 `both` leaves the mutated file", file=C, targets=[CI, GATE],
         old="                        f.write(src)\n    finally:", new="                        f.write(src[:0])\n    finally:"),
    dict(id="G1 the static analysis file loads the package before it knows its tools", file="test/test_static_analysis.jl",
         targets=[GATE], old="\nusing Test\n", new="\nusing Test, LogicKernel\n"),
    dict(id="G2 a shard does not say a mode's seconds", file="tools/test_warm.sh", targets=[GATE],
         old='        echo "test_warm (shard $name): mode $m took $((SECONDS - t0)) s"\n', new=""),
]
