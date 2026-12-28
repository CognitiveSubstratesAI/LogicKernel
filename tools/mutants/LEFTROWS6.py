# ORIGINAL: LEFTROWS6's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS6.py — the mutation battery of LEFTROWS6 (the pl-arith.c and pl-dict.c LEFT rows written on wip/lane-leftrows6):
# src/pl-arith.jl `c_signbit`, `c_copysign` (wired into ar_divide, ar_signbit, ar_abs, ar_float_fractional_part, _ar_pow_doreal, ar_copysign,
# is_min_zero), `mpz_set_num` (wired into `_ar_pow_mpq_int`), `freeArithLocalData`; src/pl-dict.jl `_scalar_to_cmp`, `compare_dict_entry`
# (wired into `dict_order`), `compare_term_refs` (wired into `dict_order_term_refs`), `cmp_dict_index` (wired into `pl_dict_sort_indexes`),
# `resort_dicts_in_term` / `resortDictsInTerm`. Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py, RDDICT.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`,
# optional `equivalent`.
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of the two new files
# (test/core_lang/test_arith_leftrows6.jl = AL, test/core_lang/test_dict_resort_leftrows6.jl = DR) and of the sibling files named in each id.
# Every `old` was counted EXACTLY once in its file at the wip/lane-leftrows6 tip by a python3 -I script (a text count, no Julia).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# NOT LISTED (each with its reason):
#   * clearInteger: a one-line no-op (`= nothing`), nothing to mutate.
#   * c_copysign's `smask`: changing the constant is covered by the c_copysign rows of AL (every special double against every sign).
#   * the `x == y` and `eq` arguments of compareStandard_cells in cmp_dict_index: the keys are atoms or small integers, `eq=true` only
#     skips the ordering work, so the answer 0/non-0 is the same (not mutated).
# TARGETS (audit D-0238): every mutant lists every test file that exercises its mutated code (grepped 2026-12-08): `dict_order` runs from
# dict_create/put_dict/`push_overflow_context` (test_dict_preds_swipl.jl, test_bootpred_swipl.jl, test_stack_overflow_swipl.jl) and from the
# dict reader's `build_dict` (test_read_dict_swipl.jl, test_read_term_swipl.jl); `dict_order_term_refs` only from the reader; `pl_dict_sort_indexes`
# from dict_pairs/3 (test_dict_preds_swipl.jl) and nb_link_dict's neighbours (test_dict_set_swipl.jl); the arithmetic functions from the
# `is/2` rows of the arith files. test/test_type_discipline.jl (the three term types) is in every list as DICT.py's.
AL = "test/core_lang/test_arith_leftrows6.jl"
AS = "test/core_lang/test_arith_swipl.jl"
AP = "test/core_lang/test_arith_preds_swipl.jl"
AR = "test/core_lang/test_arith_round_swipl.jl"
ARO = "test/core_lang/test_arith_roundopt_swipl.jl"
AC = "test/core_lang/test_arith_curfn_swipl.jl"
AV = "test/core_lang/test_arith_vmi_swipl.jl"
TT = "test/test_type_discipline.jl"
DR = "test/core_lang/test_dict_resort_leftrows6.jl"
DP = "test/core_lang/test_dict_preds_swipl.jl"
DS = "test/core_lang/test_dict_set_swipl.jl"
RD = "test/core_lang/test_read_dict_swipl.jl"
RT = "test/core_text/test_read_term_swipl.jl"
BP = "test/core_lang/test_bootpred_swipl.jl"
SO = "test/core_lang/test_stack_overflow_swipl.jl"
ARITH = [AL, AS, AP, AR, ARO, AC, AV, TT]
PF = "test/core_lang/test_prolog_flag_swipl.jl"
SIGN = [AL, AS, AP, AR, ARO, AC, AV, PF, TT]   # the zero-div sign rows (float_zero_div) live with the flag file
DORDER = [DR, DP, DS, RD, RT, BP, SO, TT]             # everything that runs dict_order (compare_dict_entry, _scalar_to_cmp)
DREAD = [DR, RD, RT, TT]                               # everything that runs dict_order_term_refs (compare_term_refs)
DSORT = [DR, DP, DS, TT]                               # everything that runs pl_dict_sort_indexes / cmp_dict_index
DRESORT = [DR, TT]                                     # resort_dicts_in_term has no caller yet: only its own file runs it
TARGETS = [*ARITH, PF, *DORDER]                  # the baseline's targets (mutate_ci.py plan reads TARGETS): every file a mutant lists
PA = "src/pl-arith.jl"
PD = "src/pl-dict.jl"
MUTANTS = [
    # ── pl-arith.c signbit as c_signbit ──
    dict(id="LR6-S1 c_signbit tests `<= 0`: +0.0 has the sign bit (KILL AL c_signbit: `!c_signbit(0.0)` and the agreement with Base.signbit on 0.0)", file=PA, targets=ARITH,
         old="c_signbit(f::Float64)::Bool = reinterpret(Int64, f) < 0\n",
         new="c_signbit(f::Float64)::Bool = reinterpret(Int64, f) <= 0\n"),
    dict(id="LR6-S2 ar_signbit reads the sign inverted for a float: copysign(1, -0.0) = 1 (KILL AL copysign/2: `copysign(1,-0.0) = -1`; test_arith_swipl copysign rows)", file=PA, targets=ARITH,
         old="    return c_signbit(n.f) ? -1 : 1                          # V_FLOAT\n",
         new="    return c_signbit(n.f) ? 1 : -1                          # V_FLOAT\n"),
    dict(id="LR6-S3 is_min_zero is true for +0.0 too: the sign test is dropped (KILL AL `!is_min_zero(0.0)`; test_arith_swipl max/min of 0.0 and -0.0)", file=PA, targets=ARITH,
         old="is_min_zero(n::number)::Bool = n.type === V_FLOAT && n.f == 0.0 && c_signbit(n.f)\n",
         new="is_min_zero(n::number)::Bool = n.type === V_FLOAT && n.f == 0.0\n"),
    dict(id="LR6-S4 abs/1 of a float keeps the sign of a negative number: `if !c_signbit` (KILL test_arith_swipl abs rows: abs(-2.5) = 2.5, abs(-0.0) = 0.0)", file=PA, targets=ARITH,
         old="        if c_signbit(n1.f)\n            r.f = -n1.f\n",
         new="        if !c_signbit(n1.f)\n            r.f = -n1.f\n"),
    dict(id="LR6-S5 ar_float_fractional_part: the fractional part has no sign copied from the argument (EQUIVALENT: Julia's `modf` already copies the sign, see `equivalent`)", file=PA, targets=ARITH,
         equivalent="julia 1.13.4 base/math.jl:1180-1185 `modf(x::IEEEFloat)`: `rx = copysign(x - ix, x)` and `copysign(zero, x)` for an infinity, so `modf(n1.f)[1]` already carries n1's sign (-3.0 gives -0.0, NaN keeps its sign): the outer `c_copysign(.., n1.f)` (src/pl-arith.jl, ar_float_fractional_part; c_copysign = the C copysign, rows AL) is idempotent for every Float64",
         old="    r.f = c_copysign(modf(n1.f)[1], n1.f)                   # V_FLOAT\n",
         new="    r.f = modf(n1.f)[1]                                     # V_FLOAT\n"),
    dict(id="LR6-S6 ar_divide: the zero-divide sign compares with `!=`: 1/0.0 reports a negative infinity (KILL AL `zero-divide signs`: `1/0.0` == Inf, `-1/0.0` == -Inf, set on a bare LD with `ld.arith_f_flags |= FLT_ZERO_DIV`)", file=PA, targets=SIGN,
         old="check_zero_div(ld, c_signbit(n1.f) == c_signbit(n2.f) ? 1 : -1, r, \"/\", 2)\n",
         new="check_zero_div(ld, c_signbit(n1.f) != c_signbit(n2.f) ? 1 : -1, r, \"/\", 2)\n"),
    dict(id="LR6-S7 _ar_pow_doreal: the zero base's sign is never negative: `(-0.0)**(-1)` reports +inf (KILL AL `zero-divide signs`: `(-0.0)**(-1)` == -Inf and `(-0.0)**(-3)`, `(-0.0)**(-2)` == Inf)", file=PA, targets=SIGN,
         old="        if (n2.type === V_INTEGER && !ar_even(n2) && n1.type === V_FLOAT && c_signbit(n1.f))\n",
         new="        if (n2.type === V_INTEGER && !ar_even(n2) && n1.type === V_FLOAT && false)\n"),
    # ── pl-arith.c copysign as c_copysign ──
    dict(id="LR6-C1 c_copysign does not clear x's sign bit first: copysign(-2.0, 0.0) stays -2.0 (KILL AL c_copysign agreement and `copysign(-2.0,0.0) = 2.0`)", file=PA, targets=ARITH,
         old="    ux &= ~smask\n",
         new="    ux &= ~UInt64(0)\n"),
    dict(id="LR6-C2 c_copysign takes the sign bit from x, not y: the result is never negative (KILL AL c_copysign agreement, `copysign(2.0,-0.0) = -2.0`)", file=PA, targets=ARITH,
         old="    ux |= (uy & smask)\n",
         new="    ux |= (ux & smask)\n"),
    dict(id="LR6-C3 ar_copysign: a float pair copies x's own sign (the magnitude of n1 with n1's sign) (KILL AL `copysign(2.0,-0.0) = -2.0`)", file=PA, targets=ARITH,
         old="            r.f = c_copysign(n1.f, n2.f)\n",
         new="            r.f = c_copysign(n1.f, n1.f)\n"),
    dict(id="LR6-C4 ar_copysign: a NaN first argument is passed through instead of the constant NaN (KILL AL `copysign(nan,-1.0)`: the sign bit must be clear)", file=PA, targets=ARITH,
         old="            r.f = const_nan\n        else\n            r.f = c_copysign(n1.f, n2.f)\n",
         new="            r.f = c_copysign(n1.f, n2.f)\n        else\n            r.f = c_copysign(n1.f, n2.f)\n"),
    # ── pl-arith.c mpz_set_num ──
    dict(id="LR6-M1 mpz_set_num: a small integer comes back as its magnitude (KILL AL `mpz_set_num(-7) == -7`, `(-2r3)^3 = -8r27`)", file=PA, targets=ARITH,
         old="    n.type === V_INTEGER && return BigInt(n.i)              # mpz_init_set_si64\n",
         new="    n.type === V_INTEGER && return BigInt(abs(n.i))         # mpz_init_set_si64\n"),
    dict(id="LR6-M2 mpz_set_num: a V_MPZ comes back as zero (KILL AL `mpz_set_num(2^100) == 2^100`)", file=PA, targets=ARITH,
         old="    n.type === V_MPZ && return n.mpz                        # mpz_set\n",
         new="    n.type === V_MPZ && return BigInt(0)                    # mpz_set\n"),
    dict(id="LR6-M3 mpz_set_num: a non-integer number is accepted as zero, no error (KILL AL `@test_throws ErrorException mpz_set_num(1.5)`)", file=PA, targets=ARITH,
         old="    return error(\"mpz_set_num: not an integer number\")      # assert(0)\n",
         new="    return BigInt(0)                                        # assert(0)\n"),
    dict(id="LR6-M4 _ar_pow_mpq_int takes the denominator's power from the numerator's: `(2r3)^2` = 4//4 = 1 (KILL AL `(2r3)^2 = 4r9`)", file=PA, targets=ARITH,
         old="        pd = mpz_set_num(ndp)\n",
         new="        pd = mpz_set_num(nrp)\n"),
    # ── pl-arith.c freeArithLocalData ──
    dict(id="LR6-F1 freeArithLocalData leaves the number pool (KILL AL `isempty(ld.arith_numbers)`)", file=PA, targets=[AL, TT],
         old="    empty!(ld.arith_numbers)                                # PL_free(ld->arith.stack.base)\n",
         new="    nothing                                                 # PL_free(ld->arith.stack.base)\n"),
    dict(id="LR6-F2 freeArithLocalData leaves the pool's top (KILL AL `ld.arith_top == 0`)", file=PA, targets=[AL, TT],
         old="    ld.arith_top = 0\n    empty!(ld.random_state)",
         new="    empty!(ld.random_state)"),
    dict(id="LR6-F3 freeArithLocalData leaves the random state initialised (KILL AL `isempty(ld.random_state)`)", file=PA, targets=[AL, TT],
         old="    empty!(ld.random_state)                                 # gmp_randclear; random.initialised = false\n",
         new="    nothing                                                 # gmp_randclear; random.initialised = false\n"),
    # ── pl-dict.c SCALAR_TO_CMP, compare_dict_entry, dict_order ──
    dict(id="LR6-D1 _scalar_to_cmp is reversed: -1 for the larger word (KILL DR comparators, DR resort: the dict ends descending; test_dict_preds_swipl dict_create/dict_pairs rows)", file=PD, targets=DORDER,
         old="_scalar_to_cmp(a, b)::Int = Int(a > b) - Int(a < b)\n",
         new="_scalar_to_cmp(a, b)::Int = Int(a < b) - Int(a > b)\n"),
    dict(id="LR6-D2 compare_dict_entry orders the pairs by their VALUE cell, not the key (KILL DR comparators `compare_dict_entry(d1+2, d1+4) == -1` when the values 1,2,.. ascend with the keys' order only by chance; the resort rows pair each value with its key)", file=PD, targets=DORDER,
         old="    _, p, _ = _deref_loc(ld, a + 1)\n    _, q, _ = _deref_loc(ld, b + 1)\n",
         new="    _, p, _ = _deref_loc(ld, a)\n    _, q, _ = _deref_loc(ld, b)\n"),
    dict(id="LR6-D3 compare_dict_entry answers 0 for every pair: dict_order keeps the order it was given (KILL DR resort: the descending dicts stay unordered; test_dict_preds_swipl dicts built from unordered pairs)", file=PD, targets=DORDER,
         old="    _, q, _ = _deref_loc(ld, b + 1)\n    return _scalar_to_cmp(p, q)\n",
         new="    return 0\n"),
    dict(id="LR6-D4 compare_dict_entry reads b's key for both: every pair compares equal (KILL as LR6-D3)", file=PD, targets=DORDER,
         old="    _, p, _ = _deref_loc(ld, a + 1)\n",
         new="    _, p, _ = _deref_loc(ld, b + 1)\n"),
    # ── pl-dict.c compare_term_refs, dict_order_term_refs ──
    dict(id="LR6-T1 compare_term_refs compares the second key against the first: reversed (KILL DR `compare_term_refs(ld, terms, 2, 0, 1) == 1`; test_read_dict_swipl `_{b:1, a:2}`: the reader's pairs end descending)", file=PD, targets=DREAD,
         old="    @assert !isRef(q)\n    return _scalar_to_cmp(p, q)\n",
         new="    @assert !isRef(q)\n    return _scalar_to_cmp(q, p)\n"),
    dict(id="LR6-T2 compare_term_refs reads the VALUE word next to the key (KILL DR `compare_term_refs`: the values (0) of the hand-built stack compare equal; test_read_dict_swipl dict literals with unordered keys)", file=PD, targets=DREAD,
         old="    p = ld.slots[terms[av + ip1 * 2] + 1] ",
         new="    p = ld.slots[terms[av + ip1 * 2 + 1] + 1] "),
    dict(id="LR6-T3 compare_term_refs answers 0: the reader never orders the pairs (KILL DR `compare_term_refs`; test_read_dict_swipl unordered literals)", file=PD, targets=DREAD,
         old="    @assert !isRef(q)\n    return _scalar_to_cmp(p, q)\n",
         new="    return 0\n"),
    # ── pl-dict.c cmp_dict_index, pl_dict_sort_indexes ──
    dict(id="LR6-X1 cmp_dict_index compares the pairs' VALUES (KILL DR `cmp_dict_index(mixed, 1, 0) < 0` (values 2 vs 1 give > 0); test_dict_preds_swipl dict_pairs/3 rows in the standard order of the keys)", file=PD, targets=DSORT,
         old="    return compareStandard_cells(ld, f + 3 + 2 * ip1, f + 3 + 2 * ip2, false)\n",
         new="    return compareStandard_cells(ld, f + 2 + 2 * ip1, f + 2 + 2 * ip2, false)\n"),
    dict(id="LR6-X2 cmp_dict_index compares the second pair against the first: reversed (KILL DR cmp_dict_index; dict_pairs/3's sorted order)", file=PD, targets=DSORT,
         old="    return compareStandard_cells(ld, f + 3 + 2 * ip1, f + 3 + 2 * ip2, false)\n",
         new="    return compareStandard_cells(ld, f + 3 + 2 * ip2, f + 3 + 2 * ip1, false)\n"),
    dict(id="LR6-X3 pl_dict_sort_indexes sorts by the reverse of cmp_dict_index (KILL test_dict_preds_swipl dict_pairs/3 rows: the pairs come out in descending key order)", file=PD, targets=DSORT,
         old="    sort!(indexes; lt=(a, b) -> cmp_dict_index(ld, f, a, b) < 0)\n",
         new="    sort!(indexes; lt=(a, b) -> cmp_dict_index(ld, f, a, b) > 0)\n"),
    # ── pl-dict.c resort_dicts_in_term, resortDictsInTerm ──
    dict(id="LR6-R1 resort_dicts_in_term orders only the dicts that already are in order: `!=` for `==` PL_DICT_FALSE (KILL DR resort: the descending dicts stay unordered)", file=PD, targets=DRESORT,
         old="       dict_ordered(ld, t + 2, arity ÷ 2, Val(true))[1] == PL_DICT_FALSE\n        dict_order(ld, t)\n",
         new="       dict_ordered(ld, t + 2, arity ÷ 2, Val(true))[1] != PL_DICT_FALSE\n        dict_order(ld, t)\n"),
    dict(id="LR6-R2 resort_dicts_in_term never calls dict_order (KILL DR resort: both nested dicts stay descending)", file=PD, targets=DRESORT,
         old="        resortDict(ld, t)\n        for q in (t + 1):(t + arity - 1)\n",
         new="        for q in (t + 1):(t + arity - 1)\n"),
    dict(id="LR6-R3 resort_dicts_in_term skips the first argument of a compound (KILL DR resort: d1 = f's first argument stays descending)", file=PD, targets=DRESORT,
         old="        for q in (t + 1):(t + arity - 1)\n            resort_dicts_in_term(ld, q)\n",
         new="        for q in (t + 2):(t + arity - 1)\n            resort_dicts_in_term(ld, q)\n"),
    dict(id="LR6-R4 resort_dicts_in_term never walks the LAST argument (the loop's `goto right_arg` is a return) (KILL DR resort: d2 sits in g, the last argument of f, and stays descending)", file=PD, targets=DRESORT,
         old="        p = t + arity                               # ea\n",
         new="        return nothing                              # ea\n"),
    dict(id="LR6-R5 resort_dicts_in_term does not test the functor's name: an odd-arity compound that is no dict is ordered (KILL DR `h(0, 10, 9, 20, 3)` is left alone)", file=PD, targets=DRESORT,
         old="    if nameFunctor(ld.functors, ld.gstack[t]) == ATOM_dict &&\n        arity > 1 &&\n        arity % 2 == 1 &&\n        dict_ordered(ld, t + 2, arity ÷ 2, Val(true))",
         new="    if true &&\n        arity > 1 &&\n        arity % 2 == 1 &&\n        dict_ordered(ld, t + 2, arity ÷ 2, Val(true))"),
    dict(id="LR6-R6 resortDictsInTerm reads the wrong term reference: `-t` for `-(t + 1)` (KILL DR resort: the slot read is another one, the nested dicts stay descending, or an error)", file=PD, targets=DRESORT,
         old="    return resort_dicts_in_term(ld, -(t + 1))\n",
         new="    return resort_dicts_in_term(ld, -t)\n"),
]
