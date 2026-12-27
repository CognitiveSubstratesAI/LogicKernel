# ORIGINAL: S13SSL12's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSL12.py — the mutation battery of S13SSL12 (library(ssl) through test_s13ssl12_wb.jl: sessions
# over a socket pair). Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ssl12_wb.jl"]
TARGETS = T
IO = "packages/ssl/ssl4pl_io.jl"
CFG = "packages/ssl/ssl4pl_config.jl"
CORE = "packages/ssl/ssl4pl.jl"
PREDS = "packages/ssl/ssl4pl_preds.jl"

MUTANTS = [
    dict(id="SSL12-1 the client sends no close_notify", file=CORE, targets=T,
         old='instance.config.role != PL_SSL_SERVER || instance.config.close_notify',
         new='instance.config.role == PL_SSL_SERVER && instance.config.close_notify'),
    dict(id="SSL12-2 the peer certificate is not verified", file=CFG, targets=T,
         old='config.peer_cert_required ? SSL_VERIFY_PEER | SSL_VERIFY_FAIL_IF_NO_PEER_CERT :',
         new='config.peer_cert_required ? SSL_VERIFY_NONE :'),
    dict(id="SSL12-3 the host name is not checked", file=IO, targets=T,
         old='(Ptr{Cvoid}, Ptr{UInt8}, Csize_t), param, namep, 0',
         new='(Ptr{Cvoid}, Ptr{UInt8}, Csize_t), param, C_NULL, 0'),
    dict(id="SSL12-4 a copied context loses close_parent", file=PREDS, targets=T,
         old='new.close_parent = old.close_parent', new='new.close_parent = true'),
    dict(id="SSL12-5 close_parent answers the negation", file=PREDS, targets=T,
         old='PL_unify_bool(ld, arg, conf.close_parent)', new='PL_unify_bool(ld, arg, !conf.close_parent)'),
]
