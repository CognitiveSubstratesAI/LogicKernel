# ORIGINAL: LEFTROWS4's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS4.py — the mutation battery of LEFTROWS4 (the pl-gmp.c and pl-setup.c LEFT rows written on wip/lane-leftrows4):
# src/pl-gmp.jl `get_rational` (refactored to call get_rational_no_int), `get_bigint`, `get_rational_no_int`, `get_int64`, `put_int64`, `put_uint64`,
# `PL_put_number`, `mpz_init_set_si64`, `mpz_init_set_uint64`, `mpz_init_max_uint`, `clearGMPNumber`, `ensureWritableNumber`, `PL_get_mpz`, `PL_get_mpq`,
# `PL_unify_mpz`, `PL_unify_mpq`; src/pl-setup.jl `pl_signal_handler!`, `resetSignals!`, `no_local_ld`, `initPrologStacks!`, `get_module_setup`
# (called by `pl_on_signal4_va`). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py, LEFTROWS6.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`,
# optional `equivalent`.
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of the two new files
# (test/core_lang/test_gmp.jl = GM, test/core_lang/test_setup_signals.jl = SG) and of the sibling files named in each id.
# Every `old` was counted EXACTLY once in its file at the wip/lane-leftrows4 tip by a python3 -I script (a text count, no Julia).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238), grepped 2026-12-08: the new pl-gmp functions are reached ONLY by test_gmp.jl (no other file calls them); `get_rational`
# (which now calls get_rational_no_int) is also reached through arithmetic on integers and rationals: the test_arith_* files with rational/bigint
# rows (swipl, preds_swipl, round_swipl, roundopt_swipl, curfn_swipl, vmi_swipl). The new pl-setup functions are reached only by
# test_setup_signals.jl; `get_module_setup` also by `$on_signal/4` (test_q10_swipl.jl rows os19/os20: a predicate of another module).
# test/test_type_discipline.jl (the three term types) is in every list as DICT.py's.
# NOT LISTED (each with its reason):
#   * `m === nothing && return FFALSE` after get_module_setup in pl_on_signal4_va: NO TEST reaches it (os12/os13 are other shapes: an old/new
#     argument that is no M:T; a non-atom module qualifier is in no row, and test_q10_swipl.jl's rows are pinned swipl .out lines, which a new
#     row would need regenerated with the pin's swipl). A gap for the gate step, not an equivalent.
#   * the dropped `clearNumber(n)` in PL_unify_mpz / PL_unify_mpq: EQUIVALENT, `clearNumber(n::number)::Nothing = nothing` (src/pl-gmp.jl:140).
#   * `put_uint64`'s `>= 0` -> `> 0`: `l = 0` takes the other branch with the same value (`mpz_init_set_uint64(0)` = 0 = `put_int64(0)`),
#     a value-equivalent mutant; not listed.
#   * the three overflow/limb branches of C (mp_alloc, ...) have no Julia counterpart (state.md).
GM = "test/core_lang/test_gmp.jl"
AS = "test/core_lang/test_arith_swipl.jl"
AP = "test/core_lang/test_arith_preds_swipl.jl"
AR = "test/core_lang/test_arith_round_swipl.jl"
ARO = "test/core_lang/test_arith_roundopt_swipl.jl"
AC = "test/core_lang/test_arith_curfn_swipl.jl"
AV = "test/core_lang/test_arith_vmi_swipl.jl"
SG = "test/core_lang/test_setup_signals.jl"
Q10 = "test/core_lang/test_q10_swipl.jl"
TT = "test/test_type_discipline.jl"
GMP_ONLY = [GM, TT]
GETRAT = [GM, AS, AP, AR, ARO, AC, AV, TT]    # everything that runs get_rational
SIG_ONLY = [SG, TT]
MODSETUP = [SG, Q10, TT]
TARGETS = [*GETRAT, SG, Q10]
PG = "src/pl-gmp.jl"
PS = "src/pl-setup.jl"
MUTANTS = [
    # ── pl-gmp.c get_rational / get_bigint / get_rational_no_int ──
    dict(id="LR4-G1 get_rational takes every integer for a tagged one (drops `&& integer_is_int64(w)`) (KILL GM get_rational: a big integer reads as V_MPZ with its value, not through int64_value)", file=PG, targets=GETRAT,
         old="    if number_kind(w) === NUM_INTEGER && integer_is_int64(w)    # isTaggedInt(w)\n",
         new="    if number_kind(w) === NUM_INTEGER                           # isTaggedInt(w)\n"),
    dict(id="LR4-G2 get_bigint types the number V_MPQ (KILL GM get_bigint: `n.type === V_MPZ`; GM get_rational big row)", file=PG, targets=GETRAT,
         old="    n.type = V_MPZ\n    n.mpz = bigint_value(w)                                 # get_mpz_from_stack(p, n->value.mpz)\n",
         new="    n.type = V_MPQ\n    n.mpz = bigint_value(w)                                 # get_mpz_from_stack(p, n->value.mpz)\n"),
    dict(id="LR4-G3 get_bigint reads the negated value (KILL GM get_bigint: `n.mpz == big`; get_rational_no_int `-big` row)", file=PG, targets=GETRAT,
         old="    n.mpz = bigint_value(w)                                 # get_mpz_from_stack(p, n->value.mpz)\n",
         new="    n.mpz = -bigint_value(w)                                # get_mpz_from_stack(p, n->value.mpz)\n"),
    dict(id="LR4-G4 get_rational_no_int tests the kind inverted: a rational is read as a big integer (KILL GM get_rational_no_int V_MPQ row: rational_value is not reached)", file=PG, targets=GETRAT,
         old="    if number_kind(w) === NUM_INTEGER                       # tagex(w) != TAGEX_INDIRECT_MPQ\n",
         new="    if number_kind(w) !== NUM_INTEGER                       # tagex(w) != TAGEX_INDIRECT_MPQ\n"),
    dict(id="LR4-G5 get_rational_no_int types a rational V_MPZ (KILL GM get_rational_no_int: `n.type === V_MPQ`; get_rational 1//3 row)", file=PG, targets=GETRAT,
         old="        n.type = V_MPQ                                      # get_mpq_from_stack(p, n->value.mpq)\n",
         new="        n.type = V_MPZ                                      # get_mpq_from_stack(p, n->value.mpq)\n"),
    # ── get_int64, put_int64, put_uint64 ──
    dict(id="LR4-I1 get_int64 answers `(true, 0)` for a non-integer (KILL GM get_int64: 1.5, 1//3 and an atom give `(false, 0)`)", file=PG, targets=GMP_ONLY,
         old="    number_kind(w) === NUM_INTEGER || return (false, Int64(0))\n",
         new="    number_kind(w) === NUM_INTEGER || return (true, Int64(0))\n"),
    dict(id="LR4-I2 get_int64 answers 0 for a tagged integer (KILL GM get_int64: `(true, -7)`, `(true, typemax(Int64))`)", file=PG, targets=GMP_ONLY,
         old="    integer_is_int64(w) && return (true, int64_value(w))    # isTaggedInt(w): valInt(w)\n",
         new="    integer_is_int64(w) && return (true, Int64(0))          # isTaggedInt(w): valInt(w)\n"),
    dict(id="LR4-I3 get_int64 answers `(true, 0)` for a big integer (KILL GM get_int64: 2^70 and typemax+1 give `(false, 0)`)", file=PG, targets=GMP_ONLY,
         old="    return mpz_to_int64(bigint_value(w))                    # get_bigint(w, &n); mpz_to_int64(n.value.mpz, ip)\n",
         new="    return (true, Int64(0))                                 # get_bigint(w, &n); mpz_to_int64(n.value.mpz, ip)\n"),
    dict(id="LR4-I4 put_int64 puts the negated integer (KILL GM put_int64: `lk_value(put_int64(5)) == 5`)", file=PG, targets=GMP_ONLY,
         old="put_int64(::Type{T}, l::Int64) where {T} = mk_gnd(T, l)::T  # consInt(l), or the big integer when it does not fit\n",
         new="put_int64(::Type{T}, l::Int64) where {T} = mk_gnd(T, -l)::T  # consInt(l), or the big integer when it does not fit\n"),
    dict(id="LR4-I5 put_uint64 takes the big branch for a value that fits int64 (`>= 0` -> `< 0`) (KILL GM put_uint64: UInt64(5) and typemax(Int64) are the small value, 2^63 the big one)", file=PG, targets=GMP_ONLY,
         old="    if (l % Int64) >= 0                                     # (int64_t)l >= 0\n",
         new="    if (l % Int64) < 0                                      # (int64_t)l >= 0\n"),
    dict(id="LR4-I6 put_uint64's small branch puts 0 (KILL GM put_uint64: `put_uint64(5) == 5`)", file=PG, targets=GMP_ONLY,
         old="        return put_int64(T, l % Int64)\n",
         new="        return put_int64(T, Int64(0))\n"),
    dict(id="LR4-I7 put_uint64's big branch puts 0 (KILL GM put_uint64: `put_uint64(typemax(UInt64)) == 2^64 - 1`, 2^63)", file=PG, targets=GMP_ONLY,
         old="    return _put_big(T, mpz_init_set_uint64(l))              # mpz_init_set_uint64(mpz, l); globalMPZ(at, mpz)\n",
         new="    return _put_big(T, BigInt(0))                           # mpz_init_set_uint64(mpz, l); globalMPZ(at, mpz)\n"),
    dict(id="LR4-N1 PL_put_number answers false (KILL GM PL_put_number: `=== true` for each of the four types)", file=PG, targets=GMP_ONLY,
         old="    setSlotValue!(ld, t + 1, put_number(T, n))              # put_number(&w, n); *valTermRef(t) = w\n    return true\n",
         new="    setSlotValue!(ld, t + 1, put_number(T, n))              # put_number(&w, n); *valTermRef(t) = w\n    return false\n"),
    # ── mpz_init_* ──
    dict(id="LR4-Z1 mpz_init_set_si64 takes the absolute value (KILL GM mpz_init_set_si64: typemin(Int64); PL_get_mpz -7 row)", file=PG, targets=GMP_ONLY,
         old="mpz_init_set_si64(i::Int64)::BigInt = BigInt(i)\n",
         new="mpz_init_set_si64(i::Int64)::BigInt = BigInt(abs(i))\n"),
    dict(id="LR4-Z2 mpz_init_set_uint64 reads the unsigned value as signed (KILL GM mpz_init_set_uint64: typemax(UInt64) = 2^64 - 1; put_uint64's big rows)", file=PG, targets=GMP_ONLY,
         old="mpz_init_set_uint64(i::UInt64)::BigInt = BigInt(i)\n",
         new="mpz_init_set_uint64(i::UInt64)::BigInt = BigInt(i % Int64)\n"),
    dict(id="LR4-Z3 mpz_init_max_uint shifts by bits + 1 (KILL GM mpz_init_max_uint: 64 -> typemax(UInt64), 3 -> 7)", file=PG, targets=GMP_ONLY,
         old="    mpz = mpz << bits                                       # mpz_mul_2exp(mpz, mpz, bits)\n",
         new="    mpz = mpz << (bits + 1)                                 # mpz_mul_2exp(mpz, mpz, bits)\n"),
    dict(id="LR4-Z4 mpz_init_max_uint forgets the `- 1` (KILL GM mpz_init_max_uint: 3 -> 7, 0 -> 0)", file=PG, targets=GMP_ONLY,
         old="    return mpz - 1                                          # mpz_sub_ui(mpz, mpz, 1)\n",
         new="    return mpz                                              # mpz_sub_ui(mpz, mpz, 1)\n"),
    dict(id="LR4-Z5 clearGMPNumber resets the number's type (KILL GM clearGMPNumber: `n.type === V_MPZ && n.mpz == 2^70` afterwards)", file=PG, targets=GMP_ONLY,
         old="clearGMPNumber(n::number)::Nothing = nothing\n",
         new="clearGMPNumber(n::number)::Nothing = (n.type = V_INTEGER; nothing)\n"),
    dict(id="LR4-Z6 ensureWritableNumber resets the number's type (KILL GM ensureWritableNumber: the number is still V_MPZ / V_MPQ with its value)", file=PG, targets=GMP_ONLY,
         old="ensureWritableNumber(n::number)::Nothing = nothing\n",
         new="ensureWritableNumber(n::number)::Nothing = (n.type = V_INTEGER; nothing)\n"),
    # ── PL_get_mpz / PL_get_mpq / PL_unify_mpz / PL_unify_mpq ──
    dict(id="LR4-M1 PL_get_mpz negates a small integer (KILL GM PL_unify_mpz and PL_get_mpz: `PL_get_mpz(t2) == -7`)", file=PG, targets=GMP_ONLY,
         old="    n.type === V_INTEGER && return mpz_init_set_si64(n.i)   # promoteToMPZNumber; mpz_set\n",
         new="    n.type === V_INTEGER && return mpz_init_set_si64(-n.i)  # promoteToMPZNumber; mpz_set\n"),
    dict(id="LR4-M2 PL_get_mpz returns the term's own BigInt, not a copy (KILL GM `PL_get_mpz(ld, t) !== PL_get_mpz(ld, t)`: default_term.jl:261 `bigint_value` returns the stored BigInt, so without `copy` both calls are one object; a term type whose bigint_value copies makes this equivalent there only)", file=PG, targets=GMP_ONLY,
         old="    n.type === V_MPZ && return Base.GMP.MPZ.set(n.mpz)       # mpz_set(mpz, n.value.mpz)\n",
         new="    n.type === V_MPZ && return n.mpz                         # mpz_set(mpz, n.value.mpz)\n"),
    dict(id="LR4-M3 PL_get_mpz answers 0 for a non-integer (KILL GM PL_get_mpz: the atom, the float and the 1//3 rows are `=== nothing`)", file=PG, targets=GMP_ONLY,
         old="    n.type === V_MPZ && return Base.GMP.MPZ.set(n.mpz)       # mpz_set(mpz, n.value.mpz)\n    return nothing\nend\n",
         new="    n.type === V_MPZ && return Base.GMP.MPZ.set(n.mpz)       # mpz_set(mpz, n.value.mpz)\n    return BigInt(0)\nend\n"),
    dict(id="LR4-M4 PL_get_mpq's rational guard answers 0 instead of nothing (KILL GM PL_get_mpq: a float and an atom are `=== nothing`)", file=PG, targets=GMP_ONLY,
         old="    PL_is_rational(ld, t) || return nothing                 # PL_is_rational(t)\n",
         new="    PL_is_rational(ld, t) || return Rational{BigInt}(0)     # PL_is_rational(t)\n"),
    dict(id="LR4-M5 PL_get_mpq's small integer has denominator 2 (KILL GM PL_get_mpq: `r == 5 // 1 && denominator(r) == 1`)", file=PG, targets=GMP_ONLY,
         old="        return Rational{BigInt}(mpz_init_set_si64(n.i), BigInt(1))      # mpq_set_si(mpq, n.value.i, 1L)\n",
         new="        return Rational{BigInt}(mpz_init_set_si64(n.i), BigInt(2))      # mpq_set_si(mpq, n.value.i, 1L)\n"),
    dict(id="LR4-M6 PL_get_mpq's big integer has denominator 2 (KILL GM PL_get_mpq: `== Rational{BigInt}(2^70, 1)`)", file=PG, targets=GMP_ONLY,
         old="        return Rational{BigInt}(Base.GMP.MPZ.set(n.mpz), BigInt(1))     # mpq_set_z(mpq, n.value.mpz)\n",
         new="        return Rational{BigInt}(Base.GMP.MPZ.set(n.mpz), BigInt(2))     # mpq_set_z(mpq, n.value.mpz)\n"),
    dict(id="LR4-M7 PL_get_mpq's rational has numerator + 1 (KILL GM PL_get_mpq: `PL_get_mpq(t) == q` after PL_unify_mpq)", file=PG, targets=GMP_ONLY,
         old="        return Rational{BigInt}(copy(numerator(n.mpq)), copy(denominator(n.mpq)))   # mpq_set\n",
         new="        return Rational{BigInt}(numerator(n.mpq) + 1, copy(denominator(n.mpq)))     # mpq_set\n"),
    dict(id="LR4-U1 PL_unify_mpz unifies the negated integer (KILL GM PL_unify_mpz: `PL_get_mpz(ld, t) == big`, `== -7`)", file=PG, targets=GMP_ONLY,
         old="    n.mpz = Base.GMP.MPZ.set(mpz)                            # mpz_init(n.value.mpz); mpz_set(n.value.mpz, mpz)\n",
         new="    n.mpz = -mpz                                            # mpz_init(n.value.mpz); mpz_set(n.value.mpz, mpz)\n"),
    dict(id="LR4-U2 PL_unify_mpz answers the inverse of the unification (KILL GM PL_unify_mpz: `@test PL_unify_mpz(...)` on a variable, `!PL_unify_mpz(t, big + 1)`)", file=PG, targets=GMP_ONLY,
         old="    n.mpz = Base.GMP.MPZ.set(mpz)                            # mpz_init(n.value.mpz); mpz_set(n.value.mpz, mpz)\n    rc = PL_unify_number(ld, t, n)\n    clearNumber(n)\n    return rc\n",
         new="    n.mpz = Base.GMP.MPZ.set(mpz)                            # mpz_init(n.value.mpz); mpz_set(n.value.mpz, mpz)\n    rc = PL_unify_number(ld, t, n)\n    clearNumber(n)\n    return !rc\n"),
    dict(id="LR4-U3 PL_unify_mpq unifies numerator + 1 (KILL GM PL_unify_mpq: `PL_get_mpq(t) == q`; `PL_unify_mpq(t, q)` the second time)", file=PG, targets=GMP_ONLY,
         old="    n.mpq = Rational{BigInt}(copy(numerator(mpq)), copy(denominator(mpq)))  # mpq_init; mpq_set(n.value.mpq, mpq)\n",
         new="    n.mpq = Rational{BigInt}(numerator(mpq) + 1, copy(denominator(mpq)))    # mpq_init; mpq_set(n.value.mpq, mpq)\n"),
    dict(id="LR4-U4 PL_unify_mpq answers the inverse of the unification (KILL GM PL_unify_mpq: the first unify of a variable is true, the `q + 1` one false)", file=PG, targets=GMP_ONLY,
         old="    n.mpq = Rational{BigInt}(copy(numerator(mpq)), copy(denominator(mpq)))  # mpq_init; mpq_set(n.value.mpq, mpq)\n    rc = PL_unify_number(ld, t, n)\n    clearNumber(n)\n    return rc\n",
         new="    n.mpq = Rational{BigInt}(copy(numerator(mpq)), copy(denominator(mpq)))  # mpq_init; mpq_set(n.value.mpq, mpq)\n    rc = PL_unify_number(ld, t, n)\n    clearNumber(n)\n    return !rc\n"),
    # ── pl-setup.c pl_signal_handler! ──
    dict(id="LR4-H1 pl_signal_handler! raises when the signal is GC or TUNE_GC either way (`||` of the signal test -> `&&`: never true, so SIG_GC runs at once) (KILL SG: `pendingGcSignal(ld, sig)` after the call)", file=PS, targets=SIG_ONLY,
         old="    if (sig == SIG_GC || sig == SIG_TUNE_GC) &&\n",
         new="    if (sig == SIG_GC && sig == SIG_TUNE_GC) &&\n"),
    dict(id="LR4-H2 pl_signal_handler! tests PLSIG_SYNC inverted (KILL SG: the SYNC rows stay pending; the non-SYNC SIG_GC row (collections == c0 + 2) is raised instead)", file=PS, targets=SIG_ONLY,
         old="       (sh.flags & PLSIG_SYNC) != 0 && sh.handler != SIGH_INTERRUPT   # (ison(sh, PLSIG_SYNC) && !sync) && sh->handler != PL_interrupt\n",
         new="       (sh.flags & PLSIG_SYNC) == 0 && sh.handler != SIGH_INTERRUPT   # (ison(sh, PLSIG_SYNC) && !sync) && sh->handler != PL_interrupt\n"),
    dict(id="LR4-H3 pl_signal_handler! raises ONLY a SIGH_INTERRUPT handler's signal (`!=` -> `==`) (KILL SG: the sync rows are not pending, the collection count moves at the signal)", file=PS, targets=SIG_ONLY,
         old="       (sh.flags & PLSIG_SYNC) != 0 && sh.handler != SIGH_INTERRUPT   # (ison(sh, PLSIG_SYNC) && !sync) && sh->handler != PL_interrupt\n",
         new="       (sh.flags & PLSIG_SYNC) != 0 && sh.handler == SIGH_INTERRUPT   # (ison(sh, PLSIG_SYNC) && !sync) && sh->handler != PL_interrupt\n"),
    dict(id="LR4-H4 pl_signal_handler! raises nothing (the `raiseSignal` call dropped) (KILL SG: `pendingGcSignal(ld, sig)` and `ld.alerted & ALERT_SIGNAL`)", file=PS, targets=SIG_ONLY,
         old="        raiseSignal(ld, sig)                     # PL_raise(sig);  /* wait for better times! */\n",
         new="        nothing                                     # PL_raise(sig);  /* wait for better times! */\n"),
    dict(id="LR4-H5 pl_signal_handler! raises a SIGH_INTERRUPT handler's signal too (drops `&& sh.handler != SIGH_INTERRUPT`) (KILL SG: the row that sets `sh.handler = SIGH_INTERRUPT`: collections == c0 + 3, nothing pending)", file=PS, targets=SIG_ONLY,
         old="       (sh.flags & PLSIG_SYNC) != 0 && sh.handler != SIGH_INTERRUPT   # (ison(sh, PLSIG_SYNC) && !sync) && sh->handler != PL_interrupt\n",
         new="       (sh.flags & PLSIG_SYNC) != 0                                   # (ison(sh, PLSIG_SYNC) && !sync) && sh->handler != PL_interrupt\n"),
    dict(id="LR4-H6 pl_signal_handler! reads SIG_GC's table entry for every signal (KILL SG: the non-SYNC SIG_TUNE_GC row, whose own entry is not SYNC, would stay pending)", file=PS, targets=SIG_ONLY,
         old="    sh = gd.signals_handlers[SIGNAL_INDEX(sig)]       # SigHandler sh = &GD->signals.handlers[SIGNAL_INDEX(sig)]\n",
         new="    sh = gd.signals_handlers[SIGNAL_INDEX(SIG_GC)]    # SigHandler sh = &GD->signals.handlers[SIGNAL_INDEX(sig)]\n"),
    dict(id="LR4-H7 pl_signal_handler! drops the synchronous dispatch (KILL SG: the non-SYNC SIG_GC row collects (c0 + 2); the unknown number raises NotPortedError)", file=PS, targets=SIG_ONLY,
         old="        _dispatch_gc_signal(ld, sig)                # (sync is false: nothing else of dispatch_signal exists here)\n",
         new="        nothing                                     # (sync is false: nothing else of dispatch_signal exists here)\n"),
    # ── resetSignals!, no_local_ld ──
    dict(id="LR4-R1 resetSignals! sets a pending word instead of clearing it (KILL SG resetSignals!: `ld.gc.sig_pending == 0 && !is_signalled`)", file=PS, targets=SIG_ONLY,
         old="    ld.gc.sig_pending = UInt64(0)                   # LD->signal.pending[i] = 0\n",
         new="    ld.gc.sig_pending = UInt64(1)                   # LD->signal.pending[i] = 0\n"),
    dict(id="LR4-R2 resetSignals! leaves the pending word as it is (KILL SG resetSignals!: after raising both signals, nothing is pending and handleSignals(ld) == 0)", file=PS, targets=SIG_ONLY,
         old="    ld.gc.sig_pending = UInt64(0)                   # LD->signal.pending[i] = 0\n",
         new="    ld.gc.sig_pending = ld.gc.sig_pending           # LD->signal.pending[i] = 0\n"),
    dict(id="LR4-E1 no_local_ld answers an integer (KILL SG no_local_ld: the `::Nothing` return type raises a TypeError, the row is `=== nothing`)", file=PS, targets=SIG_ONLY,
         old="no_local_ld()::Nothing = nothing\n",
         new="no_local_ld()::Nothing = 1\n"),
    # ── initPrologStacks! ──
    dict(id="LR4-P1 initPrologStacks! keeps the limit in bytes, not positions (`limit ÷ 8` -> `limit`) (KILL SG initPrologStacks!: `ld.stacks_limit == (1 << 24) ÷ 8`)", file=PS, targets=SIG_ONLY,
         old="    ld.stacks_limit = limit ÷ 8                     # LD->stacks.limit = limit\n",
         new="    ld.stacks_limit = limit                         # LD->stacks.limit = limit\n"),
    dict(id="LR4-P2 initPrologStacks! does not empty the stacks (`emptyStacks!` dropped) (KILL SG initPrologStacks!: the dirty engine (4 global cells, 2 term references) is not the fresh engine's `base`)", file=PS, targets=SIG_ONLY,
         old="    emptyStacks!(ld)                                # emptyStacks();\n    return true\n",
         new="    nothing                                         # emptyStacks();\n    return true\n"),
    dict(id="LR4-P3 initPrologStacks! answers false (KILL SG initPrologStacks!: `@test initPrologStacks!(ld, 1 << 24)`)", file=PS, targets=SIG_ONLY,
         old="    emptyStacks!(ld)                                # emptyStacks();\n    return true\n",
         new="    emptyStacks!(ld)                                # emptyStacks();\n    return false\n"),
    dict(id="LR4-P4 initPrologStacks! returns when allocStacks! succeeds (`||` -> `&&`) (KILL SG initPrologStacks!: the stacks are not emptied, `got == base` fails)", file=PS, targets=SIG_ONLY,
         old="    allocStacks!(ld) || return false                # if ( !allocStacks() ) return false;\n",
         new="    allocStacks!(ld) && return false                # if ( !allocStacks() ) return false;\n"),
    # ── get_module_setup ──
    dict(id="LR4-S1 get_module_setup answers the user module for every atom (KILL SG: `isCurrentModule(gd.modules, name) === m`; test_q10_swipl os20: the predicate of q10_mod is read back as q10_mod:q_other)", file=PS, targets=MODSETUP,
         old="    return lookupModule(gd, a)                      # *m = PL_new_module(a);\n",
         new="    return MODULE_user(gd)                          # *m = PL_new_module(a);\n"),
    dict(id="LR4-S2 get_module_setup looks a module up without creating it (`lookupModule` -> `isCurrentModule`) (KILL SG: the first call on a new name is `!== nothing`; os20's q10_mod)", file=PS, targets=MODSETUP,
         old="    return lookupModule(gd, a)                      # *m = PL_new_module(a);\n",
         new="    return isCurrentModule(gd.modules, a)           # *m = PL_new_module(a);\n"),
    dict(id="LR4-S3 get_module_setup drops the not-an-atom guard (KILL SG: the integer 1 is `=== nothing` with an exception raised; unguarded, lookupModule gets `nothing`)", file=PS, targets=MODSETUP,
         old="    a === nothing && return nothing\n    return lookupModule(gd, a)                      # *m = PL_new_module(a);\n",
         new="    return lookupModule(gd, a)                      # *m = PL_new_module(a);\n"),
]
