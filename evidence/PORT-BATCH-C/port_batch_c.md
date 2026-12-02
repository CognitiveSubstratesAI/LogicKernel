# PORT-BATCH-C state (worktree ~/code/lk-batchC, branch wip/batch-c from wip/integ-3 50620581). No Julia run, no push.
(The brief's ~/backups/lk-reports/port_batch_c.md could not be written: the 150k cap hook allows writes under /evidence/ only. Copy this file there.)

## Target 1: core_text/test_text.pl (stream encodings) -- COMMITTED 7915ec46 [WIP, unrun]
The current blocker in RESULT_88b83b5e.md is open/4 with ENC_UTF16LE (kernel_out/core_text__test_text.pl.out is an OLDER run: it shows tmp_file_stream, which is ported now in src/os/pl-files.jl).
The test needs get_code on utf16le/utf16be streams (surrogate rows, tests/core_text/test_text.pl:155-166) via tmp_file_stream + open/4 [encoding(Enc), type(text)].
Changed (pin pl-stream.c put_usc2/put_utf16/get_ucs2/get_utf16/put_code/Sgetcode):
- src/os/pl-stream.jl: new put_usc2, put_utf16 (before put_code), get_ucs2, get_utf16 (before Sgetcode); put_code and Sgetcode take ENC_UTF16BE/LE and ENC_WCHAR (4 native little-endian bytes, sizeof(wchar_t)==4); ENC_ANSI still raises NotPortedError (needs wcrtomb/mbrtowc state); header comment and Scanrepresent message updated.
- src/os/pl-file.jl (openStream, ~line 1046): refuses only ENC_ANSI now.
- test/files/test_stream_swipl.jl: refusal testset is ENC_ANSI only; new testset "UTF-16 (both byte orders) and wchar" (bytes written, codes read, lone trail / lead without trail / EOF cases, surrogate not written).
- test/files/test_seek_swipl.jl: rows t21/t22 (get_code on unicode_be) leave _SEEK_REFUSED (2 refused, 97 compared); docs/architecture.md SEEK checklist text and the NOT PORTED line (~3963) updated.
- test/files/test_open_close_swipl.jl: utf16le and wchar_t leave the "refusals by name" list (text/ENC_ANSI stays).
- test/static_analysis_manifest.jl: rows for get_ucs2, get_utf16, put_usc2, put_utf16.
Julia steps owed: warm.sh fmt + check; test_stream_swipl.jl, test_seek_swipl.jl, test_open_close_swipl.jl on all three term types; test_type_discipline; then test_text.pl through the upstream harness (other rows may still fail; the older run showed atom_concat:attvar#4 instantiation_error). The SEEK live differential needs the kernel's position bookkeeping to give swipl's t21/t22 lines (r(2,'$stream_position'(2,1,0,4),25958) and 2-25958): verify charno = byte/unit.
Mutant rows (tools/mutants/*.py) NOT written: a battery for put_utf16/get_utf16/get_ucs2 is owed (TARGETS: test_stream_swipl.jl, test_seek_swipl.jl, test_open_close_swipl.jl, plus the test_text.pl runner).

## Target 2: db/test_jit.pl `indexed(L)` -- UNCOMMITTED edits in the worktree (agent hit the 150k cap before the commit)
The data side was already ported (src/pl-index.jl unify_index_pattern(def) -> Vector{index_property}); missing: the dict term and PL_put_dict (not in the kernel).
Uncommitted edits present in ~/code/lk-batchC (git status shows src/pl-dict.jl, src/pl-index.jl):
- src/pl-dict.jl: new PL_put_dict(ld, t, tag::Union{Nothing,word}, len, keys::Vector{word}, values::term_t), placed before pl_dict_create3_va (port of pl-fli.c PL_put_dict: functor, tag cell, value/key pairs via _cell_link!, dict_order, duplicate_key error, gTop -= size).
- src/pl-index.jl: index_property gets a last field `size::Int`; new sizeofClauseIndex (the kernel's own count, DIVERGES documented); unify_clause_index fills it; appended NUM_INDEX_KEYS, init_index_keys, put_args, unify_index_property (the 8-key dict tagged hash) and unify_index_pattern(ld, def, value)::Bool (the list of dicts).
NOT DONE (the python edit that the cap hook blocked):
1. src/pl-proc.jl, `$get_predicate_attribute` branch `k == sym_key(mk_sym(T, :indexed))` (~line 3117): replace the `throw(NotPortedError{T}(key, "indexed(L): the Prolog dict of an index property", "R3"))` with `return unify_index_pattern(ld, def, value) ? FTRUE : FFALSE`; drop the first sentence of the DIVERGES comment above the function (the one starting "`indexed` is refused by name").
2. src/pl-index.jl header (line ~29): "the memory reports sizeofClauseIndex/sizeofClauseIndexes" -> "the memory report sizeofClauseIndexes (sizeofClauseIndex is the kernel's own count)".
3. static_analysis_manifest.jl rows (near lines 765 and 3672 where unify_index_pattern / add_deep_indexes! rows are): PL_put_dict, sizeofClauseIndex, init_index_keys, put_args(ld, term_t, Vector{Int}), unify_index_property, unify_index_pattern(ld, def, term_t).
4. Tests: test/db/test_jit.jl tests the data API only; add a Prolog-level row `predicate_property(d(_,_), indexed(L))` reading I.arguments, I.realised, I.position (test_jit.pl uses `Dict.arguments`, `I.realised == true`, `I.position == []`: check the kernel expands functional dot notation in test bodies, else the next blocker is there). Also check any test pinning the old NotPortedError for `indexed` (grep tests/docs for "dict of an index property").
Julia steps owed: fmt, check, all three term types for each touched test file, test_type_discipline.
Unknown: the kernel's `size` value is its own estimate (swipl: bytes of C structs); test_jit.pl does not read it.

## Targets 3 (set_module(program_space(N))) and 4 (engines replay): NOT STARTED (context cap)
Next agent: read the kernel's set_module code (pl-modul.jl / pl-proc.jl), the pin's pl-modul.c / pl-srcfile.c / pl-proc.c program_space accounting (`git -C ~/dev-zone/swipl-devel show 18168e62:src/<file>`; the dev-zone checkout HEAD is cf6960c2, not the pin), tests in ~/dev-zone/swipl-devel/tests/core_lang/test_limit.pl (the output shows 2 of 8 rows pass before the NotPortedError). STOP and report if the kernel has no clause byte size (note: the kernel has sizeofClause(n)=8+n words and sizeof_predicate, its own counts, not C bytes). Engines: wip/replay-th1 0414e0c0 and th1_design.md / th1_diff_1110.md in ~/backups/lk-reports; replay only if it merges without a design decision.

## Notes
- Upstream tests live under ~/dev-zone/swipl-devel/tests/<dir>/. The pin's C is read with `git show 18168e62:src/...`.
- Commit hook: an UPSTREAM subject must END with `(swipl-devel 18168e62)`; `[WIP, unrun]` goes in the body.
- A recursive grep over src with an identifier-like pattern is blocked by the CODEMAP hook: use a file-scoped grep.
- pubscan 50620581..HEAD NOT YET RUN: owed before hand-over.
- No daemon used or started; none is held by this step.
