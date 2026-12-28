"""Mutants of S13ERRFIX1 (answers that differed from swipl 11.1.0 on the same goals)."""

T = "test/core_lang/test_s13errfix1_swipl.jl"
PROP = [T, "test/core_lang/test_thr_a3_class_a_swipl.jl", "test/core_lang/test_thr_t7_class_a_swipl.jl", "test/core_lang/test_thr_t13_class_a_swipl.jl",
        "test/core_text/test_locale_swipl.jl"]
TARGETS = sorted(set(PROP))

MUTANTS = [
    dict(id="S13ERRFIX1-M1 get_prop_def reads a text name only: `[]` is a type error (KILL the `[]` rows)", file="src/pl-thread.jl", targets=PROP,
         old="    na = PL_get_functor(ld, t)                           # a reserved symbol (`[]`)",
         new="    na = PL_get_name_arity(ld, t)                        # a reserved symbol (`[]`)"),
]
