# tools/lint_globals.jl — FAIL ON MODULE-LEVEL MUTABLE STATE.
#
# WHY. A kernel meant to serve more than one client cannot keep state at module scope: it is shared
# by every caller in the process, and it outlives each of them. The failure it prevents is concrete:
# a tabling registry kept as a bare `Set` at module scope means that once anything tables a
# predicate, EVERY later database in the process inherits it — a benchmark's "untabled" rows are
# silently tabled, and the only tell is suspiciously flat timings. State that belongs to one evaluation lives in a
# value the caller owns and passes in.
#
# HOW. It enumerates the module's BINDINGS at runtime (`names(m; all = true)`), recursing into
# submodules, instead of grepping the source — so a global made by a macro, or a closure that
# captured a `Ref`, cannot hide from it. A binding passes only if it is `const` AND its value is
# FROZEN: isbits; a `Symbol`, `String`, `Module` or `Type`; or an immutable struct / tuple /
# closure whose every field is frozen. So `Dict`, `Set` (a struct around a `Dict`), `Vector`, `Ref`,
# `IdDict` and every mutable struct fail, at any depth: `const T = (1, Int[])` fails too.
#
# THREE EXEMPTIONS, ALL JULIA'S OWN, ALL MATCHED EXACTLY — never by a blanket `#` prefix:
#   * the docstring table, bound under the name `Base.Docs.META`;
#   * compiler-generated `#…` bindings whose value is a Function or a Type (closures, and the
#     temporaries a docstring macro leaves behind). A `#…` binding holding anything else is flagged;
#   * the mark `@main` leaves in the module of an entry point (`global var"#__main_is_entrypoint__#"::Bool = true`,
#     base/client.jl), by its name and only while it is `true`: Julia writes it once, when the module is defined.
#
# ONE RULE FOR GENERATED TABLES (`LINT_TABLE_DIRS`). The stemmers' tables are upstream's
# `static const` C arrays: a Julia `const Vector`, which nothing in the language freezes. A binding
# that holds a `Vector` passes when its name is declared as a table (`const name = UInt8[` or
# `SN_among[`) in a file of one of these directories AND no source file under `LINT_WRITER_DIRS`
# writes that name: indexed assignment, broadcast assignment, or a `!` call with it as first
# argument. The limit: a write through another name (an alias) is not seen.
#
# THE ALLOWLIST is `LINT_ALLOWLIST` below: `"Module.name" => "reason"` pairs. An empty reason is an
# error, and an entry that matches no binding is a violation — a stale entry would otherwise
# pre-approve whatever later takes that name. An entry is one exact name, never a pattern.
#
# ONE ENTRY NAMES A SUBMODULE, `LogicKernel.XPCE` (audit D-1699 item 4): the `const` state of that module and
# of the modules in it passes, a binding in it that is not `const` does not. Any other submodule is read as the
# kernel itself is, and test/test_lint_globals.jl fails when a second entry names a module.
#
# A GROUP (`LINT_GROUPS`: one `_lint_rows` call, one reason for several bindings) names every binding it covers, and the
# lint counts it: the state the scan found that is declared in the files of the group's bindings and that no other row
# names must be as many as the group's list. An empty list or a count of 0 is a violation too: it would compare nothing.
#
# Usage:
#   from the suite — `test/test_lint_globals.jl` includes this file and runs it;
#   standalone     — `julia --project=. tools/lint_globals.jl`  (exit 0 clean, 1 violations)

"The allowlist entries of the space-separated bindings `names` of LogicKernel that share the reason `why`."
_lint_rows(names::String, why::String) =
    Tuple("LogicKernel." * n => why for n in split(names))

