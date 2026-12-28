# ORIGINAL: the mutant list of S13THIN10, the C functions of ssl, odbc, bdb, yaml, redis, protobufs, json, pcre, zlib and archive read
# against ours - no swipl-devel counterpart. NOTHING was run when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN10.py
TY = "test/library/test_yaml_events.jl"
TP = "test/library/test_pcre_blob.jl"
TARGETS = [TY, TP]
Y = "packages/yaml/yaml4pl.jl"
P = "packages/pcre/pcre4pl.jl"
KY = " (KILL s13thin10: one thread at a time in the table of the emitters)"
KP = " (KILL s13thin10: two threads get two regex numbers)"


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS)


def unlocked(body):
    old = "    lock(gd.yaml_emitters_lock)\n    try\n" + body + "    finally\n        unlock(gd.yaml_emitters_lock)\n    end\n"
    return old, body


MUTANTS = [
    m("S13THIN10-1 yaml_emitter_add!: no lock" + KY, Y, *unlocked("        gd.yaml_emitters[ref.emitter] = ref\n")),
    m("S13THIN10-2 yaml_emitter_at: no lock" + KY, Y, *unlocked("        return gd.yaml_emitters[bytes]\n")),
    m("S13THIN10-3 yaml_emitter_drop!: no lock" + KY, Y, *unlocked("        delete!(gd.yaml_emitters, bytes)\n")),
    m("S13THIN10-4 re_blob_bytes: the number is the length, no lock" + KP, P,
      "    re.serial = registry_add!(gd.pcre_regexes, re) ",
      "    re.serial = length(push!(gd.pcre_regexes, re)) "),
]
