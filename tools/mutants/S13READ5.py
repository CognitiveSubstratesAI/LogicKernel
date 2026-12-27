# ORIGINAL: S13READ5's mutant list — the repairs of src/pl-read.jl found by reading it against pl-read.c; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the check expected to kill it.
S = "test/core_lang/test_s13read_swipl.jl"
H = "test/core_text/test_read_helpers.jl"
W = "test/compile/test_compiler_warnings_swipl.jl"
RS = "test/core_text/test_read_stream_swipl.jl"
P = "test/core_text/test_read_positions_swipl.jl"
TARGETS = [S, H, W, RS, P]
R = "src/pl-read.jl"
MUTANTS = [
    dict(id="S13READ5-L1 raw_read2 leaves the source line (KILL raw_location)", file=R, targets=[S],
         old="            src.position.byteno, src.position.charno, -1, src.position.linepos,\n",
         new="            src.position.byteno, src.position.charno, src.position.lineno, src.position.linepos,\n"),
    dict(id="S13READ5-L2 raw_read2 writes into the record a caller kept (KILL location)", file=R, targets=[S],
         old="    src = rd.ld.read_source  ", new="    rd.ld.read_source.position.lineno = -1; src = rd.ld.read_source  "),
    dict(id="S13READ5-E1 the start of a block comment has no escape state (KILL H, the escape state)", file=R, targets=[H],
         old="                IOPOS(p.byteno, p.charno - 1, p.lineno, p.linepos - 1, p.esc_state)\n            else\n                nothing\n            end\n            c = getchr__(rd)\n",
         new="                IOPOS(p.byteno, p.charno - 1, p.lineno, p.linepos - 1, 0)\n            else\n                nothing\n            end\n            c = getchr__(rd)\n"),
    dict(id="S13READ5-P1 ptr_to_pos goes on from the later place (KILL H, ptr_to_pos)", file=R, targets=[H, P],
         old="    if p < rd.posp  ", new="    if false  "),
    dict(id="S13READ5-P2 ptr_to_pos keeps its count when it starts again (KILL H, ptr_to_pos)", file=R, targets=[H, P],
         old="        rd.posp = rd.base\n        rd.posi = 0\n    end\n", new="        rd.posp = rd.base\n    end\n"),
    dict(id="S13READ5-N1 a letter of an ISO Latin-1 name is looked at as a character (KILL latin_name)", file=R, targets=[S, W, RS],
         old="        latin1 = all(<=(0xc3), name)  ", new="        latin1 = false  "),
    dict(id="S13READ5-N2 a wide name is looked at char by char (KILL latin_name)", file=R, targets=[S, W, RS],
         old="        latin1 = all(<=(0xc3), name)  ", new="        latin1 = true  "),
]
