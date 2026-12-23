# COMPPLAN1 — the 29 names of src/pl-comp.c that no ref defines or marks

Step: COMPPLAN1 (Sonnet, read + write docs only). Base 803b4dba6 (= main), branch wip/compplan1.
Upstream: swipl-devel 18168e629eab, `src/pl-comp.c` (9284 lines). Nothing was compiled or run in Julia; swipl was
queried (the pin build, `swipl --version` prints 10.1.20). Per D-1396 engine-core code waits for Shivaji's Opus word:
this file is the PLAN, the test rows are in `test/core_lang/test_compplan1_swipl.jl.draft`.

Gapscan output (line numbers in pl-comp.c): checkCodeTable:77 initWamTable:131 cleanupWamTable:176 separate_vmi:185
initWamTable:192 cleanupWamTable:199 getVarDef:569 resetVarDefs:608 freeVarDefs:631 resetVars:1678 mergeCount:1819
addMerge:1829 mergeSeq:1844 mergeStep:1863 cleanupMerge:1893 make_atom_reachable:2317 make_atoms_reachable:2332
output_indirect:4754 forAtomsInCodes:4770 forAtomsInClause:4810 stepDynPC:4822 clauseBodyContext:5634
put_functor:7095 vm_list:7851 fill_ca1_info:8097 vm_compile_instruction:8247 vm_compile:8414
free_break_symbol:8973 cleanupBreakPoints:8983. That is 27 distinct names (initWamTable and cleanupWamTable each
appear twice: the `VMCODE_IS_ADDRESS` and the plain build).

## 0. Verdict in one table

| CLASS | names | what to do |
|---|---|---|
| observable | `clauseBodyContext`; `vm_compile_instruction`, `vm_compile` (the body of `'$vm_assert'/3`); `checkCodeTable` (as a guard test only) | a port step each (section 3) |
| Julia-representation-replaces | `initWamTable` x2, `cleanupWamTable` x2, `separate_vmi`, `getVarDef`, `resetVarDefs`, `freeVarDefs`, `resetVars`, `mergeCount`, `addMerge`, `mergeSeq`, `mergeStep`, `cleanupMerge`, `output_indirect`, `stepDynPC`, `put_functor`, `fill_ca1_info`, `free_break_symbol`, `cleanupBreakPoints` | a `# PORT:`/`# DIVERGES:` marker line (and, where listed, a test row); no code |
| atom-GC family (left for a later piece) | `forAtomsInCodes`, `forAtomsInClause` | with the AGC family (D-0634 D5); `make_atom_reachable`, `make_atoms_reachable` are compiled out on this build |
| debug-only | `vm_list` | marker only |

## 1. Per name

Each entry: (a) what the C does, (b) class, (c) destination and port sketch when observable, (d) other C files,
(e) the test rows (ids in the draft). "Marker" = the kernel adds a `# PORT: pl-comp.c <name>` line with a `# DIVERGES:`
saying why nothing is coded; the gapscan then counts the name as marked.

### 1.1 The VM table at start-up and shutdown

* **checkCodeTable** (c:77). Walks `codeTable[]`: entry n must have `code == n`, and the count must be `I_HIGHEST`
  (`sysError` otherwise). CLASS: observable only as a guard. Kernel: `codeTable(op)` reads `_CODE_TABLE[op + 1]`
  (src/pl-vmi.jl:1068); the invariant "row i holds the instruction whose constant is i-1" is true by construction
  but not checked anywhere except for the tail rows (test/core_lang/test_cont_boot_swipl.jl:394). Port: a test, no
  src. Sketch: for every row `LK._CODE_TABLE[i]`, `getfield(LK, row.name) == code(i - 1)`; `length(_CODE_TABLE)` is the
  kernel's `I_HIGHEST` (the kernel declares a subset, src/pl-vmi.jl header "NOT EMITTED"; a number from swipl cannot be
  compared). Guard rule: both sides non-empty through one extractor. Rows: `ct01`, `ct02`. Dependencies: none.
