# STREAM2-C handoff

Worktree ~/code/lk-lane-stream2, branch wip/stream2, HEAD c5f33c8ea (STREAM2's last commit). NOT pushed. Nothing run
(no daemon, no warm.sh, no Julia). Edit-only.

## STATE
The piece is committed by the dispatcher on wip/stream2 (route (b) of D-1438): the DIVERGES comments and the step text of put_code/Sgetcode state that ENC_ANSI is refused until a locale design exists.

## The piece: UTF-16 and ENC_WCHAR in the stream codec (pl-stream.c)
Written: `put_utf16` (1066), `get_utf16` (1285) as `# PORT:` functions in src/os/pl-stream.jl (put_utf16 before put_code,
get_utf16 before Sgetw), and the ENC_UTF16BE, ENC_UTF16LE and ENC_WCHAR (SIZEOF_WCHAR_T == 4: four bytes of `Int32`,
host order) cases of `put_code` and `Sgetcode`; ENC_ANSI still throws NotPortedError (step text now "ENC_ANSI is not
ported"). File header comment (line 23) and the two DIVERGES lines updated. Manifest rows: get_utf16, put_utf16
(test/static_analysis_manifest.jl, next to get_ucs2/put_usc2).
open/4 (src/os/pl-file.jl:1281) still refuses utf16be/le/wchar_t by name: untouched on purpose (its own piece: the
file-open path, BOM, encoding option).

Tests (all hand-derived from the C logic; no oracle value exists for a direct call):
- NEW test/files/test_stream2c_functions.jl (4 testsets: put_utf16, get_utf16, put_code/Sgetcode on the three
  encodings with position record, the WCHAR end-of-file cases and ENC_ANSI). Header `TERM TYPES PER CHUNK: REFERENCE`.
- test/files/test_stream2_functions.jl: header changed from `ALL — ... src/os/pl-stream.jl` (a gate trigger for every
  chunk) to REFERENCE.
- test/files/test_stream_swipl.jl:146: the refusal pin moves from ENC_UTF16LE to ENC_ANSI.
- test/files/test_seek_swipl.jl: rows t21 and t22 (get_code/2 of a UTF-16BE stream) leave `_SEEK_REFUSED` and are
  compared with the .out (swipl's answers 25958 etc.): refused 4 -> 2, compared 95 -> 97, `_SEEK_UTF16` removed.
- docs/architecture.md SEEK checklist item rewritten (97 of 99).
- tools/mutants/STREAM2.py: STR2C-1..22 (TARGETS_C = the new test, test_seek_swipl, test_stream_swipl); the get_ucs2 and
  put_usc2 mutants STR2-24..30 take TARGETS_OWN + TARGETS_C (the codec calls them); STR2-28's `old` re-fitted (now
  counted once again); all 75 `old` counted once in src/os/pl-stream.jl (python3 -I).

## Remaining in pl-stream.c (judged by what the code does; the list is by upstream name)
Left out on purpose (Julia has its own equivalent or no use for them): S__getiob, Sname, S__lock, Slock, StryLock, Sshare, S__wait, poll,
Sset_exception, Ssetlocale, Sset_filter, Swin*/win_isatty, Sprintf family (Svfprintf, Sfprintf, SfprintfX, Sprintf,
Ssprintf, Ssnprintf, SsnprintfX, Svsprintf, Svsnprintf, Svdprintf, Sdprintf, SdprintfX, Sdprintf_ex), Svfscanf,
Scleanup, SinitStreams (pl-file.jl has its own), Sclosehook/run_close_hooks, STRYLOCK, print_trace.
Still plausible as a next piece (each with a Julia caller or a test-visible effect to decide first): Scontrol_file,
Sread_pipe/Swrite_pipe/Sopen_pipe (pl-file.jl:1329 refuses pipe(Command) by name), S__fileno/Sfileno/file_no
(pl-file.jl:2832 has the standard-stream answer), Sopen_iri_or_file, Sgcclose, unallocStream (pl-stream.jl:1195 has a
Julia version), and ENC_ANSI (mbrtowc/wcrtomb: needs a locale story). Also left out by STREAM2
(S__getiob, Sname, S__lock, Sset_exception, Ssetlocale).

## Unchecked (everything: nothing was run)
- Julia scoping in Sgetcode's ENC_WCHAR branch (`c` assigned inside a `for` nested in the `while true`; written to rely on
  `c` being a local of the while body because the other branches assign it).
- t21/t22 compared on the kernel: relies on Sseek64 with the unit size and Supdatepos counting characters for UTF-16
  streams (the S__seek_update row in test_seek_swipl.jl pins charno = byte / unit); the expected lines are swipl's .out.
- The expected `(2, 1, 3, 6)` of the position row (IOPOS(0,0,1,0,0)): linepos 1 after "a\nb", charno 3, byteno 6.
- `put_utf16` takes `be` and ignores it, as upstream's does.

## Gate steps owed (a later Julia step)
Commit the piece (see the hook note); fmt; `tools/warm.sh check` (with the Pkg.test-way run);
`tools/pkgtest_way.sh test/files/test_stream2c_functions.jl` and, one at a time, for test_seek_swipl.jl, test_stream_swipl.jl,
test_stream2_functions.jl; the four changed/new test files on all three term types; `test/test_type_discipline.jl`;
`test/test_gate_split.jl` (a header changed to REFERENCE); push `mutants/STREAM2` at the WIP SHA once STREAM2 and this piece
are both committed; branch-gate; the term-scan grep (D-0164) over diff and message; push `gate/stream2` and
`mutants/STREAM2` at the SAME SHA.

## Daemon
None used, none claimed, none started or stopped.
