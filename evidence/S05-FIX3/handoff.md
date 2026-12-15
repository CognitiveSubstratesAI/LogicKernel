# S05-FIX3 handoff

Branch wip/s05-stream-file, base 1492ab18f. Logs: ~/backups/lk-reports/s05fix3_*. Daemon: the lane's own, never restarted. Nothing pushed.

## Red 1: test_stream_class_a_swipl.jl (was 36 fail + 33 error): GREEN 185/185 on reference, alt, alt_interned
Side wrong: the rows. Each port shape is a documented DIVERGES and the C agrees with the port's meaning (pin 18168e629eab, pl-stream.c):
- Sgetttysize (2208): writes *cols/*rows, rc 0 or -1 -> port `(rc, cols, rows)`; rows now `(0, 640, 480)` and `(-1, 0, 0)`.
- get_mode (3596): `*mp = m`, true/false -> port `(ok, mode)`; rows now `(true, 0o777)` / `(false, 0)`.
- Sopen_buffer (4485) takes a static IOSTREAM the port does not need: rows call `Sopen_buffer(buf, 8)`.
- Scontrol_pipe/Scontrol_memfile: `arg` is the `int*`/`int64_t*` -> `Ref{Int64}`; rows pass a Ref (the `nothing` rows are gone: C has no NULL-arg case).
- Scontrol_pipe GETFILENO of an IOBuffer: port answers -1 and leaves arg alone; the row said 0 with arg -1. C's `fileno(fp)` of a stream without a descriptor
  stores -1 and answers 0, so the port differs; kept (test_stream2_functions.jl:266 and test_stream2d_functions.jl:75 already pin -1, and S__fileno / Sfileno read -1
  either way); the row follows the port, the DIVERGES comment of Scontrol_pipe (src/os/pl-stream.jl:2781) says so.
The 8 minutes of "standard streams": NOT the test's setup and not the engine's steady state. Hypothesis: first `_RDB()` of a term type in a daemon pays the compile of the
engine boot. Test: a throw-away probe file timing `_rdb(...)` twice on alt, after the earlier run: first 0.23 s, second 0.24 s. Re-run of class_a: the term type that ran first
paid it again (reference 3m50 / alt_interned 3m19, because the edit of pl-stream.jl invalidated the compiled engine under Revise), alt 3.1 s (compiled by the probe).
Cold cost of a fresh daemon, once per term type; no change made.

## Red 2: SIO_GETFILENO (test_stream2d_functions.jl): GREEN 153/153 x3
Side wrong: the port. C Scontrol_file/Scontrol_pipe store the descriptor number (`*p = fd`, `fileno(fp)`). src/os/pl-stream.jl:2792-2794 read `rawfd.fd`, a FieldError on Julia 1.13.4
(RawFD is primitive). Now `fdnum = Int64(Base.cconvert(Cint, rawfd))` (the idiom of src/os/pl-files.jl:754). The tests' own `Base.fd(file).fd` is the same flaw: test_stream2d_functions.jl:67
and test_stream2_functions.jl:261 (not in the brief, found by running the dependent file: 375 pass / 3 fail before, 378/378 x3 after) now use `Int64(Base.cconvert(Cint, Base.fd(file)))`.

## Red 3: test_stream_filter_swipl.jl (16 fail): GREEN 246/246 (the file is not term-generic: one run)
Not bisected against 88f141a8c: the C decides. pl-stream.c Snew (3582) runs `s->fileno = S__fileno(s)`, which calls the control function with SIO_GETFILENO once at creation; Sfileno itself only
returns the cached `s->fileno` (3907-3917) and asks no one. The port does the same (pl-stream.jl:1426 in the filter Snew, Sfileno cached): port right, rows wrong. `_sf_filter` now checks that the log is
exactly ["control2"] after Snew and empties it (sf-rows then count calls after creation); this cleared 13 of the 16. The other 3 were rows of their own, also the rows' fault:
- f09 :351 `Ssize(parent) == -1` for an empty read memory file: C Scontrol_memfile SIO_GETSIZE stores `mf->here` (4256), 0 -> row now 0.
- f10 :367/:372 parent byteno 0: Sgetc is `S__updatefilepos_getc(s, Snpgetc(s))` (SWI-Stream.h), S__fupdatefilepos_getc (907-917) does `p->byteno++` -> (5,2,2,5); comment corrected.

## Commits
83fd9cd41 FIXED: Scontrol_pipe RawFD + filter rows; 71027c12d FIXED: class_a rows; the next commit: test_stream2_functions.jl RawFD row + this handoff.

## Not done / left
`tools/warm.sh fmt`: "no changed .jl file" (it works on files differing from HEAD; the edits were committed first). `tools/warm.sh check`: see the report. test/term_scope.jl regex untouched; no ABSTRACT_FIELD_ALLOWED / ANY_ALLOWED change.
