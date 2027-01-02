# allow-new-artifact: pl-init.c mirror, HALT1
# UPSTREAM: swipl-devel src/pl-init.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2012-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-init.c: c9196b38 stopProfiler, ported in `PL_cleanup` (S13PROF1).
# PORTED FROM pl-init.c: `PL_cleanup`, the clean-up `halt/1` ends with (HALT1; whole since S13CLEAN1);
# `warning` and `vwarning`, the report of a C warning through print_message/2; and,
# from R2 LB7, the command line and the start-up of the Prolog part: `parseCommandLineOptions` and its helpers,
# `usage`, `defaultSystemInitFile`, the option records' defaults (`initDefaultOptions`) and the tail of
# `PL_initialise` that runs `'$initialise'` (`PL_initialise!`; the database it starts is the booted template's copy).
# A saved state (`-x file`, or a memory image of `PL_set_resource_db_mem`) is loaded into a database without a program (`_open_state!`, `_load_state!`).
# SURGE-S3 (class A, edit-only): `find_longopt`, `is_boot_session`, `remove_trailing_whitespace`, `match_abi_version` (with the
# `BAD_HOME_*` answers), `is_hash_bang_file`, `replace_extension`, `getVarFromStream`, `PL_is_initialised`. Still to port: `abi_version`
# (the signatures are `PL_version_info`'s, not wired here) and `PL_set_resource_db_mem` (needs a zip reader), see evidence/SURGE-S3/handoff.md.
# INIT2 (class A, edit-only): `opt_append`, `setStringP`, `cleanupOptListP`, `cleanupPaths`, `initDefaults`, `loadStateOptions`, `emacs_module_init`,
# `setupGNUEmacsInferiorMode`, `version`, `arch`, `warn_bad_home`, `run_on_halt` (with `OnHalt`; INIT3: `register_halt`, `PL_on_halt`, `PL_exit_hook`, wired into `PL_cleanup`), `abort_sig`, `set_cleanup_timeout`, `$run_state/1`;
# INIT12 (edit-only): `abi_version` (the two signatures are the caller's), `print_abi_version`, `giveVersionInfo`, `check_home`, `searchHome`, `findHome`
# and `initPaths`, before `pl_run_state1_va`; see evidence/INIT12/handoff.md.
# the home search (`findHomeFromEnvironment` and its siblings) follows below. Blocked on missing fields or callees: see evidence/INIT1/state.md.

# PORT: pl-init.c MAX_HALT_CANCELLED
"The number of times a halt may be cancelled by `cancel_halt/1`, before it goes ahead regardless (pl-init.c)."
const MAX_HALT_CANCELLED = 10

# PORT: pl-init.c PL_cleanup
# (swipl-devel 18168e629eab, src/pl-init.c:1935-2110)
# DIVERGES: (1) the database and the local data are arguments; `PL_thread_attach_engine` and the label `emergency` have no case (the caller has a
# local data). (2) SEAM: where upstream's process ends, ours may go on: a database with `gd.halt_exit` off halts from inside a query that then
# returns. What takes the ground from under that query (`emptyStacks`, `dieIO`'s closing, `unload_all_foreign_libraries`, `cleanupSignals`,
# the resource database) is done where the process ends (`gd.halt_exit`) or the caller asked for the memory; else the standard output streams are
# flushed and the rest stays. (3) `GD->initialised` of the hooks is "the database is booted": a database is a copy of a booted one, and
# `gd.initialised` is true only after `PL_initialise!`. (4) library(time)'s `cleanup`, which `install_time` registers with `PL_on_halt` upstream
# (a C pointer here), is called directly, before the registered hooks. (5) `memset(&PL_global_data, 0, …)` is `_zero_global_data!`, which keeps
# `halt_cleaning` at `CLN_DATA`: a second call answers `PL_CLEANUP_RECURSIVE` (swipl 10.1.20 ends abnormally in a second `PL_cleanup(0)`; without the
# reclaim it answers `PL_CLEANUP_RECURSIVE` too). (6) `closeOSSignals!`, the OS half of `cleanupSignals`, always runs.
"""
    PL_cleanup(gd, ld, status) -> Int

Clean up the database `gd` for a halt with `status` (its low 16 bits the exit status, the rest `PL_CLEANUP_*` flags): set the
flag `exit_status`, run `'\$run_at_halt'/0` (`at_halt/1` hooks, which `cancel_halt/1` can veto) and the `PL_on_halt` functions, stop
the threads and close the streams; without `PL_CLEANUP_NO_RECLAIM_MEMORY` everything the database holds is freed as well.
`PL_CLEANUP_SUCCESS`; `PL_CLEANUP_CANCELED` (a hook vetoed, at most 9 times); `PL_CLEANUP_RECURSIVE` (a clean-up is running or
has run); `PL_CLEANUP_FAILED` (a thread did not stop, so the memory was not freed) (pl-init.c).
"""
function PL_cleanup(gd::PL_global_data{T}, ld::PL_local_data{T}, status::Int)::Int where {T}
    rval = status & PL_CLEANUP_STATUS_MASK
    asked_reclaim_memory = (status & PL_CLEANUP_NO_RECLAIM_MEMORY) == 0
    reclaim_memory = asked_reclaim_memory

    gd.halt_cleaning != CLN_NORMAL && return PL_CLEANUP_RECURSIVE

    checkPrologFlagsAccess(gd, ld)
    @static if Sys.iswindows()
        rval != 0 && !hasConsole(ld) && PlMessage(ld, string("Exit status is ", rval))
    end

    PL_LOCK(gd, L_INIT)
    try
        gd.halt_cleaning != CLN_NORMAL && return PL_CLEANUP_RECURSIVE

        booted = !isempty(gd.modules.modules)               # GD->initialised (DIVERGES 3)
        ends = gd.halt_exit || asked_reclaim_memory         # (DIVERGES 2)

        gd.halt_cleaning = CLN_PROLOG
        debugmode(ld, false, nothing, UInt32(0))            # avoid recursive tracing

        if booted
            ends && ld.outofstack !== nothing && emptyStacks!(ld)

            setPrologFlag(gd, "exit_status", FT_INTEGER, rval)  # PL_set_prolog_flag("exit_status", PL_INTEGER, rval)
            if !_query_run_at_halt(gd, ld) && (status & PL_CLEANUP_NO_CANCEL) == 0
                gd.halt_cancelled += 1
                if gd.halt_cancelled < MAX_HALT_CANCELLED       # if ( ++GD->halt.cancelled < MAX_HALT_CANCELLED )
                    gd.halt_cleaning = CLN_NORMAL
                    return PL_CLEANUP_CANCELED
                end
            end

            gd.halt_cleaning = CLN_FOREIGN
            cleanup(gd, ld)                                 # packages/clib/time.c: its `PL_on_halt(cleanup, NULL)`
            if !run_on_halt!(ld, gd.os_on_halt_list, rval) &&
                (status & PL_CLEANUP_NO_CANCEL) == 0
                gd.halt_cancelled += 1
                if gd.halt_cancelled < MAX_HALT_CANCELLED       # if ( ++GD->halt.cancelled < MAX_HALT_CANCELLED )
                    gd.halt_cleaning = CLN_NORMAL
                    return PL_CLEANUP_CANCELED
                end
            end
        end

        ends && emptyStacks!(ld)                            # no need for this and we may be out of stack
        stopProfiler(ld)                                    # #ifdef O_PROFILE: don't do profiling anymore (pl-init.c:1984-1987)
        resetProfiler(ld)
        stopped = exitPrologThreads!(gd, ld)                # #ifdef O_PLMT: reclaim memory while a thread
        if !stopped
            if reclaim_memory
                _qlf_Sdprintf!(
                    ld,
                    "WARNING: Failed to stop Prolog threads. Not reclaming memory.\n"
                )
                reclaim_memory = false
            end
        end

        gd.halt_cleaning = CLN_IO
        ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = process_stream(ld, SNO_USER_OUTPUT)    # Scurout = Soutput: reset output stream to user

        qlfCleanup(ld)                                      # remove errornous .qlf files
        if ends
            dieIO(ld)                                       # streams may refer to foreign code; standard I/O is only flushed!
        else
            for s in (Suser_output(ld), Suser_error(ld), Soutput(ld), Serror(ld))
                s === nothing || Sflush(s)
            end
        end

        gd.halt_cleaning = CLN_SHARED
        if ends && booted
            cid = PL_open_foreign_frame(ld)
            proc = PL_predicate(ld, "unload_all_foreign_libraries", 0, "shlib")
            isDefinedProcedure(gd, proc) && PL_call_predicate(
                gd, ld, MODULE_system(gd), PL_Q_NODEBUG, proc, PL_new_term_refs(ld, 0)
            )
            PL_discard_foreign_frame(ld, cid)
        end

        gd.halt_cleaning = CLN_DATA
        RemoveTemporaryFiles(gd)                            # the files `tmp_file/2` and `$tmp_file_stream/4` made
        ends && cleanupSignals!(gd.signals_handlers)
        closeOSSignals!(gd)

        reclaim_memory && _reclaim_memory!(gd, ld)

        db = gd.resources_DB
        if ends && db !== nothing                           # if ( GD->resources.DB )
            db isa zipper && zip_close_archive(db::zipper{PL_local_data{T}})
            gd.resources_DB = nothing
        end
    finally
        PL_UNLOCK(gd, L_INIT)                               # requires GD->thread.enabled
    end

    reclaim_memory && _zero_global_data!(gd)                # memset(&PL_global_data, 0, sizeof(PL_global_data))

    return reclaim_memory == asked_reclaim_memory ? PL_CLEANUP_SUCCESS : PL_CLEANUP_FAILED
end

# ORIGINAL (S13CLEAN1): the block `if ( reclaim_memory )` of `PL_cleanup` (pl-init.c:2024-2067), in upstream's order but for two calls:
# DIVERGES: `cleanupThreads` and `cleanupLocale` run before `cleanupAtoms`, not after it: the messages of a queue and the alias of a locale give
# their atoms back, which upstream does in blocks it has freed already.
# DIVERGES: no call where the C one frees what the databases of a process SHARE here, or what has no object: `cleanupArith` (`GD->arith.functions`
# is the constant table `ar_funcdefs`), `cleanupExtensions` (a database is complete when it is made: no chain of remembered tables) and `Scleanup`
# (`close_hooks` is the process's list, and other databases' streams use it; the three standard streams are the local data's, emptied by `dieIO`).
"Free everything the database `gd` and the local data `ld` hold (pl-init.c `PL_cleanup`, where the memory is reclaimed)."
function _reclaim_memory!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    cleanupOs(ld)
    lock(ld.scan_lock)                                      # (as `free_prolog_thread`: an atom GC may scan the stacks)
    try
        freeStacks!(ld)
    finally
        unlock(ld.scan_lock)
    end
    cleanupBreakPoints(gd)
    cleanupLocalDefinitions(gd, ld)
    cleanupModules!(gd, ld)
    cleanupOperators(gd)
    cleanupProcedures!(gd, ld)
    cleanupPrologFlags!(gd, ld)
    cleanupFlags(gd)
    cleanupRecords(gd)
    cleanupTerm(gd)
    freePrologLocalData!(ld)
    cleanupEvents(gd, ld)
    cleanupTabling(gd, ld)
    cleanupThreads!(gd)                                     # (upstream: after Scleanup)
    cleanupLocale(gd)                                       # (upstream: after cleanupWamTable)
    may_free = w -> _agc_may_free(ld, gd.atoms, w)          # the type's `release`, else `gc_hook`
    cleanupAtoms(gd.atoms, nothing, w -> _ask_agc_hook(atomValue(gd.atoms, w), may_free))
    cleanupFunctors(gd.functors)
    cleanupInitialiseHooks(gd)
    cleanupWamTable()
    cleanupSourceFiles!(gd)
    cleanupForeign(gd)
    cleanupPaths!(gd)
    cleanupCodeToAtom()
    cleanupCont()
    cleanupGMP!(gd)
    cleanupDebug(gd)
    return nothing
end

# ORIGINAL (S13CLEAN1): `memset(&PL_global_data, 0, sizeof(PL_global_data))` (pl-init.c:2082) for what no `cleanupX` empties.
# DIVERGES: kept are the locks, the halt state (`halt_cleaning` says that the database is gone; `halt_status` and `halt_exited` are its caller's)
# and the statics of the packages, which are no part of `GD` and which their own halt functions release.
"Empty the tables and zero the counters of the database `gd` that its clean-up has left (pl-init.c `PL_cleanup`)."
function _zero_global_data!(gd::PL_global_data{T})::Nothing where {T}
    gd.initialised = false
    gd.bootsession = false
    gd.thread_enabled = false
    gd.halt_cancelled = 0
    @atomic :release gd._generation = gen_t(0)

    empty!(gd.clause_refs)
    empty!(gd.clause_serials)
    empty!(gd.record_refs)
    empty!(gd.closure_refs)
    empty!(gd.undo_refs)
    empty!(gd.fastheap_refs)
    empty!(gd.format_predicates)
    empty!(gd.tabling_answer_delay_infos)
    empty!(gd.os_exit_hooks)
    empty!(gd.foreign_pre_registered_licenses)
    empty!(gd.cmdline.os_argv)
    empty!(gd.cmdline.appl_argv)
    for i in eachindex(gd.atom_symbols.blocks)              # (the interface symbols go with the atoms)
        @atomic :release gd.atom_symbols.blocks[i] = nothing
    end

    gd.resources_handle = nothing
    gd.foreign_dispatch_events = C_NULL
    gd.debug_level = 0
    @atomic gd.statistics_errors = 0
    @atomic gd.statistics_warnings = 0
    gd.statistics_codes = 0
    gd.statistics_clauses = 0
    gd.statistics_threads_created = 0
    gd.statistics_threads_finished = 0
    gd.statistics_thread_cputime = 0.0
    gd.clauses_cgc_count = 0
    gd.clauses_cgc_reclaimed = 0
    gd.clauses_cgc_time = 0.0
    gd.clauses_dirty = 0
    gd.clauses_erased_size = 0
    gd.clauses_erased = 0
    gd.clauses_erased_size_last = 0
    return nothing
end

