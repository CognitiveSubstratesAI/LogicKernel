# ORIGINAL: BAGGAP1's mutant list - no swipl-devel counterpart.
# tools/mutants/BAGGAP1.py - the mutation battery of BAGGAP1 (pl-bag.c init_mem_pool, alloc_mem_pool, clear_mem_pool, alloc_record,
# markAtomsAnswers, markAtomsFindall; pl-bisim.c pool_alloc, pool_create, free_graph, free_automaton). Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as SUPGAP1.py): `id`, `file`, `old`
# (must occur EXACTLY once), `new`, optional `equivalent`, `targets`. Written edit-only (no Julia ran); the kill each id names is the
# assertion DESIGNED to fail in T = test/core_lang/test_baggap1.jl (its testsets, named in the id). `old` was counted EXACTLY once in
# its file, `new` differs, by a python3 -I script at the tip of wip/baggap1; RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238): every test file that runs the mutated code. None of the ten functions has a caller in src/ (the kernel's
# findall/3 keeps `record`s in `bag.answers` and its graph arrays are Vectors), so T alone runs them; `_pool_tmp_nalloc` is private to
# `alloc_mem_pool`. `mem_pool()` and `bs_pool()` (constructors) run in T only.
# NOT LISTED: the `while` conditions of clear_mem_pool and markAtomsFindall (a loop condition is never mutated); `mem_pool()`'s
# `Vector{UInt8}(undef, FIRST_CHUNK_SIZE)` (the size is read back through `length(mp.first.data)`: it IS listed, B2b).
# EQUIVALENT, with the code reason:
#   * BAGGAP1-A6: `>=` for `>` in the oversize test of alloc_mem_pool (src/pl-bag.jl): for bytes == chunksize - 24 the other branch
#     recomputes `_pool_tmp_nalloc(bytes + 24)` = `_pool_tmp_nalloc(chunksize)`, which is `chunksize` (below the threshold the
#     request itself; above it chunksize is already a page multiple less the header, and rounding it up again gives it back).
#   * BAGGAP1-M5: `j -= 2` for `j -= 1` in markAtomsFindall: the first call of `markAtomsAnswers` raises (always), so the second
#     iteration of the inner loop never runs and the decrement is never read.
#   * BAGGAP1-M8: the argument of the marking call: `markAtomsAnswers` raises without reading its argument.
T = "test/core_lang/test_baggap1.jl"
TARGETS = [T]
B = "src/pl-bag.jl"
S = "src/pl-bisim.jl"


def m(id, file, old, new, targets=None, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T], **kw)


INIT = "function init_mem_pool(mp::mem_pool)::Nothing\n    mp.chunks = mp.first\n    mp.chunk_count = 1\n    mp.first.size = FIRST_CHUNK_SIZE\n    mp.first.used = 0\n"
FIT = "    if mp.chunks.used + bytes <= mp.chunks.size\n"
CHK = "        chunksize = _pool_tmp_nalloc(4000 * (1 << mp.chunk_count) + _MEM_CHUNK_HEADER)\n        mp.chunk_count += 1                         # (size_t)1<<mp->chunk_count++\n"
BIG = "        if bytes > chunksize - _MEM_CHUNK_HEADER\n            chunksize = _pool_tmp_nalloc(bytes + _MEM_CHUNK_HEADER)\n"
NEW = "        csize = chunksize - _MEM_CHUNK_HEADER       # c->size = chunksize-sizeof(mem_chunk)\n        c = mem_chunk(\n            mp.chunks, csize, _pool_roundup(bytes, sizeof(Ptr{Cvoid})),\n            Vector{UInt8}(undef, csize)\n        )\n        mp.chunks = c\n        ptr = mem_ptr(c, 0)                         # (char *)(mp->chunks+1)\n"
NAL = "    req < 32768 - 16 && return req\n    pg = Int(Sys.pagesize())\n\n    return cld(req + 16, pg) * pg - 16\n"
CLR = "    c = mp.chunks\n\n    while c !== mp.first\n        p = c.prev::mem_chunk\n        c.data = UInt8[]                            # tmp_free(c)\n        c = p\n    end\n\n    mp.chunk_count = 1\n    mp.chunks = mp.first\n    mp.first.used = 0\n"
MAF = "    i = length(ld.bags)\n\n    while i >= 1                                    # for( ; bag; bag = bag->parent )\n        bag = ld.bags[i]\n        j = length(bag.answers)\n\n        while j >= 1                                # scanSegStack(&bag->answers, markAtomsAnswers)\n            markAtomsAnswers(bag.answers[j])\n            j -= 1\n        end\n\n        i -= 1\n    end\n"
POOLA = "    p.used += ((n * esize) + sizeof(Float64) - 1) & ~(sizeof(Float64) - 1)\n\n    return p.base !== nothing ? at : nothing\n"

