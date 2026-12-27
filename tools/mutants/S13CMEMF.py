# ORIGINAL: S13CMEMF's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CMEMF.py — the mutation battery of S13CMEMF (library(memory_file): packages/clib/memfile.c, its
# static-extension entry). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cmemf_swipl.jl"]
TARGETS = T
M = "packages/clib/memfile.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="MF-L1 library(memfile) is no static extension", file=L, targets=T,
         old='    ("memfile", install_memfile)', new='    ("memfile_", install_memfile)'),
    dict(id="MF-G1 the gap moves the wrong way", file=M, targets=T,
         old="        if to > m.gap_start ", new="        if to < m.gap_start "),
    dict(id="MF-W1 update mode inserts instead of writing over", file=M, targets=T,
         old="        if m.mode === :update\n", new="        if m.mode === :never\n"),
    dict(id="MF-S1 seek from the end adds the offset", file=M, targets=T,
         old="offset = (m.end_ - m.gap_size) - offset", new="offset = (m.end_ - m.gap_size) + offset"),
    dict(id="MF-C1 a write keeps the cached position", file=M, targets=T,
         old="m.gap_start < m.pcache.byte_count && (m.pcache.valid = 0)",
         new="m.gap_start < 0 && (m.pcache.valid = 0)"),
    dict(id="MF-F1 free_on_close keeps the data", file=M, targets=T,
         old="m.free_on_close && clean_memory_file(m)", new="false && clean_memory_file(m)"),
    dict(id="MF-F2 a freed memory file is still a memory file", file=M, targets=T,
         old="mf.symbol != 0 && return mf", new="return mf"),
    dict(id="MF-N1 a line in a one-byte encoding ends one byte earlier", file=M, targets=T,
         old="MF_TRUE, from + (s - start) + 1, chcount + (s - start) + 1",
         new="MF_TRUE, from + (s - start), chcount + (s - start)"),
    dict(id="MF-N2 line_position accepts the column past the line's end", file=M, targets=T,
         old="(lp < linelen || (lp == linelen && rc == MF_OUTOFRANGE))", new="(lp <= linelen)"),
    dict(id="MF-R1 a cleaned file's data is read", file=M, targets=T,
         old="length(m.data) < m.end_ && throw(", new="false && throw("),
    dict(id="MF-I1 an atom's memory file can be written", file=M, targets=T,
         old='            m.atom != 0 && return memfile_permission_error(\n                ld, "open_memory_file"',
         new='            false && return memfile_permission_error(\n                ld, "open_memory_file"'),
    dict(id="MF-Z1 a UTF-8 size of no bytes reads the dropped data", file=M, targets=T,
         old="(m.gap_start > 0 || m.end_ > gap_end) && _memfile_data", new="_memfile_data"),
    dict(id="MF-A1 a size in the text encoding is no assertion", file=M, targets=T,
         old='UInt32(753), "get_size_mf",', new='UInt32(753), "get_size",'),
]