# ORIGINAL: `query_loop(PL_new_atom("$run_at_halt"), false)` of `PL_cleanup`: false where the hooks vetoed the halt (`cancel_halt/1`), true where
# they succeeded or raised (-1 is not `false`).
# DIVERGES: a database whose boot files are not loaded has no `$run_at_halt/0`: nothing is run and nothing is vetoed (upstream does not halt
# before its boot).
"Run the `at_halt/1` hooks of the database; false when one of them cancelled the halt."
function _query_run_at_halt(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    goal = mk_sym(T, Symbol("\$run_at_halt"))
    isDefinedProcedure(gd, lookupProcedure(goal, 0, MODULE_system(gd))) || return true

    return query_loop(gd, ld, goal, false) != 0
end

# ----- errors and warnings -----
# PORT: pl-init.c warning
# (swipl-devel 18168e629eab, src/pl-init.c:2131-2141)
# DIVERGES: `gd` and `ld` are arguments, and the text arrives formatted, so there is no `va_list` to start and end.
"Report `message` as `vwarning` does; always false (pl-init.c)."
function warning(
    gd::PL_global_data{T}, ld::PL_local_data{T}, message::String
)::Bool where {T}
    return vwarning(gd, ld, message)
end

# PORT: pl-init.c vwarning
# (swipl-devel 18168e629eab, src/pl-init.c:2347-2415)
# DIVERGES: `gd` and `ld` are arguments.
# DIVERGES: the text arrives formatted (the caller builds the String; upstream takes a format and its arguments). So the `'$'`
# test (:2358) reads the formatted text, `s === nothing` (upstream's `s == NULL`) is "not yet split into lines", and the text
# is not cut at `LINESIZ` bytes (`message[LINESIZ]` :2359, `Svsnprintf` :2368, pl-incl.h:661).
# `GD->initialised` (:2356) has no test of its own: outside the boot session `_system_initialised` holds in every database that has modules.
# DIVERGES: `PL_unify_string_nchars` (:2376) and `PL_unify_string_chars` (:2382) are `PL_unify_atomic` of the string term, as
# theirs is of the `globalString` word (pl-fli.c:3002-3024); the line's characters are kept as they are.
# DIVERGES: the text to `user_error` is written character by character (upstream writes the bytes of its `char*`), and the
# stream is flushed before the pause.
"""
    vwarning(gd, ld, message) -> false

Report `message`, a text of lines, as pl-init.c's `vwarning()` does: nothing unless the flag `report_error` is on.
Outside the boot session, with no stack overflow in progress and a `message` that does not start with `\$`, call
`print_message(error, message_lines(Lines))`, `Lines` the lines as strings, in a foreign frame that is discarded;
otherwise, or when the lines cannot be built, write `ERROR: ` and the text to `user_error` and pause 0.2 seconds. Outside a
load the tracer is switched on under the flag `debug_on_error` (pl-init.c). Always false.
"""
function vwarning(
    gd::PL_global_data{T}, ld::PL_local_data{T}, message::String
)::Bool where {T}
    toldString(ld)                                      # play safe

    if truePrologFlag(ld, PLFLAG_REPORT_ERROR)
        cid = 0
        s::Union{Nothing, SubString{String}} = nothing  # char *s = NULL
        called = false

        if !gd.bootsession &&
            ld.outofstack === nothing &&                # cannot call Prolog
            !startswith(message, '$')                   # explicit: don't call Prolog
            cid = PL_open_foreign_frame(ld)
            if cid != 0
                av = PL_new_term_refs(ld, 2)
                tail = PL_copy_term_ref(ld, av + 1)
                head = PL_new_term_ref(ld)
                rest = SubString(message)
                rc = true

                while true
                    eol = findfirst('\n', rest)
                    if eol !== nothing
                        line = String(SubString(rest, 1, prevind(rest, eol)))
                        rc =
                            PL_unify_list(ld, tail, head, tail) &&
                            PL_unify_atomic(ld, head, mk_gnd(T, line))
                        rc || break                     # goto nospace
                        rest = SubString(rest, nextind(rest, eol))
                    else
                        if !isempty(rest)
                            rc =
                                PL_unify_list(ld, tail, head, tail) &&
                                PL_unify_atomic(ld, head, mk_gnd(T, String(rest)))
                            rc || break                 # goto nospace
                        end
                        rc = PL_unify_nil(ld, tail)
                        break
                    end
                end
                s = rest

                if rc &&
                    PL_cons_functor(ld, av + 1, _err_functor(ld, :message_lines, 1), av + 1)
                    PL_put_atom(ld, av, mk_sym(T, :error))      # error?

                    PL_call_predicate(
                        gd, ld, nothing, PL_Q_NODEBUG, gd.procedures_print_message2, av
                    )
                    PL_discard_foreign_frame(ld, cid)
                    called = true
                end
            end
        end
        if !called                                      # nospace:
            cid != 0 && PL_discard_foreign_frame(ld, cid)
            err = Suser_error(ld)::IOSTREAM
            PutString("ERROR: ", err)
            for c in (s === nothing ? message : s)
                Putc(Int(c), err)
            end
            PutString("\n", err)
            Sflush(err)
            Pause(ld, 0.2)
        end
    end
    if !ReadingSource(ld) && truePrologFlag(ld, PLFLAG_DEBUG_ON_ERROR) &&
        validUserStreams(ld)
        pl_trace(ld)
    end

    return false
end

# ----- the command-line options (R2 LB7, plan: evidence/LB7/plan.md): the pure helpers of pl-init.c's option parser -----
# PORTED here, exactly this: `optcmp`, `is_longopt`, `is_bool_opt` (with `skip_wsep`), `on_error_style`, `is_early_define`,
# `find_define`, `initDefaultOptions`. They read and write the records `pl_options_t` and `pl_cmdline_t`
# (src/pl-global.jl) and nothing else; below them `memarea_limit` and `parseCommandLineOptions`. `$cmd_option_val/2` and the
# start-up tail of `PL_initialise` follow in the next commits of LB7.

# PORT: pl-init.c optcmp
# (swipl-devel cbf4e189, src/pl-init.c:127-144)
# DIVERGES (representation only): returns the rest of `av` after `opt` (and after an `=`) as a `String`, `nothing` for NULL; the
# strings are ASCII bytes, compared as upstream compares `char`.
"""
    optcmp(av, opt) -> Union{Nothing, String}

Compare the command-line word `av` with the option name `opt` up to the first `=` of `av`, a `-` of `av` matching a `_` of
`opt` and the other way round: the text after `opt` (after the `=` if there is one), or `nothing` where they differ (pl-init.c).
"""
function optcmp(av::AbstractString, opt::AbstractString)::Union{Nothing, String}
    a = codeunits(av)
    o = codeunits(opt)
    i = 1
    j = 1
    while i <= length(a) && j <= length(o) && a[i] != UInt8('=')   # *av && *opt && *av != '='
        if !(
            a[i] == o[j] ||
            (a[i] == UInt8('-') && o[j] == UInt8('_')) ||
            (a[i] == UInt8('_') && o[j] == UInt8('-'))
        )
            return nothing
        end
        i += 1
        j += 1
    end
    if j > length(o)                                    # if ( !*opt )
        i <= length(a) && a[i] == UInt8('=') && (i += 1)
        return String(a[i:end])
    end
    return nothing
end

# PORT: pl-init.c is_longopt
# (swipl-devel cbf4e189, src/pl-init.c:256-264)
"The value of the long option `name` in `optstring` (`\"\"` where it carries none), `nothing` where `optstring` is another option (pl-init.c)."
function is_longopt(optstring::AbstractString, name::AbstractString)::Union{Nothing, String}
    return optcmp(optstring, name)
end

# PORT: pl-init.c skip_wsep
# (swipl-devel cbf4e189, src/pl-init.c:268-272)
"Skip one `-` or `_` at the start of `s` (pl-init.c)."
function skip_wsep(s::AbstractString)::SubString{String}
    ss = SubString(String(s), 1)
    return !isempty(ss) && (ss[1] == '-' || ss[1] == '_') ? SubString(ss, 2) : ss
end

# PORT: pl-init.c is_bool_opt
# (swipl-devel cbf4e189, src/pl-init.c:275-305)
# DIVERGES (representation only): returns `(rc, val)` where upstream returns `rc` (`1` true, `0` false, `-1` error) and
# writes `*val`; `val` is meaningful for `rc == 1`.
"""
    is_bool_opt(opt, name) -> (rc, val)

Whether `opt` is the boolean long option `name`, `--name`, `--name=true|yes|y|false|no|n` or `--no-name`: `rc` is `1`
(then `val` is its value), `0` (another option) or `-1` (a value that is no boolean) (pl-init.c).
"""
function is_bool_opt(opt::AbstractString, name::AbstractString)::Tuple{Int, Bool}
    optval = is_longopt(opt, name)
    if optval !== nothing
        lv = lowercase(optval)                         # strcasecmp
        (isempty(optval) || lv == "true" || lv == "yes" || lv == "y") && return (1, true)
        (lv == "false" || lv == "no" || lv == "n") && return (1, false)
        return (-1, false)
    elseif startswith(opt, "no")                       # strncmp(opt, "no", 2) == 0
        optval = is_longopt(skip_wsep(SubString(String(opt), 3)), name)
        if optval !== nothing
            isempty(optval) && return (1, false)
            return (-1, false)
        end
    end
    return (0, false)
end

# PORT: pl-init.c on_error_style
# (swipl-devel cbf4e189, src/pl-init.c:812-816)
"Whether `s` is a value of `--on-error` or `--on-warning`: `print`, `halt` or `status` (pl-init.c)."
on_error_style(s::AbstractString)::Bool = s == "print" || s == "halt" || s == "status"

# PORT: pl-init.c early_defines as EARLY_DEFINES
# (swipl-devel cbf4e189, src/pl-init.c:181-187)
# DIVERGES: the names only; the setter of the one entry (`setFileNameCaseHandlingName`) is found by the name, `_set_early_define`, `setEarlyDefines` applies it.
# `-Dfile_name_case_handling=…` is dropped from `defines` as upstream drops it (`parseCommandLineOptions` does not apply it).
"The `-D` flags the boot depends on, which pl-init.c sets before Prolog starts and `parseCommandLineOptions` leaves out of `defines`."
const EARLY_DEFINES = ("file_name_case_handling",)

# PORT: pl-init.c is_early_define
# (swipl-devel cbf4e189, src/pl-init.c:193-202)
"Whether the `-D` argument `def` (`name` or `name=value`) names an early define (pl-init.c)."
is_early_define(def::AbstractString)::Bool =
    any(n -> optcmp(def, n) !== nothing, EARLY_DEFINES)

# PORT: pl-init.c find_define
# (swipl-devel cbf4e189, src/pl-init.c:211-239)
"The value of `-Dname[=value]` in the raw arguments `argv` (`\"\"` where it carries no value, the last one wins), `nothing` where absent (pl-init.c)."
function find_define(
    name::AbstractString, argv::AbstractVector{<:AbstractString}
)::Union{Nothing, String}
    value = nothing
    k = 1
    while k <= length(argv)
        a = argv[k]
        def = nothing
        a == "--" && break                              # --: end of args
        if length(a) >= 2 && a[1] == '-' && a[2] == 'D'
            if length(a) > 2
                def = SubString(a, 3)
            elseif k < length(argv)                     # -D name=value
                def = argv[k + 1]
                k += 1
            end
        end
        if def !== nothing
            v = optcmp(def, name)
            v === nothing || (value = v)
        end
        k += 1
    end
    return value
end

# ----- SURGE-S3: the small static helpers of pl-init.c (class A): `find_longopt`, `is_boot_session`, `remove_trailing_whitespace`,
# `match_abi_version`, `is_hash_bang_file`, `replace_extension`, `getVarFromStream`; and `PL_is_initialised` (below, after the start-up) -----

# PORT: pl-init.c find_longopt
# (swipl-devel 18168e629eab, src/pl-init.c:147-161)
# DIVERGES (representation only): `argc`/`argv` are one vector; the answer is the text after `--` (a `String`), `nothing` for NULL.
"""
    find_longopt(opt, argv) -> Union{Nothing, String}

The first long option of `argv` (an argument that starts with `--`) that is `opt` (`optcmp`): its text after the `--`, as it stands
(`home=/x` for `--home=/x`); `nothing` where there is none or the arguments end with `--` (pl-init.c).
"""
function find_longopt(
    opt::AbstractString, argv::AbstractVector{<:AbstractString}
)::Union{Nothing, String}
    for a in argv
        if startswith(a, "--")                          # *a++ == '-' && *a++ == '-'
            r = SubString(a, 3)
            isempty(r) && return nothing                # --: end of args
            optcmp(r, opt) !== nothing && return String(r)
        end
    end
    return nothing
end

# PORT: pl-init.c is_boot_session
# (swipl-devel 18168e629eab, src/pl-init.c:661-671)
# DIVERGES (representation only): `argc`/`argv` are one vector (upstream's `argv[i]` NULL test is the end of the vector).
"Whether the arguments `argv` hold `-b` before a `--`: the program runs as a boot session (pl-init.c)."
function is_boot_session(argv::AbstractVector{<:AbstractString})::Bool
    for a in argv
        a == "-b" && return true
        a == "--" && break                              # `--` ends the arguments (is_boot_session)
    end
    return false
end

# PORT: pl-init.c is_hash_bang_file
# (swipl-devel 18168e629eab, src/pl-init.c:759-777)
# DIVERGES (representation only): the answer is a `Bool` (upstream's `int` holds `true`/`false`); `PrologPath` answers `nothing`
# for a name of `PATH_MAX` bytes or more, as it answers NULL.
"Whether the file `s` opens and starts with `#!` (pl-init.c)."
function is_hash_bang_file(
    s::AbstractString, ld::Union{Nothing, AbstractLocalData}=nothing
)::Bool
    rc = false
    fn = PrologPath(String(s))
    if fn !== nothing
        fd, _ = Sopen_file(fn, "r")
        if fd !== nothing
            rc = Sgetc(fd) == Int('#') && Sgetc(fd) == Int('!')
            Sclose(fd, ld)
        end
    end
    return rc
end

# PORT: pl-init.c SWIPL_BOOT_BASE
"The name of the boot state in the home directory (pl-init.c: `config.h` delivers it, the default is `boot.prc`)."
const SWIPL_BOOT_BASE = "boot.prc"

# PORT: pl-init.c openResourceDB
# (swipl-devel 18168e629eab, src/pl-init.c:1341-1391)
# DIVERGES: (1) `GD->paths.executable` is the argument `executable` (the caller passes `gd.paths_executable`); `systemDefaults.home` is
# `gd.defaults_home`; the buffers (`tmp`, `plp`) are Strings, so a name too long for them is `PATH_MAX` bytes or more, as `PrologPath`, `DirName`
# and the length tests say. (2) the opener is an argument: the 4-argument method passes `zip_open_archive`, and `nothing` is upstream's NULL where a caller's opener
# answers it. The answer is the opener's: no return type is declared (a caller's opener answers what it likes). (3) `fatalError` returns where the halt seam does (a test): the
# function then answers the opener's NULL, `nothing`, where upstream has ended the process. (4) `errno` is read as the opener leaves it (`Libc.errno`).
"""
    openResourceDB(gd, ld, executable, is_hash_bang[, opener])

Find the resource database: the file of `-x` (not for a `#!` script), else the executable's name with the extension `prc`, else
`swipl.prc` next to it, else `boot.prc` in the home directory; the first that `opener(ld, name, RC_RDONLY)` opens (pl-init.c). `nothing`
where none opens. A `-x` file that does not open is a fatal error.
"""
function openResourceDB(
    gd::PL_global_data{T}, ld::PL_local_data{T}, executable::String, is_hash_bang::Bool,
    opener::F
) where {T, F}
    Libc.errno(0)                                       # errno = 0
    bootFrom = gd.options.bootFrom
    if !is_hash_bang && bootFrom !== nothing           # -x file
        rc = opener(ld, bootFrom, RC_RDONLY)
        if rc === nothing
            err = Libc.errno()
            why = err != 0 ? OsError(err) : "not a ZIP file"
            msg = string("Could not open resource database \"", bootFrom, "\": ", why)
            fatalError(gd, ld, msg)
        end
        return rc
    end

    tmp = replace_extension(executable, "prc")         # strcpy(tmp, GD->paths.executable)
    rc = opener(ld, tmp, RC_RDONLY)
    rc === nothing || return rc
    exe = PrologPath(tmp)
    exedir = exe === nothing ? nothing : DirName(exe)
    if exedir !== nothing && ncodeunits(exedir) + ncodeunits("/swipl.prc") + 1 < PATH_MAX
        rc = opener(ld, exedir * "/swipl.prc", RC_RDONLY)
        rc === nothing || return rc
    end

    home = gd.defaults_home
    if home !== nothing
        if ncodeunits(home) + 1 + ncodeunits(SWIPL_BOOT_BASE) < PATH_MAX
            return opener(ld, string(home, "/", SWIPL_BOOT_BASE), RC_RDONLY)
        else
            Libc.errno(Int(ENAMETOOLONG))
        end
    end
    return nothing
end

function openResourceDB(
    gd::PL_global_data{T}, ld::PL_local_data{T}, executable::String, is_hash_bang::Bool
) where {T}
    return openResourceDB(gd, ld, executable, is_hash_bang, zip_open_archive)
end

# ----- INIT2 (class A, edit-only): the option-list and path helpers, `initDefaults`, `loadStateOptions`, the Emacs helpers -----

# PORT: pl-init.c opt_append
# (swipl-devel 18168e629eab, src/pl-init.c:308-319)
# DIVERGES (representation only): the option lists are `Vector{String}` (src/pl-global.jl `pl_options_t`), so the walk to the end of the
# linked list is `push!`; `store_string` (a malloc'ed copy) is the String itself, immutable and garbage collected.
"Append the string `s` to the option list `l` (pl-init.c `opt_append`). True."
function opt_append(l::Vector{String}, s::AbstractString)::Bool
    push!(l, String(s))
    return true
end

# PORT: pl-init.c cleanupOptListP
# (swipl-devel 18168e629eab, src/pl-init.c:929-943)
# DIVERGES (representation only): the list is a `Vector{String}`: emptying it drops the references (`remove_string`, `freeHeap`).
"Empty the option list `l` (pl-init.c `cleanupOptListP`)."
function cleanupOptListP(l::Vector{String})::Nothing
    empty!(l)
    return nothing
end

# PORT: pl-init.c cleanupPaths
# (swipl-devel 18168e629eab, src/pl-init.c:945-966)
# DIVERGES: `systemDefaults.startup`, `GD->os.myhome` (and the Windows-only `GD->paths.module`) have no field in the kernel's database record
# (`systemDefaults.startup` is the keyword `startup` of `initDefaultOptions!`), so there is nothing to clear for them; `systemDefaults.home` is
# `gd.defaults_home`, `GD->paths.executable` is `gd.paths_executable`.
"Clear the strings and the lists of the paths and options of the database `gd` (pl-init.c `cleanupPaths`, run by `PL_cleanup`)."
function cleanupPaths!(gd::PL_global_data)::Nothing
    o = gd.options
    gd.paths_executable = setStringP(gd.paths_executable, nothing)
    gd.defaults_home = setStringP(gd.defaults_home, nothing)
    o.systemInitFile = setStringP(o.systemInitFile, nothing)
    o.compileOut = setStringP(o.compileOut, nothing)
    o.topLevel = setStringP(o.topLevel, nothing)
    o.initFile = setStringP(o.initFile, nothing)
    o.saveclass = setStringP(o.saveclass, nothing)
    o.on_error = setStringP(o.on_error, nothing)
    o.on_warning = setStringP(o.on_warning, nothing)
    cleanupOptListP(o.scriptFiles)   # GD->options.scriptFiles
    cleanupOptListP(o.goals)   # GD->options.goals
    cleanupOptListP(o.search_paths)   # GD->options.search_paths
    return nothing
end

# ORIGINAL (S13PLAT3): `systemDefaults.stack_limit` and `table_space`, the two `getDefaultsFromRegistry` may set after `initDefaults`
# has given them DEFSTACKLIMIT and DEFTABLE.
"The default stack limit and table space in bytes: 1 GiB each, on Windows what the registry says (pl-init.c `initDefaults`)."
function _system_stack_defaults()::@NamedTuple{stack_limit::Int, table_space::Int}
    @static if Sys.iswindows()
        defaults = SystemDefaults()
        defaults.stack_limit = defaults.table_space = 1 << 30
        getDefaultsFromRegistry(defaults)
        return (stack_limit=defaults.stack_limit, table_space=defaults.table_space)
    end
    return (stack_limit=1 << 30, table_space=1 << 30)
end

# PORT: pl-init.c initDefaults
# (swipl-devel 18168e629eab, src/pl-init.c:969-1005)
# DIVERGES: `systemDefaults` is the returned record (the C global's fields `arch`, `stack_limit`, `table_space`, `shared_table_space`, `goal`,
# `toplevel`, `notty`; `home` and `startup` are set by `initPaths`, not here), the values are the build's (DEFSTACKLIMIT and DEFTABLE
# 1 GiB, pl-init.h:131-138; NOTTYCONTROL not defined: false). `GD->signals.sig_alert`
# is set by `initSignals!`, which makes the handler table. `GD->io_initialised` is the local data's `IO_initialised`.
# The flag-mask bits are the local data's (`setPrologFlagMask!`); the test for the flag `tty_control` is its entry in the table of `gd`.
"""
    initDefaults!(gd, ld) -> NamedTuple

Set the build's system defaults and the run state at the start of `PL_initialise` (pl-init.c `initDefaults`): not initialised, not a
boot session, the I/O not initialised, the mask bits `PLFLAG_TTY_CONTROL` (unless the flag `tty_control` exists already),
`PLFLAG_DEBUGINFO` and `PLFLAG_GCTHREAD` set. Returns `systemDefaults`.
"""
function initDefaults!(gd::PL_global_data{T}, ld::PL_local_data{T}) where {T}
    space = _system_stack_defaults()
    sd = (
        arch=PLARCH, stack_limit=space.stack_limit, table_space=space.table_space,
        shared_table_space=1 << 30,
        goal=nothing, toplevel="default", notty=false
    )
    ld.IO_initialised = false                           # GD->io_initialised = false
    gd.initialised = false                              # GD->initialised = false
    gd.bootsession = false
    if current_prolog_flag(gd, "tty_control") === nothing
        if sd.notty
            clearPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)
        else
            setPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)
        end
    end
    setPrologFlagMask!(ld, PLFLAG_DEBUGINFO)
    setPrologFlagMask!(ld, PLFLAG_GCTHREAD)
    return sd
end

