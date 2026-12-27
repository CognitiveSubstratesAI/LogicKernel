# ORIGINAL: S13CLIBC's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CLIBC.py — the mutation battery of S13CLIBC (packages/clib/bsd-crypt.c). Format: tools/mutate_drive.py's.
# NOT LISTED: the fallback in crypt.jl when libcrypt cannot be opened (every test host has it).
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13clibc_swipl.jl"]
W = ["test/library/test_s13clibc_stemwords.jl"]
P = ["test/library/test_s13rows12_pk_wb.jl"]
TARGETS = T + W + P
B = "packages/clib/bsd-crypt.jl"
S = "packages/nlp/libstemmer_c/examples/stemwords.jl"

MUTANTS = [
    dict(id="CB-1 the key is not shifted left", file=B, targets=T,
         old='(2 * Int(key[at]))', new='(Int(key[at]))'),
    dict(id="CB-2 one iteration less", file=B, targets=T,
         old='num_iter = 25\n', new='num_iter = 24\n'),
    dict(id="CB-3 the salt does not swap bits", file=B, targets=T,
         old='k = (q0 ⊻ q1) & salt\n', new='k = UInt32(0)\n'),
    dict(id="CB-4 the key schedule keeps the padding bits", file=B, targets=P,
         old='KS[i + 1] = K & mask\n', new='KS[i + 1] = K\n'),
    dict(id="CB-5 the rotation is always once", file=B, targets=T,
         old='bsd_des.PC2ROT[bsd_Rotates[i + 1]]', new='bsd_des.PC2ROT[1]'),
    dict(id="CB-6 the last group is not shifted", file=B, targets=T,
         old='((b(6) << 8) | b(7)) << 2', new='((b(6) << 8) | b(7)) << 1'),
    dict(id="CB-7 an empty salt character is not a dot", file=B, targets=T,
         old="t == 0x00 && (t = UInt8('.'))\n", new="t == 0x00 && (t = UInt8('a'))\n"),
    dict(id="CB-8 the final swap is dropped", file=B, targets=T,
         old='L0, L1, R0, R1 = R0, R1, L0, L1             # swap L and R\n', new='\n'),
    dict(id="SW-1 no lower case", file=S, targets=W,
         old='(ch += 32)', new='(ch += 0)'),
    dict(id="SW-2 the second column is one narrower", file=S, targets=W,
         old='for _ in (30 - inlen):-1:1\n', new='for _ in (29 - inlen):-1:1\n'),
    dict(id="SW-3 -p lays out nothing", file=S, targets=W,
         old='write(f_out, " -> ")', new='write(f_out, "")'),
]
