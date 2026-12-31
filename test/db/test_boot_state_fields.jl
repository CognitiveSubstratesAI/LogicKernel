# ORIGINAL: S13START3 — upstream has no database kept in a package image; which fields of ours a process takes over from it
# test/db/test_boot_state_fields.jl — every field of `PL_global_data` is KEPT by the state of the package image or RESET when a
# process takes it over (`copy_global_data`, then `_init_process_values!`, as `_state_or_boot`). A new field makes the first
# row red until it is named here. NOT RUN when written.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — the field list is the same for every term type
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _S = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# RESET: replaced, emptied or computed again for the process that takes the state over (in part, for `atoms`: its counts of
# atom GC, its hook and its log; `thread`: the main record's system thread; `prolog_flag`: the flags of the process;
# `locale`: the default locale's strings; `os_dir_table`: the cache; `date`: the time zone; `functors_control`, `subclause_names`:
# the keys of fixed names, S13SYMKEY)
const _RESET = (
    :stream_filenames, :stream_aliases, :stream_table, :ld_table, :statistics_errors,
    :statistics_warnings, :statistics_user_cputime, :statistics_indexes_created,
    :statistics_indexes_destroyed, :statistics_clauses, :clauses_cgc_count,
    :clauses_cgc_reclaimed, :clauses_cgc_time, :clauses_cgc_active, :os_myhome, :os_fred,
    :paths_CWDdir, :date, :thread, :statistics_threads_created,
    :statistics_threads_finished, :statistics_thread_cputime, :procps_entries,
    :sem_synctime, :will_exec, :atoms, :os_tmp_files, :os_temp_counter, :ssl_ctx_idx,
    :ssl_orig_idx, :ssl_system_root_store, :foreign_dispatch_events, :resources_DB,
    :resources_handle, :prolog_flag, :os_dir_table, :locale, :functors_control,
    :subclause_names
)

# KEPT: what the boot files made (predicates, modules, atoms, flags of the program, tables), a constant, or a table or handle
# that a boot leaves empty
const _KEPT = (
    :_generation, :procedures_dirty, :clauses_cgc_space_factor, :clauses_cgc_stack_factor,
    :clauses_cgc_clause_factor, :modules, :modules_user, :modules_system,
    :code_data, :procedures_dc_call_prolog0, :procedures_equals2,
    :procedures_dcall1, :procedures_dgarbage_collect1, :procedures_catch3,
    :procedures_dwakeup1, :procedures_arg3, :procedures_is2, :procedures_strict_equal2,
    :procedures_not_strict_equal2, :clauses_top_clause, :clauses_top_cref, :atom_nil,
    :atom_dot, :no_literals, :files_table, :files_array, :files_no_hole_before,
    :stream_alias_names, :stream_erased, :stream_context_flags, :atom_symbols, :functors,
    :atom_dexpr, :functor_dot2, :atom_nil_w, :clause_refs, :clause_serials, :bootsession,
    :record_lists, :record_lists_order, :record_names, :record_refs, :halt_status,
    :halt_thread, :halt_cleaning, :halt_cancelled, :halt_exit, :halt_exited, :event_hook,
    :closure_refs, :tries, :procedures_print_message2, :procedures_reset3,
    :procedures_dtbl_reset6, :procedures_call_continuation1, :procedures_dmeta_call1,
    :procedures_findall_loop4, :procedures_trie_gen_compiled2,
    :procedures_trie_gen_compiled3, :options, :cmdline, :defaults_home,
    :tabling_answer_delay_infos, :tabling_start_node_ids, :undo_refs, :janus_records,
    :procedures_drun_undo1, :format_predicates, :signals_handlers,
    :procedures_exception_hook5, :procedures_tune_gc3, :fastheap_refs, :flags_table,
    :flags_order, :flags_names, :thread_enabled, :mutexes, :comp_breakpoints, :zip_serial,
    :zippers, :memory_files, :archives, :yaml_emitters, :yaml_emitters_lock, :pcre_regexes,
    :crypto_hash_contexts, :atom_maps, :crypto_curves, :ssl_contexts, :ssl_root_store_lock,
    :rdf_dbs, :turtle_parsers, :bdb, :jpl, :tex, :el_clist, :pdt_consoles, :odbc_states,
    :cpp_states, :tabling_waiting, :tabling_cvar, :tabling_mutex, :tabling_variant_table,
    :tabling_node_pool, :tabling_start_nodes, :tabling_idg_registry, :char_conversion_table,
    :initialised, :gmp_initialised, :dl, :foreign_initialise_hooks,
    :clauses_erased_size_last, :clauses_erased_size, :clauses_erased, :clauses_lingering,
    :clauses_lingering_lock, :clauses_dirty, :statistics_codes, :vsysError_active,
    :vfatalError_active, :printCrashContext_running, :os_on_halt_list, :os_exit_hooks,
    :foreign_pre_registered_licenses, :debug_level, :debug_topics, :debug_last_code,
    :debug_last_name, :http_debuglevel, :http_cgi_current_id, :http_cgi_bytes_sent,
    :http_cgi_mutex, :terminal, :tries_stripes, :clause_index, :os_tty, :os_gui_app,
    :procedures_heartbeat0, :profile, :time_schedule, :order_tables, :table_handles,
    :trie_chunks, :paths_executable, :op_names
)