# PORT: pl-init.c setupGNUEmacsInferiorMode
# (swipl-devel 18168e629eab, src/pl-init.c:838-862)
# DIVERGES: `Getenv` is `getenv3` (an unset variable is `nothing`); on Windows the three standard
# streams get `SIO_ISATTY`. The databases are arguments. The flag `emacs_inferior_process` is defined with `setPrologFlag`
# (upstream: `PL_set_prolog_flag(.., PL_BOOL|FF_READONLY, val)`, whose first branch is the same definition once the I/O is up).
"""
    setupGNUEmacsInferiorMode(gd, ld) -> Bool

Where the process runs under GNU Emacs (`EMACS` or `INSIDE_EMACS` non-empty, or `INFERIOR` equal to `yes`) set the flag `tty_control`
to false; define the read-only flag `emacs_inferior_process` as whether it does (pl-init.c). Returns that value.
"""
function setupGNUEmacsInferiorMode(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    e = getenv3("EMACS")
    i = getenv3("INSIDE_EMACS")
    f = getenv3("INFERIOR")
    val =
        (e !== nothing && !isempty(e)) || (i !== nothing && !isempty(i)) ||
        (f !== nothing && f == "yes")
    @static if Sys.iswindows()
        for s in (Sinput(ld), Soutput(ld), Serror(ld))
            val && s !== nothing && (s.flags |= SIO_ISATTY)
        end
    end
    val && PL_set_prolog_flag(gd, ld, "tty_control", false)
    setPrologFlag(gd, "emacs_inferior_process", FT_BOOL | FF_READONLY, val, 0)
    return val
end

# PORT: pl-init.c initDefaultOptions
# (swipl-devel cbf4e189, src/pl-init.c:1073-1092)
# DIVERGES: `systemDefaults` are keyword arguments: `stack_limit` and `table_space` (DEFSTACKLIMIT, DEFTABLE: 1 GiB,
# pl-init.h:131-138), `toplevel` (`default`), `startup` (DEFSTARTUP, absent in the pinned build's configuration: `nothing`)
# and `goal` (none). The set of these is the build's, not the run's.
"Set the options to their defaults, as `initDefaultOptions` does before the command line is read (pl-init.c)."
function initDefaultOptions!(
    o::pl_options_t;
    stack_limit::Int=1 << 30,
    table_space::Int=1 << 30,
    toplevel::String="default",
    startup::Union{Nothing, String}=nothing,
    goal::Union{Nothing, String}=nothing
)::pl_options_t
    o.stackLimit = stack_limit
    o.tableSpace = table_space
    o.sharedTableSpace = table_space                   # O_PLMT: systemDefaults.shared_table_space
    o.compileOut = "a.out"
    o.topLevel = toplevel
    o.initFile = startup
    o.saveclass = "none"
    o.on_error = "print"
    o.on_warning = "print"
    o.bootFrom = nothing
    cleanupOptListP(o.scriptFiles)
    cleanupOptListP(o.goals)
    goal === nothing || opt_append(o.goals, goal)      # opt_append(&GD->options.goals, systemDefaults.goal)
    return o
end

# PORT: pl-init.c getVarFromStream
# (swipl-devel 18168e62, src/pl-init.c:1018-1053)
# DIVERGES (TYPE): the name and the value are the answer, a `(name, value)` tuple, and `nothing` is upstream's `false` (end of file in the name
# part); upstream fills two `tmp_buffer`s. A name that ends in a newline is dropped and the scan starts again, as `goto again`.
# DIVERGES (MEMORY): the two buffers are Julia vectors in the call's own locals: on a second thread nothing is shared (the stream argument is
# the caller's), and the garbage collector owns their lifetime (`discardBuffer` has no twin). A byte that is not UTF-8 stays as it is in the `String`.
"""
    getVarFromStream(s) -> Union{Nothing, Tuple{String, String}}

The next `NAME=VALUE` line of the stream `s` (pl-init.c): a line without `=` is skipped, the value ends at a newline or at the end of the
file; `nothing` where the end of the file comes before the `=` of a name.
"""
function getVarFromStream(s::IOSTREAM)::Union{Nothing, Tuple{String, String}}
    while true                                                  # again:
        name = UInt8[]
        c = 0
        found = false
        while !found
            c = Sgetc(s)
            c == EOF && return nothing
            if c == Int('=')
                found = true                                    # goto do_value
            elseif c == Int('\n')
                empty!(name)                                    # discardBuffer(name); goto again
                continue
            else
                push!(name, UInt8(c & 0xff))                    # (char)c
            end
        end
        value = UInt8[]
        while true
            c = Sgetc(s)
            (c == EOF || c == Int('\n')) && return (String(name), String(value))
            push!(value, UInt8(c & 0xff))
        end
    end
end

# PORT: pl-init.c loadStateOptions
# (swipl-devel 18168e62, src/pl-init.c:1055-1066)
# DIVERGES: `gd` and `ld` are arguments (`set_pl_option`). Its two buffers (`discardBuffer`) are `getVarFromStream`'s Julia vectors: on a second thread
# nothing is shared, and the garbage collector owns them.
"""
    loadStateOptions(gd, ld, opts) -> Bool

Read the `NAME=VALUE` lines of the stream `opts` and set each as the option `NAME` (`set_pl_option`); true when at least one line was read,
whether or not the option exists (pl-init.c).
"""
function loadStateOptions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, opts::IOSTREAM
)::Bool where {T}
    rc = false
    while true
        nv = getVarFromStream(opts)
        nv === nothing && break
        set_pl_option(gd, ld, nv[1], nv[2])
        rc = true                                               # check really modified?
    end
    return rc
end

# PORT: pl-init.c setTraditional
# (swipl-devel 18168e629eab, src/pl-init.c:1095-1103)
# DIVERGES: (1) `GD` is the argument. (2) The two list constants are fixed when the database is made (`setupProlog(T, traditional)`), as in
# upstream's own order: the option is read before `setupProlog` makes the atoms. On a database made for the option, `resetListAtoms` finds
# nothing to change. On a finished SWI-7 database it is a `NotPortedError` by name: its clauses and procedures already hold the text atoms
# `'.'` and `'[]'`, and a second atom of the same text would break the identity of atoms. (3) The refusal comes BEFORE the flag write.
"""
    setTraditional!(gd) -> Bool

Set `GD->options.traditional` (`--traditional`: no version 7 extensions) and return true (pl-init.c). A finished database that was
not made for the option (`traditional_global_data`) is refused by name, the flag left unwritten.
"""
function setTraditional!(gd::PL_global_data{T})::Bool where {T}
    if gd.atoms.initialised                            # GD->atoms.table
        is_reserved_symbol(gd.atom_nil) && throw(
            NotPortedError{T}(
                mk_sym(T, :traditional),
                "--traditional (setTraditional, resetListAtoms) on a database made without it",
                "R2 LB7"
            )
        )
        resetListAtoms(gd.atoms)
    end
    gd.options.traditional = true
    return true
end

# ORIGINAL: upstream loads the boot state, compiled by a SWI-7 process, into a process started with `--traditional`. Here the boot files are
# compiled in the new database itself, so they are read with the SWI-7 syntax, and what the option turns off is turned off after them:
# the module flags (pl-modul.c:96), the two operators (pl-op.c:740) and the three Prolog flags (pl-prologflag.c:2703-2708).
"Give the booted database `gd`, made with the traditional list constants, the syntax of `--traditional`."
function _traditional_syntax!(gd::PL_global_data{T})::Nothing where {T}
    setTraditional!(gd)
    for m in gd.modules.modules
        m === nothing || (m.flags &= ~(DBLQ_STRING | BQ_CODES | O_RATIONAL_SYNTAX))
    end
    ops = MODULE_system(gd).operators
    delete!(ops, sym_key(mk_sym(T, Symbol("."))))
    delete!(ops, sym_key(mk_sym(T, Symbol(":="))))
    setPrologFlag(gd, "double_quotes", FT_ATOM, "codes")
    setPrologFlag(gd, "back_quotes", FT_ATOM, "symbol_char")
    setPrologFlag(gd, "traditional", FT_BOOL | FF_READONLY, true, 0)
    return nothing
end

# ORIGINAL: the option words of `parseCommandLineOptions`, read for `--traditional` and `-x` alone, before there is a database to give them to.
"Whether the command line `argv` (the program name first) has the option `--traditional`."
_argv_traditional(argv::AbstractVector{<:AbstractString})::Bool =
    _argv_options(argv).traditional

"Whether the command line `argv` (the program name first) has the options `--traditional` and `-x state`."
function _argv_options(
    argv::AbstractVector{<:AbstractString}
)::@NamedTuple{traditional::Bool, state::Bool}
    traditional = state = false
    k = firstindex(argv) + 1
    while k <= lastindex(argv) && startswith(argv[k], '-')
        s = argv[k]
        s == "--" && break                              # swipl <plargs> -- <app-args>
        if startswith(s, "--")
            is_longopt(SubString(s, 3), "traditional") === nothing || (traditional = true)
        elseif s == "-D"
            k += 1
        elseif s != "-tty" && !startswith(s, "-D")
            state |= 'x' in s
            k += count(in("dpxofFlsgt"), s)            # the letters that take the next word
        end
        k += 1
    end
    return (; traditional, state)
end

# ORIGINAL: upstream's process has an empty database until `PL_initialise` loads a state into it: that of the system (boot.prc) or the one
# `-x` names. Here a database is the copy of the booted template (src/gd_template.jl), which stands for the system's state; for a
# saved state, which holds the system's modules itself, it is one that has no program yet (`setupProlog`).
"A new database for a process started with the command line `argv`: the booted template's copy (`command`, for the command's one database: the kept state's, `process_global_data`), or without a program where `argv` has `-x state` or the program carries a state (`carried`)."
function _new_database(
    ::Type{T}, argv::AbstractVector{<:AbstractString}; carried::Bool=false,
    command::Bool=false
)::PL_global_data{T} where {T}
    (; traditional, state) = _argv_options(argv)
    # a state in the program itself: for class(runtime), the default, the command line holds only arguments of the program
    carried && return setupProlog(T, false)
    state && return setupProlog(T, traditional)
    traditional && return traditional_global_data(T)
    return command ? process_global_data(T) : PL_global_data{T}()
end

# ORIGINAL: upstream opens its executable as a zip before it knows what the database will hold (pl-init.c :1517); here the database is
# made before `PL_initialise`, so its choice needs this test first.
"Whether the file `file` ends in a zip archive: its last 65557 bytes (the longest end record) hold the signature `PK\\x05\\x06`."
function _carries_state(file::String)::Bool
    isfile(file) || return false
    return open(file, "r") do io
        seek(io, max(0, filesize(io) - 65557))
        findlast(b"PK\x05\x06", read(io)) !== nothing
    end
end

"Whether the database `gd` has the program of the boot files, or of a state that was loaded: `'\$initialise'/0` of `system` is defined."
function _has_program(gd::PL_global_data{T})::Bool where {T}
    proc = isCurrentProcedure(
        sym_key(mk_sym(T, Symbol("\$initialise"))), 0, MODULE_system(gd)
    )
    return proc !== nothing && _impl_any_defined(proc.definition)
end

# PORT: pl-init.c memarea_limit
# (swipl-devel cbf4e189, src/pl-init.c:780-806; MEMAREA_INVALID_SIZE :780)
# DIVERGES: the size is an `Int` and `MEMAREA_INVALID_SIZE` is `nothing`. A negative number and a number above 64 bits are
# invalid here; upstream casts them to `size_t` (a huge limit, or a read of the unused part of the `number` union).
"""
    memarea_limit(ld, s) -> Union{Nothing, Int}

The size in bytes of `s`: an integer and an optional suffix `k`/`K` (KiB), `m`/`M` (MiB), `g`/`G` (GiB) or `b`/`B` (bytes),
`nothing` where `s` is anything else (pl-init.c).
"""
function memarea_limit(
    ld::PL_local_data{T}, s::AbstractString
)::Union{Nothing, Int} where {T}
    b = UInt8[codeunits(s); 0x00]                        # the C string, EOS-terminated
    n = number()
    rc, q = str_number(ld, b, 1, n, UInt32(0))
    if rc == NUM_OK && n.type === V_INTEGER && n.i >= 0
        c = b[q]                                         # *q
        clearNumber(n)
        c == 0x00 && return n.i
        (c == UInt8('k') || c == UInt8('K')) && return n.i * 1024
        (c == UInt8('m') || c == UInt8('M')) && return n.i * 1024 * 1024
        (c == UInt8('g') || c == UInt8('G')) && return n.i * 1024 * 1024 * 1024
        (c == UInt8('b') || c == UInt8('B')) && return n.i
        return nothing
    end
    clearNumber(n)
    return nothing
end

# PORT: pl-init.c parseCommandLineOptions
# (swipl-devel cbf4e189, src/pl-init.c:1113-1347; the macros optionString and optionList :100-117)
# DIVERGES: (1) the records `o` and `cmd` (`GD->options`, `GD->cmdline`) and the databases are arguments; the arguments left over
# (`argvleft`) are the value and `nothing` is upstream's `-1`. (2) `-d topic` reports an unknown topic
# on the local data's messages (`prolog_debug_from_string`), as every `Sdprintf` here. (3) `--traditional` (`setTraditional`) needs
# a database made for it (`traditional_global_data`, which `PL_initialise!(T, argv)` chooses); on any other it is a `NotPortedError`. (4) `--sigalert=N` waits
# in `o`: the handler table is made before the options are read, so `PL_initialise!` puts the signal there. (5) `--no-tty`/`--tty` go through `PL_set_prolog_flag("tty_control", ...)` as
# upstream and so raise where the flag's value changes (os/pl-prologflag.jl: no terminal control). (6) `-b` sets
# `gd.bootsession`. (7) the `-tty` warning (`Sdprintf`) is collected on `ld.messages` (`_qlf_Sdprintf!`).
# The options are read before `$initialise` runs: the Prolog flags the mask bits feed
# (`debug`, `signals`, `debug_on_interrupt`) are re-read from the mask by `apply_options_to_flags!`.
"""
    parseCommandLineOptions(gd, ld, o, cmd, argv) -> Union{Nothing, Vector{String}}

Read the options of the command line `argv` (without the program name) into `o` and `cmd`, up to the first word that is not an
option or the word `--` (which stays, with everything after it, in the answer): the arguments left for the application, or `nothing`
for an error (an unknown or incomplete option, a bad value) (pl-init.c).
"""
function parseCommandLineOptions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, o::pl_options_t, cmd::pl_cmdline_t,
    argv0::AbstractVector{<:AbstractString}
)::Union{Nothing, Vector{String}} where {T}
    argvleft = String[]
    o.xpce = -1
    n = length(argv0)
    k = 1
    while k <= n && startswith(argv0[k], '-')            # argv[0][0] == '-'
        s = SubString(String(argv0[k]), 2)               # &argv[0][1]
        if startswith(s, '-')                            # long options
            s = SubString(s, 2)
            isempty(s) && break                          # swipl <plargs> -- <app-args>
            rc = _parse_long_option!(gd, ld, o, cmd, s)
            rc < 0 && return nothing
            rc > 0 && !o.compile && push!(argvleft, String(argv0[k]))
            k += 1
            continue
        end
        if s == "tty"
            _qlf_Sdprintf!(ld, "Warning: `-tty` is deprecated.  Please use `--no-tty`\n")
            PL_set_prolog_flag(gd, ld, "tty_control", false)
            k += 1
            continue
        end
        if startswith(s, 'D')
            def = SubString(s, 2)
            if isempty(def)                              # -D name=value
                k < n || return nothing
                def = argv0[k + 1]
                k += 1
            end
            is_early_define(def) || opt_append(o.defines, def)       # setEarlyDefines() did these
            k += 1
            continue
        end
        atfirst = true
        for c in s
            if c == 'd'
                k < n || return nothing
                k += 1
                prolog_debug_from_string(gd, ld, argv0[k], 1)
            elseif c == 'p'
                k < n || return nothing
                k += 1
                opt_append(o.search_paths, argv0[k])
            elseif c == 'O'
                cmd.optimise = true
            elseif c == 'x'
                k < n || return nothing
                k += 1
                o.bootFrom = String(argv0[k])
            elseif c == 'o'
                k < n || return nothing
                k += 1
                o.compileOut = String(argv0[k])
            elseif c == 'f'
                k < n || return nothing
                k += 1
                o.initFile = String(argv0[k])
            elseif c == 'F'
                k < n || return nothing
                k += 1
                o.systemInitFile = String(argv0[k])
            elseif c == 'l' || c == 's'
                k < n || return nothing
                k += 1
                opt_append(o.scriptFiles, argv0[k])
            elseif c == 'g'
                k < n || return nothing
                k += 1
                opt_append(o.goals, argv0[k])
            elseif c == 't'
                k < n || return nothing
                k += 1
                o.topLevel = String(argv0[k])
            elseif c == 'c'
                o.compile = true
            elseif c == 'b'
                gd.bootsession = true
            elseif c == 'q'
                o.silent = true
            else
                atfirst || return nothing                  # a letter after others: error
                push!(argvleft, String(argv0[k]))        # an unknown option stays for the application
                break
            end
            atfirst = false
        end
        k += 1
    end
    while k <= n                                         # for(; argc>0; ...) the rest
        push!(argvleft, String(argv0[k]))
        k += 1
    end
    return argvleft
end

