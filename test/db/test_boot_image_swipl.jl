# ORIGINAL: LB4 b2's T1, T3 and H12 gates, the boot image (loader_boot design §6 T1 and T3, H12) — upstream's boot compilation is the command src/CMakeLists.txt:357-361 runs (`swipl --home=HOME -q -O -o boot.prc -b HOME/boot/init.pl`); swipl-devel has no test of its boot image's tables.
# test/db/test_boot_image_swipl.jl — T1 THE PREDICATES, T3 THE SOURCE FILES, H12 NO ATTRIBUTED VARIABLE IN A CLAUSE:
#   * the kernel's side is the booted database `PL_global_data{T}()` (src/pl-global.jl: a copy of the booted template),
#     read by src/boot_image.jl's `boot_image_predicates` (T1) and `boot_image_source_files` (T3), each row printed in
#     the text of the oracle's driver, and BOTH sides read back by ONE parser (`_bi_parse`);
#   * the oracle is test_boot_image_swipl_rows.out: swipl's own boot from source, with test_boot_image_swipl_rows.pl as
#     a second file of the boot command (pl-qlf.c:4784-4806 compileFileList), whose last directive prints the rows once
#     the boot files are loaded (the driver's header says how it was run). With `swipl` on PATH the command is run again
#     here and its output must equal the .out byte for byte;
#   * T1 compares the rows of `system` and of every module whose file is a boot file: a row per predicate DEFINED there
#     (current_predicate/2 with the module bound is syspred.pl:711-715 generate_current_predicate: `defined` = 1, the
#     kernel's `defined` column), not imported; columns dynamic, foreign, system (P_LOCKED), iso, transparent, meta,
#     public, exported, number_of_clauses (`none` where upstream's attribute fails, pl-proc.c:3648-3658);
#   * T3 compares the boot files in '$time_source_file'/3 order: type, load_count, number_of_clauses, reloading,
#     from_state (true during a boot: pl-srcfile.c:310 `GD->bootsession&1`, ported at src/pl-srcfile.jl:46), modules;
#   * H12 (loader_boot.md H12: once expand.pl's '$expand_term'/4 is in, a loaded clause's variables carry attributes
#     while it is compiled): every clause of those modules decompiled by clause/2 carries no attributed variable
#     (term_attvars/2 == []), none raises, and the static clauses counted equal T1's static clause sum, on each side;
#   * non-vacuity: both sides over 1000 rows, the common rows over 1000, the module sets equal and over 20.
# DIVERGES (each with its upstream line; the rows below rewrite the ORACLE's row to what upstream's own build with that
# configuration answers, so the kernel is compared with that):
#   * `threads` is false in the kernel (audit D-0354 item 3: upstream's MULTI_THREADED=OFF build,
#     pl-prologflag.c:2620-2622; src/os/pl-prologflag.jl:1722): init.pl:2557-2564, 2720-2741, 2754-2785 and
#     toplevel.pl:560-582 compile their single-thread branches, and load.pl:78-80 does not consult boot/threads.pl
#     (FLAG F6: the same ruling, the audit's nod);
#   * `open_shared_object` is undefined in the kernel (audit D-0151 item 6: a build without O_DYNAMIC_EXTENSIONS,
#     pl-prologflag.c:2593-2606; src/os/pl-prologflag.jl:34-36): syspred.pl:485-493 and 497-548 are skipped, so
#     unload_file_/1 keeps one clause (FLAG F8: the boot-file consequence of D-0151). The `elif` of :549-589 is taken
#     (`current_predicate('$activate_static_extension'/1)`: FILESEX-1 defines it, src/pl-load.jl): it defines
#     use_foreign_library/1, use_foreign_library_noi/1, current_foreign_library/2, one clause of the dynamic
#     system:'$foreign_registered'/2 and the dynamic loading/1 and foreign_predicate/2; use_foreign_library/2 and
#     ensure_shlib/0 stay undefined.
# The five `'$wrap$…'` closures that tabling.pl:2356 and :2407-2411 `:- table` make through wrap_predicate (pl-wrap.c
# assert_wrapper, landed with TAB1-min) exist on BOTH sides since pl-wrap.c landed: the oracle lists them (they are rows of
# the .out) and the kernel compares them as any row (the earlier KNOWN DIFFERENCE LD12, "`:- table` raises in the kernel", is gone).
# The `_BI_KERNEL_*` pins below are the first booted run's (LB4 b2 gate, slice 6), each entry with its cause and owner.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_bis(x) = lk_sym(_BI, Symbol(x))
_bie(f, xs::_BI...) = LK.mk_expr(_BI, _BI[_bis(f), xs...])
_biv(i) = lk_var(_BI, UInt64(i))

const _BI_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _BI_OUT = joinpath(@__DIR__, "test_boot_image_swipl_rows.out")
const _BI_DRIVER = joinpath(@__DIR__, "test_boot_image_swipl_rows.pl")

# ---- ONE text for a row (the driver's `format/2` lines) and ONE parser for both sides
_bi_codes(s::AbstractString)::String = "[" * join(Int.(collect(s)), ",") * "]"
_bi_text(c::AbstractString)::String =
    c == "[]" ? "" : String(Char.(parse.(Int, split(c[2:(end - 1)], ","))))
_bi_b(x::Bool)::Char = x ? '1' : '0'

"The kernel's T1 row in the driver's text: `t1 MODULE NAME ARITY FLAGS CLAUSES` (test_boot_image_swipl_rows.pl:29)."
function _bi_t1_line(r::LK.BootImagePredicate)::String
    fl = String(
        [_bi_b(r.dynamic), _bi_b(r.foreign), _bi_b(r.locked), _bi_b(r.iso),
        _bi_b(r.transparent), _bi_b(r.meta), _bi_b(r.public), _bi_b(r.exported)]
    )
    nc = r.number_of_clauses === nothing ? "none" : string(r.number_of_clauses)
    return "t1 $(_bi_codes(r.module_name)) $(_bi_codes(r.name)) $(r.arity) $fl $nc"
end

"The kernel's T3 row in the driver's text: `t3 FILE TYPE LOADS CLAUSES RELOADING FROM_STATE [MODULES]` (rows.pl:36)."
function _bi_t3_line(r::LK.BootImageSourceFile, bootdir::String)::String
    mods = "[" * join(("'" * m * "'" for m in sort(r.modules)), ",") * "]"
    return join(
        [
            "t3", r.name[(length(bootdir) + 1):end], string(r.type), string(r.load_count),
            string(r.number_of_clauses), string(r.reloading), string(r.from_state), mods
        ],
        " "
    )
end

const _BiKey = Tuple{String, String, Int}
const _BiT1 = Tuple{String, Union{Nothing, Int}}        # (the eight flags, number_of_clauses)