"""The groups of the allowlist: each names all its bindings, which share one reason; the lint counts them."""
const LINT_GROUPS = (
    # the packages (packages/): process-wide where the C is (S13G1E; read, by name and use, not run)
    _lint_rows(
        "log_stream create_process_method _PROCESS_DETACHED NBIO_SOCKETS NBIO_NEXT GETHOSTNAME_CACHE " *
        "_SGML_QUOTE_CLASS _SGML_FIRST_ITEM _SGML_LAST_ITEM _SGML_CATALOG _SGML_CATALOG_DONE _find_map_empty " *
        "ssl_debug_level crypto_debug_level dh_2048 root_cacert_stack zlib_debuglevel tipc_version el_signal_state " *
        "always_signals always_signals_prepared el_signals cont_signals sweep_state jpl_native_state _share_existing " *
        "_share_new",
        "upstream's own process-wide `static` of the same purpose, set by its predicates or at its first use."
    ),
    _lint_rows(
        "janus_statics enum_constructor _func_Fraction_cache _py_hex_cache janus_call_api_cache " *
        "said_deprecated_setattr mod_janus_cache swipl_apply_once_empty swipl_module_state swiplMethods swipl_module " *
        "janus_init_api_cache py_term_constructor_cache py_thread py_os_thread py_program_name janus_run_api_cache " *
        "py_iter_states py_state",
        "the state of the one Python interpreter a process can hold (janus.c, mod_swipl.c keep it in " *
        "process-wide statics)."
    ),
    _lint_rows(
        "crypt_mutex _PROCESS_DETACHED_LOCK _PROCESSES_LOCK NBIO_LOCK _SGML_CATALOG_MUTEX _SGML_HANDLE_LOCK " *
        "janus_records_lock py_iter_states_lock janus_init_lock crypto_handles_lock ssl_contexts_lock rdf_lock " *
        "atom_maps_lock",
        "a process-wide lock, as the C's static mutex; it guards the state named beside it and holds none itself."
    ),
    _lint_rows(
        "_SGML_PARSERS _SGML_DTDS",
        "the live handles by number, where the C hands the address of the struct to Prolog."
    ),
    _lint_rows(
        "SOCKET_ERRNO_SYMBOLS SOCKET_H_ERRNO_SYMBOLS SOCKET_GAI_ERRNO_SYMBOLS _SGML_ATTRIBUTE_MAP _SGML_CDATA_MAP " *
        "bsd_des _UTS39 _PS_BOUNDING_BOX _TEX_CHAR_TYPE tipc_config_options",
        "a table that is built once and only read (no function writes it); the C has it as a static array, a " *
        "switch or a pattern."
    ),
    _lint_rows(
        "_DLERROR process_encoding",
        "an address or value of the process, found at its first use and the same for every database."
    ),
    # S13CIFIX36: the names CI job 160067437855 reported and no row held
    _lint_rows(
        "NBIO_DEBUGGING processes _skiplist_next jpl_key_done",
        "upstream's own process-wide `static` (nonblockio.c debugging, process.c processes, skiplist.c next, jpl.c " *
        "jpl_key_done), atomic or under _PROCESSES_LOCK."
    ),
    _lint_rows(
        "jpl_key_exiting janus_record_last",
        "one flag and one counter of the process, atomic: whether it is ending, and the last record number handed out."
    ),
    _lint_rows(
        "prolog_locale NO_LOCALE_REFERENCES",
        "pl-fmt.c's static locale, never written, and the atomic reference count shared by the locales with no " *
        "object behind them: nothing is freed by it."
    ),
    _lint_rows(
        "SNAPSHOT_ANONYMOUS",
        "the sentinel of an anonymous snapshot: compared by identity, never written."
    ),
    # S13TGTLINT: the statics the sync to 11.1.0 and library(graphviz) brought; the lines are those of af9e2e7e and its submodules
    _lint_rows(
        "ctty_children openlog_old_ident random_salt_seeded gv_statics _LOCAL_TEST_SERIAL",
        "upstream's own process-wide `static`, about a thing the process has once: the children that have its terminal " *
        "(clib process.c:1697), the string openlog(3) keeps (syslog.c:147), whether rand(3) is seeded (crypt.c:111), the " *
        "context, plugins and message buffer of the Graphviz library (graphviz4pl.c:104, 123-124, 146-148), and the serial " *
        "number of the test blobs, a counter (pl-atom.c:3660)."
    ),
    _lint_rows(
        "ctty_mutex",
        "clib process.c:1699: the C's static mutex over `ctty_children`; it holds no state."
    )
)