# The chain of `if ( rc=is_bool_opt(...) ) ... else if ( optval=is_longopt(...) )` of the long options of
# `parseCommandLineOptions`: `0` the option was taken, `1` it is none of these (the caller leaves it for the application),
# `-1` an error.
function _parse_long_option!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, o::pl_options_t, cmd::pl_cmdline_t,
    s::AbstractString
)::Int where {T}
    rc, b = is_bool_opt(s, "quiet")
    if rc != 0
        rc == 1 || return -1
        b && (o.silent = true)
        return 0
    end
    rc, b = is_bool_opt(s, "debug_on_interrupt")
    if rc != 0
        rc == 1 || return -1
        b && setPrologFlagMask!(ld, PLFLAG_DEBUG_ON_INTERRUPT)
        return 0
    end
    rc, b = is_bool_opt(s, "debug")
    if rc != 0
        rc == 1 || return -1
        b || clearPrologFlagMask!(ld, PLFLAG_DEBUGINFO)
        return 0
    end
    rc, b = is_bool_opt(s, "signals")
    if rc != 0
        rc == 1 || return -1
        if !b
            clearPrologFlagMask!(ld, PLFLAG_SIGNALS)
            o.nosignals = true
        end
        return 0
    end
    rc, b = is_bool_opt(s, "threads")
    if rc != 0
        rc == 1 || return -1
        b || (o.nothreads = true)
        return 0
    end
    rc, b = is_bool_opt(s, "tty")
    if rc != 0
        rc == 1 || return -1
        PL_set_prolog_flag(gd, ld, "tty_control", b)
        return 0
    end
    rc, b = is_bool_opt(s, "pce")
    if rc != 0
        rc == 1 || return -1
        o.xpce = b ? 1 : 0
        return 0
    end
    rc, b = is_bool_opt(s, "packs")
    if rc != 0
        rc == 1 || return -1
        cmd.packs = b
        return 0
    end
    optval = is_longopt(s, "pldoc")
    if optval !== nothing
        o.pldoc_server = optval
        return 0
    end
    is_longopt(s, "home") !== nothing && return 0        # already handled
    Sys.iswindows() && _win_app_option!(o, s) && return 0
    if is_longopt(s, "traditional") !== nothing
        setTraditional!(gd)                              # raises on a database not made for the option
        return 0
    end
    optval = Sys.iswindows() ? nothing : is_longopt(s, "sigalert")   # #if O_SIGNALS && defined(SIG_ALERT)
    if optval !== nothing
        sig, nread = _strtol10(optval)
        (nread > 0 && nread == ncodeunits(optval) && sig >= 0 && sig < 32) || return -1
        o.sigalert = sig                                 # GD->signals.sig_alert: DIVERGES 4
        return 0
    end
    optval = is_longopt(s, "stack_limit")
    if optval !== nothing
        size = memarea_limit(ld, optval)
        size === nothing && return -1
        o.stackLimit = size
        return 0
    end
    optval = is_longopt(s, "table_space")
    if optval !== nothing
        size = memarea_limit(ld, optval)
        size === nothing && return -1
        o.tableSpace = size
        return 0
    end
    optval = is_longopt(s, "shared_table_space")
    if optval !== nothing
        size = memarea_limit(ld, optval)
        size === nothing && return -1
        o.sharedTableSpace = size
        return 0
    end
    optval = is_longopt(s, "dump-runtime-variables")
    if optval !== nothing
        o.config = optval
        return 0
    end
    optval = is_longopt(s, "on-error")
    if optval !== nothing
        on_error_style(optval) || return -1
        o.on_error = optval
        return 0
    end
    optval = is_longopt(s, "on-warning")
    if optval !== nothing
        on_error_style(optval) || return -1
        o.on_warning = optval
        return 0
    end
    return 1
end

# ORIGINAL (S13PLAT6): the `#ifdef __WINDOWS__` case of parseCommandLineOptions, a function of its own so that any system can test it.
"Set the option `win_app` when the word `s` (without its `--`) is `win-app` (pl-init.c)."
function _win_app_option!(o::pl_options_t, s::AbstractString)::Bool
    is_longopt(s, "win_app") === nothing && return false
    o.win_app = true                                    # GD->options.win_app = true
    return true
end

# ----- '$usage'/0 (R2 LB7): the text of `swipl --help` -----
# PORT: pl-init.c usage as USAGE_TEXT
# (swipl-devel cbf4e189, src/pl-init.c:1699-1769)
# DIVERGES: the lines in the pinned build's configuration (O_PLMT: `--shared-table-space`; no O_DEBUG: no `-d topic`; `usage_text` adds the line of Windows),
# one text, `%s` the program name. The program name is `swipl` always: upstream's `if ( os_argc <= 0 || (prog = BaseName(...)) )
# prog = "swipl"` assigns it where the BaseName call succeeds too (the condition is true either way), so `prog` is `swipl`
# whatever `os_argv[0]` is; the measured output of swipl 10.1.19 is this text with `swipl` (evidence/LB7/usage.txt).
const USAGE_TEXT = """%s: Usage:
    1) %s [options] prolog-file ... [-- arg ...]
    2) %s [options] [-o executable] -c prolog-file ...
    3) %s app ...        Use "%s app list" for available apps
    4) %s --help         Display this message
    5) %s --version      Display version information
    6) %s --abi-version  Display ABI version key
    7) %s --arch         Display architecture
    8) %s --dump-runtime-variables[=format]
                            Dump link info in sh(1) format

Options:
    -x state                 Start from state (must be first)
    -g goal                  Run goal (may be repeated)
    -t toplevel              Toplevel goal
    -f file                  User initialisation file
    -F file                  Site initialisation file
    -l file                  Script source file
    -s file                  Script source file
    -p alias=path            Define file search path 'alias'
    -Dname[=value]           Set a Prolog flag (may be repeated)
    -O                       Optimised compilation
    --on-error=style         One of print, halt or status
    --on-warning=style       One of print, halt or status
    --tty[=bool]             (Dis)allow tty control
    --packs[=bool]           Do (not) attach add-ons
    --signals[=bool]         Do (not) modify signal handling
    --sigalert[=num]         Use signal num for alerting threads
    --threads[=bool]         Do (not) allow for threads
    --debug[=bool]           Do (not) generate debug info
    --debug-on-interrupt[=bool] Trap the debugger on interrupt
    --quiet[=bool] (-q)      Do (not) suppress informational messages
    --traditional            Disable extensions of version 7
    --home[=DIR]             Print home or use DIR as SWI-Prolog home
    --stack-limit=size[BKMG] Specify maximum size of Prolog stacks
    --table-space=size[BKMG] Specify maximum size of SLG tables
    --shared-table-space=size[BKMG] Maximum size of shared SLG tables
    --pce[=bool]             Make the xpce gui available
    --pldoc[=port]           Start PlDoc server [at port]

Boolean options may be written as --name=bool, --name, --no-name or --noname.
Both '-' or '_' are accepted as word-separator for long options.
"""

"The text `usage()` writes to `Serror`: `USAGE_TEXT` with the program name `swipl`, on Windows one line more (pl-init.c)."
function usage_text(win::Bool=Sys.iswindows())::String
    text = replace(USAGE_TEXT, "%s" => "swipl")
    win || return text
    last = "Start PlDoc server [at port]\n"
    return replace(
        text, last => last * "    --win-app\t\t  Behave as Windows application\n"
    )
end

"Write the usage text to the process's error stream (pl-init.c `usage`). True."
function usage(ld::PL_local_data)::Bool
    s = Serror(ld)::IOSTREAM                    # Sfprintf(Serror, *lp, prog)
    PutString(usage_text(), s)
    Sflush(s)
    return true
end

# `PLVERSION_TAG` (a build-time macro, "" unless the build defines it) is the constant below.
"The release tag of the version (pl-init.c `PLVERSION_TAG`: empty unless the build names one)."
const PLVERSION_TAG = ""

# PORT: pl-init.c version
# (swipl-devel 18168e62, src/pl-init.c:1783-1795)
# DIVERGES: `PLVERSION_TAG` is the constant above; the text is flushed, as `usage` does (upstream's `exit(0)` flushes it).
"Write `SWI-Prolog version MAJOR.MINOR.PATCH[-TAG] for ARCH` and a newline to `Soutput` (pl-init.c `version`, `--version`). True."
function version(ld::PL_local_data)::Bool
    tag = PLVERSION_TAG
    s = Soutput(ld)::IOSTREAM                   # Sprintf(...)
    PutString(
        string(
            "SWI-Prolog version ",
            PLVERSION ÷ 10000, ".", (PLVERSION ÷ 100) % 100, ".", PLVERSION % 100,
            isempty(tag) ? "" : "-", tag,
            " for ", PLARCH, "\n"
        ),
        s
    )
    Sflush(s)
    return true
end

# PORT: pl-init.c arch
# (swipl-devel 18168e62, src/pl-init.c:1827-1832)
# DIVERGES: the text is flushed, as `version` does.
"Write the architecture name (`PLARCH`) and a newline to `Soutput` (pl-init.c `arch`, `--arch`). True."
function arch(ld::PL_local_data)::Bool
    s = Soutput(ld)::IOSTREAM
    PutString(string(PLARCH, "\n"), s)
    Sflush(s)
    return true
end

# PORT: pl-init.c giveVersionInfo
# (swipl-devel 18168e62, src/pl-init.c:1834-1853)
# DIVERGES: `--abi_version` prints the key of `abi_version()`: the kernel's own two signatures.
"True when the word `a` is `--help`, `--arch`, `--version` or `--abi_version` (and the text was written to the stream those write to); false otherwise (pl-init.c `giveVersionInfo`)."
function giveVersionInfo(ld::PL_local_data{T}, a::AbstractString)::Bool where {T}
    startswith(a, "--") || return false
    w = SubString(a, 3)
    v = is_longopt(w, "help")
    v !== nothing && isempty(v) && return usage(ld)
    v = is_longopt(w, "arch")
    v !== nothing && isempty(v) && return arch(ld)
    v = is_longopt(w, "version")
    v !== nothing && isempty(v) && return version(ld)
    v = is_longopt(w, "abi_version")
    v !== nothing && isempty(v) && return print_abi_version(ld, abi_version())
    return false
end

# PORT: pl-init.c BAD_HOME_NO_ABI
"`check_home` answer: the directory has no `ABI` file (pl-init.c)."
const BAD_HOME_NO_ABI = -1
# PORT: pl-init.c BAD_HOME_BAD_ABI
"`check_home` answer: the `ABI` file is empty or unreadable (pl-init.c)."
const BAD_HOME_BAD_ABI = -2
# PORT: pl-init.c BAD_HOME_ABI_MISMATCH
"`check_home` answer: the `ABI` file names another ABI than the running system's (pl-init.c)."
const BAD_HOME_ABI_MISMATCH = -3
# PORT: pl-init.c BAD_HOME_NO_DIR
"`check_home` answer: the directory does not exist (pl-init.c)."
const BAD_HOME_NO_DIR = -4
# PORT: pl-init.c ABI_MAX
"The size of the buffer the `ABI` file's first line is read into, the end mark included (pl-init.c)."
const ABI_MAX = 50

# PORT: pl-init.c remove_trailing_whitespace
# DIVERGES: the bytes `<= ' '` are removed (upstream compares a plain `char`, whose signedness is the platform's: with a signed `char`
# every byte of a multibyte character would be removed too); the result is a new string, not an in-place cut.
"`s` without its trailing bytes `<= ' '` (pl-init.c)."
function remove_trailing_whitespace(s::AbstractString)::String
    b = codeunits(s)
    e = length(b)
    while e > 0 && b[e] <= 0x20
        e -= 1
    end
    return String(b[1:e])
end

# PORT: pl-init.c match_abi_version
"1 when the ABI the system requires is the one the home's `ABI` file names, else `BAD_HOME_ABI_MISMATCH` (pl-init.c)."
match_abi_version(required::AbstractString, match::AbstractString)::Int =
    required == match ? 1 : BAD_HOME_ABI_MISMATCH

# PORT: pl-init.c check_home
# DIVERGES: the system's ABI string (upstream's `abi_version()`, built from `PL_FLI_VERSION`, `PL_QLF_LOADVERSION`, the foreign-table
# signature and `VM_SIGNATURE`: the zero-argument `abi_version` below) is the argument `abi`; the file is read with Julia's `open`, at most `ABI_MAX-1`
# bytes up to the first newline, as `Sfgets` reads it. An unreadable file after a successful open is an empty one (`BAD_HOME_BAD_ABI`).
"""
    check_home(dir, abi) -> Int

1 when `dir/ABI` names the ABI `abi`, else `BAD_HOME_ABI_MISMATCH`, `BAD_HOME_BAD_ABI` (no first line), `BAD_HOME_NO_ABI` (no
such file, but the directory exists) or `BAD_HOME_NO_DIR` (pl-init.c).
"""
function check_home(dir::AbstractString, abi::AbstractString)::Int
    abi_file_name = string(dir, "/ABI")
    fd = try
        open(abi_file_name, "r")
    catch
        nothing
    end
    if fd !== nothing
        raw = try
            read(fd, ABI_MAX - 1)
        catch
            UInt8[]
        finally
            close(fd)
        end
        isempty(raw) && return BAD_HOME_BAD_ABI               # Sfgets: NULL
        nl = findfirst(==(0x0a), raw)
        nl === nothing || (raw = raw[1:nl])                   # up to and including the newline
        return match_abi_version(abi, remove_trailing_whitespace(String(raw)))
    end
    return ExistsDirectory(String(dir)) ? BAD_HOME_NO_ABI : BAD_HOME_NO_DIR   # `isdir` throws on a too long name
end

# PORT: pl-init.c warn_bad_home
# DIVERGES: `Sdprintf` is collected on the local data's `messages` (`_qlf_Sdprintf!`), as the other kernel diagnostics.
"Report why the home `dir` is no good (`code` from `check_home`) after `prefix` (pl-init.c)."
function warn_bad_home(
    ld::PL_local_data, prefix::AbstractString, dir::AbstractString, code::Int
)::Nothing
    why = "?"
    if code == BAD_HOME_NO_ABI
        why = "no ABI file"
    elseif code == BAD_HOME_BAD_ABI
        why = "invalid ABI file"
    elseif code == BAD_HOME_ABI_MISMATCH
        why = "ABI mismatch"
    elseif code == BAD_HOME_NO_DIR
        why = "no such directory"
    end
    _qlf_Sdprintf!(ld, string(prefix, dir, ": ", why, "\n"))
    return nothing
end

# PORT: pl-init.c PLHOMEVAR_1
"The first environment variable that names the home (the build's `PLHOMEVAR_1`: `\$SWI_HOME_DIR`, as the comment above `findHome` says)."
const PLHOMEVAR_1 = "SWI_HOME_DIR"
# PORT: pl-init.c PLHOMEVAR_2
"The second environment variable that names the home (the build's `PLHOMEVAR_2`: `\$SWIPL`)."
const PLHOMEVAR_2 = "SWIPL"
# PORT: pl-init.c PLHOMEFILE
"The file next to the executable's parent directory that holds the home (the build's `PLHOMEFILE`)."
const PLHOMEFILE = "swipl.home"

# PORT: pl-init.c findHomeFromEnvironment
# DIVERGES: the value, or `nothing`, is the answer (no buffer). `Getenv` (pl-os.c) answers NULL for a value of `PATH_MAX` bytes or more
# (`l < len`): such a value counts as unset, and `PLHOMEVAR_2` is tried next, as upstream's `if ( !(home = Getenv(…)) )`.
"The home named by `\$SWI_HOME_DIR`, else `\$SWIPL`, as a Prolog path; `nothing` when neither is set (pl-init.c)."
function findHomeFromEnvironment()::Union{Nothing, String}
    home = getenv3(PLHOMEVAR_1)
    (home !== nothing && ncodeunits(home) >= PATH_MAX) && (home = nothing)       # Getenv: NULL
    if home === nothing
        home = getenv3(PLHOMEVAR_2)
        (home !== nothing && ncodeunits(home) >= PATH_MAX) && (home = nothing)
    end
    home === nothing && return nothing
    return PrologPath(home)
end

# PORT: pl-init.c findHomeFromExecutable
# DIVERGES: `ld` is an argument (`AbsoluteFile`); `fatalError` returns where the halt seam does, and so does this function, with `nothing`; the debug trace lines
# (`DEBUG(MSG_INITIALISE, …)`) are not kept; the `O_XOS` canonical-filename branch is Windows-only.
"""
    findHomeFromExecutable(ld, symbols) -> Union{Nothing, String}

The home that `PLHOMEFILE` in the directory two levels above the executable `symbols` names (an absolute name, or one relative
to that directory), `nothing` when `symbols` is `nothing` or the file is missing or empty (pl-init.c).
"""
function findHomeFromExecutable(
    ld::PL_local_data, symbols::Union{Nothing, AbstractString}
)::Union{Nothing, String}
    symbols === nothing && return nothing
    home::String = String(symbols)
    absf = AbsoluteFile(ld, home)
    d1 = absf === nothing ? nothing : DirName(absf)
    parent = d1 === nothing ? nothing : DirName(d1)
    if parent === nothing || ncodeunits(PLHOMEFILE) + 1 + ncodeunits(parent) + 1 > PATH_MAX
        fatalError(ld, "File name too long: " * home)
        return nothing
    end
    linkfile = string(parent, "/", PLHOMEFILE)
    fd = try
        open(linkfile, "r")
    catch
        nothing
    end
    fd === nothing && return nothing
    raw = try
        read(fd, PATH_MAX - 1)
    catch
        UInt8[]
    finally
        close(fd)
    end
    isempty(raw) && return nothing                              # Sfgets: NULL
    nl = findfirst(==(0x0a), raw)
    nl === nothing || (raw = raw[1:nl])
    link = remove_trailing_whitespace(String(raw))
    if !IsAbsolutePath(link)
        h = AbsoluteFile(ld, string(parent, "/", link))
        h === nothing && fatalError(ld, string("Path name too long: ", parent, "/", link))
        return h
    end
    h = AbsoluteFile(ld, link)
    h === nothing && fatalError(ld, "Path name too long: " * link)
    return h
end

# PORT: pl-init.c findRelHome
# (swipl-devel 18168e62, src/pl-init.c:546-576, inside `#ifdef PLRELHOME`)
# DIVERGES: `PLRELHOME` is a build constant (cmake/Params.cmake); here it is the argument `relhome`. `ld` is an argument (`AbsoluteFile`); the
# home is the answer (no buffer); `fatalError` returns where the halt seam does, and so does this function, with `nothing`; the debug trace line is not kept.
"""
    findRelHome(ld, symbols, relhome) -> Union{Nothing, String}

The absolute name of `dirname(symbols)/relhome`, `nothing` when `symbols` is `nothing`; a name that does not fit `PATH_MAX` is the fatal
error `Executable path name too long` (pl-init.c).
"""
function findRelHome(
    ld::PL_local_data, symbols::Union{Nothing, AbstractString}, relhome::AbstractString
)::Union{Nothing, String}
    symbols === nothing && return nothing
    bindir = DirName(String(symbols))
    if bindir === nothing || ncodeunits(bindir) + ncodeunits(relhome) + 2 > PATH_MAX
        fatalError(ld, "Executable path name too long")
        return nothing
    end
    home = AbsoluteFile(ld, string(bindir, "/", relhome))
    home === nothing && fatalError(ld, "Executable path name too long")
    return home
end

# PORT: pl-init.c setStringP
# DIVERGES: there is no `char **` to a field: the new value of the field is the answer (the old string is the garbage collector's).
"The value a string field `loc` takes when set to `val`: `loc` itself when both are the same text, else `val` (`nothing` clears it) (pl-init.c)."
function setStringP(
    loc::Union{Nothing, String}, val::Union{Nothing, AbstractString}
)::Union{Nothing, String}
    loc !== nothing && val !== nothing && loc == val && return loc
    return val === nothing ? nothing : String(val)
end

# ORIGINAL (audit D-1671 item 1, D-1672 item 1): what a function throws that upstream never returns from, once the process has ended and is still there: the host
# has switched the process end off (`gd.halt_exit = false`), or the task has no engine, so no database that could say so. It is the ONE type for this: never a
# plain Julia error, and no Prolog error, so no `catch/3` sees it. `msg` is the report's first line as upstream writes it, `status` what the process ends with.
"The process has ended with `status` after the report `msg`, but its host has kept it: thrown where upstream's `fatalError`, `sysError` or `PL_api_error` never returns."
struct ProcessEnded <: Exception
    status::Int
    msg::String