"ONE parser for both sides: T1 as a Dict by (module, name, arity), T3 as its rows in order, modules unquoted."
function _bi_parse(lines::Vector{String})
    t1 = Dict{_BiKey, _BiT1}()
    t3 = Vector{Tuple{String, String, Int, Int, String, String, Vector{String}}}()
    for l in lines
        p = split(l, ' '; limit=8)
        if p[1] == "t1"
            @assert length(p) == 6 l
            key = (_bi_text(p[2]), _bi_text(p[3]), parse(Int, p[4]))
            @assert !haskey(t1, key) l
            t1[key] = (String(p[5]), p[6] == "none" ? nothing : parse(Int, p[6]))
        elseif p[1] == "t3"
            @assert length(p) == 8 l
            ms = if p[8] == "[]"
                String[]
            else
                [strip(m, '\'') for m in split(p[8][2:(end - 1)], ",")]
            end
            push!(
                t3,
                (
                    String(p[2]),
                    String(p[3]),
                    parse(Int, p[4]),
                    parse(Int, p[5]),
                    String(p[6]),
                    String(p[7]),
                    sort(String.(ms))
                )
            )
        else
            error("test_boot_image_swipl: a line that is no row: $l")
        end
    end
    return t1, t3
end

# ---- the oracle's rows rewritten to the kernel's configuration (the DIVERGES of the header; `nothing` = undefined there)
const _BI_T1_CONFIG = Dict{_BiKey, Union{Nothing, Int}}(
    # threads false (D-0354 item 3)
    ("system", "\$error_count", 2) => 1,                # init.pl:2557-2564: the thread_statistics clause is skipped
    ("system", "\$mt_load_file", 4) => 2,               # init.pl:2720-2741: the queue clause skipped, the else one taken
    ("system", "\$mt_start_load", 3) => nothing,        # init.pl:2754-2785: the block is skipped whole
    ("system", "\$mt_do_load", 5) => nothing,
    ("system", "\$mt_end_load", 1) => nothing,
    ("\$toplevel", "main_thread_init", 0) => 1,         # toplevel.pl:560-582: the else clause only
    # a dynamic fact per file load_files/2 loads (init.pl:3204-3225 `'$assert_load_context_module'`; init.pl itself is
    # compiled by compileFile, not load_files): swipl's 24 include boot/threads.pl, which load.pl:78-80 leaves out (FLAG F6)
    ("system", "\$load_context_module", 3) => 23,
    # open_shared_object undefined (D-0151 item 6; FLAG F8)
    ("\$syspreds", "unload_file_", 1) => 1,             # syspred.pl:485-493: the shlib clause is skipped
    ("\$syspreds", "use_foreign_library", 2) => nothing,     # syspred.pl:497-548 only
    ("\$syspreds", "ensure_shlib", 0) => nothing,
    # the elif of syspred.pl:549-589: :573-578 adds one clause to the dynamic hook (use_foreign_library/1 and
    # use_foreign_library_noi/1 of :554-569 have the oracle's flags and clause count: no row here)
    ("system", "\$foreign_registered", 2) => 1
)
# the rows only the kernel's configuration has (`_bi_key_line` text, sorted): the elif of syspred.pl:549-589 and the
# static-extension entry predicate (pl-load.c, under O_STATIC_EXTENSIONS; swipl's build has shared objects)
const _BI_CONFIG_ONLY = String[
    "\$syspreds:current_foreign_library/2",             # syspred.pl:584-585
    "\$syspreds:foreign_predicate/2",                   # syspred.pl:560 (dynamic)
    "\$syspreds:loading/1",                             # syspred.pl:559 (dynamic)
    "system:\$activate_static_extension/1"              # src/pl-load.jl
]
# T3: (file => the change of its number_of_clauses in the kernel's configuration, `nothing` = not loaded): the static
# clauses of the rows above, by file (dynamic facts asserted at run time are no clause of a file)
const _BI_T3_CONFIG = Dict{String, Union{Nothing, Int}}(
    "threads.pl" => nothing,       # load.pl:78-80 (FLAG F6)
    "init.pl" => -11,              # '$error_count' -1, '$mt_load_file' -1, '$mt_start_load'/'$mt_do_load'/'$mt_end_load' -9
    "toplevel.pl" => -1,           # main_thread_init -1
    "syspred.pl" => -2             # unload_file_ -1; :497-548 skipped -5 (use_foreign_library/1,2, _noi, ensure_shlib/0 x2); :549-589 +4
)
# The oracle's row of '$directive_mode_store'/1 (1 clause) is read INSIDE the driver's directive (init.pl:1741-1743);
# the kernel's after the boot. Kept as swipl's (verified on the kernel at the LB4 b2 gate, 2026-11-04).

