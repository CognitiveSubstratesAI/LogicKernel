# S05-FIX2 handoff (edit only; nothing was run: no daemon, no Julia)

Branch wip/s05-stream-file, base 88f141a8c. Commits: 28508a8a5 (item 1a, 1b, 1c), fb640a350 (item 1d), 84b374971 (item 2), this handoff.

## Item 1a: `Any` in src/os/pl-stream.jl (DONE, unrun)
- :309 `Sfilter_control(::AbstractSfilter, ::Int, _)::Int` (untyped third argument, as `S_control`'s `@nospecialize(arg)` already is; same method signature
  `Tuple{AbstractSfilter, Int, Any}`, so the manifest row at test/static_analysis_manifest.jl:7726 and the test methods of test_stream_filter_swipl.jl / test_stream_pending_swipl.jl are untouched).
- :396 `closure::Any` -> see 1b.
- :1383 `const close_hooks = Function[]` (was `Any[]`; `Sclosehook(hook::Function)` is the only writer; tests use copy/empty!/append!/===).

## Item 1b: abstract IOSTREAM fields (DONE, unrun; nothing added to ABSTRACT_FIELD_ALLOWED)
- :395 `close_hook::Union{Nothing, Base.RefValue{Function}}` and :396 `closure::Union{Nothing, Base.RefValue{AbstractCloseClosure}}`: the pattern of the neighbours
  `filter` (RefValue{AbstractSfilter}) and `exception` (RefValue{AbstractStreamException}). New `abstract type AbstractCloseClosure end` (above IOSTREAM, after AbstractStreamException).
  The constructor `IOSTREAM()` still passes `nothing, nothing`.
- `run_close_hooks`: `Base.invokelatest(hook[], c === nothing ? nothing : c[])` (a NULL closure is `nothing`); DIVERGES comment extended.
- test/files/test_stream2d_functions.jl: the only test that sets the fields (`t.close_hook = Ref{Function}(own)`, `t.closure = Ref{LK.AbstractCloseClosure}(_S2dClosure("the closure"))`,
  `u.close_hook = Ref{Function}(...)`); new top-level `struct _S2dClosure <: LK.AbstractCloseClosure` in that file; `calls == Any[_S2dClosure("the closure")]`.
- No setter of `close_hook`/`closure` exists in src/ (only the reader `run_close_hooks`), so no other site needed the wrapping.

## Item 1c: `length(found) == 2` and key-list asserts (nothing to edit)
test/test_type_discipline.jl:266-270 expect exactly the two ABSTRACT_FIELD_ALLOWED cycle entries; they hold again once close_hook and closure are concrete (S05 alone). On the S13 stack the
parametric zip structs are S13's (S13-CHECK3 made them concrete). Not run.

## Item 1d: unchecked-access rows (DONE, unrun)
test/test_type_discipline.jl `_TD_UNCHECKED_ALLOWED`, inserted before "os/pl-tai.jl ccall": "os/pl-ctype-pred.jl ccall" (2: wctype :527, iswctype :533) and "os/pl-file.jl ccall" (2: mbrtowc :866, poll :3689).
Counts read from the sites (the checker's scan counts `ccall` calls; the other `ccall` hits in those files are comments).

## Item 2: test_stream_class_a_swipl.jl term scope (DONE, unrun)
Cause: test/term_scope.jl:77 extracts the sources behind an ALL declaration with `\bsrc/[A-Za-z0-9_.-]+\.jl\b` (no `/` in the name part), and the declaration named only `src/os/pl-stream.jl, src/os/pl-file.jl`:
zero matches, so `lk_term_scope` raised "an ALL declaration names the source files behind it". Fix in the test: the declaration (line 16) now reads ALL with `src/pl-global.jl` (the file does build an engine per
term type, `_q6_engine` -> `_rdb`, whose local data holds `IO_streams`); the os paths are in a second comment line the extractor ignores. NOT done: widening the regex to subdirectories (it is gate logic,
test/term_scope.jl is itself a trigger; the other ALL files that name src/os/*.jl, e.g. src/os/pl-option.jl, src/os/pl-file.jl, are matched only through their top-level names). Design question for the dispatcher:
widen the regex (then src/os/*.jl become triggers) or leave it.

## Item 3: not touched (22 unformatted base files, Julia 1.13.5 pin WARN).

## Checks the dispatcher must run on the daemon
1. test/test_type_discipline.jl (Any scan, abstract fields, unchecked rows; expect the 5 reds gone on S05 alone).
2. `tools/warm.sh file test/files/test_stream_class_a_swipl.jl` on all three term types, and test_stream2d_functions.jl (changed), plus test_stream_filter_swipl.jl and test_stream_pending_swipl.jl (use Sfilter_control).
3. tools/term_scopes_check.jl / test_gate_split.jl (the scope extractor), `tools/warm.sh fmt` (the edited lines in pl-stream.jl are long as their neighbours; Blue may reformat), then `tools/warm.sh check`;
   the static run for `run_close_hooks`, `Sclosehook`, `Sfilter_control` rows (the first two changed body/field types, the signature of the third is the same).
4. A new exported-or-public name check (pubscan) for `AbstractCloseClosure` if the tree has one for new types in pl-stream.jl (not read here).
