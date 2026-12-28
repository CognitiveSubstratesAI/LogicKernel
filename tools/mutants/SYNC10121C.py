# ORIGINAL: the mutant list of the core part of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21); the list itself is the kernel's own.
# tools/mutants/SYNC10121C.py — one or more mutants per changed function; each id names the testset that kills it. NOTHING was run when this
# list was written: the kills are read off the rows, the CI battery is the verdict. Format: tools/mutate_drive.py's (`id`, `file`, `old` that
# occurs exactly once, `new`, `targets`).
IDX = "src/pl-index.jl"
T_IDX = [
    "test/db/test_sync10121_index.jl",
    "test/db/test_index_leftrows15.jl",
    "test/db/test_index_swipl.jl",
]
MTX = "src/pl-mutex.jl"
T_MTX = [
    "test/core_lang/test_sync10121_mutex.jl",
    "test/core_lang/test_mutex1.jl",
    "test/core_lang/test_mutex3.jl",
    "test/core_lang/test_mutex4.jl",
    "test/core_lang/test_thr_t12_class_a_swipl.jl",
    "test/core_lang/test_thr_t13_class_a_swipl.jl",
    "test/core_lang/test_s13onethr_wb.jl",
    "test/core_lang/test_s13agcr6_swipl.jl",
]
AR = "src/pl-arith.jl"
GMP = "src/pl-gmp.jl"
T_AR = [
    "test/core_lang/test_sync10121_arith.jl",
    "test/core_lang/test_arith_swipl.jl",
    "test/core_lang/test_arith2_port.jl",
    "test/core_lang/test_gmpgap1.jl",
]
REC = "src/pl-rec.jl"
T_REC = [
    "test/db/test_sync10121_rec.jl",
    "test/db/test_recb.jl",
    "test/db/test_rec_helpers.jl",
    "test/core_lang/test_rec1_swipl.jl",
    "test/core_lang/test_s13agrec_swipl.jl",
    "test/core_lang/test_gmpgap1.jl",
]
TH = "src/pl-termhash.jl"
T_TH = [
    "test/core_lang/test_term_hash_pred_swipl.jl",
    "test/core_lang/test_termhash.jl",
    "test/core_lang/test_bootpred3_swipl.jl",
    "test/core_lang/test_hash.jl",
    "test/core_lang/test_variant_swipl.jl",
]
DBR = "src/pl-dbref.jl"
T_DBR = [
    "test/db/test_clause_ref_swipl.jl",
    "test/core_lang/test_thr_rest1_class_a_swipl.jl",
    "test/core_lang/test_thr_a17_swipl.jl",
]
ERR = "src/pl-error.jl"
STR = "src/pl-string.jl"
FIL = "src/os/pl-files.jl"
T_ERR = [
    "test/core_lang/test_sync10121_error.jl",
    "test/core_lang/test_error_rows.jl",
    "test/core_lang/test_fli_left8_wb.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_tabling_state_swipl.jl",
    "test/core_lang/test_atomgc_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_smallgap4.jl",
]
TARGETS = T_ERR + T_DBR + T_IDX + T_MTX + T_AR + T_REC + T_TH


