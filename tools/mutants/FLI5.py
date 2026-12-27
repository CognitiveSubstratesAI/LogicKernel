# ORIGINAL: FLI6's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/FLI5.py - the mutation battery of FLI6 (test/core_lang/test_fli5_swipl.jl): the 8 API stubs `<name>_api` of pl-fli.c
# in src/pl-fli.jl, the rest of piece S4 and PL_put_term of S5 (PL_is_functor, PL_is_atomic, PL_is_number, PL_put_variable,
# PL_put_atom, PL_put_int64, PL_put_integer, PL_put_term): the gate `valid_*` of each stub, its order, the LD form it calls, the
# guard of PL_is_functor_api's decode. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`,
# `targets`. KILL names the testsets of test/core_lang/test_fli5_swipl.jl EXPECTED to fail (by the first words of the testset):
# nothing was compiled or run, the verdicts are the battery's. A stub's `old` is its signature line plus the start of its first
# body line (the body lines repeat from stub to stub; the signature is unique), the rest of the body line is a comment and stays
# (tools: mutchk.py counts each `old`).
# TARGETS (audit D-0238): every test file that exercises src/pl-fli.jl's term-reference and word code the stubs call: this one,
# FLI4's, FLI3's and FLI2's (the gate and the stubs that share the handle checks), NEXT10's (the check_* messages),
# test_fli_cla_wb.jl and test_fli_words.jl (the LD forms the stubs call). The stubs have no caller but test_fli5_swipl.jl.
M = "test/core_lang/test_fli5_swipl.jl"
TARGETS = [
    M,
    "test/core_lang/test_fli4_swipl.jl",
    "test/core_lang/test_fli3_swipl.jl",
    "test/core_lang/test_fli2_swipl.jl",
    "test/core_lang/test_fli_next10_swipl.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_fli_words.jl",
]
T = TARGETS
F = "src/pl-fli.jl"