* **initWamTable** (c:131 with the label-address tables, c:192 plain), **cleanupWamTable** (c:176, c:199),
  **separate_vmi** (c:185). CLASS: Julia-representation-replaces. The first variant builds `wam_table` /
  `dewam_table` (label addresses of the threaded interpreter, gcc computed goto) and then calls `checkCodeTable();
  initSupervisors(); initVMIMerge();`; `separate_vmi` is the empty function that keeps two `VMI` bodies at different
  addresses. The kernel has no threaded code (src/pl-comp.jl `decode`: the word IS the instruction). The calls that
  remain are made: `initSupervisors()` at src/pl-setup.jl:601, `initVMIMerge` is a constant-table function
  (src/pl-comp.jl:99). `cleanupWamTable` frees `dewam_table` and `merge_def`: both are garbage collected. Marker only.
  Dependencies: pl-supervisor.c (ported), pl-wam.c `PL_next_solution(QID_EXPORT_WAM_TABLE)` (not needed).

### 1.2 The variable analysis' records

* **getVarDef** (c:569), **resetVarDefs** (c:608), **freeVarDefs** (c:631), **resetVars** (c:1678). The C keeps per
  thread an array `LD->comp.vardefs` of heap `vardef` records that is grown by doubling and reused by every compile;
  `analyseVariables` overwrites a variable's stack cell with a reference to its record (`address`, `saved`), and
  `resetVars` writes the saved cells back (called at every exit of the compiler, c:1277, 2148, 2181, 2282, 3916);
  `freeVarDefs` frees the array when the thread data is destroyed (pl-setup.c:1774). CLASS: Julia-representation-replaces,
  already stated in the header of `VarDef` (src/pl-comp.jl:173, 365-371, 2402): the kernel's analysis keeps no marks in
  the term; `compileInfo.vardefs::Dict{UInt64, VarDef}` is built per compile and garbage collected. Consequence: the
  kernel compiles re-entrantly with no shared per-thread array (no `filledVars`). Marker only. Rows: none (the
  observable effect, "a failed compile leaves the term intact", is a property of the term layer: a row for it exists
  in the compiler tests that assert a term after `assertz` raised). Dependencies: pl-setup.c (thread data free).

### 1.3 Instruction merging

