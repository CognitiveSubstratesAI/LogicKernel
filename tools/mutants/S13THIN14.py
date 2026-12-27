# tools/mutants/S13THIN14.py - the mutation battery of S13THIN14 (the C functions of the smaller packages, read whole).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
SSL = "packages/ssl/crypto4pl.jl"
BDB = "packages/bdb/bdb4pl.jl"
WB = "test/library/test_s13thin14_wb.jl"
CRYPTO_T = [WB, "test/library/test_s13ssl1_swipl.jl"]
BDB_T = ["test/library/test_s13bdb_swipl.jl"]
PCRE = "packages/pcre/pcre4pl.jl"
PCRE_T = ["test/library/test_pcre_offsets.jl", "test/library/test_pcre_match.jl", "test/library/test_pcre_fold.jl"]
TARGETS = [WB, "test/library/test_s13ssl1_swipl.jl", "test/library/test_s13bdb_swipl.jl",
           *PCRE_T]


def m(name, file, targets, old, new, **more):
    return dict(id=name, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    m("S13THIN14-1 a hash context that did not unify keeps its place", SSL, CRYPTO_T,
      "    crypto_handle_release!(gd.crypto_hash_contexts, n)\n    free_crypto",
      "    free_crypto"),
    m("S13THIN14-2 a hash context that did not unify is not freed", SSL, CRYPTO_T,
      "    free_crypto_hash_context(context)\n\n    if", "\n    if"),
    m("S13THIN14-3 put, get and del hold off a collection while they wait", BDB, BDB_T,
      "@ccall gc_safe = true $(_bdb_fn(d, offset))(", "@ccall gc_safe = false $(_bdb_fn(d, offset))(",
      expect="hang"),
    m("S13THIN14-4 the skip of a character stops at its second byte (KILL the rows of an ill-formed text)", PCRE, PCRE_T,
      "    while ISUTF8_CB(_byte(b, o + 1))\n        o += 1\n    end\n",
      "    ISUTF8_CB(_byte(b, o + 1)) && (o += 1)\n"),
]
