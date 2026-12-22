# ORIGINAL: SMALLGAP4's mutant list — no swipl-devel counterpart.
# tools/mutants/SMALLGAP4.py — the mutation battery of SMALLGAP4 (pl-util.c string_summary and text_summary's quoting argument, src/pl-modul.jl;
# os/pl-files.c PL_get_file_nameW, src/os/pl-files.jl; swipl-devel 18168e62). The format is tools/mutate_drive.py's: `id`, `file`, `old` (must
# occur EXACTLY once in `file`; each `old` below was counted with python3 -I on this tree), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): the new rows (test_smallgap4.jl), test_util_predicate_name.jl (calls `_text_summary` through `atom_summary`: its cut rows kill
# the rows of the unquoted path) and test_open_close_swipl.jl (the file-name tests of PL_get_file_name, the function PL_get_file_nameW wraps; it
# does NOT call PL_get_file_nameW itself, so the PL_get_file_nameW rows run test_smallgap4.jl only: the one file that reaches that code).
# No loop condition is mutated (`while i <= length(bytes)`, `while i < n`) and no `maxlen = typemax(Int)` (a second trap would not end).
# Written WITHOUT running Julia: the verdicts are for the battery.
TG = ["test/files/test_smallgap4.jl"]
TU = ["test/core_lang/test_util_predicate_name.jl"]
TO = ["test/files/test_open_close_swipl.jl"]
TARGETS = TG + TU + TO
M = "src/pl-modul.jl"
F = "src/os/pl-files.jl"
SHORTCUT = "if n < maxlen && q === nothing && all(c -> UInt32(c) < 0x80, chars)"