# ---- THE KERNEL'S PINS (LB4 b2 gate, slice 6: the booted run, reference; each with its cause and owner; every list only shrinks).
# Upstream lines at swipl-devel cbf4e189. The earlier "tabling chain" pins (tabling.pl's load ending at :2356, topvars.pl never
# loaded) are gone: the whole boot loads, T3 lists the same 24 files.
const _BI_KERNEL_ONLY = String[]          # rows the kernel defines that swipl's boot image does not (`t1` lines): none since WHEN2
# removed the AV8 stand-in (`system:when/2`, `system:trigger_first/2`: library/when.pl is autoloaded)
# swipl's Prolog (foreign 0) rows the kernel lacks after the config rewrite, sorted, as the guard compares: none since TR4 made
# system:trie_gen_compiled/2,3 in `initTries!(gd)` (pl-trie.c:5233-5243, supervisor code, no clauses)
const _BI_KERNEL_MISSING_PROLOG = String[]
# rows on both sides whose columns differ: "KEY swipl-flags swipl-clauses kernel-flags kernel-clauses". THR-T15 (2026-12-06): three thread-local
# predicates of init.pl keep their clauses in the main thread's instance (`def.local_`), which swipl's `$get_predicate_attribute` reads
# (`getProcDefinition(proc)`, as pl-wam.h) and `boot_image_predicates(gd)` (no local data) does not: it reads the shared definition, 0 clauses.
# DIVERGES (the reader, not the engine): swipl 1, the kernel 0. Checklist item: give `boot_image_predicates` the main thread's local data.
const _BI_KERNEL_COLUMNS = String[
    "system:\$autoload_nesting/1 10000000 1 10000000 0",
    "system:\$compilation_mode_store/1 10000000 1 10000000 0",
    "system:\$directive_mode_store/1 10000000 1 10000000 0"
]
# D-0083, internal identity (the count of a registration table, not a behaviour): the merge of TB6 and TB7 onto batch 3 is derived, not measured
# (UNVERIFIED until the gate prints the PIN line). Batch 3's 323 already counts the two TB4 stubs '$idg_set_current'/2 and '$idg_add_edge'/1 as registered
# (328 line below); TB6 registers 18 rows (14 IDG + 4 reeval) of which those two are the same names, so 16 are new; TB7 registers 16: 323 - 16 - 16 = 291
# (on the stack base 374 - 18 - 16 = 340 is the same arithmetic without the 2 stubs). TB5 then registers '$tbl_destroy_table'/1 and
# '$tbl_abolish_local_tables'/0, two more rows: 291 - 2 = 289 (D-0083, internal identity, derived and UNVERIFIED).
# TAB1 W2 then registers '$tbl_node_answer'/2 (pl-tabling.c:8957, one foreign row of `system`, in the oracle's list since 289 counts it):
# 289 - 1 = 288 (D-0083, internal identity, derived and UNVERIFIED). W2's delta is -1 alone. W1's merge of wip/tb8 takes a further -2
# from the same constant (its own commit says which two rows); both branches edit this one line, so the dispatcher resolves the sum
# when both are on: 289 - 1 - 2 = 286.
# TAB1 integration (wip/tab-int: W2, TB8 and TX1/TB9 on one branch), D-0083 internal identity, derived and UNVERIFIED until the gate prints the PIN line:
# the registrations each branch adds over the common base fbee8d48 (the PL_extension tuples of `git diff -U0 fbee8d48..<branch> -- src`): TB8 2
# ('$tbl_sdg'/3, '$tbl_incomplete'/3), W2 1 ('$tbl_node_answer'/2), TX1/TB9 5 ('$transaction'/2, '$transaction'/3, '$snapshot'/1,
# transaction_updates/1, '$undo'/1). All 8 are rows of module `system` with the foreign flag in test_boot_image_swipl_rows.out (flags 01100000 for the tabling
# rows, transaction_updates/1 and '$undo'/1; 01101000 for '$transaction'/2,3 and '$snapshot'/1), so none lands in the columns or the kernel-only list.
# Merged value: 289 - 1 (W2) - 2 (TB8) - 5 (TX1/TB9) = 281.
# Merge of gate/small1 (main c1c104f4, which ports trim_stacks/0: one more foreign row of `system` registered, 323 -> 322 on main, audit D-0756) into the
# TAB1 landing line: 281 - 1 = 280 derived; MEASURED 279 on the merged tree (lane 2, 2026-11-15, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 279 == 280 failed)
# (D-0083, internal identity: the count of a registration table, read from the run's own answer, one fewer than derived).
# RT (the R2 line 057b79fe resolved against main e1185b08, audit D-0926): the two sides each moved this constant from main a7d89b0b's 322:
# TAB1 landing 279 (-43), the R2 line 253 (-69). The registrations are disjoint tables, so the sum is 322 - 43 - 69 = 210: MEASURED on RT: the run
# of this file on all three types printed no PIN line and passed 80/80 on each (the line prints only on a mismatch), so the count is exactly 210
# (D-0083, internal identity: a count of a registration table).
# The TAB1 side's own trailing history: (288 before the integration of TB8 and TX1/TB9 registered seven more foreign rows of `system`: '$tbl_sdg'/3, '$tbl_incomplete'/3, '$transaction'/2,3, '$snapshot'/1, transaction_updates/1, '$undo'/1; 289 before TAB1 W2 registered '$tbl_node_answer'/2, one foreign row of `system` in the .out; 291 before TAB1 TB5 registered '$tbl_destroy_table'/1 and '$tbl_abolish_local_tables'/0, two foreign rows of `system` in the .out; 323 before TAB1 TB6 registered the sixteen IDG rows '$idg_add_dyncall'/1, '$idg_set_current'/1, '$idg_reset_current'/0, '$idg_edge'/3, '$idg_changed'/1, '$idg_thread_summary'/3, '$idg_thread_space'/2, '$idg_predicate_edges'/3, '$idg_falsecount'/2, '$idg_forced'/1, '$idg_set_falsecount'/2, '$idg_false_edge'/3 and '$tbl_reeval_prepare_top'/2, '$tbl_reeval_prepare'/2, '$tbl_reeval_abandon'/1, '$tbl_reeval_wait'/2 (its '$idg_set_current'/2 and '$idg_add_edge'/1 replace the TB4 stubs), and TB7 the sixteen monotonic rows '$tbl_monotonic_add_answer'/2, '$idg_add_monotonic_dep'/3, '$idg_add_mono_dyn_dep'/3, '$idg_mono_affects'/3, '$idg_mono_affects_eager'/3, '$idg_mono_affects_lazy'/5, '$idg_mono_index'/2, '$idg_mono_index_deps'/4, '$tbl_propagate_start'/1, '$tbl_propagate_end'/1, '$tbl_collect_mono_dep'/0, '$mono_idg_changed'/2, '$mono_reeval_prepare'/2, '$mono_reeval_done'/3, '$idg_mono_empty_queue'/2, '$idg_mono_invalidate'/1, all foreign rows of `system` in the .out; 324 before TAB1 batch 3 registered `\=@=`/2 (pl-variant.c not_variant, reached by boot/tabling.pl:755), one more foreign row of `system`; 326 before TAB1 batch 3 registered '$tbl_answer_dl'/3,4 for tnot/1, two more foreign rows of `system`, flags `01100000`; 328 before it registered '$idg_set_current'/2 and '$idg_add_edge'/1, minimal ports that TB6 supersedes with the real IDG register, one more foreign row of `system` in the .out, flags `01100000`; 356 before TAB1 TB2, TB3 and TB4 registered 28 foreign rows of `system` in the .out, all flags `01100000` (PL_FA_VARARGS, the NONDETERMINISTIC ones too: not a column): TB2 18: '$tbl_wkl_negative'/1, '$tbl_wkl_is_false'/1, '$tbl_pop_worklist'/2, '$tbl_wkl_add_answer'/4, '$tbl_wkl_make_follower'/1, '$tbl_wkl_add_suspension'/2,3, '$tbl_wkl_done'/1, '$tbl_wkl_answer_trie'/2, '$tbl_wkl_work'/6, '$tbl_table_complete_all'/3, '$tbl_leader_complete'/4, '$tbl_free_component'/1, '$tbl_table_discard_all'/1, '$tbl_scc'/1, '$tbl_scc_data'/2, '$tbl_worklist_data'/2, '$tbl_wkl_table'/2; TB3 2: '$tbl_answer'/3, '$tbl_answer_c'/4; TB4 8: '$tbl_delay_list'/1, '$tbl_set_delay_list'/1, '$tbl_add_global_delays'/2, '$tbl_answer_update_dl'/2,3, '$tbl_force_truth_value'/3, '$tbl_set_answer_completed'/1, '$tbl_is_answer_completed'/1; $tbl_trienode/1 and $tbl_is_trienode/1 were registered before; 369 before TAB1 TB1 registered thirteen foreign rows of `system` in the .out: '$tbl_variant_table'/1,6, '$tbl_abstract_table'/6, '$tbl_moded_variant_table'/6, '$tbl_existing_variant_table'/5, '$tbl_local_variant_table'/1, '$tbl_global_variant_table'/1, '$tbl_table_status'/2,4, '$tbl_table_pi'/2, '$tbl_implementation'/2, '$tnot_implementation'/2, '$is_answer_trie'/2; 370 before TAB1 TR4 registered '$trie_compile'/2, a foreign row of `system` in the .out; 374 before TAB1 TR2 registered trie_gen/2,3, '$trie_gen_node'/3 and '$trie_property'/2, four foreign rows of `system` in the .out; 378 before TAB1 WRAP1 registered unwrap_predicate/2, '$wrapped_predicate'/2, '$wrapped_implementation'/3 and '$closure_predicate'/2, four foreign rows of `system` in the .out; 389 before TAB1 TR1 registered the eleven trie predicates of pl-trie.c, all foreign rows of `system` in the .out: is_trie/1, trie_new/1, trie_destroy/1, trie_insert/2,3,4, '$trie_insert_abstract'/3, trie_update/3, trie_lookup/3, trie_delete/3, trie_term/2; the foreign row still lacking is TR4's: '$trie_compile'/2; 381 before the V10.1.20 pin added eight foreign rows to swipl's boot modules: '$idg_predicate_edges'/3, '$idg_thread_space'/2, '$idg_thread_summary'/3, '$prof_clock_cost'/1, '$prof_exact_ok'/1, '$tbl_incomplete'/3, '$tbl_sdg'/3, '$thread_local_predicate_size'/3; '$prof_statistics' went from arity 7 to 8, a swap; 388 before DWIM1 registered dwim_match/3 and '$dwim_predicate'/2; 386 before LB7 registered '$cmd_option_val'/2, '$cmd_option_set'/2 and '$usage'/0; 383 before TOP1b registered break/0 and set_prolog_IO/3) swipl's foreign (C) rows in the boot modules the kernel registers later (R2 owners); a COUNT
# The R2 side's own trailing history: MEASURED on lane 1 at 83f9e9f7 (the R2 line), the `PIN (_BI_KERNEL_MISSING_FOREIGN): 253` line, identical on all three types; D-0083: a count of a registration table, the one row of the file that changed; it was 320, DERIVED, NOT RUN (the gate measures): (323 on main b29b887d minus the 3 foreign rows of `system` that Q10 registers: 323 before Q10 registered '$suspend_findall_bag'/0, garbage_collect_atoms/0 and prolog_alert_signal/2; Q10 group 1's `\=@=`/2 is the same row main counts below, shell/2 not reconciled here; 324 before TAB1 batch 3 registered `\=@=`/2 (pl-variant.c not_variant, reached by boot/tabling.pl:755), one more foreign row of `system`; 326 before TAB1 batch 3 registered '$tbl_answer_dl'/3,4 for tnot/1, two more foreign rows of `system`, flags `01100000`; 328 before it registered '$idg_set_current'/2 and '$idg_add_edge'/1, minimal ports that TB6 supersedes with the real IDG register, one more foreign row of `system` in the .out, flags `01100000`; 356 before TAB1 TB2, TB3 and TB4 registered 28 foreign rows of `system` in the .out, all flags `01100000` (PL_FA_VARARGS, the NONDETERMINISTIC ones too: not a column): TB2 18: '$tbl_wkl_negative'/1, '$tbl_wkl_is_false'/1, '$tbl_pop_worklist'/2, '$tbl_wkl_add_answer'/4, '$tbl_wkl_make_follower'/1, '$tbl_wkl_add_suspension'/2,3, '$tbl_wkl_done'/1, '$tbl_wkl_answer_trie'/2, '$tbl_wkl_work'/6, '$tbl_table_complete_all'/3, '$tbl_leader_complete'/4, '$tbl_free_component'/1, '$tbl_table_discard_all'/1, '$tbl_scc'/1, '$tbl_scc_data'/2, '$tbl_worklist_data'/2, '$tbl_wkl_table'/2; TB3 2: '$tbl_answer'/3, '$tbl_answer_c'/4; TB4 8: '$tbl_delay_list'/1, '$tbl_set_delay_list'/1, '$tbl_add_global_delays'/2, '$tbl_answer_update_dl'/2,3, '$tbl_force_truth_value'/3, '$tbl_set_answer_completed'/1, '$tbl_is_answer_completed'/1; $tbl_trienode/1 and $tbl_is_trienode/1 were registered before; 369 before TAB1 TB1 registered thirteen foreign rows of `system` in the .out: '$tbl_variant_table'/1,6, '$tbl_abstract_table'/6, '$tbl_moded_variant_table'/6, '$tbl_existing_variant_table'/5, '$tbl_local_variant_table'/1, '$tbl_global_variant_table'/1, '$tbl_table_status'/2,4, '$tbl_table_pi'/2, '$tbl_implementation'/2, '$tnot_implementation'/2, '$is_answer_trie'/2; 370 before TAB1 TR4 registered '$trie_compile'/2, a foreign row of `system` in the .out; 374 before TAB1 TR2 registered trie_gen/2,3, '$trie_gen_node'/3 and '$trie_property'/2, four foreign rows of `system` in the .out; 378 before TAB1 WRAP1 registered unwrap_predicate/2, '$wrapped_predicate'/2, '$wrapped_implementation'/3 and '$closure_predicate'/2, four foreign rows of `system` in the .out; 389 before TAB1 TR1 registered the eleven trie predicates of pl-trie.c, all foreign rows of `system` in the .out: is_trie/1, trie_new/1, trie_destroy/1, trie_insert/2,3,4, '$trie_insert_abstract'/3, trie_update/3, trie_lookup/3, trie_delete/3, trie_term/2; the foreign row still lacking is TR4's: '$trie_compile'/2; 381 before the V10.1.20 pin added eight foreign rows to swipl's boot modules: '$idg_predicate_edges'/3, '$idg_thread_space'/2, '$idg_thread_summary'/3, '$prof_clock_cost'/1, '$prof_exact_ok'/1, '$tbl_incomplete'/3, '$tbl_sdg'/3, '$thread_local_predicate_size'/3; '$prof_statistics' went from arity 7 to 8, a swap; 388 before DWIM1 registered dwim_match/3 and '$dwim_predicate'/2; 386 before LB7 registered '$cmd_option_val'/2, '$cmd_option_set'/2 and '$usage'/0; 383 before TOP1b registered break/0 and set_prolog_IO/3) swipl's foreign (C) rows in the boot modules the kernel registers later (R2 owners); a COUNT
# G1 (chunk 1, the gc_statistics port): the kernel registers '$gc_statistics'/5 (pl-gc.c:4592, PL_FA_VARARGS), one foreign row of `system` that
# swipl's boot list has: 210 - 1 = 209, MEASURED in CI on gate/wip-g1c2 f023834b, 9895c698 being chunk 1 (all three types: `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`:
# 209 == 210 failed; 2026-11-21, D-0083, internal identity: the count of a registration table, read from the run's own answer).
# STACK-1130: six more foreign rows of `system` registered: '$fast_record'/2, '$fast_recorded'/2 (pl-copyterm.c), get_flag/2, set_flag/2
# (pl-flag.c), partial_compare/3, thread_exit/1 (pl-thread.c): 209 - 6 = 203, and MEASURED in CI run 46508476291 at b5e86524 on both
# Julia versions (`missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 203 == 209 failed; D-0083, internal identity: a count of a registration table).
# SEEK: 203 - 3 = 200, DERIVED, NOT RUN: set_stream_position/2, seek/4 and set_end_of_stream/1 are registered.
# SUCC2, SETRANDOM: succ/2, set_random/1 and random_property/1 are foreign rows of `system` in the .out (flags 01100000, read by decoding
# the name codes; the .out has no other arity of the three names): 203 - 3 = 200, DERIVED and NOT yet measured. It takes SUCC2 and SETRANDOM
# to register these three and no other row of the .out; the first run's PIN line measures it (D-0083: a count of a registration table).
# INTEG-1 (both lines above stacked; each counts from 203 alone): the two sets of three share no name, so 203 - 3 (SEEK) - 3 (SUCC2,
# SETRANDOM) = 197, DERIVED.
# MEASURED 197 on wip/integ-1 at dd15998c (local warm run of this file): `missing_foreign == _BI_KERNEL_MISSING_FOREIGN` held on all three
# term types (80/80 passed on each) and no PIN line was printed (the line prints only on a mismatch).
# PLFILE-1 (byte I/O): get_byte/1,2, peek_byte/1,2 and put_byte/1,2 are foreign rows of `system` in the .out (flags 01110000, read by
# decoding the name codes; the .out has these six rows for the three names), and PL_predicates_from_file registers the six:
# 197 - 6 = 191, derived, not measured (D-0083: a count of a registration table).
# CHARIO-1: get_char/1, peek_char/1 and peek_code/1,2 are registered, four foreign rows of `system` in the .out (flags
# 01110000, read by decoding the name codes; the .out has no other arity of the three names beyond get_char/2 and
# peek_char/2): 191 - 4 = 187, derived, not measured (D-0083: a count of a registration table).
# INTEG2-B (the lines above on one tree with FILESEX and TH1-AB): counted by a script over the PL_extension name and arity
# pairs under src/, packages/ and ext/. Against adf05556 (pin 203) the stack adds 21 pairs: FILESEX 5, TH1-AB 0, the
# integ-1 line 6, CHARIO-1 with the byte I/O 10; no pair is in two of these sets. None of FILESEX's 5 has a t1 row of its
# name and arity in the .out; the other 16 each have one foreign row of `system`. 203 - 0 - 0 - 6 - 10 = 187, derived.
# MEASURED 187 on wip/integ-2 at 7ee26a27 (local warm run of this file): `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`
# held on all three term types (76/76 passed on each, 228/228) and no PIN line was printed. 76 per type against the
# integ-1 run's 80: `_bi_oracle` runs one `@test` per `_BI_T1_CONFIG` row and four testsets call it; since 435efdb1 the
# table has one row fewer (use_foreign_library/1 and use_foreign_library_noi/1 removed, '$foreign_registered'/2 added).
# FRAMEWATCH-1: prolog_frame_attribute/3 is registered (pl-trace.c PRED_IMPL, a foreign row of `system` in swipl's boot
# image): 187 - 1 = 186, derived, not measured (D-0083: a count of a registration table).
# REPLAY-EASY (wip/replay-easy on main 88b83b5e): twenty foreign rows of swipl's boot list are registered now (17 named here; the other three are registrations of the same chunks that were not itemised): functor/4, nonground/2,
# '$filled_array'/4, '$unbind_template'/1, '$is_char_code'/1, '$is_char'/1, '$is_code_list'/2, '$is_char_list'/2, collation_key/2 (pl-prims.c),
# current_atom/1, blob_type_property/2 and their helper registrations (pl-atom.c, pl-fli.c), nb_set_dict/3, b_set_dict/3, nb_link_dict/3 (pl-dict.c),
# term_hash/2, term_hash/4, variant_hash/2 (pl-termhash.c, pl-prims.c). 203 - 20 = 183 MEASURED on the reference type on the replay-easy tree
# (2026-12-02, `PIN (_BI_KERNEL_MISSING_FOREIGN): 183`; D-0083, internal identity: a count of a registration table).
# INTEG3-2 (REPLAY-EASY's twenty rows stacked on the integ-3 line above, 186): the two sets share no name or arity (the twenty are in pl-prims,
# pl-atom/pl-fli, pl-dict and pl-termhash), so 186 - 20 = 166, DERIVED, NOT yet measured (D-0083: a count of a registration table).
# INTEG3-J1: MEASURED 163 on wip/integ-3 at dcb882e0 (local warm run of this file, the merged stack, all three term types identically:
# `PIN (_BI_KERNEL_MISSING_FOREIGN): 163`, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 163 == 166 failed). The derived 166 was 3 too high: three
# more foreign rows are registered on the stack than the two lists above counted (candidates, not verified here: copy_term/4, copy_term_nat/4 and
# size_abstract_term/3 of the copy_term/4 branch; D-0083, internal identity: a count of a registration table).
# INTEG4 (the AR1 line, wip/ar1-r8, merged into the integ-3 line): the lines below are the AR1 line's own history, each counted from the base 203 of
# main 88b83b5e (203; its first line counts from 209, the base before STACK-1130's six rows).
# AR1 landing line: 209 - 11 = 198, MEASURED in CI (the probed tip 171498cc; D-0083, internal identity: a registration
# count). AR1 registers eleven foreign rows of `system` from pl-arith.c (`PL_predicates_from_arith`, the one table the AR1
# diff of src/ registers in; between/3 was there before): succ/2, plus/3, bounded_number/3, float_class/2, float_parts/4,
# current_arithmetic_function/1, divmod/4, nth_integer_root_and_remainder/4, rational/3, set_random/1, random_property/1.
# AR1 on STACK-1130 (the rebase onto main 88b83b5e, AR1-REBASE-2): the two sets are disjoint tables, so the sum is 209 - 6 - 11 = 192:
# MEASURED 192 on wip/ar1-r6 f1a6e296 (AR1-J1, local warm run, 228 passed, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN` on all three term
# types; D-0083, internal identity: a count of a registration table).
# INTEG4-1: the two lines on one tree. integ-3 measured 163 (= 203 - 40) with succ/2, set_random/1 and random_property/1 registered; AR1 measured 192 (= 203 - 11).
# The two sets overlap in exactly those three names (SUCC2 and SETRANDOM carried them from the AR1 line), so the merge registers 40 + 11 - 3 = 48 rows of the
# .out that main did not: 203 - 48 = 155. MEASURED 155 on wip/integ-4 at 00fd43eb (INTEG4-J1, local warm run of this file, 228 passed,
# `missing_foreign == _BI_KERNEL_MISSING_FOREIGN` on all three term types; D-0083, a count of a registration table): exactly the derived number.
# 187 -> 185 (CLA-FILE, 2026-12-08): put/1 and put/2 (pl-file.c) are registered now; each has a foreign row of `system` in the .out, so the
# missing count falls by 2. MEASURED in CI on gate/wip-clafile 8396a9f4 (run 48095358895, both Julia versions, all three term types):
# the `PIN (_BI_KERNEL_MISSING_FOREIGN): 185` line, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 185 == 187 failed (D-0083: a count of a
# registration table, read from the run's own answer). The OPEN-ROWS-1 chain registers put/1,2 as well: when the two chains stack, the count is derived again.
# 187 -> 184 (OPEN-ROWS-1, 2026-12-08): put/1, put/2 (pl-file.c) and '$predefine_foreign'/1 (pl-comp.c) are registered now; each has
# a foreign row of `system` in the .out, so the missing count falls by 3. MEASURED 184 on wip/open-rows-1 (local warm run of this file,
# the `PIN (_BI_KERNEL_MISSING_FOREIGN): 184` line printed on all three term types, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`
# 184 == 187 failed before this edit). When another chain that registers put/1,2 stacks on this one, the count is derived again.
# 187 -> 184 (CLA-PRIMS, 2026-12-08): $term_id/2, var_number/2 and $unbind_template/1 (pl-prims.c) are registered now; each has a foreign row
# of `system` in the .out, so the missing count falls by 3. MEASURED in CI on gate/wip-claprims 4c76b877 (run 48108311459, both Julia
# versions, all three term types): the `PIN (_BI_KERNEL_MISSING_FOREIGN): 184` line, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`:
# 184 == 187 failed (D-0083: a count of a registration table, read from the run's own answer). Chains that register other rows stack on
# this count: it is derived again when they are on one tree.
# 184 -> 150 (c1 STACK, 2026-12-08): the stack of 23 commits over b12 9411a523b registers the rows of the lanes it stacks. MEASURED on
# wip/stack-c1 ec694e9b4 (local warm run of this file, second warm slot, all three term types): the `PIN (_BI_KERNEL_MISSING_FOREIGN): 150`
# line, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 150 == 184 failed on each (D-0083: a count of a registration table, read from the
# run's own answer; the other 225 tests of the file passed).
# 150 -> 148 (CLA-ATOM, 2026-12-09, DERIVED, NOT YET MEASURED): on its own base CLA-ATOM measured 187 -> 185 in CI (gate/wip-claatom run 48148299803,
# `Evaluated: 185 == 187` on all three term types): '$atom_hashstat'/2 (pl-ext.c:167, registered in src/pl-ext.jl) and '$atom_references'/2
# (pl-atom.c, registered in PL_predicates_from_atom) are the two foreign rows of `system` it adds. Main's c1 stack (the 150 above) registers neither
# name (a442a9c61 has no `$atom_hashstat`/`$atom_references` registration), so the two sets are disjoint and the count is 150 - 2 = 148.
# 148 -> 147 (INIT2, 2026-12-10, DERIVED, NOT YET MEASURED): `$run_state/1` (pl-init.c) is registered in `PL_predicates_from_init`; swipl 10.1.20 has it as a
# foreign row of `system` (`predicate_property(system:'$run_state'(_), foreign)` is true, queried 2026-12-10), so one row leaves the missing set.
# PIN NEEDS A WARM RUN: the first run's `PIN (_BI_KERNEL_MISSING_FOREIGN)` line decides (D-0083: a count of a registration table).
# LEFTROWS stack (over the c1 base above, before CLA-ATOM): MEASURED 148 (local warm run of this file, all three term
# types identically: `PIN (_BI_KERNEL_MISSING_FOREIGN): 148`, `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 148 == 183 failed): the lanes register 35 foreign
# rows of swipl's boot modules beyond the 183 line (the guards only_k / missing_prolog / the module lists passed: no row the kernel has and swipl lacks,
# no Prolog row missing). D-0083: a count of a registration table.
# 148 -> 146 (this stack over main, 2026-12-10, DERIVED, NOT YET MEASURED): main already carries the 150 -> 148 of CLA-ATOM above, and its two rows
# ('$atom_hashstat'/2, '$atom_references'/2) are disjoint from the rows the stacked lanes register, so the count is 148 - 2 = 146.
# PIN NEEDS A WARM RUN: the first run's `PIN (_BI_KERNEL_MISSING_FOREIGN)` line decides (D-0083: a count of a registration table).
# 148 -> 135 (THR-A6, 2026-12-10, MEASURED on the thread stack wip/thra, local warm run of this file, all three term types: `Evaluated: 135 == 148` on each,
# 225 passed): the THR-T4..T7 line registers 13 more foreign rows of swipl's boot modules (the message queue predicates of pl-thread.c in
# PL_predicates_from_thread); the count is read from the run's own answer, a count of a registration table (D-0083).
# 146 - 13 = 133 (STACK-A = sl1r2 + thr-a, 2026-12-11, DERIVED, NOT YET MEASURED): the two stacks register disjoint rows (the 2 of the CLA-ATOM line and the 13
# message queue predicates of THR-T4..T7); PIN NEEDS A WARM RUN: the first run's `PIN (_BI_KERNEL_MISSING_FOREIGN)` line decides (D-0083).
# COMP3 (2026-12-13): redefine_system_predicate/1 (pl-comp.c) is registered, one more foreign row of `system`: 133 - 1 = 132, MEASURED in CI job 151001204240 at
# gate/comp3 d9375c055 (`missing_foreign == _BI_KERNEL_MISSING_FOREIGN`: 132 == 133 failed on all three types; D-0083: a count of a registration table).
# RECB (2026-12-14): pl-rec.jl registers fast_term_serialized/2, fast_write/2 and fast_read/2 (pl-rec.c), three more foreign rows of `system`:
# 132 - 3 = 129, MEASURED on wip/recb5 (local warm run of this file, all three term types: `PIN (_BI_KERNEL_MISSING_FOREIGN): 129`,
# `Evaluated: 129 == 132` on each, the only failure of 228; D-0083: a count of a registration table).
# THREAD10 (2026-12-14): the S02 thread stack registers 29 more foreign rows of swipl's boot modules: 132 - 29 = 103, MEASURED by
# `warm.sh file test/db/test_boot_image_swipl.jl` on all three term types (`PIN (_BI_KERNEL_MISSING_FOREIGN): 103`; D-0083: a count of a registration table).
# S02-REB (2026-12-15): the two stacks stack: 132 - 3 (RECB) - 29 (THREAD10) = 100, DERIVED on the rebase (no run); the gate's first warm run of this file decides (D-0083).
# S02-ENG (2026-12-17): the engine predicates of pl-thread.c are registered, seven more foreign rows of `system`: '$engine_create'/3,
# engine_destroy/1, engine_next/2, engine_post/2, engine_post/3, engine_fetch/1 and is_engine/1 (src/pl-thread.jl PL_predicates_from_thread):
# 100 - 7 = 93, MEASURED in CI job 154342093016 at gate/s02 58d52f21c (`PIN (_BI_KERNEL_MISSING_FOREIGN): 93` on all three term types, the
# only failing @test of the file; D-0083: a count of a registration table).
# S03 (COMP-WAM stack, 2026-12-14): the value on main is 132 (ruling D-1447/D-1449/D-1451); the lanes of this stack edit it as follows and the gate measures it:
# COMP4 (`$xr_member`/2) 132 -> 131, CHEAPROWS (open_null_stream/1, flush_output/0 in PL_predicates_from_file) 148 -> 146 on its own base, i.e. two more foreign rows;
# the measured value of the whole stack is set at the gate (D-0083: a count of a registration table; the first run's `PIN (_BI_KERNEL_MISSING_FOREIGN)` line decides).
# S03-REB (2026-12-16): on the stacked tree (S02 + S04 + S03) the pin is DERIVED 100 (S02-REB) - 1 ($xr_member/2) - 2 (open_null_stream/1, flush_output/0) = 97; no run; the gate's first warm run of this file decides (D-0083).
# S13-R8 (2026-12-20): the stack (S03) rebased onto S02+S04 as on main (S02-ENG included): 93 (S02-ENG) - 1 ($xr_member/2) - 2 (open_null_stream/1, flush_output/0) = 90,
# DERIVED on the rebase (no run); the gate's first warm run of this file decides (D-0083: a count of a registration table).
# S13BH: '$foreign_predicate_source'/2 (pl-proc.c) is registered, one more foreign row of `system`: 49 - 1 = 48, DERIVED, NOT
# YET MEASURED (D-0083: a count of a registration table).
# S13BH: '$require'/1 is registered too: 48 - 1 = 47, DERIVED, NOT YET MEASURED.
# S13BH: '$default_predicate'/2 is registered too: 47 - 1 = 46, DERIVED, NOT YET MEASURED.
# TAG1M (2026-12-22): the TAG1 line registers no foreign row of swipl's boot modules (its own pin was the count of its base, 150 at ec694e9b4), so the
# count stays the lineage's 46: DERIVED on the merge, NOT YET MEASURED (D-0083: a count of a registration table).
# LOADGAP1: open_shared_object/2,3, close_shared_object/1 and call_shared_object_function/2 (pl-load.c) are registered,
# four more foreign rows of `system`: 46 - 4 = 42, DERIVED, NOT YET MEASURED.
# S13DK (2026-12-22): DERIVED by static count, NOT MEASURED: the static list of evidence/S13DF/missing.tsv holds 27 foreign rows the
# tables do not hold (the chain of subtractions above had drifted from it); 17 of them had code and are registered: 27 - 17 = 10.
# S13DL: 10 - 6 for the debug predicates; S13DQ: - 4 for tty_get_capability/3, tty_goto/2, tty_put/2 and
# tty_size/2 (PL_predicates_from_term): 0. DERIVED, NOT MEASURED; the per-file run decides. Before that CI
# MEASURED 52 on gate/s13k 544f83a42.
# S13VV (2026-12-22): CI MEASURED 47 on gate/s13vv ceca1e3ce, before the registrations above; the pin is the list of names now, so a miss prints which.
const _BI_KERNEL_MISSING_FOREIGN = String[]
const _BI_KERNEL_MODULES_LACKING = String[] # every boot module the oracle has, the kernel has
# T3, `(row, kernel, swipl)`: load.pl's clause count only (22 vs 23): swipl's 23 count the `'$load_context_module'/3` fact of
# threads.pl, which load.pl:78-80 does not consult in the single-thread configuration (FLAG F6); the T3 config rows leave
# load.pl's count as swipl's (T1's `'$load_context_module'/3` row carries the same rewrite, 23).
const _BI_KERNEL_T3_DIFFER = [
    (
    2,
    ("load.pl", "system", 1, 22, "false", "true", String[]),
    ("load.pl", "system", 1, 23, "false", "true", String[])
)
]

