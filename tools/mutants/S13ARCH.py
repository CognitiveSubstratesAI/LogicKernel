# ORIGINAL: S13ARCH2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13ARCH.py — the mutation battery of library(archive) (packages/archive/archive4pl.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13arch_swipl.jl"]
TARGETS = T + ["test/library/test_s13plt_archive.jl"]
F = "packages/archive/archive4pl.jl"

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
    dict(id="AR-S1 the byte position stands still when libarchive takes the buffer (KILL: t31; test_archive.pl)", file=F,
         targets=T + ["test/library/test_s13plt_archive.jl"], old="(p.byteno += n)", new="nothing"),
    dict(id="AR-N1 a header is read without a current entry", file=F, targets=T,
         old="if ar.status != AR_NEW_ENTRY\n        ar_set_status_error(",
         new="if false\n        ar_set_status_error("),
]