* **mergeCount** (c:1819), **addMerge** (c:1829), **mergeSeq** (c:1844), **mergeStep** (c:1863), **cleanupMerge**
  (c:1893). `merge_def[c1]` is a malloc'ed, `I_HIGHEST`-terminated array of `vmi_merge` rows per first instruction;
  `mergeSeq` builds a replace row (with up to `merge_av` operands), `mergeStep` a step-the-argument row, `addMerge`
  appends, `mergeCount` counts to the terminator, `cleanupMerge` frees. CLASS: Julia-representation-replaces: the table
  is `initVMIMerge(c1)::NTuple{6, vmi_merge}` (src/pl-comp.jl:98-130, "a constant table read through a function"), with
  upstream's order (12 rows: H_VOID_N: step, then ENTER, EXITFACT, SSU_COMMIT, SSU_CHOICE, POP; H_VOID: void,
  then the same five). The names are marked in the comments at src/pl-comp.jl:109, 118 (`mergeStep`, `mergeSeq`) but
  `mergeCount`, `addMerge`, `cleanupMerge` carry no marker line. Port: markers only. The behaviour is covered by
  test/compile/test_head_code_swipl.jl (random heads against swipl's `vm_list`) and test/core_lang/test_gc_vmi_state.jl:550.
  Rows (hand-derived from c:1876-1888 and checked with `'$vm_assert'` in swipl): `mg01`-`mg07` in the draft, run after
  the `$vm_assert` port (they need `'$fetch_vm'`); a white-box row `mg00` counts `initVMIMerge(H_VOID)` and
  `initVMIMerge(H_VOID_N)` = 6 rows each, none for any other instruction (`mergeCount` of the C's `merge_def`).
  Dependencies: none.

### 1.4 Atoms in code (the atom-GC family)

* **forAtomsInCodes** (c:4770), **forAtomsInClause** (c:4810). Walk the clause's code, calling `func(atom, ctx)` for
  the atom operand of `H_ATOM`, `B_ATOM` (`PC[1]`), `B_EQ_VC`, `B_UNIFY_FC`, `B_UNIFY_VC` (`PC[2]`), `T_ATOM` (`PC[1]`),
  `T_TRY_ATOM` (`PC[2]`); stops when `func` returns false. CLASS: Julia-representation-replaces **for now**: callers are
  `freeClause` (pl-proc.c:1765, unregister), `copy_predicate` (pl-proc.c:4169, register), `create_trie_clause`
  (pl-trie.c:5083) and `make_atoms_reachable`; all four exist only for the atom reference counts, which the kernel does not
  keep (`PL_register_atom` is a named refusal, src/pl-fli.jl:1657-1678, "atom GC family, audit D-0634 D5"; the trie and
  proc ports already say "no forAtomsInClause registration (no atom GC)": src/pl-trie.jl:3676, wip/d387 src/pl-proc.jl:3393).
  Port sketch for the day AGC lands (destination src/pl-comp.jl after `prevPC`, with the code readers):
  `forAtomsInCodes(f, codes::Vector{code}, literals::Vector{T}, from::Int, to::Int)::Bool` walking with `stepPC`
  (src/pl-comp.jl:5970); an atom operand is `literals[idx]` (V1 L2; `H_ATOM`/`B_ATOM` operand = `atom_operand`, src/pl-comp.jl:1520
  unpacks the literal index; `B_EQ_VC`/`B_UNIFY_FC`/`B_UNIFY_VC` operand 2 = literal index, `T_ATOM`/`T_TRY_ATOM` an atom
  word) and `isAtom` is "the literal is a symbol, not blob/number". `forAtomsInClause(f, clause)` = the same over
  `clause.codes`. New struct/GD field: none (the callback carries its own context). Needs the AGC family to be of use: Opus
  with the atom-GC design (open question in the audit). Observation to check when it is ported: the C's switch has no
  `L_ATOM`, `B_NEQ_VC` or `A_*` cases (the oracle query in `probe_merge_atoms.pl` r9 shows `l_atom(0,g)`, `b_unify_vc(1,d)`,
  `b_eq_vc(1,e)`); port the C's switch AS IS and note the difference in the register, do not add cases.
  Rows `fa01`-`fa03` (draft, `@test_skip`ped until the function exists): the atoms of `p(a,B) :- q(B,c), B = d, B == e, f(g,B)`
  come out as `[a, c, d, e, g]` (from swipl's `'$fetch_vm'` dump filtered by the five instruction names).
* **make_atom_reachable** (c:2317), **make_atoms_reachable** (c:2332). Only inside `#if SIZEOF_CODE < SIZEOF_WORD`
  (c:2288); `SIZEOF_CODE` is `SIZEOF_VOIDP` (pl-incl.h:884), so the block is compiled out on this 64-bit build. They push a
  local-stack clause's atoms below it for the atom collector. CLASS: nothing to port (compiled out upstream); the kernel also has no
  local-stack clauses. Marker only (`# PORT: pl-comp.c make_atoms_reachable`, DIVERGES "compiled out when sizeof(code) ==
  sizeof(word)").

### 1.5 Operands and decompile helpers

* **output_indirect** (c:4754). Copies an indirect (string, MPZ, MPQ) from the stack into the code vector: op, then
  `wsizeofInd+1` words. CLASS: Julia-representation-replaces: a string/MPZ/MPQ operand is ONE word, the index into the
  clause's literal table (src/pl-vmi.jl header "OPERANDS"; the call is at src/pl-comp.jl:2567, `Output_1!(...)`, whose comment
  already names `output_indirect`). Marker only. Dependencies: none.
* **stepDynPC** (c:4822). The slow path of `stepPC` (pl-comp.h:123, 134) for instructions whose operand kinds include
  `CA1_STRING`, `CA1_MPZ`, `CA1_MPQ` (a size-prefixed block, `code_get_indirect`), `CA1_FLOAT` (`CODES_PER_DOUBLE`) or
  `CA1_WORD` (`CODES_PER_WORD`). CLASS: Julia-representation-replaces: the kernel's `stepPC` is
  `pc + 1 + codeTable(op).arguments` (src/pl-comp.jl:5970), every operand one word (a fixed table `arguments`), so there is
  no dynamic step. Marker only. White-box row `sp01`: walking `stepPC` from position 1 over the code of a clause with a
  string, a float, a big integer and a rational lands exactly on `length(codes) + 1` and every stop decodes to a declared
  instruction (a guard for "operands are one word each": the one place a later change to a two-word operand would show).
* **put_functor** (c:7095). Allocates `f`'s compound on the global stack with unbound arguments and returns `GLOBAL_OVERFLOW`
  when it does not fit; used by `decompile_head`/`decompileBody` for `H_FUNCTOR`, `B_FUNCTOR`, `H_LIST`, `H_LIST_FF`,
  `H_RFUNCTOR` ... (c:6617, 6637, 6655). CLASS: Julia-representation-replaces: `build_term!`/`decompileBody!` build the
  term from the decompilation stack and unify it, "nothing can overflow" (src/pl-comp.jl:5241); a global-stack overflow of a
  decompile is the allocator's (`PL_new_term_ref`/put on cells). Marker only.

### 1.6 clauseBodyContext — OBSERVABLE

* **clauseBodyContext** (c:5634). `clause->predicate->module` unless `CL_BODY_CONTEXT` is set, in which case the module
  operand of the clause's first `I_CONTEXT` (found by walking `stepPC`; reaching `I_EXIT`/`I_EXITFACT` is an assertion).
  Callers: `'$get_clause_attribute'(Ref, module, M)` (pl-proc.c:4001), reached from `clause_property(Ref, module(M))`
  (boot/syspred.pl:1110) and library/check.pl:368 (`list_undefined`'s `module(MCallee)`).
  (b) CLASS: observable. Today the kernel answers the predicate's module (src/pl-proc.jl:1833-1839); the DIVERGES at
  src/pl-proc.jl:1789-1793 and the KNOWN DIFFERENCE in test/db/test_nth_clause_swipl.jl:789 say "the kernel has no
  `CL_BODY_CONTEXT`/`I_CONTEXT`" — that was true before MOD3a. Since MOD3a (src/pl-comp.jl:3481-3560, `P_MFCONTEXT`,
  `CL_BODY_CONTEXT`, `Output_1!(ci, I_CONTEXT, code(m.index))`; decompile `_decompile_context!`, c:6315-6324) the kernel's
  clauses carry both, so the difference is now a one-line gap. swipl's answers (probe_body_context.pl, 2026-12-11):
  `assertz((m2:i(1) :- m3:foo))` from user -> `user`, clause/3 body `user:m3:foo`; `assertz(m2:(i(2) :- foo))` -> `m2`; fact
  `assertz(m2:k(1))` -> `m2`; `assertz((m2:i(4) :- foo))` from user -> `user`; `m2:assertz((j(1) :- bar))` -> `m2` (body `bar`);
  multifile `mm:p/1`: fact-bodied `(mm:p(1) :- true)` -> `mm`, `(mm:p(2) :- foo)` from user -> `user`, from `mm` -> `mm`.
  (c) Destination: src/pl-comp.jl, directly after `stepPC` (the code readers section, ~line 5977), because it is a reader of
  clause code. Sketch:
  ```
  # PORT: pl-comp.c clauseBodyContext
  # DIVERGES: the module is returned as its INDEX in `gd.modules` (as `definition.module_`), positions are indexes.
  function clauseBodyContext(clause::Clause{T})::Int where {T}
      if (clause.flags & CL_BODY_CONTEXT) != 0
          pc = Code(clause, 1)
          while true                       # upstream: for(;; PC = stepPC(PC)) switch(fetchop(PC))
              op = decode(pc)
              op == I_CONTEXT && return Int(pc.codes[pc.pc + 1])
              (op == I_EXIT || op == I_EXITFACT) && error("clauseBodyContext: no I_CONTEXT")  # assert(0)
              pc = stepPC(pc)
          end
      end
      return Int(clause.predicate.module_)
  end
  ```
  and `pl-proc.jl`'s `:module` branch becomes `gd.modules[clauseBodyContext(clause)].atom`; the DIVERGES comment at
  pl-proc.jl:1789-1793 loses its `module` sentence, and test_nth_clause_swipl.jl:789 changes from the pinned `am3` to swipl's
  `user` (this is the one existing test the port changes; its comment already says to). State needed: none; new
  struct/GD field: none (`CL_BODY_CONTEXT` is in pl-incl.jl:181). The C's `I_EXIT` assert becomes an `error` as
  `matching_unify_break` does on wip/dbg1-break. Cost: ~15 lines, one existing test row, 14 new rows.
  (d) Dependencies: pl-proc.c (the caller, already in the kernel), pl-incl.h (flag, present). Check whether a clause
  created by `'$vm_assert'` (1.9) can carry `CL_BODY_CONTEXT`: the C's `vm_compile` never sets it, so no.
  (e) Rows `bc01`-`bc14` in the draft (every expected value from the swipl run above).

### 1.7 vm_list — debug-only

* **vm_list** (c:7851). `Sdprintf`s the instruction names of a code range (offset and `ci->name`; with `end == NULL` it
  stops after the first exit instruction). Callers are the `DEBUG(MSG_COMP_ARGVAR, ...)` lines (c:2269) only; the Prolog
  `vm_list/1` of library/vm.pl is built on `'$fetch_vm'`, not on this function. CLASS: debug-only (O_DEBUG output to
  stderr). Marker only. Not to be confused with the swipl `vm_list/1` that the differential tests call (test_head_code_swipl.jl):
  that is library(vm) and needs only `'$fetch_vm'/4` (wip/d387, wip/port-i1, wip/measure-23).

### 1.8 fill_ca1_info — replaced

* **fill_ca1_info** (c:8097). Lazily creates the atoms for the `ca1_name[]` table (`proc`, `lproc`, `func`, `data`,
  `integer`, `int64`, `float`, `string`, `mpz`, `mpq`, `module`, `var`, `fvar`, `chp`, `foreign`, `clauseref`, `jump`,
  `afunc`, `trie_node`) used by `'$vmi_property'(VMI, argv(List))`. CLASS: Julia-representation-replaces: wip/d387 and
  wip/port-i1/measure-23 hold `_CA1_NAMES` (a tuple of symbols; `mk_sym(T, name)` at the use site) with `# PORT: pl-comp.c
  ca1_name` and the DIVERGES that `ca1_info` is `mk_sym` (wip/port-i1 src/pl-comp.jl:4615 names `fill_ca1_info`
  in a comment). On main (803b4dba6) `$vmi_property` itself is still left for a later piece in src; the marker comes with that landing. No
  step of its own. Dedup hit list in section 4.

### 1.9 vm_compile_instruction, vm_compile — OBSERVABLE (the `$vm_assert/3` body)

* **vm_compile_instruction** (c:8247), **vm_compile** (c:8414), and their only caller `PRED_IMPL("$vm_assert", 3)`
  (c:8431). `vm_compile` walks a list of instruction terms; `vm_compile_instruction` looks the name up with `lookup_vmi`
  (existence_error(vmi, T) when unknown, type_error(vmi, T) when no name/arity), writes the opcode with `Output_0`
  (merging!) and, per operand kind, `CA1_VAR/FVAR/CHP` (`VAROFFSET(n)`; raises `clause.prolog_vars` and `clause.variables` to
  n+1), `CA1_INTEGER/JUMP` (`PL_get_intptr_ex`), `CA1_FLOAT`, `CA1_WORD`, `CA1_MPZ/MPQ/STRING` (indirect block, type_error
  when the wrong kind), `CA1_DATA` (`PL_register_atom`), `CA1_FUNC` (`get_functor`, `name/arity`), `CA1_MODULE`
  (`lookupModule`), `CA1_AFUNC` (`indexArithFunction`), `CA1_PROC/LPROC` (`get_procedure(GP_CREATE|GP_NAMEARITY)`); an
  `I_EXITFACT` sets `UNIT_CLAUSE`. `'$vm_assert'(+PIorClause, :VM, -Ref)`: with a clause reference it replaces that
  clause in place (same position in the chain, the old one retracted; line/source/owner copied from it), with a
  name/arity it appends; it checks the module's `code_limit`, builds the `clause`, `assertDefinition`, unifies Ref.
  (b) CLASS: observable (a registered built-in). Users: none in swipl's boot, library or tests (the only occurrence at
  the pin is pl-comp.c itself, `git grep vm_assert 18168e629eab`); it is the primitive behind hand-assembled clauses, e.g. for
  the debugger/vm tools. So the value for the upstream-test-files measure is nil; the port is for completeness.
  (c) Destination: src/pl-comp.jl, after `pl_fetch_vm4_va`/`pl_break_at3_va` of wip/d387 (so after that piece lands:
  `lookup_vmi`, `_CA1_NAMES`, `unify_vmi` — `unify_vmi`'s DIVERGES block lists the kernel's operand encodings, which
  `vm_compile_instruction` must invert). Sketch:
  ```
  # PORT: pl-comp.c vm_compile_instruction
  # DIVERGES: operands are written as the kernel reads them (src/pl-vmi.jl "OPERANDS"): CA1_DATA H_ATOM/B_ATOM via `atom_operand(addLiteral!(ci, atom))`,
  #   B_UNIFY_FC/VC, B_EQ_VC/NEQ_VC the literal index, FUNC `functor_operand`, STRING/MPZ/MPQ/FLOAT the literal index, PROC/LPROC `addProcedure!`,
  #   MODULE the module's index; no PL_register_atom (no atom GC).
  function vm_compile_instruction!(ld, t::term_t, ci::compileInfo{T})::Bool where {T}
  # PORT: pl-comp.c vm_compile
  function vm_compile!(ld, t::term_t, ci::compileInfo{T})::Bool where {T}
  # PORT: pl-comp.c vm_assert as pl_vm_assert3_va     (PRED_IMPL("$vm_assert", 3, vm_assert, PL_FA_TRANSPARENT))
  function pl_vm_assert3_va(ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T})::foreign_t where {T}
  ```
  State: a fresh `compileInfo` (`islocal = false`, `arity` = the definition's arity, empty `codes`/`literals`/`procedures`), a
  `clause` with `variables = prolog_vars = arity`; the finished clause is `clause{T,D}(def, ..., codes, literals, procedures, ...)`
  and goes through `assertDefinition!(gd, ld, def, cl, where)` (src/pl-proc.jl:640/657) then
  `retractClauseDefinition!(...)` (845) when replacing, then `PL_unify_clref` (src/pl-dbref.jl:168); the lookup of the
  reference is `PL_get_clref` (pl-dbref.jl:246). New struct/GD field: none. `m->code_limit` is stored but 0 (pl-incl.jl:1022):
  keep the check, it never fires. `ci.clause->flags UNIT_CLAUSE` is `UNIT_CLAUSE` (pl-incl.jl:161). Kernel hazard: the
  kernel's VM and decompiler read the hand-built code with their own assumptions; swipl's own process stops
  when the code is ill-formed (more head instructions than the arity, a body with a malformed argument
  block: the D-0164 terms; probes r8 and a body-code run), so rows use well-formed code only and the port adds no
  validation the C does not have.
  swipl's answers (probe_vm_assert.pl, probe_merge_atoms.pl): see draft rows `va01`-`va20`: errors
  `existence_error(vmi, no_such_vmi(1))`, `type_error(list, x)`, `type_error(integer, a)`, `type_error(list, "x")`,
  `type_error(vmi, 123)`, `type_error(atomic, 1.5)` for `h_atom(1.5)`; values: `[h_atom(zzz), i_exitfact]` -> fact `foo(zzz)`,
  the old clause gone, a NEW reference; `[h_smallint(42), i_exitfact]` -> `foo(42)`; `[h_string("abc"), ...]` -> `"abc"`;
  `[h_float(1.5), ...]` -> `1.5`; `[h_functor(f/2), h_var(0), h_var(1), h_pop, i_exitfact]` -> `foo(f(_,_))`; merge rows
  (section 1.3). Replacement keeps the position: after `assertz(foo(second))` the chain reads `replaced, second`.
  Known difference to pin, not to match: `clause_property(Ref, size(S))` is 88 bytes in swipl for `[h_atom(aa), i_exitfact]`;
  the kernel's `size` is `8 * sizeofClause(...)` (pl-proc.jl:1789) and differs by DIVERGES. The name/arity form of the first
  argument leaves a pending `type_error(db_reference, foo/1)` in swipl (the clause-reference getter's error is not cleared when
  the fallback `get_procedure` succeeds): a row for it would pin an upstream wart; the draft has none and the result of the
  name/arity form in the kernel should be the clean append (a DIVERGES, to be named when ported, and noted in the private
  register by the SHA 18168e629eab only).
  (d) Dependencies: pl-proc.c (`assertDefinition`, `retractClauseDefinition`), pl-fli.c (`PL_get_intptr_ex`, `PL_get_clref`),
  pl-funct.c (`get_functor`), pl-arith.c (`indexArithFunction`), pl-modul.c (`lookupModule`), pl-srcfile.c
  (`acquireSourceFileNo`: copy of source/owner numbers; the kernel keeps them in the clause fields `source_no`, `owner_no`,
  `line_no`). Prerequisite: the wip/d387 or wip/port-i1 landing (lookup_vmi, `unify_vmi`).
  (e) Rows `va01`-`va20`, `mg01`-`mg07`.

### 1.10 The break table — replaced

* **free_break_symbol** (c:8973), **cleanupBreakPoints** (c:8983). The global `breakTable` (`newHTablePP(16)`, created at the
  first `setBreak`) maps a code address to a `break_point` record (clause, offset, `saved_instruction`); `free_break_symbol`
  writes the saved instruction back into the code and frees the record; `cleanupBreakPoints` destroys the table at
  shutdown (pl-init.c:2027), restoring every instruction that is still `D_BREAK`. CLASS: Julia-representation-replaces,
  owned by DBG1-BREAK: wip/dbg1-break `setBreak` (src/pl-comp.jl:4737) keeps the table per clause
  (`clause.breakpoints`/`GD comp_breakpoints`), so the records die with the clause and a shutdown restore has nothing to
  restore into (no dump of the code image survives shutdown). The restore of `saved_instruction` on `clearBreak` is written in
  that branch (src/pl-comp.jl:4792). Marker only, on the DBG1 line (not here); nothing to do before DBG1-BREAK lands.

## 2. Dedup against the other refs

`git grep -n -w <name>` over src, docs, test, evidence of wip/stacka, wip/thra3, wip/init2, wip/next1, wip/d387,
wip/lane-leftrows17 (and HEAD), run 2026-12-11. Only hits that are not a definition or a `# PORT:` marker:

| name | hits |
|---|---|
| mergeSeq | comment in test/core_lang/test_gc_vmi_state.jl:550 in every ref and HEAD; HEAD src/pl-comp.jl:118 comment; mergeStep: src/pl-comp.jl:109 comment |
| resetVars | comments at HEAD src/pl-comp.jl:365, 371, 2402 (all say there is nothing to reset) |
| output_indirect | comment at src/pl-comp.jl:2567 |
| forAtomsInClause | every ref: docs/architecture.md (TR4 item 8) and src/pl-trie.jl:3676/3685 comments "no forAtomsInClause registration"; wip/d387 src/pl-proc.jl:3393 |
| clauseBodyContext | every ref: the DIVERGES in src/pl-proc.jl:1793 (HEAD) and its `test_nth_clause_swipl.jl:789` KNOWN DIFFERENCE; docs/architecture.md:6482 "Not here" (MOD3a) |
| vm_list | docs/architecture.md:933, 3202, 3323, 4285 and the test header of test_head_code_swipl.jl: all refer to swipl's library(vm) `vm_list/1`, not the C function |
| fill_ca1_info | wip/port-i1 and wip/measure-23 src/pl-comp.jl:4615 (a comment); the code is `_CA1_NAMES` on wip/d387 (4946) and port-i1 |
| setBreak/breakTable (for 1.10) | wip/dbg1-break src/pl-comp.jl:4737 (`setBreak`), src/pl-global.jl:229 (`comp_breakpoints`); wip/dbg1, wip/dbg1-rb: comments only |
| the rest (checkCodeTable, initWamTable, cleanupWamTable, separate_vmi, getVarDef, resetVarDefs, freeVarDefs, mergeCount, addMerge, cleanupMerge, make_atom(s)_reachable, forAtomsInCodes, stepDynPC, put_functor, vm_compile, vm_compile_instruction, free_break_symbol, cleanupBreakPoints) | no hit in any of the six refs or HEAD (also none in wip/dbg1-break, wip/dbg1, wip/dbg1-rb, wip/port-i1, wip/measure-23) |

`'$vm_assert'` itself (the registered predicate) has no mark in HEAD, the six refs, wip/dbg1*, wip/port-i1 or wip/measure-23.
wip/d387, wip/port-i1 and wip/measure-23 DO carry `$vmi_property`, `$fetch_vm` and `unify_vmi`; wip/d387 also `$break_pc`,
`$break_at`, `$xr_member`, `clause_term_position`. Those are the prerequisites of 1.9.

## 3. Recommendation

Names worth a port step, in this order:

1. **COMPPLAN1-P1: `clauseBodyContext` + `'$get_clause_attribute'(module)`** (Sonnet; the code waits for the Opus word on the
   engine-core file, it is 15 lines in pl-comp.jl and 3 in pl-proc.jl). It removes a KNOWN DIFFERENCE that a library path
   (`library(check)`) reads, and the MOD3a work already built everything it needs. Rows `bc01`-`bc14`; one edit of an existing
   test (test_nth_clause_swipl.jl:789). Size: small, one agent, one gate.
2. **COMPPLAN1-P2: the markers and the guard rows** (Sonnet; test + comment lines only): `# PORT:`/`# DIVERGES:` lines for the
   18 replaced names that belong to this file (initWamTable, cleanupWamTable, separate_vmi, getVarDef, resetVarDefs, freeVarDefs,
   resetVars, mergeCount, addMerge, mergeSeq, mergeStep, cleanupMerge, output_indirect, stepDynPC, put_functor, make_atom_reachable,
   make_atoms_reachable, vm_list), plus the white-box rows `ct01`, `ct02` (which cover checkCodeTable), `mg00`, `sp01`. No behaviour
   change; it clears 19 of the 27 gapscan names. The three markers `fill_ca1_info`, `free_break_symbol`, `cleanupBreakPoints` ride
   with the d387/port-i1 landing and DBG1-BREAK. Needs no Opus word if limited to comments and test files (the `src/pl-comp.jl` edit is comment-only:
   say so in the commit).
3. **COMPPLAN1-P3: `'$vm_assert'/3` (vm_compile_instruction, vm_compile)** (Sonnet with an Opus review of the
   `assertDefinition!` call, or Opus if the dispatcher prefers: it is the only piece that builds a clause outside the
   compiler). After the d387/port-i1 piece lands (it needs `lookup_vmi` and `unify_vmi`'s operand list). Value for the headline
   is nil; do it when the debugger line (DBG1) is done, because `D_BREAK`/`$break_at` and `$vm_assert` are used together
   by the vm tools. Rows `va01`-`va20`, `mg01`-`mg07`.
4. **Later, with the AGC family (Opus, D-0634 D5):** `forAtomsInCodes`, `forAtomsInClause`. Rows `fa01`-`fa03` are in the
   draft as skips so that the first agent of that family has the oracle.
5. **Nothing:** `vm_list` (debug output), `make_atom(s)_reachable` (compiled out), `free_break_symbol`/`cleanupBreakPoints`
   (belong to DBG1-BREAK's markers).

Not a port candidate, but for the register (private, by SHA only): upstream's `'$vm_assert'/3` leaves a pending
`type_error(db_reference, ...)` when it is given a name/arity, and `forAtomsInCodes` has no case for `L_ATOM` or `B_NEQ_VC`
(check before the AGC port whether an atom-GC pass can miss those two operands).

## 4. Files

* `evidence/COMPPLAN1/plan.md` (this file); probes `probe_body_context.pl`, `probe_vm_assert.pl`, `probe_merge_atoms.pl` (run with
  `swipl -q -g "consult(FILE)" -t halt`); `test/core_lang/test_compplan1_swipl.jl.draft` (not run, not registered).
* Sources read: `git show 18168e629eab:src/pl-comp.c` (the regions of the table above, plus pl-proc.c 1765, 4001, 4169 and
  pl-trie.c 5083 for the callers), src/pl-comp.jl (header, 98-130, 170-300, 3475-3565, 5241, 5698-5800, 5955-6000), src/pl-vmi.jl
  (header, 828-840, 1060-1075), src/pl-proc.jl (1785-1840), src/pl-fli.jl (1657-1700), wip/d387 src/pl-comp.jl (4800-5100),
  wip/dbg1-break src/pl-comp.jl (4690-4800).
