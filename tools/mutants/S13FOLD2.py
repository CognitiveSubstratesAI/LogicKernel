# ORIGINAL: S13FOLD2's mutants — libtai on upstream's vectors, the stack signal, the manual page in the home, the bench programs.
# Run in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's. Every `old` occurs exactly once.
_LT = "test/core_text/test_libtai.jl"
_BT = "test/library/test_s13fold2_backtrace_swipl.jl"
_SO = "test/library/test_s13sigos_swipl.jl"
_HT = "test/test_home_tree.jl"
_BP = "test/core_lang/test_s13fold2_bench_swipl.jl"
_UP = "test/core_lang/test_s13fold2_upload_pack.jl"
TARGETS = [_LT, _BT, _SO, _HT, _BP, _UP]
MUTANTS = [
    dict(id="S13FOLD2-1 a leap second is counted twice in caltime_tai (KILL test_libtai.jl, the 23:59:60 lines of check.in)",
         file="src/os/pl-libtai.jl", targets=[_LT],
         old="return leapsecs_add(leapsecs, x, ct.second == 60)", new="return leapsecs_add(leapsecs, x, false)"),
    dict(id="S13FOLD2-2 the signal prints nothing (KILL test_s13fold2_backtrace_swipl.jl)",
         file="src/pl-setup.jl", targets=[_BT],
         old="request_backtraces!(gd, ld, waiting)", new="nothing"),
    dict(id="S13FOLD2-3 the request is not taken back: the stack comes again at the next signal goal (KILL test_s13fold2_backtrace_swipl.jl, served)",
         file="src/os/pl-cstack.jl", targets=[_BT],
         old="request = @atomicswap info.backtrace_wanted = nothing", new="request = @atomic info.backtrace_wanted"),
    dict(id="S13FOLD2-4 --thread=N is not looked at (KILL test_s13fold2_backtrace_swipl.jl, the script's call)",
         file="src/os/pl-cstack.jl", targets=[_BT],
         old="(thread == 0 || thread == tid) || continue", new="true || continue"),
    dict(id="S13FOLD2-5 a link in place of the options file is read (KILL test_s13fold2_backtrace_swipl.jl, the options file)",
         file="src/os/pl-cstack.jl", targets=[_BT],
         old="st = lstat(path)", new="st = stat(path)"),
    dict(id="S13FOLD2-6 the home's manual page keeps @prefix@ (KILL test_home_tree.jl)",
         file="tools/build_home.jl", targets=[_HT],
         old='"@prefix@" => String(rstrip(_BH_ROOT, \'/\'))', new='"@prefix@" => "@prefix@"'),
    dict(id="S13FOLD2-7 one bench program changed (KILL test_s13fold2_bench_swipl.jl, its blob id and its answer)",
         file="vendor/swipl-bench/programs/nreverse.pl", targets=[_BP],
         old="nreverse([],[]).", new="nreverse([],[x])."),
    dict(id="S13FOLD2-8 upload-pack does not push the tag (KILL test_s13fold2_upload_pack.jl)",
         file="vendor/swipl-devel/scripts/upload-pack", targets=[_UP],
         old="  git push --tags\n", new="  true\n"),
]