"The oracle's T1/T3 with the configuration rows applied."
function _bi_oracle()
    t1, t3 = _bi_parse(readlines(_BI_OUT))
    for (k, n) in _BI_T1_CONFIG
        @test haskey(t1, k)                               # every rewrite names a row the oracle has
        if n === nothing
            delete!(t1, k)
        else
            t1[k] = (t1[k][1], n)
        end
    end
    files = Set(r[1] for r in t3)
    @test all(f -> f in files, keys(_BI_T3_CONFIG))
    t3c = empty(t3)
    for r in t3
        d = get(_BI_T3_CONFIG, r[1], 0)
        d === nothing && continue                         # not loaded in the kernel's configuration
        push!(t3c, (r[1], r[2], r[3], r[4] + d, r[5], r[6], r[7]))
    end
    return t1, t3c
end

"The kernel's booted database read as the driver's text, then parsed: `(t1, t3, modules)`."
function _bi_kernel(gd::LK.PL_global_data{_BI})
    home = LK.current_prolog_flag_atom(gd, LK.mk_sym(_BI, :home))
    @test home !== nothing
    bootdir = joinpath(LK.sym_text(home), "boot") * "/"
    files = [f for f in LK.boot_image_source_files(gd) if startswith(f.name, bootdir)]
    mods = Set{String}(["system"])
    foreach(f -> union!(mods, f.modules), files)          # the driver's lb4b2_module/1 (rows.pl:10-11)
    rows = [r for r in LK.boot_image_predicates(gd) if r.defined && r.module_name in mods]
    lines = vcat(
        String[_bi_t1_line(r) for r in rows], String[_bi_t3_line(f, bootdir) for f in files]
    )
    t1, t3 = _bi_parse(lines)
    return t1, t3, mods
