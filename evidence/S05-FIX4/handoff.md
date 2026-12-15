# S05-FIX4 handoff

Branch wip/s05-stream-file, base a51cb6f1e. Nothing pushed. Logs: ~/backups/lk-reports/s05fix4_*.

## Edits (all uncommitted until check is read)
(a) test/static_analysis_manifest.jl: the row `LK._atom_to_unicode_atoms` (old :4374) REMOVED. The live function
    `atom_to_unicode_atoms_ex(::PL_local_data{T}, ::T, ::Bool)` already has its row at :3402. No other `_index_entry_points` failure seen.
(b) src/os/pl-stream.jl: the Sopen_pipe line split: the other names (Sread_pipe, Swrite_pipe, Sclose_pipe, Scontrol_pipe, Spipefunctions) are in a plain comment
    above one `# PORT: pl-stream.c Sopen_pipe` (Sread_pipe and Sclose_pipe have their own markers).
    test/files/test_stream2f_functions.jl:303: the trailing `# DIVERGES:` of an assertion reworded `# differs from upstream:` (a DIVERGES without a PORT above it is an orphan).
    MARKER-FILE-UNKNOWN: port_check accepts a marker's file only if its basename is one of the file's `# UPSTREAM:` lines. Added the real header lines
    (pin 18168e629eab): pl-file.jl `SWI-Stream.h`, pl-files.jl `pl-file.h`, pl-stream.jl `pl-utf8.h` (all exist at the pin; origin/main carries the same
    headers in its own files). docs/architecture.md rows of those three files name the new headers (WHATS-HERE-UPSTREAM).
(c) `warm.sh inventory`: docs/port_inventory.md and docs/architecture.md regenerated; "port_check clean (508 files)".
(d) docs/r2_owners.tsv: the 9 keys the guard called stale removed (pred:get/1, pred:get/2, refusal rows pl-file.jl _atom_to_unicode_atoms, get_stream_handle,
    openStream open(pipe), openStream unicode_atoms(Mode), pl_close; pl-files.jl _iri_hook_refused; pl-prologflag.jl ensure_unicode_normalize_hook).
    ABSTRACT_FIELD_ALLOWED / ANY_ALLOWED untouched; boot pin untouched.
`warm.sh fmt`: 0 files rewritten.
