# ORIGINAL: S13NOCOPY's mutant list - no swipl-devel counterpart.
# tools/mutants/S13NOCOPY.py - the mutation battery of the `# UPSTREAM NOTICE: none in <path> (licence: ...)` form of tools/port_check.jl.
#   tools/mutate.sh run tools/mutants/S13NOCOPY.py test/test_port_check.jl
# The format is mutate_drive.py's. TARGETS is the one test file that runs port_check.jl's code. NOT RUN when written.
TARGETS = [
    "test/test_port_check.jl",
]
F = "tools/port_check.jl"
T = ["test/test_port_check.jl"]
MUTANTS = [
    dict(id="NC1 a notice-bearing upstream file is accepted", file=F, targets=T,
         old='''occursin(RX_UPSTREAM_HAS_NOTICE, text) && push!(''', new='''false && push!('''),
    dict(id="NC2 a copyright word is no notice", file=F, targets=T,
         old='''r"copyright|SPDX-License-Identifier|''', new='''r"SPDX-License-Identifier|'''),
    dict(id="NC3 a line may name an uncited file", file=F, targets=T,
         old='''any(u -> u.path == path, Iterators.flatten((f.upstreams, f.parts))) || push!(''',
         new='''true || push!('''),
    dict(id="NC4 a cited file needs no line", file=F, targets=T,
         old='''any(n -> n[1] == u.path, f.notices) || push!(''', new='''true || push!('''),
    dict(id="NC5 one line covers every cited file", file=F, targets=T,
         old='''any(n -> n[1] == u.path, f.notices) || push!(''', new='''!isempty(f.notices) || push!('''),
    dict(id="NC6 the form does not replace the copyright line", file=F, targets=T,
         old='''isempty(f.copyright) && isempty(f.notices) &&''', new='''isempty(f.copyright) &&'''),
    dict(id="NC7 the form stands beside copyright lines", file=F, targets=T,
         old='''isempty(f.copyright) || push!(
                v,
                "NOTICE-AND-COPYRIGHT''', new='''true || push!(
                v,
                "NOTICE-AND-COPYRIGHT'''),
    dict(id="NC8 a licence path need not exist", file=F, targets=T,
         old='''_git_ok(ldir, "cat-file", "-e", lat * ":" * linside) ||''', new='''true ||'''),
    dict(id="NC9 the package's licence is looked up as a path", file=F, targets=T,
         old='''licence == "the package's" && continue''', new='''licence == "" && continue'''),
    dict(id="NC10 a malformed line passes", file=F, targets=T,
         old='''elseif occursin(r"^#\\s*UPSTREAM NOTICE", s)''', new='''elseif occursin(r"^#\\s*UPSTREAM NOTICE:XX", s)'''),
]