"""Qualified binding name => why it is allowed to be module-level state. Empty: nothing is."""
const LINT_ALLOWLIST = (
    "LogicKernel._KERNEL_VAR_COUNTER" =>
        "a monotonic, process-wide source of fresh kernel variable keys (src/pl-global.jl): " *
        "keys must be unique ACROSS PL_local_data instances, since a retained answer carries " *
        "them from one to another; an id counter cannot carry behaviour between callers " *
        "(precedent: Core's space_id counter). User, 2026-10-03.",
    "LogicKernel.H_LIST_FF_VOIDS" =>
        "upstream's own `static code var[2]` in pl-index.c `skipToTerm`: the two-void dummy code a " *
        "deep index position inside an H_LIST_FF reads (src/pl-index.jl). Read-only — no function " *
        "writes it — so it carries no state between callers. 2026-10-04.",
    "LogicKernel._GD_TEMPLATES" =>
        "the process's template databases (src/gd_template.jl, LB4 b1, loader_boot design LD4): a const registry " *
        "whose entry for a term type is written ONCE, at that type's first request, under a lock, and is never " *
        "replaced or mutated afterwards (databases are COPIES of an entry, so no caller reaches another through " *
        "it); upstream boots once per process. Its second table holds the templates of `--traditional`, by the same rule " *
        "(`traditional_global_data`), its third the booted databases of the package image, written while the package " *
        "precompiles and only copied afterwards (`keep_boot_state!`). test/db/test_gd_template.jl fails if an entry changes after its " *
        "build. Dormant until LB4 b2 enables the boot. Audit D-0291 item 4.",
    "LogicKernel.DL_UNDEFINED_INFO" =>
        "the identity sentinel of an undefined answer's delay info (src/pl-tabling.jl, TB4): upstream's " *
        "`(delay_info*)0x1` (pl-tabling.c DL_UNDEFINED), a pointer value that is only COMPARED, never dereferenced or " *
        "written; no function writes a field of it (checked: no assignment to DL_UNDEFINED_INFO or its fields), so it " *
        "carries no state between callers. Proposed by the dispatcher 2026-11-12 (gate 2 of batch 3), pending the " *
        "audit's ruling (A-0437).",
    "LogicKernel.close_hooks" =>
        "upstream's own `static close_hook *close_hooks` of pl-stream.c (src/os/pl-stream.jl, `Sclosehook`, " *
        "`run_close_hooks`): the stream library (SWI-Stream) is process-global in upstream, `Sclosehook(hook)` takes " *
        "no database or local data and `run_close_hooks(s)` is called from the closers of an IOSTREAM, which holds " *
        "none; so the list cannot live in a `PL_global_data` without a parameter upstream does not have. " *
        "Read in the one place (`run_close_hooks`), written only by `Sclosehook`; the tests that register " *
        "a hook `empty!` the list afterwards (test/files/test_stream2d_functions.jl).",
    "LogicKernel.idg_readers" =>
        "upstream's own `static struct {...} idg_readers` of pl-idgset.c:504 at af9e2e7e (src/pl-idgset.jl): `idg_free_or_defer(func, ptr, ctx)`, " *
        "`idg_reader_enter()` and `idg_reader_exit()` take no database, and their callers in the edge sets and the registry have " *
        "none. A reader of one database only delays what another frees; the list is empty while no thread inspects an IDG. " *
        "Written by those three functions only (audit D-1704 item 3).",
    "LogicKernel.Slinesize" =>
        "upstream's own process-global `int Slinesize = SIO_LINESIZE` of pl-stream.c (src/os/pl-stream.jl): the " *
        "buffer size `Sgets` reads a line with, a public variable of the stream library that no thread owns. " *
        "No function of the kernel writes it (checked: the only writes are the one test that sets it " *
        "to 4 and restores it, test/files/test_stream2_functions.jl); a Ref because upstream's callers may assign it.",
    "LogicKernel._ANSI_LOCALE_READY" =>
        "whether `ansi_locale_init` (src/os/pl-stream.jl) has taken LC_CTYPE from the environment: `setlocale` " *
        "changes the C library's PROCESS locale, one per process and shared by every kernel instance, so the flag " *
        "that it was called once is process state too. Its callers hold only an `IOSTREAM`, no engine; it holds no " *
        "per-caller behaviour. Path to close: `init_locale()` at boot, as pl-ctype.c does.",
    "LogicKernel._QQ_LIVE" =>
        "the read data that are live, by the integer handle `'\$quasi_quotation'(Handle, Start, Length)` carries " *
        "(src/pl-read.jl, QQREAD). WHAT SWI-PROLOG 10.1.20 DOES: it keeps NO table and no process-wide state: `read_data rd` " *
        "is a local variable on the C stack of the reading thread (pl-read.c:7092, read_term_from_stream), and get_quasi_quotation " *
        "(pl-read.c:3350-3353) puts the POINTER to that frame into the term (`PL_POINTER, _PL_rd`); `\$qq_open` " *
        "(pl-read.c:2454-2459) reads it back and tests `magic`. The state is per read and per thread, valid while the " *
        "read runs. WHY THE KERNEL HAS A TABLE (a fact about OUR representation, not about swipl): a Julia term cannot " *
        "hold a pointer to a garbage-collected object (the GC frees an object nothing references, and the term types carry no " *
        "reference field), so the handle is an integer and this table maps it back. The table is process-wide only " *
        "because an integer must name the read across engines: a handle on a second thread is made under `_QQ_LOCK` " *
        "with an id no other read has, so a second thread reaches another thread's read only by forging an integer, as " *
        "upstream's pointer could be forged; the entry exists only while its read runs (`_qq_unregister!`), so the GC " *
        "has nothing to collect that a handle still names. It could sit with the engine (`PL_local_data`) instead if " *
        "the handle carried the engine; the risk of that move is a handle used from another engine, which upstream " *
        "reads as a wild pointer and the kernel answers existence_error.",
    "LogicKernel._QQ_LOCK" =>
        "guards `_QQ_LIVE` and `_QQ_NEXT` (src/pl-read.jl, QQREAD). Upstream has no such lock because it has no such " *
        "table (the read data are on the reading thread's C stack, pl-read.c:7092); here reads of different engines on " *
        "different threads register and end handles in the one table, so the table needs a lock. The lock carries no state.",
    "LogicKernel._QQ_NEXT" =>
        "the last handle `_qq_register!` made (src/pl-read.jl, QQREAD): a monotonic id source. Upstream's id is the " *
        "address of the read data on the C stack, unique among live reads by construction; an integer id must be made " *
        "unique across the read data of every engine, since the table `_QQ_LIVE` is shared; same kind as " *
        "`_KERNEL_VAR_COUNTER`. A counter carries no behaviour between callers.",
    "LogicKernel.SETLOCALE_LOCK" =>
        "held while `_fill_locale_setlocale!` (src/os/pl-locale.jl) changes the process's LC_NUMERIC and sets it back " *
        "(pl-locale.c, the branch without `newlocale`): the locale is the process's, so is the lock. It carries no state.",
    "LogicKernel._PAUSE_CLOCK" =>
        "the one clock thread of the process that ends the waits of sleep/1 (src/os/pl-os.jl, S13SLEEP): upstream's clock is the " *
        "kernel of the system, one for every engine too. It holds a time and a condition per sleeper, no behaviour; `pid` makes a " *
        "forked child, or a process that loads an image, start its own.",
    "LogicKernel._EXIT_THREADS" =>
        "the databases whose threads Julia's exit ends and waits for (src/pl-thread.jl, S13HALT2): the end of the process is one for " *
        "every database, and so is the hook. It holds weak references and whether the hook is there, no behaviour; empty in an image.",
    "LogicKernel._EXIT_THREADS_LOCK" => "guards `_EXIT_THREADS`. It carries no state.",
    "LogicKernel._std_fds_moved" =>
        "which of the descriptors 0, 1 and 2 `set_system_IO/3` has moved (src/os/pl-file.jl, S13FDMOVE; pl-file.c dup2): the descriptors " *
        "are the process's, so is the mark. Julia's own standard streams hold duplicates of them and do not follow. Three bits, 0 in an image.",
    "LogicKernel._PAUSE_CLOCK_LOCK" => "guards `_PAUSE_CLOCK` while the first sleep makes the clock. It carries no state.",
    "LogicKernel.win_processes" =>
        "process.c's process-wide list `processes` of the Windows arm (packages/clib/process-win.jl): the children " *
        "that have a handle, whichever engine started them; empty on another system.",
    "LogicKernel._WIN_PROCESSES_LOCK" => "guards `win_processes`, upstream's `process_lock` critical section. It carries no state.",
    "LogicKernel.rootJob" =>
        "process.c's static `rootJob` (packages/clib/process-win.jl): the job object the children of this process " *
        "join, made once by `win_init`; NULL on another system.",
    "LogicKernel._sp_encoding" =>
        "pl-fli.c's process-wide `sp_encoding` (src/pl-fli.jl), in neither `LD` nor `GD` upstream: the encoding of " *
        "the SICStus-compatible `PL_cvt_*` functions, written by `PL_cvt_set_encoding` alone; the test that " *
        "writes it restores the value.",
    "LogicKernel.SN_NULL" =>
        "utilities.c's NULL buffer of the stemmers (packages/nlp/snowball_runtime.jl): compared by identity " *
        "and never written (`slice_to`/`assign_to` take a new buffer instead of resizing it), so it " *
        "carries no state between callers.",
    # A SUBMODULE: its `const` state is allowed as a whole, a non-`const` binding in it is not (`_lint_scan!`)
    "LogicKernel.XPCE" =>
        "xpce (packages/xpce): the C program's static variables, one process-wide set as upstream. An xpce is " *
        "started once in a process and serves every engine of it; its objects, classes and names are the C globals " *
        "of the same names (packages/xpce/CONVENTION.md section 6), each file's statics one record `S_<file>`. No " *
        "kernel function reads them: xpce is reached by the predicates of library(pce) only.",
    Iterators.flatten(LINT_GROUPS)...
)

