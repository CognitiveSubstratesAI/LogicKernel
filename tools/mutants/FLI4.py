# ORIGINAL: FLI5's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/FLI4.py - the mutation battery of FLI5 (test/core_lang/test_fli4_swipl.jl): the 8 API stubs `<name>_api` of pl-fli.c
# in src/pl-fli.jl, piece S3 of the FLI1 plan and PL_is_list (PL_get_functor, PL_get_attr, PL_get_list, PL_get_nil, PL_is_variable,
# PL_is_atom, PL_is_attvar, PL_is_list): the gate `valid_*` of each stub, its order, the LD form it calls. Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the testsets of
# test/core_lang/test_fli4_swipl.jl EXPECTED to fail (by the first words of the testset): nothing was compiled or run, the verdicts
# are the battery's. A stub's `old` is its signature line plus the start of its first body line (the body lines repeat from stub to
# stub; the signature is unique), the rest of the body line is a comment and stays (tools: mutchk.py counts each `old`).
# TARGETS (audit D-0238): every test file that exercises src/pl-fli.jl's term-reference and reader code: this one, FLI3's and FLI2's
# (the gate the stubs call and the stubs that share the handle checks), NEXT10's (the check_* messages), test_fli_cla_wb.jl and
# test_fli_words.jl (the LD forms the stubs call), test_attvar_store.jl (PL_is_attvar and PL_get_attr). The stubs have no caller
# but test_fli4_swipl.jl.
M = "test/core_lang/test_fli4_swipl.jl"
TARGETS = [
    M,
    "test/core_lang/test_fli3_swipl.jl",
    "test/core_lang/test_fli2_swipl.jl",
    "test/core_lang/test_fli_next10_swipl.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_fli_words.jl",
    "test/core_lang/test_attvar_store.jl",
]
T = TARGETS
F = "src/pl-fli.jl"