end

_bi_key_line(k::_BiKey)::String = "$(k[1]):$(k[2])/$(k[3])"

@testset "T1: the boot image's predicates == swipl's boot (config rows applied)" begin
    o1, _ = _bi_oracle()
    k1, _, kmods = _bi_kernel(LK.PL_global_data{_BI}())
    omods = Set(k[1] for k in keys(o1))
    # non-vacuity: both sides read, over the same modules
    @test length(o1) > 2000 && length(k1) > 1000
    @test length(omods) > 20 && kmods ⊇ setdiff(omods, _BI_KERNEL_MODULES_LACKING)
    common = intersect(Set(keys(o1)), Set(keys(k1)))
    @test length(common) > 1000
    @test count(k -> o1[k][1][2] == '0', common) > 1000   # Prolog rows, not only foreign ones
    # THE GUARDS (verified on the kernel at the LB4 b2 gate, 2026-11-04).
    only_k = sort([_bi_key_line(k) for k in setdiff(keys(k1), keys(o1))])
    lacking = setdiff(Set(keys(o1)), Set(keys(k1)))
    missing_prolog = sort([_bi_key_line(k) for k in lacking if o1[k][1][2] == '0'])
    missing_foreign = sort([_bi_key_line(k) for k in lacking if o1[k][1][2] == '1'])
    cols = sort([
        "$(_bi_key_line(k)) $(o1[k][1]) $(something(o1[k][2], "none")) $(k1[k][1]) $(something(k1[k][2], "none"))"
        for k in common if o1[k] != k1[k]
    ])
    # a value that differs from its pin is printed whole, to paste (a failing `@test` would print a summary only)
    for (name, v, pin) in (
        ("_BI_KERNEL_ONLY", only_k, sort(vcat(_BI_KERNEL_ONLY, _BI_CONFIG_ONLY))),
        ("_BI_KERNEL_MISSING_PROLOG", missing_prolog, _BI_KERNEL_MISSING_PROLOG),
        ("_BI_KERNEL_COLUMNS", cols, _BI_KERNEL_COLUMNS),
        ("_BI_KERNEL_MISSING_FOREIGN", missing_foreign, _BI_KERNEL_MISSING_FOREIGN),
        (
            "_BI_KERNEL_MODULES_LACKING",
            sort(collect(setdiff(omods, kmods))),
            _BI_KERNEL_MODULES_LACKING
        )
    )
        v == pin || println(stderr, "  PIN (", name, "): ", repr(v))
    end
    @test only_k == sort(vcat(_BI_KERNEL_ONLY, _BI_CONFIG_ONLY))
    @test missing_prolog == _BI_KERNEL_MISSING_PROLOG
    @test cols == _BI_KERNEL_COLUMNS
    @test missing_foreign == _BI_KERNEL_MISSING_FOREIGN
    @test sort(collect(setdiff(omods, kmods))) == _BI_KERNEL_MODULES_LACKING