"""Directories, relative to the repository, whose never-written `const` tables are allowed."""
const LINT_TABLE_DIRS = (
    "packages/nlp/stemmer", "packages/clib", "packages/ssl", "packages/libedit"
)

"""Directories, relative to the repository, searched for a write of such a table."""
const LINT_WRITER_DIRS = ("src", "packages", "ext")

# A binding at the start of a line: `const name =`, `global name =`, `name::T =`; one with `const` or `global` may be indented
# (in an `@static if`).
const _LINT_BINDING = r"^(?:[ \t]*(?:const|global)[ \t]+(?:(?:const|global)[ \t]+)?)?([A-Za-z_]\w*)[ \t]*(?:::[^=\n]+)?=(?!=)"m

const _LINT_DECLARED = r"^const[ \t]+([A-Za-z_]\w*)[ \t]*=[ \t]*(?:UInt8|SN_among)\["m

# `name[…] =` (one level of nested brackets), `name .=`, `bang!(name, …)`; `+=` and the like too.
const _LINT_WRITES = (
    r"([A-Za-z_]\w*)\[(?:[^\[\]\n]|\[[^\[\]\n]*\])*\][ \t]*(?:[-+*/|&^÷%⊻]|<<|>>)?=(?!=)",
    r"([A-Za-z_]\w*)[ \t]*\.(?:[-+*/|&^÷%⊻])?=(?!=)",
    r"[A-Za-z_]\w*!\(\s*([A-Za-z_]\w*)(?=\s*[,)])"
)