@testset "every field of the global data is kept or reset" begin
    fields = fieldnames(LogicKernel.PL_global_data{_S})
    @test isempty(intersect(_KEPT, _RESET))
    @test isempty(setdiff(fields, _KEPT, _RESET))       # a new field: name it, and reset it where it is the process's
    @test isempty(setdiff((_KEPT..., _RESET...), fields))
    @test all(f -> f in _RESET, keys(LogicKernel.GD_COPY_POLICY))
end

@testset "a state taken over has nothing of the process that booted it" begin
    LK = LogicKernel
    d = LK.PL_global_data{_S}()
    fresh = LK.copy_global_data(d)
    LK._init_process_values!(fresh)
    d.date.tz_initialized = true
    d.date.tz_names[1] = "BUILD"
    d.thread.infos[1].tid = -1
    d.statistics_threads_created = 9
    d.statistics_threads_finished = 4
    d.statistics_thread_cputime = 3.5
    d.procps_entries[1] = LK.procps_entry(7, 7, 7, 7)
    d.sem_synctime = 5
    d.will_exec = true
    d.atoms.gc = 6
    d.atoms.collected = 7
    d.atoms.gc_time = 1.5
    d.atoms.t_tracking = UInt8[1]
    d.os_tmp_files["/nowhere/build.tmp"] = 0
    @atomic d.os_temp_counter = 8
    d.ssl_ctx_idx = Cint(3)
    d.ssl_orig_idx = Cint(4)
    d.ssl_system_root_store = Ptr{Cvoid}(1)
    d.foreign_dispatch_events = Ptr{Cvoid}(1)
    d.resources_handle = lk_sym(_S, :build_handle)
    LK.setPrologFlag(d, "pid", LK.FT_INTEGER | LK.FF_READONLY, 1)
    x = LK.copy_global_data(d)
    LK._init_process_values!(x)
    @test x.date.tz_names[1] != "BUILD"
    @test x.thread.infos[1].tid > 0                       # not fresh's: a task may change threads
    @test (x.statistics_threads_created, x.statistics_threads_finished) == (1, 0)
    @test x.statistics_thread_cputime == 0.0
    @test x.procps_entries[1].tid == fresh.procps_entries[1].tid
    @test (x.sem_synctime, x.will_exec) == (0, false)
    @test (x.atoms.gc, x.atoms.collected, x.atoms.gc_time) == (0, 0, 0.0)
    @test x.atoms.gc_hook == C_NULL
    @test x.atoms.t_tracking === nothing && x.atoms.atomLogFd === nothing
    @test isempty(x.os_tmp_files)
    @test (@atomic x.os_temp_counter) == 0
    @test (x.ssl_ctx_idx, x.ssl_orig_idx) == (-1, -1)
    @test x.ssl_system_root_store == C_NULL && x.foreign_dispatch_events == C_NULL
    @test x.resources_DB === nothing && x.resources_handle === nothing
    @test LK.current_prolog_flag(x, "pid").i == getpid()
end
