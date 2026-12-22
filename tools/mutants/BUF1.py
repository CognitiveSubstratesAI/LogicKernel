# ORIGINAL: BUF1's mutant list: the code is a port of pl-buffer.c (growBuffer, the string-buffer stack) and pl-segstack.c next_chunk_size
# (swipl-devel 18168e629eab), src/os/pl-buffer.jl and src/pl-segstack.jl; no swipl-devel counterpart of the list.
# tools/mutants/BUF1.py: 39 mutants (two marked equivalent: BUF1-G11, BUF1-P5), run ONCE in CI (locally: tools/mutate.sh run-in-tree for one mutant being debugged). Format of
# tools/mutants/ALLOC1.py: `m(id, file, old, new, targets)`; `equivalent=` (file:line reason) marks one that no test can kill.
# TARGETS (audit D-0238): the only test file that exercises the new code is test/core_lang/test_buf1_swipl.jl: no kernel function calls the
# buffer family or next_chunk_size (evidence/BUF1/table.md), so no other test reaches the mutated lines. The kill row of each mutant is named
# in its id; every KILL is by reading the test against the code (nothing was run: the verdicts are the battery's).
# NOT in the list: `sz *= 2` -> `sz *= 1` (the doubling loop would not end: a loop without end, not a kill) and `sz < 512` -> `sz <= 512` (a size of
# 512 is set to 512: the same value, no mutant at all).
# Every `old` was counted EXACTLY once in its file (python3 -I, src.count(old) == 1) at the tip of wip/alloc1; `new` != `old`; no duplicate id.
BUF = "src/os/pl-buffer.jl"
SEG = "src/pl-segstack.jl"
T = ["test/core_lang/test_buf1_swipl.jl"]
TARGETS = T


