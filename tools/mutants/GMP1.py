# ORIGINAL: GMP1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/GMP1.py - the mutation battery of the GMP1 ports (pl-gmp.c: src/pl-gmp.jl, the section "a big number's cells on the
# global stack"): globalMPZ, globalMPQ, get_mpz_from_stack, get_mpq_from_stack, get_mpz_from_code, get_mpq_from_code, bignum_index,
# with pl-comp.h code_get_indirect and pl-inline.h murmur_key / KEY_INDEX_MAX. Format: tools/mutate_drive.py's: `id`, `file`, `old`
# (must occur EXACTLY once), `new`, `targets`. KILL names the testset of test/core_lang/test_gmp1_swipl.jl EXPECTED to fail (nothing
# was compiled or run: the verdicts are the battery's). Every `old` was counted to occur exactly once in src/pl-gmp.jl.
# TARGETS (audit D-0238): the mutated code is called by nothing else in the kernel (the cells are the image upstream keeps on its
# stack; the kernel holds a BigInt, ruling D1), so GMP1's own file is the only one that reaches every mutated line.
T = ["test/core_lang/test_gmp1_swipl.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
F = "src/pl-gmp.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # the constants
    m("GM1 KEY_INDEX_MAX is 5 (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "const KEY_INDEX_MAX = 4", "const KEY_INDEX_MAX = 5"),
    m("GM2 MPZ_STACK_EXTRA is 0 (KILL: testset 'globalMPZ lays out header, size word, limbs, trailer')", F,
      "const _MPZ_STACK_EXTRA = 1", "const _MPZ_STACK_EXTRA = 0"),
    # the limbs of a big integer
    m("GM3 _mpz_limbs shifts by 63 (KILL: testset 'globalMPZ lays out header, size word, limbs, trailer')", F,
      "        x >>= 64\n", "        x >>= 63\n"),
    m("GM4 _mpz_from_limbs reads the most significant limb first (KILL: testset 'get_mpz_from_stack and get_mpq_from_stack read the cells back')", F,
      "for k in (start + n - 1):-1:start", "for k in start:(start + n - 1)"),
    m("GM5 _mpz_from_limbs drops the sign (KILL: testset 'get_mpz_from_stack and get_mpq_from_stack read the cells back')", F,
      "    return neg ? -x : x\n", "    return x\n"),
    # globalMPZ
    m("GM6 globalMPZ's size word has no sign (KILL: testset 'globalMPZ lays out header, size word, limbs, trailer')", F,
      "cells[2] = mpz_size_stack(Int32(mpz < 0 ? -wsz : wsz))", "cells[2] = mpz_size_stack(Int32(wsz))"),
    m("GM7 globalMPZ's header omits the size word (KILL: testset 'globalMPZ lays out header, size word, limbs, trailer')", F,
      "m = mkIndHdr(wsz + _MPZ_STACK_EXTRA, TAG_INTEGER)", "m = mkIndHdr(wsz, TAG_INTEGER)"),
    m("GM8 globalMPZ's trailer differs from its header (KILL: testset 'globalMPZ lays out header, size word, limbs, trailer')", F,
      "    copyto!(cells, 3, limbs, 1, wsz)                        # no pad: whole words\n    cells[end] = m\n",
      "    copyto!(cells, 3, limbs, 1, wsz)                        # no pad: whole words\n    cells[end] = m + 1\n"),
    # globalMPQ
    m("GM9 globalMPQ's numerator has no sign (KILL: testset 'globalMPQ lays out header, two size words, limbs, trailer')", F,
      "cells[2] = mpq_size_stack(Int32(num < 0 ? -num_wsz : num_wsz))", "cells[2] = mpq_size_stack(Int32(num_wsz))"),
    m("GM10 globalMPQ's denominator size word lacks MP_RAT_MASK (KILL: testset 'globalMPQ lays out header, two size words, limbs, trailer')", F,
      "cells[3] = mpq_size_stack(Int32(den_wsz))", "cells[3] = mpz_size_stack(Int32(den_wsz))"),
    m("GM11 globalMPQ puts the denominator limbs one cell early (KILL: testset 'globalMPQ lays out header, two size words, limbs, trailer')", F,
      "copyto!(cells, 4 + num_wsz, den_limbs, 1, den_wsz)", "copyto!(cells, 3 + num_wsz, den_limbs, 1, den_wsz)"),
    m("GM12 globalMPQ's header counts one size word (KILL: testset 'globalMPQ lays out header, two size words, limbs, trailer')", F,
      "m = mkIndHdr(num_wsz + den_wsz + 2 * _MPZ_STACK_EXTRA, TAG_INTEGER)",
      "m = mkIndHdr(num_wsz + den_wsz + _MPZ_STACK_EXTRA, TAG_INTEGER)"),
    # the readers
    m("GM13 get_mpz_from_stack reads the sign inverted (KILL: testset 'get_mpz_from_stack and get_mpq_from_stack read the cells back')", F,
      "return _mpz_from_limbs(cells, p + 1, Int(abs(size)), size < 0)", "return _mpz_from_limbs(cells, p + 1, Int(abs(size)), size > 0)"),
    m("GM14 get_mpq_from_stack drops the numerator's sign (KILL: testset 'get_mpz_from_stack and get_mpq_from_stack read the cells back')", F,
      "num = _mpz_from_limbs(cells, p + 2, num_wsz, num_size < 0)", "num = _mpz_from_limbs(cells, p + 2, num_wsz, false)"),
    m("GM15 get_mpq_from_stack reads the denominator one cell early (KILL: testset 'get_mpz_from_stack and get_mpq_from_stack read the cells back')", F,
      "den = _mpz_from_limbs(cells, p + 2 + num_wsz,", "den = _mpz_from_limbs(cells, p + 1 + num_wsz,"),
    # code
    m("GM16 code_get_indirect's next code is one cell early (KILL: testset 'code_get_indirect, get_mpz_from_code, get_mpq_from_code')", F,
      "return (m, data, data + wsizeofInd(m))", "return (m, data, data + wsizeofInd(m) - 1)"),
    m("GM17 get_mpz_from_code reads from the header (KILL: testset 'code_get_indirect, get_mpz_from_code, get_mpq_from_code')", F,
      "return (next, get_mpz_from_stack(code, data))", "return (next, get_mpz_from_stack(code, data - 1))"),
    m("GM18 get_mpq_from_code returns the index after the next code (KILL: testset 'code_get_indirect, get_mpz_from_code, get_mpq_from_code')", F,
      "return (next, get_mpq_from_stack(code, data))", "return (next + 1, get_mpq_from_stack(code, data))"),
    # murmur_key
    m("GM19 murmur_key hashes a 4-word key as a long one (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "if n > sizeof(word) * KEY_INDEX_MAX", "if n >= sizeof(word) * KEY_INDEX_MAX"),
    m("GM20 murmur_key's long key takes the third word for the second (KILL: testset 'murmur_key of a long key hashes head, tail word and length')", F,
      "data = (ptr[p], ptr[p + 1], ptr[p + n ÷ sizeof(word) - 1], word(n))", "data = (ptr[p], ptr[p + 2], ptr[p + n ÷ sizeof(word) - 1], word(n))"),
    m("GM21 murmur_key's long key leaves the length out (KILL: testset 'murmur_key of a long key hashes head, tail word and length')", F,
      "data = (ptr[p], ptr[p + 1], ptr[p + n ÷ sizeof(word) - 1], word(n))", "data = (ptr[p], ptr[p + 1], ptr[p + n ÷ sizeof(word) - 1], word(0))"),
    m("GM22 murmur_key's short key reads one word late (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "j <= n ÷ sizeof(word) ? ptr[p + j - 1] : word(0)", "j <= n ÷ sizeof(word) ? ptr[p + j] : word(0)"),
    m("GM23 murmur_key's short key hashes 32 bytes whatever its size (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "k = word(MurmurHashAligned2(data, n, MURMUR_SEED))", "k = word(MurmurHashAligned2(data, sizeof(word) * 4, MURMUR_SEED))"),
    # bignum_index
    m("GM24 bignum_index hashes a 4-word big number as a long one (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "if n <= KEY_INDEX_MAX\n        return murmur_key(cells, q,", "if n < KEY_INDEX_MAX\n        return murmur_key(cells, q,"),
    m("GM25 bignum_index reads the data at the header (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "    q = p + 1  ", "    q = p      "),
    m("GM26 bignum_index tells a rational by the clear bit (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "elseif (cells[q] & MP_RAT_MASK) != 0", "elseif (cells[q] & MP_RAT_MASK) == 0"),
    m("GM27 bignum_index shifts the rational's second size word by 64 (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "(cells[q + 1] << (sizeof(word) * 4))", "(cells[q + 1] << (sizeof(word) * 8))"),
    m("GM28 bignum_index takes the rational's last limb one early (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "cells[q + 2], cells[q + 3], cells[q + n - 1]\n", "cells[q + 2], cells[q + 3], cells[q + n - 2]\n"),
    m("GM29 bignum_index takes the integer's last limb one early (KILL: testset 'bignum_index is the key of the pinned words')", F,
      "data = word[cells[q], cells[q + 1], cells[q + 2], cells[q + n - 1]]", "data = word[cells[q], cells[q + 1], cells[q + 2], cells[q + n - 2]]"),
]