function _lint_julia_files(root::AbstractString, dirs)::Vector{String}
    files = String[]
    for d in dirs
        isdir(joinpath(root, d)) || continue
        for (at, _, names_) in walkdir(joinpath(root, d)), f in names_
            endswith(f, ".jl") && push!(files, joinpath(at, f))
        end
    end
    return files
end

"""
    lint_never_written(root; table_dirs, writer_dirs) -> Set{String}

The names of the tables declared under `table_dirs` that no file under `writer_dirs` writes.
"""
function lint_never_written(root::AbstractString; table_dirs=LINT_TABLE_DIRS,
    writer_dirs=LINT_WRITER_DIRS)::Set{String}
    tables = Set{String}()
    for f in _lint_julia_files(root, table_dirs),
        m in eachmatch(_LINT_DECLARED, read(f, String))

        push!(tables, String(m[1]))
    end
    for f in _lint_julia_files(root, writer_dirs)
        text = read(f, String)
        for re in _LINT_WRITES, m in eachmatch(re, text)
            delete!(tables, String(m[1]))
        end
    end
    return tables
end

"""
    lint_declared(root; dirs) -> Dict{String, Set{String}}

The files under `dirs` that declare each module-level name.
"""
function lint_declared(root::AbstractString; dirs=LINT_WRITER_DIRS)
    declared = Dict{String, Set{String}}()
    for f in _lint_julia_files(root, dirs), m in eachmatch(_LINT_BINDING, read(f, String))
        push!(get!(Set{String}, declared, String(m[1])), f)
    end
    return declared