end

function Base.showerror(io::IO, e::ProcessEnded)
    print(io, "ProcessEnded: the process ended with status ", e.status, ": ", e.msg)
    return nothing
end

# ORIGINAL: the one place that throws `ProcessEnded`. The status is the one `PL_abort_process` ends with.
"Leave the caller of a report that ended the process: throw `ProcessEnded` with the report's first line `report`."
@noinline process_ended(report::String)::Union{} = throw(ProcessEnded(128 + 6, report))

# ORIGINAL: `fatalError`, `sysError` and `PL_api_error` for a site that has no answer to leave its function with: the report and the process end are the port's;
# where that returns (the halt seam), `ProcessEnded` leaves the function. The report walks the stacks and runs the cleanup of a process that is damaged; an
# error of its own ends the process as well (upstream: by a signal, or in the nested call's arm, `active++`), so `ProcessEnded` with the FIRST report leaves here in any case.
"Report the fatal error `msg`, end the process, and never return (`fatalError`, pl-init.c); `ld` is nothing at a site that has no engine in hand."
@noinline function fatalError_noreturn(
    ld::Union{Nothing, PL_local_data}, msg::String
)::Union{}
    try
        fatalError(ld, msg)
    finally
        process_ended(string("[FATAL ERROR: at ", _init_ctime(), "\n\t", msg, "]"))
    end
end

# ORIGINAL: as `fatalError_noreturn`, for `sysError`.
"Report the system error `msg`, end the process, and never return (`sysError`, pl-init.c)."
@noinline function sysError_noreturn(ld::PL_local_data{T}, msg::String)::Union{} where {T}
    try
        sysError(ld, msg)
    finally
        process_ended(string("ERROR: system error: ", msg))
    end
end

# ORIGINAL: as `fatalError_noreturn`, for `PL_api_error`.
"Report the misuse `msg` of the API, end the process, and never return (`PL_api_error`, pl-init.c)."
@noinline function PL_api_error_noreturn(
    ld::PL_local_data{T}, msg::String
)::Union{} where {T}
    try
        PL_api_error(ld, msg)
    finally
        process_ended(string("ERROR: API error: ", msg))
    end
end

# PORT: pl-init.c sysError
# (swipl-devel 18168e629eab, src/pl-init.c:2110-2119)
# DIVERGES: the format and arguments are the caller's finished `msg`. Upstream finds the engine through its thread (`LD`): this is the form for a site that has no
# engine in hand, over the calling task's slot (`GLOBAL_LD`). A task attached to no engine has no database, so no halt seam: a library must not end its host by
# itself, and `ProcessEnded` with upstream's first line leaves the caller.
"Report the system error `msg` for the engine of the calling task and answer false; a task with no engine raises it (pl-init.c)."
@noinline function sysError(msg::AbstractString)::Bool
    ld = PL_current_engine()
    if ld isa PL_local_data
        Base.invokelatest(sysError, ld, String(msg))
        return false
    end
    process_ended(string("ERROR: system error: ", msg))
end

# A METHOD of `sysError`: the form with the engine in hand, for the kernel's own sites; same C function.
# (swipl-devel 18168e629eab, src/pl-init.c:2110-2119)
# DIVERGES: the call is `Base.invokelatest`, as `fatalError` (below). Where the process end returns (the halt seam, `gd.halt_exit = false`) the answer is
# false, as upstream's, and every caller leaves its function at once with an answer of its type.
"Report the system error `msg` and answer false (pl-init.c)."
@noinline function sysError(ld::PL_local_data{T}, msg::String)::Bool where {T}
    Base.invokelatest(sysError, _query_gd(ld), ld, msg)
    return false
end

# A METHOD of `sysError` for a site whose engine may be missing (a clause compiled with no engine, a table built with the database): that of the calling task.
sysError(::Nothing, msg::String)::Bool = sysError(msg)

# A METHOD of `sysError` for a site that has the database and no engine: the engine `LD` is for `gd` (`_database_ld`, src/pl-thread.jl); a task attached to no
# engine raises the report, as the form with the message only.
"Report the system error `msg` for the database `gd` and answer false (pl-init.c)."
@noinline function sysError(gd::PL_global_data{T}, msg::String)::Bool where {T}
    me = _database_ld(gd)
    return me === nothing ? sysError(msg) : sysError(me, msg)
end

# PORT: pl-init.c PL_system_error
# (swipl-devel 18168e629eab, src/pl-init.c:2286-2293)
# DIVERGES: as `sysError` with the message only.
"The foreign interface's report of a system error (`vsysError(\"system\", …)`) for the engine of the calling task; a task with no engine raises it (pl-init.c)."
@noinline function PL_system_error(msg::AbstractString)::Nothing
    sysError(msg)
    return nothing
end

# PORT: pl-init.c PL_api_error
# (swipl-devel 18168e629eab, src/pl-init.c:2295-2302)
# DIVERGES: as `sysError` with the message only.
"The foreign interface's report of a misuse of the API (`vsysError(\"API\", …)`) for the engine of the calling task; a task with no engine raises it (pl-init.c)."
@noinline function PL_api_error(msg::AbstractString)::Nothing
    ld = PL_current_engine()
    if ld isa PL_local_data
        Base.invokelatest(PL_api_error, ld, String(msg))
        return nothing
    end
    process_ended(string("ERROR: API error: ", msg))
end

# A METHOD of `PL_api_error`: the form with the engine in hand; same C function.
# (swipl-devel 18168e629eab, src/pl-init.c:2295-2302)
# DIVERGES: as `sysError` with the engine in hand.
"Report the misuse `msg` of the API and end the process (pl-init.c)."
@noinline function PL_api_error(ld::PL_local_data{T}, msg::String)::Nothing where {T}
    Base.invokelatest(PL_api_error, _query_gd(ld), ld, msg)
    return nothing
end

# PORT: pl-init.c fatalError
# (swipl-devel 18168e629eab, src/pl-init.c:2121-2128)
# DIVERGES: the format and arguments are the caller's finished `msg`. Upstream finds the engine through its thread (`LD`): this is the form for a site that has no engine
# in hand, over the calling task's slot (`GLOBAL_LD`). A task attached to no engine has no database either, so no halt seam: a library must not end its host by
# itself, and `ProcessEnded` with upstream's text leaves the caller. Where the seam returns this returns, and the caller leaves.
"Report the fatal error `msg` for the engine of the calling task and end the process; a task with no engine raises the report (pl-init.c)."
@noinline function fatalError(msg::AbstractString)::Nothing
    ld = PL_current_engine()
    if ld isa PL_local_data
        Base.invokelatest(fatalError, ld, String(msg))
        return nothing
    end
    process_ended(string("[FATAL ERROR: at ", _init_ctime(), "\n\t", msg, "]"))
end

# A METHOD of `fatalError`: the form with the engine in hand, for the kernel's own sites; same C function.
# (swipl-devel 18168e629eab, src/pl-init.c:2121-2128)
# DIVERGES: the call is `Base.invokelatest`, so that inference does not follow it from the kernel's code: the process end runs `PL_cleanup`, which calls Prolog.
# Upstream never returns; where the halt seam does (`gd.halt_exit = false`), a caller leaves its function at once with upstream's own answer for a failure, or, where
# there is none, takes `fatalError_noreturn`.
"Report the fatal error `msg` and end the process (pl-init.c)."
@noinline function fatalError(ld::PL_local_data{T}, msg::String)::Nothing where {T}
    Base.invokelatest(fatalError, _query_gd(ld), ld, msg)
    return nothing
end

# A METHOD of `fatalError` for a caller whose engine may be missing (`GET_LD` answered nothing): the engine of the calling task, as the form with the message only.
fatalError(::Nothing, msg::String)::Nothing = fatalError(msg)

# PORT: pl-init.c emacs_module_init
"The entry point GNU Emacs calls when it loads the library as a module: always 0 (pl-init.c)."
emacs_module_init(::Ptr{Cvoid})::Int = 0

# ORIGINAL: `GD->initialised` as the kernel's own tests read it. `gd.initialised` says that `PL_initialise!` ran; a copy of the booted
# template (src/os/pl-file.jl, `initIO`) is a booted system without it, and upstream has no such database.
"Is the system up: `PL_initialise!` ran, or the database is a copy of a booted one and boots nothing itself."
_system_initialised(gd::PL_global_data)::Bool =
    gd.initialised || (!gd.bootsession && !isempty(gd.modules.modules))

# PORT: pl-init.c PL_is_initialised
# (swipl-devel af9e2e7e, src/pl-init.c:1394-1406)
# DIVERGES: C's out-parameters `int *argc, char ***argv` (each may be NULL) are the answer's second and third members: the pair
# `(initialised, argc, argv)`, `argc` the number of arguments (`GD->cmdline.os_argc`) and `argv` the vector `GD->cmdline.os_argv`
# itself (as C hands out the pointer, not a copy). A caller that passes NULL ignores that member. When the system is not initialised
# C leaves both out-parameters as they were: here they are `0` and an empty vector. The database is the first argument.
"""
    PL_is_initialised(gd) -> (initialised, argc, argv)

Is the system initialised (`PL_initialise_tail!` has reached the point where `GD->initialised` is set)? When it is, `argc` and
`argv` are the number and the vector of the arguments `PL_initialise!` was given (pl-init.c).
"""
function PL_is_initialised(
    gd::PL_global_data{T}
)::Tuple{Bool, Int, Vector{String}} where {T}
    if gd.initialised
        return (true, length(gd.cmdline.os_argv), gd.cmdline.os_argv)
    end
    return (false, 0, String[])
end

# PORT: pl-init.c PL_winitialise
# DIVERGES: the arguments are vectors of wide characters (code points, ended by the vector's end or a 0 as C's `wchar_t` string); the
# `PL_initialise(argc, argv)` it calls is `PL_initialise!(gd, ld, argv)`.
"""
    PL_winitialise!(gd, ld, wargv) -> Bool

`PL_initialise!` on the arguments `wargv`, each a vector of wide characters: a character below 0x7f is one byte, any other its UTF-8
bytes (pl-init.c `PL_winitialise`).
"""
function PL_winitialise!(
    gd::PL_global_data{T}, ld::PL_local_data{T},
    wargv::AbstractVector{<:AbstractVector{<:Integer}}
)::Bool where {T}
    return PL_initialise!(gd, ld, _winit_argv(wargv))
end

# The conversion `PL_winitialise` does before it calls `PL_initialise` (pl-init.c:1418-1450), its own function here so it is testable.
function _winit_argv(wargv::AbstractVector{<:AbstractVector{<:Integer}})::Vector{String}
    argv = String[]
    for w in wargv
        b = UInt8[]
        for c in w
            c == 0 && break                                     # for(w = wargv[i]; *w; w++)
            if c < 0x7f
                push!(b, (c & 0xff) % UInt8)                    # (char)*w
            else
                utf8_put_char(b, Int(c))
            end
        end
        push!(argv, String(b))
    end
    return argv
end

# PORT: pl-init.c PL_set_resource_db_mem
# (swipl-devel 18168e62, src/pl-init.c:1687-1694)
# DIVERGES: `ld` is an argument; `GD->resources.DB` is `gd.resources_DB` (S13AS), the database of the engine's `gd`, and it is NULL (`nothing`) again when the open fails.
# DIVERGES (TYPE): `data` is a vector of bytes and `size` the number of them to use (`view(data, 1:size)`, copied by `zip_open_archive_mem`).
# DIVERGES (THREAD): `GD->resources.DB` is a process-wide field upstream sets without a lock; here it is the database's.
"""
    PL_set_resource_db_mem(ld, data, size) -> Bool

Open the first `size` bytes of `data` as the resource database (a zip archive); false when that fails (pl-init.c).
"""
function PL_set_resource_db_mem(
    ld::PL_local_data, data::AbstractVector{UInt8}, size::Int
)::Bool
    gd = _query_gd(ld)
    gd.resources_DB = zip_open_archive_mem(ld, view(data, 1:size), RC_RDONLY)
    return gd.resources_DB !== nothing
end

# PORT: pl-init.c replace_extension
# (swipl-devel 18168e62, src/pl-init.c:1323-1339)
# DIVERGES (TYPE): `path` is a string and the answer is the new string (C edits the buffer in place).
"""
    replace_extension(path, ext) -> String

`path` with the text after the last `.` of its last component replaced by `ext`; when that component has no `.`, `.ext` is appended (pl-init.c).
"""
function replace_extension(path::String, ext::String)::String
    b = codeunits(path)
    s = length(b) + 1                                        # char *s = path + strlen(path)
    while s > 1                                              # for( ; s > path; s-- )
        if b[s - 1] == UInt8('.')
            return string(String(b[1:(s - 1)]), ext)         # strcpy(s, ext)
        end
        b[s - 1] == UInt8('/') && break
        s -= 1
    end
    return string(path, ".", ext)                            # *s++ = '.'; strcpy(s, ext)
end

# PORT: pl-init.c $run_state as pl_run_state1_va
# (PRED_IMPL("$run_state", 1, run_state, 0), pl-init.c:2417-2442 at the pin)
# DIVERGES: `CLN_IO`, `CLN_SHARED`, `CLN_DATA` (and `CLN_ATEXIT`, which the kernel's `PL_halt` sets and upstream's enum lacks) are upstream's
# `assert(0); return false`: here a plain failure.
"`'\$run_state'(-State)`: `State` is `normal`, `cleanup_prolog` or `cleanup_foreign`, the stage of the clean-up (pl-init.c)."
function pl_run_state1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    c = gd.halt_cleaning
    rstate = if c == CLN_NORMAL
        "normal"
    elseif c == CLN_PROLOG
        "cleanup_prolog"
    elseif c == CLN_FOREIGN
        "cleanup_foreign"
    else
        nothing
    end
    rstate === nothing && return FFALSE
    return PL_unify_atom(ld, PL__t0, mk_sym(T, Symbol(rstate))) ? FTRUE : FFALSE
end

# PORT: pl-init.c $usage as pl_usage0_va
# (PRED_IMPL("$usage", 0, usage, 0), pl-init.c:1771-1776 at the pin)
"`'\$usage'`: write the usage text to `user_error` (pl-init.c); reached by `argv_prolog_files` on an unknown option word."
function pl_usage0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    usage(ld)
    return FTRUE
end


# ----- INIT2: version, arch, warn_bad_home, run_on_halt, abort_sig, set_cleanup_timeout, `$run_state/1` -----


# (`struct on_halt` and its `OnHalt` list are `OnHalt` in src/pl-global.jl: the database's fields `os_on_halt_list` and `os_exit_hooks` hold them.)

# PORT: pl-init.c register_halt
# (swipl-devel 18168e629eab, src/pl-init.c:1866-1877)
# DIVERGES (representation only, decided by the dispatcher for INIT3): `where` is the vector (`OnHalt *where`), the new entry its FIRST element
# (`h->next = *where; *where = h`), so the vector reads in list order. The test `if ( !GD->os.halting )` is left out: `GD->os.halting` is
# written nowhere in the pin, so it is always false (see src/pl-global.jl). `allocHeapOrHalt` is the vector's growth. `f` is a C function
# pointer (`@cfunction` or a C extension's), as `halt_function`, `int (*)(int, void *)`.
"""
    register_halt(where, f, arg) -> Nothing

Register the C function `f(status, arg)` at the head of the list `where` (pl-init.c `register_halt`).
"""
function register_halt(where::Vector{OnHalt}, f::Ptr{Cvoid}, arg::Ptr{Cvoid})::Nothing
    pushfirst!(where, OnHalt(f, arg))                   # h->function = f; h->argument = arg; h->next = *where; *where = h
    return nothing
end

# PORT: pl-init.c PL_on_halt
# (swipl-devel 18168e629eab, src/pl-init.c:1879-1882)
# DIVERGES: the database is an argument (`GD`).
"""
    PL_on_halt(gd, f, arg) -> Nothing

Register the C function `f(status, arg)` to run when the system halts, after the Prolog `at_halt/1` hooks (pl-init.c `PL_on_halt`).
"""
function PL_on_halt(gd::PL_global_data, f::Ptr{Cvoid}, arg::Ptr{Cvoid})::Nothing
    register_halt(gd.os_on_halt_list, f, arg)           # register_halt(&GD->os.on_halt_list, f, arg)
    return nothing
end

# PORT: pl-init.c PL_exit_hook
# (swipl-devel 18168e629eab, src/pl-init.c:1884-1887)
# DIVERGES: the database is an argument (`GD`).
"""
    PL_exit_hook(gd, f, arg) -> Nothing

Register the C function `f(status, arg)` that decides how the process ends: it runs last, after the whole clean-up, in `haltProlog` (pl-init.c `PL_exit_hook`).
"""
function PL_exit_hook(gd::PL_global_data, f::Ptr{Cvoid}, arg::Ptr{Cvoid})::Nothing
    register_halt(gd.os_exit_hooks, f, arg)             # register_halt(&GD->os.exit_hooks, f, arg)
    return nothing
end

# PORT: pl-init.c run_on_halt
# (swipl-devel 18168e629eab, src/pl-init.c:1889-1906)
# DIVERGES (representation only): the list head is the vector, emptied before the functions run (`*handlers = NULL`); `freeHeap` is the
# garbage collector; the call `(*h->function)(rval, h->argument)` is `ccall` through the C pointer (the allowlist row `pl-init.jl ccall`,
# test/test_type_discipline.jl); `%p` of the function is its address in hexadecimal (`0x...`); `Sdprintf` is `_qlf_Sdprintf!`.
"""
    run_on_halt!(ld, handlers, rval) -> Bool

Run the registered halt functions `h.function_(rval, h.argument)` in list order, after emptying the list; a non-zero answer is reported
(`Foreign halt function F returned N`). Returns true: not cancelling (pl-init.c `run_on_halt`).
"""
function run_on_halt!(
    ld::PL_local_data{T}, handlers::Vector{OnHalt}, rval::Integer
)::Bool where {T}
    take = copy(handlers)                               # h = *handlers
    empty!(handlers)                                    # *handlers = NULL
    for h in take
        rc = Int(ccall(h.function_, Cint, (Cint, Ptr{Cvoid}), rval % Cint, h.argument))
        rc != 0 &&
            _qlf_Sdprintf!(
                ld,
                string(
                    "Foreign halt function 0x", string(UInt(h.function_); base=16),
                    " returned ", rc, "\n"
                )
            )
    end
    return true                                         # not yet cancelling
end

