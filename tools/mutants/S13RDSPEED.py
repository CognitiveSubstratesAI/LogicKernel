# ORIGINAL: S13RDSPEED's mutant list — the reader's repairs for speed; no swipl-devel counterpart. Nothing here has run.
S = "test/core_lang/test_s13read_swipl.jl"
T = "test/core_lang/test_read_swipl.jl"
N = "test/core_lang/test_s13rdspeed_swipl.jl"
TARGETS = [S, T, N]
R = "src/pl-read.jl"
MUTANTS = [
    dict(id="S13RDSPEED-1 an atom interned from the buffer loses its last byte (KILL any read of a letter atom)", file=R, targets=[S, T],
         old="(Ptr{UInt8}, Int), pointer(b, s), len)\n", new="(Ptr{UInt8}, Int), pointer(b, s), len - 1)\n"),
    dict(id="S13RDSPEED-2 a kept read data is not magic 0, so a second free keeps it twice (KILL the second-free check)", file=R, targets=[N],
         old="        rd.magic = 0\n        rd.token.atom", new="        rd.token.atom"),
    dict(id="S13RDSPEED-3 a kept read data is not popped but shared by a read inside it (KILL nested_read)", file=R, targets=[N],
         old="_reuse_read_data!(pop!(spare)::read_data{T}, gd, ld, inp, m)", new="_reuse_read_data!(spare[end]::read_data{T}, gd, ld, inp, m)"),
    dict(id="S13RDSPEED-4 a read data of a large term is kept (KILL the large-buffer check)", file=R, targets=[N],
         old=" && rb.size <= MAX_SPARE_BUFFER &&\n", new=" &&\n"),
    dict(id="S13RDSPEED-5 a reused read data keeps the syntax error of the read before (KILL after_error)", file=R, targets=[N],
         old="    rd.has_exception = false\n    rd.exception = PL_new_term_ref(ld)\n", new="    rd.exception = PL_new_term_ref(ld)\n"),
]