def m(i, old, new, file=F, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = []

# the Boolean one-handle stubs: (short name, signature line, the LD form it calls, a wrong one)
BOOL = [
    ("is-atomic", "function PL_is_atomic_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}", "PL_is_atomic", "PL_is_number"),
    ("is-number", "function PL_is_number_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}", "PL_is_number", "PL_is_atomic"),
]
for name, sig, ld_form, wrong in BOOL:
    gate = sig + "\n    valid_term_t(ld, t)"
    MUTANTS += [
        m("FLI5-%s-no-gate (KILL FLI5 a bad handle)" % name, gate, sig + "\n    nothing"),
        m("FLI5-%s-user-check (KILL FLI5 a foreign predicate's argument)" % name,
          gate, sig + "\n    valid_user_term_t(ld, t)"),
        m("FLI5-%s-wrong-ld-form (KILL FLI5 PL_is_atomic_api and PL_is_number_api)" % name,
          "    return %s(ld, t)\nend" % ld_form, "    return %s(ld, t)\nend" % wrong),
    ]

# PL_is_functor: t as a term reference, f decoded behind the guard
IF = "function PL_is_functor_api(ld::PL_local_data{T}, t::term_t, f::word)::Bool where {T}\n"
GUARD = "    (index >= 1 && index <= functors.highest) || return false"
MUTANTS += [
    m("FLI5-is-functor-no-gate (KILL FLI5 a bad handle)", IF + "    valid_term_t(ld, t)", IF + "    nothing"),
    m("FLI5-is-functor-user-check (KILL FLI5 a foreign predicate's argument)",
      IF + "    valid_term_t(ld, t)", IF + "    valid_user_term_t(ld, t)"),
    m("FLI5-is-functor-no-tag-guard (KILL FLI5 PL_is_functor_api)",
      "    isFunctor(f) || return false ", "    nothing "),
    m("FLI5-is-functor-index-zero (KILL FLI5 PL_is_functor_api)",
      GUARD, "    (index >= 0 && index <= functors.highest) || return false"),
    m("FLI5-is-functor-highest-exclusive (KILL FLI5 PL_is_functor_api)",
      GUARD, "    (index >= 1 && index < functors.highest) || return false"),
    m("FLI5-is-functor-bad-word-true (KILL FLI5 PL_is_functor_api)",
      GUARD, "    (index >= 1 && index <= functors.highest) || return true"),
    m("FLI5-is-functor-arity-plus-one (KILL FLI5 PL_is_functor_api)",
      "PL_functor_arity_sz(ld, f))    # hasFunctor(w, f)", "PL_functor_arity_sz(ld, f) + 1)    # hasFunctor(w, f)"),
    m("FLI5-is-functor-negated (KILL FLI5 PL_is_functor_api)",
      "    return PL_is_functor(ld, t, PL_functor_name(ld, f)", "    return !PL_is_functor(ld, t, PL_functor_name(ld, f)"),
]

# PL_put_variable: t as the user's handle
PV = "function PL_put_variable_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}\n"
MUTANTS += [
    m("FLI5-put-variable-no-gate (KILL FLI5 PL_put_variable_api)", PV + "    valid_user_term_t(ld, t)", PV + "    nothing"),
    m("FLI5-put-variable-plain-check (KILL FLI5 a foreign predicate's argument)",
      PV + "    valid_user_term_t(ld, t)", PV + "    valid_term_t(ld, t)"),
    m("FLI5-put-variable-wrong-ld-form (KILL FLI5 PL_put_variable_api)",
      "    return PL_put_variable(ld, t)\nend", "    return PL_put_nil(ld, t)\nend"),
]

# PL_put_atom: t as the user's handle, then the atom, then the store
PA = "function PL_put_atom_api(ld::PL_local_data{T}, t::term_t, a::word)::Bool where {T}\n"
MUTANTS += [
    m("FLI5-put-atom-no-t-check (KILL FLI5 PL_put_atom_api)", PA + "    valid_user_term_t(ld, t)", PA + "    nothing"),
    m("FLI5-put-atom-plain-check (KILL FLI5 a foreign predicate's argument)",
      PA + "    valid_user_term_t(ld, t)", PA + "    valid_term_t(ld, t)"),
    m("FLI5-put-atom-no-atom-check (KILL FLI5 PL_put_atom_api)", 
      "    valid_atom_t(ld, a)                                 # valid_atom_t(a)\n    ld.slots[t + 1] = a",
      "    nothing                                 # valid_atom_t(a)\n    ld.slots[t + 1] = a"),
    m("FLI5-put-atom-order (KILL FLI5 PL_put_atom_api)",
      PA + "    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    valid_atom_t(ld, a)",
      PA + "    valid_atom_t(ld, a)                            # valid_user_term_t(t)\n    valid_user_term_t(ld, t)"),
    m("FLI5-put-atom-wrong-slot (KILL FLI5 PL_put_atom_api)", "    ld.slots[t + 1] = a ", "    ld.slots[t + 2] = a "),
    m("FLI5-put-atom-returns-false (KILL FLI5 PL_put_atom_api)",
      "    ld.slots[t + 1] = a                                 # setHandle(t, a)\n    return true",
      "    ld.slots[t + 1] = a                                 # setHandle(t, a)\n    return false"),
]

# PL_put_int64 and PL_put_integer: t as a plain handle
for name, sig, ld_form in (
    ("put-int64", "function PL_put_int64_api(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}", "PL_put_int64"),
    ("put-integer", "function PL_put_integer_api(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}", "PL_put_integer"),
):
    gate = sig + "\n    valid_term_t(ld, t)"
    MUTANTS += [
        m("FLI5-%s-no-gate (KILL FLI5 a bad handle)" % name, gate, sig + "\n    nothing"),
        m("FLI5-%s-user-check (KILL FLI5 a foreign predicate's argument)" % name,
          gate, sig + "\n    valid_user_term_t(ld, t)"),
        m("FLI5-%s-value-plus-one (KILL FLI5 PL_put_int64_api and PL_put_integer_api)" % name,
          "    return %s(ld, t, i)\nend" % ld_form, "    return %s(ld, t, i + 1)\nend" % ld_form),
    ]

# PL_put_term: t1 as the user's handle, then t2 as a term reference
PT = "function PL_put_term_api(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Bool where {T}\n"
MUTANTS += [
    m("FLI5-put-term-no-t1-check (KILL FLI5 PL_put_term_api)", PT + "    valid_user_term_t(ld, t1)", PT + "    nothing"),
    m("FLI5-put-term-t1-plain-check (KILL FLI5 a foreign predicate's argument)",
      PT + "    valid_user_term_t(ld, t1)", PT + "    valid_term_t(ld, t1)"),
    m("FLI5-put-term-no-t2-check (KILL FLI5 PL_put_term_api)", 
      "    valid_term_t(ld, t2)                                # valid_term_t(t2)\n    return PL_put_term(ld, t1, t2)",
      "    nothing                                # valid_term_t(t2)\n    return PL_put_term(ld, t1, t2)"),
    m("FLI5-put-term-t2-user-check (KILL FLI5 a foreign predicate's argument)",
      "    valid_term_t(ld, t2)                                # valid_term_t(t2)\n    return PL_put_term(ld, t1, t2)",
      "    valid_user_term_t(ld, t2)                                # valid_term_t(t2)\n    return PL_put_term(ld, t1, t2)"),
    m("FLI5-put-term-order (KILL FLI5 PL_put_term_api)",
      PT + "    valid_user_term_t(ld, t1)                           # valid_user_term_t(t1)\n    valid_term_t(ld, t2)",
      PT + "    valid_term_t(ld, t2)                           # valid_user_term_t(t1)\n    valid_user_term_t(ld, t1)"),
    m("FLI5-put-term-swapped-args (KILL FLI5 PL_put_term_api)",
      "    return PL_put_term(ld, t1, t2)\nend", "    return PL_put_term(ld, t2, t1)\nend"),
]