# PORT: pl-init.c abort_sig
# (swipl-devel 18168e629eab, src/pl-init.c:2218-2223)
# DIVERGES: the signal handler of SIGALRM is a function of the database; the C call that ends the process at once is the seam `_halt_exit!` with `128+6` (as
# `PL_abort_process`, src/pl-fli.jl). The signal number is unused, as upstream's `(void)sig`.
"What the clean-up timeout does when it fires: the immediate end of the process (status 134 through the halt seam) (pl-init.c `abort_sig`)."
function abort_sig(gd::PL_global_data, sig::Integer)::Nothing
    _halt_exit!(gd, 128 + 6)                            # the immediate process end
    return nothing
end

# PORT: pl-init.c set_cleanup_timeout
# (swipl-devel 18168e629eab, src/pl-init.c:2225-2239)
# DIVERGES: `setitimer(ITIMER_REAL)` and `sigaction(SIGALRM)` are a Julia task that waits `sec` seconds and calls `abort_sig` (SIGALRM
# is 14). The task runs on any thread and reads the clock itself: `sleep` needs the event loop, which thread 1 runs, and a clean-up that blocks
# there is what the timer is for. It gives its thread away every 10 ms. It cannot fire while every Julia thread hangs; with one Julia thread, not
# while that one does (upstream's signal ends the process in any case). `sec <= 0` is `it_value` zero, which `setitimer`
# takes as "disarm": no task. An earlier timer is not replaced (the real timer
# is one per process; a second call would give a second task). A timer armed while the host had switched the process end off
# never ends the process, also when the host switches the end on again before it fires: there the report did not end the process, and a library
# must not end its host later. Returns the task, or `nothing`.
"Arm the timer that ends the process `sec` seconds from now, if the clean-up has not ended it (pl-init.c `set_cleanup_timeout`)."
function set_cleanup_timeout(gd::PL_global_data, sec::Integer)::Union{Nothing, Task}
    sec <= 0 && return nothing
    ends = gd.halt_exit
    deadline = time_ns() + UInt64(sec) * 1_000_000_000
    return Threads.@spawn begin
        if Threads.nthreads() > 1
            while time_ns() < deadline
                Libc.systemsleep(0.01)
                yield()
            end
        else
            sleep(sec)
        end
        (ends || !gd.halt_exit) && abort_sig(gd, 14)    # SIGALRM
    end
end

# ----- INIT2b: the error family of pl-init.c (printCrashContext, vsysError, vfatalError, sysError, fatalError, PL_system_error, PL_api_error), fatalNoResources, setEarlyDefines -----

# ORIGINAL: upstream writes with `Sdprintf` / `Sfprintf(Serror, ...)`, the unbuffered error stream. The text is written to `Serror(ld)`
# and flushed, so a fatal-error report reaches the stream before the process ends (`_qlf_Sdprintf!` also keeps the text on `ld.messages`, which a dying process does not need).
"Write `text` to the process's error stream and flush it (what `Sdprintf` / `Sfprintf(Serror, ...)` do in pl-init.c's error family)."
function _init_Serror!(ld::PL_local_data{T}, text::String)::Nothing where {T}
    s = Serror(ld)
    s === nothing && return nothing
    PutString(text, s)
    Sflush(s)
    return nothing
end

# ORIGINAL: `ctime_r(&now, tbuf); tbuf[24] = '\0'` is the 24 characters "Www Mmm dd hh:mm:ss yyyy" (the day padded with a blank), local time.
# `strftime` takes the names from the current locale where `ctime` always uses the C locale's.
"The text of `ctime(now)` without its newline: `Thu Dec 11 12:00:00 2026` (the day of the month padded with a blank)."
_init_ctime()::String = Libc.strftime("%a %b %e %H:%M:%S %Y", time())

# PORT: pl-init.c printCrashContext
# (swipl-devel cbf4e189, src/pl-init.c:2148-2216)
# DIVERGES: (1) `static bool running` is the database's `printCrashContext_running`. (2) The local data is an argument, so there is no `LD == NULL` case: `Inferences` is always printed.
# (3) A thread
# without an alias prints an empty name, as upstream's `L""`. (4) An engine with no `user_error` prints no Prolog stack (upstream always has one). (5) `print_backtrace_named` is the fallback of src/os/pl-cstack.jl.
# (6) `SWIPL_DEBUG_GC_STACK` is read with `getenv3`.
"""
    printCrashContext(gd, ld, btname) -> Nothing

Print what a fatal-error report holds: the time, the inferences, whether the garbage collector runs, the thread, the saved C backtrace `btname` and the
Prolog stack (without goal arguments, then with them unless a collection was running), to `user_error`; a second call while one runs prints the recursion notice (pl-init.c:2157) and returns.
"""
function printCrashContext(
    gd::PL_global_data{T}, ld::PL_local_data{T}, btname::String
)::Nothing where {T}
    if gd.printCrashContext_running
        _init_Serror!(ld, "Recursive crash; omitting crash report\n")
        return nothing
    end
    gd.printCrashContext_running = true
    btflags = 0

    _init_Serror!(ld, string("Time: ", _init_ctime(), "\n"))

    _init_Serror!(ld, string("Inferences: ", ld.statistics.inferences, "\n"))
    if ld.gc.status.active
        _init_Serror!(
            ld,
            string(
                "Running GC: ", ld.gc.stats.totals.collections, "-th garbage collection]\n"
            )
        )
        unblockSignals(ld.gc.saved_sigmask)
        btflags |= PL_BT_SAFE
    end

    tid = PL_thread_self(ld)
    alias = PL_get_thread_alias(ld, tid)
    name = alias === nothing ? "" : _message_text(alias::T)
    _init_Serror!(ld, string("Thread: ", tid, " (", name, ")\n"))

    print_backtrace_named(ld, btname)
    if getenv3("SWIPL_DEBUG_GC_STACK") !== nothing
        if ld.shift_status.inferences != 0
            _init_Serror!(
                ld,
                string("Last stack shift at ", ld.shift_status.inferences, " inferences\n")
            )
            print_backtrace_named(ld, "SHIFT")
        end
        if ld.gc.inferences != 0
            _init_Serror!(
                ld, string("Last garbage collect at ", ld.gc.inferences, " inferences\n")
            )
            print_backtrace_named(ld, "GC")
        end
    end
    _init_Serror!(ld, "\n\nPROLOG STACK (without arguments):\n")
    ue = Suser_error(ld) !== nothing                    # (`PL_backtrace` writes to `user_error`)
    ue && PL_backtrace(ld, 10, PL_BT_SAFE)
    if (btflags & PL_BT_SAFE) == 0
        _init_Serror!(
            ld, "\n\nPROLOG STACK (with arguments; may crash if data is corrupted):\n"
        )
        ue && PL_backtrace(ld, 10, btflags)
    end

    gd.printCrashContext_running = false
    return nothing
end

# PORT: pl-init.c vfatalError
# (swipl-devel cbf4e189, src/pl-init.c:2305-2340)
# DIVERGES: (1) `va_list` and the format are the caller's finished `msg` (Julia has no `printf` format: the caller builds the string). (2) `static int
# active` is the database's `vfatalError_active`. (3) The process end of the nested call (pl-init.c:2310) is the seam `_halt_exit!` with `128+6`, as `abort_sig`; where the seam
# returns (a test), so does this function, after the report. (4) The text of the `__WINDOWS__` branch is cut at 499 characters, C's `msg[500]`. (5) `ctime_r` is `_init_ctime`.
"""
    vfatalError(gd, ld, msg) -> Nothing

Report a fatal error `[FATAL ERROR: at <time>\\n\\t<msg>]` on `user_error` and end the process as `PL_abort_process` does; a nested call ends it at once
(pl-init.c).
"""
function vfatalError(
    gd::PL_global_data{T}, ld::PL_local_data{T}, msg::String
)::Nothing where {T}
    gd.vfatalError_active += 1
    if gd.vfatalError_active - 1 != 0                   # if ( active++ )
        _halt_exit!(gd, 128 + 6)                        # abort()
        return nothing
    end

    text = string("[FATAL ERROR: at ", _init_ctime(), "\n\t", msg, "]")
    @static if Sys.iswindows()
        PlMessage(ld, String(first(text, 499)))
    else
        _init_Serror!(ld, string(text, "\n"))
    end

    PL_abort_process(gd, ld)
    return nothing
end

# PORT: pl-init.c vsysError
# (swipl-devel cbf4e189, src/pl-init.c:2240-2285)
# DIVERGES: (1) `va_list` and the format are the caller's finished `msg`. (2) `static int active` is the database's `vsysError_active`; the nested
# process end is the seam `_halt_exit!` with `128+6`. (3) `PL_abort_process` returns where the seam does (a test): the function then answers false at that
# point, where upstream never returns. (4) `getpid()` is `Libc.getpid`.
# (5) The timer `set_cleanup_timeout(30)` is a task (see there): a caller that embeds the kernel with the seam on ends the process in 30 seconds, as upstream.
"""
    vsysError(gd, ld, errtype, msg) -> Bool

Report a system error `ERROR: <errtype> error: <msg>` with the fatal context on `user_error`, arm the 30 second cleanup timer, and end the process
(`PL_abort_process`) unless both the input and the error stream are terminals and this is no boot session, where it asks for an action (`e`: exit)
(pl-init.c). False where the seam returns.
"""
function vsysError(
    gd::PL_global_data{T}, ld::PL_local_data{T}, errtype::String, msg::String
)::Bool where {T}
    gd.vsysError_active += 1
    if gd.vsysError_active - 1 != 0                     # if ( active++ )
        _halt_exit!(gd, 128 + 6)                        # abort()
        return false
    end

    set_cleanup_timeout(gd, 30)

    _init_Serror!(ld, string("\nERROR: ", errtype, " error: ", msg, "\n"))

    save_backtrace(errtype)
    printCrashContext(gd, ld, errtype)

    sinp = Sinput(ld)
    serrp = Serror(ld)
    interactive =
        sinp !== nothing && serrp !== nothing && (sinp.flags & SIO_ISATTY) != 0 &&
        (serrp.flags & SIO_ISATTY) != 0
    if !interactive || gd.bootsession
        PL_abort_process(gd, ld)                        # non-interactive or booting
        return false
    end

    while true                                          # action:
        sout = Soutput(ld)
        sout === nothing || Sflush(sout)
        ResetTty(ld)
        _init_Serror!(ld, string("\n[pid=", Libc.getpid(), "] Action? "))

        c = getSingleChar(ld, sinp::IOSTREAM, false)
        if c == EOF
            _init_Serror!(ld, "EOF: exit (status 134)\n")
        end
        if c == EOF || c == Int('e')
            PL_abort_process(gd, ld)
            return false
        end
        _init_Serror!(
            ld, "Unknown action.  Valid actions are:\n\te\texit Prolog\n"
        )
    end
end

# A METHOD of `sysError` (its port and marker are above): the form that takes the databases (INIT2b); same C function.
# (swipl-devel cbf4e189, src/pl-init.c:2110-2119)
# DIVERGES: the format and arguments are the caller's finished `msg`.
"Report the system error `msg` (`vsysError(\"system\", ...)`) and answer false (pl-init.c)."
function sysError(gd::PL_global_data{T}, ld::PL_local_data{T}, msg::String)::Bool where {T}
    # (inference barrier, docs/architecture.md "The recursive group")
    Base.invokelatest(vsysError, gd, ld, "system", msg)::Bool
    return false
end

# A METHOD of `fatalError` (its port and marker are above): the form that takes the databases (INIT2b); same C function.
# (swipl-devel cbf4e189, src/pl-init.c:2121-2128)
# DIVERGES: the format and arguments are the caller's finished `msg`.
"Report the fatal error `msg` (`vfatalError`) and end the process (pl-init.c)."
function fatalError(
    gd::PL_global_data{T}, ld::PL_local_data{T}, msg::String
)::Nothing where {T}
    vfatalError(gd, ld, msg)
    return nothing
end

# A METHOD of `PL_system_error` (its port and marker are above): the form that takes the databases (INIT2b); same C function.
# (swipl-devel cbf4e189, src/pl-init.c:2287-2294)
# DIVERGES: the format and arguments are the caller's finished `msg`.
"Report a system error (`vsysError(\"system\", ...)`) (pl-init.c)."
function PL_system_error(
    gd::PL_global_data{T}, ld::PL_local_data{T}, msg::String
)::Nothing where {T}
    # (inference barrier, docs/architecture.md "The recursive group")
    Base.invokelatest(vsysError, gd, ld, "system", msg)::Bool
    return nothing
end

# A METHOD of `PL_api_error` (its port and marker are above): the form that takes the databases (INIT2b); same C function.
# (swipl-devel cbf4e189, src/pl-init.c:2296-2303)
# DIVERGES: the format and arguments are the caller's finished `msg`.
"Report an API error (`vsysError(\"API\", ...)`) (pl-init.c)."
function PL_api_error(
    gd::PL_global_data{T}, ld::PL_local_data{T}, msg::String
)::Nothing where {T}
    # (inference barrier, docs/architecture.md "The recursive group")
    Base.invokelatest(vsysError, gd, ld, "API", msg)::Bool
    return nothing
end

