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
# TWO EXEMPTIONS, BOTH JULIA'S OWN, BOTH MATCHED EXACTLY — never by a blanket `#` prefix:
#   * the docstring table, bound under the name `Base.Docs.META`;
#   * compiler-generated `#…` bindings whose value is a Function or a Type (closures, and the
#     temporaries a docstring macro leaves behind). A `#…` binding holding anything else is flagged.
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
# pre-approve whatever later takes that name.
#
# Usage:
#   from the suite — `test/test_lint_globals.jl` includes this file and runs it;
#   standalone     — `julia --project=. tools/lint_globals.jl`  (exit 0 clean, 1 violations)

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
        "it); upstream boots once per process. test/db/test_gd_template.jl fails if an entry changes after its " *
        "build. Dormant until LB4 b2 enables the boot. Audit D-0291 item 4.",
    "LogicKernel.DL_UNDEFINED_INFO" =>
        "the identity sentinel of an undefined answer's delay info (src/pl-tabling.jl, TB4): upstream's " *
        "`(delay_info*)0x1` (pl-tabling.c DL_UNDEFINED), a pointer value that is only COMPARED, never dereferenced or " *
        "written; no function writes a field of it (checked: no assignment to DL_UNDEFINED_INFO or its fields), so it " *
        "carries no state between callers. Proposed by the dispatcher 2026-11-12 (gate 2 of batch 3), pending the " *
        "audit's ruling (A-0437).",
    "LogicKernel.SN_NULL" =>
        "utilities.c's NULL buffer of the stemmers (packages/nlp/snowball_runtime.jl): compared by identity " *
        "and never written (`slice_to`/`assign_to` take a new buffer instead of resizing it), so it " *
        "carries no state between callers.",
    "LogicKernel.ucoll_map" =>
        "upstream's own `static const` collation table of packages/semweb/unicode_map.c " *
        "(packages/semweb/unicode_map.jl), built from unicode_map.txt when the module is compiled and only read " *
        "(`sort_point`, `sort_pointA`); no function writes it, so it carries no state between callers."
)

"""Directories, relative to the repository, whose never-written `const` tables are allowed."""
const LINT_TABLE_DIRS = ("packages/nlp/stemmer",)

"""Directories, relative to the repository, searched for a write of such a table."""
const LINT_WRITER_DIRS = ("src", "packages", "ext")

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
    lint_globals(m::Module; allow = LINT_ALLOWLIST, tables = lint_never_written(repository))
        -> (; violations::Vector{String}, inspected::Int)

Every module-level binding of `m` and its submodules that is not `const` or whose value is not
frozen, minus the allowlist and the never-written `tables`. `inspected` counts the bindings examined, so a caller can assert the
scan saw something — an empty violation list from a scan of nothing proves nothing.
"""
function lint_globals(m::Module; allow=LINT_ALLOWLIST,
    tables::Set{String}=lint_never_written(dirname(@__DIR__)))
    allowed = Dict{String, String}()
    for (k, why) in allow
        isempty(strip(why)) && error("lint_globals: allowlist entry `$k` has no reason")
        allowed[k] = why
    end
    used = Set{String}()
    violations = String[]
    inspected = _lint_scan!(violations, used, m, allowed, tables, Set{Module}())
    for k in sort!(collect(keys(allowed)))
        k in used || push!(violations, "$k: STALE allowlist entry — no such binding")
    end
    return (; violations, inspected)
end

function _lint_scan!(out::Vector{String}, used::Set{String}, m::Module,
    allowed::Dict{String, String}, tables::Set{String}, seen::Set{Module})::Int
    m in seen && return 0
    push!(seen, m)
    inspected = 0
    for n in names(m; all=true, imported=false)
        n === Base.Docs.META && continue
        qn = string(nameof(m), ".", n)
        inspected += 1
        if !isdefined(m, n)
            if haskey(allowed, qn)
                push!(used, qn)
            else
                push!(out, "$qn: declared but never assigned — a mutable global slot")
            end
            continue
        end
        v = getfield(m, n)
        if v isa Module
            v !== m && parentmodule(v) === m &&
                (inspected += _lint_scan!(out, used, v, allowed, tables, seen))
            continue
        end
        _lint_generated(n, v) && continue
        isconst(m, n) && v isa Vector && String(n) in tables && continue
        bad = if !isconst(m, n)
            "non-const global (a $(typeof(v)))"
        elseif !_lint_frozen(v)
            "mutable state at module level (a $(typeof(v)))"
        else
            nothing
        end
        bad === nothing && continue
        haskey(allowed, qn) ? push!(used, qn) : push!(out, "$qn: $bad")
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
