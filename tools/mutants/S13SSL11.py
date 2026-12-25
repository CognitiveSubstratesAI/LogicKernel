# ORIGINAL: S13SSL11's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSL11.py — the mutation battery of S13SSL11 (packages/ssl/ssl4pl_io.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ssl11_wb.jl"]
TARGETS = T
R = "packages/ssl/ssl4pl_io.jl"

MUTANTS = [
    dict(id="SSL11-1 the writing BIO reports nothing written", file=R, targets=T,
         old='return Cint(r)', new='return Cint(0)'),
    dict(id="SSL11-2 the writing BIO drops the last byte", file=R, targets=T,
         old='r = Sfwrite(data, 1, 1, Int(len), stream)',
         new='r = Sfwrite(data, 1, 1, Int(len) - 1, stream)'),
    dict(id="SSL11-3 the read method is kept after its free", file=R, targets=T,
         old='instance.rmethod = Ptr{Cvoid}(C_NULL)', new='nothing'),
    dict(id="SSL11-4 the write method is kept after its free", file=R, targets=T,
         old='instance.wmethod = Ptr{Cvoid}(C_NULL)', new='nothing'),
    dict(id="SSL11-5 the library setup fails on a good index", file=R, targets=T,
         old='if gd.ssl_ctx_idx < 0', new='if gd.ssl_ctx_idx >= 0'),
    dict(id="SSL11-6 the host name goes to another control", file=R, targets=T,
         old='const SSL_CTRL_SET_TLSEXT_HOSTNAME = Cint(55)',
         new='const SSL_CTRL_SET_TLSEXT_HOSTNAME = Cint(0)'),
    dict(id="SSL11-7 the roles are exchanged", file=R, targets=T,
         old='ssl_ret = if config.role == PL_SSL_SERVER',
         new='ssl_ret = if config.role != PL_SSL_SERVER'),
    dict(id="SSL11-8 a failed handshake counts as done", file=R, targets=T,
         old='status = ssl_inspect_status(ld, instance, ssl_ret, STAT_NEGOTIATE)',
         new='status = SSL_PL_OK'),
]