MUTANTS = [
    # --- init_mem_pool
    m("BAGGAP1-I1 init_mem_pool starts the chunk count at 0 (aimed by T: the second chunk of a fresh pool is 8000 bytes, count 2)", B,
      INIT, INIT.replace("chunk_count = 1", "chunk_count = 0")),
    m("BAGGAP1-I2 init_mem_pool sets the first chunk's size one word short (aimed by T init_mem_pool: size == 2048; the fit test)", B,
      INIT, INIT.replace("= FIRST_CHUNK_SIZE", "= FIRST_CHUNK_SIZE - 8")),
    m("BAGGAP1-I3 init_mem_pool leaves a byte used in the first chunk (aimed by T init_mem_pool: used == 0)", B,
      INIT, INIT.replace("first.used = 0", "first.used = 1")),
    m("BAGGAP1-I4 init_mem_pool keeps the newest chunk as the current one (aimed by T init_mem_pool: re-initialising a used pool, chunks === first)", B,
      INIT, INIT.replace("    mp.chunks = mp.first\n    mp.chunk_count", "    mp.chunks = mp.chunks\n    mp.chunk_count")),
    m("BAGGAP1-B2b mem_pool() makes the first chunk's bytes one word short (aimed by T init_mem_pool: length(mp.first.data) == 2048)", B,
      "Vector{UInt8}(undef, FIRST_CHUNK_SIZE))", "Vector{UInt8}(undef, FIRST_CHUNK_SIZE - 8))"),
    # --- alloc_mem_pool
    m("BAGGAP1-A1 alloc_mem_pool: a block that fills the chunk exactly no longer fits (aimed by T: the fit test, 2040 + 8)", B,
      FIT, FIT.replace("<=", "<")),
    m("BAGGAP1-A1b alloc_mem_pool: a block that overruns the chunk by one byte fits (aimed by T: the fit test, 2040 + 9 makes a chunk)", B,
      FIT, FIT.replace("<= mp.chunks.size", "<= mp.chunks.size + 1")),
    m("BAGGAP1-A2 alloc_mem_pool advances `used` by the unrounded size (aimed by T: ROUNDUP(10, 8) = 16)", B,
      "        mp.chunks.used += _pool_roundup(bytes, sizeof(Ptr{Cvoid}))\n", "        mp.chunks.used += bytes\n"),
    m("BAGGAP1-A3 alloc_mem_pool hands out the byte after the used ones (aimed by T: offsets 0, 16, 24)", B,
      "        ptr = mem_ptr(mp.chunks, mp.chunks.used)", "        ptr = mem_ptr(mp.chunks, mp.chunks.used + 1)"),
    m("BAGGAP1-A3b alloc_mem_pool hands out the block from the first chunk (aimed by T: the chunk of the result is mp.chunks, c.f. the fit-test chunk)", B,
      "        ptr = mem_ptr(mp.chunks, mp.chunks.used)", "        ptr = mem_ptr(mp.first, mp.chunks.used)"),
    m("BAGGAP1-A4 alloc_mem_pool doubles from the wrong power (aimed by T: chunk sizes 8000, 16000, 32000, 65496)", B,
      CHK, CHK.replace("(1 << mp.chunk_count)", "(1 << (mp.chunk_count + 1))")),
    m("BAGGAP1-A4b alloc_mem_pool sizes the chunk without the header (aimed by T: size 8000 from 4000*2 + 24 less the header)", B,
      CHK, CHK.replace(" + _MEM_CHUNK_HEADER)\n", ")\n")),
    m("BAGGAP1-A5 alloc_mem_pool counts two chunks per chunk (aimed by T: chunk_count == 2 after the second chunk)", B,
      CHK, CHK.replace("chunk_count += 1  ", "chunk_count += 2  ")),
    m("BAGGAP1-A5b alloc_mem_pool does not count the chunk (aimed by T: chunk_count)", B,
      CHK, CHK.replace("mp.chunk_count += 1  ", "mp.chunk_count += 0  ")),
    m("BAGGAP1-A6 alloc_mem_pool: `>=` for `>` in the oversize test", B,
      BIG, BIG.replace("bytes > chunksize", "bytes >= chunksize"),
      equivalent="src/pl-bag.jl alloc_mem_pool: for bytes == chunksize - 24 the oversize branch computes _pool_tmp_nalloc(chunksize), which is chunksize (identity below the mmap threshold; above it chunksize is a page multiple less the header and rounds to itself)"),
    m("BAGGAP1-A7 alloc_mem_pool gives every block a chunk of its own size (aimed by T: a one-byte block gets the 8000-byte chunk)", B,
      BIG, BIG.replace("bytes > chunksize", "bytes < chunksize")),
    m("BAGGAP1-A8 alloc_mem_pool sizes an oversize chunk without the header (aimed by T: 8001 and 100000 bytes get room for the block)", B,
      BIG, BIG.replace("(bytes + _MEM_CHUNK_HEADER)", "(bytes)")),
    m("BAGGAP1-A9 alloc_mem_pool: the chunk's size field is the whole block (aimed by T: size == 8000)", B,
      NEW, NEW.replace("csize = chunksize - _MEM_CHUNK_HEADER ", "csize = chunksize                           ")),
    m("BAGGAP1-A10 alloc_mem_pool links the new chunk to the first chunk (aimed by T: c3.prev === c2)", B,
      NEW, NEW.replace("mp.chunks, csize,", "mp.first, csize,")),
    m("BAGGAP1-A11 alloc_mem_pool: the new chunk's `used` is the unrounded size (aimed by T: used == 8 for one byte; 8008 for 8001)", B,
      NEW, NEW.replace("csize, _pool_roundup(bytes, sizeof(Ptr{Cvoid})),", "csize, bytes,")),
    m("BAGGAP1-A12 alloc_mem_pool keeps the old chunk as the newest (aimed by T: mp.chunks === c2 after the second chunk)", B,
      NEW, NEW.replace("        mp.chunks = c\n", "        mp.chunks = mp.chunks\n")),
    m("BAGGAP1-A13 alloc_mem_pool hands out the new chunk's second byte (aimed by T: s.offset == 0)", B,
      NEW, NEW.replace("mem_ptr(c, 0)", "mem_ptr(c, 1)")),
    m("BAGGAP1-A14 alloc_mem_pool allocates a chunk with one byte too few (aimed by T: length(c2.data) == 8000)", B,
      NEW, NEW.replace("Vector{UInt8}(undef, csize)", "Vector{UInt8}(undef, csize - 1)")),
    # --- the rounding and the size function
    m("BAGGAP1-R1 _pool_roundup adds a whole `m` (aimed by T: 8 -> 8, not 16; used 24 after 10 and 8)", B,
      "(n + (m - 1)) & ~(m - 1)", "(n + m) & ~(m - 1)"),
    m("BAGGAP1-R2 _pool_roundup does not mask (aimed by T: ROUNDUP(10, 8) = 16)", B,
      "(n + (m - 1)) & ~(m - 1)", "(n + (m - 1))"),
    m("BAGGAP1-R3 _pool_roundup rounds down (aimed by T: ROUNDUP(10, 8) = 16, 9 -> 16)", B,
      "(n + (m - 1)) & ~(m - 1)", "(n) & ~(m - 1)"),
    m("BAGGAP1-N1 _pool_tmp_nalloc: the threshold is the whole 32768 (aimed by T: 32740 bytes -> 36824, not 32740)", B,
      NAL, NAL.replace("32768 - 16", "32768")),
    m("BAGGAP1-N2 _pool_tmp_nalloc: the threshold is 16 bytes lower (aimed by T: 32700 bytes keep size 32700)", B,
      NAL, NAL.replace("32768 - 16", "32768 - 64")),
    m("BAGGAP1-N3 _pool_tmp_nalloc rounds the request without the header (aimed by T: 40928 bytes -> 45016)", B,
      NAL, NAL.replace("cld(req + 16, pg)", "cld(req, pg)")),
    m("BAGGAP1-N4 _pool_tmp_nalloc keeps the header in the answer (aimed by T: 65496)", B,
      NAL, NAL.replace("* pg - 16\n", "* pg\n")),
    m("BAGGAP1-N5 _pool_tmp_nalloc rounds down to a page (aimed by T: 65496 from 64024)", B,
      NAL, NAL.replace("cld(req + 16, pg)", "div(req + 16, pg)")),
    # --- clear_mem_pool
    m("BAGGAP1-C1 clear_mem_pool does not drop the chunk's bytes (aimed by T clear_mem_pool: isempty(c2.data))", B,
      CLR, CLR.replace("        c.data = UInt8[]                            # tmp_free(c)\n", "        c.data = c.data                             # tmp_free(c)\n")),
    m("BAGGAP1-C2 clear_mem_pool restarts the count at 2 (aimed by T clear_mem_pool: chunk_count == 1)", B,
      CLR, CLR.replace("mp.chunk_count = 1", "mp.chunk_count = 2")),
    m("BAGGAP1-C3 clear_mem_pool leaves the newest chunk current (aimed by T: mp.chunks === mp.first)", B,
      CLR, CLR.replace("    mp.chunks = mp.first\n    mp.first.used = 0\n", "    mp.chunks = mp.chunks\n    mp.first.used = 0\n")),
    m("BAGGAP1-C4 clear_mem_pool leaves the first chunk's `used` (aimed by T: used == 0, the next block at offset 0)", B,
      CLR, CLR.replace("    mp.first.used = 0\n", "    mp.first.used = mp.first.used\n")),
    m("BAGGAP1-C5 clear_mem_pool drops the first chunk's bytes too (aimed by T: length(mp.first.data) == 2048)", B,
      CLR, CLR.replace("    mp.first.used = 0\n", "    mp.first.used = 0\n    mp.first.data = UInt8[]\n")),
    # --- alloc_record
    m("BAGGAP1-R4 alloc_record asks the pool for 8 bytes more (aimed by T alloc_record: used 16, then offset 16)", B,
      "    return alloc_mem_pool(ctx, bytes)\n", "    return alloc_mem_pool(ctx, bytes + 8)\n"),
    m("BAGGAP1-R5 alloc_record returns nothing (aimed by T alloc_record: a mem_ptr)", B,
      "    return alloc_mem_pool(ctx, bytes)\n", "    alloc_mem_pool(ctx, bytes)\n    return nothing\n"),
    # --- markAtomsAnswers / markAtomsFindall
    m("BAGGAP1-M1 markAtomsFindall reads only the innermost bag (aimed by T: the middle bag of three has the answers)", B,
      MAF, MAF.replace("bag = ld.bags[i]", "bag = ld.bags[end]")),
    m("BAGGAP1-M2 markAtomsFindall skips every other bag (aimed by T: an outer bag with answers, an empty one above)", B,
      MAF, MAF.replace("        i -= 1\n    end\n", "        i -= 2\n    end\n")),
    m("BAGGAP1-M3 markAtomsFindall leaves out the last answer (aimed by T: one answer in a bag)", B,
      MAF, MAF.replace("j = length(bag.answers)\n", "j = length(bag.answers) - 1\n")),
    m("BAGGAP1-M4 markAtomsFindall never calls the marking (aimed by T: the named refusal)", B,
      MAF, MAF.replace("            markAtomsAnswers(bag.answers[j])\n", "            nothing\n")),
    m("BAGGAP1-M5 markAtomsFindall steps the inner loop by 2", B,
      MAF, MAF.replace("            j -= 1\n", "            j -= 2\n"),
      equivalent="src/pl-bag.jl markAtomsFindall: markAtomsAnswers always raises, so the inner loop's first iteration ends the walk and the decrement is never read"),
    m("BAGGAP1-M6 markAtomsFindall skips a suspended bag (aimed by T: the suspended bag with an answer)", B,
      MAF, MAF.replace("        bag = ld.bags[i]\n", "        bag = ld.bags[i]\n        bag.suspended && (i -= 1; continue)\n")),
    m("BAGGAP1-M7 markAtomsFindall starts below the innermost bag (aimed by T: the innermost bag with answers, the one below empty)", B,
      MAF, MAF.replace("    i = length(ld.bags)\n", "    i = length(ld.bags) - 1\n")),
    m("BAGGAP1-M8 markAtomsFindall marks the first answer of every bag", B,
      MAF, MAF.replace("markAtomsAnswers(bag.answers[j])", "markAtomsAnswers(bag.answers[1])"),
      equivalent="src/pl-bag.jl:371-373 markAtomsAnswers raises without reading its argument, and the bag has at least one answer when the loop runs"),
    m("BAGGAP1-M9 markAtomsAnswers returns instead of refusing (aimed by T: the named refusal)", B,
      "    _bag_atom_gc_refused(\"markAtomsRecord (pl-rec.c)\")\n", "    nothing\n"),
    m("BAGGAP1-M10 the refusal names another function (aimed by T: occursin(\"markAtomsRecord\", e.what))", B,
      "\"markAtomsRecord (pl-rec.c)\"", "\"markAtomsFindall (pl-bag.c)\""),
    m("BAGGAP1-M11 the refusal names another step (aimed by T: e.step == \"atom GC family\")", B,
      "NotPortedError{word}(word(0), what, \"atom GC family\")", "NotPortedError{word}(word(0), what, \"atom GC\")"),
    # --- pool_alloc, pool_create
    m("BAGGAP1-P1 pool_alloc does not round the piece to 8 bytes (aimed by T pool_alloc: used 24, 48, 56)", S,
      POOLA, POOLA.replace("((n * esize) + sizeof(Float64) - 1) & ~(sizeof(Float64) - 1)", "n * esize")),
    m("BAGGAP1-P2 pool_alloc rounds up a whole double (aimed by T: 8 bytes stay 8)", S,
      POOLA, POOLA.replace("sizeof(Float64) - 1) & ~", "sizeof(Float64)) & ~")),
    m("BAGGAP1-P3 pool_alloc hands out an offset while counting (aimed by T: === nothing)", S,
      POOLA, POOLA.replace("p.base !== nothing ? at : nothing", "at")),
    m("BAGGAP1-P4 pool_alloc refuses while there is a block (aimed by T: offsets 0, 24, 48)", S,
      POOLA, POOLA.replace("p.base !== nothing ? at : nothing", "p.base === nothing ? at : nothing")),
    m("BAGGAP1-P5 pool_alloc hands out the offset after the piece (aimed by T: 0 then 24)", S,
      "    at = p.used\n\n    p.used += ((n", "    at = p.used + 8\n\n    p.used += ((n"),
    m("BAGGAP1-P6 pool_create allocates 8 bytes too many (aimed by T: length(p.base) == 80)", S,
      "p.base = Vector{UInt8}(undef, p.used)", "p.base = Vector{UInt8}(undef, p.used + 8)"),
    m("BAGGAP1-P7 pool_create does not restart the count (aimed by T: used == 0 and the first offset 0)", S,
      "    p.used = 0\n\n    return true\n", "    return true\n"),
    m("BAGGAP1-P8 pool_create reports false (aimed by T: === true)", S,
      "    p.used = 0\n\n    return true\n", "    p.used = 0\n\n    return false\n"),
    # --- free_graph, free_automaton
    m("BAGGAP1-F1 free_graph leaves `arg` (first of the pooled arrays; aimed by T free_graph: isempty(arg))", S,
      "    :arg, :pred, :pred_pos,", "    :pred, :pred_pos,"),
    m("BAGGAP1-F2 free_graph leaves `queued` (last of the pooled arrays, a Vector{Bool}; aimed by T)", S,
      ":queue, :child,\n    :queued\n)", ":queue, :child\n)"),
    m("BAGGAP1-F3 free_graph leaves `child`", S,
      ":queue, :child,\n    :queued\n)", ":queue, :queued\n)"),
    m("BAGGAP1-F4 free_graph leaves `head`", S, ":class_len, :head,\n", ":class_len,\n"),
    m("BAGGAP1-F5 free_graph leaves `canon`", S,
      "_BS_POOL2_FIELDS = (:canon, :vnum, :lnum)", "_BS_POOL2_FIELDS = (:vnum, :lnum)"),
    m("BAGGAP1-F6 free_graph leaves `lnum`", S,
      "_BS_POOL2_FIELDS = (:canon, :vnum, :lnum)", "_BS_POOL2_FIELDS = (:canon, :vnum)"),
    m("BAGGAP1-F7 free_graph leaves `uses`", S,
      "    g.uses = Int[]                                  # tmp_free(g->uses)\n", "    g.uses = g.uses                                 # tmp_free(g->uses)\n"),
    m("BAGGAP1-F8 free_graph leaves `leafp`", S,
      "    g.leafp = Int[]                                 # tmp_free(g->leafp)\n", "    g.leafp = g.leafp                               # tmp_free(g->leafp)\n"),
    m("BAGGAP1-F9 free_graph also drops the caller's node vector (aimed by T: g.node === nodes)", S,
      "    g.leafp = Int[]                                 # tmp_free(g->leafp)\n",
      "    g.leafp = Int[]                                 # tmp_free(g->leafp)\n    g.node = bs_node[]\n"),
    m("BAGGAP1-F10 free_graph resets the node count (aimed by T: nodes == 2 afterwards)", S,
      "    g.leafp = Int[]                                 # tmp_free(g->leafp)\n",
      "    g.leafp = Int[]                                 # tmp_free(g->leafp)\n    g.nodes = 0\n"),
    m("BAGGAP1-F11 free_graph empties the pooled arrays into the wrong element type (aimed by T: queued isa Vector{Bool})", S,
      "    for f in _BS_POOL_FIELDS                        # tmp_free(g->pool)\n        setfield!(g, f, similar(getfield(g, f), 0))\n",
      "    for f in _BS_POOL_FIELDS                        # tmp_free(g->pool)\n        setfield!(g, f, f === :queued ? Int[] : similar(getfield(g, f), 0))\n"),
    m("BAGGAP1-F12 free_graph does not empty the pooled arrays (aimed by T: isempty on every pooled field)", S,
      "    for f in _BS_POOL_FIELDS                        # tmp_free(g->pool)\n        setfield!(g, f, similar(getfield(g, f), 0))\n",
      "    for f in _BS_POOL_FIELDS                        # tmp_free(g->pool)\n        setfield!(g, f, getfield(g, f))\n"),
    m("BAGGAP1-F13 free_graph does not empty the arrays sized after refining (aimed by T: isempty(canon), vnum, lnum)", S,
      "    for f in _BS_POOL2_FIELDS                       # tmp_free(g->pool2)\n        setfield!(g, f, similar(getfield(g, f), 0))\n",
      "    for f in _BS_POOL2_FIELDS                       # tmp_free(g->pool2)\n        setfield!(g, f, getfield(g, f))\n"),
    m("BAGGAP1-F14 free_automaton keeps the state array (aimed by T free_automaton: isempty(aut.state))", S,
      "    aut.state = Int[]                               # tmp_free(aut->state)\n", "    aut.state = aut.state                           # tmp_free(aut->state)\n"),
    m("BAGGAP1-F15 free_automaton resets the state count (aimed by T: states == 3 afterwards)", S,
      "    aut.state = Int[]                               # tmp_free(aut->state)\n", "    aut.state = Int[]                               # tmp_free(aut->state)\n    aut.states = 0\n"),
]
