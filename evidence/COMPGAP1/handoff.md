# COMPGAP1 — the pl-comp.c REAL-GAP leftovers (edit-only; nothing run, nothing pushed)

Lane: ~/code/lk-lane-compgap1, branch wip/compgap1, base 202366c80 (wip/stackb tip).
Pin: swipl-devel 18168e629eab. NOTE: the checkout ~/dev-zone/swipl-devel is at cf6960c2 (183 commits behind origin, pl-comp.c
differs from the pin by ~220 lines, so the line numbers of the working tree are not the pin's). The pin's source was read with
`git show 18168e629eab:src/pl-comp.c`; every line number below is the PIN's (they equal the tsv's).
Source of the 27 names: ~/code/lk-lane-prof1/evidence/GAPS1/real_gaps.tsv, file src/pl-comp.c, class REAL-GAP.

## Commits
- 598908d27 ADDED: pl-comp.c forAtomsInCodes, forAtomsInClause (src/pl-comp.jl, one hunk before `skipArgs`; 2 manifest rows).
- (this handoff: next commit)

## Table of the 27 names

Groups: (a) code under another name (b) written here (c) declared-equivalent candidate (a*) written on ANOTHER wip branch, no code on this base.

| name (pin line) | group | location / reason | owed test rows | mutants owed |
|---|---|---|---|---|
| getVarDef (569) | a | `get(ci.vardefs, var_key(v))` + `VarDef(index, -1, 1, 0, 0, nothing)` + `ci.vardefs[var_key] = vd` in `analyseVariables2!`, src/pl-comp.jl:943-953 (get-or-create; the Dict keyed by `var_key` is upstream's `LD->comp.vardefs[i]`, so no `realloc` doubling, no `memset`, no `functor = FUNCTOR_dvard1`). | none new (covered by the compile tests) | none |
| resetVarDefs (608) | a | a fresh `Dict{UInt64,VarDef}()` per compileInfo, src/pl-comp.jl:338 (compileInfo constructor); upstream reuses a per-thread array and sets `address = NULL`; here there is no `address` (VarDef header comment, :172-180). | none | none |
| freeVarDefs (631) | c | frees the per-thread C array at thread exit; Julia GC owns the Dict, nothing to release. | none | none |
| resetVars (1678) | c | restores the cells that the analysis overwrote with a vardef reference (`*vd->address = vd->saved`); the kernel's analysis keeps no marks in the term (declared at src/pl-comp.jl:371 and :2402, and in the VarDef header :172-180). `filledVars` has no field for the same reason. | none | none |
| make_atom_reachable (2317) | c | inside `#if SIZEOF_CODE < SIZEOF_WORD`; the kernel has `code = UInt64` = `word` (src/pl-incl.jl:60, :69), so the block is compiled out upstream's way. It also only serves the atom collector's scan of a clause on the local stack (no atom GC here, src/pl-fli.jl:1928 comment). | none | none |
| make_atoms_reachable (2332) | c | same block and reason as make_atom_reachable. | none | none |
| forAtomsInCodes (4770) | b | WRITTEN: src/pl-comp.jl (before `skipArgs`), `# PORT:` + `# DIVERGES:` header (callback+ctx become a closure; atom WORD passed; literal-table operands; trie opcodes T_ATOM/T_TRY_ATOM included; no O_ATOMGC guard). | see "Tests owed" | see "Mutants owed" |
| forAtomsInClause (4810) | b | WRITTEN: same hunk; `Code(clause,1)` over `length(clause.codes)`. | see below | see below |
| put_functor (7095) | a | `_alloc_compound!` src/pl-inline.jl:472 (functor word + n unbound cells at gTop) and its decompiler wrapper `_dput_functor!` src/pl-comp.jl:5263 (already `# PORT: pl-comp.c common_bfunctor`); the GLOBAL_OVERFLOW test is `allocGlobalCells!` growing the stack (the decompiler header says "nothing can overflow"). `build_term!` :5278 uses it too. | none | none |
| fill_ca1_info (8097) | c (and a* on wip/port-i1) | fills the static `ca1_info[]` atom table once; wip/port-i1 src/pl-comp.jl:4615 states `ca1_info` is `mk_sym(ca1_name[kind])` at the use site, so no table, no fill. Not on this base (the only user, `$vmi_property`, is on wip/port-i1 and wip/comp-ext). | none | none |
| $vmi_property (8106) | a* | wip/port-i1 src/pl-comp.jl:4652 `pl_vmi_property2_va`; also wip/comp-ext :4408. | on that branch | on that branch |
| $fetch_vm (8158) | a* | wip/port-i1 :4780 `pl_fetch_vm4_va`; wip/comp-ext :4609. | on that branch | |
| $clause_term_position (8639) | a* | wip/port-i1 :4439 `pl_clause_term_position3_va`. | | |
| $break_pc (8882) | a* | wip/port-i1 :4327 `pl_break_pc3_va` (also wip/port-i5 :4327, wip/comp-ext :4668). | | |
| vm_compile_instruction (8247) | a* | wip/comp4 src/pl-comp.jl:5301. | | |
| vm_compile (8414) | a* | wip/comp4 :5416. | | |
| $vm_assert (8431) | a* | wip/comp4 :5431 `pl_vm_assert3_va` (tests TEST: COMP4d on that branch). | | |
| matching_unify_break (8952) | a* | wip/comp4 :4990. | | |
| free_break_symbol (8973) | a* | wip/comp4 :5010. | | |
| cleanupBreakPoints (8983) | a* | wip/comp4 :5020. | | |
| setBreak (8997) | a* | wip/comp4 :5042. | | |
| clearBreak (9040) | a* | wip/comp4 :5081. | | |
| clearBreakPointsClause (9081) | a* | wip/comp4 :5125. | | |
| replacedBreakUnlocked (9105) | a* | wip/comp4 :5159. | | |
| replacedBreak (9125) | a* | wip/comp4 :5175. | | |
| $break_at (9144) | a* | wip/comp4 :5188 `pl_break_at3_va` (also wip/comp-ext :4733). | | |
| $current_break (9183) | a* | wip/comp4 :5240 `pl_current_break2_va` (tests COMP4b on that branch). | | |

Counts: (a) 3 on this base (getVarDef, resetVarDefs, put_functor); (a*) 17 on other branches (13 on wip/comp4, 4 on wip/port-i1);
(b) 2 written; (c) 5 (freeVarDefs, resetVars, make_atom_reachable, make_atoms_reachable, fill_ca1_info). Total 27.
Group (a*) was read by `git grep '# PORT: pl-comp.c <name>'` on each branch; the functions were NOT opened and judged for
fidelity here (UNVERIFIED beyond the marker). The tsv's best_ref (wip/comp3) holds none of them, so the tsv is stale for these 17.

## What forAtomsInCodes does here (read this before testing)
`forAtomsInCodes(func, gd, PC, size)::Bool` / `forAtomsInClause(func, gd, clause)::Bool`; `func(atom_word)::Bool`.
- H_ATOM / B_ATOM: operand `PC.codes[pc+1]`, atom word from `atom_operand_word`; 0 (opaque literal) calls nothing.
- B_EQ_VC / B_UNIFY_FC / B_UNIFY_VC: operand `PC.codes[pc+2]` is a literal INDEX; called only if `kind(lit) === SYM`, with
  `_atom_word!(gd.atoms, gd.atom_symbols, lit)` (this INTERNS the symbol if the table lacks it: a DIVERGES in the header).
- T_ATOM: operand [1]; T_TRY_ATOM: operand [2] ([1] is the else offset). Stops at the first `false`.
- Instruction stepping is `stepPC` (the kernel's, `1 + codeTable(op).arguments`).

## Tests owed (none written: the brief says code + manifest first; no test file in this piece)
New file test/test_comp_foratoms.jl (name is a suggestion; check the runner list), on all three term types:
1. `p(a)` head: func called once with the word of `a` (compare to `_atom_word!` of `a`); `p(1)`, `p("s")`, `p(1.5)`: no call.
2. body `q(b)`: B_ATOM, once with `b`'s word.
3. `X = c`, `X \= ...` is not covered; `X = c` gives B_UNIFY_FC (first) / B_UNIFY_VC (after X seen), `X == d` gives B_EQ_VC: each calls
   func with the atom's word; `X == 1` and `X = f(y)` (no literal symbol) call nothing.
4. an opaque literal (NUM_OTHER value, an H_ATOM with atom index 0) calls nothing.
5. early stop: two atoms in the clause, `func` returns false on the first: result false, func called exactly once;
   all true: result true, called for every atom (count).
6. `size` smaller than the code: atoms after `ep` are not visited (use `Code(cl, 1)` and `length-k`).
7. `forAtomsInClause` == `forAtomsInCodes(func, gd, Code(cl,1), length(cl.codes))` (same ordered list of words).
8. a compiled trie clause (compile_trie, src/pl-trie.jl:3500, :3607, :3654) with atom keys: T_ATOM operand and T_TRY_ATOM
   operand (the else offset must NOT be passed): the words equal the trie's atom keys, in code order.
9. type discipline: nothing builds terms through a term-type argument here (`gd`/`PC` carry T); nothing owed beyond the three-type run.
Also owed at the gate: `tools/pkgtest_way.sh` on the new file; the manifest rows (2, all `false`) need a JET run on the daemon.

## Mutants owed (TARGETS per D-0238: the new test file, test/test_static_analysis.jl; no other file reaches the function, it has no caller)
M1 drop the `H_ATOM || B_ATOM` branch; M2 `H_ATOM` branch ignores `w != 0` (calls func(0)); M3 `PC.pc + 2` -> `+ 1` in the VC branch
(reads the var offset as literal index); M4 drop `kind(lit) === SYM` (func on a numeric literal); M5 T_TRY_ATOM operand `+2` -> `+1`;
M6 drop the T_ATOM branch; M7 `ep` off by one (`<=`); M8 `return false` -> `continue` in each of the 4 stop points (4 mutants);
M9 `forAtomsInClause` length(codes) -> length(codes)-1; M10 drop `B_UNIFY_FC` (or `B_EQ_VC`) from the VC `||` chain (one each).
Tools/mutants row file (tools/mutants/COMPGAP1.py or the project's pattern) NOT written: a mutant list and its TARGETS must exist
before the `mutants/COMPGAP1` push (GATE ORDER); a next agent writes it with the tests.

## Design questions (numbered; no stop)
1. The 3 group (a) names and the 5 group (c) names carry no `# PORT:` marker, so `lk_progress`/`port_check` count them as
   missing. Options: (A) add one-line marker comments at the existing code (`# PORT: pl-comp.c put_functor as _alloc_compound!` on
   pl-inline.jl:472 etc.), (B) a declared-equivalent file/ledger row per (c) name. Recommendation: A for the 3 (a), B for the 5 (c);
   the dispatcher decides the ledger path (I found no ledger in this lane; not searched beyond docs/port_inventory.md grep).
2. Nobody calls forAtomsInClause: upstream's callers (pl-proc.c:1765 unregister_atom_clause, :4169 register_atom_clause,
   pl-trie.c:5083) are atom-GC bookkeeping and the kernel frees no atom. Recommendation: do not port those callers until an atom GC
   exists; the walker is kept because its logic (which operands name atoms) is testable and the line pl-trie.jl:3685 mentions it.
3. The 17 (a*) names: the tsv says wip/comp3; they sit on wip/comp4 and wip/port-i1. The lanes wip/comp3/comp4 touch pl-comp.jl:
   my hunk is the only edit in the region before `skipArgs` (~src/pl-comp.jl:6018 on this base); expect no textual conflict. Recommendation:
   regenerate real_gaps.tsv against the merged line before the next GAPS pass.

## Checks NOT run (edit-only)
fmt, check, any test, JET, the three term types, pkgtest_way, mutants: all unrun. The code was never loaded; one thing to look at first if
`check` fails: `T_ATOM`/`T_TRY_ATOM`/`B_UNIFY_FC` etc. are consts from src/pl-vmi.jl (used inside pl-comp.jl bodies, resolved at run time),
and `Code(clause, 1)` takes the `clause{T}` struct (pl-incl.jl:758) as prevPC does.
Daemon: none used (edit-only). D-0164 term scan over the code diff: 0 matches (the report repeats it).

## COMPGAP2 DONE (edit-only; nothing run, nothing pushed)

Commits (on wip/compgap1, over c02601335): 1781da981 test + probe + cost rows; 007322a6d tools/mutants/COMPGAP1.py; b1d3dadc8 comment-only
DIVERGES naming the callbacks; (this block: next commit).

### Files
- test/compile/test_foratoms.jl (TERM-GENERIC, REFERENCE header; discovered by its include of term_under_test.jl): rows r01-r14 = swipl's atoms
  (14 compiled clauses/tries), H1-H7 hand-built code. Cost rows: test/pkgtest_costs.tsv 25.0 and test/unit_costs.tsv 12.0 (ESTIMATES, no run:
  replace from the first CI run).
- evidence/COMPGAP1/probe_foratoms.pl + probe_foratoms.out: swipl 10.1.20 (pin 18168e62 lib), the C switch applied to library(vm) clause_vm/2.
- tools/mutants/COMPGAP1.py: 29 mutants, one declared equivalent (COMPGAP1-29, `length - 1`), TARGETS = the new test only (the manifest rows are static
  analysis, not behaviour; add test_static_analysis only if the Julia step finds a mutant it alone catches). `plan` exits 0, every `old` occurs once
  (python3 -I check), ids unique, 29 <= 256, no loop condition or stepPC mutated.

### What the probe showed (corrects the table's section "Tests owed")
- `X = f(y)` is NOT "nothing": swipl compiles it `b_unify_firstvar, b_functor(f/1), b_atom(y)`, so `y` IS visited through B_ATOM (r10 = [y]).
- `p2 :- q(b)` has TWO atom operands, `l_atom(0,b)` (the LCO copy) and `b_atom(b)`; upstream's switch has no L_ATOM case, so `b` is named ONCE (r05).
  The kernel's L_ATOM is `(slot, atom)` (pl-vmi.jl:885): COMPGAP1-4 (adding L_ATOM to the branch) is killed by r05 if the kernel compiles the LCO copy
  (the test asserts `_has(cl, L_ATOM)`; if the kernel's compiler emits none, that @test fails: look there first).
- `X == 1` -> `b_eq_vc(0,1)` (r09): no call. The head numbers/strings/floats call nothing (r02-r04).
- A trie of atom keys: `t_try_atom('L1',a)` ... `t_atom(c)` -> [a,b,c]; with values `x`,`y` -> [a,b,x,c,y] (r12-r14; a value `true` is an atom too: [k,true]).
- M9 of the table (`length - 1`) is EQUIVALENT, not killable: `size` counts words, the loop tests where an instruction starts, and an atom-bearing
  instruction has an operand, so it starts at most at `length - 1 < ep`. COMPGAP1-29 declares it (src/pl-comp.jl:6041,6043); H7 pins it (size-1 still
  visits the last atom, size-2 does not) and COMPGAP1-26 (`- 2`) is the killable form.

### UNVERIFIED (everything: no Julia ran)
1. The test was never loaded. First look if it fails: `LK.compileClause` argument order and `lookupProcedure` (copied from test_body_code_swipl.jl
   `_bclause`); `LK.H_STRING/H_FLOAT/H_SMALLINT/B_UNIFY_FIRSTVAR/L_ATOM` exist (read in code_testlib/pl-vmi, not loaded); `_FGD.tries[end].clause_cref.clause`
   after a directive `:- trie_new(T), trie_insert(T,...), '$trie_compile'(T,_)` loaded by `load_file!` (pattern of test_trie_compiled_swipl TR4-S5, but with a
   directive, not a called row); the clause `fp3 :- X = c, q(X)` compiled with the variable `_fv(1)` (a term variable key, as test_body_code uses).
2. A mutant that makes `_fvisit` THROW (COMPGAP1-8, -9, -28) is judged by mutate_drive's `judge` from a test error line, not a `Test Failed` line; if the
   verdict is NO VERDICT (no failing test), guard the call (`try ... catch` -> `@test false`).
3. Cost rows are estimates. The probe .out's atoms are swipl's NAMES; the kernel words are compared through `_atom_word!`, so the r-rows also pin that
   compileClause and the walker intern in the same table (`gd.atoms`).
4. Gate order still to run: fmt, check (incl. Pkg.test-way), the new file on all 3 term types (LOGICKERNEL_TERM=reference|alt|alt_interned),
   test_type_discipline, `tools/pkgtest_way.sh test/compile/test_foratoms.jl`, JET on the 2 manifest rows (they exist since 598908d27), push
   mutants/COMPGAP1 at the WIP SHA, branch-gate, D-0164-term grep (diff scanned: no match), push gate/compgap1 and mutants/COMPGAP1 at the SAME SHA.

### The Julia step needed (COMPGAP3, one agent, needs a daemon slot; lanes.conf is the dispatcher's)
`tools/warm.sh fmt`, then `check`; run test/compile/test_foratoms.jl on the three term types and fix what the first load shows (item 1); then the gate
order above. One mutant under debug is fine locally; the battery is CI's.

### Design questions: DECIDED (recommendation taken)
1. Markers for the 8 names that carry none. How the ledger works (workflows/lk_queue_tables.py; evidence/QUEUETABLES/ on wip/lane-queuetables, not on this
   base): a name counts DONE by a `# PORT:` marker (done.tsv row: C file | C function | marker name | Julia place file:line | the marker line | status), and is
   EXCLUDED only when a `# DIVERGES:` line in the Julia code NAMES the C function (reasons: by design | debug-only | not #defined at the pin | dead at the pin
   (no caller)); a row whose DIVERGES does not name it is RETURNED (returned.tsv), not excluded. None of the 8 names occurs as a word in src/pl-comp.jl or
   src/pl-inline.jl today (read with `grep -w`), except resetVars (pl-comp.jl:371, already an excluded.tsv row on wip/lane-queuetables). DECIDED, by group:
   - (a) getVarDef, resetVarDefs, put_functor: one `# PORT: pl-comp.c <name> as <julia name>` + `# DIVERGES:` line each, at the existing code: getVarDef at the
     get-or-create in `analyseVariables2!` (src/pl-comp.jl:943-953; above the function if port_check wants a function head: UNVERIFIED, the Julia step runs
     `tools/port_check.jl`), resetVarDefs at the compileInfo constructor (:338), put_functor at `_alloc_compound!` (src/pl-inline.jl:472). Then a done.tsv row
     each. Comment-only edits (the manifest does not change): owed to the Julia step.
   - (c) freeVarDefs, make_atom_reachable, make_atoms_reachable, fill_ca1_info (+ resetVars, already named): a `# DIVERGES:` line naming each C function in
     src/pl-comp.jl, then an excluded.tsv row: freeVarDefs = by design (a Julia Dict is collected; pl-comp.c:631); make_atom_reachable and make_atoms_reachable =
     not #defined at the pin (`#if SIZEOF_CODE < SIZEOF_WORD`, pl-comp.c ~2310-2340, false on x86_64 where code == word, src/pl-incl.jl:60,69); fill_ca1_info =
     by design (wip/port-i1's `$vmi_property` builds the atom with `mk_sym(ca1_name[kind])`, no table to fill; the DIVERGES sits on that branch, so the row
     waits for it). The rows go into evidence/QUEUETABLES/excluded.tsv ONCE that directory is on the kernel main (today it is the dispatcher's lane
     wip/lane-queuetables): the dispatcher decides when; no second ledger here.
   - forAtomsInCodes/forAtomsInClause carry markers (counted). b1d3dadc8 added the names of upstream's callbacks to the DIVERGES, which is what the three
     returned.tsv rows (register_atom_clause, unregister_atom_clause, register_trie_clause_atom) ask for.
2. forAtomsInClause has no caller: keep the walker (testable logic, now tested), do NOT port the atom-GC callers until an atom GC exists.
3. real_gaps.tsv is stale for the 17 (a*) names: regenerate it against the merged line before the next GAPS pass; no textual conflict expected for the
   region before `skipArgs` (my edit is the only one there).

## COMPGAP3 DONE (edit-only; nothing run, nothing pushed)

Commit 0d8b999e3 (over 2c822a9aa), comments only (diff has no code line; one blank line). Rows for the ledger: evidence/COMPGAP1/queue_rows.tsv
(evidence/QUEUETABLES is not on this base).

| name | outcome |
|---|---|
| resetVarDefs | `# PORT: pl-comp.c resetVarDefs as compileInfo` + `# DIVERGES:` over the compileInfo constructor, src/pl-comp.jl:336 (a fresh compilation = empty vardefs Dict) |
| getVarDef | NO marker possible: the get-or-create is inline in analyseVariables2!; DIVERGES line only, pl-comp.jl:937 |
| put_functor | NO marker possible: it is `_alloc_compound!` in pl-inline.jl, whose UPSTREAM lines do not list pl-comp.c (a marker = MARKER-FILE-UNKNOWN; adding the header line changes the generated port_inventory table); DIVERGES only, pl-inline.jl:471 |
| freeVarDefs | DIVERGES (by design; pl-setup.c:1774 is its only caller, a Dict is collected), pl-comp.jl:292 |
| resetVars | verified: the older site is getTargetModule!'s DIVERGES (names it as an omitted call); added the real reason at the VarDef block, pl-comp.jl:180 (no `address`/`saved`) |
| make_atom_reachable, make_atoms_reachable | DIVERGES, pl-comp.jl:6048; verified at the pin: implementations pl-comp.c:2288-2340, decl :436, call :2253, all `#if SIZEOF_CODE < SIZEOF_WORD`; SIZEOF_CODE = SIZEOF_VOIDP (pl-incl.h:884), SIZEOF_WORD 8 (:841): false on LP64. The label "not #defined at the pin" is the nearest taxonomy entry (the macros ARE defined; the `<` test is false) |
| fill_ca1_info | DIVERGES at pl-comp.jl:6548 (after vm_list; this base has no `$vmi_property`/`ca1_name`). DUPLICATE of the line wip/port-i1 keeps with `ca1_name` (:~4615): drop one on merge |

Why two names got no marker (port_check, read in tools/port_check.jl): a `# PORT: <file> <name> [as <jl>]` must be followed, before the next marker, by a definition
named <jl> (MARKER-ORPHAN / DEF-MISMATCH), and a marker's file must be one of the file's UPSTREAM lines (MARKER-FILE-UNKNOWN). Comment-only edits cannot create a
definition. DIVERGES form: `# DIVERGES: (pl-comp.c <name>) ...` (colon form, as the ledger's returned.tsv asks; port_check attaches it to the PORT marker above,
which only matters for its non-empty-reason check).

### Design question (numbered)
1. getVarDef and put_functor: (A) next code step adds a one-line function each: `getVarDef!(ci, key, index)` (the get-or-create, called by analyseVariables2!)
   in pl-comp.jl with the marker, and `put_functor` in pl-comp.jl calling `_alloc_compound!` (used by `_dput_functor!`), then done.tsv rows; (B) accept the
   DIVERGES line as the ledger evidence (excluded.tsv, "implemented inline", rows in queue_rows.tsv). Recommendation: B now, A only if the queue must count them DONE.

### UNVERIFIED
No run: port_check.jl not run (the `compileInfo{T}(...) where {T} =` constructor is a definition named compileInfo by `_defname`, read, not executed; two
markers over defs of one name is not checked by a rule I read); lk_queue_tables.py not run. Format (Blue) not run: comment lines only, no wrapping rule read.
Daemon: none used. D-0164 terms over the diff: no match (grep below in the report).
