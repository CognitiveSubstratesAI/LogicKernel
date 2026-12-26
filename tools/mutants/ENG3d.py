# ORIGINAL: ENG3's mutant list — no swipl-devel counterpart.
# tools/mutants/ENG3d.py — the mutation battery of ENG3, re-stacked on RDDICT (a52a43b; branch mutants/ENG3d; was ENG3b.py, ENG3.py) (audit D-0379, option 1: the foreign-environment check of pl-fli.c's
# API stubs `PL_new_term_ref`/`PL_new_term_refs` (pl-fli.c:535-550) split out of the LD forms (pl-fli.c:450-508) as
# upstream; src/pl-fli.jl `PL_new_term_ref`, `PL_new_term_refs` (the LD forms), `PL_new_term_ref_api`,
# `PL_new_term_refs_api` (the stubs), `_check_foreign_environment`; src/pl-wam.jl `query_answers` calls the stubs), run
# ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run), on the gate's SHA after Evidence.
# Format: tools/mutate_drive.py's (as MOD3b.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Each id names the row that kills it (KILL). Verdicts: written by the battery, not yet run.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the writer had no daemon):
# RE-FIT any that fmt rewraps. Every `old` was checked to occur exactly once at wip/eng3 5f56012 (a text count, no Julia).
# TARGETS (audit D-0238): every test file that exercises the mutated code, the step's own file first (a run stops at the
# first target that decides). TLD — the LD forms: test_query.jl, then every test file that calls PL_new_term_ref( or
# PL_new_term_refs( itself (`grep -rlE` over test/ at 5f56012, 127 files; at the re-stack f08167f rules_common.jl and index_testlib.jl are include-helpers with no @test and are NOT targets (D-0388); four more call them: test_bootpred3_swipl, test_debug_flag_swipl, test_event_swipl, test_halt_swipl; at the re-stack a52a43b two more, test_dict_preds_swipl and test_read_dict_swipl); every other file that runs a query reaches the
# LD forms through the engine's own ports too, and the first target decides each of TLD's mutants. TAPI — the stubs:
# test_query.jl, then the files that call query_answers (the only src caller of the stubs).
TLD = [
    "test/foreign/test_query.jl",
    "test/compile/test_body_code_swipl.jl",
    "test/compile/test_compiler_warnings_swipl.jl",
    "test/compile/test_decompile.jl",
    "test/compile/test_ssu_compile_swipl.jl",
    "test/core_lang/test_acyclic_cells.jl",
    "test/core_lang/test_arg_body_swipl.jl",
    "test/core_lang/test_arith_cells.jl",
    "test/core_lang/test_arith_swipl.jl",
    "test/core_lang/test_assert_cells.jl",
    "test/core_lang/test_at_body_swipl.jl",
    "test/core_lang/test_atom_table.jl",
    "test/core_lang/test_attvar_store.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/core_lang/test_attvar_words.jl",
    "test/core_lang/test_ball_cells.jl",
    "test/core_lang/test_between_swipl.jl",
    "test/core_lang/test_bindings.jl",
    "test/core_lang/test_bips.jl",
    "test/core_lang/test_blob.jl",
    "test/core_lang/test_bootpred3_swipl.jl",
    "test/core_lang/test_bootpred_swipl.jl",
    "test/core_lang/test_builtins_cells.jl",
    "test/core_lang/test_cleanup_swipl.jl",
    "test/core_lang/test_colon_body_swipl.jl",
    "test/core_lang/test_compare_cells.jl",
    "test/core_lang/test_compound_cells.jl",
    "test/core_lang/test_constant_words.jl",
    "test/core_lang/test_context_module_swipl.jl",
    "test/core_lang/test_copyterm_cells.jl",
    "test/core_lang/test_copyterm_swipl.jl",
    "test/core_lang/test_current_op_swipl.jl",
    "test/core_lang/test_cyclic_term_swipl.jl",
    "test/core_lang/test_debug_flag_swipl.jl",
    "test/core_lang/test_declare_destroy_swipl.jl",
    "test/core_lang/test_dict_preds_swipl.jl",
    "test/core_lang/test_default_term.jl",
    "test/core_lang/test_event_swipl.jl",
    "test/core_lang/test_exception.jl",
    "test/core_lang/test_export_import_swipl.jl",
    "test/core_lang/test_expr_functor.jl",
    "test/core_lang/test_findall_swipl.jl",
    "test/core_lang/test_fli_unify_cells.jl",
    "test/core_lang/test_fli_words.jl",
    "test/core_lang/test_format_swipl.jl",
    "test/core_lang/test_goal_clause.jl",
    "test/core_lang/test_gvar_swipl.jl",
    "test/core_lang/test_halt_swipl.jl",
    "test/core_lang/test_head_unify_swipl.jl",
    "test/core_lang/test_index_words.jl",
    "test/core_lang/test_local_stack.jl",
    "test/core_lang/test_mark_bar.jl",
    "test/core_lang/test_meta_predicate_swipl.jl",
    "test/core_lang/test_metacall.jl",
    "test/core_lang/test_metacall_control.jl",
    "test/core_lang/test_module_enum_swipl.jl",
    "test/core_lang/test_module_path.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_numbervars_cells.jl",
    "test/core_lang/test_occurs_cells.jl",
    "test/core_lang/test_occurs_check.jl",
    "test/core_lang/test_op_swipl.jl",
    "test/core_lang/test_p1_swipl.jl",
    "test/core_lang/test_p2_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_push_flag_swipl.jl",
    "test/core_lang/test_read_dict_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_lang/test_repeat_swipl.jl",
    "test/core_lang/test_rules_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
    "test/core_lang/test_same_term_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
    "test/core_lang/test_setarg_swipl.jl",
    "test/core_lang/test_slot_indirects.jl",
    "test/core_lang/test_slot_words.jl",
    "test/core_lang/test_sort_cells.jl",
    "test/core_lang/test_sortlist_swipl.jl",
    "test/core_lang/test_ssu_swipl.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_stack_overflow_swipl.jl",
    "test/core_lang/test_string_swipl.jl",
    "test/core_lang/test_style_check_swipl.jl",
    "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_tagged_ints.jl",
    "test/core_lang/test_term.jl",
    "test/core_lang/test_unifiable_cells.jl",
    "test/core_lang/test_unify.jl",
    "test/core_lang/test_unify_cells.jl",
    "test/core_lang/test_unify_swipl.jl",
    "test/core_lang/test_univ_cells.jl",
    "test/core_lang/test_var_identity.jl",
    "test/core_lang/test_variant_cells.jl",
    "test/core_lang/test_walks_cells.jl",
    "test/core_lang/test_with_output_to_swipl.jl",
    "test/core_lang/test_write_cells.jl",
    "test/core_lang/test_zero_exports.jl",
    "test/core_text/test_atom_text_swipl.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
    "test/core_text/test_float_write_swipl.jl",
    "test/core_text/test_io.jl",
    "test/core_text/test_op.jl",
    "test/core_text/test_read.jl",
    "test/core_text/test_read_positions_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_text/test_reader_cells.jl",
    "test/core_text/test_roundtrip_swipl.jl",
    "test/core_text/test_syntax.jl",
    "test/core_text/test_write_family_swipl.jl",
    "test/core_text/test_write_swipl.jl",
    "test/db/test_assert_swipl.jl",
    "test/db/test_clause_ref_swipl.jl",
    "test/db/test_clause_swipl.jl",
    "test/db/test_clause_variables.jl",
    "test/db/test_db.jl",
    "test/db/test_index_argv.jl",
    "test/db/test_nth_clause_swipl.jl",
    "test/db/test_record_swipl.jl",
    "test/db/test_retract_swipl.jl",
    "test/db/test_retractall_swipl.jl",
    "test/db/test_source_file_swipl.jl",
    "test/files/test_load_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_qlf_swipl.jl",
    "test/foreign/test_builtins_swipl.jl",
    "test/foreign/test_exceptions_swipl.jl",
    "test/foreign/test_query_answers.jl",
    "test/foreign/test_typetests_swipl.jl",
    "test/test_type_discipline.jl",
]
TAPI = [
    "test/foreign/test_query.jl",
    "test/core_lang/test_context_module_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_same_term_swipl.jl",
    "test/foreign/test_query_answers.jl",
    "test/foreign/test_readme_example.jl",
]
F = "src/pl-fli.jl"
W = "src/pl-wam.jl"
MUTANTS = [
    # ---- the wrong side: the LD forms checked again (the V4a DIVERGES back)
    dict(id="ENG3-1 PL_new_term_ref's LD form makes the check (KILL test_query.jl: the LD form at lTop after a "
            "deterministic last answer)", file=F, targets=TLD,
         old='''function PL_new_term_ref(ld::PL_local_data{T})::Int where {T}''',
         new='''function PL_new_term_ref(ld::PL_local_data{T})::Int where {T}
    _check_foreign_environment(ld, "PL_new_term_ref")'''),
    dict(id="ENG3-2 PL_new_term_refs's LD form makes the check (KILL test_query.jl: PL_new_term_refs(ld, 2) at lTop)",
         file=F, targets=TLD,
         old='''function PL_new_term_refs(ld::PL_local_data{T}, n::Int)::Int where {T}''',
         new='''function PL_new_term_refs(ld::PL_local_data{T}, n::Int)::Int where {T}
    _check_foreign_environment(ld, "PL_new_term_refs")'''),
    # ---- the stubs' check removed
    dict(id="ENG3-3 PL_new_term_ref_api makes no check (KILL test_query.jl: @test_throws _Q_NO_ENV_REF, two testsets)",
         file=F, targets=TAPI,
         old="fatalError(\"PL_new_term_ref(): …\")\n    _check_foreign_environment(ld, \"PL_new_term_ref\")",
         new="fatalError(\"PL_new_term_ref(): …\")\n    nothing"),
    dict(id="ENG3-4 PL_new_term_refs_api makes no check (KILL test_query.jl: @test_throws _Q_NO_ENV_REFS)",
         file=F, targets=TAPI,
         old='''    _check_foreign_environment(ld, "PL_new_term_refs")''',
         new='''    nothing'''),
    # ---- the stubs' texts (pl-fli.c:538, 547)
    dict(id="ENG3-5 PL_new_term_ref_api reports PL_new_term_refs's text (KILL test_query.jl: _Q_NO_ENV_REF's message)",
         file=F, targets=TAPI,
         old="fatalError(\"PL_new_term_ref(): …\")\n    _check_foreign_environment(ld, \"PL_new_term_ref\")",
         new="fatalError(\"PL_new_term_ref(): …\")\n    _check_foreign_environment(ld, \"PL_new_term_refs\")"),
    dict(id="ENG3-6 the check's text without its suffix (KILL test_query.jl: _Q_NO_ENV_REF, _Q_NO_ENV_REFS)",
         file=F, targets=TAPI,
         old='''        fatalError(ld, what * "(): No foreign environment")''',
         new='''        error(what)'''),
    # ---- the check's condition (pl-fli.c:537/546 `fli_context <= environment_frame`)
    dict(id="ENG3-7 the check refuses a foreign frame newer than the running frame (KILL test_query.jl: the stub after "
            "PL_open_foreign_frame above a query's frame)", file=F, targets=TAPI,
         old='''    if env != 0 && ld.fliframes[ld.fli_context].base <= ld.frames[env].base''',
         new='''    if env != 0 && ld.fliframes[ld.fli_context].base >= ld.frames[env].base'''),
    # ---- the LD forms themselves
    dict(id="ENG3-8 PL_new_term_ref's LD form makes two references in the state the API stub refuses (no foreign frame newer "
            "than the running Prolog frame; the mutation is not reached while the data boots, where no frame runs — "
            "an extra reference at boot broke setup's attvar-slot @assert, D-0391; KILL test_query.jl: == t0 && "
            "lTop == t0 + 1, the row after the stubs' fatalError rows)",
         file=F, targets=TLD,
         old='''    return new_term_ref(ld)''',
         new='''    if ld.environment_frame != 0 && ld.fliframes[ld.fli_context].base <= ld.frames[ld.environment_frame].base
        new_term_ref(ld)
    end
    return new_term_ref(ld)'''),
    dict(id="ENG3-9 PL_new_term_ref's LD form does not make room first (KILL: a row that grows the local stack through a "
            "term reference — KILL test_local_stack.jl \"term references\": a reference made at lMax grows the stack, and at the limit "
            "returns 0 with the stack overflow pending; run in-tree, caught at the first of the two)",
         file=F, targets=TLD,
         old='''function PL_new_term_ref(ld::PL_local_data{T})::Int where {T}
    if !ensureLocalSpace(ld, 1)''',
         new='''function PL_new_term_ref(ld::PL_local_data{T})::Int where {T}
    if false'''),
    dict(id="ENG3-10 PL_new_term_refs_api makes one reference for n (KILL test_query.jl: lTop == r2 + 2; "
            "test_query_answers.jl: an arity-2 goal's arguments)", file=F, targets=TAPI,
         old='''    return PL_new_term_refs(ld, n)''',
         new='''    return PL_new_term_ref(ld)'''),
    # ---- the host's entry through the LD forms: equivalent
    dict(id="ENG3-11 query_answers takes its goal reference through the LD form", file=W, targets=TAPI,
         old='''    t = PL_new_term_ref_api(db)''',
         new='''    t = PL_new_term_ref(db)''',
         equivalent="query_answers opens a foreign frame on the line before (src/pl-wam.jl query_answers, "
                    "`fid = PL_open_foreign_frame(db)`), so fli_context is newer than any running frame and the "
                    "stub's check passes there always; the stub then calls the same LD form (read, not run); "
                    "foreign-env check mirror (pl-fli.c PL_new_term_ref fatalError); pure read; fli frame opened at pl-wam.jl:1140 is newer "
                    "than the environment frame, so the check cannot fire; probe: 10046 reached per type, 0 raises, 3 types (D-1259 (1), "
                    "evidence/GATE-B/stepC_eng3_11.md)"),
]