# PORT: pl-init.c fatalNoResources
# (swipl-devel af9e2e7e, src/pl-init.c:713-723)
# DIVERGES: `systemDefaults.home` is `gd.defaults_home`; `exit(1)` is the seam `_halt_exit!`, which returns in a test. `PL_initialise!` has no call of it: upstream's
# (:1568) follows an `openResourceDB` that found no boot state, and the kernel's database is booted from the home's source files before the command line is read.
"Report that the system resources are missing: a fatal error naming the home, or why each place a home was looked for is none, and exit status 1 (pl-init.c)."
function fatalNoResources(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    home = gd.defaults_home
    if home !== nothing
        fatalError(gd, ld, string("Could not find system resources at ", home))
    else
        _qlf_Sdprintf!(ld, "FATAL: could not find SWI-Prolog home\n")
        searchHome(gd, ld, gd.paths_executable, true, abi_version(); plhome=_plhome())
        _halt_exit!(gd, 1)                              # exit(1)
    end
    return nothing
end

# PORT: pl-init.c setEarlyDefines
# (swipl-devel cbf4e189, src/pl-init.c:242-252)
# DIVERGES: upstream's table `early_defines[]` holds a name and a setter (`bool (*set)(const char *)`); `EARLY_DEFINES` holds the names and the setter is
# found by the name (`_set_early_define`): the one entry is `file_name_case_handling`, `setFileNameCaseHandlingName`. The raw arguments are a vector
# (`find_define(name, argv)`); the local data is an argument (the setter writes its mask).
"""
    setEarlyDefines(gd, ld, argv) -> Nothing

Apply the `-D` flags the boot depends on (`-Dfile_name_case_handling=…`) from the raw arguments `argv`; an invalid value is a fatal error
`Invalid value for -D<name>: <value>` (pl-init.c).
"""
function setEarlyDefines(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::AbstractVector{<:AbstractString}
)::Nothing where {T}
    for name in EARLY_DEFINES
        value = find_define(name, argv)
        if value !== nothing && !_set_early_define(ld, name, value)
            fatalError(gd, ld, string("Invalid value for -D", name, ": ", value))
        end
    end
    return nothing
end

# ORIGINAL: the `set` member of pl-init.c's `struct early_define`, selected by the name.
"The setter of the early define `name` (`EARLY_DEFINES`) applied to `value`: true where it took the value."
function _set_early_define(
    ld::PL_local_data, name::AbstractString, value::AbstractString
)::Bool
    name == "file_name_case_handling" && return setFileNameCaseHandlingName(ld, value)
    return false
end

# ----- INIT2: the home search (pl-init.c findHomeFromEnvironment, findHomeFromExecutable, findHomeFromFramework, findRelHome) -----

# ORIGINAL: cmake/Params.cmake:24-28 computes `PLRELHOME` (the relative path from the directory of the executable to the home) from the
# install layout; the non-link install of the pin's default layout has the home one level up from `bin`: "..".
"The path of the home relative to the directory of the executable (cmake `PLRELHOME`), for the default layout."
const PLRELHOME = ".."

# PORT: pl-init.c findHomeFromFramework
# (swipl-devel 18168e629eab, src/pl-init.c:515-549, inside `#if defined(__APPLE__) && defined(BUILD_MACOS_FRAMEWORK)`)
# DIVERGES: the function exists upstream only in a macOS framework build (`dladdr` on a symbol of libswipl); the kernel is no libswipl and runs on
# Linux, where the macro is not defined and the search has no such step (as `set_libswipl`, src/os/pl-prologflag.jl). Answers `nothing` (NULL).
"The home from a macOS `.framework` bundle: `nothing`, the kernel is no such bundle (pl-init.c)."
findHomeFromFramework()::Nothing = nothing

# ----- INIT12: the home check and search, `initPaths`, the ABI key and `giveVersionInfo` (pl-init.c) -----

# ORIGINAL (INIT12): SWI-Prolog.h:81 at the pin and pl-init.c `PLPKGNAME`, the constants of the ABI key beside `PL_FLI_VERSION` (src/SWI-Prolog.jl).
"The package name that starts an ABI key (pl-init.c `PLPKGNAME`)."
const PLPKGNAME = "swipl"

# PORT: pl-init.c abi_version
# (swipl-devel 18168e629eab, src/pl-init.c:1803-1817)
# DIVERGES: upstream computes the two signatures itself and caches the text in `abi_version_buf`: `GD->foreign.signature` (the XOR of the
# signatures of the registered built-ins, `initBuildIns`, pl-ext.c:328) and `VM_SIGNATURE` (a hash `mkvmi` writes into `vmi-metadata.h`) have
# another meaning in the kernel (its built-ins and VM are not C's), so the caller gives both (`abi_version()` gives the kernel's own); the key is `swipl-abi-<fli>-<qlf>-<hex>-<hex>`.
"""
    abi_version(foreign_signature, vm_signature) -> String

The ABI key `swipl-abi-2-68-<foreign_signature as 8 hex digits>-<vm_signature as 8 hex digits>` (pl-init.c).
"""
function abi_version(foreign_signature::Integer, vm_signature::Integer)::String
    return string(
        PLPKGNAME, "-abi-", PL_FLI_VERSION, "-", PL_QLF_LOADVERSION, "-",
        string(UInt32(foreign_signature % UInt32); base=16, pad=8), "-",
        string(UInt32(vm_signature % UInt32); base=16, pad=8)
    )
end

# A METHOD of `abi_version` (its marker is above): upstream's own form, which reads the two signatures itself (S13REFUSE).
# DIVERGES: the numbers are the kernel's, those `PL_version_info` answers for `PL_VERSION_BUILT_IN` and `PL_VERSION_VM`, so the key
# differs from swipl's; the text is made on each call, where upstream caches it in `abi_version_buf`.
"The ABI key of this kernel (pl-init.c)."
function abi_version()::String
    return abi_version(
        PL_version_info(PL_VERSION_BUILT_IN), PL_version_info(PL_VERSION_VM)
    )
end

# PORT: pl-init.c print_abi_version
# (swipl-devel 18168e629eab, src/pl-init.c:1819-1825)
# DIVERGES: the key is the caller's (see `abi_version`); the text is flushed, as `version` and `arch` do. True.
"Write the ABI key `abi` and a newline to the standard output (pl-init.c `print_abi_version`, the text of `swipl --abi-version`). True."
function print_abi_version(ld::PL_local_data, abi::AbstractString)::Bool
    s = Soutput(ld)::IOSTREAM
    PutString(string(abi, "\n"), s)
    Sflush(s)
    return true
end

# A METHOD of `giveVersionInfo` (the `# PORT:` marker is above its two-argument method; swipl-devel 18168e629eab, src/pl-init.c:1835-1851)
# DIVERGES: the ABI key is the caller's (see `abi_version`); the two-argument
# method answers `--abi_version` with the kernel's own key.
"""
    giveVersionInfo(ld, a, abi) -> Bool

Answer the argument `a` when it is `--help`, `--arch`, `--version` or `--abi-version` (also with `_`): write the usage text, the architecture,
the version or the ABI key `abi` and answer true (`usage`'s answer where it is `--help`); false for any other argument (pl-init.c).
"""
function giveVersionInfo(ld::PL_local_data, a::AbstractString, abi::AbstractString)::Bool
    startswith(a, "--") || return false                 # *a++ != '-' || *a++ != '-'
    rest = SubString(a, 3)
    v = is_longopt(rest, "help")
    v !== nothing && isempty(v) && return usage(ld)
    v = is_longopt(rest, "arch")
    v !== nothing && isempty(v) && return arch(ld)
    v = is_longopt(rest, "version")
    v !== nothing && isempty(v) && return version(ld)
    v = is_longopt(rest, "abi_version")
    v !== nothing && isempty(v) && return print_abi_version(ld, abi)
    return false
end

# ORIGINAL (S13PLAT6): `"environment " ENVA PLHOMEVAR_1 ENVZ " or " ENVA PLHOMEVAR_2 ENVZ` of searchHome.
"The two environment variables of the home, as `win` (Windows) or another system writes one (pl-init.c)."
_home_env_source(win::Bool=Sys.iswindows())::String =
    if win
        string("environment %", PLHOMEVAR_1, "% or %", PLHOMEVAR_2, "%")
    else
        string("environment \$", PLHOMEVAR_1, " or \$", PLHOMEVAR_2)
    end

# PORT: pl-init.c searchHome
# (swipl-devel 18168e629eab, src/pl-init.c:582-660)
# DIVERGES: the database and the local data are arguments (`fatalError`, `Sdprintf`); the ABI key `abi` is the caller's (see `abi_version`);
# `PLHOME` (the home compiled in) is the keyword `plhome`, `nothing` where the build has none (the step is then skipped, as without the macro); where it is the
# home this database was booted from (`gd.defaults_home`) its `ABI` file is not asked for: that file tells that the home's saved boot state fits the program,
# and this database was made from the home's source files by this very program;
# the macOS framework step has no source (the macro is not defined, see `findHomeFromFramework`).
# Sources 2 and 3 (and only they, and only where `symbols` is not NULL: `ctx = symbols`) print the form `  Tried source: %s "%s"`; the others the plain form.
function searchHome(
    gd::PL_global_data{T}, ld::PL_local_data{T}, symbols::Union{Nothing, AbstractString},
    verbose::Bool, abi::AbstractString; plhome::Union{Nothing, String}=nothing
)::Union{Nothing, String} where {T}
    i = 0
    while true
        home = nothing
        source = nothing
        has_ctx = false
        if i == 0
            source = _home_env_source()
            home = findHomeFromEnvironment()
        elseif i == 1
            # (macOS framework: no source)
        elseif i == 2
            source = string("using \"", PLHOMEFILE, "\" from")
            has_ctx = symbols !== nothing
            home = findHomeFromExecutable(ld, symbols)
        elseif i == 3
            source = string(PLRELHOME, " relative relative to")
            has_ctx = symbols !== nothing
            home = findRelHome(ld, symbols, PLRELHOME)
        elseif i == 4
            if plhome !== nothing
                source = "compiled in"
                home = PrologPath(plhome)
            end
        else
            return nothing
        end
        i += 1
        source === nothing && continue

        rc = 0
        booted = i == 5 && home !== nothing && home == gd.defaults_home    # the compiled-in home (`i` is past it)
        if home !== nothing && (rc = booted ? 1 : check_home(home, abi)) > 0
            if !IsAbsolutePath(home)
                absh = AbsoluteFile(ld, home)
                if absh === nothing
                    fatalError(gd, ld, "Executable path name too long")
                    return nothing
                end
                home = absh
            end
            return home
        elseif verbose
            if has_ctx
                _qlf_Sdprintf!(
                    ld, string("  Tried source: ", source, " \"", symbols, "\"\n")
                )
            else
                _qlf_Sdprintf!(ld, string("  Tried source: ", source, "\n"))
            end
            home === nothing || warn_bad_home(ld, "    Found ", home, rc)
        end
    end
end

# ORIGINAL: `PLHOME`, which cmake compiles in: the kernel's is the HOME TREE in the package directory (R2 LB4, tools/build_home.jl).
"The home compiled in (`PLHOME` of pl-init.c): the directory `home` of the package."
function _plhome()::String
    home = joinpath(_package_dir(), "home")
    @static if Sys.iswindows()                          # a path Prolog hands out has `/`
        plhome = PrologPath(home)
        plhome === nothing || (home = plhome)
    end
    return home
end

# PORT: pl-init.c findHome
# (swipl-devel 18168e629eab, src/pl-init.c:674-711)
# DIVERGES: `argc`/`argv` are one vector; the ABI key and `plhome` are the caller's (see `searchHome`); `exit(0)` and `exit(1)` are the seam
# `_halt_exit!`, which returns in a test (the answer is then the home found, or `nothing`); `Sprintf` writes to `user_output`, `Sdprintf` is
# `_qlf_Sdprintf!`; the home this database was booted from is good without an `ABI` file (see `searchHome`): process_create/3 gives a
# child `--home=` with it.
function findHome(
    gd::PL_global_data{T}, ld::PL_local_data{T}, symbols::Union{Nothing, AbstractString},
    argv::AbstractVector{<:AbstractString}, abi::AbstractString;
    plhome::Union{Nothing, String}=nothing
)::Union{Nothing, String} where {T}
    homeopt = find_longopt("home", argv)
    val = homeopt === nothing ? nothing : is_longopt(homeopt, "home")
    if val !== nothing && !isempty(val)
        tmp = PrologPath(String(val))
        home = tmp === nothing ? nothing : AbsoluteFile(ld, tmp)
        if home !== nothing
            rc = home == gd.defaults_home ? 1 : check_home(home, abi)
            rc < 0 && !is_boot_session(argv) &&
                warn_bad_home(ld, "WARNING: Invalid SWI-Prolog home directory ", home, rc)
            Setenv(ld, "SWI_HOME_DIR", home)
            return home
        end
        fatalError(gd, ld, "--home option too long")
        return nothing
    end

    home = searchHome(gd, ld, symbols, false, abi; plhome=plhome)
    if homeopt !== nothing
        if home !== nothing
            s = Soutput(ld)::IOSTREAM
            PutString(string(home, "\n"), s)                # Sprintf("%s\n", home)
            Sflush(s)
            _halt_exit!(gd, 0)                              # exit(0)
        else
            _qlf_Sdprintf!(ld, "ERROR: Could not find SWI-Prolog home directory\n")
            _halt_exit!(gd, 1)                              # exit(1)
        end
    end
    return home
end

# PORT: pl-init.c initPaths
# (swipl-devel af9e2e7e, src/pl-init.c:862-917)
# DIVERGES: `GD->paths.executable` is `gd.paths_executable`, `systemDefaults.home` is `gd.defaults_home`;
# `systemDefaults.startup` (`DEFSTARTUP`) is a keyword of `initDefaultOptions!`, not a field; `GD->paths.module` (Windows) has no field: its one reader is
# the search for the resource archive in `PL_initialise`, which this kernel does not make. The `O_XOS` mapping of the home to lower case
# is for a mask without PLFLAG_FILE_CASE_PRESERVING; `initOs` has set that bit, so it has nothing to do here. The ABI key and `plhome` are the caller's (see `searchHome`).
# `program` is the running program where the caller knows it, and then `argv[0]` is not looked up. Upstream's `argv[0]` is the name the shell
# started this very process by, so the look-up in PATH finds the process's own file. Here `argv` is a host's list: its first element is a
# name only ("swipl"), and PATH may hold another program of that name. `PL_initialise!` therefore passes the file of the process (or what the
# host wrote in the flag `executable` before: a host that is a script knows its own name). `argv[0]` still names the system init file.
"Set the file of the running program, the default system init file and the home from the command line `argv` (pl-init.c)."
function initPaths(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::AbstractVector{<:AbstractString},
    abi::AbstractString; plhome::Union{Nothing, String}=nothing,
    program::Union{Nothing, String}=nothing
)::Nothing where {T}
    if length(argv) > 0
        a0 = String(argv[firstindex(argv)])
        if program === nothing
            symbols = findExecutable(a0)
            deref = symbols === nothing ? nothing : DeRefLink(ld, symbols)
            symbols = deref === nothing ? a0 : deref    # !(symbols = findExecutable) || !(symbols = DeRefLink)
            @static Sys.iswindows() && (symbols = findExecutable(nothing)) # no module but the .EXE
        else
            symbols = program
        end
        gd.paths_executable = symbols
        gd.options.systemInitFile = defaultSystemInitFile(a0)
        gd.defaults_home = findHome(gd, ld, symbols, argv, abi; plhome=plhome)
    else
        gd.defaults_home = findHome(gd, ld, nothing, argv, abi; plhome=plhome)
        gd.options.systemInitFile = "none"
    end
    return nothing
end

# PORT: pl-init.c BeginPredDefs as PL_predicates_from_init
"pl-init.c's registration table (`BeginPredDefs(init)`): `\$usage/0` and `\$run_state/1`, in upstream's order."
const PL_predicates_from_init = (
    PL_extension("\$usage", 0, pl_usage0_va, PL_FA_VARARGS),
    PL_extension("\$run_state", 1, pl_run_state1_va, PL_FA_VARARGS)
)

# ----- the system init file name and the flags the options feed (R2 LB7) -----
# PORT: pl-init.c defaultSystemInitFile
# (swipl-devel cbf4e189, src/pl-init.c:738-759; called by `initPaths`, :881)
# DIVERGES: the program name is a `String`; the 255-character buffer limit (`--limit`) is kept; a path `PrologPath` refuses (too long) is
# `swipl` (upstream hands the NULL to `BaseName`).
"""
    defaultSystemInitFile(a0) -> String

The default name of the system init file (`-F`), from the program name `a0`: the leading letters and `-` of its base name, `swipl`
where there are none (pl-init.c).
"""
function defaultSystemInitFile(a0::AbstractString)::String
    plp = PrologPath(String(a0))
    base = plp === nothing ? nothing : BaseName(plp)
    if base !== nothing
        buf = UInt8[]
        limit = 256
        for c in codeunits(base)                        # *base && (isAlpha(*base) || *base == '-') && --limit > 0
            (isAlpha(Int(c)) || c == UInt8('-')) || break
            (limit -= 1) > 0 || break
            push!(buf, c)
        end
        !isempty(buf) && limit > 0 && return String(buf)
    end
    return "swipl"
end

# ORIGINAL (LB7): upstream reads `GD->options` and `GD->cmdline` where `initPrologFlags` defines each flag (pl-prologflag.c:2561,
# 2582, 2640-2641, 2706, 2776, 2812-2813), once, before any Prolog runs. The kernel's flag table exists when the command line is read
# (the booted template), so the same values are written after the parse; the mask bits `-q`-style options set on the local data
# (`--debug`, `--signals`, `--debug-on-interrupt`, `-O`) go to the database's mask too (`setPrologFlag` writes the database's; the local
# data keeps its own copy).
# DIVERGES: (1) `verbose` is written only for `-q`: the template's value is `normal`, what upstream writes without it. (2) `threads` and `gc_thread` are written as the `O_PLMT` branch writes them (pl-prologflag.c:2616-2623), so are
# `shared_table_space` and, where `--pce` or `--no-pce` was given, `xpce`. (3) The stack limit goes to the
# local data in words (`ld.stacks_limit`, upstream's `LD->stacks.limit` is bytes). (4) `os_argv` is the whole command line, `argv` the
# arguments the parser left (the program name is dropped: pl-init.c:1537).
"""
    apply_options_to_flags!(gd, ld)

Write the command-line options (`gd.options`, `gd.cmdline`) into the Prolog flags and the masks they feed: `optimise`,
`generate_debug_info`, `debug_on_interrupt`, `signals`, `validate_api` (flags and mask bits), `verbose` (for `-q`), `on_error`, `on_warning`,
`packs`, `file_name_case_handling`, `table_space`, `shared_table_space`, `xpce`, `stack_limit`, `threads`, `gc_thread` (flag and mask bit), `home`, `executable`,
`os_argv` and `argv`.
"""
function apply_options_to_flags!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    o = gd.options
    cmd = gd.cmdline

    for bit in (PLFLAG_FILE_CASE, PLFLAG_FILE_CASE_PRESERVING)                    # the bits setEarlyDefines set, before initPrologFlags
        if truePrologFlag(ld, bit)
            gd.prolog_flag.mask |= prologFlagMask(bit)
        else
            gd.prolog_flag.mask &= ~prologFlagMask(bit)
        end
    end
    setPrologFlag(                                                                # pl-prologflag.c:2548
        gd, "file_name_case_handling", FT_ATOM | FF_READONLY,
        _current_file_name_case_handling(gd)
    )

    for (name, bit, val) in (
        ("optimise", PLFLAG_OPTIMISE, cmd.optimise),                              # pl-prologflag.c:2561
        ("generate_debug_info", PLFLAG_DEBUGINFO, truePrologFlag(ld, PLFLAG_DEBUGINFO)),
        (
            "debug_on_interrupt",
            PLFLAG_DEBUG_ON_INTERRUPT,
            truePrologFlag(ld, PLFLAG_DEBUG_ON_INTERRUPT)
        ),
        ("signals", PLFLAG_SIGNALS, truePrologFlag(ld, PLFLAG_SIGNALS)),
        # `validate_api` is `!GD->cmdline.optimise` (swipl-devel V10.1.20 pl-prologflag.c:2695-2698): initPrologFlags! has run before the options
        ("validate_api", PLFLAG_VALIDATE_API, !cmd.optimise)
    )
        setPrologFlag(gd, name, FT_BOOL, val, bit)
        val ? setPrologFlagMask!(ld, bit) : clearPrologFlagMask!(ld, bit)
    end

    setPrologFlag(gd, "table_space", FT_INTEGER, o.tableSpace)                    # :2582
    setPrologFlag(gd, "shared_table_space", FT_INTEGER, o.sharedTableSpace)       # :2592
    o.xpce >= 0 && setPrologFlag(gd, "xpce", FT_BOOL, o.xpce != 0, 0)             # :2620-2621, only for --pce, --no-pce
    setPrologFlag(gd, "threads", FT_BOOL, !o.nothreads, 0)                        # :2616
    gcthread = !o.nothreads && truePrologFlag(ld, PLFLAG_GCTHREAD)                # :2621-2623
    setPrologFlag(gd, "gc_thread", FT_BOOL, gcthread, PLFLAG_GCTHREAD)
    gcthread || clearPrologFlagMask!(ld, PLFLAG_GCTHREAD)
    setPrologFlag(gd, "stack_limit", FT_INTEGER, o.stackLimit)
    _set_stack_limit_bytes!(ld, o.stackLimit)                                     # initPrologStacks(GD->options.stackLimit)
    home, executable = gd.defaults_home, gd.paths_executable                      # what initPaths found
    home === nothing || setPrologFlag(gd, "home", FT_ATOM | FF_READONLY, home)    # pl-prologflag.c:2578 (af9e2e7e)
    executable === nothing ||
        setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, executable)        # :2587
    o.on_error === nothing || setPrologFlag(gd, "on_error", FT_ATOM, o.on_error::String)       # :2640
    o.on_warning === nothing ||
        setPrologFlag(gd, "on_warning", FT_ATOM, o.on_warning::String) # :2641
    o.silent && setPrologFlag(gd, "verbose", FT_ATOM, "silent")                   # :2706
    setPrologFlag(gd, "packs", FT_BOOL, cmd.packs, 0)                             # :2776
    _set_argv_prolog_flag!(gd, ld, "os_argv", cmd.os_argv)                        # :2812
    _set_argv_prolog_flag!(gd, ld, "argv", cmd.appl_argv)                         # :2813
    return nothing
end

