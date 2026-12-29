# ORIGINAL: S13FOLD1's mutants — the start command (bin/swipl, `start_swipl` of src/pl-main.jl) and customize/, demo/ in the home.
# Run in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's. Every `old` occurs exactly once.
_FO = "test/core_lang/test_s13fold1_swipl.jl"
_HT = "test/test_home_tree.jl"
_VS = "test/test_vendored_swipl.jl"
TARGETS = [_FO, _HT, _VS]
MUTANTS = [
    dict(id="S13FOLD1-1 the arguments are split again (KILL test_s13fold1_swipl.jl: `a b` is one argument)",
         file="bin/swipl", targets=[_FO],
         old='-- "$me" "$0" "$@"', new='-- "$me" "$0" $*'),
    dict(id="S13FOLD1-2 the program name is lost: the first argument stands in its place (KILL test_s13fold1_swipl.jl, os_argv)",
         file="bin/swipl", targets=[_FO],
         old='-- "$me" "$0" "$@"', new='-- "$me" "$@"'),
    dict(id="S13FOLD1-3 no message for a home that was never made (KILL test_s13fold1_swipl.jl, what cannot be found)",
         file="bin/swipl", targets=[_FO],
         old='[ -f "$root/home/boot/init.pl" ] ||', new='true ||'),
    dict(id="S13FOLD1-4 the flag `executable` is the directory of the program (KILL test_s13fold1_swipl.jl, executable)",
         file="src/pl-main.jl", targets=[_FO],
         old='setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, executable)',
         new='setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, dirname(executable))'),
    dict(id="S13FOLD1-5 demo/ is not linked into the home (KILL test_home_tree.jl; the home CI builds)",
         file="tools/build_home.jl", targets=[_HT],
         old='("app", "boot", "customize", "demo", "library")', new='("app", "boot", "customize", "library")'),
    dict(id="S13FOLD1-6 one byte of vendor/swipl-devel/demo/likes.pl changed (KILL test_vendored_swipl.jl, its blob id; the answers of likes/2)",
         file="vendor/swipl-devel/demo/likes.pl", targets=[_VS, _FO],
         old="likes(sam,chips).\n\nindian", new="likes(sam,crisps).\n\nindian"),
    dict(id="S13FOLD1-7 the listener thread of Julia keeps the signals during the boot (KILL test_s13fold1_swipl.jl, a signal before initOSSignals!)",
         file="src/pl-setup.jl", targets=[_FO],
         old="_os_sigmask(listener ? 0 : 1, sig)", new="_os_sigmask(0, sig)"),
    dict(id="S13FOLD1-8 `--version` alone is not answered before the options are read (KILL test_s13fold1_swipl.jl, the --version and --arch rows)",
         file="src/pl-init.jl", targets=[_FO],
         old="if length(args) == 1 && giveVersionInfo(ld, args[1])", new="if length(args) == 0 && giveVersionInfo(ld, args[1])"),
]