def m(id, file, targets, old, new):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # --- pl-dbref.c (KILL: the rows of 10.1.21 in test_clause_ref_swipl.jl)
    # --- pl-error.c, os/pl-files.c
    m("SYC-E1 a negative integer for an unsigned type is a representation error (KILL `int_range_error`)",
      ERR, T_ERR, "    if is_unsigned && is_negative_integer(ld, t)\n", "    if false\n"),
    m("SYC-E2 a negative big integer is not seen as negative (KILL `int_range_error`)",
      ERR, T_ERR, "            neg = n.mpz < 0 ", "            neg = false "),
    m("SYC-E3 a signed type takes the unsigned arm (KILL `int_range_error`)",
      ERR, T_ERR, "    if is_unsigned && is_negative_integer(ld, t)\n", "    if is_negative_integer(ld, t)\n"),
    m("SYC-E4 the culprit is dropped from the representation error (KILL `int_range_error`)",
      ERR, T_ERR, "        PL_cons_functor(ld, formal, _err_functor(ld, :representation_error, 1), what)\n",
      "        PL_cons_functor(ld, formal, _err_functor(ld, :representation_error, 1), actual)\n"),
    m("SYC-E5 the culprit of a syntax error is lost (KILL `PL_syntax_error_term`)",
      STR, T_ERR, "    PL_cons_functor(ld, formal, _err_functor(ld, :syntax_error, 1), culprit)\n",
      "    PL_cons_functor(ld, formal, _err_functor(ld, :syntax_error, 1), loc)\n"),
    m("SYC-E6 a 0-code raises also with PL_FILE_NOERRORS (KILL `a file name with a 0-code`)",
      FIL, T_ERR, "        (flags & PL_FILE_NOERRORS) != 0 && return nothing       # SYNC: 10.1.21\n", ""),
    m("SYC-D1 a clause of another thread's predicate is not foreign",
      DBR, T_DBR, "    return proc === nothing ||\n", "    return proc !== nothing &&\n"),
    m("SYC-D2 PL_get_clref answers a foreign clause",
      DBR, T_DBR, "        foreign_local_clause_error(ld, t)\n        return (0, nothing)\n", "        return (1, clause)\n"),
    m("SYC-D3 the order of two references is reversed",
      DBR, T_DBR, "    return if p1 < p2\n        -1\n    elseif p1 > p2\n        1\n","    return if p1 < p2\n        1\n    elseif p1 > p2\n        -1\n"),
    # --- pl-termhash.c (KILL: the rows of test_term_hash_pred_swipl.jl named here, values of 10.1.21)
    m("SYC-H1 the sign of a large integer is not hashed (KILL th21, th23)",
      TH, T_TH, "    push!(b, UInt8(mpz < 0 ? '-' : '+'))\n", "    push!(b, UInt8('+'))\n"),
    m("SYC-H2 the magnitude is least significant byte first (KILL th19, th20, th24, vh06, vs06)",
      TH, T_TH, "reverse!(digits(UInt8, abs(mpz); base=256))", "digits(UInt8, abs(mpz); base=256)"),
    m("SYC-H3 the number of bytes is not hashed (KILL th19 to th24, vh05, vs07)",
      TH, T_TH, "    _push_le!(b, UInt64(length(p)), 8)                      # lebytes\n", ""),
    m("SYC-H4 the denominator is not hashed (KILL th22, vh05, vs07)",
      TH, T_TH, "        add_mpz_hash_data(denominator(q), b)                # mpq_denref\n", ""),
    m("SYC-H5 an int64 has the tag of a large integer (KILL vs06, vs11, vs19)",
      TH, T_TH, "                    _HASH_char!(state, 'i')\n", "                    _HASH_char!(state, 'I')\n"),
    m("SYC-H6 a variable is hashed as its marked cell of 10.1.20 (KILL vh12, vh13, vs15)",
      TH, T_TH, "    return _HASH_word!(state, UInt64(vnum))\n", "    return _HASH_word!(state, (UInt64(vnum) << 7) | (UInt64(1) << 5))\n"),
    m("SYC-H7 the length of a wide atom is in bytes (KILL vs03)",
      TH, T_TH, "    return (b, tname, wide ? length(b) ÷ 4 : length(b))\n", "    return (b, tname, length(b))\n"),
    m("SYC-H8 the length of a wide string is in bytes (KILL vs04, vs26, vh20)",
      TH, T_TH, "hash_text!(state, bytes, wide ? length(bytes) ÷ 4 : length(bytes))", "hash_text!(state, bytes, length(bytes))"),
    m("SYC-H9 a text's length is not hashed (KILL vs01, vs02, vs21)",
      TH, T_TH, "    _HASH_word!(state, UInt64(len))\n    return _HASH_bytes!(state, s)\n", "    return _HASH_bytes!(state, s)\n"),
    m("SYC-H10 a float has the tag of an integer (KILL vs12)",
      TH, T_TH, "nk === NUM_FLOAT ? 'F' : 'I'", "'I'"),
    # --- pl-rec.c
    m("SYC-R1 the used cells are not compared with the header (KILL `check_external: the header`)",
      REC, T_REC, "    return r.data == r.stop && gused == gsize\n", "    return r.data == r.stop\n"),
    m("SYC-R2 a cycle may refer to any offset (KILL `check_external: a cycle refers to a compound already met`)",
      REC, T_REC, "            (n < 0 || !insorted(n, compounds)) && return false\n", "            n < 0 && return false\n"),
    m("SYC-R4 a variable number is not compared with the count (KILL `check_external: the opcodes`)",
      REC, T_REC,
      "        if op == PL_TYPE_VARIABLE\n            n = ext_size(r)\n            (n < 0 || n >= nvars) && return false\n",
      "        if op == PL_TYPE_VARIABLE\n            n = ext_size(r)\n            n < 0 && return false\n"),
    m("SYC-R5 a wide character above U+10FFFF is valid (KILL `check_external: texts`)",
      REC, T_REC, "        c > 0x0010ffff && return false                      # UNICODE_MAX\n", ""),
    m("SYC-R6 a string without marker is valid (KILL the same testset)",
      REC, T_REC, "    elseif c != 0x42                                        # 'B'\n        return -1\n    end\n", "    end\n"),
    m("SYC-R7 recorded_external does not validate (KILL `PL_recorded_external_len: ...`)",
      REC, T_REC, "    len != 0 && !check_external(rec, len) && return false\n", ""),
    m("SYC-R8 the gstore advances one cell for a float (KILL `recorded_external: a cycle after an indirect ...`)",
      REC, T_REC, "    b.gstore += cells\n", "    b.gstore += 1\n"),
    m("SYC-R9 the dicts are not collected (KILL `recorded_external: the dicts of the record are in order after it`)",
      REC, T_REC, "    if dicts !== nothing && name == ATOM_dict\n", "    if dicts !== nothing && name != ATOM_dict\n"),
    m("SYC-R10 a bad record is no error of fast_read (KILL `fast_read/2: one error per kind of damage`)",
      REC, T_REC,
      "            rc =\n                PL_exception(ld, 0) == 0 &&\n                PL_syntax_error(ld, \"illegal_fastrw_record\", in)\n",
      "            rc = false\n"),
    m("SYC-R11 only the first chunk is read (KILL `read_record_body: a body of more than one chunk`)",
      REC, T_REC, "    while done < total\n", "    if done < total\n"),
    m("SYC-R12 a string's cells are not counted (KILL `recorded_external: a cycle after an indirect ...`, and test_recb's records)",
      REC, T_REC, "        info.size += _ext_string_cells(length(data))\n", "        info.size += 1\n"),
    # --- pl-index.c
    m("SYC-I1 the space condition of a clause with a variable is dropped (KILL `assess_remove_duplicates: a few clauses ...`)",
      IDX, T_IDX,
      "        if Float32(a.var_count) / Float32(a.size) > MAX_VAR_FRAC(conf) &&\n            Int(a.var_count) * a.size > clause_count\n",
      "        if Float32(a.var_count) / Float32(a.size) > MAX_VAR_FRAC(conf)\n"),
    m("SYC-I2 the space condition is >= (KILL the same testset, 2*5 == 10)",
      IDX, T_IDX,
      "            Int(a.var_count) * a.size > clause_count\n",
      "            Int(a.var_count) * a.size >= clause_count\n"),
    m("SYC-I3 I_EXITFACT does not end the arguments (KILL `indexableCompound: the head may end inside the compound`)",
      IDX, T_IDX,
      "                    c2 == I_EXITFACT || c2 == I_EXIT || c2 == I_ENTER ||",
      "                    c2 == I_EXIT || c2 == I_ENTER ||"),
    m("SYC-I4 get_existing_index stops at a deleted slot (KILL `get_existing_index: every search starts at the first slot`)",
      IDX, T_IDX,
      "            if !(ISDEADCI(ci) || UNUSABLECI(ci))\n                if ci.args == hints.args\n                    return ci",
      "            if ISDEADCI(ci)\n                return nothing\n            else\n                if ci.args == hints.args\n                    return ci"),
    # --- pl-mutex.c
    m("SYC-M1 a mutex in use is destroyed (KILL `get_mutex claims, put_mutex gives back; the last user destroys`)",
      MTX, T_MTX,
      "    if m.destroyed || m.users > 0\n", "    if m.destroyed\n"),
    m("SYC-M2 put_mutex never destroys (KILL the same testset)",
      MTX, T_MTX,
      "    if m.users == 0 && m.auto_destroy\n", "    if false\n"),
    m("SYC-M3 mutex_destroy keeps its own claim (KILL the same testset; every destroy is deferred)",
      MTX, T_MTX,
      "    m.users -= 1                                      # our get_mutex\n", ""),
    m("SYC-M4 the cut of mutex_property/2 keeps the claim (KILL `mutex_property/2 claims the mutex it is at`)",
      MTX, T_MTX,
      "free_mstate(ld::PL_local_data, state::Int)::Nothing = done_mstate(ld, _mpdec(state)[1])",
      "free_mstate(ld::PL_local_data, state::Int)::Nothing = nothing"),
    m("SYC-M5 the enumeration does not claim (KILL the same testset: users goes below 0)",
      MTX, T_MTX,
      "                    m.users += 1\n                    found = true\n", "                    found = true\n"),
    m("SYC-M6 a refused mutex_unlock/1 keeps the claim (KILL `every mutex predicate gives its claim back`)",
      MTX, T_MTX,
      "        msg = m.owner != 0 ? \"not owner\" : \"not locked\"\n\n        put_mutex(ld, m)\n",
      "        msg = m.owner != 0 ? \"not owner\" : \"not locked\"\n\n"),
    # --- pl-arith.c, pl-gmp.c
    m("SYC-A1 a far right shift of a negative number is 0 (KILL `a shift by more than a long rounds towards -inf`)",
      AR, T_AR, "    r.i = ar_sign_i(n) < 0 ? -1 : 0  ", "    r.i = 0  "),
    m("SYC-A2 2.0^63 is taken for an int64 (KILL `integer/1 and round/1 of 2.0^63`)",
      AR, T_AR, "    if f < -Float64(typemin(Int64)) && f >=", "    if f <= -Float64(typemin(Int64)) && f >="),
    m("SYC-A3 an infinite float is converted (KILL `toIntegerNumber: an infinite float is no integer`)",
      AR, T_AR, "    if (flags & TOINT_CONVERT_FLOAT) != 0 && isfinite(n.f)\n", "    if (flags & TOINT_CONVERT_FLOAT) != 0\n"),
    m("SYC-A4 a tagged integer passes checkMPZOnCharp (KILL `checkMPZOnCharp: a canonical integer`)",
      GMP, T_AR, "    if size <= 8                                            # must", "    if size <= 0                                            # must"),
    m("SYC-A5 checkMPQOnCharp accepts a common factor (KILL `checkMPQOnCharp: lowest terms`)",
      GMP, T_AR, "    gcd(num, den) == 1 || return (0, 0)\n", ""),
    m("SYC-A6 a number may end one byte past its record (KILL both check testsets)",
      GMP, T_AR, "    if size == 0 || stop - bits < size ||", "    if size == 0 || stop - bits < size - 1 ||"),
]
