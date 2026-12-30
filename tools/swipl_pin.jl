# tools/swipl_pin.jl — the swipl a process judges its live differentials against must be THE
# ORACLE: the pinned version, built from the pinned commit (tools/SWIPL_VERSION). Included by
# tools/worker.jl and tools/warm_session.jl, which check it
# WHERE THEY RUN: a check made in another process's environment proves nothing about theirs.
# MEASURED 2026-10-04: systemd started the evidence workers and the warm daemon from the user
# manager's PATH, which found /usr/local/bin/swipl 10.1.12, while the shell that checked the pin
# found the pinned 10.1.16 — so every differential of a sharded run was judged against 10.1.12.

"The pin file's value for `key` (`version`, `commit`, `sync-from`, `plunit`), or `\"\"`."
function swipl_pin(root::AbstractString, key::AbstractString)::String
    f = joinpath(root, "tools", "SWIPL_VERSION")
    isfile(f) || return ""
    for l in eachline(f)
        startswith(l, key * ":") && return String(strip(l[(ncodeunits(key) + 2):end]))
    end
    return ""
end

"""
`nothing` when `commit` is a full commit and the upstream clone at hand (`LOGICKERNEL_UPSTREAM_SWIPL_DEVEL`), if it has the tag
`tag`, has it on that commit; otherwise why not (audit D-1748: the tag alone is not enough; tools/lib_evidence.sh `_check_tag_commit`
is the same rule in the shell). A clone without the tag (CI's, one commit deep) cannot be asked.
"""
function swipl_tag_refusal(
    tag::AbstractString, commit::AbstractString
)::Union{Nothing, String}
    occursin(r"^[0-9a-f]{40}$", commit) ||
        return "tools/SWIPL_VERSION: `tag: $tag` without the tag's commit (`commit: <40 hex>`)"
    up = get(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL", "")
    (isempty(up) || !ispath(joinpath(up, ".git"))) && return nothing
    ref = "refs/tags/$tag^{commit}"
    # GIT_DIR of a calling git hook would name this repository instead of the clone
    git = addenv(
        `git -C $up rev-parse -q --verify $ref`, "GIT_DIR" => nothing,
        "GIT_WORK_TREE" => nothing
    )
    at = try
        readchomp(pipeline(git; stderr=devnull))
    catch
        ""
    end
    (isempty(at) || at == commit) && return nothing
    return "tools/SWIPL_VERSION: `tag: $tag` is $at in $up, not `commit: $commit`"
end

"""
`nothing` when the `swipl` on this process's PATH is THE ORACLE — the pinned version, and a build
of the pinned commit (its `version_git` flag names it, or is the text of the pin's `tag:`; tools/lib_evidence.sh `_check_swipl_pin`
is the same rule in the shell), and — when the pin names `plunit:` — its `library(plunit)` is the
vendored packages/plunit/plunit.pl; otherwise why not.
"""
function swipl_pin_refusal(root::AbstractString)::Union{Nothing, String}
    ver, commit = swipl_pin(root, "version"), swipl_pin(root, "commit")
    (isempty(ver) || !occursin(r"^[0-9a-f]{40}$", commit)) &&
        return "tools/SWIPL_VERSION names no pinned version and commit — no oracle"
    # BACKPORTS (BP2, audit D-0221): with `backports:` the oracle is `commit` plus them, and its
    # version_git names `oracle:` (tools/lib_evidence.sh `_check_swipl_pin` is the same rule)
    bps, orc = swipl_pin(root, "backports"), swipl_pin(root, "oracle")
    if !isempty(bps) || !isempty(orc)
        (isempty(bps) || !occursin(r"^[0-9a-f]{40}$", orc)) &&
            return "tools/SWIPL_VERSION must name backports AND the oracle: <40 hex> they make, or neither"
        commit = orc
    end
    have = something(Sys.which("swipl"), "")
    out(args) =
        try
            readchomp(pipeline(`$have $args`; stderr=devnull))
        catch
            ""
        end
    version = isempty(have) ? "" : out(["--version"])
    occursin("version $ver ", version) ||
        return "swipl must be $ver (tools/SWIPL_VERSION); found: " *
               "$(isempty(version) ? "none" : version) at $(isempty(have) ? "(none on PATH)" : have)"
    vg = out(["-g", "current_prolog_flag(version_git, G), writeln(G)", "-t", "halt"])
    # A pin on a release tag (`tag: V<version>`): version_git is the tag's text without the `V`, and nothing else is accepted
    tag = swipl_pin(root, "tag")
    (isempty(tag) || (tag == "V" * ver && isempty(orc))) ||
        return "tools/SWIPL_VERSION: `tag: $tag` must be V$ver, and a pin with backports has no tag"
    if !isempty(tag)
        why = swipl_tag_refusal(tag, commit)
        why === nothing || return why
    end
    m = match(r"-g([0-9a-f]{7,40})$", vg)
    (isempty(tag) ? m !== nothing && startswith(commit, something(m[1])) : vg == ver) ||
        return "the oracle must be a BUILD OF THE PINNED COMMIT $(commit[1:12]) " *
               "(tools/SWIPL_VERSION); the swipl at $have says version_git " *
               "'$(isempty(vg) ? "none" : vg)' — build it: tools/build_oracle.sh PREFIX"
    # When the pin names `plunit:` (user, 2026-10-14), the oracle's library(plunit) is the
    # vendored packages/plunit/plunit.pl BYTE FOR BYTE, and non-empty (equal files: one non-empty
    # side is both; `filesize` of "" or of a missing file is 0)
    isempty(swipl_pin(root, "plunit")) && return nothing
    pf = out([
        "-g",
        "absolute_file_name(library(plunit), F, [file_type(prolog), access(read), " *
        "file_errors(fail)]), writeln(F)",
        "-t",
        "halt"
    ])
    mine = joinpath(root, "packages", "plunit", "plunit.pl")
    (filesize(pf) > 0 && isfile(mine) && read(pf) == read(mine)) &&
        return nothing
    return "the oracle's library(plunit) must be packages/plunit/plunit.pl byte for byte " *
           "(tools/SWIPL_VERSION names plunit); the swipl at $have has " *
           "'$(isempty(pf) ? "none" : pf)' — build it: tools/build_oracle.sh PREFIX"
end
