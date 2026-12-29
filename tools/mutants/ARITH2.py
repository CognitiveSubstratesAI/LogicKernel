# ORIGINAL: ARITH2's mutant list — no swipl-devel counterpart.
# tools/mutants/ARITH2.py — the mutation battery of what ARITH2 ported: pl-arith.c nan15, pushForMark/popForMark (arith_pushForMark,
# arith_popForMark, and their use in evalExpression_cells: src/pl-arith.jl), pl-gmp.c mpz_wsize, load_mpz_size, mp_on_stack, strnlen
# (src/pl-gmp.jl). Format: tools/mutate_drive.py's (as FILE2.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the testset that kills it (KILL). Verdicts: written
# by the battery, not yet run. The `old` strings are code-only substrings (a comment tail is included only to make a line unique).
# TARGETS (audit D-0238): every test file that exercises the mutated code.
#   * arith_pushForMark / arith_popForMark are called by evalExpression_cells (the walk behind is/2 and the comparisons): all five files; the
#     compound-through-reference and reference-leaf paths are the `refs` row of test_arith_cells.jl (a reference chain A = B, B = C, C = 2 and
#     a bound compound D = A*C reached through a reference cell), whose stacks-empty white-box also kills the error-path rows (E8, E9).
#   * nan15 has no caller in src/ (`const_nan` is a constant that test_read_swipl.jl compares with what str_number reads for 1.5NaN): the new
#     test file and test_read_swipl.jl.
#   * mpz_wsize, load_mpz_size, mp_on_stack, strnlen have no
#     caller in src/: the new gmp test file only.
# NO MUTANT for __GSHandlerCheck (a stub with no behaviour: `nothing`, nothing to change; its test row is `=== nothing`, the signature's
# `::Nothing` is the rest) and none for the `@assert false` fall-through of nan15 (reached only when 1.5NaN does not parse).
# TEST ROW ADDED for the list: test_arith2_gmp_atom.jl `strnlen` now has a row with no NUL at all (`UInt8[0x61,0x62,0x63], 10 == 3`), which
# kills S2 (`i < length(s)`): the earlier rows all end in a NUL, so the vector's end was never what stopped the loop.
# EQUIVALENT: ARITH2-W3 (the word rounding is the identity on a size that is always a whole number of 8-byte limbs).
NEW1 = "test/core_lang/test_arith2_port.jl"
NEW2 = "test/core_lang/test_arith2_gmp_atom.jl"
CELLS = "test/core_lang/test_arith_cells.jl"
SWIPL = "test/core_lang/test_arith_swipl.jl"
READ = "test/core_lang/test_read_swipl.jl"
TARGETS = [NEW1, NEW2, CELLS, SWIPL, READ]
A = "src/pl-arith.jl"
G = "src/pl-gmp.jl"
MUTANTS = [
    # --- nan15 -------------------------------------------------------------------------------------------------------------------
    dict(id="ARITH2-N1 nan15 reads 1.5Inf (KILL `nan15 = const_nan, bit for bit`: the isnan assertion)",
         file=A, targets=[NEW1, READ],
         old="b = Vector{UInt8}(codeunits(\"1.5NaN\\0\"))",
         new="b = Vector{UInt8}(codeunits(\"1.5Inf\\0\"))"),
    dict(id="ARITH2-N2 nan15 returns the negated NaN (KILL `nan15 = const_nan, bit for bit`, the sign bit)",
         file=A, targets=[NEW1, READ],
         old="        @assert isnan(n.f)\n        return n.f\n",
         new="        @assert isnan(n.f)\n        return -n.f\n"),
    dict(id="ARITH2-N3 nan15 takes the failure branch when str_number succeeds (KILL `nan15 = const_nan, bit for bit`, the assertion)",
         file=A, targets=[NEW1, READ],
         old="    if rc == NUM_OK\n        @assert isnan(n.f)",
         new="    if rc != NUM_OK\n        @assert isnan(n.f)"),
    # --- arith_pushForMark / arith_popForMark ---------------------------------------------------------------------------------------
    dict(id="ARITH2-P1 arith_pushForMark always sets the reference flag (KILL `pushForMark / popForMark`, the (1, false) pair and the word)",
         file=A, targets=TARGETS,
         old="    push!(stack, (p << 1) | Int(wr))                        # ptr2word(p)|wr",
         new="    push!(stack, (p << 1) | 1)                              # ptr2word(p)|wr"),
    dict(id="ARITH2-P2 arith_pushForMark drops the reference flag (KILL `pushForMark / popForMark`, the (2, true) pair and the word)",
         file=A, targets=TARGETS,
         old="    push!(stack, (p << 1) | Int(wr))                        # ptr2word(p)|wr",
         new="    push!(stack, p << 1)                                    # ptr2word(p)|wr"),
    dict(id="ARITH2-P3 arith_pushForMark answers false (KILL `pushForMark / popForMark`, the @test of every push)",
         file=A, targets=TARGETS,
         old="    push!(stack, (p << 1) | Int(wr))                        # ptr2word(p)|wr\n    return true",
         new="    push!(stack, (p << 1) | Int(wr))                        # ptr2word(p)|wr\n    return false"),
    dict(id="ARITH2-Q1 arith_popForMark inverts the reference flag (KILL `pushForMark / popForMark`, the pairs)",
         file=A, targets=TARGETS,
         old="    return (w >> 1, (w & 1) != 0)",
         new="    return (w >> 1, (w & 1) == 0)"),
    dict(id="ARITH2-Q2 arith_popForMark shifts the location by two (KILL `pushForMark / popForMark`, the pairs)",
         file=A, targets=TARGETS,
         old="    return (w >> 1, (w & 1) != 0)",
         new="    return (w >> 2, (w & 1) != 0)"),
    # --- their use in evalExpression_cells (KILL: the `refs` row of test_arith_cells.jl / test_arith_swipl.jl) ---------------------------
    dict(id="ARITH2-E1 the walk does not push a reference cell (KILL test_arith_cells `refs`: the pop after the leaf finds the wrong entry)",
         file=A, targets=TARGETS,
         old="        arith_pushForMark(stack, p, walk_ref)               # pushForMark(&term_stack, p, walk_ref)\n        walk_ref = true",
         new="        walk_ref = true"),
    dict(id="ARITH2-E2 the walk pushes a compound with the reference flag false (KILL test_arith_cells `refs`: D reached through a reference)",
         file=A, targets=TARGETS,
         old="            arith_pushForMark(stack, p, walk_ref)           # pushForMark(&term_stack, p, walk_ref)\n            pushed += 1",
         new="            arith_pushForMark(stack, p, false)              # pushForMark(&term_stack, p, walk_ref)\n            pushed += 1"),
    dict(id="ARITH2-E3 a leaf reached through a reference leaves its entry on the stack (KILL test_arith_cells `refs`: A = B, B = C, C = 2)",
         file=A, targets=TARGETS,
         old="    if walk_ref                                             # popForMark(&term_stack, &p, &walk_ref)\n        p, walk_ref = arith_popForMark(stack)\n    end\n    cpNumber(",
         new="    cpNumber("),
    dict(id="ARITH2-E4 after a function is applied the pop forgets the reference flag (KILL test_arith_cells `refs`, the walk after a reference compound)",
         file=A, targets=TARGETS,
         old="    p, walk_ref = arith_popForMark(stack)                   # popForMark(&term_stack, &p, &walk_ref)\n    if p == start",
         new="    p, _ = arith_popForMark(stack)                          # popForMark(&term_stack, &p, &walk_ref)\n    if p == start"),
    dict(id="ARITH2-E5 entering a compound keeps the reference flag of the compound's own cell (KILL test_arith_cells `refs`: A*C inside D)",
         file=A, targets=TARGETS,
         old="            walk_ref = false\n            n = n_tmp\n            @goto read_p",
         new="            n = n_tmp\n            @goto read_p"),
    dict(id="ARITH2-E6 an error leaves the term stack as it found it (KILL test_arith_cells `white-box`: isempty(ld.arith_cells) after `1 + foo(_)`)",
         file=A, targets=TARGETS,
         old="    resize!(stack, sbase)                                   # clearSegStack(&term_stack)\n",
         new=""),
    dict(id="ARITH2-E7 an error leaves arith_top where the evaluation put it (KILL test_arith_cells `white-box`: ld.arith_top == 0 after the error)",
         file=A, targets=TARGETS,
         old="    ld.arith_top = mark                                     # popSegStack(&arg_stack, …)\n",
         new=""),
    # --- mpz_wsize ---------------------------------------------------------------------------------------------------------------------
    dict(id="ARITH2-W1 mpz_wsize keeps the sign of _mp_size (KILL `mpz_wsize`: BigInt(-1), -(2^64))",
         file=G, targets=[NEW2],
         old="sizeof(Base.GMP.Limb) * abs(Int(mpz.size))",
         new="sizeof(Base.GMP.Limb) * Int(mpz.size)"),
    dict(id="ARITH2-W2 mpz_wsize rounds up one word too many (KILL `mpz_wsize`: 1 limb is 1 word)",
         file=G, targets=[NEW2],
         old="wsz = (size + sizeof(UInt64) - 1) ÷ sizeof(UInt64)",
         new="wsz = (size + sizeof(UInt64)) ÷ sizeof(UInt64)"),
    dict(id="ARITH2-W3 mpz_wsize does not round up (EQUIVALENT: the byte size is a whole number of 8-byte limbs, so the rounding is the identity)",
         file=G, targets=[NEW2],
         old="wsz = (size + sizeof(UInt64) - 1) ÷ sizeof(UInt64)",
         new="wsz = size ÷ sizeof(UInt64)",
         equivalent="src/pl-gmp.jl:149-150 - size is sizeof(Limb) * |_mp_size| = 8 * |_mp_size| on this 64-bit build, a multiple of sizeof(UInt64) = 8, so (size + 7) / 8 == size / 8"),
    dict(id="ARITH2-W4 mpz_wsize answers (bytes, words) (KILL `mpz_wsize`: (2, 16) vs (16, 2))",
         file=G, targets=[NEW2],
         old="    return (wsz, size)",
         new="    return (size, wsz)"),
    # --- load_mpz_size -----------------------------------------------------------------------------------------------------------------
    dict(id="ARITH2-L1 load_mpz_size shifts the first byte by 16 (KILL `load_mpz_size`: 0x01020304, 0x80000000, 0x7fffffff)",
         file=G, targets=[NEW2],
         old="usize |= UInt32(data[pos]) << 24",
         new="usize |= UInt32(data[pos]) << 16"),
    dict(id="ARITH2-L2 load_mpz_size reads the size unsigned (KILL `load_mpz_size`: 0xfffffffb is -5, 0x80000000 is -2147483648)",
         file=G, targets=[NEW2],
         old="return (Int(reinterpret(Int32, usize)), pos + 4)",
         new="return (Int(usize), pos + 4)"),
    dict(id="ARITH2-L3 load_mpz_size answers the index of the last size byte (KILL `load_mpz_size`: the second component, 5 and 7)",
         file=G, targets=[NEW2],
         old="return (Int(reinterpret(Int32, usize)), pos + 4)",
         new="return (Int(reinterpret(Int32, usize)), pos + 3)"),
    # --- mp_on_stack -------------------------------------------------------------------------------------------------------------------
    dict(id="ARITH2-M1 mp_on_stack accepts the buffer's own start (KILL `mp_on_stack`: (1024, 1) === nothing)",
         file=G, targets=[NEW2],
         old="    if ptr > 1 && ptr <= n",
         new="    if ptr >= 1 && ptr <= n"),
    dict(id="ARITH2-M2 mp_on_stack refuses the last unit (KILL `mp_on_stack`: (1024, 1024) == 1023)",
         file=G, targets=[NEW2],
         old="    if ptr > 1 && ptr <= n",
         new="    if ptr > 1 && ptr < n"),
    dict(id="ARITH2-M3 mp_on_stack answers the unit itself, not the one before (KILL `mp_on_stack`: (1024, 2) == 1)",
         file=G, targets=[NEW2],
         old="        return ptr - 1\n",
         new="        return ptr\n"),
    # --- strnlen -----------------------------------------------------------------------------------------------------------------------
    dict(id="ARITH2-S1 strnlen counts one byte past maxlen (KILL `strnlen, __GSHandlerCheck`: a 6-byte text with maxlen 3 is 3)",
         file=G, targets=[NEW2],
         old="s[i] != 0x00 && maxlen > 0",
         new="s[i] != 0x00 && maxlen >= 0"),
    dict(id="ARITH2-S2 strnlen stops one byte before the vector's end (KILL `strnlen, __GSHandlerCheck`: the no-NUL row, added with this list)",
         file=G, targets=[NEW2],
         old="    while i <= length(s) && s[i]",
         new="    while i < length(s) && s[i]"),
    dict(id="ARITH2-S3 strnlen starts its count at 1 (KILL `strnlen, __GSHandlerCheck`: the empty text is 0)",
         file=G, targets=[NEW2],
         old="    len = 0\n    i = 1\n    while i <= length(s)",
         new="    len = 1\n    i = 1\n    while i <= length(s)"),
]
