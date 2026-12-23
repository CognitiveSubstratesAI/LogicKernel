# S13K handoff (wip/s13k, edit-only, nothing run; base gate/s13j 747357414)

Source of the reds: Evidence run 50734643381, jobs 156556103857 (reference files 2/2) and 156556104039 / 156556104086 (files 1/2).

## 1. test_wam2b_swipl.jl: print_unhandled_exception rows (DONE, commit 8ed28b6c6)
Cause: the file's helper `_w_ref` called `putSlotValue!(ld, r, t, ...)`. `putSlotValue!` takes a SLOT index; term reference `r` is
slot `r + 1` (every other test file passes `r + 1`, see test_leftrows12.jl:23, test_write_swipl.jl:87). So the ball landed in the
slot of the previous reference and reference `r` stayed a fresh variable. `classify_exception` therefore read EXCEPT_NONE, and
`unwind(ab~ort)` and the handled thread_exit/halt balls were printed: (true, 3) = true plus three messages (the unbooted fallback's
text, the term, the newline); the error ball printed as `unhandled_exception(_)` (line 131).
The port (src/pl-wam.jl print_unhandled_exception, handles_unwind; src/pl-fli.jl classify_exception_cells) matches the pin
(18168e629eab src/pl-wam.c:2236-2257 print_unhandled_exception, handles_unwind :2219-2234; src/pl-fli.c:4947-4992
classify_exception_p), so the PORT IS LEFT AS IT IS and the test helper is fixed.
Also edited: the ball's reference is now made right after the foreign frame opens, before any query (a reference made after
PL_open_query is accounted in a frame older than the query record, which C refuses: pl-fli.c PL_new_term_ref needs
fli_context > environment_frame).
The same helper made `wp`/`wq` variables in the `$spy/1 and $nospy/1` rows (lines 329-347 failed in the same run: pl_spy got a
variable, get_procedure found none); that set should be green with this one edit. Expect it to show in the next run; if a line of
the spy rows still fails it is a second cause.
Not touched: `"existence_error(procedure,'\$track_atom'/2)"` row of the same file/job (the answer text is
`catch('$track_atom'(x,[]),error(existence_error(procedure,/('$track_atom',2)),context(...` - a different test, written as
canonical text with `/(...)` operator form, not looked at further).

## 2. Diagnosis only (no edit)
### test/files/test_file2_class_a.jl `$cgc_params/6` (lines 81, 91, 93, 98, 100, 101, 109, 128, 136, 139)
Port = src/pl-proc.jl:3627-3643, a line-by-line copy of the pin's pl-proc.c:2333-2343. Observed: the first call
`[nothing x3, 8, 0.03, 1.0]` answers FFALSE although A1..A3 read back (8, 0.03, 1.0) (the three unifies pass), so the
failure is in A4..A6: `PL_get_integer_ex(A4)` / `PL_get_float_ex` return nothing for a put integer/float. Row 128 says more:
A4 = 10000000000 raises type_error(integer) where representation_error(int) is expected, i.e. `PL_get_integer` failed AND
`PL_is_integer` is false for a slot filled by `PL_put_integer(ld, a + i - 1, v)` (src/pl-fli.jl:325, via PL_put_intptr ->
setSlotValue!(ld, t + 1, mk_gnd(T, i))). So the put slot is read as a non-integer by `_deref_loc`/`PL_is_integer` (pl-fli.jl:1667),
not a fault of `pl_cgc_params6_va`. Not determined by reading: the test builds the references with `PL_new_term_refs(ld, 6)`
and `PL_put_*(ld, a + i - 1, v)` after `PL_put_variable` on A1..A3; check which slot kind (SLOT_VALUE side word vs tagged) the
put leaves, in `_slot_store!` (src/pl-inline.jl:693, older-than-foreign-frame rule `_slot_older_than_fli`) for `_f2_engine`'s
foreign frame (test_file2_class_a.jl:25). Proposed next step: one probe (daemon) printing `ld.slots[a+4]`, `PL_is_integer`,
`PL_get_integer` right after `PL_put_integer` in that engine; no edit proposed before it.
### test/core_lang/test_firstboot_swipl.jl:154
Expected `_FB_CONFIG_KEYS` has 12 keys with `PLSOPATH` between `PLSOEXT` and `PLLIBDIR` (test lines ~140-147); the kernel's
`--dump-runtime-variables` prints 11 (no `PLSOPATH`). The pin's `git grep PLSOPATH` finds only src/swipl.1.in; I did not find the
kernel producer of the lines by name (no `PLSOEXT` in src/*.jl), so which side is wrong is NOT decided: next agent reads the
pin's dump code (pl-init.c / boot/init.pl `$config`, the dump of `--dump-runtime-variables`) and the kernel's equivalent, then
either drops `PLSOPATH` from `_FB_CONFIG_KEYS` (if the pin prints none) or adds the line to the port.
### test_firstboot_swipl.jl:159 (`-c` with no files)
Error During Test, not a failure: `NotPortedError(zip_open_stream, "zipOpen2_64: a zip writer needs minizip and deflate
(pl-zip.c:620)", "ZIP1")` thrown at src/pl-zip.jl:586 inside `pl_zip_open_stream3_va` (job 156556103857). `-c` with no files
opens a zip writer for the state; the writer is the ZIP1 step's declared gap. Proposed: this row belongs to the ZIP writer
step (not an edit in this step); until it lands the row cannot pass, or the dispatcher marks it as waiting on ZIP1.

## State
Commit on wip/s13k: 8ed28b6c6 (test fix plus this handoff). Nothing pushed, nothing run. No daemon used.
