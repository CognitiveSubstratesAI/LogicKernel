# ORIGINAL: S13PLDOC's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PLDOC.py — the home links of packages/pldoc and packages/cql. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
H = ["test/test_home_tree.jl"]
TARGETS = H
B = "tools/build_home.jl"
MUTANTS = [
    dict(id="PD-H1 no link for library(doc_latex)", file=B, targets=H,
         old='_BH_PLDOC_PUBL = (\n    "pldoc.pl", "doc_latex.pl",', new='_BH_PLDOC_PUBL = ("pldoc.pl", '),
    dict(id="PD-H2 library(pldoc/...) points at another package", file=B, targets=H,
         old='want[joinpath(extpldoc, "pldoc")] = relpath(pldoc, extpldoc)',
         new='want[joinpath(extpldoc, "pldoc")] = relpath(cql, extpldoc)'),
    dict(id="PD-H3 the cql files are linked one directory up", file=B, targets=H,
         old='extcql = joinpath(home, "library", "ext", "cql", "cql")',
         new='extcql = joinpath(home, "library", "ext", "cql")'),
]
