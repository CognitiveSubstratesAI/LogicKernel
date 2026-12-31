# ORIGINAL: EVID2's mutant list — not an upstream file.
# tools/mutants/EVID2.py — EVID2 (audit D-1443) wrote no definition: the rows of test/core_lang/test_evid2.pl are evidence for names the
# kernel replaces by a Julia construct. These mutants are on that EXISTING code (flag/3's value store, '$destroy_module'/1, the
# attributed-variable test of variant_sha1/2, the variant node walk, the transaction discard), proving the rows sensitive to the
# replacements. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once: counted with python3 -I at wip/evid2),
# `new`, optional `equivalent` (file:line reason) and `targets`. Run ONCE, in CI. Verdicts: written by the battery, not yet run.
# TARGETS (audit D-0238): test_evid2.jl plus every older test that calls the mutated code.
T_FLAG = ["test/core_lang/test_evid2.jl", "test/core_lang/test_set_flag_swipl.jl"]
T_MOD = ["test/core_lang/test_evid2.jl", "test/core_lang/test_module_swipl.jl", "test/core_lang/test_module_enum_swipl.jl"]
T_HASH = ["test/core_lang/test_evid2.jl", "test/core_lang/test_term_hash_pred_swipl.jl"]
T_VAR = ["test/core_lang/test_evid2.jl", "test/core_lang/test_variant_cells.jl", "test/core_lang/test_variant_swipl.jl"]
T_TR = ["test/core_lang/test_evid2.jl", "test/core_lang/test_transaction_swipl.jl"]
MUTANTS = [
    dict(id='EVID2-F1 flag/3 stores an integer one too large (KILL t30)',
         file='src/pl-flag.jl', targets=T_FLAG,
         old='f.i = n.i                               # f->value.i = n.value.i',
         new='f.i = n.i + 1'),
    dict(id='EVID2-F2 flag/3 stores a float one too large (KILL t30)',
         file='src/pl-flag.jl', targets=T_FLAG,
         old='f.f = n.f                               # f->value.f = n.value.f',
         new='f.f = n.f + 1.0'),
    dict(id='EVID2-F3 flag/3 names a bignum a type error, not a representation error (KILL t29)',
         file='src/pl-flag.jl', targets=T_FLAG,
         old='elseif n.type === V_MPZ                         # case V_MPZ',
         new='elseif false                                    # case V_MPZ'),
    dict(id='EVID2-F4 flag/3 returns a float one too large as the old value (KILL t30)',
         file='src/pl-flag.jl', targets=T_FLAG,
         old='PL_unify_float(ld, value, f.f)              # PL_unify_float(value, f->value.f)',
         new='PL_unify_float(ld, value, f.f + 1.0)'),
    dict(id='EVID2-M1 $destroy_module/1 destroys a module that is not temporary (KILL t19)',
         file='src/pl-modul.jl', targets=T_MOD,
         old=(
             "if sym_key(m.class) == sym_key(mk_sym(T, :temporary))\n"
             "            rc = destroyTemporaryModule(gd, ld, m)"
         ),
         new="if true\n            rc = destroyTemporaryModule(gd, ld, m)"),
    dict(id='EVID2-M2 $destroy_module/1 fails after destroying (KILL t19)',
         file='src/pl-modul.jl', targets=T_MOD,
         old="            return rc ? FTRUE : FFALSE\n        else\n            releaseModule",
         new="            return FFALSE\n        else\n            releaseModule"),
    dict(id='EVID2-H1 variant_sha1/2 accepts one attributed variable (KILL t21)',
         file='src/pl-termhash.jl', targets=T_HASH,
         old='        if n > 0\n            PL_error(ld, ERR_TYPE, mk_sym(T, :free_of_attvar), A1)',
         new='        if n > 1\n            PL_error(ld, ERR_TYPE, mk_sym(T, :free_of_attvar), A1)'),
    dict(id='EVID2-V1 the variant walk returns the end of a class chain as 0 (KILL t4, t5)',
         file='src/pl-variant.jl', targets=T_VAR,
         old='        i == 0 && return k',
         new='        i == 0 && return i'),
    dict(id='EVID2-T1 a discarded transaction keeps the clauses it asserted (KILL t33)',
         file='src/pl-transaction.jl', targets=T_TR,
         old='                    retract_clause!(gd, ld, cl, cl.generation_created)',
         new='                    nothing'),
]

TARGETS = sorted(set(T_FLAG) | set(T_MOD) | set(T_HASH) | set(T_VAR) | set(T_TR))
