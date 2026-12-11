# READ1 handoff: pl-read.c / pl-trie.c gap names (swipl-devel 18168e629eab)

Lane ~/code/lk-lane-read1, branch wip/read1 (on main 803b4dba6). Never pushed. No Julia process was run: every file below is
written from the code and read statically; the gate decides.

## Commits
- 4ffef3e3a UPSTREAM: pl-read.c free_read_data, discard_pframe (src/pl-read.jl)
- 66f597c6e TEST: test/core_lang/test_read1_swipl.jl, tools/mutants/READ1.py (27 mutants), cost rows (pkgtest 3.0, unit 4.0),
  manifest rows (free_read_data, discard_pframe; must_not_allocate false)

## Gap names (gapscan, cache 11:27) and what became of each
pl-read.c (3): free_read_data, need_unlock, discard_pframe. pl-trie.c (4): print_key, print_keys, move_buffer, grow_codes.
Dedup: `git grep -nw` over HEAD and the ten wip/* branches: no definition or `# PORT:` marker of any of the seven; the only hits are
comments (free_read_data: GC; discard_pframe: no atom locks; grow_codes in the trie_compile_state DIVERGES note). No duplicates.
- free_read_data: PORTED (the buffers back to init_read_data's state; Julia's GC frees the memory). Called on the retry and the
  exit of read_term_from_stream, at the end of atom_to_term and in pl_read2 (the other readers left for a later piece:
  pl_raw_read2 builds no rd it frees, read_clause has several exits).
- discard_pframe: PORTED (PF_COMPOUND drops the functor reference; no `unlock` flag exists). complex_term's failed_rc now pops and
  discards every frame as upstream's popSegStack loop.
- need_unlock: SKIPPED. It writes `rd->locked`, an atom reference count's slot; read_data has no `locked` field (listed NOT PORTED in
  its header, atom GC) and a field nothing reads would be a struct change (constructor arity at init_read_data and the tests) for no
  behaviour. Left for a later piece, with the atom locks.
- print_key, print_keys: SKIPPED, inside `#if 0 /* debugging help */` upstream (not compiled); needs print_val. TRIE1 reached the
  same (lk-lane-trie1 evidence/TRIE1/state.md:14, TRIE2/handoff.md:13).
- move_buffer: SKIPPED, TmpBuffer (a static-part buffer moved into a heap-allocated trie_gen_state); the kernel's trie_gen state
  holds Julia vectors with no static part, nothing to move (TRIE2/handoff.md:12).
- grow_codes: SKIPPED, the sizing pass of trie_compile_state does not exist (one pass into vectors, DIVERGES on `trie_compile_state`,
  src/pl-trie.jl:3300).
gapscan still lists the four trie names and need_unlock (no marker written for a name with no definition: the repo writes a
`# PORT:` only above a definition).

## Static re-read
- `free_read_data(rd::read_data)::Nothing` and `discard_pframe(f::pframe)::Nothing`: no `where` clause, so no where-binding trap.
- Constructor arities in the test: `variable` 7, `pframe{T}` 22 (as complex_term's start_frame), `cterm_state{T}` 5, `out_entry` 2,
  `op_entry{T}()` 0 (src/pl-read.jl:271), `read_data` untouched.
- Callees exist: init_term_stack (:2533), PF_COMPOUND, clearBuffer, alloc_term, read_term (:4387), atom_to_term,
  PL_exception(ld, 0) (as test_read_dict_swipl.jl:806), PL_ATOM (SWI-Prolog.jl:115).
- mutchk: `27 mutants bad 0 union==TARGETS True`. 21 have kills, 6 are `equivalent=` (the calls: rd and the failed frames are locals
  nothing reads after). The commit message of 66f597c6e says 20/7: the file's 21/6 is right.
- Expected values: the four atom_to_term rows are swipl 10.1.20's (queried 2026-12-11, listed in the test header); the white-box
  rows are the C's.

## Risk spots (nothing was run)
1. The test builds a booted `PL_global_data{T}()` per row (six of them) and calls `read_term` / `atom_to_term` on it directly; no
   other unit test calls those two directly, they run under a loaded database. If `read_term` needs more than init_read_data gives,
   the "after a real read_term" testset errors; atom_to_term rows use the same path as term_to_atom/2.
2. The premise `length(rd.vt.var_buffer) == 2` after `foo(X, Y, X).`: read_term does not reset the table (grep: no empty! of var_buffer
   outside free_read_data), so X and Y are the two records.
3. `rd._rb.size == 0` after free: clearBuffer re-allocates when size == 0 (tested: clearBuffer after free gives 256).
4. Wiring: free_read_data(rd) sits after the last use of rd on each wired path (exit of read_term_from_stream after
   PL_close_foreign_frame; the retry before `continue`); a later piece reading rd after those lines would find it emptied.
5. discard_pframe sets `compound_functor = nothing` on frames popped on failure only; success paths pop with `frame = pop!(stack)`.
6. Manifest rows say must_not_allocate false: the first allocates (`UInt8[]`), the second does not but was not measured.