# THE BASELINE (audit D-1250 (4), option (a)). The unmutated run starts a fresh process per file (package load ~105 s each): the 131 files of
# TLD alone are ~3.8 h against the baseline job's 100 minutes, so a baseline over TLD + TAPI can never finish (probe, 132/132 files exit 0
# alone, 67.4 min warm: evidence/GATE-B/eng3d_probe_b7.tsv). `mutate_ci.py plan` refuses a mutant target outside TARGETS, so the rows that
# named all of TLD name the files THEIR OWN ID calls the kill (`KILL test_x.jl`), looked up in TLD, and TARGETS is the union of every mutant's
# own targets, in the order TLD + TAPI list them: computed here, none typed. The TAPI rows keep TAPI, ENG3-11 (declared equivalent) too.
# D-1253 (2): if ENG3-1, -2, -8 or -9 does not read caught, it is judged at the FULL 131-file TLD set (per-file shards), never declared equivalent or open from this narrow run.
import re as _re
for _m in MUTANTS:
    if _m["targets"] is TLD:
        _k = _re.findall(r"test_\w+\.jl", _m["id"])
        _m["targets"] = [t for t in TLD if t.rsplit("/", 1)[-1] in _k]
        assert len(_m["targets"]) == len(set(_k)) > 0, _m["id"]
_ALL = TLD + [t for t in TAPI if t not in TLD]
TARGETS = [t for t in _ALL if any(t in _m["targets"] for _m in MUTANTS)]   # the baseline's (mutate_ci.py plan reads TARGETS)
if __name__ == "__main__":
    print("ENG3d baseline TARGETS: %d files (was %d)" % (len(TARGETS), len(_ALL)))
    print("\n".join(TARGETS))