end

"""
    _lint_count!(violations, groups, found, allowed, declared)

Compare each group's list with its count: the bindings of `found` (the state the scan saw) that are declared in a file of
the group's bindings and that no other row of `allowed` names. Both must be non-empty and equal.
"""
function _lint_count!(violations::Vector{String}, groups, found::Set{String},
    allowed::Dict{String, String}, declared::Dict{String, Set{String}})::Nothing
    files_of(qn) = get(declared, String(last(split(qn, '.'))), Set{String}())
    for (i, group) in enumerate(groups)
        own = String[first(p) for p in group]
        files = Set{String}()
        foreach(qn -> union!(files, files_of(qn)), own)
        elsewhere = setdiff(keys(allowed), own)
        counted = [q for q in found if !(q in elsewhere) && !isdisjoint(files_of(q), files)]
        if isempty(own) || isempty(counted) || length(counted) != length(own)
            unnamed = join(sort!(setdiff(counted, own)), " ")
            push!(
                violations,
                "group $i: $(length(counted)) binding(s) counted, $(length(own)) named; " *
                "not named: $(isempty(unnamed) ? "none" : unnamed)"
            )
        end
    end
    return nothing
end

"""
    _lint_frozen(v, depth = 0) -> Bool

True when `v` cannot change after construction: isbits, a `Symbol`/`String`/`Module`/`Type`, or an
immutable object all of whose defined fields are frozen. Depth-capped and conservative: an object
nested deeper than 64 levels is reported, not assumed safe.
"""
function _lint_frozen(v, depth::Int=0)::Bool
    depth > 64 && return false
    v isa Union{Module, Type, Symbol, String} && return true   # `ismutable` says true; they are not
    isbits(v) && return true
    ismutable(v) && return false
    for i in 1:nfields(v)
        isdefined(v, i) || continue        # an undefined field of an immutable stays undefined
        _lint_frozen(getfield(v, i), depth + 1) || return false
    end
    return true
end

# Julia's own `#…` bindings: closures/types the compiler names, and the `#N#val` temporary that a
# DOCSTRING on a constant leaves behind (`"doc" const X = 1` stores a copy of the value there —
# measured 2026-10-02, nine of them in src/pl-prims.jl). The temporary is exempt ONLY while its value is
# frozen: a documented mutable constant is still flagged, here and at the constant itself.
_lint_generated(n::Symbol, v)::Bool =
    startswith(String(n), "#") &&
    (
        v isa Function || v isa Type ||
        (occursin(r"^#\d+#val$", String(n)) && _lint_frozen(v))
    )

