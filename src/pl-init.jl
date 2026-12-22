# allow-new-artifact: pl-init.c mirror, HALT1
# UPSTREAM: swipl-devel src/pl-init.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2012-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-init.c: c9196b38 stopProfiler, ported in `PL_cleanup` (S13PROF1).
# PORTED FROM pl-init.c: `PL_cleanup`, the clean-up `halt/1` ends with (HALT1), in a reduced form (below);
# `warning` and `vwarning`, the report of a C warning through print_message/2; and,
# from R2 LB7, the command line and the start-up of the Prolog part: `parseCommandLineOptions` and its helpers,
# `usage`, `defaultSystemInitFile`, the option records' defaults (`initDefaultOptions`) and the tail of
# `PL_initialise` that runs `'$initialise'` (`PL_initialise!`; the database it starts is the booted template's copy).
# LEFT OUT: `script_argv`, the saved states and the use of the resource database (`openResourceDB` is written, INIT3, and called by nothing),
# `qlfCleanup` and the memory reclaim of
# `cleanupProlog` (the host process's memory is the host's).
# SURGE-S3 (class A, edit-only): `find_longopt`, `is_boot_session`, `remove_trailing_whitespace`, `match_abi_version` (with the
# `BAD_HOME_*` answers), `is_hash_bang_file`, `replace_extension`, `getVarFromStream`, `PL_is_initialised`. Still to port: `abi_version`
# (needs `GD->foreign.signature` and `VM_SIGNATURE`) and `PL_set_resource_db_mem` (needs a zip reader), see evidence/SURGE-S3/handoff.md.
# INIT2 (class A, edit-only): `opt_append`, `setStringP`, `cleanupOptListP`, `cleanupPaths`, `initDefaults`, `loadStateOptions`, `emacs_module_init`,
# `setupGNUEmacsInferiorMode`, `version`, `arch`, `warn_bad_home`, `run_on_halt` (with `OnHalt`; INIT3: `register_halt`, `PL_on_halt`, `PL_exit_hook`, wired into `PL_cleanup`), `abort_sig`, `set_cleanup_timeout`, `$run_state/1`;
# INIT12 (edit-only): `abi_version` (the two signatures are the caller's), `print_abi_version`, `giveVersionInfo`, `check_home`, `searchHome`, `findHome`
# and `initPaths` (answers `(executable, home)`), before `pl_run_state1_va`; see evidence/INIT12/handoff.md.
# the home search (`findHomeFromEnvironment` and its siblings) follows below. Blocked on missing fields or callees: see evidence/INIT1/state.md.

# PORT: pl-init.c MAX_HALT_CANCELLED
"The number of times a halt may be cancelled by `cancel_halt/1`, before it goes ahead regardless (pl-init.c)."
const MAX_HALT_CANCELLED = 10