def m(id, file, old, new, targets=T, equivalent=None):
    d = dict(id=id, file=file, old=old, new=new, targets=targets)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("BUF1-G1 growBuffer: the minimum block is below 256 (KILL growBuffer: a static array of 100 asked for 61 more grows to 512)", BUF,
      "    if sz < 512\n", "    if sz < 256\n"),
    m("BUF1-G2 growBuffer: the minimum block is 256 (KILL growBuffer: length 512 after the first growth; Buffer: 512 after growBuffer!(b, 101))", BUF,
      "        sz = 512 ", "        sz = 256 "),
    m("BUF1-G3 growBuffer: a buffer with exactly minfree free bytes grows (KILL growBuffer: max - top == 60 keeps the static array)", BUF,
      "    if osz - top >= minfree\n", "    if osz - top > minfree\n"),
    m("BUF1-G4 growBuffer: the block triples (KILL growBuffer: 512 -> 1024 for 40 + 900, 2048 for 1001)", BUF,
      "        sz *= 2\n", "        sz *= 3\n"),
    m("BUF1-G5 growBuffer: the doubling stops one byte late (KILL growBuffer: 40 + 472 == 512 stays 512)", BUF,
      "    while top + minfree > sz\n", "    while top + minfree >= sz\n"),
    m("BUF1-G6 growBuffer: a block grown from the static array is never mapped (KILL growBuffer: 20000 and 40000 are mapped, v.mmapped)", BUF,
      "        b.mmapped = sz + SA_OFFSET >= MMAP_THRESHOLD\n", "        b.mmapped = false\n"),
    m("BUF1-G7 growBuffer: the mapped threshold is doubled (KILL growBuffer: the block of 32768 asked for is mapped, v.mmapped, and its length is in pages)", BUF,
      "        b.mmapped = sz + SA_OFFSET >= MMAP_THRESHOLD\n", "        b.mmapped = sz + SA_OFFSET > 2 * MMAP_THRESHOLD\n"),
    m("BUF1-G8 growBuffer: the static array's last byte is not copied (KILL growBuffer: b.data[1:100] == 1:100)", BUF,
      "copyto!(nb, 1, b.static_buffer, 1, osz)", "copyto!(nb, 1, b.static_buffer, 1, osz - 1)"),
    m("BUF1-G9 growBuffer: a heap block is sized as a static one (tmp_nalloc, never the realloc size) (KILL growBuffer: the mapped block grown again is twice its size in pages)", BUF,
      "        sz = tmp_nrealloc(b.mmapped, sz)\n", "        sz = tmp_nalloc(sz)\n"),
    m("BUF1-G10 growBuffer: the mapped flag of a grown heap block never turns on (KILL growBuffer: u grown past the threshold is mapped)", BUF,
      "        b.mmapped = b.mmapped || sz + SA_OFFSET >= MMAP_THRESHOLD\n", "        b.mmapped = b.mmapped\n"),
    m("BUF1-G11 growBuffer: the mapped flag of a grown block is dropped when it was mapped (EQUIVALENT: a mapped block is grown to a larger size, so sz + SA_OFFSET >= MMAP_THRESHOLD holds again)", BUF,
      "        b.mmapped = b.mmapped || sz + SA_OFFSET >= MMAP_THRESHOLD\n", "        b.mmapped = sz + SA_OFFSET >= MMAP_THRESHOLD\n",
      equivalent="src/os/pl-buffer.jl:growBuffer!: tmp_nrealloc returns at least sz, sz >= osz and a mapped block has osz + SA_OFFSET >= MMAP_THRESHOLD"),
    m("BUF1-E1 emptyBuffer: a block of exactly the discard size is kept (KILL Buffer: emptyBuffer!(b, 512) on a 512 block returns to the static array)", BUF,
      "    if length(b.data) < discardsize\n", "    if length(b.data) <= discardsize\n"),
    m("BUF1-E2 addMultipleBuffer: a buffer with exactly the free room grows (KILL addMultipleBuffer: 8 bytes into the 8 byte static array stay static)", BUF,
      "    if length(b.data) - b.top < len\n", "    if length(b.data) - b.top <= len\n"),
    m("BUF1-P1 popStringBuffer: a depth with two bits set frees the chunk instead of a power of two (KILL popStringBuffer: the chunk of 8 entries is freed at top 8, the one at 4 is kept)", BUF,
      "count_ones(stack.top) == 1 && stack.top > 4", "count_ones(stack.top) == 2 && stack.top > 4"),
    m("BUF1-P2 popStringBuffer: the chunk of 4 is freed too (KILL popStringBuffer: 4 is a power of two but not above 4, st.buffers[3] stays)", BUF,
      "stack.top > 4", "stack.top >= 4"),
    m("BUF1-P3 popStringBuffer: the discard limit is shifted one more (KILL popStringBuffer: i = 1 keeps its 1024 block only with 4096 >> 1 == 2048)", BUF,
      "BUFFER_DISCARD_ABOVE >> i", "BUFFER_DISCARD_ABOVE >> (i + 1)"),
    m("BUF1-P4 popStringBuffer: the limit is 0 from the second entry (KILL popStringBuffer: entry 1 keeps its block)", BUF,
      "i > 16 ? 0", "i > 1 ? 0"),
    m("BUF1-P5 popStringBuffer: the limit is 0 only from the 18th entry (EQUIVALENT: 4096 >> i is 0 from i = 13 on, so for i = 14..17 both give 0, and no block is smaller than 1)", BUF,
      "i > 16 ? 0", "i > 13 ? 0",
      equivalent="src/os/pl-buffer.jl:popStringBuffer: BUFFER_DISCARD_ABOVE >> i == 0 for i >= 13"),
    m("BUF1-P6 popStringBuffer: `allocated` keeps one entry too many after a chunk release (KILL popStringBuffer: st.allocated == 7 at top 7)", BUF,
      "        stack.allocated = stack.top\n", "        stack.allocated = stack.top + 1\n"),
    m("BUF1-P7 popStringBuffer: the release loop skips the entry at top (KILL popStringBuffer: es[8] is a NULL block after the release)", BUF,
      "        while i >= stack.top\n", "        while i > stack.top\n"),
    m("BUF1-S1 allocNewStringBuffer: the limit is one chunk later (KILL the 2^20 - 1 limit: the 2^20-th entry is refused with an ErrorException)", BUF,
      "    if k >= MAX_LG_STACKED_STRINGS\n", "    if k > MAX_LG_STACKED_STRINGS\n"),
    m("BUF1-S2 allocNewStringBuffer: a chunk of twice the entries (KILL the string stack: [length(st.buffers[k]) for k in 1:3] == [1, 2, 4])", BUF,
      "        nelem = 1 << k\n", "        nelem = 2 << k\n"),
    m("BUF1-S3 allocStringBuffer: at top == allocated a kept entry is looked up, and there is none (KILL the string stack: the first allocation takes entry 1 of an empty chunk list and errors)", BUF,
      "    if stack.top < stack.allocated\n", "    if stack.top <= stack.allocated\n"),
    m("BUF1-S4 allocStringBuffer: the tripwire fires below it (KILL tripwire: tripwire 3, tops 1 and 2 write nothing)", BUF,
      "    if stack.top == stack.tripwire\n", "    if stack.top <= stack.tripwire\n"),
    m("BUF1-S5 allocStringBuffer: the tripwire message names the top (KILL tripwire: the text pins 'at 3.')", BUF,
      "\"String stack reached tripwire at \", stack.tripwire,", "\"String stack reached tripwire at \", stack.top + 1,"),
    m("BUF1-S6 currentBuffer: the stack with one entry has none (KILL findBuffer: currentBuffer of a stack of 1 is the entry)", BUF,
      "    if stack.top != 0\n        return _string_stack_entry", "    if stack.top != 1\n        return _string_stack_entry"),
    m("BUF1-F1 findBuffer: BUF_STACK is not read (KILL findBuffer: BUF_STACK takes an entry, BUF_DISCARDABLE the one buffer)", BUF,
      "    if (flags & BUF_STACK) != 0\n        sb = allocStringBuffer", "    if (flags & BUF_STACK) == 0\n        sb = allocStringBuffer"),
    m("BUF1-F2 findBuffer: the entry is not stamped with its frame (KILL findBuffer: frame == 100; mark / release: the frames 10, 20, 30)", BUF,
      "        sb.frame = frame\n", "        sb.frame = 0\n"),
    m("BUF1-F3 findBuffer: a discardable buffer with a NULL base is emptied, not initialised (KILL findBuffer: the first call leaves the static array)", BUF,
      "        if isNullBuffer(b)\n            initBuffer!(b)", "        if isStaticBuffer(b)\n            initBuffer!(b)"),
    m("BUF1-F4 findBuffer: the discardable buffer keeps blocks up to four times the limit (KILL findBuffer: a block of 8192 is released when emptied)", BUF,
      "emptyBuffer!(b, BUFFER_DISCARD_ABOVE)", "emptyBuffer!(b, 4 * BUFFER_DISCARD_ABOVE)"),
    m("BUF1-F5 buffer_string: the NUL is not copied (KILL buffer_string: top == 6 and the last byte 0x00)", BUF,
      "push!(copy(s), 0x00)", "copy(s)"),
    m("BUF1-F6 unfindBuffer: any buffer is taken as the top one (KILL unfindBuffer: the buffer under the top is refused with the OOPS line)", BUF,
      "b === sb.buf", "true"),
    m("BUF1-F7 unfindBuffer: BUF_STACK is not read (KILL unfindBuffer: the discardable flag is not handled, false)", BUF,
      "    if (flags & BUF_STACK) != 0\n        sb = currentBuffer", "    if (flags & BUF_STACK) == 0\n        sb = currentBuffer"),
    m("BUF1-R1 PL_release_string_buffers_from_mark: pops down to one below the mark (KILL mark / release: top == 2 after the release to mark 2)", BUF,
      "fb.string_buffers.top > mark", "fb.string_buffers.top >= mark"),
    m("BUF1-R2 release_string_buffers_from_frame: a frame equal to the offset stays (KILL mark / release: offset 30 releases the entry of frame 30)", BUF,
      "sb.frame >= offset", "sb.frame > offset"),
    m("BUF1-C1 next_chunk_size: a chunk after an allocated one is three times it (KILL next_chunk_size: next_chunk_size(1024, 1) == 2048)", SEG,
      "last_size * 2", "last_size * 3"),
    m("BUF1-C2 next_chunk_size: four units that fill 1024 exactly double it (KILL next_chunk_size: (0, 256) == 1024)", SEG,
      "size < 4 * unit_size", "size <= 4 * unit_size"),
    m("BUF1-C3 next_chunk_size: a zero last chunk is an allocated one (KILL next_chunk_size: (0, 1) == 1024)", SEG,
      "if last_size > 0", "if last_size >= 0"),
    m("BUF1-C4 next_chunk_size: the first chunk is 512 (KILL next_chunk_size: (0, 1) == 1024)", SEG,
      "    size = 1024\n", "    size = 512\n"),
]
