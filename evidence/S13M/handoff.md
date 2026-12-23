# S13M handoff (wip/s13k): test/core_lang/test_lane_d_swipl.jl:1654, five rows. Read-only diagnosis, no run made (no daemon used).

Confirm with: test_lane_d_swipl.jl on all three term types (`warm.sh file`, by the dispatcher), then `check`. Also the files that read
Sflush/Ssize/S_has_seek: test_stream2*.jl and the pipe rows (d320-d341), test_file2_class_a.jl.

## d321 + d341 (same cause) FIXED in b9745eebc
Cause: `S_has_seek` (src/os/pl-stream.jl:1639) answered true for every `Sjulia_io` handle, a `popen` pipe included. Upstream
`Spipefunctions` (pl-stream.c:4028-4034) has no seek and no seek64.
- d321: `open(pipe, read, S, [reposition(false)])` leaves `s->position` NULL (pl-file.c:4403). `Stell64` (pl-stream.c:2150-2170) then
  answers -1 for a stream without seek, so `Sseek64`'s buffer shortcut (pl-stream.c:2060-2084) is skipped and `!seek && !seek64` gives
  ESPIPE -> permission_error(reposition, stream, S) (pl-file.c:5690-5693). Ours had a seek, `Stell64` returned the buffer offset and
  the shortcut moved inside the buffer: ok. Probed on swipl 10.1.20: reposition(false) + seek(S,0,current,_) raises, same stream without the option
  and seek(S,0,bof) answers 0 (row d320, passes), so the pin's answer needs both facts.
- d341: `getRepositionableStream` (pl-file.c:5584-5605) refuses a stream with no seek function with permission_error(reposition);
  ours passed it, `Sseek64_errno` hit ESPIPE, the failed seek set the stream error, and the later `close(S)` of the row raised
  existence_error(stream, S) (read, not run: the row's cerr only wraps set_stream_position).
Fix: S_has_seek is false when `Sjulia_io.proc !== nothing` (the child of Sopen_pipe). The Sopen_pipe comment (pl-stream.jl:2291) already said so.

## d187 FIXED in b9745eebc
Cause: upstream `S__flushbuf` reaches `write(2)`, which `fstat` (Scontrol_file, pl-stream.c:3415-3425) sees at once. Ours wrote into a Julia `IOStream`
that keeps its own buffer, and `Sflush` (pl-stream.jl:1341) never flushed it, so `filesize` read 0 after flush_output (pin: 4; swipl 10.1.20 also 4).
Fix: `Sflush` calls `Sflush_julia_io` after `S__flushbuf` for a `Sjulia_io` stream (as `Sunlock` does).
Risk to watch: any row that writes, flush_output, then reads the file through another stream now sees the bytes (the pin does).

## d189 FIXED in b9745eebc
Cause: `Ssize` (pl-stream.c:2021-2036) asks `control(SIO_GETSIZE)` first. `Scontrol_memfile` (pl-stream.c:4249-4254) answers `mf->here`,
the read position, so `open_string("abc", S), '$size_stream'(S, N)` is 0 (swipl 10.1.20: 0). Ours measured by seeking to the end (3).
Fix: `Ssize` asks `Scontrol_memfile` for a `Smemfunctions` stream before the seek branch (pl-stream.jl, `Ssize`).

## d387: test fixed in 49772cc9b (the engine stays)
Cause: pl-read.c:931-969 `atom_text_not_in_nfc`. The pin has no library(unicode), so `GD->atoms.normalize_hook` is NULL and the last
branch (pl-read.c:964-968) calls any combining mark (code >= U+0300 and wcwidth < 1) "not NFC": U+1E0D U+0307 raises non_nfc_atom. The kernel's hook
is always there (`_normalize_hook`, src/pl-read.jl:1327, a documented ENC1 design call), its exact test finds the text in NFC: ok.
The file already holds this class as kernel-only row n11 (KA + VOWEL SIGN U), so d387 became n12 (expected f(U+1E0D U+0307)), the pinned
line and the case removed, raised count 130 -> 129. The pin's answer is in the comment.
Alternative (not taken, a dispatcher decision): model `normalize_hook` as installed only after an `nfc` request succeeded
(`ensure_unicode_normalize_hook`), which would make error mode conservative until then, as the pin is; it needs a flag read in `atom_text_not_in_nfc`
(no GD field: that restarts the warm daemon).

## State
Commits on wip/s13k: b9745eebc (src/os/pl-stream.jl), 49772cc9b (test). Nothing pushed, nothing run. No daemon used.
