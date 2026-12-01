# ORIGINAL: step NEARPASS's mutant list — no swipl-devel counterpart.
# tools/mutants/NEARPASS.py — open_null_stream/1 and the null-stream functions (pl-file.c), their dispatch in src/os/pl-stream.jl.
# UNRUN. TARGETS: every test file that opens a null stream.
TARGETS = [
    "test/files/test_nullstream_swipl.jl",
    "test/core_lang/test_write_cells.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_blob.jl",
    "test/core_lang/test_tabling_tbl_sdg_upstream_swipl.jl",
]
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="NP-1 a null stream takes no byte", file=F,
         old="Swrite_null(mem::Vector{UInt8}, from::Int, size::Int)::Int = size\n",
         new="Swrite_null(mem::Vector{UInt8}, from::Int, size::Int)::Int = 0\n"),
    dict(id="NP-2 a null stream records no position (row t1)", file=F,
         old="    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT\n",
         new="    sflags = SIO_NBUF | SIO_OUTPUT | SIO_TEXT\n"),
    dict(id="NP-3 a null stream's encoding is octets (row t2)", file=F,
         old="    s.encoding = ENC_UTF8\n    return PL_unify_stream_or_alias(ld, PL__t0, s)",
         new="    s.encoding = ENC_OCTET\n    return PL_unify_stream_or_alias(ld, PL__t0, s)"),
    dict(id="NP-4 an absolute seek of a null stream fails (row t7)", file=F,
         old="    whence == SIO_SEEK_SET && return offset\n    return Int64(-1)\n",
         new="    return Int64(-1)\n"),
    dict(id="NP-5 a null stream has no seek (row t7)", file=S,
         old="    s.functions == Snullfunctions && return true\n",
         new=""),
    dict(id="NP-6 closing a null stream fails", file=F,
         old="Sclose_null()::Int = 0\n",
         new="Sclose_null()::Int = -1\n"),
]