# PORT: pl-init.c PL_cleanup
# DIVERGES (HALT1, for the audit): a reduced `PL_cleanup`. (1) `query_loop(PL_new_atom("$run_at_halt"), false)` is
# the query `system:'$run_at_halt'/0` opened with `PL_Q_NORMAL|PL_Q_EXCEPT_HALT`, run once and cut, and run only
# where the loader has defined it; the toplevel step ports `query_loop`. A raised exception is cleared and
# does not cancel the halt (the hooks `'$call_at_halt'/2` runs catch their own). (2) Left out: the debug-mode
# switch, `emptyStacks` on an overflow, the warning of a failed `exitPrologThreads` (no memory is reclaimed), `qlfCleanup`, `unload_all_foreign_libraries`,
# `cleanupSignals` for the handler records (`closeOSSignals!` puts the OS actions back) and the reclaim of memory (`reclaim_memory`: `PL_halt` passes
# `PL_CLEANUP_NO_RECLAIM_MEMORY`). (3) `dieIO` is the flush of the standard output and error streams. (4) The
# stages `CLN_PROLOG`, `CLN_FOREIGN`, `CLN_IO`, `CLN_SHARED` and `CLN_DATA` are passed in upstream's order and the
# state stays `CLN_DATA` on return, as upstream (the process ends); `PL_halt` returns it to `CLN_NORMAL` where the
# seam `gd.halt_exit` (src/pl-global.jl) is off, so a test that embeds the kernel can halt again. (5) INIT3: the foreign hooks
# (`run_on_halt(&GD->os.on_halt_list, rval)`) run as upstream's, after the Prolog hooks; as the hooks of `$run_at_halt`, they run whether or not
# `GD->initialised` (the kernel's database is always booted). (6) library(time)'s `cleanup`, which `install_time`
# registers with `PL_on_halt` upstream (a C pointer here), is called directly, before the registered hooks.
"""
    PL_cleanup(gd, ld, status) -> Int

Clean up for a halt with `status` (its low 16 bits the exit status, the rest `PL_CLEANUP_*` flags): set the flag
`exit_status`, run `'\$run_at_halt'/0` (`at_halt/1` hooks, which `cancel_halt/1` can veto) and flush the standard
streams. `PL_CLEANUP_SUCCESS`, or `PL_CLEANUP_CANCELED` (a hook vetoed, and the halt may be cancelled 10 times),
or `PL_CLEANUP_RECURSIVE` (a clean-up is running already) (pl-init.c).
"""
function PL_cleanup(gd::PL_global_data{T}, ld::PL_local_data{T}, status::Int)::Int where {T}
    rval = status & PL_CLEANUP_STATUS_MASK

    gd.halt_cleaning != CLN_NORMAL && return PL_CLEANUP_RECURSIVE

    checkPrologFlagsAccess(gd, ld)

    gd.halt_cleaning = CLN_PROLOG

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
    if !run_on_halt!(ld, gd.os_on_halt_list, rval) && (status & PL_CLEANUP_NO_CANCEL) == 0
        gd.halt_cancelled += 1
        if gd.halt_cancelled < MAX_HALT_CANCELLED       # if ( ++GD->halt.cancelled < MAX_HALT_CANCELLED )
            gd.halt_cleaning = CLN_NORMAL
            return PL_CLEANUP_CANCELED
        end
    end

    stopProfiler(ld)                                    # #ifdef O_PROFILE: don't do profiling anymore (pl-init.c:1984-1987)
    resetProfiler(ld)
    exitPrologThreads!(gd, ld)                      # #ifdef O_PLMT: exitPrologThreads()

    gd.halt_cleaning = CLN_IO
    for s in (Suser_output(ld), Suser_error(ld))        # dieIO(): standard I/O is only flushed
        s === nothing || Sflush(s)
    end

    gd.halt_cleaning = CLN_SHARED                       # (unload_all_foreign_libraries: none)
    gd.halt_cleaning = CLN_DATA                         # cleanupSignals(): the records stay
    closeOSSignals!(gd)

    RemoveTemporaryFiles(gd)                            # RemoveTemporaryFiles(): the files `tmp_file/2` and `\$tmp_file_stream/4` made
    cleanupTerm(gd)                                 # pl-init.c:2036 cleanupTerm()

    return PL_CLEANUP_SUCCESS
end

