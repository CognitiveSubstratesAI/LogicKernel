# STREAM-S05H handoff (edit only; nothing run but the python plan checks, nothing pushed, no daemon; the cap hook stopped the agent at ~150k)

Branch `wip/s05-stream-file`, worktree /home/shivaji1012/code/lk-lane-s05. Start tip 300333d99. Base origin/main 202366c80.

## Item 1: mutant rows re-fitted (67 rows with a zero-count old text; the brief said 68, the list adds to 67)
Helpers (scratchpad, session-local): refit.py (rewrites old/new of a row by id), chk.py (unique ids, new != old, each old once, <= 256), oc.py.
Every touched file: `chk.py` ok and `python3 -I tools/mutate_ci.py plan <file>` exit 0.

| file | commit | refit | deleted | rows | plan |
|---|---|---|---|---|---|
| LANED1.py | 6e5f525ab | LD1-1 7 9 12 16 21 22 | - | 22 | 0 |
| LANED2.py | 6e5f525ab | LD2-7 12 13 | - | 14 | 0 |
| LANED5.py | 38d784000 | LD5-3..14, 19 (pl-stream.jl), 23 24 25 29 30 39 (pl-file.jl) | - | 40 | 0 |
| LANED6.py | a572cb761 | LD6-5..12, 14, 17 | - | 38 | 0 |
| LANED7.py | 12e7ab3f6 | LD7-3 5 9 15 16 | LD7-6 (peek_pending_text: HEAD builds the text inline), LD7-29 (S_has_seek: HEAD has no IOStream-only form) | 34 | 0 |
| LANED8.py | 57678a245 | LD8-1 2 4 6 7 8 15 16 17 | - | 19 | 0 |
| LANED9.py | 119fc79b6 | LD9-3 5 6 7 8 13 14, 17-21 (now file=PF, src/os/pl-prologflag.jl, atom_to_unicode_atoms_ex) | - | 21 | 0 |

Notes: LD1-7's old text carries its trailing context `# ── byte output`; LD6-10's carries the preceding lines (peek_string has its own `s.bufp -= 1`);
LD5-4, LD6-5, LD6-8 keep eq=True with lane-d's equivalence text (Sseek64_errno still turns SEEK_CUR into SEEK_SET); LD9-18's old has two lines (three `:error` branches in the file).
TARGETS (D-0238) widened per file by grepping test/ for the mutated predicates (headers say which files): LANED1 + byteio, file4, stream_filter, open_close; LANED2 + file6, seek,
srcfile_qlf_leftrows13; LANED5 + seek, stream2c_functions, open_close, file4, stream2_functions, stream_class_a; LANED6 + file_leftrows11, file6, stream_filter, stream_pending, seek,
stream2c_functions, open_close; LANED7 + file6, test_io, file2_class_a, process_streams, open_close, seek, stream2c_functions, file1_rest, stream2d, stream2, stream_class_a;
LANED8 + seek, stream2c_functions, stream2_functions, stream2f_functions, stream_wchar, file4; LANED9 + test_read_positions_swipl.jl, read_comments, set_flag, ctype1.
LANED3.py and LANED4.py were not touched (all rows fit). Not done: the rows were not run (edit only); the LANED5/6/7 rows whose KILL comments name d-numbers of test_lane_d_swipl.jl are unverified.

## Item 2: pubscan NOT RUN
The cap hook stopped the agent before `bash ~/backups/lk-tools/pubscan.sh 202366c80..HEAD S05H`. Before/after counts: none. The S05G figures (commits=99, private-id-lines=0, term-scan-lines=16, wording-lines=4)
stand; the new commits of this step are only tools/mutants/LANED{1,2,5,6,7,8,9}.py and this file (their messages and comments were written without the banned words, but unscanned).
The 10 old commits for the later tree-filter stay listed: 72eb82297, 9c3b411d6, f9e243f05, 0e3b83061, 32fc831a6, 46251629e, 7ba17d152, b945f54a0, d01cd4286, f936f2ec4.
NEXT AGENT: run pubscan, fix the tip tree by new commits, list upstream identifiers.

## Item 3: end-balance
No src file was touched in this step (only tools/mutants/*.py and evidence): nothing to check.

## Counts
Functions written by hand (b): 0.
Token usage: ~150k at the cap.
Last line of the brief: "Final message: tip SHA, rows refit/deleted, plan results, pubscan before/after, what remains, functions written (b), last line of this brief."
