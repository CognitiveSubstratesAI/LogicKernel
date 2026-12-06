# SURGE-S17: pl-file.c get_byte get_char get_code open peek_byte peek_char peek_code put

Result: nothing to port; every row exists. No source edit, no test file written.

already exists on main (src/os/pl-file.jl, `# PORT:` markers, registered via PL_extension):
- open/3, open/4: `open3` (line 1157, pl_open3_va), `open4` (1146, pl_open4_va), with open4_options (880), openStream (936)
- get_byte/1,2: `get_byte1` (2027), `get_byte2` (2001, 2018)
- get_code/1,2: `get_code1` (1990), `get_code2` (1965, 1981)
- get_char/1,2: `get_char1` (2148), `get_char2` (2124, 2139)
- peek_byte/1,2: `peek_byte1` (2234), `peek_byte2` (2225)
- peek_code/1,2: `peek_code1` (2198), `peek_code2` (2189)
- peek_char/1,2: `peek_char1` (2216), `peek_char2` (2207); shared `peek` marker too

exists only on a wip branch (not on main yet): put/1,2 (`put1`, `put2` in pl-file.c lines 3505-3513)
- `# PORT: pl-file.c put2 as pl_put2_va` / `put1 as pl_put1_va` at src/os/pl-file.jl:2144, 2153 on wip/port-q7
  (commit 87f18d43c, "pl-file.c class A: stream accessors, put/1,2, 18 functions (Q7)"); wip/port-q6 has no put marker.
  Not ported again: they land with Q7.

blocked on: nothing.

Test file name test_file_rows_class_a_swipl.jl: not created (no rows to test).
REGISTER: none.
First-run risks: none (nothing changed). Struct changed: no.
