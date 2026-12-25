# tools/port_check.jl — LogicKernel MIRRORS swipl-devel, and every file says where it came from.
#
# THE RULE (user, 2026-10-02: "match the structure of swipl-devel, function names as-is, so it is
# easy to compare and track incrementally"; then "full mirror", originals in the nearest SWI area):
#
#   * A PORT lives at upstream's own path, `.jl` for the extension:
#         swipl-devel  src/pl-prims.c            → src/pl-prims.jl
#         swipl-devel  boot/tabling.pl           → boot/tabling.jl
#         swipl-devel  tests/core_lang/x.pl      → test/core_lang/x.jl   (Julia requires `test/`)
#         scryer-prolog src/lib/tabling.pl       → scryer-prolog/src/lib/tabling.jl
#     swipl-devel is FIRST priority; scryer-prolog is the second reference.
#     It opens with   # UPSTREAM: <repo> <path> @ <commit>   (one or more; the FIRST fixes the path)
#                     # CLASS: code | design
#                     # COPYRIGHT: <the upstream copyright line, verbatim>   (required for code)
#     or, when the upstream files carry no notice to copy, one line per cited upstream file instead:
#                     # UPSTREAM NOTICE: none in <path> (licence: <path in that repo> | the package's)
#     VERIFIED: the file named must carry no notice (NOTICE-FALSE), must be cited by the header
#     (NOTICE-UNKNOWN, no wildcard), every cited file needs its line (NOTICE-MISSING), a licence path must
#     exist (NOTICE-LICENCE-MISSING), and the form excludes `# COPYRIGHT:` (NOTICE-AND-COPYRIGHT).
#   * A ported FUNCTION — or, in a test file, a ported test unit (`@testset "<name>"`) — keeps
#     upstream's name (`!` appended when it mutates an argument), preceded by
#         # PORT: <upstream-basename> <name> [as <julia-name>]
#     `as` is ONLY for names Julia cannot spell (a Prolog `$name`, a clash with Base). Where multiset
#     semantics force a different behaviour:  # DIVERGES: <reason>  (after the PORT line)
#   * Code with no upstream counterpart opens with  # ORIGINAL: <why>  and lives in the nearest SWI
#     area: `src/` for source, `test/<SWI tests area>/` for its tests, `test/` root for package
#     infrastructure — never at a path that shadows an upstream file, never in `boot/`.
#     An ORIGINAL file that is a MIX of several upstream files (no single upstream path is its own) may
#     carry PORT markers when its header names those files, one line each (audit D-0609):
#         # UPSTREAM-PARTS: swipl-devel <path> @ <commit>
#     Each marker is then checked by name against one of those files like any port's; the path check
#     and CLASS-MISSING are skipped (an ORIGINAL header has no CLASS line; a junk `# CLASS:` is unread).
#     The copyright check is PER PART: a part that carries a copyright notice makes the file carry
#     `# COPYRIGHT:` lines (COPYRIGHT-ABSENT) and each line must occur in some part (COPYRIGHT-MISMATCH);
#     parts with no notice (libtai) need none. A parts line no PORT marker cites is PARTS-UNUSED.
#     `# UPSTREAM-PARTS:` with `# UPSTREAM:` is HEADER-BOTH.
#   * Directories exist only where swipl-devel has them: `src/<d>` for d in swipl-devel's src/
#     subdirectories, `test/<area>` for its tests/ areas.
#
# CHECKED — structure always; upstream EXISTENCE where a checkout is found (~/dev-zone/<repo>, or
# LOGICKERNEL_UPSTREAM_<REPO>); CI has none, so CI checks structure + inventory and every local
# suite run also checks existence:
#   header present and unambiguous · class · known repo · the file at its mirrored path · directories
#   that mirror swipl-devel (the snapshot below is itself verified against the checkout) · no PORT
#   marker in an ORIGINAL file without UPSTREAM-PARTS · each PORT names one of the file's upstream files and is followed by
#   a definition / @testset of exactly that name (found by PARSING) · every DIVERGES has a reason ·
#   commit exists · upstream file exists at it · each PORT name occurs in it, or its marker is
#   listed in NEW_AT_TARGET (a name NEW at the upstream target while the pin is older: printed as NEW-AT-TARGET; a row
#   the pin contradicts is NEW-AT-TARGET-STALE) · each COPYRIGHT line
#   occurs in it · every swipl-devel header cites THE PIN (tools/SWIPL_VERSION `commit:`; during a
#   sync the previous pin too, `sync-from:`) · under packages/<name>/ every swipl-devel header cites that package's recorded
#   commit (`<name>:` there), and a package with files has one · packages/ is scanned under the rules above, a file of
#   packages/<p>/ being read in that SUBMODULE of the upstream checkout at that commit · no ORIGINAL file shadows an upstream file · docs/port_inventory.md's generated
#   table equals the headers · its VM inventory's `declared` column equals the `# PORT: pl-vmi.c`
#   markers · (the kernel's own tree) the generated R2 status of docs/architecture.md (tools/r2_status.jl): the committed
#   snapshot docs/r2_upstream.tsv against tools/SWIPL_VERSION and, where a checkout has the pin, against its src/*.c; the
#   hand-edited docs/r2_owners.tsv (no stale/duplicate/bad line); the block against its generator.
# Markers are read from COMMENT TOKENS (Base.JuliaSyntax), so `# PORT:` inside a string — this
# tool's own test fixtures — is never mistaken for one.
#
#   julia --project=. tools/port_check.jl                    # check, exit 0/1
#   julia --project=. tools/port_check.jl --write-inventory  # regenerate the inventory table
# The suite runs it (test/test_port_check.jl), with a fixture proving every check can fail.

# Priority order: swipl-devel first. `swipl-bench` is swipl-devel's `bench/` SUBMODULE
# (github.com/SWI-Prolog/bench) — its own repository and commits, mounted at bench/ as upstream does.
const PORT_REPOS = ("swipl-devel", "swipl-bench", "scryer-prolog")
const _DEFAULT_CHECKOUT = Dict("swipl-bench" => joinpath("swipl-devel", "bench"))
const SCAN_ROOTS = ("src", "boot", "test", "bench", "packages", "scryer-prolog")
# swipl-devel's directory structure at bae881a24a3f — what `src/`, `test/` and `bench/` may contain.
# Verified against a live checkout on every local run (SNAPSHOT-STALE), so it cannot drift silently.
const SWI_SRC_DIRS = ("Unicode", "compat", "config", "libbf", "libtai", "minizip", "os",
    "test",
    "tools", "wasm")
const SWI_BENCH_DIRS = ("port", "programs")
const SWI_TEST_AREAS = ("GC", "attvar", "charset", "clp", "compile", "core_lang",
    "core_text", "db",
    "debug", "eclipse", "engines", "files", "foreign", "library", "rational", "save",
    "signals",
    "tabling", "thread", "thread_wait", "transaction", "unprotected", "xsb")
const RX_UPSTREAM = r"^#\s*UPSTREAM:\s*(\S+)\s+(\S+)\s+@\s+([0-9a-f]{7,40})\s*$"
const RX_CLASS = r"^#\s*CLASS:\s*(\S*)\s*$"
const RX_COPYRIGHT = r"^#\s*COPYRIGHT:\s*(.*?)\s*$"
const RX_NOTICE = r"^#\s*UPSTREAM NOTICE:\s*none in\s+(\S+)\s+\(licence:\s*(.+?)\s*\)\s*$"
# what makes `# UPSTREAM NOTICE: none in …` false: a copyright or licence statement anywhere in the file
const RX_UPSTREAM_HAS_NOTICE = r"copyright|SPDX-License-Identifier|\blicen[sc]e\b|\(c\)\s*\d{4}|©|public domain|all rights reserved"i
const RX_ORIGINAL = r"^#\s*ORIGINAL:\s*(.*?)\s*$"
const RX_UPSTREAM_PARTS = r"^#\s*UPSTREAM-PARTS:\s*(\S+)\s+(\S+)\s+@\s+([0-9a-f]{7,40})\s*$"
const RX_PORT = r"^#\s*PORT:\s*(\S+)\s+(\S+)(?:\s+as\s+(\S+))?\s*$"
const RX_PORT_ANY = r"^#\s*PORT:"
const RX_DIVERGES = r"^#\s*DIVERGES:\s*(.*?)\s*$"
# The generated R2 status (docs/architecture.md): its scanners and renderer live in tools/r2_status.jl.
Base.include(@__MODULE__, joinpath(@__DIR__, "r2_status.jl"))   # Base.include: warm.sh loads this file into a fresh Module(), which has no `include`

const RX_PACKAGE_PATH = r"^packages/([^/]+)/(.+)$"

const INVENTORY_BEGIN = "<!-- BEGIN GENERATED by tools/port_check.jl --write-inventory — do not hand-edit -->"
const INVENTORY_END = "<!-- END GENERATED -->"
const VM_INVENTORY_BEGIN = "<!-- BEGIN GENERATED VM inventory"
const VM_INVENTORY_END = "<!-- END GENERATED VM inventory -->"

struct UpstreamRef
    repo::String
    path::String
    commit::String
end

struct PortMarker
    line::Int
    upstream_base::String
    name::String
    jl_name::String
    diverges::Bool
    diverges_reason::String
end

"""
What `coverage_credits` needs of one function body. `stages`: for each top-level statement of the body, in order, up to
and including the first one that can return a non-failing value, the names of the functions it evaluates
unconditionally (a `&&`/`||` evaluates its left side only, an `if` its condition, a loop or `try` nothing).
`shell`: nothing but argument checks and a constant `return FTRUE`/`return FFALSE`.
"""
struct FnFacts
    stages::Vector{Vector{String}}
    shell::Bool
end

struct SourceFile
    rel::String                      # path relative to the package root
    upstreams::Vector{UpstreamRef}
    class::String
    copyright::Vector{String}
    original::Bool
    original_reason::String
    markers::Vector{PortMarker}
    parts::Vector{UpstreamRef}       # `# UPSTREAM-PARTS:` lines: the upstream files an ORIGINAL mix ports from
    registered::Vector{Tuple{String, Int, String}}   # `PL_extension("name", arity, fn, …)` calls: (name, arity, fn)
    notices::Vector{Tuple{String, String}}   # `# UPSTREAM NOTICE: none in <path> (licence: <l>)`: (path, l)
    bodied::Set{Int}                 # lines of the PORT markers a definition of the marker's Julia name follows (only in a file with registrations)
    fnfacts::Dict{String, Vector{FnFacts}}   # per function name, what the refusal / shell tests of `coverage_credits` read (only in a file with registrations or a NotPortedError)
end

