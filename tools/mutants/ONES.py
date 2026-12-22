# ORIGINAL: ONES's mutant list — no swipl-devel counterpart.
# tools/mutants/ONES.py — the mutation battery of ONES (class A, the ten functions of pieces 1 and 2): swap_bytes (src/pl-hash.jl),
# sort_r_arg_swap (src/pl-rsort.jl), revert_string! (src/os/pl-fmt.jl), acquire_undo_blob (src/pl-undo.jl), tputc (src/pl-term.jl),
# setGITVersion (src/pl-version.jl), cmp_file (src/defatom.jl), block_index (src/pl-idgset.jl), name_too_long (src/os/pl-files.jl)
# and newOperatorTable (src/pl-op.jl). The format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `equivalent` and `targets`.
# TARGETS (D-0238): the new rows (test_ones_rows.jl) and every file that runs the mutated code: the IDG set files (block_index), the
# flag rows (setGITVersion: version_git), file_name_extension/3 (name_too_long) and format/2 (revert_string!).
# Each `old` was counted by a python scan of this tree (once per file). Written BEFORE `tools/warm.sh fmt` ran on the tree: re-check
# after it. No mutant here can run for ever: a mutation of `_fgets1024`'s end test is left out for that reason.
ON = ["test/core_lang/test_ones_rows.jl"]
IDG = [
    "test/core_lang/test_tabling_idg_sets_upstream_swipl.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_tb6rows_swipl.jl",
    "test/core_lang/test_tabling_abolish_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
]
FLAG = ["test/core_lang/test_debug_flag_swipl.jl"]
FNE = ["test/files/test_lb2b_swipl.jl"]
FMT = ["test/core_lang/test_format_swipl.jl"]
TARGETS = ON + IDG + FLAG + FNE + FMT                   # the baseline's targets (mutate_ci.py plan reads TARGETS)

HASH = "src/pl-hash.jl"
RSORT = "src/pl-rsort.jl"
FMTJ = "src/os/pl-fmt.jl"
UNDO = "src/pl-undo.jl"
TERM = "src/pl-term.jl"
VER = "src/pl-version.jl"
DEF = "src/defatom.jl"
IDGJ = "src/pl-idgset.jl"
FILES = "src/os/pl-files.jl"
OP = "src/pl-op.jl"

