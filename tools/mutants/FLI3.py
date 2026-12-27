# ORIGINAL: FLI3's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/FLI3.py - the mutation battery of FLI3: PL_free_term_ref and the 16 API stubs `<name>_api` of pl-fli.c
# (src/pl-fli.jl: the gate `valid_*` of each stub, its order, the LD form it calls). Format: tools/mutate_drive.py's: `id`, `file`,
# `old` (must occur EXACTLY once), `new`, `targets`. KILL names the testsets of test/core_lang/test_fli3_swipl.jl EXPECTED to
# fail (by the first words of the testset): nothing was compiled or run, the verdicts are the battery's. Every `old` was counted
# to occur exactly once in its file (tools: mutchk.py). A stub's `old` is its signature line plus the start of its first body line
# (the body lines repeat from stub to stub; the signature is unique), the rest of the body line is a comment and stays.
# TARGETS (audit D-0238): every test file that exercises src/pl-fli.jl's term-reference and getter code: this one, FLI2's (the
# gate the stubs call), NEXT10's (the check_* messages), test_fli_cla_wb.jl and test_fli_words.jl (the LD forms the stubs call).
# The stubs have no caller but this file; PL_free_term_ref is the kernel's own too (the other files call it through their ports).
# Not mutated: PL_get_bool <-> PL_get_stdbool, PL_get_int64 <-> PL_get_long <-> PL_get_intptr (one function each in the kernel,
# `PL_get_bool = PL_get_stdbool`, `PL_get_int64 = PL_get_long`, `PL_get_intptr = PL_get_long`: the swap is no edit).
M = "test/core_lang/test_fli3_swipl.jl"
TARGETS = [
    M,
    "test/core_lang/test_fli2_swipl.jl",
    "test/core_lang/test_fli_next10_swipl.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_fli_words.jl",
    "test/core_lang/test_fli_left8_wb.jl",
]
T = TARGETS
F = "src/pl-fli.jl"


