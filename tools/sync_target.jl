# ORIGINAL: reads tools/SYNC_TARGET, the upstream commit a running sync goes to; no swipl-devel counterpart.
# tools/sync_target.jl — loaded by tools/gen_atoms.jl and tools/port_check.jl with `Base.include(@__MODULE__, …)`: both are
# themselves included into fresh modules (warm.sh, test_atom_table.jl), which have no `include`.

"""
The commit of `<root>/tools/SYNC_TARGET` (its one `commit:` line, 40 hexadecimal digits), or `nothing` when there is no such file:
no sync is running. A file without such a line, or with two, is an error, never "no sync".
"""
function sync_target(root::AbstractString)::Union{String, Nothing}
    path = joinpath(root, "tools", "SYNC_TARGET")
    isfile(path) || return nothing
    found = String[]
    for l in eachline(path)
        m = match(r"^commit:\s*([0-9a-f]{40})\s*$", l)
        m === nothing || push!(found, String(m[1]))
    end
    length(found) == 1 ||
        error("tools/SYNC_TARGET: $(length(found)) `commit:` lines, one is needed")
    return found[1]
end
