# UPSTREAM: swipl-devel packages/semweb/murmur.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/murmur.h @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Author:	Austin Appleby
# COPYRIGHT: License:	Public domain
#
# S13RDF2: the hash of the RDF database. `MURMUR_SEED` has the value of pl-hash.h's and is that constant (src/pl-hash.jl).

# PORT: murmur.h SUBJ_MURMUR_SEED
const SUBJ_MURMUR_SEED = 0x2161d395
# PORT: murmur.h PRED_MURMUR_SEED
const PRED_MURMUR_SEED = 0x6b8ebc69
# PORT: murmur.h OBJ_MURMUR_SEED
const OBJ_MURMUR_SEED = 0x14e86b12
# PORT: murmur.h GRAPH_MURMUR_SEED
const GRAPH_MURMUR_SEED = 0x78a64d55

# PORT: murmur.c rdf_murmer_hash
# DIVERGES: murmur.c is the text of pl-hash.c's MurmurHashAligned2 under another name, so this calls its port; `key` is a byte
# vector or a tuple of words, not a pointer, so there is no alignment to handle (both C bodies give the same hash).
"MurmurHash2 of the first `len` bytes of `key` from `seed` (murmur.c)."
rdf_murmer_hash(key, len::Int, seed::UInt32)::UInt32 = MurmurHashAligned2(key, len, seed)

# PORT: murmur.h atom_hash as rdf_atom_hash
"The hash of the atom word `a` from `seed` (murmur.h)."
rdf_atom_hash(a::word, seed::UInt32)::UInt32 = rdf_murmer_hash((a,), 8, seed)
