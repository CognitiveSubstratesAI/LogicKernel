# QUEUE-APPLY state
- [1] read report/state/module/script. Backups of originals: ~/backups/lk-reports/queue-apply/*.orig
- [2] copied lk_queue_tables.py + test_lk_queue_tables.py into workflows/ (siblings).
- TODO: edit lk_progress.py (items 1-4, --tables-ref), test_lk_progress.py (5), run, mutants.
- [3] lk_progress.py edited (items 1-4, --tables-ref); next: run, test edits
- [4] test_lk_progress.py: run_main seam + tests written (ColumnsFromTheBlock numbers test, QueueTablesGuard); run1 in background
- [5] added place wiring test; run1 (out1) in progress after fixing Upstream.names leak (Blobs(d) created per call -> TasksMax 64 EAGAIN)
- [6] run1 (live name map, --tables-ref wip/queue-tables) = EXIT 3 by design: done.tsv names 30 rows the live queue does not list (src/pl-prims.c 16, src/pl-tabling.c 14; list in ~/backups/lk-reports/queue-apply/stale30.txt). Cause: workflows/LK_PORT_NAME_MAP.tsv (mtime 2026-12-06 07:31, after progress_1206b 05:27) bridges these names, so the live queue is 29-30 rows shorter than the frozen 1568. Tables NOT adjusted. Diagnostic runs (scratch driver diag.py): A = name map ignored, B = stale rows dropped in memory; outputs runA.log/runB.log.
- Fix to lk_progress.py found on the way: Upstream.names created a new `git cat-file` per call (Blobs(d) evaluated eagerly in setdefault): EAGAIN under TasksMax=64; now one per repo.
- [7] found: done.tsv place column holds ';'-joined places for 14 DONE rows (get_byte etc.); place_ok_of now requires every place; test added. Rerunning diag B (live map, stale30 dropped).
- [8] diag runs (scratch driver, tables wip/queue-tables 1396de1a9fd5, kernel main 6ef6720485fd):
  live map, real run1 = exit 3 (30 stale done rows, list stale30.txt)
  B (live map, 30 stale done rows dropped in memory): QUEUE LEFT 1409, DONE 116, EXCLUDED (14), queued before tables 1539
  A (name map ignored): QUEUE LEFT 1518, DONE 146, EXCLUDED (14), queued before tables 1678
  Expected from the table agent: 1408/146/14 on queue 1568 (frozen progress_1206b; no run reproduces 1568: map changed 07:31 after it).
- [9] running suite + 12 mutants with --ignore-name-map (private copies under queue-apply/): suite_ignoremap.log, mutants_ignoremap.log
- [10] suite (ignore-name-map basis, private copy): Ran 38 tests OK (982 s); mutant 0 CAUGHT; splitting the rest in two runners
- [11] default run (no --tables-ref): see run_default.log
- [12] mutant runner: per-mutant test selection + baseline; restarting (earlier broad selection too slow: ~20 min/mutant)
- [13] DONE. mutants 0-11 all CAUGHT (baseline PASS), logs mutants_0_5.log, mutants_6_11.log in ~/backups/lk-reports/queue-apply/. Default run (no --tables-ref) exits 2. Real run with live name map exits 3 (30 stale done rows). Nothing committed; changes unstaged in workflows/.
- [14] QUEUE-REBASE: verified the 30 bridges on main 6ef672048 (verify30.py scratch; output ~/backups/lk-reports/queue-apply/verify30.txt): each row has a LK_PORT_NAME_MAP row, the marker name equals the done.tsv marker column, the Julia file's header names the C file, the marker is counted by read_source and the done.tsv place line is the # PORT: line. ALL 30 OK; none stays.
- [16] render_finish_line: text now says the finish-line table is NOT reduced by the tables (rows = names[p]-main_table[p], independent); the run is out2 (bg b9v2me4hk)
- [17] REAL RUN out2 (live name map, tables wip/queue-tables 30c05f2b1): EXIT 0; QUEUE LEFT 1409, DONE 116, EXCLUDED (14); queued before tables 1539 (1409+116+14=1539 in progress.json). Next: full suite on live map (suite_live.log), mutants runner (old runner script lost; rewritten)
- [18] staleness re-check on the live run: all 14 excluded, 14 stubs, 10 returned rows are still queued (progress.json functions); done 116 == 146-30 so no done row went back to LEFT by place_ok. Running: full suite on live map (live_copy, bg bxfbi1cem) and the 12 mutants (mutrun.py, mut_live, bg b6g1hwn2j; old runner script was lost, rewritten).
- [19] test_lk_progress.py: new class FinishLineText (2 tests, pure; mutant = old finish-line text CAUGHT). mutants 0 CAUGHT so far on live map.
- [20] full suite on LIVE name map (live_copy, before FinishLineText): Ran 38 tests OK 1300 s, 0 SKIP lines. Mutants 0-2 CAUGHT, rest running.
- [21] DONE. Mutants 0-11 on the live map all CAUGHT (mutants_live.log); suite OK. Changes in ~/code/CognitiveSubstratesAI/workflows (untracked there, not committed): lk_progress.py (finish-line text), test_lk_progress.py (FinishLineText). rebase_verify30.txt = per-row bridge check.
