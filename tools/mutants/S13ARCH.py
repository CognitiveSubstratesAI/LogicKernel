# ORIGINAL: S13ARCH2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13ARCH.py — the mutation battery of library(archive) (packages/archive/archive4pl.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13arch_swipl.jl"]
W = ["test/library/test_s13arch_wb.jl"]
D = ["test/library/test_s13bdb_swipl.jl", "test/library/test_s13plt_bdb.jl"]
P = ["test/library/test_s13plt_archive.jl"]
TARGETS = T + W + D + P
F = "packages/archive/archive4pl.jl"
B = "packages/bdb/bdb4pl.jl"
N = "packages/clib/nonblockio.jl"

MUTANTS = [
    dict(id="AR-F1 a second filter is accepted on write", file=F, targets=T,
         old="if ar.how == 'w' && (ar.type & FILTER_MASK) != 0", new="if ar.how == 'x' && (ar.type & FILTER_MASK) != 0"),
    dict(id="AR-F2 filter(all) on write names the wrong domain", file=F, targets=T,
         old='PL_domain_error(ld, "write_filter", arg)', new='PL_domain_error(ld, "filter", arg)'),
    dict(id="AR-F3 an unknown filter is a format domain error", file=F, targets=T,
         old='return ar_set_status_error(ar, PL_domain_error(ld, "filter", arg))',
         new='return ar_set_status_error(ar, PL_domain_error(ld, "format", arg))'),
    dict(id="AR-M1 a second format names a filter", file=F, targets=T,
         old='PL_permission_error(ld, "set", "format", arg)', new='PL_permission_error(ld, "set", "filter", arg)'),
    dict(id="AR-M2 format(all) on write names the wrong domain", file=F, targets=T,
         old='PL_domain_error(ld, "write_format", arg)', new='PL_domain_error(ld, "format", arg)'),
    dict(id="AR-M3 an unknown format is a filter domain error", file=F, targets=T,
         old='return ar_set_status_error(ar, PL_domain_error(ld, "format", arg))',
         new='return ar_set_status_error(ar, PL_domain_error(ld, "filter", arg))'),
    dict(id="AR-C1 archive_close ignores the open entry", file=F, targets=T,
         old="if ar.status == AR_OPENED_ENTRY\n        ar.closed_archive = true",
         new="if false\n        ar.closed_archive = true"),
    dict(id="AR-C2 the option close_parent is ignored", file=F, targets=T,
         old="(ar.close_parent = vals[3]::Bool)", new="(ar.close_parent = false)"),
    dict(id="AR-C3 the parent stream is closed without close_parent", file=F, targets=T,
         old="if ar.close_parent && ar.archive != C_NULL", new="if ar.archive != C_NULL"),
    dict(id="AR-T1 a link is a socket", file=F, targets=T,
         old='("link", AE_IFLNK)', new='("link", AE_IFSOCK)'),
    dict(id="AR-T2 a socket is a fifo", file=F, targets=T,
         old='("socket", AE_IFSOCK)', new='("socket", AE_IFIFO)'),
    dict(id="AR-T3 a block device is a character device", file=F, targets=T,
         old='("block_device", AE_IFBLK)', new='("block_device", AE_IFCHR)'),
    dict(id="AR-D1 reading has no filter by default", file=F, targets=T,
         old="(ar.type & FILTER_ALL) == 0 && (ar.type |= FILTER_ALL)", new="nothing"),
    dict(id="AR-D2 FORMAT_ALL holds raw and mtree", file=F, targets=T,
         old="const FORMAT_ALL = FORMAT_MASK & ~(FORMAT_RAW | FORMAT_MTREE)", new="const FORMAT_ALL = FORMAT_MASK"),
    dict(id="AR-D3 reading has no format by default", file=F, targets=T,
         old="(ar.type & FORMAT_MASK) == 0 && (ar.type |= FORMAT_ALL)", new="nothing"),
    dict(id="AR-S1 the byte position stands still when libarchive takes the buffer (KILL: t35; test_archive.pl)", file=F,
         targets=T + ["test/library/test_s13plt_archive.jl"], old="(p.byteno += n)", new="nothing"),
    dict(id="AR-N1 a header is read without a current entry", file=F, targets=T,
         old="if ar.status != AR_NEW_ENTRY\n        ar_set_status_error(",
         new="if false\n        ar_set_status_error("),
    # packages/bdb, the engine of Sclose (S13ARCH of 2026-12-24)
    dict(id="AR-B1 the environment's atom is not noted", file=B, targets=W + D,
         old="    db_env.symbol = symbol\n", new=""),
    dict(id="AR-B2 the database's atom is not noted", file=B, targets=W + D,
         old="    db.symbol = symbol\n", new=""),
    dict(id="AR-B3 a redo gets a second address", file=B, targets=W,
         old="    c.index == 0 || return c.index\n", new=""),
    dict(id="AR-B4 the slot of a finished choice point is kept", file=B, targets=W,
         old="        st.ctxs[c.index] = nothing\n", new=""),
    dict(id="AR-B5 a transaction stack is forgotten", file=B, targets=D + W,
         old="        return get!(Vector{bdb_transaction_rec}, st.transactions, PL_thread_self(ld))\n",
         new="        return Vector{bdb_transaction_rec}()\n"),
    dict(id="AR-S2 Sclose reports in the engine that opened the stream", file="src/pl-thread.jl", targets=W,
         old="_callback_ld_of(ld::PL_local_data{T}) where {T} =\n    _callback_ld(_query_gd(ld), ld)",
         new="_callback_ld_of(ld::PL_local_data{T}) where {T} = ld"),
    # packages/clib/nonblockio.jl, VALID_SOCKET
    dict(id="AR-V1 the errno of a closed socket is not set", file=N, targets=W,
         old="    is_nbio_socket(s) && return true\n    Libc.errno(EINVAL)\n", new="    is_nbio_socket(s) && return true\n"),
    dict(id="AR-V2 a closed socket has flags", file=N, targets=W,
         old="VALID_SOCKET(s) ? (@atomic s.flags) : -1", new="(@atomic s.flags)"),
    dict(id="AR-V3 a closed socket is listened on", file=N, targets=W,
         old="backlog::Int)::Int\n    VALID_SOCKET(s) || return -1\n", new="backlog::Int)::Int\n"),
    dict(id="AR-V4 a closed socket takes an option", file=N, targets=W,
         old="val::Bool)::Int\n    VALID_SOCKET(s) || return -1\n", new="val::Bool)::Int\n"),
    dict(id="AR-V5 a write to a closed socket goes on", file=N, targets=W,
         old="    VALID_SOCKET(s) || return -1\n    done = 0\n", new="    done = 0\n"),
]
