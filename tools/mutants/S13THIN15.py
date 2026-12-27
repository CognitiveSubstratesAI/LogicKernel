# ORIGINAL: the mutant list of S13THIN15, the stream fast_read/2 names in its syntax errors - no swipl-devel counterpart. NOTHING was run
# when this list was written. The id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN15.py
TH = "test/library/test_s13thin15_swipl.jl"
P = "src/pl-rec.jl"
TARGETS = [TH, "test/db/test_recb.jl", "test/db/test_rec_helpers.jl", "test/db/test_sync10121_rec.jl"]
KILL = " (KILL S13THIN15: the rows == swipl 11.1.0, through a program)"

MUTANTS = [
    dict(id="S13THIN15-1 fast_read: a bad first byte names no stream" + KILL, file=P, targets=TARGETS,
         old='PL_syntax_error(ld, "fastrw_magic_expected", in)', new='PL_syntax_error(ld, "fastrw_magic_expected", nothing)'),
    dict(id="S13THIN15-2 fast_read: a bad atom record names no stream" + KILL, file=P, targets=TARGETS,
         old='PL_syntax_error(ld, "fastrw_atom_type", in)', new='PL_syntax_error(ld, "fastrw_atom_type", nothing)'),
    dict(id="S13THIN15-3 fast_read: an invalid record names no stream" + KILL, file=P, targets=TARGETS,
         old='PL_syntax_error(ld, "illegal_fastrw_record", in)', new='PL_syntax_error(ld, "illegal_fastrw_record", nothing)'),
    dict(id="S13THIN15-4 readSizeInt: the end inside a size names no stream" + KILL, file=P, targets=TARGETS,
         old='        if d == -1\n            PL_syntax_error(ld, "fastrw_size", in)', new='        if d == -1\n            PL_syntax_error(ld, "fastrw_size", nothing)'),
    dict(id="S13THIN15-5 read_record_body: a short body names no stream" + KILL, file=P, targets=TARGETS,
         old='        if Sfread(body, 1, Int(size), in) != Int(size)\n            PL_syntax_error(ld, ctx, in)',
         new='        if Sfread(body, 1, Int(size), in) != Int(size)\n            PL_syntax_error(ld, ctx, nothing)'),
]
