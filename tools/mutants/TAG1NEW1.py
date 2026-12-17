# ORIGINAL: TAG1-NEW-1's mutant list — no swipl-devel counterpart.
# tools/mutants/TAG1NEW1.py — the mutation battery of the names NEW AT THE UPSTREAM TARGET in tools/port_check.jl
# (NEW_AT_TARGET: markers whose names the pinned upstream file lacks because af9e2e7e added them; audit D-1520 (1)).
# Run ONCE, in CI (.github/workflows/mutation.yml); locally one mutant at a time:
#   tools/mutate.sh run tools/mutants/TAG1NEW1.py test/test_port_check.jl          (the mutant worktree)
# The format is mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and
# `targets`.
#
# Subject: the listed names must not become a hole in the name check. Each mutant drops the table or its default,
# widens the match (by name, by file, by path, to every tree), stops one half of the stale check from failing or
# running, makes a row without its marker act (it is inert), or loses the report. test/test_port_check.jl judges each on
# fixture trees, so no swipl-devel checkout is needed. TARGETS is that one file: it is the only test that runs
# port_check.jl's code (test_gate_split.jl reads the stage names of tools/warm.sh, not this table).
TARGETS = [
    "test/test_port_check.jl",
]
F = "tools/port_check.jl"
T = ["test/test_port_check.jl"]
MATCH = '''row.file == f.rel && row.name == m.name && row.upstream == u.path,'''
MUTANTS = [
    # ── the table and its default ──
    dict(id="TN1 the table is dropped (the listed names are reported missing)", file=F, targets=T,
         old='''        NEW_AT_TARGET
    else
''',
         new='''        NewAtTarget[]
    else
'''),
    dict(id="TN2 the default rows apply to every tree", file=F, targets=T,
         old='''    elseif isfile(joinpath(root, "src", "pl-inline.jl"))
''',
         new='''    elseif true
'''),
    # ── the match ──
    dict(id="TN3 the match is name-only", file=F, targets=T,
         old=MATCH, new='''row.name == m.name,'''),
    dict(id="TN4 the match ignores the kernel file", file=F, targets=T,
         old=MATCH, new='''row.name == m.name && row.upstream == u.path,'''),
    dict(id="TN5 the match ignores the upstream path", file=F, targets=T,
         old=MATCH, new='''row.file == f.rel && row.name == m.name,'''),
    dict(id="TN6 the match ignores the name", file=F, targets=T,
         old=MATCH, new='''row.file == f.rel && row.upstream == u.path,'''),
    dict(id="TN7 a listed name still counts as missing (a violation)", file=F, targets=T,
         old='''                elseif i === nothing
''',
         new='''                elseif true
'''),
    # ── the stale checks ──
    dict(id="TN8 a name found at the pin is never stale", file=F, targets=T,
         old='''                    i === nothing ||
''',
         new='''                    true ||
'''),
    dict(id="TN9 the rows are never held to the tree", file=F, targets=T,
         old='''    for e in newrows
''',
         new='''    for e in NewAtTarget[]
'''),
    dict(id="TN10 a row without its marker is stale (not inert)", file=F, targets=T,
         old='''        marked || continue
''',
         new='''        marked || (push!(v, "NEW-AT-TARGET-STALE $(e.file): no marker"); continue)
'''),
    dict(id="TN11 a row with its marker is skipped by the header check", file=F, targets=T,
         old='''        marked || continue
''',
         new='''        marked && continue
'''),
    dict(id="TN12 any marker of the upstream file satisfies a row", file=F, targets=T,
         old='''m -> m.name == e.name && m.upstream_base == basename(e.upstream),''',
         new='''m -> m.upstream_base == basename(e.upstream),'''),
    dict(id="TN13 any header line satisfies a row", file=F, targets=T,
         old='''            u -> u.path == e.upstream,
''',
         new='''            u -> true,
'''),
    # ── the report ──
    dict(id="TN14 the new names are not reported", file=F, targets=T,
         old='''        new_at_target=newhits''',
         new='''        new_at_target=String[]'''),
    # ── an inert row hides nothing (audit D-1522 (1)(ii)) ──
    dict(id="TN15 a row without its marker exempts the other names of its file and path (inert rows act)", file=F, targets=T,
         old=MATCH,
         new='''row.file == f.rel && row.upstream == u.path &&
                        (row.name == m.name || !any(mm -> mm.name == row.name, f.markers)),'''),
]
