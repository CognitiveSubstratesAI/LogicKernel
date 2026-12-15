# S05-GATE handoff

Branch wip/s05-stream-file, tip at start e94af81fa (this handoff is the only commit added). Daemon: this lane's own, started plain
(`tools/warm.sh start`, unit logickernel-warm-ef09574f), idle exit 3600 s. Manifest.toml was missing: copied from ../lk-lane-dterm3 (identical
Project.toml, gitignored). home/ built with `build_home(home_dir())` through `warm.sh send` (gitignored). Logs: ~/backups/lk-reports/s05gate_*.

## Stages
1. `tools/warm.sh fmt`: "fmt: no changed .jl file" (it formats only files differing from HEAD; the tree was clean). Nothing to commit. The 22 unformatted
   base files are untouched (log s05gate_fmt.log).
2. Per-file runs (`warm.sh file`, no impl; a file that is term-generic runs once per type: reference, alt, alt_interned). No SKIP/Warning line in any log.
   - test/files/test_stream_class_a_swipl.jl: RED, 435 pass / 36 fail / 33 error (12 fail + 11 error per term type, the same on all three), 17m27s
     (s05gate_file_class_a.log). It now LOADS and runs on all three types (the S05-FIX2 declaration fix works). The reds are in the file's own rows, written
     unrun (its header says so) and never executed before: not caused by S05-FIX2.
       * :109/:111/:116 `Sgetttysize(s) == (Int16, Int16)`: the port answers `Tuple{Int,Int16,Int16}` (pl-stream.jl:2565); :174-180 `get_mode("755") == 0o777`
         etc.: the port answers `Tuple{Bool,Int}` (:2718); :183 `Sopen_buffer(::IOSTREAM, ::Vector{UInt8}, ::Int)`: the port is `Sopen_buffer(buf, size)` (:2507);
         :252-258 `Scontrol_pipe(::Sjulia_io, ::Int, ::Nothing)` and :287-291 `Scontrol_memfile(::memfile, ::Int, ::Nothing)`: the port takes `Base.RefValue{Int64}`
         for the argument (:2785 / :2473), the rows pass `nothing`.
       * The `standard streams` testset takes 8m23s on alt and alt_interned (12 s on reference): a cost question for the file, not a verdict.
   - test/files/test_stream2d_functions.jl: RED, 450 pass / 3 fail / 6 error (s05gate_file_test_stream2d_functions.log). The FIX2 rows (Sclosehook,
     run_close_hooks: 22 pass; the `Ref{Function}` / `AbstractCloseClosure` rows) are GREEN. The reds: `Scontrol_file(h, SIO_GETFILENO, arg)` at :66-68:
     src/os/pl-stream.jl:2792 `rawfd.fd` raises FieldError, "type RawFD has no field `fd`" on Julia 1.13.4 (RawFD is a primitive type there); the test's own
     `Base.fd(file).fd` (:67) has the same flaw, and `arg[] > 2` fails as -1 (the answer of the raise path). Port bug of the S05 base (STREAM2-D, "nothing run").
     Likely fix: `Int64(Base.cconvert(Cint, rawfd))` in the src and in the test (not applied here).
   - test/files/test_stream_filter_swipl.jl: RED, 212 pass / 16 fail (s05gate_file_test_stream_filter_swipl.log). The failing rows expect an empty `impl.log` or
     `["write","close"]` and get an extra leading "control2" (SIO_GETFILENO = 2, asked through `Sfileno`, pl-stream.jl:970-975, `S_control(s, SIO_GETFILENO, n)`):
     the filter stream's write/read path asks the control function for its file number, which the rows (written before that call existed) do not expect.
     S05 base logic (ENC1/Sfileno), not the FIX2 edit (FIX2 changed only the `Sfilter_control` default method's third argument, same dispatch signature;
     the test's own `Sfilter_control(::XorFilter, ::Int, arg)` still dispatches, which is why "control2" is logged at all). Not bisected against the base tree.
   - test/files/test_stream_pending_swipl.jl: GREEN 67/67 (one pass; the file is not term-generic).
3. test/test_type_discipline.jl: GREEN 57/57 (7m56s; s05gate_type_discipline.log): the five reds S13 listed are gone on S05 alone (Any scan, abstract
   close_hook/closure, `length(found) == 2`, the two unchecked rows).
   `warm.sh term-scopes` (tools/term_scopes_check.jl): PASS, "362 term-generic files: 32 ALL, 330 REFERENCE; 30 triggers" (s05gate_term_scopes.log).
   test/test_gate_split.jl: GREEN 891/891 (5m33s; s05gate_gate_split.log).
4. `tools/warm.sh check`, the Pkg.test-way run, the static rows: NOT RUN (stopped at the stage-2 reds that FIX2 did not cause; `check` would also
   list the 22 base Blue files and Pkg.test-run the reds of the changed test files).

## What the dispatcher does next
The S05-FIX2 edits are verified (type discipline 57/57, term scopes, the FIX2 rows of 2d green). The reds left are S05 base test/port mismatches, to be
fixed in one S05 step (edit, then per-file x3, then check): (a) test_stream_class_a_swipl.jl rows vs the ports' return shapes and argument types
(table above), plus the 8 min testset; (b) pl-stream.jl:2792 and test_stream2d_functions.jl:67 RawFD; (c) test_stream_filter_swipl.jl's "control2" rows
(decide: the rows expect the control call, or Sfileno does not ask a filter). Then fmt of the 22 base files, check, static rows (run_close_hooks,
Sclosehook, Sfilter_control) and pkgtest_way for each changed test file, one at a time.
Open: widen test/term_scope.jl's source regex to subdirectories (FIX2 design question; unanswered).