def m(i, old, new, file=F, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


# one-handle stubs: (short name, signature line, the handle argument)
ONE = [
    ("reset", "function PL_reset_term_refs_api(ld::PL_local_data{T}, r::Int)::Nothing where {T}", "r"),
    ("copy", "function PL_copy_term_ref_api(ld::PL_local_data{T}, from::Int)::Int where {T}", "from"),
    ("get-bool", "function PL_get_bool_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Bool} where {T}", "t"),
    ("get-stdbool", "function PL_get_stdbool_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Bool} where {T}", "t"),
    ("get-atom", "function PL_get_atom_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, T} where {T}", "t"),
    ("get-integer", "function PL_get_integer_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}", "t"),
    ("get-long", "function PL_get_long_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}", "t"),
    ("get-int64", "function PL_get_int64_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}", "t"),
    ("get-uint64-ex", "function PL_get_uint64_ex_api(\n    ld::PL_local_data{T}, t::term_t\n)::Union{Nothing, UInt64} where {T}", "t"),
    ("get-intptr", "function PL_get_intptr_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}", "t"),
    ("get-pointer", "function PL_get_pointer_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}", "t"),
    ("get-name-arity", "function PL_get_name_arity_sz_api(\n    ld::PL_local_data{T}, t::term_t\n)::Union{Nothing, Tuple{T, Int}} where {T}\n    valid_term_t(ld, t)", "t"),
]

MUTANTS = []
for name, sig, h in ONE:
    if name == "get-name-arity":
        old = sig
        drop = "function PL_get_name_arity_sz_api(\n    ld::PL_local_data{T}, t::term_t\n)::Union{Nothing, Tuple{T, Int}} where {T}\n    nothing"
        swap = "function PL_get_name_arity_sz_api(\n    ld::PL_local_data{T}, t::term_t\n)::Union{Nothing, Tuple{T, Int}} where {T}\n    valid_user_term_t(ld, t)"
    else:
        old = sig + "\n    valid_term_t(ld, %s)" % h
        drop = sig + "\n    nothing"
        swap = sig + "\n    valid_user_term_t(ld, %s)" % h
    MUTANTS.append(m("FLI3-%s-no-gate (KILL FLI3 a bad handle)" % name, old, drop))
for name in ("reset", "copy", "get-atom", "get-uint64-ex", "get-name-arity"):
    for n, sig, h in ONE:
        if n == name:
            old = sig if n == "get-name-arity" else sig + "\n    valid_term_t(ld, %s)" % h
            if n == "get-name-arity":
                new = "function PL_get_name_arity_sz_api(\n    ld::PL_local_data{T}, t::term_t\n)::Union{Nothing, Tuple{T, Int}} where {T}\n    valid_user_term_t(ld, t)"
            else:
                new = sig + "\n    valid_user_term_t(ld, %s)" % h
            MUTANTS.append(m("FLI3-%s-user-check (KILL FLI3 a foreign predicate's argument)" % name, old, new))

# the free
FREE = "function PL_free_term_ref_api(ld::PL_local_data{T}, ref::Int)::Nothing where {T}"
MUTANTS += [
    m("FLI3-free-api-no-gate (KILL FLI3 a bad handle, FLI3 PL_free_term_ref)",
      FREE + "\n    valid_user_term_t(ld, ref)", FREE + "\n    nothing"),
    m("FLI3-free-api-plain-check (KILL FLI3 a foreign predicate's argument)",
      FREE + "\n    valid_user_term_t(ld, ref)", FREE + "\n    valid_term_t(ld, ref)"),
    m("FLI3-free-top-test (KILL FLI3 PL_free_term_ref)",
      "    if p + 1 == ld.lTop\n        lowerLTop!(ld, p)  ", "    if p == ld.lTop\n        lowerLTop!(ld, p)  "),
    m("FLI3-free-lowers-wrong (KILL FLI3 PL_free_term_ref)",
      "        lowerLTop!(ld, p)                                   # lTop = (LocalFrame)p",
      "        lowerLTop!(ld, p + 1)                                   # lTop = (LocalFrame)p"),
    m("FLI3-free-size-kept (KILL FLI3 PL_free_term_ref)",
      "        ld.fliframes[ld.fli_context].size -= 1              # fr->size--",
      "        ld.fliframes[ld.fli_context].size -= 0              # fr->size--"),
    m("FLI3-free-min-inverted (KILL FLI3 PL_free_term_ref)",
      "if f.no_free_before < 0 || i < f.no_free_before", "if f.no_free_before < 0 || i > f.no_free_before"),
    m("FLI3-free-min-initial-dropped (KILL FLI3 PL_free_term_ref)",
      "if f.no_free_before < 0 || i < f.no_free_before", "if i < f.no_free_before"),
    m("FLI3-free-min-never-set (KILL FLI3 PL_free_term_ref)",
      "            f.no_free_before = i\n        end\n        ld.slots[p + 1] = word(",
      "            f.no_free_before = -1\n        end\n        ld.slots[p + 1] = word("),
    m("FLI3-free-index-from-base (KILL FLI3 PL_free_term_ref)",
      "i = p - (f.base + SIZEOF_FLIFRAME)\n        if f.no_free_before", "i = p - f.base\n        if f.no_free_before"),
    m("FLI3-free-no-freed-mark (KILL FLI3 PL_free_term_ref)",
      '        ld.slots[p + 1] = word(builtin_atom("term_t_free")) # *p = ATOM_term_t_free',
      '        ld.slots[p + 1] = ld.slots[p + 1] # *p = ATOM_term_t_free'),
    m("FLI3-free-call-ld-form-skipped (KILL FLI3 PL_free_term_ref)",
      FREE + "\n    valid_user_term_t(ld, ref)                  # valid_user_term_t(ref)\n    return PL_free_term_ref(ld, ref)",
      FREE + "\n    valid_user_term_t(ld, ref)                  # valid_user_term_t(ref)\n    return nothing"),
]

# the LD form each getter stub calls
for name, a, b in (
    ("bool", "    return PL_get_bool(ld, t)", "    return PL_get_integer(ld, t)"),
    ("stdbool", "    return PL_get_stdbool(ld, t)", "    return PL_get_bool(ld, t) === true ? false : nothing"),
    ("atom", "    return PL_get_atom(ld, t)", "    return nothing"),
    ("long", "    return PL_get_long(ld, t)", "    return PL_get_integer(ld, t)"),
    ("int64", "    return PL_get_int64(ld, t)", "    return PL_get_integer(ld, t)"),
    ("intptr", "    return PL_get_intptr(ld, t)", "    return PL_get_integer(ld, t)"),
    ("pointer", "    return PL_get_pointer(ld, t)", "    return PL_get_integer(ld, t)"),
    ("integer", "    return PL_get_integer(ld, t)", "    return PL_get_long(ld, t)"),
    ("name-arity", "    return PL_get_name_arity(ld, t)", "    return PL_get_functor(ld, t)"),
):
    MUTANTS.append(m("FLI3-%s-wrong-ld-form (KILL FLI3 getter stubs)" % name, a, b))
MUTANTS += [
    m("FLI3-uint64-ex-no-raise (KILL FLI3 getter stubs)",
      "    return pl_get_uint64(ld, t, true)", "    return pl_get_uint64(ld, t, false)"),
    m("FLI3-uint64-ex-wrong-ld-form (KILL FLI3 getter stubs)",
      "    return pl_get_uint64(ld, t, true)", "    return PL_get_uint64(ld, t)"),
]

# the functor
NF = "function PL_new_functor_sz_api(ld::PL_local_data{T}, name::T, arity::Int)::UInt64 where {T}"
MUTANTS += [
    m("FLI3-new-functor-no-init (KILL FLI3 PL_new_functor_sz_api)",
      NF + "\n    initFunctors!(ld.functors)", NF + "\n    nothing"),
    m("FLI3-new-functor-wrong-arity (KILL FLI3 PL_new_functor_sz_api)",
      "    return PL_new_functor_sz(ld, name, arity)\nend\n\n# PORT: pl-fli.c PL_cons_functor as PL_cons_functor_api",
      "    return PL_new_functor_sz(ld, name, arity + 1)\nend\n\n# PORT: pl-fli.c PL_cons_functor as PL_cons_functor_api"),
]

# cons_functor and cons_list
CF = "    ld::PL_local_data{T}, h::term_t, fd::word, a::Vararg{term_t, N}\n)::Bool where {T, N}\n"
CL = "    ld::PL_local_data{T}, l::term_t, head::term_t, tail::term_t\n)::Bool where {T}\n    valid_term_t(ld, l)"
MUTANTS += [
    m("FLI3-cons-functor-no-h-check (KILL FLI3 PL_cons_functor_api)",
      CF + "    valid_term_t(ld, h)", CF + "    nothing"),
    m("FLI3-cons-functor-h-user-check (KILL FLI3 a foreign predicate's argument)",
      CF + "    valid_term_t(ld, h)", CF + "    valid_user_term_t(ld, h)"),
    m("FLI3-cons-functor-no-fd-check (KILL FLI3 PL_cons_functor_api)",
      "    valid_functor_t(ld, fd)                             # valid_functor_t(fd)\n    return PL_cons_functor(ld, h, fd, a...)",
      "    nothing                             # valid_functor_t(fd)\n    return PL_cons_functor(ld, h, fd, a...)"),
    m("FLI3-cons-functor-fd-atom-check (KILL FLI3 PL_cons_functor_api)",
      "    valid_functor_t(ld, fd)                             # valid_functor_t(fd)\n    return PL_cons_functor(ld, h, fd, a...)",
      "    valid_atom_t(ld, fd)                             # valid_functor_t(fd)\n    return PL_cons_functor(ld, h, fd, a...)"),
    m("FLI3-cons-functor-order (KILL FLI3 PL_cons_functor_api)",
      CF + "    valid_term_t(ld, h)                                 # valid_term_t(h)\n    valid_functor_t(ld, fd)",
      CF + "    valid_functor_t(ld, fd)                                 # valid_term_t(h)\n    valid_term_t(ld, h)"),
    m("FLI3-cons-functor-args-reversed (KILL FLI3 PL_cons_functor_api)",
      "    return PL_cons_functor(ld, h, fd, a...)", "    return PL_cons_functor(ld, h, fd, reverse(a)...)"),
    m("FLI3-cons-list-no-l-check (KILL FLI3 PL_cons_list_api)",
      CL, CL.replace("    valid_term_t(ld, l)", "    nothing")),
    m("FLI3-cons-list-l-user-check (KILL FLI3 a foreign predicate's argument)",
      CL, CL.replace("    valid_term_t(ld, l)", "    valid_user_term_t(ld, l)")),
    m("FLI3-cons-list-no-head-check (KILL FLI3 PL_cons_list_api)",
      "    valid_term_t(ld, head)", "    nothing"),
    m("FLI3-cons-list-no-tail-check (KILL FLI3 PL_cons_list_api)",
      "    valid_term_t(ld, tail)", "    nothing"),
    m("FLI3-cons-list-order-head-tail (KILL FLI3 PL_cons_list_api)",
      "    valid_term_t(ld, head)                              # valid_term_t(head)\n    valid_term_t(ld, tail)",
      "    valid_term_t(ld, tail)                              # valid_term_t(head)\n    valid_term_t(ld, head)"),
    m("FLI3-cons-list-order-l-head (KILL FLI3 PL_cons_list_api)",
      "    valid_term_t(ld, l)                                 # valid_term_t(l)\n    valid_term_t(ld, head)",
      "    valid_term_t(ld, head)                                 # valid_term_t(l)\n    valid_term_t(ld, l)"),
    m("FLI3-cons-list-swapped-args (KILL FLI3 PL_cons_list_api)",
      "    return PL_cons_list(ld, l, head, tail)", "    return PL_cons_list(ld, l, tail, head)"),
]
