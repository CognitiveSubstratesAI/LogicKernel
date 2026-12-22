# ORIGINAL: MISCGAP1's mutant list — no swipl-devel counterpart.
# tools/mutants/MISCGAP1.py — the mutation battery of MISCGAP1 (pl-write.c: write_wchars, writeBlob, var_name_ptr, mpz_get_str_ex, and their callers
# write_chars, writeMPZ, varName in src/pl-write.jl). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). The format is
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. NOT RUN YET (written edit-only, 2026-12-13): the
# KILL named in each id is the assertion that is DESIGNED to fail.
# Each id names its KILL by test file and testset:
#   TM = test/core_text/test_miscgap1.jl (testsets: "mpz_get_str_ex", "writeMPZ", "write/1 of a big integer", "var_name_ptr", "write_wchars", "writeBlob").
# EQUIVALENT: none declared. NOT MUTATED: the `for` ranges of write_wchars and writeBlob (loop conditions), `varName`'s call of `var_name_ptr` (a fresh variable's cell number
# is the kernel's own and has no oracle value, so no row can tell `var_name_ptr(p)` from another function of `p`; the unit rows of var_name_ptr pin the function itself).
# TARGETS (audit D-0238): write_wchars/write_chars run in every test that writes a truncated text (max_text) or a quoted text through writeText: test_write_swipl.jl,
# test_write_family_swipl.jl; writeMPZ runs in every writer test that writes a big integer (test_wr2_swipl.jl: t4, t5, t64, t65; test_write_swipl.jl; test_write_family_swipl.jl;
# test_write_cells.jl); writeBlob and mpz_get_str_ex's own branches only in TM. Every `old` was counted EXACTLY once in src/pl-write.jl by a python3 -I script (no Julia ran).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
TM = "test/core_text/test_miscgap1.jl"
TWS = "test/core_text/test_write_swipl.jl"
TWF = "test/core_text/test_write_family_swipl.jl"
TW = "test/core_text/test_wr2_swipl.jl"
TWC = "test/core_lang/test_write_cells.jl"
T_MPZ = [TM, TW, TWS, TWF, TWC]
T_CHARS = [TM, TWS, TWF]
TARGETS = [TM, TW, TWS, TWF, TWC]
W = "src/pl-write.jl"
MUTANTS = [
    # ── mpz_get_str_ex (pl-write.c:1765-1776) ──
    dict(id="MG1-M1 the digits take the base the caller passes (KILL TM `mpz_get_str_ex`: `(16, 255)` is `255`, upstream passes 10 whatever `base` says)",
         file=W, targets=[TM],
         old="        return string(mpz; base=10)\n",
         new="        return string(mpz; base=base)\n"),
    dict(id="MG1-M2 every exception is swallowed, not only the out-of-memory error (KILL TM `mpz_get_str_ex`: `@test_throws ErrorException` of the other error)",
         file=W, targets=[TM],
         old="        e isa OutOfMemoryError || rethrow()\n",
         new="        e isa OutOfMemoryError || nothing\n"),
    dict(id="MG1-M3 the caught error answers an empty text, not `nothing` (KILL TM `mpz_get_str_ex`: `=== nothing` of the out-of-memory big integer; `writeMPZ`: rc is false)",
         file=W, targets=[TM],
         old="        e isa OutOfMemoryError || rethrow()\n        return nothing\n",
         new="        e isa OutOfMemoryError || rethrow()\n        return \"\"\n"),
    dict(id="MG1-M4 the out-of-memory error is rethrown too (KILL TM `mpz_get_str_ex`: `=== nothing`, the throw reaches the testset)",
         file=W, targets=[TM],
         old="        e isa OutOfMemoryError || rethrow()\n",
         new="        rethrow()\n"),
    # ── writeMPZ (pl-write.c:1779-1807) ──
    dict(id="MG1-W1 a failed digit string answers true (KILL TM `writeMPZ`: `rc === false` for the out-of-memory big integer)",
         file=W, targets=[TM],
         old="    buf === nothing && return false\n",
         new="    buf === nothing && return true\n"),
    dict(id="MG1-W2 the token's result is inverted (KILL TM `writeMPZ`: `rc === true`; `write/1 of a big integer`, and every test that writes a big integer)",
         file=W, targets=T_MPZ,
         old="    return PutToken(buf, options.out, options.flags, out_var_prefix(options)) != 0\n",
         new="    return PutToken(buf, options.out, options.flags, out_var_prefix(options)) == 0\n"),
    dict(id="MG1-W3 the digits are written in base 16 (KILL TM `write/1 of a big integer`: 2^100 is 1267650600228229401496703205376)",
         file=W, targets=T_MPZ,
         old="    buf = mpz_get_str_ex(10, mpz)\n",
         new="    buf = string(mpz; base=16)\n"),
    # ── var_name_ptr (pl-write.c:205-218) ──
    dict(id="MG1-V1 the cell number is the position, not twice the offset from gBase (KILL TM `var_name_ptr`: `_0`, `_2`, `_98`)",
         file=W, targets=[TM],
         old="    iref = (p - 1) * 2                                      # iref = ((Word)p - (Word)gBase)*2\n",
         new="    iref = p - 1                                            # iref = ((Word)p - (Word)gBase)*2\n"),
    dict(id="MG1-V2 the first cell is numbered from 1 (KILL TM `var_name_ptr`: `var_name_ptr(1) == \"_0\"`)",
         file=W, targets=[TM],
         old="    iref = (p - 1) * 2                                      # iref = ((Word)p - (Word)gBase)*2\n",
         new="    iref = p * 2                                            # iref = ((Word)p - (Word)gBase)*2\n"),
    dict(id="MG1-V3 the name's prefix is doubled (KILL TM `var_name_ptr`; `varName`: `startswith(txt, \"_\")` and the digits after one `_`)",
         file=W, targets=[TM, TWS, TWF],
         old="    return \"_\" * string(iref)\n",
         new="    return \"__\" * string(iref)\n"),
    # ── write_chars / write_wchars (pl-write.c:1152-1180) ──
    dict(id="MG1-C1 write_chars drops its last character (KILL TM `write_wchars`: `write_chars(cs, 6, 3, 0)` is `fgh`; test_write_family_swipl max_text rows)",
         file=W, targets=T_CHARS,
         old="    return write_wchars(cs, from, n, qc, options)\n",
         new="    return write_wchars(cs, from, n - 1, qc, options)\n"),
    dict(id="MG1-C2 write_chars starts one character late (KILL TM `write_wchars`: `write_chars(cs, 6, 3, 0)` is `fgh`)",
         file=W, targets=T_CHARS,
         old="    return write_wchars(cs, from, n, qc, options)\n",
         new="    return write_wchars(cs, from + 1, n, qc, options)\n"),
    dict(id="MG1-C3 write_chars always writes quoted (KILL TM `write_wchars`: the unquoted rows; the quote is escaped in `it's`)",
         file=W, targets=T_CHARS,
         old="    return write_wchars(cs, from, n, qc, options)\n",
         new="    return write_wchars(cs, from, n, Int('\\''), options)\n"),
    dict(id="MG1-C4 the quote test is flipped (KILL TM `write_wchars`: the quoted rows escape `\\n`, the unquoted rows print the text as it is)",
         file=W, targets=T_CHARS,
         old="        if qc != 0\n            putQuoted(Int(cs[i]), qc, options.flags, options.out) < 0 && return false\n",
         new="        if qc == 0\n            putQuoted(Int(cs[i]), qc, options.flags, options.out) < 0 && return false\n"),
    dict(id="MG1-C5 the quoted branch writes with no flags (KILL TM `write_wchars`: `a\\nb\\'c` needs PL_WRT_CHARESCAPES, a raw newline otherwise)",
         file=W, targets=T_CHARS,
         old="            putQuoted(Int(cs[i]), qc, options.flags, options.out) < 0 && return false\n",
         new="            putQuoted(Int(cs[i]), qc, 0, options.out) < 0 && return false\n"),
    dict(id="MG1-C6 the quoted branch's failure test is inverted (KILL TM `write_wchars`: `rc === true` of the quoted rows)",
         file=W, targets=T_CHARS,
         old="            putQuoted(Int(cs[i]), qc, options.flags, options.out) < 0 && return false\n",
         new="            putQuoted(Int(cs[i]), qc, options.flags, options.out) >= 0 && return false\n"),
    dict(id="MG1-C7 the unquoted branch writes the character after the one given (KILL TM `write_wchars`: `abcdefgh` unquoted)",
         file=W, targets=T_CHARS,
         old="            Putc(Int(cs[i]), options.out) || return false\n",
         new="            Putc(Int(cs[i]) + 1, options.out) || return false\n"),
    dict(id="MG1-C8 the unquoted branch gives up when the write succeeds (KILL TM `write_wchars`: `rc === true`, `abcdefgh` is written whole)",
         file=W, targets=T_CHARS,
         old="            Putc(Int(cs[i]), options.out) || return false\n",
         new="            Putc(Int(cs[i]), options.out) && return false\n"),
    # ── writeBlob (pl-write.c:1092-1112) ──
    dict(id="MG1-B1 the NOCOPY test is flipped (KILL TM `writeBlob`: `<#01ab7f00ff>` of an ordinary blob, `<#0x...>` of the NOCOPY one)",
         file=W, targets=[TM],
         old="    if at.type.flags & PL_BLOB_NOCOPY != 0\n",
         new="    if at.type.flags & PL_BLOB_NOCOPY == 0\n"),
    dict(id="MG1-B2 the NOCOPY text carries the handle in decimal (KILL TM `writeBlob`: `<#0x` and the handle in hexadecimal)",
         file=W, targets=[TM],
         old="        return PutString(\"<#0x\" * string(a; base=16) * \">\", options.out)\n",
         new="        return PutString(\"<#0x\" * string(a; base=10) * \">\", options.out)\n"),
    dict(id="MG1-B3 the opening is `<` (KILL TM `writeBlob`: every row starts with `<#`)",
         file=W, targets=[TM],
         old="    PutString(\"<#\", options.out) || return false\n",
         new="    PutString(\"<\", options.out) || return false\n"),
    dict(id="MG1-B4 the high nibble is the shift by three (KILL TM `writeBlob`: `<#01ab7f00ff>`, 0xab is `ab`)",
         file=W, targets=[TM],
         old="        Putc(Int(digits[Int(b >> 4) + 1]), options.out) || return false\n",
         new="        Putc(Int(digits[Int(b >> 3) + 1]), options.out) || return false\n"),
    dict(id="MG1-B5 the low nibble keeps three bits (KILL TM `writeBlob`: 0x7f is `7f`, 0xef is `ef`)",
         file=W, targets=[TM],
         old="        Putc(Int(digits[Int(b & 0x0f) + 1]), options.out) || return false\n",
         new="        Putc(Int(digits[Int(b & 0x07) + 1]), options.out) || return false\n"),
    dict(id="MG1-B6 the low nibble is written first (KILL TM `writeBlob`: `<#0123456789abcdef>`)",
         file=W, targets=[TM],
         old="        Putc(Int(digits[Int(b >> 4) + 1]), options.out) || return false\n        Putc(Int(digits[Int(b & 0x0f) + 1]), options.out) || return false\n",
         new="        Putc(Int(digits[Int(b & 0x0f) + 1]), options.out) || return false\n        Putc(Int(digits[Int(b >> 4) + 1]), options.out) || return false\n"),
    dict(id="MG1-B7 the digits are upper case (KILL TM `writeBlob`: `ab`, `cdef`)",
         file=W, targets=[TM],
         old="    digits = \"0123456789abcdef\"\n",
         new="    digits = \"0123456789ABCDEF\"\n"),
    dict(id="MG1-B8 the closing is `<` (KILL TM `writeBlob`: every row ends with `>`)",
         file=W, targets=[TM],
         old="    return PutString(\">\", options.out)\n",
         new="    return PutString(\"<\", options.out)\n"),
    dict(id="MG1-B9 the opening failure is ignored (KILL TM `writeBlob`: none — a memory stream does not fail)",
         file=W, targets=[TM],
         equivalent="a write to the memory stream the tests use never fails (src/os/pl-stream.jl `Sopenmem` buffer grows), and `PutString` answers false only when `Sputcode` answers EOF (src/pl-write.jl:545-550); the `|| return false` of the opening is reached by no stream in this tree",
         old="    PutString(\"<#\", options.out) || return false\n",
         new="    PutString(\"<#\", options.out)\n"),
]