"""
    lint_globals(m::Module; allow = LINT_ALLOWLIST, tables = lint_never_written(repository),
                 groups = LINT_GROUPS, declared = lint_declared(repository))
        -> (; violations::Vector{String}, inspected::Int)

Every module-level binding of `m` and its submodules that is not `const` or whose value is not
frozen, minus the allowlist and the never-written `tables`. In a submodule the allowlist names only a
binding that is not `const` counts. `inspected` counts the bindings examined, so a caller can assert the
scan saw something — an empty violation list from a scan of nothing proves nothing. `groups` are rows of `allow` whose
count is compared with their list (`_lint_count!`); with another `allow` there are none unless they are given.
"""
function lint_globals(m::Module; allow=LINT_ALLOWLIST,
    tables::Set{String}=lint_never_written(dirname(@__DIR__)),
    groups=allow === LINT_ALLOWLIST ? LINT_GROUPS : (),
    declared::Dict{String, Set{String}}=if isempty(groups)
        Dict{String, Set{String}}()
    else
        lint_declared(dirname(@__DIR__))
    end)
    allowed = Dict{String, String}()
    for (k, why) in allow
        isempty(strip(why)) && error("lint_globals: allowlist entry `$k` has no reason")
        allowed[k] = why
    end
    found = Set{String}()
    violations = String[]
    inspected = _lint_scan!(violations, found, m, allowed, tables, Set{Module}())
    for k in sort!(collect(keys(allowed)))
        k in found || push!(violations, "$k: STALE allowlist entry — no such binding")
    end
    _lint_count!(violations, groups, found, allowed, declared)
    return (; violations, inspected)
end

# `found` takes the name of every binding that is state, allowed or not.
function _lint_scan!(out::Vector{String}, found::Set{String}, m::Module,
    allowed::Dict{String, String}, tables::Set{String}, seen::Set{Module},
    state_allowed::Bool=false)::Int
    m in seen && return 0
    push!(seen, m)
    inspected = 0
    for n in names(m; all=true, imported=false)
        n === Base.Docs.META && continue
        qn = string(nameof(m), ".", n)
        inspected += 1
        if !isdefined(m, n)
            push!(found, qn)
            haskey(allowed, qn) ||
                push!(out, "$qn: declared but never assigned — a mutable global slot")
            continue
        end
        v = getfield(m, n)
        if v isa Module
            v !== m && parentmodule(v) === m || continue
            haskey(allowed, qn) && push!(found, qn)
            state_ok = state_allowed || haskey(allowed, qn)
            inspected += _lint_scan!(out, found, v, allowed, tables, seen, state_ok)
            continue
        end
        _lint_generated(n, v) && continue
        n === Symbol("#__main_is_entrypoint__#") && v === true && continue
        # the copy a docstring on a constant leaves behind, of state that is allowed itself
        state_allowed && occursin(r"^#\d+#val$", String(n)) && continue
        isconst(m, n) && v isa Vector && String(n) in tables && continue
        bad = if !isconst(m, n)
            "non-const global (a $(typeof(v)))"
        elseif !state_allowed && !_lint_frozen(v)
            "mutable state at module level (a $(typeof(v)))"
        else
            nothing
        end
        bad === nothing && continue
        push!(found, qn)
        haskey(allowed, qn) || push!(out, "$qn: $bad")
    end
    return inspected
end

if abspath(PROGRAM_FILE) == @__FILE__
    using LogicKernel
    r = lint_globals(LogicKernel)
    println(
        "lint_globals: $(r.inspected) binding(s) inspected, $(length(r.violations)) violation(s)"
    )
    foreach(v -> println("  ", v), r.violations)
    exit(isempty(r.violations) && r.inspected > 0 ? 0 : 1)
end
