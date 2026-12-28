# ORIGINAL: S13VTEST (audit D-1697 item 1) — no swipl-devel counterpart.
# tools/mutants/S13VTEST.py — the mutation list of the second list tools/githooks/dterm.sh reads, tools/swipl_test_blobs.txt: upstream's
# own test files at the pinned commit, unchanged, each by its path here and its git blob id. The reader itself is mutated by S13SLICE4.py.
#
# Run in CI by tools/mutate_ci.py. Each entry is a dict: `id`, `file`, `old` (occurs EXACTLY once), `new`, `targets`, with a
# `(KILL ...)` clause naming the row of tools/test_dterm.sh that kills the mutant. The VA rows are another subject of the same step: a collection
# while the argument stack points into the global stack (`vm.global_argp`), killed by test/core_lang/test_s13vtest_argp_wb.jl.

TARGETS = ["sh:tools/test_dterm.sh", "sh:tools/test_prepush_ci.sh", "sh:tools/test_land_check.sh", "sh:tools/test_verdict_read.sh",
           "test/test_vendored_swipl.jl", "test/core_lang/test_s13vtest_argp_wb.jl", "test/core_lang/test_s13tgtn_gengc_wb.jl",
           "test/core_lang/test_s13r1110l_argp_wb.jl"]
T = TARGETS[:5]
A = TARGETS[5:]

D = "tools/githooks/dterm.sh"
L = "tools/swipl_test_blobs.txt"
CALL = 'd0164_list "$D0164_TESTS_LIST" "$D0164_TESTS_PIN" "$D0164_TESTS_LIST_SHA256" tests/ vendor/swipl-devel/tests/; }'
HASH = ("100644 blob 97ab6c41be54b553d5cd9c88e818243b876e9290\ttests/core_lang/test_hash.pl\t"
        "vendor/swipl-devel/tests/core_lang/test_hash.pl\n")
AGC = ("100644 blob 0000000000000000000000000000000000000000\ttests/core_lang/test_agc_margin.pl\t"
       "vendor/swipl-devel/tests/core_lang/test_agc_margin.pl\n")

MUTANTS = [
    dict(id="VT1 the test files' list is never read (KILL: rows 'UT-a1')", file=D, targets=T,
         old='tests="$(d0164_upstream_tests)" || tests=""', new='tests=""'),
    dict(id="VT2 the test files' list counts only when the packages' list does (KILL: row 'UT-b3')", file=D, targets=T,
         old='tests="$(d0164_upstream_tests)" || tests=""', new='tests=""; [ -z "$own" ] || tests="$(d0164_upstream_tests)" || tests=""'),
    dict(id="VT3 the test files' list is read under the packages' pin (KILL: rows 'UT-g1', 'UT-a1')", file=D, targets=T,
         old=CALL, new=CALL.replace("$D0164_TESTS_PIN", "$D0164_PIN")),
    dict(id="VT4 the rows' path here is taken below tests/ (KILL: rows 'UT-g1', 'UT-a1')", file=D, targets=T,
         old=CALL, new=CALL.replace(" vendor/swipl-devel/tests/;", " tests/;")),
    dict(id="VT5 one digit of a blob id in the list is changed (KILL: row 'UT-g1')", file=L, targets=T,
         old=HASH, new=HASH.replace("97ab6", "97ab7")),
    dict(id="VT6 one path is added to the list (KILL: row 'UT-g1')", file=L, targets=T, old=HASH, new=AGC + HASH),
    dict(id="VT7 one entry of the list is dropped (KILL: row 'UT-g1')", file=L, targets=T, old=HASH, new=""),
    dict(id="VT8 one byte of a listed file is changed (KILL: rows 'UT-g1', 'UT-a1'; test_vendored_swipl.jl, the blob rows)",
         file="vendor/swipl-devel/tests/core_lang/test_hash.pl", targets=T, old=":- module(test_hash,", new=":- module(Test_hash,"),
    dict(id="VA1 the argument stack is never seen to point into the global stack: all survivors are promoted (KILL: 'goh', 'gob')",
         file="src/pl-gcmark.jl", targets=A, old="            vm.global_argp = true\n", new="            vm.global_argp = false\n"),
    dict(id="VA2 the survivors are promoted while a term is written (KILL: 'goh', 'gob')", file="src/pl-gcdriver.jl", targets=A,
         old="elseif !vm.global_argp                      # promote all survivors", new="elseif true                                 # promote all survivors"),
    dict(id="VA3 the roots are not remembered again (KILL: 'goh', 'god')", file="src/pl-gcdriver.jl", targets=A,
         old="gen_term_refs_to_roots(ld, genroots, vm.global_argp)", new="gen_term_refs_to_roots(ld, genroots, false)"),
    dict(id="VA4 the trail's saved values are not remembered (KILL: 'gou')", file="src/pl-gcdriver.jl", targets=A,
         old="        if minor && vm.global_argp\n", new="        if false\n"),
]
