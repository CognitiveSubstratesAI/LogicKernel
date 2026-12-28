# tools/mutants/S13THIN16.py - the mutation battery of S13THIN16 (the packages' small C functions, read beside ours).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
MEMF = "packages/clib/memfile.jl"
TURTLE = "packages/semweb/turtle.jl"
YAML = "packages/yaml/yaml4pl.jl"
ROWS = "test/library/test_s13thin16_swipl.jl"
STEM = "packages/nlp/libstemmer_c/examples/stemwords.jl"
STEM_T = ["test/library/test_s13clibc_stemwords.jl"]
TARGETS = [ROWS, "test/library/test_s13cmemf_swipl.jl", "test/library/test_s13yaml_swipl.jl", *STEM_T]


def m(name, file, targets, old, new, **more):
    return dict(id=name, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    m("S13THIN16-1 the type of a memory file is registered at its first blob (KILL t01)", MEMF, TARGETS[:2],
      "    PL_register_blob_type(gd.atoms, memfile_blob)\n", ""),
    m("S13THIN16-2 the type of a turtle parser is registered at its first blob (KILL t03)", TURTLE, [ROWS],
      "    PL_register_blob_type(gd.atoms, turtle_blob)\n", ""),
    m("S13THIN16-3 the type of a yaml emitter is registered at its first blob (KILL t06)", YAML, [ROWS, TARGETS[2]],
      "    PL_register_blob_type(gd.atoms, emitter_blob)\n", ""),
    m("S13THIN16-4 the example program reports a directory as not found (KILL its row)", STEM, STEM_T,
      "            IOBuffer()\n        else\n            open(in_, \"r\")", "            open(joinpath(in_, \"none\"), \"r\")\n        else\n            open(in_, \"r\")"),
]
