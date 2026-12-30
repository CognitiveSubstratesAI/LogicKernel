# ORIGINAL: PCPKG's mutant list — no swipl-devel counterpart.
# tools/mutants/PCPKG.py — the mutation battery of the packages/ scan of tools/port_check.jl (step S13PCPKG).
#   tools/mutate.sh run tools/mutants/PCPKG.py test/test_port_check.jl
# The format is mutate_drive.py's. TARGETS is the one test file that runs port_check.jl's code.
TARGETS = [
    "test/test_port_check.jl",
]
F = "tools/port_check.jl"
T = ["test/test_port_check.jl"]
MUTANTS = [
    dict(id="PC1 packages/ is not scanned", file=F, targets=T,
         old='''"bench", "packages", "scryer-prolog")''', new='''"bench", "scryer-prolog")'''),
    dict(id="PC2 a package file is read in the superproject", file=F, targets=T,
         old='''(u.repo == first(PORT_REPOS) && m !== nothing) || return (dir, u.commit, u.path)''',
         new='''return (dir, u.commit, u.path)'''),
    dict(id="PC3 a package file is read at the submodule's HEAD", file=F, targets=T,
         old='''"packages", p), at, String(m[2]))''', new='''"packages", p), "HEAD", String(m[2]))'''),
    dict(id="PC3b the named difference of a package's commit is not read", file=F, targets=T,
         old='''at == ahead[1] && (at = ahead[2])''', new='''at == ahead[1] && (at = ahead[1])'''),
    dict(id="PC3c a definition under @static is not seen", file=F, targets=T,
         old='''ex.args[1] === Symbol("@static")''', new='''ex.args[1] === Symbol("@no_static")'''),
    dict(id="PC3d an abstract type is no definition", file=F, targets=T,
         old='''ex.head === :abstract && return''', new='''ex.head === :abstrakt && return'''),
    dict(id="PC4 a missing submodule passes", file=F, targets=T,
         old='''                    "PACKAGE-SUBMODULE-MISSING $(f.rel): $(u.repo) has no checkout of the submodule of $(u.path)"
                )
''', new='''                    "PACKAGE-UNUSED $(u.path)"
                )
'''),
    dict(id="PC5 the main pin judges a package header", file=F, targets=T,
         old='''            occursin(RX_PACKAGE_PATH, u.path) && continue
''', new=''''''),
    dict(id="PC6 a package ORIGINAL file shadows nothing", file=F, targets=T,
         old='''                        upstream_dirs, pins, UpstreamRef(swi, p, "HEAD")''',
         new='''                        upstream_dirs, Dict{String, String}(), UpstreamRef(swi, "no/" * p, "HEAD")'''),
    dict(id="PC7 the coverage block reads a package without its pin", file=F, targets=T,
         old='''            upstream_dirs, pins, UpstreamRef(repo, path, commit)''',
         new='''            upstream_dirs, pins, UpstreamRef(repo, "no/" * path, commit)'''),
]
