# ORIGINAL: CLAPROC2's mutant list — no swipl-devel counterpart.
# tools/mutants/CLAPROC2.py — the mutation battery of `set_max_len` (src/pl-trace.jl, pl-trace.c:893), the one function CLAPROC2 ports.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as CLAPRIMS.py):
# `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Killed by test/core_lang/test_set_max_len.jl
# (testsets named in each id's KILL). Verdicts: written by the battery, not yet run. The `old` strings are code-only substrings (no
# trailing comment), each counted once in src/pl-trace.jl by a text search (no Julia was run by the coding agent).
# NOT LISTED (with its reason):
#   * `i[] = len % Cint` -> `Cint(len)`: the same value for every length a string can have here (they differ only above typemax(Cint)
#     bytes, which no test and no caller builds): EQUIVALENT by the code's own contract.
#   * the return `nothing` of the function: C's `void`; the test checks it, but a mutant of it is a change of the Julia signature, not of the port.
# TARGETS (audit D-0238): the only test file that calls `set_max_len` (`git grep -l set_max_len test` = this file and the static-analysis
# manifest, which only names the function; its C caller `helpTrace` is not ported).
TARGETS = ["test/core_lang/test_set_max_len.jl"]
P = "src/pl-trace.jl"
MUTANTS = [
    dict(id="CLAPROC2-S1 set_max_len replaces the width when the string is as long (>= for >) (KILL `grows, never shrinks` equal row)",
         file=P, targets=TARGETS,
         old="if len > reinterpret(UInt, Int(i[]))",
         new="if len >= reinterpret(UInt, Int(i[]))"),
    dict(id="CLAPROC2-S2 set_max_len keeps the SHORTER width (< for >) (KILL `grows, never shrinks`, helpTrace's four widths)",
         file=P, targets=TARGETS,
         old="if len > reinterpret(UInt, Int(i[]))",
         new="if len < reinterpret(UInt, Int(i[]))"),
    dict(id="CLAPROC2-S3 set_max_len compares signed: a negative width is replaced (KILL `size_t > int: a negative width is huge`)",
         file=P, targets=TARGETS,
         old="if len > reinterpret(UInt, Int(i[]))",
         new="if Int(len) > Int(i[])"),
    dict(id="CLAPROC2-S4 set_max_len stores one more than the length (KILL `grows, never shrinks`, helpTrace's four widths)",
         file=P, targets=TARGETS,
         old="i[] = len % Cint",
         new="i[] = (len + 1) % Cint"),
    dict(id="CLAPROC2-S5 set_max_len never stores (KILL `grows, never shrinks`, the Ref row)",
         file=P, targets=TARGETS,
         old="i[] = len % Cint",
         new="i[] = i[]"),
    dict(id="CLAPROC2-S6 set_max_len takes the string's length without the NUL cut (KILL `strlen's length` NUL rows)",
         file=P, targets=TARGETS,
         old="len = UInt(nul === nothing ? length(bytes) : nul - 1)",
         new="len = UInt(length(bytes))"),
    dict(id="CLAPROC2-S7 set_max_len cuts one byte too many at the NUL (KILL `strlen's length` NUL rows)",
         file=P, targets=TARGETS,
         old="len = UInt(nul === nothing ? length(bytes) : nul - 1)",
         new="len = UInt(nul === nothing ? length(bytes) : nul)"),
    dict(id="CLAPROC2-S8 set_max_len counts characters, not bytes (KILL `strlen's length` multi-byte rows)",
         file=P, targets=TARGETS,
         old="len = UInt(nul === nothing ? length(bytes) : nul - 1)",
         new="len = UInt(nul === nothing ? length(s) : nul - 1)"),
    dict(id="CLAPROC2-S9 set_max_len looks for a space instead of the NUL (KILL `strlen's length`, helpTrace's four widths)",
         file=P, targets=TARGETS,
         old="bytes = codeunits(s)\n    nul = findfirst(==(0x00), bytes)",
         new="bytes = codeunits(s)\n    nul = findfirst(==(0x20), bytes)"),
]
