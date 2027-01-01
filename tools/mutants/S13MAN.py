# ORIGINAL: S13MAN's mutants — the manual that library(help) reads, built by tools/build_doc.jl, and its link in the home.
# Run in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's. Every `old` occurs exactly once.
_HT = "test/test_home_tree.jl"
_SM = "test/library/test_s13man_section.jl"
# The workflow fetches upstream's checkout only for a target list that names, among others, a test/test_vendored_*.jl; the rows
# of _SM read upstream's sources (and _SM fails in CI without them), so the smallest of those files is a target of the baseline.
TARGETS = [_HT, _SM, "test/test_vendored_plunit.jl"]
MUTANTS = [
    dict(id="S13MAN-1 the home tree never links the built manual (KILL test_home_tree.jl `home/doc links the built manual`)",
         file="tools/build_home.jl", targets=[_HT],
         old="    if isdir(doc)  ",
         new="    if false  "),
    dict(id="S13MAN-2 the plan forgets library(yall) (KILL test_s13man_section.jl: lib/library.plx reads a file no step makes)",
         file="tools/build_doc.jl", targets=[_SM],
         old="iostream persistency yall settings",
         new="iostream persistency settings"),
    dict(id="S13MAN-3 a package's manual names a source that is not there (KILL test_s13man_section.jl: the sources)",
         file="tools/build_doc.jl", targets=[_SM],
         old='_bd_in("mqi_overview.md", _BD_S)',
         new='_bd_in("mqi_overvieu.md", _BD_S)'),
    dict(id="S13MAN-4 the message of a checkout without the pin's commit fetches no commit (KILL test_s13man_section.jl: how to get them)",
         file="tools/build_doc.jl", targets=[_SM],
         old="git -C $source fetch origin $pin",
         new="git -C $source fetch origin"),
]