# `query_loop(PL_new_atom("$run_at_halt"), false)` reduced (see `PL_cleanup`): true where the one query
# `system:'$run_at_halt'/0` succeeded, raised, or was not run (the loader has not defined it); false where it
# failed — `cancel_halt/1` vetoed the halt.
# DIVERGES (audit D-0403 item 5; owner TOP1b): a reduced `query_loop(.., false)`. The full `query_loop` (src/pl-pro.jl, R2 TOP1) stays as is
# beside it: switching this function to it adds `resetProlog`, `restore_after_exception` and `halt_from_exception` to the at-halt query,
# a behaviour change, taken by TOP1b and not by TOP1.
function _query_run_at_halt(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    proc = lookupProcedure(mk_sym(T, Symbol("\$run_at_halt")), 0, MODULE_system(gd))
    isDefinedProcedure(gd, proc) || return true

    rval = true
    fid = PL_open_foreign_frame(ld)
    qid = PL_open_query(
        gd, ld, MODULE_system(gd), PL_Q_NORMAL | PL_Q_EXCEPT_HALT, proc,
        PL_new_term_refs(ld, 0)
    )
    if qid != 0
        rval = PL_next_solution(gd, ld, qid) != 0 || PL_exception(ld, qid) != 0
        PL_cut_query(ld, qid)
    end
    PL_clear_exception(ld)
    PL_close_foreign_frame(ld, fid)

    return rval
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
# DIVERGES: `GD->initialised` (:2356) is not tested (`gd.initialised` exists since INIT2). `trapUndefined`, the caller,
# comes here only outside the boot session and after the Prolog hook has answered, and upstream loads its state with
# `bootsession` set (:1651-1654) before it sets `initialised` (:1667), so upstream's test is true there.
# DIVERGES: `PL_unify_string_nchars` (:2376) and `PL_unify_string_chars` (:2382) are `PL_unify_atomic` of the string term, as
# theirs is of the `globalString` word (pl-fli.c:3002-3024); the line's characters are kept as they are.
# DIVERGES: the text to `user_error` is written character by character (upstream writes the bytes of its `char*`), and the
# stream is flushed before the pause.
# DIVERGES: `pl_trace()` under the flag `debug_on_error` (:2410-2412) is not called (owner DBG1).
"""
    vwarning(gd, ld, message) -> false

Report `message`, a text of lines, as pl-init.c's `vwarning()` does: nothing unless the flag `report_error` is on.
Outside the boot session, with no stack overflow in progress and a `message` that does not start with `\$`, call
`print_message(error, message_lines(Lines))`, `Lines` the lines as strings, in a foreign frame that is discarded;
otherwise, or when the lines cannot be built, write `ERROR: ` and the text to `user_error` and pause 0.2 seconds
(pl-init.c). Always false.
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
function is_hash_bang_file(s::AbstractString)::Bool
    rc = false
    fn = PrologPath(String(s))
    if fn !== nothing
        fd, _ = Sopen_file(fn, "r")
        if fd !== nothing
            rc = Sgetc(fd) == Int('#') && Sgetc(fd) == Int('!')
            Sclose(fd)
        end
    end
    return rc
end

# PORT: pl-init.c SWIPL_BOOT_BASE
"The name of the boot state in the home directory (pl-init.c: `config.h` delivers it, the default is `boot.prc`)."
const SWIPL_BOOT_BASE = "boot.prc"

# PORT: pl-init.c openResourceDB
# (swipl-devel 18168e629eab, src/pl-init.c:1341-1391)
# DIVERGES: (1) `GD->paths.executable` is the argument `executable` (no field in the kernel's database, see `initPaths`); `systemDefaults.home` is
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
# DIVERGES: `GD->paths.executable`, `systemDefaults.startup`, `GD->os.myhome` (and the Windows-only `GD->paths.module`) have no field in the
# kernel's database record (`initPaths` is left for a later piece, `systemDefaults.startup` is the keyword `startup` of `initDefaultOptions!`), so
# there is nothing to clear for them; `systemDefaults.home` is `gd.defaults_home`.
"Clear the strings and the lists of the paths and options of the database `gd` (pl-init.c `cleanupPaths`, run by `PL_cleanup`)."
function cleanupPaths!(gd::PL_global_data)::Nothing
    o = gd.options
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

# PORT: pl-init.c initDefaults
# (swipl-devel 18168e629eab, src/pl-init.c:969-1005)
# DIVERGES: `systemDefaults` is the returned record (the C global's fields `arch`, `stack_limit`, `table_space`, `shared_table_space`, `goal`,
# `toplevel`, `notty`; `home` and `startup` are set by `initPaths`, not here), the values are the build's (DEFSTACKLIMIT and DEFTABLE
# 1 GiB, pl-init.h:131-138; NOTTYCONTROL not defined: false). `getDefaultsFromRegistry` (Windows) and `GD->signals.sig_alert` (no
# signal-alert thread, see `parseCommandLineOptions`) are left out. `GD->io_initialised` is the local data's `IO_initialised`.
# The flag-mask bits are the local data's (`setPrologFlagMask!`); the test for the flag `tty_control` is its entry in the table of `gd`.
"""
    initDefaults!(gd, ld) -> NamedTuple

Set the build's system defaults and the run state at the start of `PL_initialise` (pl-init.c `initDefaults`): not initialised, not a
boot session, the I/O not initialised, the mask bits `PLFLAG_TTY_CONTROL` (unless the flag `tty_control` exists already),
`PLFLAG_DEBUGINFO` and `PLFLAG_GCTHREAD` set. Returns `systemDefaults`.
"""
function initDefaults!(gd::PL_global_data{T}, ld::PL_local_data{T}) where {T}
    sd = (
        arch=PLARCH, stack_limit=1 << 30, table_space=1 << 30, shared_table_space=1 << 30,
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
# DIVERGES: `Getenv` is `getenv3` (an unset variable is `nothing`); the Windows branch (`SIO_ISATTY` on the three standard streams) is
# a platform gate: the kernel runs on Linux only. The databases are arguments. The flag `emacs_inferior_process` is defined with `setPrologFlag`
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
# DIVERGES: (1) `GD` is the argument. (2) `resetListAtoms` is not run: the list constructor `'[|]'` and `[]` are fixed at compile time in this
# kernel (`LIST_CONS_NAME`, `mk_nil`), so renaming the table's two atoms would leave the lists as they are. Where the atom table exists
# (`GD->atoms.table != NULL`, here `gd.atoms.initialised`) the call is a `NotPortedError` by name (step `R2 LB7`). (3) That refusal is raised
# BEFORE the flag write (upstream writes first): a refused call must leave the database as it was, since the flag has readers (module
# flags, operators, the reader, the Prolog flags). With no table the flag is set and the answer is true.
"""
    setTraditional!(gd) -> Bool

Set `GD->options.traditional` (`--traditional`: no version 7 extensions) and return true (pl-init.c). Where the atom table exists,
upstream also rewrites the list atoms (`resetListAtoms`): a named refusal here, the flag left unwritten.
"""
function setTraditional!(gd::PL_global_data{T})::Bool where {T}
    if gd.atoms.initialised                            # GD->atoms.table
        throw(
            NotPortedError{T}(
                mk_sym(T, :traditional),
                "--traditional (setTraditional, resetListAtoms): the kernel is SWI-7 only",
                "R2 LB7"
            )
        )
    end
    gd.options.traditional = true
    return true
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
# (`argvleft`) are the value and `nothing` is upstream's `-1`. (2) `-d topic` (debug topics, `prolog_debug_from_string`) takes its
# word and is ignored: the kernel has no debug topics (owner DBG1; ruling Q7, audit D-0416 item 4). (3) `--traditional` (`setTraditional`) raises a
# `NotPortedError`: the kernel is SWI-7 only (`resetListAtoms` is not ported). (4) `--sigalert=N` is checked (0..31) and
# ignored: the kernel has no signal-alert thread. (5) `--no-tty`/`--tty` go through `PL_set_prolog_flag("tty_control", ...)` as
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
                k < n || return nothing                  # -d topic (ignored: DIVERGES 2)
                k += 1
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
    if is_longopt(s, "traditional") !== nothing
        setTraditional!(gd)                              # raises where the atom table exists; with none it sets the flag and the refusal below stands
        throw(
            NotPortedError{T}(
                mk_sym(T, :traditional),
                "--traditional (setTraditional, resetListAtoms): the kernel is SWI-7 only",
                "R2 LB7"
            )
        )
    end
    optval = is_longopt(s, "sigalert")
    if optval !== nothing
        sig = tryparse(Int, optval)
        (sig !== nothing && sig >= 0 && sig < 32) || return -1   # DIVERGES 4: checked, no signal-alert thread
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

# ----- '$usage'/0 (R2 LB7): the text of `swipl --help` -----
# PORT: pl-init.c usage as USAGE_TEXT
# (swipl-devel cbf4e189, src/pl-init.c:1699-1769)
# DIVERGES: the lines in the pinned build's configuration (O_PLMT: `--shared-table-space`; no O_DEBUG: no `-d topic`; not Windows),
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

"The text `usage()` writes to `user_error`: `USAGE_TEXT` with the program name `swipl` (pl-init.c)."
usage_text()::String = replace(USAGE_TEXT, "%s" => "swipl")

"Write the usage text to `user_error` (pl-init.c `usage`). True."
function usage(ld::PL_local_data)::Bool
    s = Suser_error(ld)::IOSTREAM               # open from the engine's creation (`initIO`), as in printMessage
    PutString(usage_text(), s)
    Sflush(s)
    return true
end

# `PLVERSION_TAG` (a build-time macro, "" unless the build defines it) is the constant below.
"The release tag of the version (pl-init.c `PLVERSION_TAG`: empty unless the build names one)."
const PLVERSION_TAG = ""

# PORT: pl-init.c version
# (swipl-devel 18168e62, src/pl-init.c:1783-1795)
# DIVERGES: `PLVERSION_TAG` is the constant above; the text goes to the
# engine's `user_output` (`Sprintf` writes to `Soutput`, which is `Suser_output` at start-up) and is flushed, as `usage` does.
"Write `SWI-Prolog version MAJOR.MINOR.PATCH[-TAG] for ARCH` and a newline to `user_output` (pl-init.c `version`, `--version`). True."
function version(ld::PL_local_data)::Bool
    tag = PLVERSION_TAG
    s = Suser_output(ld)::IOSTREAM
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
# DIVERGES: the text goes to the engine's `user_output` and is flushed, as `version` does.
"Write the architecture name (`PLARCH`) and a newline to `user_output` (pl-init.c `arch`, `--arch`). True."
function arch(ld::PL_local_data)::Bool
    s = Suser_output(ld)::IOSTREAM
    PutString(string(PLARCH, "\n"), s)
    Sflush(s)
    return true
end

# PORT: pl-init.c giveVersionInfo
# (swipl-devel 18168e62, src/pl-init.c:1834-1853)
# DIVERGES: the caller is not wired: upstream's `PL_initialise` does `exit(0)` when it answers true (an exit the embedding host owns), so
# `PL_initialise!` does not call it. `--abi_version` (upstream's `print_abi_version`) raises `NotPortedError`: it prints
# `PLPKGNAME-abi-FLI-QLF-foreign.signature-VM_SIGNATURE` and the kernel has no foreign-table or VM signature.
"True when the word `a` is `--help`, `--arch` or `--version` (and the text was written to the stream those write to); false otherwise (pl-init.c `giveVersionInfo`)."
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
    if v !== nothing && isempty(v)
        throw(
            NotPortedError{T}(
                mk_sym(T, :abi_version),
                "--abi_version (print_abi_version): the kernel has no foreign-table or VM signature",
                "R2 LB7"
            )
        )
    end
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
# signature and `VM_SIGNATURE`: none of which the kernel has) is the argument `abi`; the file is read with Julia's `open`, at most `ABI_MAX-1`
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
# DIVERGES: `ld` is an argument (`AbsoluteFile`); upstream's `fatalError` is `fatalError` here (a Julia error); the debug trace lines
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
        fatalError("File name too long: " * home)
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
        h === nothing && fatalError(string("Path name too long: ", parent, "/", link))
        return h
    end
    h = AbsoluteFile(ld, link)
    h === nothing && fatalError("Path name too long: " * link)
    return h
end

# PORT: pl-init.c findRelHome
# (swipl-devel 18168e62, src/pl-init.c:546-576, inside `#ifdef PLRELHOME`)
# DIVERGES: `PLRELHOME` is a build constant (cmake/Params.cmake); here it is the argument `relhome`. `ld` is an argument (`AbsoluteFile`); the
# home is the answer (no buffer); `fatalError` is the Julia error; the debug trace line is not kept.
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
        fatalError("Executable path name too long")
    end
    home = AbsoluteFile(ld, string(bindir, "/", relhome))
    home === nothing && fatalError("Executable path name too long")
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

# PORT: pl-init.c sysError
# DIVERGES (representation only, as the kernel's other fatal errors, src/pl-error.jl `printMessage`): upstream prints `ERROR: system error:
# MSG`, the backtrace and fault context, then ends the process (or, on a terminal, asks for an action); the kernel raises a Julia error
# with the same first line. It does not come back (upstream's `return false` is unreachable on a non-terminal).
"Raise a kernel error `ERROR: system error: MSG` where upstream's `sysError(MSG)` reports a system error and ends the process (pl-init.c)."
sysError(fm::AbstractString) = error(string("ERROR: system error: ", fm))

# PORT: pl-init.c PL_system_error
# DIVERGES: as `sysError`.
"The foreign interface's report of a system error (`vsysError(\"system\", …)`): the same Julia error as `sysError` (pl-init.c)."
PL_system_error(fm::AbstractString) = error(string("ERROR: system error: ", fm))

# PORT: pl-init.c PL_api_error
# DIVERGES: as `sysError`; the error type is `API`.
"The foreign interface's report of a misuse of the API (`vsysError(\"API\", …)`): a Julia error `ERROR: API error: MSG` (pl-init.c)."
PL_api_error(fm::AbstractString) = error(string("ERROR: API error: ", fm))

# PORT: pl-init.c fatalError
# DIVERGES: upstream (`vfatalError`) writes `[FATAL ERROR: at TIME\n\tMSG]` and ends the process (`PL_abort_process`); the kernel raises a Julia
# error carrying `[FATAL ERROR: MSG]` (no time stamp).
"Raise a kernel error `[FATAL ERROR: MSG]` where upstream's `fatalError(MSG)` ends the process (pl-init.c)."
fatalError(fm::AbstractString) = error(string("[FATAL ERROR: ", fm, "]"))

# PORT: pl-init.c emacs_module_init
"The entry point GNU Emacs calls when it loads the library as a module: always 0 (pl-init.c)."
emacs_module_init(::Ptr{Cvoid})::Int = 0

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
# DIVERGES: NOT in `PL_predicates_from_init` yet: registering it moves the boot-image pin (`_BI_KERNEL_MISSING_FOREIGN`), which a later step
# regenerates. `CLN_IO`, `CLN_SHARED`, `CLN_DATA` (and `CLN_ATEXIT`, which the kernel's `PL_halt` sets and upstream's enum lacks) are upstream's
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

# PORT: pl-init.c usage as pl_usage0_va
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
# DIVERGES: `setitimer(ITIMER_REAL)` and `sigaction(SIGALRM)` are a Julia task that sleeps `sec` seconds and calls `abort_sig` (SIGALRM
# is 14). `sec <= 0` is `it_value` zero, which `setitimer` takes as "disarm": no task. An earlier timer is not replaced (the real timer
# is one per process; a second call would give a second task). Returns the task, or `nothing`.
"Arm the timer that ends the process `sec` seconds from now, if the clean-up has not ended it (pl-init.c `set_cleanup_timeout`)."
function set_cleanup_timeout(gd::PL_global_data, sec::Integer)::Union{Nothing, Task}
    sec <= 0 && return nothing
    return @async begin
        sleep(sec)
        abort_sig(gd, 14)                               # SIGALRM
    end
end

# ----- INIT2b: the error family of pl-init.c (printCrashContext, vsysError, vfatalError, sysError, fatalError, PL_system_error, PL_api_error), fatalNoResources, setEarlyDefines -----

# ORIGINAL: upstream writes with `Sdprintf` / `Sfprintf(Serror, ...)`, the unbuffered error stream. The text is written to the engine's `user_error`
# and flushed, so a fatal-error report reaches the stream before the process ends (`_qlf_Sdprintf!` collects on the local data: not the C behaviour here).
"Write `text` to the engine's `user_error` and flush it (what `Sdprintf` / `Sfprintf(Serror, ...)` do in pl-init.c's error family)."
function _init_Serror!(ld::PL_local_data{T}, text::String)::Nothing where {T}
    s = Suser_error(ld)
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
# DIVERGES: (1) `static bool running` is the database's `printCrashContext_running`. (2) One thread, no `LD == NULL` case: `Inferences` is always printed;
# `unblockSignals(&LD->gc.saved_sigmask)` is not called (`unblockSignals` is in src/pl-setup.jl; the local data hold no `saved_sigmask`). (3) A thread
# without an alias prints an empty name, as upstream's `L""`. (4) The two `PL_backtrace(10, ..)` calls write the text of
# `PL_backtrace_string` (nothing when `Sopenmem` fails). (5) `print_backtrace_named` is the fallback of src/os/pl-cstack.jl.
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
        btflags |= PL_BT_SAFE
    end

    tid = PL_thread_self(ld)
    alias = PL_get_thread_alias(ld, tid)
    name = alias === nothing ? "" : sym_text(alias::T)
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
    bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)
    bt === nothing || _init_Serror!(ld, bt)
    if (btflags & PL_BT_SAFE) == 0
        _init_Serror!(
            ld, "\n\nPROLOG STACK (with arguments; may crash if data is corrupted):\n"
        )
        bt = PL_backtrace_string(ld, 10, btflags)
        bt === nothing || _init_Serror!(ld, bt)
    end

    gd.printCrashContext_running = false
    return nothing
end

# PORT: pl-init.c vfatalError
# (swipl-devel cbf4e189, src/pl-init.c:2305-2340)
# DIVERGES: (1) `va_list` and the format are the caller's finished `msg` (Julia has no `printf` format: the caller builds the string). (2) `static int
# active` is the database's `vfatalError_active`. (3) The process end of the nested call (pl-init.c:2310) is the seam `_halt_exit!` with `128+6`, as `abort_sig`; where the seam
# returns (a test), so does this function, after the report. (4) The `__WINDOWS__` branch (`PlMessage`) is a platform gate. (5) `ctime_r` is `_init_ctime`.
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

    _init_Serror!(ld, string("[FATAL ERROR: at ", _init_ctime(), "\n\t", msg, "]\n"))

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

    sinp = Suser_input(ld)
    serrp = Suser_error(ld)
    interactive =
        sinp !== nothing && serrp !== nothing && (sinp.flags & SIO_ISATTY) != 0 &&
        (serrp.flags & SIO_ISATTY) != 0
    if !interactive || gd.bootsession
        PL_abort_process(gd, ld)                        # non-interactive or booting
        return false
    end

    while true                                          # action:
        sout = Suser_output(ld)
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
    vsysError(gd, ld, "system", msg)
    return false
end

# A METHOD of `fatalError` (its port and marker are above): the form that takes the databases (INIT2b); same C function.
# (swipl-devel cbf4e189, src/pl-init.c:2121-2128)
# DIVERGES: the format and arguments are the caller's finished `msg`. The kernel's other sites raise a Julia `error(...)  # fatalError`: they are not
# routed here (a raise is catchable, the report ends the process).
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
    vsysError(gd, ld, "system", msg)
    return nothing
end

# A METHOD of `PL_api_error` (its port and marker are above): the form that takes the databases (INIT2b); same C function.
# (swipl-devel cbf4e189, src/pl-init.c:2296-2303)
# DIVERGES: the format and arguments are the caller's finished `msg`.
"Report an API error (`vsysError(\"API\", ...)`) (pl-init.c)."
function PL_api_error(
    gd::PL_global_data{T}, ld::PL_local_data{T}, msg::String
)::Nothing where {T}
    vsysError(gd, ld, "API", msg)
    return nothing
end

# PORT: pl-init.c fatalNoResources
# (swipl-devel cbf4e189, src/pl-init.c:712-723)
# DIVERGES: `systemDefaults.home` is `gd.defaults_home`. `searchHome(GD->paths.executable, true)` (the verbose home search, which prints why each
# candidate failed) is left out here: `searchHome` and `check_home` are written since INIT12 but need the ABI key and the executable, which this function does not hold; the line `FATAL: could not find
# SWI-Prolog home` is printed and the process ends with status 1 through the seam `_halt_exit!` (`exit(1)`), which returns in a test.
"Report that the system resources are missing: a fatal error naming the home, or `FATAL: could not find SWI-Prolog home` and exit status 1 (pl-init.c)."
function fatalNoResources(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    home = gd.defaults_home
    if home !== nothing
        fatalError(gd, ld, string("Could not find system resources at ", home))
    else
        _init_Serror!(ld, "FATAL: could not find SWI-Prolog home\n")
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
# another meaning in the kernel (its built-ins and VM are not C's), so the caller gives both; the key is `swipl-abi-<fli>-<qlf>-<hex>-<hex>`.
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

# PORT: pl-init.c print_abi_version
# (swipl-devel 18168e629eab, src/pl-init.c:1819-1825)
# DIVERGES: the key is the caller's (see `abi_version`); the text goes to `user_output` as `version` and `arch` do. True.
"Write the ABI key `abi` and a newline to the standard output (pl-init.c `print_abi_version`, the text of `swipl --abi-version`). True."
function print_abi_version(ld::PL_local_data, abi::AbstractString)::Bool
    s = Suser_output(ld)::IOSTREAM
    PutString(string(abi, "\n"), s)
    Sflush(s)
    return true
end

# A METHOD of `giveVersionInfo` (the `# PORT:` marker is above its two-argument method; swipl-devel 18168e629eab, src/pl-init.c:1835-1851)
# DIVERGES: the ABI key is the caller's (see `abi_version`); with it `--abi_version` is answered (print_abi_version), where the two-argument
# method raises `NotPortedError`.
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

# PORT: pl-init.c searchHome
# (swipl-devel 18168e629eab, src/pl-init.c:582-660)
# DIVERGES: the database and the local data are arguments (`fatalError`, `Sdprintf`); the ABI key `abi` is the caller's (see `abi_version`);
# `PLHOME` (the home compiled in) is the keyword `plhome`, `nothing` where the build has none (the step is then skipped, as without the macro);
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
            source = string("environment \$", PLHOMEVAR_1, " or \$", PLHOMEVAR_2)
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
        if home !== nothing && (rc = check_home(home, abi)) > 0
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

# PORT: pl-init.c findHome
# (swipl-devel 18168e629eab, src/pl-init.c:674-711)
# DIVERGES: `argc`/`argv` are one vector; the ABI key and `plhome` are the caller's (see `searchHome`); `exit(0)` and `exit(1)` are the seam
# `_halt_exit!`, which returns in a test (the answer is then the home found, or `nothing`); `Sprintf` writes to `user_output`, `Sdprintf` is
# `_qlf_Sdprintf!`.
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
            rc = check_home(home, abi)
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
            s = Suser_output(ld)::IOSTREAM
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
# (swipl-devel 18168e629eab, src/pl-init.c:862-917)
# DIVERGES: `GD->paths.executable` has no field in the kernel's database: the answer is `(executable, home)`, `executable` `nothing` for no
# arguments; `GD->options.systemInitFile` and `systemDefaults.home` (`gd.defaults_home`) are set here as upstream sets them;
# `systemDefaults.startup` (`DEFSTARTUP`) is a keyword of `initDefaultOptions!`, not a field; the Windows `O_XOS` case normalisation is a
# platform gate. The ABI key and `plhome` are the caller's (see `searchHome`).
function initPaths(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::AbstractVector{<:AbstractString},
    abi::AbstractString; plhome::Union{Nothing, String}=nothing
)::Tuple{Union{Nothing, String}, Union{Nothing, String}} where {T}
    executable = nothing
    if length(argv) > 0
        a0 = String(argv[firstindex(argv)])
        symbols = findExecutable(a0)
        deref = symbols === nothing ? nothing : DeRefLink(ld, symbols)
        symbols = deref === nothing ? a0 : deref        # !(symbols = findExecutable) || !(symbols = DeRefLink)
        executable = symbols
        gd.options.systemInitFile = defaultSystemInitFile(a0)
        gd.defaults_home = findHome(gd, ld, symbols, argv, abi; plhome=plhome)
    else
        gd.defaults_home = findHome(gd, ld, nothing, argv, abi; plhome=plhome)
        gd.options.systemInitFile = "none"
    end
    return (executable, gd.defaults_home)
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
# DIVERGES: (1) `verbose` is written only for `-q` (`FF_KEEP`: upstream keeps a value `-Dverbose=...` set earlier; the early defines
# are not applied here). (2) `threads` and `gc_thread` are written as the `O_PLMT` branch writes them (pl-prologflag.c:2616-2623); `xpce`
# and `shared_table_space` are not defined (those flags exist in upstream's threaded configuration only). (3) The stack limit goes to the
# local data in words (`ld.stacks_limit`, upstream's `LD->stacks.limit` is bytes). (4) `os_argv` is the whole command line, `argv` the
# arguments the parser left (the program name is dropped: pl-init.c:1537).
"""
    apply_options_to_flags!(gd, ld)

Write the command-line options (`gd.options`, `gd.cmdline`) into the Prolog flags and the masks they feed: `optimise`,
`generate_debug_info`, `debug_on_interrupt`, `signals`, `validate_api` (flags and mask bits), `verbose` (for `-q`), `on_error`, `on_warning`,
`packs`, `table_space`, `stack_limit`, `threads`, `gc_thread` (flag and mask bit), `os_argv` and `argv`.
"""
function apply_options_to_flags!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    o = gd.options
    cmd = gd.cmdline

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
    setPrologFlag(gd, "threads", FT_BOOL, !o.nothreads, 0)                        # :2616
    gcthread = !o.nothreads && truePrologFlag(ld, PLFLAG_GCTHREAD)                # :2621-2623
    setPrologFlag(gd, "gc_thread", FT_BOOL, gcthread, PLFLAG_GCTHREAD)
    gcthread || clearPrologFlagMask!(ld, PLFLAG_GCTHREAD)
    setPrologFlag(gd, "stack_limit", FT_INTEGER, o.stackLimit)
    ld.stacks_limit = o.stackLimit ÷ 8                                            # initPrologStacks(GD->options.stackLimit)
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
# without `initOs`, `initDefaults`, `setEarlyDefines`, `initPaths`' paths, `giveVersionInfo`, the saved-state options), then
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
    _set_main_engine!(gd, ld)                                       # initPrologThreads: the record of thread 1 holds the main engine
    o = gd.options
    cmd = gd.cmdline
    cmd.os_argv = String[String(a) for a in argv]                   # :1501-1503
    cmd.packs = true
    o.systemInitFile = isempty(argv) ? "none" : defaultSystemInitFile(argv[1])   # initPaths, :881
    initDefaultOptions!(o)                                          # :1524

    args = String[String(a) for a in argv[(firstindex(argv) + 1):end]]   # argc--; argv++
    argvleft = parseCommandLineOptions(gd, ld, o, cmd, args)
    if argvleft === nothing
        usage(ld)
        return false
    end
    cmd.appl_argv = argvleft                                        # :1591-1592
    setupGNUEmacsInferiorMode(gd, ld)                              # :1603 (flag emacs_inferior_process; under Emacs no tty control)
    # upstream's initIO (setupProlog) runs after the options: `--tty` on no terminal ends false (pl-file.c initIO)
    sin, sout = Suser_input(ld)::IOSTREAM, Suser_output(ld)::IOSTREAM
    if (sin.flags & SIO_ISATTY) == 0 || (sout.flags & SIO_ISATTY) == 0
        PL_set_prolog_flag(gd, ld, "tty_control", false)
    end
    apply_options_to_flags!(gd, ld)
    os_signals && initOSSignals!(gd, ld)                            # setupProlog: initSignals, the OS half (S13SIGOS)
    enableThreads(ld, !o.nothreads)                                 # :1609, after setupProlog; the answer is not read
    return PL_initialise_tail!(gd, ld)
end

"""
    PL_initialise!(T, argv) -> (gd, ld, ok)

A new database of term type `T` (the booted template's copy) and a local data, started by `PL_initialise!(gd, ld, argv)`;
`ok` is its answer (pl-init.c).
"""
function PL_initialise!(::Type{T}, argv::AbstractVector{<:AbstractString}) where {T}
    gd = PL_global_data{T}()
    ld = PL_local_data{T}(gd)
    ok = PL_initialise!(gd, ld, argv)
    return (gd, ld, ok)
end
