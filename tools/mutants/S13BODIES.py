# ORIGINAL: S13BODIES' mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13BODIES.py - package bodies read whole beside the C of 10.1.21: ssl, sgml. Format: tools/mutate_drive.py's:
# `id`, `file`, `old` (exactly once in its file), `new`, `targets`. NOT RUN: written with the code, the verdicts are the
# battery's.
# TARGETS (audit D-0238): every test file that exercises the mutated code.
SSL = [
    "test/library/test_s13ssl9_wb.jl",
    "test/library/test_s13ssl11_wb.jl",
    "test/library/test_s13ssl12_wb.jl",
    "test/library/test_s13sslt_wb.jl",
    "test/library/test_s13atref2_wb.jl",
    "test/library/test_s13plt_ssl.jl",
]
SGML = [
    "test/library/test_s13divsgml_swipl.jl",
    "test/library/test_s13sgml_swipl.jl",
    "test/library/test_s13plt_sgml.jl",
]
TARGETS = SSL + SGML

MUTANTS = [
    dict(id="BODIES-1 the first configuration is not kept at ssl_orig_idx (KILL ssl11, the sni_hook row)",
         file="packages/ssl/ssl4pl_io.jl", targets=SSL,
         old="            config.gd.ssl_orig_idx, pointer_from_objref(config)\n",
         new="            config.gd.ssl_orig_idx, Ptr{Cvoid}(C_NULL)\n"),
    dict(id="BODIES-2 the name of a revocation list file loses its end (KILL sslt, plt_ssl: a file that opens)",
         file="packages/ssl/ssl4pl_preds.jl", targets=SSL,
         old="            path = push!(Vector{UInt8}(PL_atom_chars(ld, crl_name)), 0x00)   # to the first NUL, as fopen()\n",
         new="            path = Vector{UInt8}(PL_atom_chars(ld, crl_name)); path[end] = 0x00\n"),
    dict(id="BODIES-3 a negative memory limit is reached at once (KILL divsgml t121)",
         file="packages/sgml/sgml2pl.jl", targets=SGML,
         old="        val < 0 && (val = typemax(Int))         # the C's fields are `size_t`: a limit that no buffer reaches\n",
         new=""),
]