end

@testset "T3: the boot image's source files == swipl's boot (config rows applied)" begin
    _, o3 = _bi_oracle()
    _, k3, _ = _bi_kernel(LK.PL_global_data{_BI}())
    @test length(o3) == 24 && length(k3) > 20             # non-vacuity: 25 boot files in swipl, threads.pl left out
    @test all(r -> r[3] == 1 && r[6] == "true", o3)       # from source: loaded once, from_state (pl-srcfile.c:310)
    # THE GUARD: order, type, load_count, clauses, reloading, from_state, modules (verified on the kernel at the LB4 b2 gate, 2026-11-04).
    n = max(length(k3), length(o3))
    get3(v, i) = i <= length(v) ? v[i] : nothing
    d3 = [(i, get3(k3, i), get3(o3, i)) for i in 1:n if get3(k3, i) != get3(o3, i)]
    d3 == _BI_KERNEL_T3_DIFFER || println(stderr, "  PIN (T3): ", repr(d3))   # printed whole, to paste
    @test !isempty(_BI_KERNEL_T3_DIFFER) && d3 == _BI_KERNEL_T3_DIFFER
    # the files, in order: the same 24 on both sides (threads.pl left out of the oracle by the config rows)
    @test [r[1] for r in k3] == [r[1] for r in o3]
