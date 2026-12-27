# ORIGINAL: PKGPIN's mutant list — no swipl-devel counterpart.
# tools/mutants/PKGPIN.py — the mutation battery of the packages' pins in tools/port_check.jl (audit D-1644 item 4).
#   tools/mutate.sh run tools/mutants/PKGPIN.py test/test_port_check.jl
# The format is mutate_drive.py's. TARGETS is the one test file that runs port_check.jl's code.
TARGETS = [
    "test/test_port_check.jl",
]
F = "tools/port_check.jl"
T = ["test/test_port_check.jl"]
MUTANTS = [
    dict(id="PK1 port_check drops the packages' violations", file=F, targets=T,
         old='''    append!(v, pkgv)
''', new=''''''),
    dict(id="PK2 the listed rows apply to every tree", file=F, targets=T,
         old='''own_tree ? PACKAGE_COMMIT_LISTED : ()''', new='''PACKAGE_COMMIT_LISTED'''),
    dict(id="PK3 an unrecorded package passes", file=F, targets=T,
         old='''        haskey(pins, name) || push!(''', new='''        true || push!('''),
    dict(id="PK4 only a .jl file makes a package need a commit", file=F, targets=T,
         old='''        isempty(files) && continue
''', new='''        any(endswith(".jl"), files) || continue
'''),
    dict(id="PK5 every header commit passes", file=F, targets=T,
         old='''!isempty(want) && startswith(want, commit) && continue''', new='''!isempty(want) && continue'''),
    dict(id="PK6 the file's own package is used, not the path's", file=F, targets=T,
         old='''want = get(pins, String(pm[1]), "")''', new='''want = get(pins, name, "")'''),
    dict(id="PK7 a src/ path in a package header is not held to the pin", file=F, targets=T,
         old='''why === nothing || push!(v, "PACKAGE-COMMIT-MISMATCH $rel: $why")''',
         new='''why === nothing'''),
    dict(id="PK8 a malformed header is skipped silently", file=F, targets=T,
         old='''push!(v, "PACKAGE-HEADER-MALFORMED $rel: `$l`")
''', new=''''''),
    dict(id="PK9 UPSTREAM-PARTS headers are not read", file=F, targets=T,
         old='''occursin(r"^#\\s*UPSTREAM(-PARTS)?:", l) || continue''', new='''occursin(r"^#\\s*UPSTREAM:", l) || continue'''),
    dict(id="PK10 a listed row matches by file alone", file=F, targets=T,
         old='''if row in listed''', new='''if any(r -> r[1] == rel, listed)'''),
    dict(id="PK11 a stale listed row passes", file=F, targets=T,
         old='''row in used || push!(''', new='''true || push!('''),
    dict(id="PK12 the listed hit is lost", file=F, targets=T,
         old='''                    push!(hits, "PACKAGE-COMMIT-LISTED $rel: $path is cited @ $commit")
''', new=''''''),
]