# ----- PL_initialise: the part that starts the Prolog side (R2 LB7) -----
# PORT: pl-init.c PL_initialise as PL_initialise_tail!
# (swipl-devel cbf4e189, src/pl-init.c:1483-1682; the tail :1599-1682)
# DIVERGES: (1) the database is the booted template's copy: `setupProlog` and the loading of the boot state (`zip_open_archive`,
# `SopenZIP`, `loadWicFromStream`) have been done by the build of the template, so this runs the command-line part (:1501-1597,
# without `initOs`, `initDefaults`, the saved-state options), then
# `apply_options_to_flags!` where upstream's `initPrologFlags` read the options, then the tail. (2) `GD->initialised` is `gd.initialised`
# (INIT2): `PL_initialise!` answers true at once when it is set (:1488), the tail sets it (:1668), `PL_is_initialised` reads it; the
# database `PL_initialise!(T, argv)` makes is new, so its field is false at the start. (3) `-c` (`GD->options.compile`) and
# `--config` run `'\$compile'` and `'\$config'` as upstream does, then `PL_halt`: the seam `gd.halt_exit` (off) returns the call,
# and the answer is false, as upstream's `fail`. A halt that ran INSIDE the query (`'\$compile'` ends in `halt/1`: toplevel.pl, `halt(1)` in its
# catch) is upstream's exit: `unwind(halt(S))` reaches `query_loop` (pl-pro.c:170 `PL_Q_NORMAL|PL_Q_EXCEPT_HALT`, :184-188
# `halt_from_exception(except)`), whose `PL_halt` ends the process, so upstream never reaches pl-init.c:1678's `PL_halt(status)`. With the seam
# off the first `PL_halt` returns, so the closing one runs only when the number of recorded halts is unchanged (the status is recorded once; a halt
# recorded BEFORE the call does not silence it: the count, not `isempty`). (4) `query_loop(goal, false)` is upstream's own path (`prologToplevel`, pl-pro.c:663-676, its `loop == false`
# branch: `$initialise` is neither `$query_loop` nor `$toplevel`, so `break_level` is not touched); owner TOP1b only for what the kernel's
# reduced `query_loop` leaves out of it (audit D-0416 item 4). (5) `initialiseForeign` runs the `PL_initialise_hook` functions (src/pl-fli.jl; none unless one was
# registered); the resource database flag has nothing to do (no resource database); `enableThreads` (:1609) is called by `PL_initialise!`
# after `apply_options_to_flags!`, before the tail. `registerForeignLicenses`
# replays the licenses a host registered before initialising, then `initGMP!` (src/pl-gmp.jl) registers the only license of the
# kernel's own: upstream's `initGMP` (setupProlog) parks that pair on `pre_registered`, so its replay is here.
"""
    PL_initialise_tail!(gd, ld) -> Bool

The end of `PL_initialise`: system access level while the options settle, the style checks every later load runs under, user access
level, then the Prolog goal `'\$initialise'` (`initialise_prolog`), whose success is the answer (pl-init.c).
"""
function PL_initialise_tail!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    o = gd.options
    initialiseForeign(gd, gd.cmdline.os_argv)                      # :1612 (PL_initialise_hook() functions)
    setAccessLevel!(ld, ACCESS_LEVEL_SYSTEM)                       # :1614
    o.nosignals && clearPrologFlagMask!(ld, PLFLAG_SIGNALS)       # :1615-1617
    if gd.resources_DB === nothing                                 # :1648-1662, the program of the template is there
        gd.resources_DB = _template_resources(ld)
    else
        _load_state!(gd, ld) || return false
    end

    ld.debugstatus_styleCheck =                                    # :1663
        SINGLETON_CHECK | SEMSINGLETON_CHECK | DISCONTIGUOUS_STYLE | NOEFFECT_CHECK
    setAccessLevel!(ld, ACCESS_LEVEL_USER)                         # :1666
    gd.initialised = true                                          # :1668
    registerForeignLicenses(gd, ld)                                # :1667-1668 `GD->initialised = true; registerForeignLicenses()`
    initGMP!(gd, ld)                                               # the replay of initGMP's PL_license (GMPLIC1)

    if o.config !== nothing                                        # :1672
        n = length(gd.halt_exited)                                 # the halts recorded before the query
        status = query_loop(gd, ld, mk_sym(T, Symbol("\$config")), false) == 1 ? 0 : 1
        length(gd.halt_exited) == n && PL_halt(gd, ld, status)     # a halt inside the query is upstream's exit (DIVERGES 3)
        return false                                               # fail; (the halt seam returned)
    elseif o.compile                                               # :1676
        n = length(gd.halt_exited)
        status = query_loop(gd, ld, mk_sym(T, Symbol("\$compile")), false) == 1 ? 0 : 1
        length(gd.halt_exited) == n && PL_halt(gd, ld, status)
        return false
    end
    return query_loop(gd, ld, mk_sym(T, Symbol("\$initialise")), false) == 1   # prologToplevel("$initialise")
end

# PORT: pl-init.c PL_initialise as PL_initialise_boot!
# (af9e2e7e, src/pl-init.c:1555-1564 and the `GD->bootsession` branch, :1603-1647)
# DIVERGES: a boot session starts with no program at all, and `gd` is the booted template's copy, so it runs in a new database (`setupProlog`)
# with an engine of its own, which gets the options, the paths, the hooks and the halt seam of `gd`. Where the seam is off the statuses are
# recorded in `gd` too and the answer is false.
"""
    PL_initialise_boot!(gd, ld, os_signals) -> Bool

`swipl -o state -b file ...`: compile the files the command line left into the entry `\$prolog/state.qlf` of the new archive `state`, call
`'\$boot_message'/2` and halt: with 0, or with 1 where a step fails (pl-init.c).
"""
function PL_initialise_boot!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, os_signals::Bool
)::Bool where {T}
    bd = setupProlog(T, gd.options.traditional)
    bd.halt_exit = gd.halt_exit
    bd.bootsession = true
    for f in fieldnames(pl_options_t)
        setfield!(bd.options, f, getfield(gd.options, f))
    end
    for f in fieldnames(pl_cmdline_t)
        setfield!(bd.cmdline, f, getfield(gd.cmdline, f))
    end
    bd.defaults_home = gd.defaults_home
    bd.paths_executable = gd.paths_executable
    append!(bd.foreign_initialise_hooks, gd.foreign_initialise_hooks)
    append!(bd.os_exit_hooks, gd.os_exit_hooks)

    me = GLOBAL_LD()
    bl = PL_local_data{T}(bd)
    bl.prolog_flag_mask = ld.prolog_flag_mask                       # the bits the options set
    try
        _TLD_set_main!(bd, bl)
        TLD_set_LD(bl)
        _set_main_engine!(bd, bl)
        ok = _boot_session(bd, bl, os_signals)
        isempty(bd.halt_exited) && PL_halt(bd, bl, ok ? 0 : 1)      # not after a fatal error with the seam off
    finally
        TLD_set_LD(me)
        append!(gd.halt_exited, bd.halt_exited)
    end
    return false
end

"The boot session of `PL_initialise_boot!` in its own database: whether the state was written and `'\$boot_message'/2` succeeded."
function _boot_session(
    gd::PL_global_data{T}, ld::PL_local_data{T}, os_signals::Bool
)::Bool where {T}
    o = gd.options
    rcpath = "<none>"                                               # as upstream: the name of the new archive is not stored in it
    Libc.errno(0)
    rca = zip_open_archive(
        ld, something(o.compileOut, "a.out"), RC_WRONLY | RC_CREATE | RC_TRUNC
    )
    if rca === nothing
        from = something(o.bootFrom, "(null)")
        fatalError(gd, ld, string("Could not create boot file \"", from, "\": ", OsError()))
        return false
    end
    gd.resources_DB = rca

    setupGNUEmacsInferiorMode(gd, ld)
    apply_options_to_flags!(gd, ld)
    truePrologFlag(ld, PLFLAG_SIGNALS) || _forget_os_signal_records!(gd.signals_handlers)
    os_signals && initOSSignals!(gd, ld)
    enableThreads(ld, !o.nothreads)
    initialiseForeign(gd, gd.cmdline.os_argv)
    setAccessLevel!(ld, ACCESS_LEVEL_SYSTEM)
    o.nosignals && clearPrologFlagMask!(ld, PLFLAG_SIGNALS)

    s = SopenZIP(ld, rca, "\$prolog/state.qlf", RC_WRONLY)
    s === nothing && return false
    compileFileList(gd, ld, s, gd.cmdline.appl_argv) || return false

    gd.resources_DB = nothing
    if Sclose(s, ld) != 0 || zip_close_archive(rca) != 0
        _init_Serror!(
            ld, string("[ERROR: Failed to save system resources ", rc_strerror(0), "]\n")
        )
        return false
    end

    boot_message2 = PL_predicate(ld, "\$boot_message", 2, "system")
    av = PL_new_term_refs(ld, 2)
    return PL_put_string_chars(ld, av, codeunits("Boot compilation has created ~w~n")) &&
           PL_put_string_chars(ld, av + 1, codeunits(rcpath)) &&
           PL_call_predicate(gd, ld, nothing, PL_Q_NODEBUG, boot_message2, av)
end

# PORT: pl-init.c PL_initialise as _state_options!
# (af9e2e7e, src/pl-init.c:1525-1535 and :1565-1591: the resource database, its `$prolog/options.txt` and the command line read again)
# DIVERGES: upstream first opens its own executable as the resource database. Here that is done for a database without a program (a
# stand-alone state): else the database is nothing unless `PL_set_resource_db_mem` set it or `-x file` names it, and a start without
# either takes the booted template as it is, so
# there is no `openResourceDB` of a home directory's boot file and no `fatalNoResources`: the database is then `_template_resources`.
# `is_hash_bang` is always false here: a first argument that is a script ends the options, so no `-x` is read after it.
"The options of a state: forget those of the command line so far, then read `\$prolog/options.txt` of `db`; false where it has none."
function _state_options!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, db::AbstractZipper, space     # `zipper` is defined in pl-zip.jl, loaded later
)::Bool where {T}
    opts = SopenZIP(ld, db::zipper, "\$prolog/options.txt", RC_RDONLY)
    opts === nothing && return false
    initDefaultOptions!(                                            # :1576
        gd.options; stack_limit=space.stack_limit, table_space=space.table_space
    )
    loadStateOptions(gd, ld, opts)
    Sclose(opts, ld)
    return true
end

# PORT: pl-init.c PL_initialise as _open_state!
# (af9e2e7e, src/pl-init.c:1565-1591, the `else if ( !GD->resources.DB )` of the options)
"""
Open the file of `-x` as `openResourceDB` does, take its options and read the command line again; false where the start ends here
(the fatal error with the halt seam on, or a command line the options of the state refuse).
"""
function _open_state!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, args::Vector{String}, space
)::Bool where {T}
    db = openResourceDB(gd, ld, something(gd.paths_executable, ""), false, zip_open_archive)
    db === nothing && return false
    gd.resources_DB = db                                            # :1567
    if _state_options!(gd, ld, db, space)
        argvleft = parseCommandLineOptions(gd, ld, gd.options, gd.cmdline, args)
        if argvleft === nothing
            usage(ld)
            return false
        end
        gd.cmdline.appl_argv = argvleft
    end
    return true
end

# PORT: pl-init.c PL_initialise as _load_state!
# (af9e2e7e, src/pl-init.c:1648-1662, the `else` of `if ( GD->bootsession )`, and :1612 the flag `resource_database`)
# DIVERGES: a database that has the boot's program already (the booted template's copy, `_new_database`) is refused by name: a state holds
# the system's modules itself, and in upstream it is the first program of its process.
"""
Define the flag `resource_database` and load `\$prolog/state.qlf` of the resource database; false where the load fails, a fatal error
where the archive has no such entry (pl-init.c).
"""
function _load_state!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    _has_program(gd) && throw(
        NotPortedError{T}(
            mk_sym(T, :x),
            "a saved state (-x, PL_set_resource_db_mem) loaded into a database that has a program: start with one made by setupProlog",
            "S13STATE2"
        )
    )
    db = gd.resources_DB::zipper{PL_local_data{T}}
    rcpath = something(zipper_file(db), "<memory>")
    setPrologFlag(gd, "resource_database", FT_ATOM | FF_READONLY, rcpath)
    statefd = SopenZIP(ld, db, "\$prolog/state.qlf", RC_RDONLY)
    if statefd === nothing
        fatalError(
            gd, ld,
            string(
                "Resource database \"", rcpath, "\" does not contain \"\$prolog/state.qlf\""
            )
        )
        return false
    end
    gd.bootsession = true
    ok = loadWicFromStream(ld, rcpath, statefd)
    ok || return false
    gd.bootsession = false
    Sclose(statefd, ld)
    return true
end

# ORIGINAL: upstream's process always has a resource database, and that of a plain start is the archive `<home>/boot.prc`, whose one entry
# is the system's program `\$prolog/state.qlf`. Here that program is the booted template and there is no such file: the database is an archive
# in memory with that one entry, empty. So `'\$rc_handle'/1` has an answer in every process, as `qsave_program/2` (library/qsave.pl
# `copy_resources`), `open_resource/3` and the `res://` files (boot/rc.pl `index_rc`, which goes to the first entry) expect.
# ORIGINAL: the little-endian fields of the archive's records.
"Write the numbers `xs` to `io`, each as a little-endian `I`."
function _put_le!(io::IOBuffer, ::Type{I}, xs::Vararg{Int, N})::Nothing where {I, N}
    for x in xs
        write(io, htol(x % I))
    end
    return nothing
end

"The resource database of a process that started with the program of the booted template: an archive with the empty entry `\$prolog/state.qlf`."
function _template_resources(ld::LD)::Union{Nothing, zipper{LD}} where {LD <: PL_local_data}
    name = codeunits("\$prolog/state.qlf")
    nlen = length(name)
    io = IOBuffer()
    write(io, b"PK\x03\x04")                   # the local file header
    _put_le!(io, UInt16, 20, 0, 0, 0, 33)                        # version 2.0, no flags, stored, 0:00 on 1 January 1980 (33)
    _put_le!(io, UInt32, 0, 0, 0)                               # the CRC and the sizes of no data
    _put_le!(io, UInt16, nlen, 0)
    write(io, name)
    start = position(io)
    write(io, b"PK\x01\x02")                   # the central directory: one entry
    _put_le!(io, UInt16, 20, 20, 0, 0, 0, 33)
    _put_le!(io, UInt32, 0, 0, 0)
    _put_le!(io, UInt16, nlen, 0, 0, 0, 0)
    _put_le!(io, UInt32, 0, 0)                                  # the attributes; the offset of the local header
    write(io, name)
    size = position(io) - start
    write(io, b"PK\x05\x06")                   # the end record
    _put_le!(io, UInt16, 0, 0, 1, 1)
    _put_le!(io, UInt32, size, start)
    _put_le!(io, UInt16, 0)
    return zip_open_archive_mem(ld, take!(io), RC_RDONLY)
end

"""
    PL_initialise!(gd, ld, argv) -> Bool

`PL_initialise(argc, argv)` on the database `gd` with local data `ld`: `argv[1]` is the program name. Reads the options
(`parseCommandLineOptions`; an error writes the usage text to `user_error` and answers false), feeds the flags
(`apply_options_to_flags!`), installs the OS signal handlers where `os_signals` asks for them (`main` does) and runs `'\$initialise'` (`PL_initialise_tail!`) (pl-init.c).
"""
function PL_initialise!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::AbstractVector{<:AbstractString};
    os_signals::Bool=false
)::Bool where {T}
    gd.initialised && return true                                   # :1488
    _TLD_set_main!(gd, ld)                                          # initPrologThreads: TLD_set_LD(&PL_local_data), the caller is the main thread
    _set_main_engine!(gd, ld)                                       # and the record of thread 1 holds the main engine
    o = gd.options
    cmd = gd.cmdline
    cmd.os_argv = String[String(a) for a in argv]                   # :1501-1503
    cmd.packs = true
    nhalt = length(gd.halt_exited)
    setEarlyDefines(gd, ld, cmd.os_argv)                            # :1507, before initPaths
    length(gd.halt_exited) == nhalt || return false                 # fatalError ended the process: here the halt seam returned
    program = _flag_program(gd, ld)                                 # not `argv[1]` looked up in PATH: see initPaths
    initPaths(gd, ld, cmd.os_argv, abi_version(); plhome=_plhome(), program=program)  # :1509 (af9e2e7e)
    length(gd.halt_exited) == nhalt || return false                 # `--home` alone: exit(0) or exit(1); a fatal error
    space = _system_stack_defaults()                                # initDefaults, :1507
    initDefaultOptions!(                                            # :1524
        o; stack_limit=space.stack_limit, table_space=space.table_space
    )

    args = String[String(a) for a in argv[(firstindex(argv) + 1):end]]   # argc--; argv++
    # :1516-1519: the program may carry a state (stand_alone). Only a database without a program can take one (`_new_database`).
    exe = gd.paths_executable
    if gd.resources_DB === nothing && exe !== nothing && !_has_program(gd)
        gd.resources_DB = zip_open_archive(ld, exe, RC_RDONLY)
    end
    own = gd.resources_DB                                           # :1516-1535, a database set before (PL_set_resource_db_mem)
    own === nothing || _state_options!(gd, ld, own::zipper{PL_local_data{T}}, space)
    if own === nothing || o.saveclass != "runtime"                  # :1535
        if length(args) == 1 && giveVersionInfo(ld, args[1])        # :1541 (af9e2e7e) --help, --version, etc
            _halt_exit!(gd, 0)                                      # exit(0)
            return false
        end
        argvleft = parseCommandLineOptions(gd, ld, o, cmd, args)
        if argvleft === nothing
            usage(ld)
            return false
        end
        cmd.appl_argv = argvleft                                    # :1591-1592
        gd.bootsession && return PL_initialise_boot!(gd, ld, os_signals)    # -b: ends the process
        if own === nothing && o.bootFrom !== nothing                # :1565-1571 openResourceDB, for a -x file
            _open_state!(gd, ld, args, space) || return false
        end
    else
        cmd.appl_argv = args                                        # :1593-1595 saved state: only drop program
    end
    @static if Sys.iswindows()                                      # :1594-1601
        if truePrologFlag(ld, PLFLAG_TTY_CONTROL) && !truePrologFlag(ld, PLFLAG_EPILOG)
            PL_w32_wrap_ansi_console(gd, ld)                        # decode ANSI color sequences (ESC[...m)
        else
            PL_set_prolog_flag(gd, ld, "color_term", false)
        end
    end
    setupGNUEmacsInferiorMode(gd, ld)                              # :1603 (flag emacs_inferior_process; under Emacs no tty control)
    # upstream's initIO (setupProlog) runs after the options: `--tty` on no terminal ends false (pl-file.c initIO)
    sin, sout = Sinput(ld)::IOSTREAM, Soutput(ld)::IOSTREAM
    if (sin.flags & SIO_ISATTY) == 0 || (sout.flags & SIO_ISATTY) == 0
        PL_set_prolog_flag(gd, ld, "tty_control", false)
    end
    apply_options_to_flags!(gd, ld)
    o.sigalert >= 0 && _set_sig_alert!(gd.signals_handlers, o.sigalert)    # setupProlog: initSignals, the alert signal of --sigalert=N
    truePrologFlag(ld, PLFLAG_SIGNALS) || _forget_os_signal_records!(gd.signals_handlers)    # initSignals' test
    os_signals && initOSSignals!(gd, ld)                            # setupProlog: initSignals, the OS half (S13SIGOS)
    enableThreads(ld, !o.nothreads)                                 # :1609, after setupProlog; the answer is not read
    return PL_initialise_tail!(gd, ld)
end

"""
    PL_initialise!(T, argv) -> (gd, ld, ok)

A new database of term type `T` (`_new_database`: the booted template's copy, or an empty one for `-x state`) and a local data, started by `PL_initialise!(gd, ld, argv)`;
`ok` is its answer (pl-init.c).
"""
function PL_initialise!(::Type{T}, argv::AbstractVector{<:AbstractString}) where {T}
    gd = _new_database(T, argv)
    ld = PL_local_data{T}(gd)
    ok = PL_initialise!(gd, ld, argv)
    return (gd, ld, ok)
end