end

# ---- H12: the same Prolog text on both sides; the module list from the oracle's T1 rows
const _BI_H12 = raw"""
lk_h12(NS, ND, NA, NE) :-
    lk_h12_mods(Ms),
    findall(Y-R, ( lk_h12_member(M, Ms), current_predicate(_, M:H),
                   \+ predicate_property(M:H, imported_from(_)), \+ predicate_property(M:H, foreign),
                   ( predicate_property(M:H, dynamic) -> Y = d ; Y = s ),
                   catch(( clause(M:H, B), term_attvars(H-B, R) ), _, R = error) ), Rs),
    lk_h12_count(Rs, 0, NS, 0, ND, 0, NA, 0, NE).
lk_h12_count([], S, S, D, D, A, A, E, E).
lk_h12_count([Y-R|Rs], S0, S, D0, D, A0, A, E0, E) :-
    ( Y == s -> S1 is S0+1, D1 = D0 ; S1 = S0, D1 is D0+1 ),
    ( R == error -> A1 = A0, E1 is E0+1 ; R == [] -> A1 = A0, E1 = E0 ; A1 is A0+1, E1 = E0 ),
    lk_h12_count(Rs, S1, S, D1, D, A1, A, E1, E).
lk_h12_member(X, [X|_]).
lk_h12_member(X, [_|T]) :- lk_h12_member(X, T).
"""
# swipl's answer at the pin (the boot command with the text above as a second file and the directive
# `:- lk_h12(S, D, A, E), format("h12 ~d ~d ~d ~d~n", [S, D, A, E]).`, 2026-11-06; 3240 static clauses at V10.1.19, 2 more here: syspred.pl's `$predicate_property/2` has 44 clauses): 3242 static and
# 192 dynamic clauses, none with an attributed variable, none raising; 3242 and 192 are the .out's T1 sums.
const _BI_H12_SWIPL = (3242, 192, 0, 0)