MUTANTS = [
    # ---- _text_summary: the quoting argument q (pl-util.c:63)
    dict(id="SG4-T1 the as-it-is shortcut ignores q", file=M, targets=TG + TU,
         old=SHORTCUT, new="if n < maxlen && all(c -> UInt32(c) < 0x80, chars)"),
    dict(id="SG4-T2 the shortcut is taken only when q is given", file=M, targets=TG + TU,
         old=SHORTCUT, new="if n < maxlen && q !== nothing && all(c -> UInt32(c) < 0x80, chars)"),
    dict(id="SG4-T3 the shortcut takes a text of length maxlen", file=M, targets=TG + TU,
         old=SHORTCUT, new="if n <= maxlen && q === nothing && all(c -> UInt32(c) < 0x80, chars)"),
    dict(id="SG4-T4 a Latin-1 non-ASCII text takes the shortcut", file=M, targets=TG + TU,
         old="UInt32(c) < 0x80, chars)", new="UInt32(c) < 0x100, chars)"),
    dict(id="SG4-T5 no ASCII test for the shortcut", file=M, targets=TG + TU,
         old="n < maxlen && q === nothing && all(c -> UInt32(c) < 0x80, chars)", new="n < maxlen && q === nothing"),
    dict(id="SG4-T6 maxlen -= 1 for q", file=M, targets=TG,
         old="maxlen -= 2                                     # if ( q )", new="maxlen -= 1                                     # if ( q )"),
    dict(id="SG4-T7 maxlen -= 3 for q", file=M, targets=TG,
         old="maxlen -= 2                                     # if ( q )", new="maxlen -= 3                                     # if ( q )"),
    dict(id="SG4-T8 maxlen is not reduced for q", file=M, targets=TG,
         old="maxlen -= 2                                     # if ( q )", new="maxlen -= 0                                     # if ( q )"),
    dict(id="SG4-T9 no opening q", file=M, targets=TG,
         old="print(io, q)                                    #            addBuffer(b, q, char); }",
         new="nothing                                            #            addBuffer(b, q, char); }"),
    dict(id="SG4-T10 the closing q only without q (prints `nothing`)", file=M, targets=TG + TU,
         old="q === nothing || print(io, q)", new="q === nothing && print(io, q)"),
    dict(id="SG4-T11 no closing q", file=M, targets=TG,
         old="q === nothing || print(io, q)", new="q === nothing || nothing"),
    dict(id="SG4-T12 the trap one index later", file=M, targets=TG + TU,
         old="if i == maxlen - 6", new="if i == maxlen - 5"),
    dict(id="SG4-T13 the trap one index earlier", file=M, targets=TG + TU,
         old="if i == maxlen - 6", new="if i == maxlen - 7"),
    dict(id="SG4-T14 the dots are two", file=M, targets=TG + TU,
         old='print(io, "...")', new='print(io, "..")'),
    dict(id="SG4-T15 the tail keeps four characters", file=M, targets=TG + TU,
         old="i = n - 4", new="i = n - 5"),
    dict(id="SG4-T16 the tail keeps two characters", file=M, targets=TG + TU,
         old="i = n - 4", new="i = n - 3"),
    # ---- string_summary (pl-util.c:120)
    dict(id="SG4-S1 no string test: every term is summarised", file=M, targets=TG,
         old="isString(str) || return nothing", new="isString(str) || nothing"),
    dict(id="SG4-S2 only a non-string is summarised", file=M, targets=TG,
         old="isString(str) || return nothing", new="!isString(str) || return nothing"),
    dict(id="SG4-S3 a non-string gives the empty string", file=M, targets=TG,
         old="isString(str) || return nothing", new='isString(str) || return ""'),
    dict(id="SG4-S4 the quote is the single quote", file=M, targets=TG,
         old="_text_summary(string_value(str), maxlen, '\"')", new="_text_summary(string_value(str), maxlen, '\\'')"),
    dict(id="SG4-S5 no quote", file=M, targets=TG,
         old="_text_summary(string_value(str), maxlen, '\"')", new="_text_summary(string_value(str), maxlen)"),
    dict(id="SG4-S6 maxlen one less", file=M, targets=TG,
         old="_text_summary(string_value(str), maxlen, '\"')", new="_text_summary(string_value(str), maxlen - 1, '\"')"),
    dict(id="SG4-S7 maxlen two more", file=M, targets=TG,
         old="_text_summary(string_value(str), maxlen, '\"')", new="_text_summary(string_value(str), maxlen + 2, '\"')"),
    # ---- PL_get_file_nameW (os/pl-files.c:560)
    dict(id="SG4-W1 the error of get_file_name is not passed on", file=F, targets=TG,
         old="    name === nothing && return nothing\n    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))\n    bytes = codeunits(name)",
         new="    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))\n    bytes = codeunits(name)"),
    dict(id="SG4-W2 the error gives an empty buffer", file=F, targets=TG,
         old="    name === nothing && return nothing\n    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))\n    bytes = codeunits(name)",
         new="    name === nothing && return Cwchar_t[0]\n    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))\n    bytes = codeunits(name)"),
    dict(id="SG4-W3 the flags are not passed to get_file_name", file=F, targets=TG,
         old="name = get_file_name(ld, n, flags)                  # get_file_name(.., flags|REP_UTF8)",
         new="name = get_file_name(ld, n, 0)                      # get_file_name(.., flags|REP_UTF8)"),
    dict(id="SG4-W4 PL_FILE_OSPATH is not applied", file=F, targets=TG,
         old="    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))\n    bytes = codeunits(name)",
         new="    bytes = codeunits(name)",
         equivalent="src/os/pl-files.jl:307 `OsPath` is the identity on Unix (src/os/pl-os.jl:201 `OsPath(p::String)::String = p`): applying it or not "
                    "gives the same name, and no flag test can see the difference on this platform"),
    dict(id="SG4-W5 the first byte is skipped", file=F, targets=TG,
         old="    i = 1\n    while i <= length(bytes)", new="    i = 2\n    while i <= length(bytes)"),
    dict(id="SG4-W6 the code point is cut to one byte", file=F, targets=TG,
         old="push!(b, Cwchar_t(chr))", new="push!(b, Cwchar_t(chr & 0xff))"),
    dict(id="SG4-W7 a byte, not a code point", file=F, targets=TG,
         old="push!(b, Cwchar_t(chr))", new="push!(b, Cwchar_t(bytes[i - 1]))"),
    dict(id="SG4-W8 no terminating NUL", file=F, targets=TG,
         old="push!(b, Cwchar_t(0))", new="nothing"),
    dict(id="SG4-W9 the NUL is a one", file=F, targets=TG,
         old="push!(b, Cwchar_t(0))", new="push!(b, Cwchar_t(1))"),
    dict(id="SG4-W10 the buffer starts with a NUL", file=F, targets=TG,
         old="b = Cwchar_t[]                                      # b = findBuffer(BUF_STACK)",
         new="b = Cwchar_t[0]                                     # b = findBuffer(BUF_STACK)"),
    dict(id="SG4-W11 the buffer without its last wide character", file=F, targets=TG,
         old="    return b\nend\n\n# PORT: pl-files.c RemoveFile", new="    return b[1:end-1]\nend\n\n# PORT: pl-files.c RemoveFile"),
]
