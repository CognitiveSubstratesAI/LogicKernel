# UPTA: mutants of the repairs found by upstream's test files (test/core_lang/test_upta_swipl.jl). Each `old` matches exactly once.
TARGETS = ["test/core_lang/test_upta_swipl.jl"]
P = "src/pl-list.jl"
MUTANTS = [
    dict(id="UPTA-1 extract_key takes a dict for a plain compound (KILL t0, t1: type_error(dict, ...))", file=P,
         old="if is_dict_term(ld, k, w)                   # termIsDict(*p1)",
         new="if false                                    # termIsDict(*p1)"),
    dict(id="UPTA-2 an integer dict key is looked up as an untagged word (KILL t4)", file=P,
         old="kw = key isa Int ? consInt(key) : _atom_word!(ld, key)",
         new="kw = key isa Int ? word(key) : _atom_word!(ld, key)"),
    dict(id="UPTA-3 a missing dict key is named an argument (KILL t2, t6)", file=P,
         old="PL_existence_error3(ld, mk_sym(T, :key), ant, err_t)",
         new="PL_existence_error3(ld, mk_sym(T, :argument), ant, err_t)"),
]