def m(i, old, new, file=F, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


# the Boolean one-handle stubs: (short name, signature line, the handle argument, the LD form it calls, a wrong one, the testsets)
BOOL = [
    ("get-nil", "function PL_get_nil_api(ld::PL_local_data{T}, l::term_t)::Bool where {T}", "l",
     "PL_get_nil", "PL_is_list"),
    ("is-variable", "function PL_is_variable_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}", "t",
     "PL_is_variable", "PL_is_attvar"),
    ("is-atom", "function PL_is_atom_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}", "t",
     "PL_is_atom", "PL_is_variable"),
    ("is-attvar", "function PL_is_attvar_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}", "t",
     "PL_is_attvar", "PL_is_variable"),
    ("is-list", "function PL_is_list_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}", "t",
     "PL_is_list", "PL_get_nil"),
]
MUTANTS = []
for name, sig, h, ld_form, wrong in BOOL:
    gate = sig + "\n    valid_term_t(ld, %s)" % h
    MUTANTS += [
        m("FLI4-%s-no-gate (KILL FLI4 a bad handle)" % name, gate, sig + "\n    nothing"),
        m("FLI4-%s-user-check (KILL FLI4 a foreign predicate's argument)" % name,
          gate, sig + "\n    valid_user_term_t(ld, %s)" % h),
        m("FLI4-%s-wrong-ld-form (KILL FLI4 the Boolean stubs)" % name,
          "    return %s(ld, %s)\nend" % (ld_form, h), "    return %s(ld, %s)\nend" % (wrong, h)),
    ]

# PL_get_functor
GF = "function PL_get_functor_api(\n    ld::PL_local_data{T}, t::term_t\n)::Union{Nothing, Tuple{T, Int}} where {T}\n"
MUTANTS += [
    m("FLI4-get-functor-no-gate (KILL FLI4 a bad handle)", GF + "    valid_term_t(ld, t)", GF + "    nothing"),
    m("FLI4-get-functor-user-check (KILL FLI4 a foreign predicate's argument)",
      GF + "    valid_term_t(ld, t)", GF + "    valid_user_term_t(ld, t)"),
    m("FLI4-get-functor-wrong-ld-form (KILL FLI4 PL_get_functor_api)",
      "    return PL_get_functor(ld, t)\nend", "    return PL_get_name_arity(ld, t)\nend"),
]

# PL_get_attr: t as a term reference, then a as the user's
GA = "function PL_get_attr_api(ld::PL_local_data{T}, t::term_t, a::term_t)::Bool where {T}\n"
MUTANTS += [
    m("FLI4-get-attr-no-t-check (KILL FLI4 PL_get_attr_api)", GA + "    valid_term_t(ld, t)", GA + "    nothing"),
    m("FLI4-get-attr-t-user-check (KILL FLI4 a foreign predicate's argument)",
      GA + "    valid_term_t(ld, t)", GA + "    valid_user_term_t(ld, t)"),
    m("FLI4-get-attr-no-a-check (KILL FLI4 PL_get_attr_api)", 
      "    valid_user_term_t(ld, a)                            # valid_user_term_t(a)\n    return PL_get_attr(ld, t, a)",
      "    nothing                            # valid_user_term_t(a)\n    return PL_get_attr(ld, t, a)"),
    m("FLI4-get-attr-a-plain-check (KILL FLI4 a foreign predicate's argument)",
      "    valid_user_term_t(ld, a)                            # valid_user_term_t(a)\n    return PL_get_attr(ld, t, a)",
      "    valid_term_t(ld, a)                            # valid_user_term_t(a)\n    return PL_get_attr(ld, t, a)"),
    m("FLI4-get-attr-order (KILL FLI4 PL_get_attr_api)",
      GA + "    valid_term_t(ld, t)                                 # valid_term_t(t)\n    valid_user_term_t(ld, a)",
      GA + "    valid_user_term_t(ld, a)                                 # valid_term_t(t)\n    valid_term_t(ld, t)"),
    m("FLI4-get-attr-swapped-args (KILL FLI4 PL_get_attr_api)",
      "    return PL_get_attr(ld, t, a)\nend", "    return PL_get_attr(ld, a, t)\nend"),
]

# PL_get_list: l as a term reference, then h and t as the user's
GL = "function PL_get_list_api(ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t)::Bool where {T}\n"
MUTANTS += [
    m("FLI4-get-list-no-l-check (KILL FLI4 PL_get_list_api)", "function PL_get_list_api(\n    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t\n)::Bool where {T}\n    valid_term_t(ld, l)", "function PL_get_list_api(\n    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t\n)::Bool where {T}\n    nothing"),
    m("FLI4-get-list-l-user-check (KILL FLI4 a foreign predicate's argument)",
      "function PL_get_list_api(\n    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t\n)::Bool where {T}\n    valid_term_t(ld, l)", "function PL_get_list_api(\n    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t\n)::Bool where {T}\n    valid_user_term_t(ld, l)"),
    m("FLI4-get-list-no-h-check (KILL FLI4 PL_get_list_api)", 
      "    valid_user_term_t(ld, h)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)",
      "    nothing                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)"),
    m("FLI4-get-list-h-plain-check (KILL FLI4 a foreign predicate's argument)",
      "    valid_user_term_t(ld, h)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)",
      "    valid_term_t(ld, h)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)"),
    m("FLI4-get-list-no-t-check (KILL FLI4 PL_get_list_api)",
      "    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)",
      "    nothing                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)"),
    m("FLI4-get-list-t-plain-check (KILL FLI4 a foreign predicate's argument)",
      "    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)",
      "    valid_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)"),
    m("FLI4-get-list-order-h-t (KILL FLI4 PL_get_list_api)",
      "    valid_user_term_t(ld, h)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)",
      "    valid_user_term_t(ld, t)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, h)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)"),
    m("FLI4-get-list-order-l-h (KILL FLI4 PL_get_list_api)",
      "    valid_term_t(ld, l)                                 # valid_term_t(l)\n    valid_user_term_t(ld, h)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)",
      "    valid_user_term_t(ld, h)                                 # valid_term_t(l)\n    valid_term_t(ld, l)                            # valid_user_term_t(h)\n    valid_user_term_t(ld, t)                            # valid_user_term_t(t)\n    return PL_get_list(ld, l, h, t)"),
    m("FLI4-get-list-swapped-args (KILL FLI4 PL_get_list_api)",
      "    return PL_get_list(ld, l, h, t)\nend", "    return PL_get_list(ld, l, t, h)\nend"),
]