_bi_h12_text(mods)::String =
    "lk_h12_mods([" *
    join(("'" * replace(m, "'" => "\\'") * "'" for m in sort(collect(mods))), ",") *
    "]).\n" * _BI_H12
_bi_static_sum(t1, mods)::Int =
    sum(
        something(v[2], 0) for
        (k, v) in t1 if k[1] in mods && v[1][1] == '0' && v[1][2] == '0';
        init=0
    )

@testset "H12: no attributed variable in a booted clause (clause/2 + term_attvars/2, both sides)" begin
    o1, _ = _bi_oracle()
    omods = Set(k[1] for k in keys(o1))
    oraw, _ = _bi_parse(readlines(_BI_OUT))
    # swipl's pin is consistent with its own rows (the config rewrite is the kernel's, so the raw rows count here)
    @test _BI_H12_SWIPL[1] == _bi_static_sum(oraw, omods) && _BI_H12_SWIPL[3] == 0 &&
        _BI_H12_SWIPL[4] == 0
    gd = LK.PL_global_data{_BI}()
    ld = LK.PL_local_data{_BI}(gd)
    k1, _, _ = _bi_kernel(gd)                             # read BEFORE the load below adds its own facts
    f = joinpath(mktempdir(), "lk_h12.pl")
    write(f, _bi_h12_text(omods))
    st, ball = LK.load_file!(gd, ld, f)
    @test st === :ok && ball === nothing
    ans = LK.query_answers(
        ld,
        _bie(":", _bis(:user), _bie(:lk_h12, _biv(1), _biv(2), _biv(3), _biv(4)));
        limit=1
    )
    @test length(ans) == 1
    if length(ans) == 1
        g = LK.child(ans[1], 3)
        ns, nd, na, ne = (lk_value(LK.child(g, i))::Integer for i in 2:5)
        # THE GUARD (verified on the kernel at the LB4 b2 gate, 2026-11-04).
        @test na == 0 && ne == 0
        @test ns == _bi_static_sum(k1, omods) && ns > 1000  # every static clause decompiled (non-vacuity)
        @test nd > 0
    end
end

@testset "T1/T3/H12 oracle: swipl's boot prints the same rows again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too, on the pinned rows the run is compared with
    pin1, pin3 = _bi_parse(readlines(_BI_OUT))
    @test length(pin1) > 2000 && length(pin3) > 20
    if _BI_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_boot_image_swipl_rows.out, h12 $(_BI_H12_SWIPL))"
    else
        m = match(
            r"PLBASE=\"([^\"]*)\"", readchomp(`$(_BI_SWIPL) --dump-runtime-variables=sh`)
        )
        @test m !== nothing
        plbase = String(m.captures[1])
        out = mktempdir()
        initpl = joinpath(plbase, "boot", "init.pl")
        rows = joinpath(out, "rows.out")
        cmd = `$(_BI_SWIPL) --home=$plbase -q -O -o $(joinpath(out, "a.prc")) -b $initpl $(_BI_DRIVER)`
        p = run(pipeline(ignorestatus(cmd); stdout=rows, stderr=joinpath(out, "rows.err")))
        @test p.exitcode == 0 && read(joinpath(out, "rows.err"), String) == ""
        @test read(rows, String) == read(_BI_OUT, String)
        o1, _ = _bi_oracle()
        h = joinpath(out, "h12.pl")
        write(
            h,
            _bi_h12_text(Set(k[1] for k in keys(o1))) *
            ":- lk_h12(S, D, A, E), format(\"h12 ~d ~d ~d ~d~n\", [S, D, A, E]).\n"
        )
        cmd = `$(_BI_SWIPL) --home=$plbase -q -O -o $(joinpath(out, "b.prc")) -b $initpl $h`
        @test readchomp(ignorestatus(cmd)) == "h12 " * join(_BI_H12_SWIPL, " ")
    end
end