"Default checkout for an upstream repo: `LOGICKERNEL_UPSTREAM_<REPO>` or `~/dev-zone/<repo>`."
function default_upstream_dirs()::Dict{String, String}
    d = Dict{String, String}()
    for r in PORT_REPOS
        env = "LOGICKERNEL_UPSTREAM_" * uppercase(replace(r, "-" => "_"))
        d[r] = get(ENV, env, joinpath(homedir(), "dev-zone", get(_DEFAULT_CHECKOUT, r, r)))
    end
    # swipl-bench IS swipl-devel's `bench/` submodule: with no LOGICKERNEL_UPSTREAM_SWIPL_BENCH, it follows
    # the swipl-devel checkout the caller named (2026-10-17: CI names only swipl-devel — its pin, submodules
    # checked out — and bench resolved to the runner's absent ~/dev-zone; `inventory` threw on it)
    if !haskey(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_BENCH") &&
        haskey(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL")
        d["swipl-bench"] = joinpath(d["swipl-devel"], "bench")
    end
    return d
end

"The package-relative path a port of `repo`/`path` must live at."
function expected_path(repo::AbstractString, path::AbstractString)::String
    p = replace(String(path), r"\.[A-Za-z0-9]+$" => "") * ".jl"
    if repo == first(PORT_REPOS)
        return startswith(p, "tests/") ? "test/" * p[7:end] : p
    end
    repo == "swipl-bench" && return "bench/" * p           # mounted where swipl-devel mounts it
    return string(repo, "/", p)
end

# A C file too large for one Julia file is ported over several kernel files (G1-GC: pl-gc.c, ~5800 lines of C). The parts
# are LISTED, not matched by a pattern, so a port with a wrong name is still a PATH-MISMATCH: key = "<repo> <upstream path>",
# value = the kernel files besides `expected_path` that may carry a `# UPSTREAM:` header naming it first. The headers,
# the PORT markers (verified at the pin) and the inventory rows work per kernel file, so nothing else changes.
const SPLIT_PORTS = Dict{String, Tuple{Vararg{String}}}(
    "swipl-devel src/pl-gc.c" => (
        "src/pl-gccompact.jl", "src/pl-gcdriver.jl", "src/pl-gcmark.jl",
        "src/pl-gcsweep.jl",
        "src/pl-gctrail.jl", "src/pl-gcwalk.jl"
    ),
    "swipl-devel src/defatom.c" => ("src/defatom-main.jl",),
    "swipl-devel src/os/pl-ctype.c" => ("src/os/pl-ctype-pred.jl",),
    "swipl-devel src/pl-main.c" => ("src/pl-main-win.jl",),
    # the branches of a Windows build, apart from the file every build has (S13WIN1)
    "swipl-devel src/pl-nt.c" => ("src/pl-nt-win.jl",),
    "swipl-devel src/pl-dde.c" => ("src/pl-dde-win.jl",),
    "swipl-devel src/os/pl-os.c" => ("src/os/windows/pl-os-win.jl",),
    "swipl-devel src/os/pl-stream.c" => ("src/os/windows/pl-stream-win.jl",),
    "swipl-devel src/os/windows/uxnt.c" => ("src/os/windows/uxnt-win.jl",),
    # packages/: a C file ported over several files, a header ported beside its C file (`_h`, `_types`), a glue file
    # named after the library it wraps, and nlp's libstemmer_c/ tree, which is flat here
    "swipl-devel packages/PDT/pdt_console.c" => ("packages/PDT/pdt_console_install.jl",),
    "swipl-devel packages/bdb/bdb4pl.h" => ("packages/bdb/bdb4pl_types.jl",),
    "swipl-devel packages/clib/md54pl.c" => ("packages/clib/md5.jl",),
    "swipl-devel packages/clib/sha4pl.c" => ("packages/clib/sha.jl",),
    "swipl-devel packages/clib/time.c" => ("packages/clib/time_types.jl",),
    "swipl-devel packages/jpl/src/main/c/jpl.c" => (
        "packages/jpl/jpl.jl",
        "packages/jpl/jpl_buffers.jl",
        "packages/jpl/jpl_convert.jl",
        "packages/jpl/jpl_fli.jl",
        "packages/jpl/jpl_func.jl",
        "packages/jpl/jpl_func2.jl",
        "packages/jpl/jpl_init.jl",
        "packages/jpl/jpl_install.jl",
        "packages/jpl/jpl_jvm.jl",
        "packages/jpl/jpl_natives.jl",
        "packages/jpl/jpl_pool.jl",
        "packages/jpl/jpl_refs.jl",
        "packages/jpl/jpl_types.jl",
        "packages/jpl/jpl_void.jl"
    ),
    "swipl-devel packages/ltx2htm/tex.c" => (
        "packages/ltx2htm/tex_build.jl",
        "packages/ltx2htm/tex_install.jl",
        "packages/ltx2htm/tex_parse.jl",
        "packages/ltx2htm/tex_read.jl",
        "packages/ltx2htm/tex_types.jl",
        "packages/ltx2htm/tex_write.jl"
    ),
    "swipl-devel packages/nlp/libstemmer_c/libstemmer/libstemmer_utf8.c" => (
        "packages/nlp/libstemmer.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/libstemmer/modules_utf8.h" => (
        "packages/nlp/stemmer/modules_utf8.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/runtime/api.c" => (
        "packages/nlp/snowball_runtime.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_danish.c" => (
        "packages/nlp/stemmer/stem_UTF_8_danish.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_dutch.c" => (
        "packages/nlp/stemmer/stem_UTF_8_dutch.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_english.c" => (
        "packages/nlp/stemmer/stem_UTF_8_english.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_finnish.c" => (
        "packages/nlp/stemmer/stem_UTF_8_finnish.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_french.c" => (
        "packages/nlp/stemmer/stem_UTF_8_french.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_german.c" => (
        "packages/nlp/stemmer/stem_UTF_8_german.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_hungarian.c" => (
        "packages/nlp/stemmer/stem_UTF_8_hungarian.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_italian.c" => (
        "packages/nlp/stemmer/stem_UTF_8_italian.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_norwegian.c" => (
        "packages/nlp/stemmer/stem_UTF_8_norwegian.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_porter.c" => (
        "packages/nlp/stemmer/stem_UTF_8_porter.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_portuguese.c" => (
        "packages/nlp/stemmer/stem_UTF_8_portuguese.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_romanian.c" => (
        "packages/nlp/stemmer/stem_UTF_8_romanian.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_russian.c" => (
        "packages/nlp/stemmer/stem_UTF_8_russian.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_spanish.c" => (
        "packages/nlp/stemmer/stem_UTF_8_spanish.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_swedish.c" => (
        "packages/nlp/stemmer/stem_UTF_8_swedish.jl",
    ),
    "swipl-devel packages/nlp/libstemmer_c/src_c/stem_UTF_8_turkish.c" => (
        "packages/nlp/stemmer/stem_UTF_8_turkish.jl",
    ),
    "swipl-devel packages/odbc/odbc.c" => (
        "packages/odbc/odbc_data.jl",
        "packages/odbc/odbc_exec.jl",
        "packages/odbc/odbc_install.jl"
    ),
    "swipl-devel packages/pcre/pcre4pl.c" => ("packages/pcre/pcre4pl_types.jl",),
    "swipl-devel packages/semweb/rdf_db.c" => (
        "packages/semweb/debug.jl",
        "packages/semweb/rdf_db_admin.jl",
        "packages/semweb/rdf_db_args.jl",
        "packages/semweb/rdf_db_collect.jl",
        "packages/semweb/rdf_db_cursor.jl",
        "packages/semweb/rdf_db_gc.jl",
        "packages/semweb/rdf_db_hash.jl",
        "packages/semweb/rdf_db_info.jl",
        "packages/semweb/rdf_db_install.jl",
        "packages/semweb/rdf_db_load.jl",
        "packages/semweb/rdf_db_query.jl",
        "packages/semweb/rdf_db_save.jl",
        "packages/semweb/rdf_db_search.jl"
    ),
    "swipl-devel packages/semweb/rdf_db.h" => ("packages/semweb/rdf_db_types.jl",),
    "swipl-devel packages/semweb/turtle.c" => ("packages/semweb/turtle_types.jl",),
    "swipl-devel packages/sgml/model.h" => ("packages/sgml/model_h.jl",),
    "swipl-devel packages/sgml/parser.h" => ("packages/sgml/parser_h.jl",),
    "swipl-devel packages/sgml/xmlns.h" => ("packages/sgml/xmlns_h.jl",),
    "swipl-devel packages/ssl/ssl4pl.c" => (
        "packages/ssl/ssl4pl_config.jl",
        "packages/ssl/ssl4pl_install.jl",
        "packages/ssl/ssl4pl_io.jl",
        "packages/ssl/ssl4pl_preds.jl"
    ),
    "swipl-devel packages/swipy/janus/hash.c" => ("packages/swipy/hash.jl",),
    "swipl-devel packages/swipy/janus/janus.c" => (
        "packages/swipy/janus.jl",
        "packages/swipy/janus_call.jl",
        "packages/swipy/janus_from_prolog.jl",
        "packages/swipy/janus_init.jl",
        "packages/swipy/janus_run.jl",
        "packages/swipy/janus_unify.jl"
    ),
    "swipl-devel packages/swipy/janus/mod_swipl.c" => (
        "packages/swipy/mod_swipl.jl",
        "packages/swipy/mod_swipl_module.jl"
    ),
    "swipl-devel packages/table/order.c" => ("packages/table/table_types.jl",),
    "swipl-devel packages/utf8proc/uniname.h" => ("packages/utf8proc/uniname_types.jl",),
    "swipl-devel packages/windows/plregtry.c" => ("packages/windows/plregtry_install.jl",)
)

"Whether kernel file `rel` may hold a port of `repo`/`path`: its mirrored path, or a listed part of a split port."
function port_path_ok(rel::AbstractString, repo::AbstractString, path::AbstractString)::Bool
    rel == expected_path(repo, path) && return true
    return rel in get(SPLIT_PORTS, string(repo, " ", path), ())
end

"""
The listed parts of split ports that name no kernel file under `root`, as `"<repo> <upstream path> -> <part>"`
(sorted). A listed part that names no kernel file would let a header claim a path that is not in the tree; NOT wired into
`port_check` until the first part exists in the tree (the table is ahead of the kernel files it names).
"""
function split_parts_dangling(root::AbstractString; table=SPLIT_PORTS)::Vector{String}
    dangling = String[]
    for key in sort!(collect(keys(table))), part in table[key]
        isfile(joinpath(root, part)) || push!(dangling, string(key, " -> ", part))
    end
    return dangling
end

# A marker for a name that is NEW at the upstream target (TAG1: af9e2e7e) while the pin stays older (18168e62): the file
# the header cites has no such name at the pin, so the name check cannot pass until the pin moves (D-1520 (1), the audit's
# ruling; no marker is edited, no check is skipped). The names are DECLARED, one row per (kernel file, marker name,
# upstream path), never matched by a pattern or by the name alone, so any other missing name is still
# UPSTREAM-NAME-MISSING. A row is NEW-AT-TARGET-STALE when the pin contradicts it: the name IS in the upstream file the
# header cites (the pin moved, or the row was wrong), or the file's header lines no longer name the row's upstream path.
# A row whose marker is not in the tree is INERT (no marker, nothing to exempt, nothing hidden): one table serves the
# branches that carry some markers and not others. `new_at` and `reason` are for the reader and the NEW-AT-TARGET line.
const NewAtTarget = @NamedTuple{
    file::String, name::String, upstream::String, new_at::String, reason::String
}
const _TAG1_NEW = "TAG1: new at the target, the pin stays older"
const NEW_AT_TARGET = NewAtTarget[
    (file="src/pl-incl.jl", name="VARIANT_BIT", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="TAGEX_MASK", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="KIND_MPQ", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="indKind", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="isMarkedOrIndHdr", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="hasTag", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="CELL_VAL_SHIFT", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="isPtrInt", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="consPtrInt", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="TAGEX_INDIRECT_MPQ", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/pl-incl.jl", name="TAGEX_PTRINT", upstream="src/pl-data.h",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    (file="src/os/pl-table.jl", name="htable_advance_kvs", upstream="src/os/pl-table.c",
        new_at="af9e2e7e", reason=_TAG1_NEW),
    # TAG1 C9b: the marker src/pl-hash.jl:68 is what port_check reads; the function has no caller in src (D-1046 (2)
    # dropped a manifest row for an unused function; here the marker is listed instead, audit D-1520 (ii))
    (file="src/pl-hash.jl", name="MurmurHashWide", upstream="src/pl-hash.c",
        new_at="af9e2e7e", reason=_TAG1_NEW * "; no caller in src"),
    # names of the target's code ported while the pin is older (S13EE's port_check repair)
    (file="src/pl-alloc.jl", name="alloc_lazy_zeroed", upstream="src/pl-alloc.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-alloc.jl", name="free_lazy_zeroed", upstream="src/pl-alloc.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-alloc.jl", name="idleLocalSweep", upstream="src/pl-atom.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-incl.jl", name="CL_SHARED_SLOTS", upstream="src/pl-incl.h",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-qlf.jl", name="CLAUSE_SHARED_SLOTS", upstream="src/pl-qlf.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-trace.jl", name="context_refs", upstream="src/pl-trace.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-trace.jl", name="save_context", upstream="src/pl-trace.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-trace.jl", name="restore_context", upstream="src/pl-trace.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="src/pl-trace.jl", name="writeContextFrameSafe", upstream="src/pl-trace.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="packages/ssl/ssl4pl.jl", name="ssl_switch_config",
        upstream="packages/ssl/ssl4pl.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older"),
    (file="packages/yaml/yaml4pl.jl", name="emit_event",
        upstream="packages/yaml/yaml4pl.c",
        new_at="af9e2e7e", reason="new at the target, the pin stays older")
]

"Upstream paths an ORIGINAL file at `rel` would shadow (swipl-devel)."
function shadowed_paths(rel::AbstractString)::Vector{String}
    stem = replace(String(rel), r"\.jl$" => "")
    startswith(stem, "test/") && return ["tests/" * stem[6:end] * ".pl"]
    return [stem * ext for ext in (".c", ".h", ".pl")]
end

# ── parsing: the definitions (and test units) a file makes, with their lines ─────────────────────
function _callname(x)::Union{String, Nothing}
    x isa Symbol && return String(x)
    x isa Expr || return nothing
    x.head in (:where, :(::)) && return _callname(x.args[1])
    if x.head === :call
        f = x.args[1]
        f isa Symbol && return String(f)
        if f isa Expr && f.head === :.
            q = f.args[end]
            return q isa QuoteNode ? String(q.value) : nothing
        end
        f isa Expr && f.head === :curly && return _callname(f.args[1])
    end
    return nothing
end

_is_def_lhs(x) =
    x isa Expr &&
    (x.head === :call || (x.head in (:where, :(::)) && _is_def_lhs(x.args[1])))
_is_testset(ex) = ex isa Expr && ex.head === :macrocall && ex.args[1] === Symbol("@testset")

"""
The name a `struct` / `const` / `@enum` defines: `S`, `S{T}`, `S{T} <: A`, `const X = …`,
`const X{T} = …`, `@enum E::UInt8 …`.
"""
function _typename(x)::Union{String, Nothing}
    x isa Symbol && return String(x)
    x isa Expr || return nothing
    x.head in (:curly, :<:, :(=), :(::)) && return _typename(x.args[1])
    return nothing
end

function _defname(ex)::Union{String, Nothing}
    ex isa Expr || return nothing
    ex.head === :function && return _callname(ex.args[1])
    ex.head === :macro && return _callname(ex.args[1])   # a ported C macro (`one_cycle`)
    ex.head === :(=) && _is_def_lhs(ex.args[1]) && return _callname(ex.args[1])
    # a ported struct or constant (`clause_index`, `MIN_SPEEDUP`) is a definition too
    ex.head === :struct && return _typename(ex.args[2])
    ex.head === :const && return _typename(ex.args[1])
    if ex.head === :macrocall && ex.args[1] === Symbol("@enum")    # a ported C enum (`hash_algo`)
        i = findfirst(a -> !(a isa LineNumberNode), ex.args[2:end])
        return i === nothing ? nothing : _typename(ex.args[i + 1])
    end
    if _is_testset(ex)                                  # a test unit: its name is its first string
        i = findfirst(a -> a isa String, ex.args)
        return i === nothing ? nothing : ex.args[i]
    end
    if ex.head === :macrocall                           # @inline function …, docstring + definition
        for a in ex.args
            n = _defname(a)
            n === nothing || return n
        end
    end
    return nothing
end

# A `@label NAME` inside a function is a definition too: the VM's run loop holds the bodies of
# pl-vmi.c's instructions and helpers as labels, as upstream compiles pl-vmi.c into PL_next_solution.
function _collect_labels!(out::Vector{Tuple{Int, String}}, ex, line::Int)
    ex isa Expr || return out
    if ex.head === :macrocall && ex.args[1] === Symbol("@label")
        i = findfirst(a -> a isa Symbol, ex.args[2:end])
        i === nothing || push!(out, (line, String(ex.args[i + 1])))
        return out
    end
    cur = line
    for a in ex.args
        a isa LineNumberNode ? (cur = a.line) : _collect_labels!(out, a, cur)
    end
    return out
end

function _collect_defs!(out::Vector{Tuple{Int, String}}, ex, line::Int)
    ex isa Expr || return out
    if ex.head in (:toplevel, :block)
        cur = line
        for a in ex.args
            a isa LineNumberNode ? (cur = a.line) : _collect_defs!(out, a, cur)
        end
        return out
    elseif ex.head === :module
        return _collect_defs!(out, ex.args[3], line)
    end
    n = _defname(ex)
    n === nothing || push!(out, (line, n))
    # the labels of a function's body (through a docstring or `@inline`; a test unit's nested
    # functions are reached through its own recursion below)
    n === nothing || _is_testset(ex) || _collect_labels!(out, ex, line)
    if _is_testset(ex) || (ex.head in (:for, :let, :if) || ex.head === :do)   # units nest
        for a in ex.args
            _collect_defs!(out, a, line)
        end
    end
    return out
end

"Function definitions and `@testset` units in `text`, as (line, name), in line order."
function definitions(
    text::AbstractString, filename::AbstractString
)::Vector{Tuple{Int, String}}
    defs = _collect_defs!(Tuple{Int, String}[], Meta.parseall(text; filename=filename), 0)
    return sort!(defs)
end

"Every COMMENT in `text`, as (line, stripped text) — strings and code are never mistaken for one."
function comment_lines(text::AbstractString)::Vector{Tuple{Int, String}}
    out = Tuple{Int, String}[]
    line, pos = 1, 1
    for t in Base.JuliaSyntax.tokenize(text)
        r = t.range
        Base.JuliaSyntax.kind(t) == Base.JuliaSyntax.K"Comment" || continue
        line += count(==(0x0a), codeunits(text)[pos:(first(r) - 1)])     # bytes, so 0x0a — not '\n'
        pos = first(r)
        push!(out, (line, strip(String(codeunits(text)[r]))))
    end
    return out
end

# ── registrations: which Julia function a predicate table entry names ───────────────────────────
const RX_KERNEL_REG = Regex(
    "PL_extension\\(\\s*$(_R2_RX_NAME)\\s*,\\s*(\\d+)\\s*,\\s*([A-Za-z_][A-Za-z0-9_!]*)"
)

"`(name, arity, function)` of every `PL_extension(\"name\", N, fn, …)` call in `text` (comments blanked first); `[]` when there is none."
function kernel_registrations(text::AbstractString)::Vector{Tuple{String, Int, String}}
    out = Tuple{String, Int, String}[]
    occursin("PL_extension(", text) || return out
    for m in eachmatch(RX_KERNEL_REG, r2_strip_jl(text))
        push!(out, (_r2_unescape(m[1]), parse(Int, m[2]), String(m[3])))
    end
    return out
end

"""
The lines of the PORT `markers` of `text` that a definition of the marker's Julia name (or that name with `!`) follows
before the next marker — the check `port_check` makes as MARKER-ORPHAN / DEF-MISMATCH, kept here as a set. A text that
does not parse has none.
"""
function marker_bodies(
    text::AbstractString, rel::AbstractString, markers::Vector{PortMarker}
)::Set{Int}
    out = Set{Int}()
    defs = try
        definitions(text, rel)
    catch
        return out
    end
    for (k, m) in enumerate(markers)
        nxt = findfirst(d -> d[1] > m.line, defs)
        stop = k < length(markers) ? markers[k + 1].line : typemax(Int)
        (nxt === nothing || defs[nxt][1] > stop) && continue
        defs[nxt][2] in (m.jl_name, m.jl_name * "!") && push!(out, m.line)
    end
    return out
end

# ── function bodies: refusal-only and constant-result shells ─────────────────────────────────────
"A `return` anywhere in `ex` (not in a nested function) of anything but `FFALSE`/`false`: a path that does not fail."
function _nonfail_return(ex)::Bool
    ex isa Expr || return false
    ex.head in (:function, :->) && return false
    if ex.head === :return
        v = isempty(ex.args) ? nothing : ex.args[1]
        return !(v === :FFALSE || v === false)
    end
    return any(_nonfail_return, ex.args)
end

"The names of the calls `ex` makes whatever the data: see `FnFacts`."
function _uncond_calls!(out::Vector{String}, ex)::Vector{String}
    ex isa Expr || return out
    h = ex.head
    if h === :call
        n = _callname(ex)
        n === nothing || push!(out, n)
        for a in ex.args[2:end]
            _uncond_calls!(out, a)
        end
    elseif h in (:&&, :||, :if, :elseif)
        _uncond_calls!(out, ex.args[1])
    elseif h in (:for, :while, :try, :function, :->, :let, :quote, :macrocall, :do)
        # nothing is certain to run
    else
        for a in ex.args
            _uncond_calls!(out, a)
        end
    end
    return out
end

"A pure argument check: symbols, literals, `===`, arithmetic and `PL_get_*`/`PL_is_*` calls over them."
function _argish(ex)::Bool
    ex isa Expr || return true
    if ex.head === :call
        n = _callname(ex)
        n === nothing && return false
        (
            n in ("===", "!==", "==", "!=", "+", "-", "!", "<", ">", "<=", ">=") ||
            startswith(n, "PL_get_") || startswith(n, "PL_is_") ||
            startswith(n, "PL_skip_list")
        ) ||
            return false
        return all(_argish, ex.args[2:end])
    elseif ex.head in (:tuple, :(::), :curly, :., :ref)
        return all(_argish, ex.args)
    elseif ex.head === :(=)       # a local (or a tuple of locals) only: a field or an element is a state change
        lhs = ex.args[1]
        lhs isa Symbol ||
            (lhs isa Expr && lhs.head === :tuple && all(x -> x isa Symbol, lhs.args)) ||
            return false
        return _argish(ex.args[2])
    elseif ex.head in (:&&, :||)
        return all(_argish, ex.args[1:(end - 1)]) &&
               (
            let r = ex.args[end]
                r isa Expr && r.head === :return &&
                (isempty(r.args) || r.args[1] === :FFALSE)
            end
        )
    end
    return false
end

_const_result(x) = x === :FTRUE || x === :FFALSE || x === true || x === false

function _is_shell(stmts::Vector{Any})::Bool
    isempty(stmts) && return false
    l = stmts[end]
    if l isa Expr && l.head === :return
        (length(l.args) == 1 && _const_result(l.args[1])) || return false
    else
        _const_result(l) || return false
    end
    return all(_argish, stmts[1:(end - 1)])
end

_body_stmts(body)::Vector{Any} =
    if body isa Expr && body.head === :block
        Any[a for a in body.args if !(a isa LineNumberNode)]
    else
        Any[body]
    end

function _fn_defs!(out::Vector{Tuple{String, Any}}, ex)
    ex isa Expr || return out
    if ex.head in (:toplevel, :block, :macrocall)
        for a in ex.args
            _fn_defs!(out, a)
        end
    elseif ex.head === :module
        _fn_defs!(out, ex.args[3])
    elseif ex.head === :function && length(ex.args) >= 2
        n = _callname(ex.args[1])
        n === nothing || push!(out, (n, ex.args[2]))
    elseif ex.head === :(=) && _is_def_lhs(ex.args[1])
        n = _callname(ex.args[1])
        n === nothing || push!(out, (n, ex.args[2]))
    end
    return out
end

"`FnFacts` of every function `text` defines, by name; a text that does not parse has none."
function fn_facts(text::AbstractString, rel::AbstractString)::Dict{String, Vector{FnFacts}}
    out = Dict{String, Vector{FnFacts}}()
    defs = try
        _fn_defs!(Tuple{String, Any}[], Meta.parseall(String(text); filename=rel))
    catch
        return out
    end
    for (n, body) in defs
        stmts = _body_stmts(body)
        stages = Vector{String}[]
        for s in stmts
            push!(stages, _uncond_calls!(String[], s))
            _nonfail_return(s) && break
        end
        push!(get!(out, n, FnFacts[]), FnFacts(stages, _is_shell(stmts)))
    end
    return out
end

# ── reading one source file's provenance ─────────────────────────────────────────────────────────
function read_source(root::String, rel::String, violations::Vector{String})::SourceFile
    text = read(joinpath(root, rel), String)
    ups = UpstreamRef[]
    class = ""
    copyright = String[]
    notices = Tuple{String, String}[]
    original = false
    original_reason = ""
    parts = UpstreamRef[]
    for l in eachline(IOBuffer(text))                # the header: leading comments/blank lines
        s = strip(l)
        isempty(s) && continue
        startswith(s, "#") || break
        if (m = match(RX_UPSTREAM, s)) !== nothing
            push!(ups, UpstreamRef(m[1], m[2], m[3]))
        elseif occursin(r"^#\s*UPSTREAM:", s)
            push!(
                violations,
                "MARKER-MALFORMED $rel: `$s` (want `# UPSTREAM: <repo> <path> @ <commit>`)"
            )
        elseif (m = match(RX_UPSTREAM_PARTS, s)) !== nothing
            push!(parts, UpstreamRef(m[1], m[2], m[3]))
        elseif occursin(r"^#\s*UPSTREAM-PARTS:", s)
            push!(
                violations,
                "MARKER-MALFORMED $rel: `$s` (want `# UPSTREAM-PARTS: <repo> <path> @ <commit>`)"
            )
        elseif (m = match(RX_CLASS, s)) !== nothing
            class = m[1]
        elseif (m = match(RX_COPYRIGHT, s)) !== nothing
            push!(copyright, m[1])
        elseif (m = match(RX_NOTICE, s)) !== nothing
            push!(notices, (m[1], m[2]))
        elseif occursin(r"^#\s*UPSTREAM NOTICE", s)
            push!(
                violations,
                "MARKER-MALFORMED $rel: `$s` (want `# UPSTREAM NOTICE: none in <path> (licence: <path>|the package's)`)"
            )
        elseif (m = match(RX_ORIGINAL, s)) !== nothing
            original = true
            original_reason = m[1]
        end
    end
    markers = PortMarker[]
    for (i, c) in comment_lines(text)
        if (m = match(RX_PORT, c)) !== nothing
            jl = m[3] === nothing ? m[2] : m[3]
            push!(markers, PortMarker(i, m[1], m[2], jl, false, ""))
        elseif occursin(RX_PORT_ANY, c)
            push!(
                violations,
                "MARKER-MALFORMED $rel:$i: `$c` (want `# PORT: <upstream-file> <name> [as <julia-name>]`)"
            )
        elseif (m = match(RX_DIVERGES, c)) !== nothing
            if isempty(markers)
                push!(violations, "DIVERGES-ORPHAN $rel:$i: no PORT marker above it")
            else
                p = markers[end]
                markers[end] = PortMarker(
                    p.line, p.upstream_base, p.name, p.jl_name, true, m[1]
                )
            end
        end
    end
    registered = kernel_registrations(text)
    bodied = isempty(registered) ? Set{Int}() : marker_bodies(text, rel, markers)
    facts = if !isempty(registered) || occursin("NotPortedError", text)
        fn_facts(text, rel)
    else
        Dict{String, Vector{FnFacts}}()
    end
    return SourceFile(
        rel, ups, class, copyright, original, original_reason, markers, parts, registered,
        notices, bodied, facts
    )
end

# ── upstream access (git, read-only) ─────────────────────────────────────────────────────────────
_git_has(dir, spec)::Bool = git_object(dir, spec) !== nothing          # tools/r2_status.jl
_git_show(dir, spec)::String = String(git_file(dir, spec))
"Directories of `path` at HEAD in the checkout `dir` (`path == \".\"` — its root)."
function _git_dirs(dir, path)::Vector{String}
    cmd = if path == "."
        `git -C $dir ls-tree -d --name-only HEAD`
    else
        `git -C $dir ls-tree -d --name-only HEAD $path/`
    end
    return sort!([
        basename(l) for l in eachline(IOBuffer(read(pipeline(cmd; stderr=devnull), String)))
    ])
end
_squash(s) = replace(strip(s), r"\s+" => " ")
_rx_escape(s) = replace(s, r"[\\^$.|?*+()\[\]{}]" => s"\\\0")
"`name` as a whole identifier (Prolog `\$name`s included) somewhere in `text`."
_word_in(name, text) =
    occursin(Regex("(?<![A-Za-z0-9_\$])" * _rx_escape(name) * "(?![A-Za-z0-9_])"), text)

"""
Where the upstream file of `u` is read, as `(dir, commit, path)`. A path `packages/<p>/…` of swipl-devel is a file of the
SUBMODULE packages/<p>, read at that package's own pin (`pins`, `read_package_pins`): what the header cites is held to the
pin by `package_pin_violations`. Without a pin for the package: the cited commit.
"""
function upstream_location(
    upstream_dirs::Dict{String, String}, pins::Dict{String, String}, u::UpstreamRef
)::Tuple{String, String, String}
    dir = get(upstream_dirs, u.repo, "")
    m = match(RX_PACKAGE_PATH, u.path)
    (u.repo == first(PORT_REPOS) && m !== nothing) || return (dir, u.commit, u.path)
    p = String(m[1])
    return (joinpath(dir, "packages", p), get(pins, p, u.commit), String(m[2]))
end

# ── the inventory table ──────────────────────────────────────────────────────────────────────────
function inventory_table(files::Vector{SourceFile})::String
    rows = String[]
    for f in files, u in f.upstreams
        mine = filter(m -> m.upstream_base == basename(u.path), f.markers)  # markers naming THIS file
        n, k = length(mine), count(m -> m.diverges, mine)
        push!(
            rows,
            "| $(u.repo) `$(u.path)` | $(f.class) | `$(u.commit)` | `$(f.rel)` | $n | $k |"
        )
    end
    sort!(rows)
    head = "| upstream file | class | upstream commit | kernel file | ported units | diverging |\n|---|---|---|---|---|---|"
    return join([head; rows], "\n")
end

function _inventory_section(text::String)::Union{String, Nothing}
    i = findfirst(INVENTORY_BEGIN, text)
    j = findfirst(INVENTORY_END, text)
    (i === nothing || j === nothing || last(i) > first(j)) && return nothing
    return strip(text[(last(i) + 1):(first(j) - 1)])
end

# The VM inventory's rows (`| `NAME` | line | operands | needed by | kernel |`) and the names whose
# `kernel` column says `declared`; `nothing` when the section is absent.
function _vm_inventory(
    text::String
)::Union{Nothing, @NamedTuple{rows::Int, declared::Set{String}, names::Set{String}}}
    i = findfirst(VM_INVENTORY_BEGIN, text)
    j = findfirst(VM_INVENTORY_END, text)
    (i === nothing || j === nothing || last(i) > first(j)) && return nothing
    rows, declared, names = 0, Set{String}(), Set{String}()
    for m in eachmatch(
        r"^\| `(\w+)` \| \d+ \|[^|]*\|[^|]*\|\s*(\S*)\s*\|$"m, text[last(i):first(j)]
    )
        rows += 1
        push!(names, m[1])
        m[2] == "declared" && push!(declared, m[1])
    end
    return (; rows, declared, names)
end

# The `kernel` column of the VM inventory is hand-kept; it went stale once (V1 L1 declared eight
# instructions and left their rows blank). It must name exactly the `# PORT: pl-vmi.c` markers of
# its rows — the `VMI()` instructions; pl-vmi.c's helpers and macros (`h_const`, `exit_continue`,
# `TRUST_CLAUSE`, …: labels in the run loop since V4a) are no rows of it.
function vm_inventory_violations(
    text::String, ported::Set{String}, inventory::String
)::Vector{String}
    vm = _vm_inventory(text)
    if vm === nothing
        isempty(ported) && return String[]
        return [
            "VM-INVENTORY-MISSING $inventory: $(length(ported)) pl-vmi.c port(s), no VM inventory section"
        ]
    end
    vm.rows == 0 && return [
        "VM-INVENTORY-MISSING $inventory: a VM inventory section with no instruction rows"
    ]
    ported = intersect(ported, vm.names)
    vm.declared == ported && return String[]
    unmarked = join(sort!(collect(setdiff(ported, vm.declared))), ", ")
    stale = join(sort!(collect(setdiff(vm.declared, ported))), ", ")
    return [
        "VM-INVENTORY-DRIFT $inventory: `declared` column ≠ `# PORT: pl-vmi.c` markers — ported, not declared: [$unmarked]; declared, not ported: [$stale]"
    ]
end

function _scan_files(root::String)::Vector{String}
    rels = String[]
    for r in SCAN_ROOTS
        isdir(joinpath(root, r)) || continue
        for (d, _, fs) in walkdir(joinpath(root, r)), f in fs
            endswith(f, ".jl") && push!(rels, relpath(joinpath(d, f), root))
        end
    end
    return sort!(rels)
end

function _check_dirs!(v::Vector{String}, root::String)
    for (top, allowed) in
        (("src", SWI_SRC_DIRS), ("test", SWI_TEST_AREAS), ("bench", SWI_BENCH_DIRS))
        isdir(joinpath(root, top)) || continue
        for (d, ds, _) in walkdir(joinpath(root, top)), sub in ds
            rel = relpath(joinpath(d, sub), root)
            parts = splitpath(rel)
            length(parts) == 2 && !(parts[2] in allowed) &&
                push!(
                    v,
                    "DIR-NOT-UPSTREAM $rel: swipl-devel has no $(top == "test" ? "tests" : top)/$(parts[2])"
                )
        end
    end
    bootdir = joinpath(root, "boot")
    if isdir(bootdir)
        for (d, ds, _) in walkdir(bootdir), sub in ds
            push!(
                v,
                "DIR-NOT-UPSTREAM $(relpath(joinpath(d, sub), root)): swipl-devel's boot/ is flat"
            )
        end
    end
end

# ── M1: LogicKernel's own code map, GENERATED (port_inventory.md row M1) ─────────────────────────
# `--write-inventory` writes three generated blocks and `port_check` holds each to its generator:
#   * the inventory table (above), now with a `diverging` column — from the headers and markers,
#     checked everywhere, CI included;
#   * COVERAGE (docs/port_inventory.md): per upstream file AT ITS RECORDED COMMIT, how many of its
#     functions carry a `# PORT:` marker, of how many, and how many of those diverge. Counting
#     upstream's functions needs the checkout, so this block is recomputed and compared only where
#     every checkout it names is found (as upstream existence is); without one it must still be
#     present and non-empty. Upstream drift (commits since) is NOT a block — it moves whenever the
#     checkout is pulled — and stays tools/upstream_drift.jl's report;
#   * the CODE GRAPH (docs/architecture.md): src/ in include order, an edge where a file uses a name
#     another file defines — checked everywhere.
# And the hand-kept "What is here now" table (docs/architecture.md, it drifted on 2026-10-03) is
# CHECKED: every src/ and bench/ file listed, every listed file present, each row's upstream column
# naming exactly its files' UPSTREAM headers. Every block goes through ONE extractor (`_section`)
# on both sides, and both sides must be non-empty.
const COVERAGE_BEGIN = "<!-- BEGIN GENERATED coverage by tools/port_check.jl --write-inventory — do not hand-edit -->"
const COVERAGE_END = "<!-- END GENERATED coverage -->"
const GRAPH_BEGIN = "<!-- BEGIN GENERATED code graph by tools/port_check.jl --write-inventory — do not hand-edit -->"
const GRAPH_END = "<!-- END GENERATED code graph -->"
const WHATS_HERE_HEADING = "## What is here now"

# ⚠️ The upstream function list is a HEURISTIC, by language: C — an identifier at column 0
# followed by `(` on a line not ending in `;` (SWI's style puts the return type on the line above),
# plus `PRED_IMPL("name", …)` and pl-vmi.c's `VMI(NAME, …)` instructions; Prolog — clause heads at column 0; Rust — `fn name`. Good enough to
# rank what is left; never a reason to claim something "is not upstream" — the exact word search
# above is the authority for that.
"""
For each of `lines` (C source), whether it STARTS inside a block comment. A small lexer that knows string and
character literals (`'"'` opens no string), `//` comments (a trailing backslash continues one) and `/* */`
comments, and carries its state across lines. Not `r2_strip_c`, which also strips trailing comments (that
changes the `;` test of `upstream_names`).
"""
function c_lines_in_comment(lines::AbstractVector{<:AbstractString})::Vector{Bool}
    out = fill(false, length(lines))
    block = false       # inside /* … */
    linec = false       # inside a // comment continued by a trailing backslash
    for (n, l) in enumerate(lines)
        out[n] = block
        cs = collect(l)
        i, len = 1, length(cs)
        if linec
            linec = len > 0 && cs[end] == '\\'
            continue
        end
        instr = '\0'    # the closing quote of a literal we are inside, else NUL
        while i <= len
            c = cs[i]
            if block
                if c == '*' && i < len && cs[i + 1] == '/'
                    block = false
                    i += 1
                end
            elseif instr != '\0'
                if c == '\\'
                    i += 1
                elseif c == instr
                    instr = '\0'
                end
            elseif c == '"' || c == '\''
                instr = c
            elseif c == '/' && i < len && cs[i + 1] == '*'
                block = true
                i += 1
            elseif c == '/' && i < len && cs[i + 1] == '/'
                linec = cs[end] == '\\'
                break
            end
            i += 1
        end
    end
    return out
end

"""
`(predicate name, arity, C name)` of every `PRED_IMPL("name", N, cname, …)` line of the C text `text` that is not
inside a block comment, in line order. The C name is what the kernel's `# PORT:` marker may carry
(`# PORT: pl-file.c dalias_stream` for `PRED_IMPL("\$alias_stream", 2, dalias_stream, 0)`).
"""
function pred_impls(text::AbstractString)::Vector{Tuple{String, Int, String}}
    out = Tuple{String, Int, String}[]
    lines = split(String(text), '\n')
    skip = c_lines_in_comment(lines)
    for (n, l) in enumerate(lines)
        skip[n] && continue
        m = match(r"^PRED_IMPL\(\s*\"([^\"]+)\"\s*,\s*(\d+)\s*,\s*(\w+)\s*,", l)
        m === nothing || push!(out, (String(m[1]), parse(Int, m[2]), String(m[3])))
    end
    return out
end

"Function/predicate names defined in an upstream source text (heuristic, see the header)."
function upstream_names(path::AbstractString, text::AbstractString)::Vector{String}
    names = String[]
    if occursin(r"\.(c|h)$", path)
        lines = split(String(text), '\n')
        incomment = c_lines_in_comment(lines)
        for (ln, l) in enumerate(lines)
            incomment[ln] && continue                       # prose inside a block comment, not a definition
            m = match(r"^([A-Za-z_]\w*)\s*\(", l)
            m !== nothing && !endswith(rstrip(l), ";") && !startswith(l, "PRED_IMPL") &&
                !startswith(l, "VMI(") && push!(names, m[1])
            m = match(r"^VMI\((\w+)\s*,", l)                   # pl-vmi.c: an instruction
            m === nothing || push!(names, m[1])
            m = match(r"^PRED_IMPL\(\"([^\"]+)\"", l)
            m === nothing || push!(names, m[1])
        end
    elseif endswith(path, ".pl")
        for l in eachline(IOBuffer(text))
            m = match(r"^'?(\$?[a-z][A-Za-z0-9_]*)'?\s*(\(|:-|-->|\.)", l)
            m === nothing || push!(names, m[1])
        end
    elseif endswith(path, ".rs")
        for m in eachmatch(r"\bfn\s+([A-Za-z_]\w*)", text)
            push!(names, m[1])
        end
    end
    return sort!(unique!(names))
end

"The content between `b` and `e` in `text`, stripped; `nothing` when either is missing or misordered."
function _section(text::AbstractString, b::AbstractString, e::AbstractString)
    i = findfirst(b, text)
    j = findfirst(e, text)
    (i === nothing || j === nothing || last(i) > first(j)) && return nothing
    return String(strip(text[(last(i) + 1):(first(j) - 1)]))
end

"`gen` as `write_inventory` writes it between `b` and `e` — read back through `_section`."
_wrapped(gen::AbstractString, b, e) = _section(string(b, "\n", gen, "\n", e), b, e)

"""
The functions of the kernel that refuse: a function whose body, on every path that does not fail, raises `NotPortedError` or
calls a function that does (`_qlf_refused`, a `throw(NotPortedError…)` after the argument checks). The least
fixpoint over the `FnFacts` of all `files`; a name counts as refusing when ANY of its definitions does (a doubt is not credited).
"""
function refusing_functions(files::Vector{SourceFile})::Set{String}
    ref = Set{String}(["NotPortedError"])
    changed = true
    while changed
        changed = false
        for f in files, (n, fs) in f.fnfacts
            n in ref && continue
            if any(x -> any(st -> any(in(ref), st), x.stages), fs)
                push!(ref, n)
                changed = true
            end
        end
    end
    return ref
end

"""
One `coverage_credits` row: an upstream file (repo, path, commit), the names `upstream_names` finds in it at that commit
(`names`), the ones a kernel marker ports (`ported`: name => some marker diverges) and the kernel files that name it.
"""
struct CoverageRow
    repo::String
    path::String
    commit::String
    names::Set{String}
    ported::Dict{String, Bool}
    kfiles::Vector{String}
end

"""
The coverage credit per upstream file (repo, path, commit): which of its `upstream_names` a `# PORT:` marker ports. `nothing`
when a checkout it needs is missing. A marker credits its own name when that is a listed name. A marker that names the C
function of a `PRED_IMPL("pred", N, cname, …)` line (`# PORT: pl-file.c dalias_stream`) credits `pred` when, for EVERY arity
`pred` has in that file, a marker of that C name has a definition of its Julia name following it, the kernel registers
`pred`/N to that Julia function (`PL_extension`), and the body is neither refusal-only (`refusing_functions`) nor a
constant-result shell in a file whose registered predicates refuse. A body this cannot classify as real work is not credited.
"""
function coverage_credits(
    files::Vector{SourceFile}, upstream_dirs::Dict{String, String};
    pins::Dict{String, String}=Dict{String, String}()
)::Union{Nothing, Vector{CoverageRow}}
    groups = Dict{Tuple{String, String, String}, Vector{SourceFile}}()
    for f in files, u in f.upstreams
        push!(get!(groups, (u.repo, u.path, u.commit), SourceFile[]), f)
    end
    refusing = refusing_functions(files)
    refusal_files = Set(f.rel for f in files if any(r -> r[3] in refusing, f.registered))
    rows = CoverageRow[]
    for key in sort!(collect(keys(groups)))
        repo, path, commit = key
        dir, at, inside = upstream_location(
            upstream_dirs, pins, UpstreamRef(repo, path, commit)
        )
        ispath(joinpath(dir, ".git")) || return nothing
        _git_has(dir, at * ":" * inside) || return nothing
        text = _git_show(dir, at * ":" * inside)
        un = Set(upstream_names(path, text))
        impls = endswith(path, ".c") ? pred_impls(text) : Tuple{String, Int, String}[]
        ported = Dict{String, Bool}()                     # function => some marker diverges
        covered = Dict{Tuple{String, Int}, Bool}()        # (predicate, arity) => credited, some marker diverges
        for f in groups[key], m in f.markers
            m.upstream_base == basename(path) || continue
            if m.name in un
                ported[m.name] = get(ported, m.name, false) || m.diverges
            end
            for (pn, ar, cn) in impls
                cn == m.name && pn in un || continue
                m.line in f.bodied || continue
                any(
                    r ->
                        r[1] == _r2_unescape(pn) && r[2] == ar &&
                        (
                            r[3] == m.jl_name || r[3] * "!" == m.jl_name ||
                            r[3] == m.jl_name * "!"
                        ),
                    f.registered
                ) || continue
                fs = get(f.fnfacts, m.jl_name, get(f.fnfacts, m.jl_name * "!", FnFacts[]))
                isempty(fs) && continue
                any(x -> any(st -> any(in(refusing), st), x.stages), fs) && continue
                # a constant-result shell BESIDE refusals (pl-qlf.jl, pl-zip.jl register predicates that all refuse) is
                # a stub of the refused subsystem, not a port; one in a file with none (`always fails`) is credited
                f.rel in refusal_files && any(x -> x.shell, fs) && continue
                covered[(pn, ar)] = get(covered, (pn, ar), false) || m.diverges
            end
        end
        for pn in unique!([r[1] for r in impls])
            arities = [r[2] for r in impls if r[1] == pn]
            all(a -> haskey(covered, (pn, a)), arities) || continue
            ported[pn] = get(ported, pn, false) || any(a -> covered[(pn, a)], arities)
        end
        push!(
            rows,
            CoverageRow(
                repo, path, commit, un, ported, sort!(unique!([f.rel for f in groups[key]]))
            )
        )
    end
    return rows
end

"""
The coverage table: one row per upstream file (repo, path, recorded commit) — its functions with a
`# PORT:` marker in any kernel file (`coverage_credits`), of how many (`upstream_names` at that commit), how many of
those diverge — and a total. `nothing` when a checkout it needs is missing.
"""
function coverage_table(
    files::Vector{SourceFile}, upstream_dirs::Dict{String, String};
    pins::Dict{String, String}=Dict{String, String}()
)::Union{Nothing, String}
    crows = coverage_credits(files, upstream_dirs; pins=pins)
    crows === nothing && return nothing
    rows = String[]
    tn, tm, tk = 0, 0, 0
    for r in crows
        n, m, k = length(r.ported), length(r.names), count(values(r.ported))
        push!(
            rows,
            "| $(r.repo) `$(r.path)` | `$(r.commit)` | $n | $m | $k | $(join(r.kfiles, ", ")) |"
        )
        tn, tm, tk = tn + n, tm + m, tk + k
    end
    isempty(rows) && return ""
    head = "| upstream file | upstream commit | functions ported | of | diverging | kernel file(s) |\n|---|---|---|---|---|---|"
    return join([head; rows; "| **total** | | **$tn** | **$tm** | **$tk** | |"], "\n")
end

"The files `src/LogicKernel.jl` includes, in order."
_include_order(root::AbstractString)::Vector{String} =
    if isfile(joinpath(root, "src", "LogicKernel.jl"))
        [
            String(m[1]) for m in eachmatch(
                r"^include\(\"([^\"]+)\"\)"m,
                read(joinpath(root, "src", "LogicKernel.jl"), String)
            )
        ]
    else
        String[]
    end

"Every identifier token of `text` (code only: comments and strings are other tokens)."
function _identifiers(text::AbstractString)::Set{String}
    out = Set{String}()
    for t in Base.JuliaSyntax.tokenize(text)
        Base.JuliaSyntax.kind(t) == Base.JuliaSyntax.K"Identifier" || continue
        push!(out, String(codeunits(text)[t.range]))
    end
    return out
end

"""
The code graph of src/ as mermaid: the included files in include order, and an edge `a --> b`
wherever `a` uses (as an identifier) a name `b` defines at top level. `""` when nothing is included.
"""
function code_graph(root::AbstractString)::String
    order = _include_order(root)
    isempty(order) && return ""
    texts = Dict(f => read(joinpath(root, "src", f), String) for f in order)
    definers = Dict{String, Set{Int}}()
    for (i, f) in enumerate(order), (_, name) in definitions(texts[f], f)
        push!(get!(definers, name, Set{Int}()), i)
    end
    id(f) = replace(replace(f, r"\.jl$" => ""), r"[^A-Za-z0-9]" => "_")
    lines = ["```mermaid", "graph LR"]
    foreach(f -> push!(lines, "    $(id(f))[\"$f\"]"), order)
    edges = Set{Tuple{Int, Int}}()
    for (i, f) in enumerate(order), name in _identifiers(texts[f]),
        j in get(definers, name, Set{Int}())

        j == i || push!(edges, (i, j))
    end
    for (i, j) in sort!(collect(edges))
        push!(lines, "    $(id(order[i])) --> $(id(order[j]))")
    end
    push!(lines, "```")
    return join(lines, "\n")
end

"Backticked spans of `cell`, with one `{a,b,…}` group expanded."
function _cell_paths(cell::AbstractString)::Vector{String}
    out = String[]
    for m in eachmatch(r"`([^`]+)`", cell)
        p = String(m[1])
        b = match(r"^(.*)\{([^}]*)\}(.*)$", p)
        if b === nothing
            push!(out, p)
        else
            append!(out, [string(b[1], x, b[3]) for x in split(b[2], ",")])
        end
    end
    return out
end

_glob_match(pat::AbstractString, s::AbstractString) =
    occursin(Regex("^" * replace(_rx_escape(pat), "\\*" => "[^/]*") * "\$"), s)

"""
The hand-kept "What is here now" table of `arch` held to the headers: WHATS-HERE-EMPTY,
-MISSING (a src/ or bench/ file not listed), -UNKNOWN (a listed file that does not exist),
-UPSTREAM (a row's upstream column ≠ its files' UPSTREAM headers).
"""
function whats_here_violations(
    root::String, files::Vector{SourceFile}, arch::AbstractString
)::Vector{String}
    v = String[]
    text = read(joinpath(root, arch), String)
    i = findfirst("\n" * WHATS_HERE_HEADING * "\n", text)
    i === nothing && return ["WHATS-HERE-EMPTY $arch: no `$WHATS_HERE_HEADING` section"]
    rest = text[(last(i) + 1):end]
    j = findfirst(r"\n## ", rest)
    sec = j === nothing ? rest : rest[1:first(j)]
    byrel = Dict(f.rel => f for f in files)
    listed = Set{String}()
    nrows = 0
    for l in eachline(IOBuffer(sec))
        startswith(l, "| `") || continue
        nrows += 1
        a = findfirst(" | ", l)
        z = findlast(" | ", l)
        (a === nothing || z === nothing) && continue
        paths = _cell_paths(l[3:(first(a) - 1)])
        ups = String[]
        for p in paths
            push!(listed, p)
            f = get(byrel, p, nothing)
            f === nothing && !isfile(joinpath(root, p)) &&
                push!(v, "WHATS-HERE-UNKNOWN $arch: `$p` is listed but does not exist")
            f === nothing || append!(ups, [u.path for u in f.upstreams])
        end
        toks = filter(t -> occursin('/', t), _cell_paths(l[(last(z) + 1):end]))
        ok =
            all(u -> any(t -> _glob_match(t, u), toks), ups) &&
            all(t -> any(u -> _glob_match(t, u), ups), toks)
        ok || push!(
            v,
            "WHATS-HERE-UPSTREAM $arch: the row of $(join(paths, ", ")) names [$(join(toks, ", "))], the headers [$(join(unique(ups), ", "))]"
        )
    end
    nrows == 0 && push!(v, "WHATS-HERE-EMPTY $arch: no rows in `$WHATS_HERE_HEADING`")
    for f in files
        (startswith(f.rel, "src/") || startswith(f.rel, "bench/")) && !(f.rel in listed) &&
            push!(v, "WHATS-HERE-MISSING $arch: `$(f.rel)` is not listed")
    end
    return v
end

"A generated block of `doc` against its generator's output — DRIFT, or EMPTY on either side."
function _block_violations(
    code::String, doc::AbstractString, text::AbstractString, gen::AbstractString, b, e
)::Vector{String}
    have = _section(text, b, e)
    want = _wrapped(gen, b, e)
    have === nothing && return ["$code-MISSING $doc: no generated section ($b … $e)"]
    isempty(want) &&
        return ["$code-EMPTY generator: it produced nothing to check $doc against"]
    isempty(have) && return ["$code-EMPTY $doc: the generated section is empty"]
    have == want && return String[]
    return [
        "$code-DRIFT $doc: differs from its generator — run tools/port_check.jl --write-inventory"
    ]
end

"""
The R2 status guards: the snapshot (MISSING, EMPTY, PIN, DRIFT), the owners file (MISSING, BAD, DUP, STALE), a category with no
row at all (R2-STATUS-EMPTY: the scan found nothing, so a table of zeros would be generated and pass), and the block against its
generator (R2-STATUS-MISSING, -EMPTY, -DRIFT). Only the kernel's own tree is held to it (a fixture has no R2 data).
"""
function r2_status_violations(
    root::AbstractString, architecture::AbstractString
)::Vector{String}
    v = r2_upstream_violations(root)
    isfile(joinpath(root, R2_SNAPSHOT)) || return v
    isempty(r2_read_snapshot(read(joinpath(root, R2_SNAPSHOT), String))) && return v
    st = r2_state(root)
    if st.otext === nothing
        push!(v, "R2-OWNER-MISSING $R2_OWNERS: no owners file")
    else
        append!(v, r2_owner_violations(st.rows, st.otext))
    end
    gen = r2_render_rows(st.rows, st.files, st.preds, st.owners, st.pin, st.nup)
    for (cat, name) in R2_CATS
        any(r -> r.cat == cat, st.rows) || begin
            push!(v, "R2-STATUS-EMPTY generator: no $name row at all")
            gen = ""
        end
    end
    return append!(
        v,
        _block_violations(
            "R2-STATUS", architecture, read(joinpath(root, architecture), String), gen,
            R2_BEGIN, R2_END
        )
    )
end

# ── the packages' pins (audit D-1644 item 4) ─────────────────────────────────────────────────────
# A swipl-devel package is a git submodule: a header of a file under packages/<name>/ cites the PACKAGE's commit, the one
# the pin's tree records (`git ls-tree <commit> packages/`), which tools/SWIPL_VERSION writes as `<name>: <40 hex>`
# (the form `plunit:` has). This pass over the headers reads no checkout: a header is held to the recorded line, never to
# a submodule's HEAD. No `sync-from:` for a package commit
# (a sync names the previous pin of swipl-devel only); a header there that cites a swipl-devel file keeps that rule.
# A .jl file without any `UPSTREAM:` header line cites no commit and is not judged here.
const RX_PACKAGE_PIN = r"^([A-Za-z0-9_-]+):\s*([0-9a-f]{40})\s*$"
# The path may be a list ("packages/clib/socket.c, sockcommon.c"); its first word names the package.
const RX_PACKAGE_HEADER = r"^#\s*UPSTREAM(?:-PARTS)?:\s*(\S+)\s+(\S.*?)\s+@\s+([0-9a-f]{7,40})\s*$"

# Headers that cite another commit and whose upstream text at the pin DIFFERS, so the citation cannot be corrected
# without reading the port against the pin's text. Exactly (file, path, commit); printed, not violations; a row whose
# header no longer disagrees is PACKAGE-LISTED-STALE. Both are ahead of the pin's packages-clib 1bf95202fc6b
# (bool/int cleanup in the two files).
const PACKAGE_COMMIT_LISTED = (
    ("packages/clib/error.jl", "packages/clib/error.c", "ed3593ebb246"),
    ("packages/clib/files.jl", "packages/clib/files.c", "ed3593ebb246")
)

"The `<name>: <40 hex>` lines of the pin file at `root` (empty without the file); the caller looks up package names."
function read_package_pins(root::AbstractString)::Dict{String, String}
    pins = Dict{String, String}()
    f = joinpath(root, "tools", "SWIPL_VERSION")
    isfile(f) || return pins
    for l in eachline(f)
        m = match(RX_PACKAGE_PIN, l)
        m === nothing || (pins[String(m[1])] = String(m[2]))
    end
    return pins
end

"""
    package_pin_violations(root, pin, listed) -> (violations, hits)

Each directory of `root`/packages that holds a file has a recorded commit (PACKAGE-COMMIT-UNRECORDED), and each
swipl-devel header of a .jl file under packages/ cites the recorded commit of the package its path names, or for a path
outside packages/ the pin (PACKAGE-COMMIT-MISMATCH). `hits` are the `listed` rows met. Without a pin file: no rule.
"""
function package_pin_violations(
    root::AbstractString, pin::Union{Nothing, Tuple{String, String}}, listed
)::Tuple{Vector{String}, Vector{String}}
    v, hits = String[], String[]
    top = joinpath(root, "packages")
    (pin === nothing || !isdir(top)) && return (v, hits)
    pins = read_package_pins(root)
    used = Set{Tuple{String, String, String}}()
    for name in sort!(readdir(top))
        dir = joinpath(top, name)
        isdir(dir) || continue
        files = String[]
        for (d, _, fs) in walkdir(dir), f in fs
            push!(files, relpath(joinpath(d, f), root))
        end
        isempty(files) && continue
        haskey(pins, name) || push!(
            v,
            "PACKAGE-COMMIT-UNRECORDED packages/$name: tools/SWIPL_VERSION has no `$name: <40 hex>` line"
        )
        for rel in sort!(files)
            endswith(rel, ".jl") || continue
            for l in eachline(joinpath(root, rel))
                startswith(l, "#") || break
                occursin(r"^#\s*UPSTREAM(-PARTS)?:", l) || continue
                m = match(RX_PACKAGE_HEADER, l)
                if m === nothing
                    push!(v, "PACKAGE-HEADER-MALFORMED $rel: `$l`")
                    continue
                end
                repo, path, commit = String(m[1]), String(m[2]), String(m[3])
                repo == "swipl-devel" || continue
                pm = match(r"^packages/([^/\s]+)/", path)
                if pm === nothing
                    why = pin_violation(pin, UpstreamRef(repo, path, commit))
                    why === nothing || push!(v, "PACKAGE-COMMIT-MISMATCH $rel: $why")
                    continue
                end
                # an unrecorded package of this tree is reported once, above
                want = get(pins, String(pm[1]), "")
                isempty(want) && String(pm[1]) == name && continue
                !isempty(want) && startswith(want, commit) && continue
                row = (rel, path, commit)
                if row in listed
                    push!(used, row)
                    push!(hits, "PACKAGE-COMMIT-LISTED $rel: $path is cited @ $commit")
                else
                    at = isempty(want) ? "not recorded" : want[1:12]
                    push!(
                        v,
                        "PACKAGE-COMMIT-MISMATCH $rel: $path is cited @ $commit; the pin of packages/$(pm[1]) is $at"
                    )
                end
            end
        end
    end
    for row in listed
        row in used || push!(
            v,
            "PACKAGE-LISTED-STALE $(row[1]): no header cites $(row[2]) @ $(row[3]) against the pin — drop its PACKAGE_COMMIT_LISTED row"
        )
    end
    return (v, hits)
end

"""
    port_check(pkgroot; upstream_dirs = default_upstream_dirs(), inventory = "docs/port_inventory.md")
        -> (; violations, files, existence_checked)

`violations` are strings starting with a CODE (HEADER-MISSING, PATH-MISMATCH, DEF-MISMATCH, …) so a
test can assert exactly which checks fired. `existence_checked` lists the repos whose checkout was
found; ports into any other repo were checked for structure only. `package_listed` lists the headers under packages/
met in `package_rows` (`PACKAGE_COMMIT_LISTED` by default on the kernel's own tree, none on any other): no violations.
`new_at_target` lists the declared names
(`new_names`; `NEW_AT_TARGET` by default on the kernel's own tree, none on any other) whose marker is in the tree and
whose name was looked up and is missing at the pin: they are no violations.
"""
# THE L1 RULE (user, 2026-10-13): SWI's term layout replaces the binding store at step L1 (after R2),
# so until then new code reaches bindings only through `deRef`/`Trail!`/`Undo!` — no new DIRECT
# `ld.bindings` site. The count is a RATCHET: above the ceiling fails and names the sites; below it
# fails too, so the ceiling is lowered and a removed site cannot be silently re-added. Comments do not
# count. Both sides are non-empty: a tree with src/pl-inline.jl (where deRef/Trail!/Undo! live — the
# kernel's own, not a fixture) and no site found counts 0, which is below the ceiling and fails.
# LOWERED 5 → 0 (2026-10-23, L1f f3): the binding store is gone (`PL_local_data.bindings` deleted);
# every binding is a cell's word. The ceiling stays as the guard that none comes back.
const BINDINGS_DIRECT_MAX = 0

"The direct `ld.bindings` sites in the code (not the comments) of `src/`, as `file:line`."
function bindings_direct_sites(root::AbstractString)::Vector{String}
    sites = String[]
    srcdir = joinpath(root, "src")
    isdir(srcdir) || return sites
    for (dir, _, fs) in walkdir(srcdir), f in sort(fs)
        endswith(f, ".jl") || continue
        p = joinpath(dir, f)
        for (i, l) in enumerate(eachline(p))
            code = first(split(l, '#'; limit=2))
            occursin(r"\bld\.bindings\b", code) && push!(sites, "$(relpath(p, root)):$i")
        end
    end
    return sites
end

"The L1 ratchet's verdict for `sites` against the ceiling `maxn`: `nothing`, or the violation."
function bindings_verdict(sites::Vector{String}, maxn::Int)::Union{Nothing, String}
    n = length(sites)
    n > maxn &&
        return "BINDINGS-DIRECT src/: $n direct `ld.bindings` sites, the ceiling is $maxn (L1 rule: use deRef/Trail!/Undo!) — $(join(sites, ", "))"
    n < maxn &&
        return "BINDINGS-CEILING-STALE tools/port_check.jl: $n direct `ld.bindings` sites — lower BINDINGS_DIRECT_MAX from $maxn to $n"
    return nothing
end

# THE STAMP RATCHET (user, 2026-10-14, the L1 audit): the cell keys' stamp machinery (src/pl-global.jl
# `CELL_KEY_TAG`) is TRANSITIONAL — it exists only while a variable is an interface term named by a
# key — and is GONE by L1f. Its sites — code lines of src/ that name it — may only fall: above the
# ceiling fails and names them, below it fails until the ceiling is lowered. Once docs/
# port_inventory.md marks L1f DONE, any site fails. Comments do not count; the kernel's own tree only.
# RAISED 29 → 34 (user, 2026-10-15, L1b C5): the faithful slot words — every live cell variable a
# reference word (`_slot_store!`'s `_cell_pos`), read back through `gvars` (the cell's variable term,
# made once: building one allocates) — measured on nreverse/qsort, where 18–30% of slot reads were
# variables that would otherwise stay terms. BACK TO ≤ 29 BY L1d (unification over cells: the
# readers take words, and `gvars` goes).
# LOWERED 34 → 31 (2026-10-16, L1c sub-commit 6): `gvars` went — a cell's variable term is made on
# demand by the counted adapter `_cell_var` from its key; its three sites (the field, its allocation,
# its growth) left the count. Still above 29: L1d.
# RAISED 31 → 32 (2026-10-16, L1d step 1): the standard order on cells orders two UNBOUND cells by
# KEY (`ld.gkey`, pl-prims.jl `compare_primitives_cells`, DIVERGES (1)) — the term compare's order,
# so `==`, compare/3 and sort agree on either path; upstream orders them by address. The site goes
# when the variables' order follows the address, with the stamp (L1f). L1d's own readers (the
# walks, copy_term, the writer) are expected to LOWER the count again; measured at each step.
# LOWERED 32 → 31 (2026-10-22, F3B f3b-2a): that site is gone — two unbound cells are ordered by
# position (`SCALAR_TO_CMP(p1, p2)`) and `varName` names a cell by its position.
# LOWERED 31 → 0 (2026-10-23, L1f f3): the stamp machinery is deleted (the keyed variables, `gkey`, the
# CELL_* key constants and the stamp counter); docs/port_inventory.md marks L1f DONE, so STAMP-AT-L1F
# now fails on any stamp site.
const STAMP_SITES_MAX = 0

"The names of the stamp machinery; a code line of src/ naming one is a stamp site."
const STAMP_NAMES = r"\b(CELL_KEY_TAG|CELL_POS_MASK|CELL_STAMP_MASK|CELL_STAMP_BLOCK|_CELL_STAMP_COUNTER|stamp_next|stamp_end|gkey|gvars|_cell_pos|_reserveStamps!)(?![A-Za-z0-9_!])"

"The stamp sites in the code (not the comments) of `src/`, as `file:line`."
function stamp_sites(root::AbstractString)::Vector{String}
    sites = String[]
    srcdir = joinpath(root, "src")
    isdir(srcdir) || return sites
    for (dir, _, fs) in walkdir(srcdir), f in sort(fs)
        endswith(f, ".jl") || continue
        p = joinpath(dir, f)
        for (i, l) in enumerate(eachline(p))
            code = first(split(l, '#'; limit=2))
            occursin(STAMP_NAMES, code) && push!(sites, "$(relpath(p, root)):$i")
        end
    end
    return sites
end

"Whether `inventory` (docs/port_inventory.md's text) marks step L1f DONE."
l1f_done(inventory::AbstractString)::Bool =
    any(
        l -> occursin(r"\*\*L1f\*\*", l) && occursin("✅ **DONE", l), split(inventory, '\n')
    )

"The stamp ratchet's verdict for `sites` against the ceiling `maxn`: `nothing`, or the violation."
function stamp_verdict(sites::Vector{String}, maxn::Int, done::Bool)::Union{Nothing, String}
    n = length(sites)
    done && n > 0 &&
        return "STAMP-AT-L1F src/: L1f is DONE and $n stamp sites remain (user, 2026-10-14: zero at L1f) — $(join(sites, ", "))"
    n > maxn &&
        return "STAMP-SITES src/: $n stamp sites, the ceiling is $maxn (they may only fall) — $(join(sites, ", "))"
    n < maxn &&
        return "STAMP-CEILING-STALE tools/port_check.jl: $n stamp sites — lower STAMP_SITES_MAX from $maxn to $n"
    return nothing
end

function port_check(pkgroot::AbstractString;
    upstream_dirs::Dict{String, String}=default_upstream_dirs(),
    inventory::AbstractString="docs/port_inventory.md",
    architecture::AbstractString="docs/architecture.md",
    new_names::Union{Nothing, Vector{NewAtTarget}}=nothing,
    package_rows=nothing)
    root = abspath(pkgroot)
    v = String[]
    # the default rows are rows about the kernel's own tree: in any other tree each of them would be stale
    newrows = if new_names !== nothing
        new_names
    elseif isfile(joinpath(root, "src", "pl-inline.jl"))
        NEW_AT_TARGET
    else
        NewAtTarget[]
    end
    newhits = String[]
    pin = read_pin(root)                                 # the pinned upstream commit, if any
    # the default rows are rows about the kernel's own tree, as NEW_AT_TARGET's
    own_tree = isfile(joinpath(root, "src", "pl-inline.jl"))
    listed = something(package_rows, own_tree ? PACKAGE_COMMIT_LISTED : ())
    pkgv, pkghits = package_pin_violations(root, pin, listed)
    append!(v, pkgv)
    pins = read_package_pins(root)
    files = [read_source(root, rel, v) for rel in _scan_files(root)]
    # `.git` is a FILE in a submodule checkout (swipl-devel/bench), a directory otherwise.
    available = Set(r for (r, d) in upstream_dirs if ispath(joinpath(d, ".git")))
    _check_dirs!(v, root)
    if isfile(joinpath(root, "src", "pl-inline.jl"))   # the kernel's own tree (not a fixture)
        bv = bindings_verdict(bindings_direct_sites(root), BINDINGS_DIRECT_MAX)
        bv === nothing || push!(v, bv)
        invf = joinpath(root, inventory)
        sv = stamp_verdict(
            stamp_sites(root), STAMP_SITES_MAX, isfile(invf) && l1f_done(read(invf, String))
        )
        sv === nothing || push!(v, sv)
    end
    swi = first(PORT_REPOS)
    if swi in available
        live_src, live_tests = _git_dirs(upstream_dirs[swi], "src"),
        _git_dirs(upstream_dirs[swi], "tests")
        if !isempty(live_src) && (
            live_src != sort!(collect(SWI_SRC_DIRS)) ||
            live_tests != sort!(collect(SWI_TEST_AREAS))
        )
            push!(
                v,
                "SNAPSHOT-STALE tools/port_check.jl: SWI_SRC_DIRS/SWI_TEST_AREAS differ from $swi HEAD — update them"
            )
        end
    end
    # bench/ is a submodule: in swipl-devel it is a gitlink, so its directories come from the
    # submodule's own tree, not swipl-devel's.
    if "swipl-bench" in available
        live_bench = _git_dirs(upstream_dirs["swipl-bench"], ".")
        !isempty(live_bench) && live_bench != sort!(collect(SWI_BENCH_DIRS)) &&
            push!(
                v,
                "SNAPSHOT-STALE tools/port_check.jl: SWI_BENCH_DIRS differs from swipl-bench HEAD — update it"
            )
    end
    for f in files
        for (path, _) in f.notices
            any(u -> u.path == path, Iterators.flatten((f.upstreams, f.parts))) || push!(
                v,
                "NOTICE-UNKNOWN $(f.rel): `# UPSTREAM NOTICE` names `$path`, which the header does not cite"
            )
        end
        if f.original && !isempty(f.upstreams)
            push!(v, "HEADER-BOTH $(f.rel): both ORIGINAL and UPSTREAM")
        elseif !isempty(f.parts) && !isempty(f.upstreams)
            push!(v, "HEADER-BOTH $(f.rel): both UPSTREAM-PARTS and UPSTREAM")
        elseif !f.original && isempty(f.upstreams)
            push!(
                v,
                "HEADER-MISSING $(f.rel): needs `# UPSTREAM: …` or `# ORIGINAL: <why>` at the top"
            )
        end
        if f.original
            isempty(f.original_reason) && push!(v, "ORIGINAL-NO-REASON $(f.rel)")
            (startswith(f.rel, "boot/") || occursin(r"^src/pl-", f.rel)) &&
                push!(v, "ORIGINAL-PORT-NAME $(f.rel): that path is reserved for ports")
            # D-0609: an ORIGINAL file that is a mix of several upstream files names them in
            # `# UPSTREAM-PARTS:` lines; its markers are then checked against those files below
            isempty(f.markers) || !isempty(f.parts) ||
                push!(
                    v, "ORIGINAL-HAS-PORT $(f.rel): a ported unit belongs in its port file"
                )
            if swi in available
                for p in shadowed_paths(f.rel)
                    dir, at, inside = upstream_location(
                        upstream_dirs, pins, UpstreamRef(swi, p, "HEAD")
                    )
                    ispath(joinpath(dir, ".git")) &&
                        _git_has(dir, at * ":" * inside) &&
                        push!(
                            v,
                            "ORIGINAL-SHADOWS-UPSTREAM $(f.rel): swipl-devel has $p — port it or rename"
                        )
                end
            end
            isempty(f.parts) && continue
        end
        parts_file = f.original            # here an ORIGINAL file has UPSTREAM-PARTS
        ups = parts_file ? f.parts : f.upstreams
        isempty(ups) && continue
        parts_file || f.class in ("code", "design") ||
            push!(v, "CLASS-MISSING $(f.rel): `# CLASS: code` or `design`")
        !parts_file && f.class == "code" && isempty(f.copyright) && isempty(f.notices) &&
            push!(
                v,
                "COPYRIGHT-ABSENT $(f.rel): a code port must carry the upstream copyright line(s)"
            )
        if !isempty(f.notices)
            isempty(f.copyright) || push!(
                v,
                "NOTICE-AND-COPYRIGHT $(f.rel): `# UPSTREAM NOTICE` says there is no line to copy; drop it or the `# COPYRIGHT:` lines"
            )
            if !parts_file
                for u in ups
                    any(n -> n[1] == u.path, f.notices) || push!(
                        v,
                        "NOTICE-MISSING $(f.rel): no `# UPSTREAM NOTICE` line for $(u.path)"
                    )
                end
            end
        end
        for u in ups
            u.repo in PORT_REPOS || push!(
                v,
                "UNKNOWN-REPO $(f.rel): `$(u.repo)` (known: $(join(PORT_REPOS, ", ")))"
            )
        end
        want = expected_path(ups[1].repo, ups[1].path)
        parts_file || port_path_ok(f.rel, ups[1].repo, ups[1].path) ||
            push!(
                v,
                "PATH-MISMATCH $(f.rel): a port of $(ups[1].repo) $(ups[1].path) must live at $want"
            )
        defs = definitions(read(joinpath(root, f.rel), String), f.rel)
        bases = Set(basename(u.path) for u in ups)
        if parts_file
            # PARTS-UNUSED: a parts line no PORT marker of the file cites (a stale header after a rename)
            cited = Set(m.upstream_base for m in f.markers)
            for u in ups
                basename(u.path) in cited || push!(
                    v,
                    "PARTS-UNUSED $(f.rel): UPSTREAM-PARTS $(u.path) is cited by no PORT marker of the file"
                )
            end
        end
        part_texts = String[]              # a parts file: the squashed text of every part read below
        for (k, m) in enumerate(f.markers)
            m.upstream_base in bases ||
                push!(
                    v,
                    "MARKER-FILE-UNKNOWN $(f.rel):$(m.line): `$(m.upstream_base)` is not one of this file's UPSTREAM files"
                )
            m.diverges && isempty(m.diverges_reason) &&
                push!(v, "DIVERGES-NO-REASON $(f.rel):$(m.line)")
            nxt = findfirst(d -> d[1] > m.line, defs)
            stop = k < length(f.markers) ? f.markers[k + 1].line : typemax(Int)
            if nxt === nothing || defs[nxt][1] > stop
                push!(
                    v,
                    "MARKER-ORPHAN $(f.rel):$(m.line): no definition follows PORT $(m.name)"
                )
            elseif !(defs[nxt][2] == m.jl_name || defs[nxt][2] == m.jl_name * "!")
                push!(
                    v,
                    "DEF-MISMATCH $(f.rel):$(m.line): PORT $(m.name) is followed by `$(defs[nxt][2])`, want `$(m.jl_name)`"
                )
            end
        end
        for u in ups
            # a package's commit is not swipl-devel's: `package_pin_violations` judges it
            occursin(RX_PACKAGE_PATH, u.path) && continue
            why = pin_violation(pin, u)
            why === nothing || push!(v, "PIN-MISMATCH $(f.rel): $why")
        end
        for u in ups
            u.repo in available || continue
            dir, at, inside = upstream_location(upstream_dirs, pins, u)
            # an unchecked-out submodule is an empty directory, where `git -C` would answer for the superproject
            if !ispath(joinpath(dir, ".git"))
                push!(
                    v,
                    "PACKAGE-SUBMODULE-MISSING $(f.rel): $(u.repo) has no checkout of the submodule of $(u.path)"
                )
                continue
            end
            if !_git_has(dir, at * "^{commit}")
                push!(
                    v, "COMMIT-MISSING $(f.rel): $(u.repo) has no commit $at for $(u.path)"
                )
                continue
            end
            if !_git_has(dir, at * ":" * inside)
                push!(
                    v,
                    "UPSTREAM-FILE-MISSING $(f.rel): $(u.repo) $(u.path) does not exist at $(u.commit)"
                )
                continue
            end
            text = _git_show(dir, at * ":" * inside)
            parts_file && push!(part_texts, _squash(text))
            for (path, licence) in f.notices
                path == u.path || continue
                occursin(RX_UPSTREAM_HAS_NOTICE, text) && push!(
                    v,
                    "NOTICE-FALSE $(f.rel): $(u.path) @ $(u.commit) carries a notice; copy it in `# COPYRIGHT:` lines"
                )
                licence == "the package's" && continue
                ldir, lat, linside = upstream_location(
                    upstream_dirs, pins, UpstreamRef(u.repo, licence, u.commit)
                )
                ispath(joinpath(ldir, ".git")) &&
                _git_has(ldir, lat * ":" * linside) ||
                    push!(
                        v,
                        "NOTICE-LICENCE-MISSING $(f.rel): $(u.repo) has no `$licence` at $(u.commit)"
                    )
            end
            if !parts_file && u === ups[1]
                sq = _squash(text)
                # A GENERATED first file carries no copyright notice at all (swipl-devel's
                # src/pl-umap.c, written by src/Unicode/prolog_syntax_map.pl): its lines are
                # checked against the file's other upstreams — its generator — instead.
                if !occursin(r"copyright"i, text)
                    for u2 in ups[2:end]
                        dir2, at2, inside2 = upstream_location(upstream_dirs, pins, u2)
                        _git_has(dir2, at2 * ":" * inside2) &&
                            (sq *= _squash(_git_show(dir2, at2 * ":" * inside2)))
                    end
                end
                for c in f.copyright
                    occursin(_squash(c), sq) ||
                        push!(
                            v,
                            "COPYRIGHT-MISMATCH $(f.rel): `$c` is not in $(u.path) @ $(u.commit)"
                        )
                end
            end
            for m in f.markers
                m.upstream_base == basename(u.path) || continue
                i = findfirst(
                    row ->
                        row.file == f.rel && row.name == m.name && row.upstream == u.path,
                    newrows
                )
                if _word_in(m.name, text)
                    i === nothing ||
                        push!(
                            v,
                            "NEW-AT-TARGET-STALE $(f.rel):$(m.line): `$(m.name)` occurs in $(u.path) @ $(u.commit) — drop its NEW_AT_TARGET row"
                        )
                elseif i === nothing
                    push!(
                        v,
                        "UPSTREAM-NAME-MISSING $(f.rel):$(m.line): `$(m.name)` does not occur in $(u.path) @ $(u.commit)"
                    )
                else
                    e = newrows[i]
                    push!(
                        newhits,
                        "NEW-AT-TARGET $(f.rel):$(m.line): `$(m.name)` is not in $(u.path) @ $(u.commit) — NEW at $(e.new_at) ($(e.reason))"
                    )
                end
            end
        end
        if parts_file && !isempty(part_texts)
            # The copyright check of a parts file is per part (F2 of the PORTCHK review): a part that
            # carries a copyright notice makes the file carry `# COPYRIGHT:` lines, and each line must
            # occur in SOME part. Parts with no notice at all (libtai, public domain) need none.
            if isempty(f.copyright) && any(t -> occursin(r"copyright"i, t), part_texts)
                push!(
                    v,
                    "COPYRIGHT-ABSENT $(f.rel): a part carries a copyright notice, the file must carry the upstream copyright line(s)"
                )
            end
            for c in f.copyright
                sc = _squash(c)
                any(t -> occursin(sc, t), part_texts) ||
                    push!(
                        v,
                        "COPYRIGHT-MISMATCH $(f.rel): `$c` is in none of the UPSTREAM-PARTS files"
                    )
            end
        end
    end
    # the declared names against what the loop above read: the same `f.markers` (`read_source`) and the same upstream
    # list (`f.parts` for an ORIGINAL file, else `f.upstreams`). Needs no checkout. A row without its marker is inert.
    for e in newrows
        j = findfirst(f -> f.rel == e.file, files)
        marked =
            j !== nothing && any(
                m -> m.name == e.name && m.upstream_base == basename(e.upstream),
                files[j].markers
            )
        marked || continue
        if !any(
            u -> u.path == e.upstream,
            files[j].original ? files[j].parts : files[j].upstreams
        )
            push!(
                v,
                "NEW-AT-TARGET-STALE $(e.file): no upstream header line names $(e.upstream) (`$(e.name)`) — drop its NEW_AT_TARGET row"
            )
        end
    end
    inv = joinpath(root, inventory)
    if !isfile(inv)
        push!(v, "INVENTORY-MISSING $inventory")
    else
        have = _inventory_section(read(inv, String))
        if have === nothing
            push!(
                v,
                "INVENTORY-MISSING $inventory: no generated section ($INVENTORY_BEGIN … $INVENTORY_END)"
            )
        elseif have != inventory_table(files)
            push!(
                v,
                "INVENTORY-DRIFT $inventory: differs from the headers — run tools/port_check.jl --write-inventory"
            )
        end
        ported = Set(
            m.name for f in files for m in f.markers if m.upstream_base == "pl-vmi.c"
        )
        append!(v, vm_inventory_violations(read(inv, String), ported, inventory))
    end
    # M1: the coverage block (needs every checkout it names), the code graph, the "What is here
    # now" table
    coverage_checked = false
    if isfile(inv)
        invtext = read(inv, String)
        cov = coverage_table(files, upstream_dirs; pins=pins)
        if cov === nothing                  # no checkout: present and non-empty, not recomputed
            sec = _section(invtext, COVERAGE_BEGIN, COVERAGE_END)
            sec === nothing &&
                push!(
                    v,
                    "COVERAGE-MISSING $inventory: no generated section ($COVERAGE_BEGIN … $COVERAGE_END)"
                )
            sec !== nothing && isempty(sec) &&
                push!(v, "COVERAGE-EMPTY $inventory: the generated section is empty")
        else
            coverage_checked = true
            append!(
                v,
                _block_violations(
                    "COVERAGE", inventory, invtext, cov, COVERAGE_BEGIN, COVERAGE_END
                )
            )
        end
    end
    arch = joinpath(root, architecture)
    if !isfile(arch)
        push!(v, "ARCHITECTURE-MISSING $architecture")
    else
        append!(
            v,
            _block_violations(
                "CODE-GRAPH", architecture, read(arch, String), code_graph(root),
                GRAPH_BEGIN,
                GRAPH_END
            )
        )
        append!(v, whats_here_violations(root, files, architecture))
        isfile(joinpath(root, "src", "pl-inline.jl")) &&
            append!(v, r2_status_violations(root, architecture))
    end
    srcs = [f.rel for f in files if startswith(f.rel, "src/")]
    inv = joinpath(root, inventory)
    isfile(inv) &&
        append!(v, stale_marker_violations(root, srcs, plan_steps(read(inv, String))))
    return (;
        violations=v, files=files, existence_checked=sort!(collect(available)),
        coverage_checked=coverage_checked, markers=marker_counts(root, srcs),
        new_at_target=newhits, package_listed=pkghits
    )
end

# ── the pin (user, 2026-10-11) ───────────────────────────────────────────────────────────────────
# tools/SWIPL_VERSION names ONE swipl-devel commit: the oracle is a build of it, and every ported
# file's `# UPSTREAM: swipl-devel <path> @ <commit>` cites it — a header at another commit says
# "ported from source the oracle is not". DURING A SYNC the file also names the previous pin
# (`sync-from:`): a header may still cite that one until its file's upstream changes are ported.
# The sync's last commit removes the line, and every header is then at the pin. A package without
# the file (this tool's test fixtures) has no pin and no such rule.
const RX_PIN_COMMIT = r"^[0-9a-f]{40}$"

"The pin of the package at `root`: `(commit, sync_from)` — `sync_from` empty outside a sync — or `nothing`."
function read_pin(root::AbstractString)::Union{Nothing, Tuple{String, String}}
    f = joinpath(root, "tools", "SWIPL_VERSION")
    isfile(f) || return nothing
    commit, from = "", ""
    for l in eachline(f)
        startswith(l, "commit:") && (commit = String(strip(l[8:end])))
        startswith(l, "sync-from:") && (from = String(strip(l[11:end])))
    end
    occursin(RX_PIN_COMMIT, commit) ||
        error("$f: no `commit: <40 hex digits>` line — the pin names the upstream commit")
    isempty(from) || occursin(RX_PIN_COMMIT, from) ||
        error("$f: `sync-from:` is not a 40-digit commit")
    return (commit, from)
end

"Why the upstream reference `u` is not at the pin, or `nothing`: it is, or there is no pin, or `u` is no swipl-devel file."
function pin_violation(pin::Union{Nothing, Tuple{String, String}}, u::UpstreamRef)
    (pin === nothing || u.repo != "swipl-devel") && return nothing
    commit, from = pin
    length(u.commit) >= 7 || return "$(u.path) @ $(u.commit): a commit of at least 7 digits"
    startswith(commit, u.commit) && return nothing
    !isempty(from) && startswith(from, u.commit) && return nothing
    return "$(u.path) is cited @ $(u.commit); the pin (tools/SWIPL_VERSION) is $(commit[1:12])" *
           (
        isempty(from) ? "" : " — or $(from[1:12]), the previous pin, while the sync lasts"
    )
end

# ── markers that name a finished plan step (the divergence audit; user, 2026-10-06) ──────────────
# A `# DIVERGES` or `# NOT PORTED` comment naming a step of the plan (port_inventory's rows: `V5b`,
# `V9`, `R1`, …) WAITS for it — unless it writes the step as history, `since V5b`. A wait on a step
# the inventory marks DONE is stale: what it waited for has come, so the marker needs re-reading.
# The audit found four such in a sample of forty. A step is DONE when its own segment of the plan
# says `✅ DONE` or `✅ REACHED`: a row's first cell for a row step (`V8`), the text after a bold
# sub-step for a sub-step (`**V6b2** — ✅ DONE`). The first occurrence wins, so a later row that
# mentions a step cannot restate it. A row whose sub-steps are not all done (`V5`, with `V5c` open)
# says no DONE of its own. A DECIDED QUESTION counts as done too (user, 2026-10-06): its row in
# port_inventory's decided-questions table says `✅ DECIDED`, so a marker still "waiting for the
# user's Q-B" is stale. It waits for the step that implements the decision, and cites the decision
# as history, `since Q-B`.
const RX_PLAN_ROW = r"^\| \*\*([A-Z]\d+[a-z]?\d*|Q-[A-Z]+\d*)\*\*"
const RX_SUBSTEP_BOLD = r"\*\*([A-Z]\d+[a-z]\d*)\*\*"
const RX_ANY_STEP_BOLD = r"\*\*[A-Z]\d+[a-z]?\d*\*\*"
const RX_STEP_DONE = r"✅\s*\**(?:DONE|REACHED|DECIDED)"
# a marker's start — not a backticked mention of one in prose
const RX_MARKER_START = r"(?<!`)#\s*(?:DIVERGES|NOT PORTED)\b"
# a step named in a marker, unless written as history (`since V5b`)
const RX_STEP_WAIT = r"(?<![Ss]ince )\b([A-Z]\d+[a-z]?\d*|Q-[A-Z]+\d*)\b"

"The plan's steps and whether each is DONE, from port_inventory's plan rows (see above)."
function plan_steps(inventory_text::AbstractString)::Dict{String, Bool}
    status = Dict{String, Bool}()
    for row in eachline(IOBuffer(inventory_text))
        m = match(RX_PLAN_ROW, row)
        m === nothing && continue
        cells = split(row, '|')
        haskey(status, m[1]) || (status[m[1]] = occursin(RX_STEP_DONE, cells[2]))
        for b in eachmatch(RX_SUBSTEP_BOLD, row)
            haskey(status, b[1]) && continue
            seg = SubString(row, b.offset + ncodeunits(b.match))
            nxt = match(RX_ANY_STEP_BOLD, seg)
            nxt === nothing || (seg = SubString(seg, 1, prevind(seg, nxt.offset)))
            status[b[1]] = occursin(RX_STEP_DONE, first(seg, 200))
        end
    end
    return status
end

"""
    marker_blocks(text) -> [(line, block)]

The `# DIVERGES` and `# NOT PORTED` markers of a source file: each with its comment block — the
following comment lines, up to the next `# PORT:` — or, for a marker at the end of a code line, that
comment alone.
"""
function marker_blocks(text::AbstractString)::Vector{Tuple{Int, String}}
    lines = split(text, '\n')
    out = Tuple{Int, String}[]
    i = 1
    while i <= length(lines)
        m = match(RX_MARKER_START, lines[i])
        if m === nothing
            i += 1
            continue
        end
        if startswith(lstrip(lines[i]), "#")
            j = i
            while j < length(lines) && startswith(lstrip(lines[j + 1]), "#") &&
                  !occursin(RX_PORT_ANY, lstrip(lines[j + 1]))
                j += 1
            end
            push!(out, (i, join(lines[i:j], "\n")))
            i = j + 1
        else
            push!(out, (i, SubString(lines[i], m.offset)))
            i += 1
        end
    end
    return out
end

"""
    stale_marker_violations(root, rels, steps) -> violations

`MARKER-STALE` for each step a marker in the source files `rels` waits for — names, not as
`since …` — that `steps` marks DONE (a plan step) or DECIDED (a question).
"""
function stale_marker_violations(
    root::AbstractString, rels::Vector{String}, steps::Dict{String, Bool}
)::Vector{String}
    done = Set(k for (k, d) in steps if d)
    v = String[]
    for rel in rels
        for (line, block) in marker_blocks(read(joinpath(root, rel), String))
            for tok in unique(m[1] for m in eachmatch(RX_STEP_WAIT, block))
                tok in done || continue
                fix = if startswith(tok, "Q-")
                    "DECIDED — re-read the marker; it waits for the step that implements the decision and cites it as `since $tok`"
                else
                    "DONE — re-read the marker; a step it no longer waits for is written `since $tok`"
                end
                push!(
                    v,
                    "MARKER-STALE $rel:$line: names $tok, which docs/port_inventory.md marks $fix"
                )
            end
        end
    end
    return v
end

"""
    marker_counts(root, rels) -> (; diverges, not_ported, both)

How the markers of the source files `rels` split (user, 2026-10-06): lines that are `# DIVERGES`
markers (a difference from upstream), lines that are `# NOT PORTED` markers (an absence), and the
`# DIVERGES` lines that also say `NOT PORTED`, which are still to be split as their files are
touched.
"""
function marker_counts(root::AbstractString, rels::Vector{String})
    d = n = both = 0
    for rel in rels, l in eachline(joinpath(root, rel))
        isd = occursin(r"(?<!`)#\s*DIVERGES\b", l)
        d += isd
        n += occursin(r"(?<!`)#\s*NOT PORTED\b", l)
        both += isd && occursin("NOT PORTED", l)
    end
    return (; diverges=d, not_ported=n, both=both)
end

"Replace the content between `b` and `e` in the file `path` with `gen`."
function _write_section(path::AbstractString, b::AbstractString, e::AbstractString, gen)
    text = read(path, String)
    i = findfirst(b, text)
    j = findfirst(e, text)
    (i === nothing || j === nothing || last(i) > first(j)) &&
        error("no generated section ($b … $e) in $path")
    write(path, text[1:last(i)] * "\n" * gen * "\n" * text[first(j):end])
    return nothing
end

"""
Rewrite the generated sections from the sources: the inventory table and the coverage block
(docs/port_inventory.md — coverage needs every upstream checkout) and the code graph
(docs/architecture.md).
"""
function write_inventory(
    pkgroot::AbstractString;
    inventory::AbstractString="docs/port_inventory.md",
    architecture::AbstractString="docs/architecture.md",
    upstream_dirs::Dict{String, String}=default_upstream_dirs()
)
    root = abspath(pkgroot)
    files = port_check(root; upstream_dirs=upstream_dirs).files
    inv = joinpath(root, inventory)
    _write_section(inv, INVENTORY_BEGIN, INVENTORY_END, inventory_table(files))
    cov = coverage_table(files, upstream_dirs; pins=read_package_pins(root))
    cov === nothing &&
        error("the coverage block needs every upstream checkout the headers name")
    _write_section(inv, COVERAGE_BEGIN, COVERAGE_END, cov)
    _write_section(joinpath(root, architecture), GRAPH_BEGIN, GRAPH_END, code_graph(root))
    if isfile(joinpath(root, "src", "pl-inline.jl"))      # the kernel's own tree: the R2 status (snapshot, then the block from it)
        pin = r2_pin(root)
        pin !== nothing && r2_pin_checkout(pin) !== nothing && r2_write_snapshot(root)
        _write_section(joinpath(root, architecture), R2_BEGIN, R2_END, r2_render(root))
    end
    return inv
end

if abspath(PROGRAM_FILE) == @__FILE__
    root = joinpath(@__DIR__, "..")
    if "--write-inventory" in ARGS
        println("wrote ", write_inventory(root))
    end
    r = port_check(root)
    println("port_check: $(length(r.files)) file(s), upstream checked for: ",
        if isempty(r.existence_checked)
            "NONE (no checkout found)"
        else
            join(r.existence_checked, ", ")
        end)
    foreach(x -> println("  ", x), r.violations)
    println(
        "port_check: $(length(r.new_at_target)) name(s) new at the upstream target (not violations)"
    )
    foreach(x -> println("  ", x), r.new_at_target)
    n = length(r.package_listed)
    println("port_check: $n listed package header(s) at another commit (not violations)")
    foreach(x -> println("  ", x), r.package_listed)
    exit(isempty(r.violations) && !isempty(r.files) ? 0 : 1)
end