MUTANTS = [
    # ---- pl-hash.c swap_bytes
    dict(id="ONES-1 swap_bytes reads the bytes in the reverse order", file=HASH, targets=ON,
         old="UInt32(c[1]) | UInt32(c[2]) << 8 | UInt32(c[3]) << 16 | UInt32(c[4]) << 24",
         new="UInt32(c[4]) | UInt32(c[3]) << 8 | UInt32(c[2]) << 16 | UInt32(c[1]) << 24"),
    dict(id="ONES-2 swap_bytes answers the unsigned word masked to 31 bits (no C int sign)", file=HASH, targets=ON,
         old="    return reinterpret(Int32, r)\nend\n",
         new="    return Int32(r & 0x7fffffff)\nend\n"),
    # ---- pl-rsort.c sort_r_arg_swap
    dict(id="ONES-3 sort_r_arg_swap swaps the two elements", file=RSORT, targets=ON,
         old="return s.compar(aa, bb, s.arg)", new="return s.compar(bb, aa, s.arg)"),
    dict(id="ONES-4 sort_r_arg_swap passes the context first", file=RSORT, targets=ON,
         old="return s.compar(aa, bb, s.arg)", new="return s.compar(s.arg, aa, bb)"),
    # ---- os/pl-fmt.c revert_string
    dict(id="ONES-5 revert_string! stops one swap early", file=FMTJ, targets=ON + FMT,
         old="    while e > i                                 # for(; e>s; s++,e--)",
         new="    while e > i + 1                             # for(; e>s; s++,e--)"),
    dict(id="ONES-6 revert_string! also swaps the middle with itself", file=FMTJ, targets=ON + FMT,
         old="    while e > i                                 # for(; e>s; s++,e--)",
         new="    while e >= i                                # for(; e>s; s++,e--)",
         equivalent="src/os/pl-fmt.jl revert_string!: with e == i the body swaps s[e] with s[i], the same byte, then i and e cross and "
                    "the loop ends: the buffer is the same as with the strict `e > i`"),
    dict(id="ONES-7 revert_string! reverses one byte short of len", file=FMTJ, targets=ON + FMT,
         old="    e = len                                     # char *e = &s[len-1]",
         new="    e = len - 1                                 # char *e = &s[len-1]"),
    dict(id="ONES-8 revert_string! moves its end by two", file=FMTJ, targets=ON + FMT,
         old="        i += 1\n        e -= 1\n    end\n    return nothing\nend\n",
         new="        i += 1\n        e -= 2\n    end\n    return nothing\nend\n"),
    # ---- pl-undo.c acquire_undo_blob
    dict(id="ONES-9 acquire_undo_blob answers its argument", file=UNDO, targets=ON,
         old="function acquire_undo_blob(aref::UInt64)::Nothing\n    return nothing\nend",
         new="function acquire_undo_blob(aref::UInt64)::Union{Nothing, UInt64}\n    return aref\nend"),
    # ---- pl-term.c tputc
    dict(id="ONES-10 tputc writes to user_error", file=TERM, targets=ON,
         old="    s = Suser_output(ld)\n    s === nothing && return -1\n    return Sputc(chr, s)\n",
         new="    s = Suser_error(ld)\n    s === nothing && return -1\n    return Sputc(chr, s)\n"),
    dict(id="ONES-11 tputc writes the next byte", file=TERM, targets=ON,
         old="    s = Suser_output(ld)\n    s === nothing && return -1\n    return Sputc(chr, s)\n",
         new="    s = Suser_output(ld)\n    s === nothing && return -1\n    return Sputc(chr + 1, s)\n"),
    dict(id="ONES-12 tputc answers the byte without writing it", file=TERM, targets=ON,
         old="    s = Suser_output(ld)\n    s === nothing && return -1\n    return Sputc(chr, s)\n",
         new="    s = Suser_output(ld)\n    s === nothing && return -1\n    return chr\n"),
    # ---- pl-version.c setGITVersion
    dict(id="ONES-13 setGITVersion leaves the flag writable", file=VER, targets=ON + FLAG,
         old='setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, GIT_VERSION)',
         new='setPrologFlag(gd, "version_git", FT_ATOM, GIT_VERSION)'),
    dict(id="ONES-14 setGITVersion sets another flag name", file=VER, targets=ON + FLAG,
         old='setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, GIT_VERSION)',
         new='setPrologFlag(gd, "version_gi", FT_ATOM | FF_READONLY, GIT_VERSION)'),
    dict(id="ONES-15 setGITVersion sets another value", file=VER, targets=ON + FLAG,
         old='setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, GIT_VERSION)',
         new='setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, "")'),
    dict(id="ONES-16 setGITVersion sets nothing", file=VER, targets=ON + FLAG,
         old='    setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, GIT_VERSION)    # PL_set_prolog_flag',
         new='    # PL_set_prolog_flag'),
    # ---- defatom.c cmp_file (with _fgets1024 and _cstring)
    dict(id="ONES-17 _fgets1024 reads a buffer of 1024 bytes", file=DEF, targets=ON,
         old="while length(line) < 1023 && !eof(io)", new="while length(line) < 1024 && !eof(io)"),
    dict(id="ONES-18 _fgets1024 reads 1022 bytes", file=DEF, targets=ON,
         old="while length(line) < 1023 && !eof(io)", new="while length(line) < 1022 && !eof(io)"),
    dict(id="ONES-19 _fgets1024 does not stop at a newline", file=DEF, targets=ON,
         old="        c == UInt8('\\n') && break\n", new="        false && break\n"),
    dict(id="ONES-20 _cstring keeps the NUL", file=DEF, targets=ON,
         old="return n === nothing ? line : line[1:(n - 1)]", new="return n === nothing ? line : line[1:n]"),
    dict(id="ONES-21 _cstring does not stop at a NUL", file=DEF, targets=ON,
         old="return n === nothing ? line : line[1:(n - 1)]", new="return line"),
    dict(id="ONES-22 cmp_file takes equal lines for different", file=DEF, targets=ON,
         old="_cstring(l1) != _cstring(l2)", new="_cstring(l1) == _cstring(l2)"),
    dict(id="ONES-23 cmp_file does not look for a longer `to`", file=DEF, targets=ON,
         old="if same && _fgets1024(f2) === nothing", new="if same"),
    dict(id="ONES-24 cmp_file answers 1 for equal files", file=DEF, targets=ON,
         old="            rc = 0\n", new="            rc = 1\n"),
    dict(id="ONES-25 cmp_file answers 0 for a file that cannot be opened", file=DEF, targets=ON,
         old="    rc = -1\n", new="    rc = 0\n"),
    # ---- pl-idgset.c block_index (index_insert and find_pos go through it)
    dict(id="ONES-26 block_index answers a copy of the index", file=IDGJ, targets=ON,
         old="    return b.index                                      # (uint32_t*)",
         new="    return copy(b.index)                                # (uint32_t*)"),
    dict(id="ONES-27 index_insert writes to an index of its own", file=IDGJ, targets=ON + IDG,
         old="    idx = block_index(b)                                # uint32_t *idx = block_index(b)",
         new="    idx = zeros(UInt32, length(b.index))                # uint32_t *idx = block_index(b)"),
    dict(id="ONES-28 find_pos reads an empty index", file=IDGJ, targets=ON + IDG,
         old="        idx = block_index(b)                            # const uint32_t *idx = block_index(b)",
         new="        idx = zeros(UInt32, length(b.index))            # const uint32_t *idx = block_index(b)"),
    # ---- os/pl-files.c name_too_long
    dict(id="ONES-29 name_too_long raises another formal", file=FILES, targets=ON + FNE,
         old="return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))",
         new="return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_len))"),
    dict(id="ONES-30 name_too_long answers true", file=FILES, targets=ON + FNE,
         old="return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))",
         new="return !PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))"),
    dict(id="ONES-31 file_name_extension/3 answers true after the error", file=FILES, targets=ON + FNE,
         old="return name_too_long(ld) ? FTRUE : FFALSE", new="return name_too_long(ld) ? FFALSE : FTRUE"),
    # ---- pl-op.c newOperatorTable
    dict(id="ONES-32 newOperatorTable makes a table with an entry", file=OP, targets=ON,
         old="    sizehint!(t, size)\n",
         new="    sizehint!(t, size)\n    t[UInt64(0)] = (mk_sym(T, :x), (0x00, 0x00, 0x00), (Int16(0), Int16(0), Int16(0)))\n"),
    dict(id="ONES-33 newOperatorTable does not size the table", file=OP, targets=ON,
         old="    sizehint!(t, size)\n", new="",
         equivalent="src/pl-op.jl newOperatorTable: `sizehint!` only reserves room (a performance hint); the table's content and "
                    "behaviour are the same without it"),
]
