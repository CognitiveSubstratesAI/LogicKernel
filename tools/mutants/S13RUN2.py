# ORIGINAL: S13RUN2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RUN2.py — the repairs of S13RUN2 that no other list mutates (current_predicate/1: PR1c.py E6; cleanupModules!:
# S13CLEAN1.py, LEFTROWS16.py; the names of PL_predicate: FLI11.py, S13FATAL2.py). Format: tools/mutate_drive.py's.
# NOT RUN when written: no mutant has a verdict yet.
THR = [
    "test/core_lang/test_thr_a15_swipl.jl",
    "test/core_lang/test_thr_t2_class_a_swipl.jl",
    "test/core_lang/test_s13clean1_swipl.jl",
]
ARGV = ["test/core_lang/test_s13fatal2.jl"]
SGML = ["test/library/test_s13sg3_swipl.jl"]
XSD = SGML + [
    "test/library/test_s13rdf2_wb.jl",
    "test/library/test_s13rdf34_swipl.jl",
    "test/library/test_s13redis_swipl.jl",
]
RANGE = ["test/library/test_s13h1_swipl.jl", "test/library/test_s13divhttp_swipl.jl"]
ROWS = ["test/library/test_s13rows12_pk_wb.jl"]
TARGETS = THR + ARGV + XSD + RANGE + ROWS
TH = "src/pl-thread.jl"
PF = "src/os/pl-prologflag.jl"
X = "packages/sgml/xsd.jl"
R = "packages/http/stream_range.jl"

MUTANTS = [
    dict(id="S13RUN2-1 the first block made on demand is not given back", file=TH, targets=THR,
         old="    for i in 3:(MAX_BLOCKS - 1)\n        refs.blocks[i + 1] = nothing",
         new="    for i in 4:(MAX_BLOCKS - 1)\n        refs.blocks[i + 1] = nothing"),
    dict(id="S13RUN2-2 a preallocated block is given back", file=TH, targets=THR,
         old="    for i in 3:(MAX_BLOCKS - 1)\n        refs.blocks[i + 1] = nothing",
         new="    for i in 2:(MAX_BLOCKS - 1)\n        refs.blocks[i + 1] = nothing"),
    dict(id="S13RUN2-3 only the first block made on demand is given back", file=TH, targets=THR,
         old="    for i in 3:(MAX_BLOCKS - 1)\n        refs.blocks[i + 1] = nothing",
         new="    for i in 3:3\n        refs.blocks[i + 1] = nothing"),
    dict(id="S13RUN2-4 the argv report counts from 1", file=PF, targets=ARGV,
         old="cannot represent argv[$(i - 1)] ($(argv[i]))", new="cannot represent argv[$(i)] ($(argv[i]))"),
    dict(id="S13RUN2-5 the argv report shows the program's name", file=PF, targets=ARGV,
         old="cannot represent argv[$(i - 1)] ($(argv[i]))", new="cannot represent argv[$(i - 1)] ($(argv[1]))"),
    dict(id="S13RUN2-6 _strtod loses the last byte", file=X, targets=XSD,
         old="    for k in s:(n - 1)\n        tmp[k - s + 1] = b[k]", new="    for k in s:(n - 2)\n        tmp[k - s + 1] = b[k]"),
    dict(id="S13RUN2-7 _strtod's end is one too far", file=X, targets=XSD,
         old="return (d, s + Int(endp[] - p), err)", new="return (d, s + Int(endp[] - p) + 1, err)"),
    dict(id="S13RUN2-8 the options of stream_range_open carry no module (KILL ROWS)", file=R, targets=ROWS,
         old='PL_meta_predicate(ld, p, "+-:")', new='PL_meta_predicate(ld, p, "+-?")'),
]
