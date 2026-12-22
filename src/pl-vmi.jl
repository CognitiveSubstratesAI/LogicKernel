# UPSTREAM: swipl-devel src/pl-vmi.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-incl.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-codetable.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-vmi.c: access-only (d755bdc4), backport 7b9d8ba1 ported; the S_TABLED/S_TRIE_GEN/T_DELAY hunks are ported (S_TABLED, S_TRIE_GEN and T_DELAY each have a body in src/pl-wam.jl, and none has an owners row in docs/r2_owners.tsv); pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# THE VIRTUAL MACHINE INSTRUCTIONS the kernel compiles clauses to — the subset of SWI-Prolog's
# pl-vmi.c that src/pl-comp.jl emits: the head instructions, and since V2 the body instructions of
# plain goals, the calls and the last-call (LCO) block, and since V4a the supervisors and the top
# query's `I_EXITQUERY`. Each carries upstream's `VMI(name, flags, argc, argtypes)`: its flags
# (`VIF_LCO`, `VIF_BREAK`) and its operand kinds (`CA1_*`). The BODIES are in `PL_next_solution`'s run
# loop (src/pl-wam.jl), as upstream `#include`s pl-vmi.c inside it. Upstream numbers instructions by
# their order in pl-vmi.c; these numbers keep that order from `D_BREAK` (0, as upstream's) up to `I_TCALL` (`B_VAR0 + index` needs the
# three consecutive) and then append, in the order the steps declared them: `I_CUT` (V2), then V4a's,
# then V5a2's deterministic foreign calls (`I_FCALLDET0 + arity` needs the eleven consecutive), then
# V6b's type tests (`I_VAR` … `I_CALLABLE`, in pl-vmi.c's order), then V8's `A_ADD_FC`, then V9a's
# inline unification family (`B_UNIFY_FIRSTVAR` … `B_NEQ_VC`, `C_VAR`, `I_FAIL`, `I_TRUE`, in
# pl-vmi.c's order), then V9d's control constructs (`C_JMP` … `C_LSCUT`), V9e's meta-call
# (`I_CALL1`, `I_CALLN`), V9f's `I_CATCH`, `I_EXITCATCH`, `I_DET`, `C_DET`, `C_DETTRUE`,
# `C_DETFALSE` and V9g's `I_CALLCLEANUP`, `I_EXITCLEANUP`, then NF1's non-deterministic foreign calls
# (`I_FOPENNDET`, `I_FCALLNDETVA`, `I_FCALLNDET0` … `I_FCALLNDET10` — the eleven consecutive, as the
# deterministic ones — `I_FEXITNDET`, `I_FREDO`; the `a1, a2, …` ones run since NF4), then SSU1's
# single sided unification (`I_SSU_CHOICE`, `I_SSU_COMMIT`, `S_SSU_DET`, in pl-vmi.c's order; with
# the `I_CHP` declared before them, compiled since SSU1 and executed since SSU2) and SSU1b's `S_DET`
# (the `det/1` supervisor prefix, right after `S_SSU_DET` as in pl-vmi.c; the numbers after it were
# derived by tools/renumber_vmi.py), then MOD3a's module
# calls (`I_CONTEXT`, `I_CALLM`, `I_DEPARTM`: `M:Goal` in a clause body and `M:Head :- Body`, in
# pl-vmi.c's order), then MOD4's meta-argument supervisors (`S_MQUAL`, `S_LMQUAL`: the module
# qualification of a `meta_predicate` argument, in pl-vmi.c's order), then MOD3b's `Goal@Module`
# calls (`I_DEPARTATM`, `I_CALLATM`, `I_DEPARTATMV`, `I_CALLATMV`, in pl-vmi.c's order), then ARGINL's
# inline `arg/3` (`B_ARG_CF`, `B_ARG_VF`, in pl-vmi.c's order), then TAB1-min's wrapper supervisors and
# LB4 b2's continuation and engine instructions, numbered together in pl-vmi.c's order (audit D-0407
# item 3): `I_YIELD` (pl-vmi.c:2410), `I_CUTCHP` (:2935), `S_THREAD_LOCAL` (:3499, S13BRK2), `S_INCR_DYNAMIC` (:3522, TB6: the
# eight after it renumbered by one), `S_WRAP` (:3560), `S_CALLWRAPPER` (:3624),
# `S_TABLED` (:3644), AR1 (d)'s arithmetic instructions (`A_ENTER` (:3797) ... `A_FIRSTVAR_IS` (:4352), 25 of the 26
# the pin has besides `A_ADD_FC`, which is earlier in the table; `A_INTEGERW` is the exception, see NOT EMITTED),
# `I_RESET` (:5754), `I_EXITRESET` (:5801), `I_CALLCONT` (:5839), `I_SHIFT` (:5874),
# `I_SHIFTCP` (:5908), the tail from `B_ARG_CF` (:1537) on ascending in the table; the whole table is not
# in pl-vmi.c's order, earlier steps grouped their instructions by landing, and the row of
# test_cont_boot_swipl.jl compares that tail. `I_CUTCHP` runs (b2); CONT1 runs the other six, and
# S13YLD the engine branch of `I_YIELD`; the tabled branches of `I_RESET` /
# `I_EXITRESET` run since TB2c (pl-vmi.c:5768, :5812 at the pin).
#
# NOT EMITTED, so not declared: H_SMALLINTW/B_SMALLINTW/L_SMALLINTW/A_INTEGERW (only where a code word is
# narrower than a word, `CODES_PER_WORD > 1`: on 64-bit swipl every tagged integer is a SMALLINT,
# probed in 10.1.16); `I_USERCALL0` (its work is `I_CALL1`'s
# here). `H_PTRINT`, `B_PTRINT`, `T_PTRINT` and `T_TRY_PTRINT` (pl-vmi.c af9e2e7e:487-494, 973-974, 6847-6856: each builds
# `consPtrInt((uint64_t)*PC++)`) are NOT DECLARED either (TAG1, docs/tag1_design.md Q1(a), deferred): no kernel term is a pointer integer, so
# the compiler (pl-comp.jl `_gnd_code`) and the trie compiler never emit them and the table has no row to run. A second thread executing a
# clause and GC meet no such operand: the code array holds none, and `consPtrInt` of an operand is a word of no stack.
# `I_CUT` is declared and compiled (a clause-level `!`, user
# 2026-10-05) and, since V6a, executed.
#
# NOT RUN, and no label in the run loop (VMIPLAN1, swipl-devel 18168e629eab): `I_NOP` is declared and the
# compiler steps over it (`stepPC`), but none emits it and `VMI_RUN` has no entry for it (upstream's body is
# `NEXT_INSTRUCTION`). `B_THROW` (pl-vmi.c:4955) is not declared: `throw/1` compiles as a call here, so the
# instruction is reachable only through `'$vm_assert'/3`. The helper `bvar_globalise` (pl-vmi.c:1125, the
# `isVar(*p)` arm of `B_VAR`) has no label: the kernel's slots are cells and `bvar_cont` moves words.
# The `*W` instructions (`H_SMALLINTW`, `B_SMALLINTW`, `L_SMALLINTW`, `A_INTEGERW`, `T_TRY_SMALLINTW`,
# `T_SMALLINTW`) are `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1): nothing here can reach them.
#
# OPERANDS: every literal operand (`*_ATOM`, `*_FLOAT`, `*_MPZ`, `*_MPQ`, `*_STRING`)
# is ONE word, the index of the literal in the clause's literal table (V1 L2), where upstream
# carries the value itself (an atom, an integer, CODES_PER_DOUBLE words, a VM_DYNARGC block); a
# functor operand is `functor_operand` (L2); a procedure operand (`CA1_LPROC`) the index of the
# procedure in the clause's procedure table (V1); a clause-reference operand (`CA1_CLAUSEREF`, the
# supervisors') the index of the clause reference in the definition's `codes_crefs` (V4a); a
# module operand (`CA1_MODULE`, since MOD3a) the module's INDEX in the database's table, as
# `definition.module_` (upstream: the `Module` pointer, `ptr2code(module)`); the procedure operand of
# `I_CALLM`/`I_DEPARTM` keeps upstream's kind `CA1_PROC` and is, as `CA1_LPROC`'s, the index of the
# procedure in the clause's procedure table; the procedure-module operand (the first) of
# `I_CALLATM`/`I_DEPARTATM`/`I_CALLATMV`/`I_DEPARTATMV` (MOD3b) is the module's index or 0 for "the
# clause's module" (upstream: NULL), their procedure operand keeps `CA1_PROC` as `I_CALLM`'s; a
# `*_SMALLINT` operand is the tagged word itself, as upstream's (L1d step 4), and `B_ARG_CF`'s
# `CA1_INTEGER` operand the integer itself as a signed code (`scode`; as `A_ADD_FC`'s). The
# `argtype` column keeps upstream's kinds, so a
# reader decodes each operand by its kind as upstream does — a literal kind through the table.
#
# DIVERGES (owner: the QLF step, audit D-0408 item 2): the ABSOLUTE order of pl-vmi.c is not reproduced. Only the tail
# from `B_ARG_CF` on follows it (the relative-order row of test_cont_boot_swipl.jl); the landed steps' `S_*` and earlier
# opcodes (21 descents against pl-vmi.c's order) keep their numbers, as they were grouped by landing. An opcode number is
# observable only where QLF/wic reads or writes a clause's code words, so the QLF step renumbers the whole table with its
# own row.

# ── operand kinds and flags (pl-incl.h) ─────────────────────────────────────────────────────────
# PORT: pl-incl.h CA1_PROC
"Operand kind: Procedure (pl-incl.h `vm_arg_type`)."
const CA1_PROC = UInt8(1)
# PORT: pl-incl.h CA1_LPROC
"Operand kind: Procedure, stored in qlf as functor (pl-incl.h `vm_arg_type`)."
const CA1_LPROC = UInt8(2)
# PORT: pl-incl.h CA1_FUNC
"Operand kind: functor_t (pl-incl.h `vm_arg_type`)."
const CA1_FUNC = UInt8(3)
# PORT: pl-incl.h CA1_DATA
"Operand kind: word: atom or small int (pl-incl.h `vm_arg_type`)."
const CA1_DATA = UInt8(4)
# PORT: pl-incl.h CA1_INTEGER
"Operand kind: integer (casted to/from `code`) (pl-incl.h `vm_arg_type`)."
const CA1_INTEGER = UInt8(5)
# PORT: pl-incl.h CA1_WORD
"Operand kind: word value as integer (CODES_PER_WORD) (pl-incl.h `vm_arg_type`)."
const CA1_WORD = UInt8(6)
# PORT: pl-incl.h CA1_FLOAT
"Operand kind: next CODES_PER_DOUBLE are double (pl-incl.h `vm_arg_type`)."
const CA1_FLOAT = UInt8(7)
# PORT: pl-incl.h CA1_STRING
"Operand kind: inlined string (pl-incl.h `vm_arg_type`)."
const CA1_STRING = UInt8(8)
# PORT: pl-incl.h CA1_MPZ
"Operand kind: GNU mpz number (pl-incl.h `vm_arg_type`)."
const CA1_MPZ = UInt8(9)
# PORT: pl-incl.h CA1_MPQ
"Operand kind: GNU mpq number (pl-incl.h `vm_arg_type`)."
const CA1_MPQ = UInt8(10)
# PORT: pl-incl.h CA1_MODULE
"Operand kind: a module (pl-incl.h `vm_arg_type`)."
const CA1_MODULE = UInt8(11)
# PORT: pl-incl.h CA1_VAR
"Operand kind: a variable(-offset) (pl-incl.h `vm_arg_type`)."
const CA1_VAR = UInt8(12)
# PORT: pl-incl.h CA1_FVAR
"Operand kind: a variable(-offset), used as `firstvar' (pl-incl.h `vm_arg_type`)."
const CA1_FVAR = UInt8(13)
# PORT: pl-incl.h CA1_CHP
"Operand kind: ChoicePoint (also variable(-offset)) (pl-incl.h `vm_arg_type`)."
const CA1_CHP = UInt8(14)
# PORT: pl-incl.h CA1_FOREIGN
"Operand kind: Foreign function pointer (pl-incl.h `vm_arg_type`)."
const CA1_FOREIGN = UInt8(15)
# PORT: pl-incl.h CA1_CLAUSEREF
"Operand kind: Clause reference (pl-incl.h `vm_arg_type`)."
const CA1_CLAUSEREF = UInt8(16)
# PORT: pl-incl.h CA1_JUMP
"Operand kind: Instructions to skip (pl-incl.h `vm_arg_type`)."
const CA1_JUMP = UInt8(17)
# PORT: pl-incl.h CA1_AFUNC
"Operand kind: Number of arithmetic function (pl-incl.h `vm_arg_type`)."
const CA1_AFUNC = UInt8(18)
# PORT: pl-incl.h CA1_TRIE_NODE
"Operand kind: Tabling: answer trie node with delays (pl-incl.h `vm_arg_type`)."
const CA1_TRIE_NODE = UInt8(19)
# PORT: pl-incl.h VIF_BREAK
"Instruction flag: can be a breakpoint (pl-incl.h)."
const VIF_BREAK = UInt8(0x01)
# PORT: pl-incl.h VIF_LCO
"Instruction flag: `lco` can move this argument instruction into the frame (pl-incl.h)."
const VIF_LCO = UInt8(0x02)

# ── the instructions, in pl-vmi.c's order ───────────────────────────────────────────────────────
# PORT: pl-vmi.c D_BREAK
# (pl-vmi.c:280 at the pin 18168e629eab: `VMI(D_BREAK, 0, 0, ())`, the first of the file, so instruction 0)
"The instruction `setBreak` puts in the place of the one a break-point stops at (pl-vmi.c `D_BREAK`)."
const D_BREAK = code(0)
# PORT: pl-vmi.c I_NOP
"No operation (pl-vmi.c)."
const I_NOP = code(1)
# PORT: pl-vmi.c H_ATOM
"Head: unify the argument with an atom; operand: the atom's literal (pl-vmi.c)."
const H_ATOM = code(2)
# PORT: pl-vmi.c H_SMALLINT
"Head: unify with a TAGGED integer; operand: its literal (pl-vmi.c)."
const H_SMALLINT = code(3)
# PORT: pl-vmi.c H_NIL
"Head: unify the argument with SWI-7's `[]`, the reserved symbol; no operand (pl-vmi.c)."
const H_NIL = code(4)
# PORT: pl-vmi.c H_FLOAT
"Head: unify with a float; operand: its literal (pl-vmi.c)."
const H_FLOAT = code(5)
# PORT: pl-vmi.c H_MPZ
"Head: unify with an integer that is not tagged; operand: its literal (pl-vmi.c)."
const H_MPZ = code(6)
# PORT: pl-vmi.c H_MPQ
"Head: unify with a rational that is not an integer; operand: its literal (pl-vmi.c)."
const H_MPQ = code(7)
# PORT: pl-vmi.c H_STRING
"Head: unify with a string; operand: its literal (pl-vmi.c)."
const H_STRING = code(8)
# PORT: pl-vmi.c H_VOID
"Head: skip an argument that is a singleton variable (pl-vmi.c)."
const H_VOID = code(9)
# PORT: pl-vmi.c H_VOID_N
"Head: skip that many void arguments; operand: the count (pl-vmi.c)."
const H_VOID_N = code(10)
# PORT: pl-vmi.c H_VAR
"Head: unify the argument with a variable seen before; operand: its frame slot (pl-vmi.c)."
const H_VAR = code(11)
# PORT: pl-vmi.c H_FIRSTVAR
"Head: the first occurrence of a variable inside a compound; operand: its slot (pl-vmi.c)."
const H_FIRSTVAR = code(12)
# PORT: pl-vmi.c H_FUNCTOR
"Head: unify with a compound and enter its arguments; operand: the functor (pl-vmi.c)."
const H_FUNCTOR = code(13)
# PORT: pl-vmi.c H_RFUNCTOR
"Head: as `H_FUNCTOR`, for the LAST argument of a compound — no `H_POP` of its own (pl-vmi.c)."
const H_RFUNCTOR = code(14)
# PORT: pl-vmi.c H_LIST
"Head: as `H_FUNCTOR` for a list cell `'[|]'/2` (`FUNCTOR_dot2`); no operand (pl-vmi.c)."
const H_LIST = code(15)
# PORT: pl-vmi.c H_RLIST
"Head: as `H_RFUNCTOR` for a list cell `'[|]'/2`; no operand (pl-vmi.c)."
const H_RLIST = code(16)
# PORT: pl-vmi.c H_POP
"Head: leave the arguments of a compound (pl-vmi.c)."
const H_POP = code(17)
# PORT: pl-vmi.c H_LIST_FF
"Head: a list cell `[X|Y]` of two first-occurrence variables; operands: their two slots (pl-vmi.c)."
const H_LIST_FF = code(18)
# PORT: pl-vmi.c B_ATOM
"Body: put an atom in the next argument; operand: its literal (pl-vmi.c)."
const B_ATOM = code(19)
# PORT: pl-vmi.c B_SMALLINT
"Body: put a TAGGED integer; operand: its literal (pl-vmi.c)."
const B_SMALLINT = code(20)
# PORT: pl-vmi.c B_NIL
"Body: put SWI-7's `[]`; no operand (pl-vmi.c)."
const B_NIL = code(21)
# PORT: pl-vmi.c B_FLOAT
"Body: put a float; operand: its literal (pl-vmi.c)."
const B_FLOAT = code(22)
# PORT: pl-vmi.c B_MPZ
"Body: put an integer that is not tagged; operand: its literal (pl-vmi.c)."
const B_MPZ = code(23)
# PORT: pl-vmi.c B_MPQ
"Body: put a rational that is not an integer; operand: its literal (pl-vmi.c)."
const B_MPQ = code(24)
# PORT: pl-vmi.c B_STRING
"Body: put a string; operand: its literal (pl-vmi.c)."
const B_STRING = code(25)
# PORT: pl-vmi.c B_ARGVAR
"Body: a variable seen before, as an argument of a compound; operand: its slot (pl-vmi.c)."
const B_ARGVAR = code(26)
# PORT: pl-vmi.c B_VAR0
"Body: put the variable in slot 0 (pl-vmi.c)."
const B_VAR0 = code(27)
# PORT: pl-vmi.c B_VAR1
"Body: put the variable in slot 1 (pl-vmi.c)."
const B_VAR1 = code(28)
# PORT: pl-vmi.c B_VAR2
"Body: put the variable in slot 2 (pl-vmi.c)."
const B_VAR2 = code(29)
# PORT: pl-vmi.c B_VAR
"Body: put a variable seen before; operand: its slot (pl-vmi.c)."
const B_VAR = code(30)
# PORT: pl-vmi.c B_ARGFIRSTVAR
"Body: the first occurrence of a variable inside a compound; operand: its slot (pl-vmi.c)."
const B_ARGFIRSTVAR = code(31)
# PORT: pl-vmi.c B_FIRSTVAR
"Body: the first occurrence of a variable as an argument; operand: its slot (pl-vmi.c)."
const B_FIRSTVAR = code(32)
# PORT: pl-vmi.c B_VOID
"Body: put a fresh variable used nowhere else (pl-vmi.c)."
const B_VOID = code(33)
# PORT: pl-vmi.c B_FUNCTOR
"Body: build a compound and enter its arguments; operand: the functor (pl-vmi.c)."
const B_FUNCTOR = code(34)
# PORT: pl-vmi.c B_RFUNCTOR
"Body: as `B_FUNCTOR`, for the LAST argument of a compound — no `B_POP` of its own (pl-vmi.c)."
const B_RFUNCTOR = code(35)
# PORT: pl-vmi.c B_LIST
"Body: as `B_FUNCTOR` for a list cell `'[|]'/2`; no operand (pl-vmi.c)."
const B_LIST = code(36)
# PORT: pl-vmi.c B_RLIST
"Body: as `B_RFUNCTOR` for a list cell `'[|]'/2`; no operand (pl-vmi.c)."
const B_RLIST = code(37)
# PORT: pl-vmi.c B_POP
"Body: leave the arguments of a compound (pl-vmi.c)."
const B_POP = code(38)
# PORT: pl-vmi.c I_CHP
"Create a choice point for an SSU clause (pl-vmi.c)."
const I_CHP = code(39)
# PORT: pl-vmi.c I_ENTER
"End of the head of a rule: enter the body (pl-vmi.c)."
const I_ENTER = code(40)
# PORT: pl-vmi.c I_CALL
"Call a procedure; operand: its procedure (pl-vmi.c)."
const I_CALL = code(41)
# PORT: pl-vmi.c I_DEPART
"Call a procedure as the LAST goal (pl-vmi.c); operand: its procedure."
const I_DEPART = code(42)
# PORT: pl-vmi.c I_EXIT
"End of a rule (pl-vmi.c)."
const I_EXIT = code(43)
# PORT: pl-vmi.c I_EXITFACT
"End of a fact (pl-vmi.c)."
const I_EXITFACT = code(44)
# PORT: pl-vmi.c L_NOLCO
"Last call: unless the frame can be reused, skip the `L_*` block; operand: its size in code words (pl-vmi.c)."
const L_NOLCO = code(45)
# PORT: pl-vmi.c L_VAR
"Last call: copy a variable into an argument slot of the frame; operands: the slot, the variable's slot (pl-vmi.c)."
const L_VAR = code(46)
# PORT: pl-vmi.c L_VOID
"Last call: a fresh variable into an argument slot; operand: the slot (pl-vmi.c)."
const L_VOID = code(47)
# PORT: pl-vmi.c L_ATOM
"Last call: an atom into an argument slot; operands: the slot, its literal (pl-vmi.c)."
const L_ATOM = code(48)
# PORT: pl-vmi.c L_NIL
"Last call: `[]` into an argument slot; operand: the slot (pl-vmi.c)."
const L_NIL = code(49)
# PORT: pl-vmi.c L_SMALLINT
"Last call: a tagged integer into an argument slot; operands: the slot, its literal (pl-vmi.c)."
const L_SMALLINT = code(50)
# PORT: pl-vmi.c I_LCALL
"Last call reusing the frame; operand: the procedure (pl-vmi.c)."
const I_LCALL = code(51)
# PORT: pl-vmi.c I_TCALL
"Last call of the clause's own predicate, reusing the frame (pl-vmi.c)."
const I_TCALL = code(52)
# PORT: pl-vmi.c I_CUT
"Cut: discard the choice points created since the clause was entered (pl-vmi.c)."
const I_CUT = code(53)
# PORT: pl-vmi.c I_EXITQUERY
"The one instruction of the top clause: return an answer from `PL_next_solution` (pl-vmi.c)."
const I_EXITQUERY = code(54)
# PORT: pl-vmi.c S_VIRGIN
"Supervisor: install the predicate's real supervisor and run it (pl-vmi.c)."
const S_VIRGIN = code(55)
# PORT: pl-vmi.c S_UNDEF
"Supervisor of a predicate with no clauses: the unknown-procedure path (pl-vmi.c; executed in V5)."
const S_UNDEF = code(56)
# PORT: pl-vmi.c S_STATIC
"Supervisor: select the first matching clause through the index, leaving a choice point (pl-vmi.c)."
const S_STATIC = code(57)
# PORT: pl-vmi.c S_DYNAMIC
"Supervisor of a dynamic predicate: `S_STATIC` (pl-vmi.c)."
const S_DYNAMIC = code(58)
# PORT: pl-vmi.c S_MULTIFILE
"Supervisor of a multifile predicate: `S_STATIC` (pl-vmi.c)."
const S_MULTIFILE = code(59)
# PORT: pl-vmi.c S_TRUSTME
"Supervisor of a predicate with one clause: run it; operand: the clause reference (pl-vmi.c)."
const S_TRUSTME = code(60)
# PORT: pl-vmi.c S_LIST
"Supervisor of a `[]`/`[_|_]` pair: run the clause the argument selects; operands: the argument, the two clause references (pl-vmi.c)."
const S_LIST = code(61)
# PORT: pl-vmi.c I_FCALLDETVA
"Call a deterministic foreign predicate with the `t0, ac, ctx` convention; operand: its index (pl-vmi.c)."
const I_FCALLDETVA = code(62)
# PORT: pl-vmi.c I_FCALLDET0
"Call a deterministic foreign predicate of 0 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET0 = code(63)
# PORT: pl-vmi.c I_FCALLDET1
"Call a deterministic foreign predicate of 1 argument, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET1 = code(64)
# PORT: pl-vmi.c I_FCALLDET2
"Call a deterministic foreign predicate of 2 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET2 = code(65)
# PORT: pl-vmi.c I_FCALLDET3
"Call a deterministic foreign predicate of 3 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET3 = code(66)
# PORT: pl-vmi.c I_FCALLDET4
"Call a deterministic foreign predicate of 4 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET4 = code(67)
# PORT: pl-vmi.c I_FCALLDET5
"Call a deterministic foreign predicate of 5 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET5 = code(68)
# PORT: pl-vmi.c I_FCALLDET6
"Call a deterministic foreign predicate of 6 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET6 = code(69)
# PORT: pl-vmi.c I_FCALLDET7
"Call a deterministic foreign predicate of 7 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET7 = code(70)
# PORT: pl-vmi.c I_FCALLDET8
"Call a deterministic foreign predicate of 8 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET8 = code(71)
# PORT: pl-vmi.c I_FCALLDET9
"Call a deterministic foreign predicate of 9 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET9 = code(72)
# PORT: pl-vmi.c I_FCALLDET10
"Call a deterministic foreign predicate of 10 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLDET10 = code(73)
# PORT: pl-vmi.c I_FEXITDET
"After a deterministic foreign call — never executed: the calls jump to its helper (pl-vmi.c)."
const I_FEXITDET = code(74)
# PORT: pl-vmi.c I_VAR
"`var/1` inline: continue if the variable at the operand's offset is an unbound variable, else fail (pl-vmi.c)."
const I_VAR = code(75)
# PORT: pl-vmi.c I_NONVAR
"`nonvar/1` inline: continue if the variable at the operand's offset is not an unbound variable, else fail (pl-vmi.c)."
const I_NONVAR = code(76)
# PORT: pl-vmi.c I_INTEGER
"`integer/1` inline: continue if the variable at the operand's offset is an integer, else fail (pl-vmi.c)."
const I_INTEGER = code(77)
# PORT: pl-vmi.c I_RATIONAL
"`rational/1` inline: continue if the variable at the operand's offset is a rational number, else fail (pl-vmi.c)."
const I_RATIONAL = code(78)
# PORT: pl-vmi.c I_FLOAT
"`float/1` inline: continue if the variable at the operand's offset is a float, else fail (pl-vmi.c)."
const I_FLOAT = code(79)
# PORT: pl-vmi.c I_NUMBER
"`number/1` inline: continue if the variable at the operand's offset is a number, else fail (pl-vmi.c)."
const I_NUMBER = code(80)
# PORT: pl-vmi.c I_ATOMIC
"`atomic/1` inline: continue if the variable at the operand's offset is atomic, else fail (pl-vmi.c)."
const I_ATOMIC = code(81)
# PORT: pl-vmi.c I_ATOM
"`atom/1` inline: continue if the variable at the operand's offset is a text atom, else fail (pl-vmi.c)."
const I_ATOM = code(82)
# PORT: pl-vmi.c I_STRING
"`string/1` inline: continue if the variable at the operand's offset is a string, else fail (pl-vmi.c)."
const I_STRING = code(83)
# PORT: pl-vmi.c I_COMPOUND
"`compound/1` inline: continue if the variable at the operand's offset is a compound, else fail (pl-vmi.c)."
const I_COMPOUND = code(84)
# PORT: pl-vmi.c I_CALLABLE
"`callable/1` inline: continue if the variable at the operand's offset is callable, else fail (pl-vmi.c)."
const I_CALLABLE = code(85)
# PORT: pl-vmi.c A_ADD_FC
"`NewVar is Var + Int` inline: the first operand's slot gets the second's value plus the literal (pl-vmi.c)."
const A_ADD_FC = code(86)
# PORT: pl-vmi.c B_UNIFY_FIRSTVAR
"`Var = Term` in a body, `Var` a first occurrence: the body code that follows builds `Term` into it (pl-vmi.c)."
const B_UNIFY_FIRSTVAR = code(87)
# PORT: pl-vmi.c B_UNIFY_VAR
"`Var = Term` in a body: the head code that follows unifies `Term` with the variable (pl-vmi.c)."
const B_UNIFY_VAR = code(88)
# PORT: pl-vmi.c B_UNIFY_EXIT
"The end of a body `Var = Term` (pl-vmi.c)."
const B_UNIFY_EXIT = code(89)
# PORT: pl-vmi.c B_UNIFY_FF
"`Var1 = Var2` in a body, both first occurrences: one fresh variable in both (pl-vmi.c)."
const B_UNIFY_FF = code(90)
# PORT: pl-vmi.c B_UNIFY_VF
"`Var1 = Var2`, the second a first occurrence: `B_UNIFY_FV` with the operands swapped (pl-vmi.c)."
const B_UNIFY_VF = code(91)
# PORT: pl-vmi.c B_UNIFY_FV
"`Var1 = Var2`, the first a first occurrence: it gets the second's value (pl-vmi.c)."
const B_UNIFY_FV = code(92)
# PORT: pl-vmi.c B_UNIFY_VV
"`Var1 = Var2` in a body, neither a first occurrence: unify them (pl-vmi.c)."
const B_UNIFY_VV = code(93)
# PORT: pl-vmi.c B_UNIFY_FC
"`Var = Const`, `Var` a first occurrence: it gets the constant (pl-vmi.c)."
const B_UNIFY_FC = code(94)
# PORT: pl-vmi.c B_UNIFY_VC
"`Var = Const` in a body: unify the variable with the constant (pl-vmi.c)."
const B_UNIFY_VC = code(95)
# PORT: pl-vmi.c B_EQ_VV
"`Var1 == Var2` inline (pl-vmi.c)."
const B_EQ_VV = code(96)
# PORT: pl-vmi.c B_EQ_VC
"`Var == Const` inline (pl-vmi.c)."
const B_EQ_VC = code(97)
# PORT: pl-vmi.c B_NEQ_VV
"`Var1 \\== Var2` inline (pl-vmi.c)."
const B_NEQ_VV = code(98)
# PORT: pl-vmi.c B_NEQ_VC
"`Var \\== Const` inline (pl-vmi.c)."
const B_NEQ_VC = code(99)
# PORT: pl-vmi.c C_VAR
"Make the operand's slot a fresh variable (pl-vmi.c)."
const C_VAR = code(100)
# PORT: pl-vmi.c I_FAIL
"`fail/0` inline (pl-vmi.c)."
const I_FAIL = code(101)
# PORT: pl-vmi.c I_TRUE
"`true/0` inline (pl-vmi.c)."
const I_TRUE = code(102)
# PORT: pl-vmi.c C_JMP
"Skip the operand's count of code words (pl-vmi.c)."
const C_JMP = code(103)
# PORT: pl-vmi.c C_OR
"Create a choice point in the clause: on backtracking, continue the operand's count further on (pl-vmi.c)."
const C_OR = code(104)
# PORT: pl-vmi.c C_VAR_N
"Make the second operand's count of slots, from the first operand's, fresh variables (pl-vmi.c)."
const C_VAR_N = code(105)
# PORT: pl-vmi.c C_IFTHENELSE
"`(A -> B ; C)`: keep the current choice point in the operand's slot, then as `C_OR` (pl-vmi.c)."
const C_IFTHENELSE = code(106)
# PORT: pl-vmi.c C_IFTHEN
"`(A -> B)`: keep the current choice point in the operand's slot (pl-vmi.c)."
const C_IFTHEN = code(107)
# PORT: pl-vmi.c C_CUT
"Commit a condition: discard the choice points made since the one the operand's slot keeps (pl-vmi.c)."
const C_CUT = code(108)
# PORT: pl-vmi.c C_FASTCOND
"`C_IFTHENELSE` for a condition of tests only: no choice point, a failing test jumps to the else branch (pl-vmi.c)."
const C_FASTCOND = code(109)
# PORT: pl-vmi.c C_FASTCUT
"Commit a fast condition: nothing to do unless it was turned into a normal one (pl-vmi.c)."
const C_FASTCUT = code(110)
# PORT: pl-vmi.c C_END
"The end of `(A -> B)`, for the decompiler (pl-vmi.c)."
const C_END = code(111)
# PORT: pl-vmi.c C_LCUT
"A `!` in the condition of `(A -> B ; C)`: cut the choice points made since the mark, not the mark (pl-vmi.c)."
const C_LCUT = code(112)
# PORT: pl-vmi.c C_LCUTIFTHEN
"A `!` in the condition of `(A -> B)` (pl-vmi.c)."
const C_LCUTIFTHEN = code(113)
# PORT: pl-vmi.c C_NOT
"`\\+ A`: as `C_IFTHENELSE`, under a name of its own for the decompiler (pl-vmi.c)."
const C_NOT = code(114)
# PORT: pl-vmi.c C_FAIL
"Fail: what `\\+ A` does once A succeeded and its choice points are cut (pl-vmi.c)."
const C_FAIL = code(115)
# PORT: pl-vmi.c C_SOFTIF
"`(A *-> B ; C)`: as `C_OR`, keeping the choice point it makes in the operand's slot (pl-vmi.c)."
const C_SOFTIF = code(116)
# PORT: pl-vmi.c C_SOFTCUT
"Commit `(A *-> B ; C)` to A's answers: take the condition's own choice point out of the chain, once (pl-vmi.c)."
const C_SOFTCUT = code(117)
# PORT: pl-vmi.c C_SOFTIFTHEN
"`(A *-> B)`: as `C_IFTHEN` (pl-vmi.c)."
const C_SOFTIFTHEN = code(118)
# PORT: pl-vmi.c C_SCUT
"The end of the condition of `(A *-> B)`: nothing to do (pl-vmi.c)."
const C_SCUT = code(119)
# PORT: pl-vmi.c C_LSCUT
"A `!` in the condition of `(A *-> B ; C)` (pl-vmi.c)."
const C_LSCUT = code(120)
# PORT: pl-vmi.c I_CALL1
"Call the goal in the new frame's first argument: a variable goal, or `call/1` (pl-vmi.c)."
const I_CALL1 = code(121)
# PORT: pl-vmi.c I_CALLN
"`call(Goal, A1, …)`: the operand is the count of extra arguments (pl-vmi.c)."
const I_CALLN = code(122)
# PORT: pl-vmi.c I_CATCH
"`catch/3`'s call of its goal, under a `CHP_CATCH` choice point (pl-vmi.c)."
const I_CATCH = code(123)
# PORT: pl-vmi.c I_EXITCATCH
"`catch/3`'s exit: drop its `CHP_CATCH` if the goal left no choice point (pl-vmi.c)."
const I_EXITCATCH = code(124)
# PORT: pl-vmi.c I_DET
"`\$/0`: cut, and the clause must then succeed without a choice point (pl-vmi.c)."
const I_DET = code(125)
# PORT: pl-vmi.c C_DET
"`\$(Goal)`: start a block that must succeed without a choice point; as `C_NOT` (pl-vmi.c)."
const C_DET = code(126)
# PORT: pl-vmi.c C_DETTRUE
"`\$(Goal)` after `Goal`: a choice point left is a determinism error (pl-vmi.c)."
const C_DETTRUE = code(127)
# PORT: pl-vmi.c C_DETFALSE
"`\$(Goal)` when `Goal` failed: a determinism error (pl-vmi.c)."
const C_DETFALSE = code(128)
# PORT: pl-vmi.c I_CALLCLEANUP
"The cleanup family's call of its goal, under a `CHP_CATCH` choice point; the frame gets `FR_CLEANUP` (pl-vmi.c)."
const I_CALLCLEANUP = code(129)
# PORT: pl-vmi.c I_EXITCLEANUP
"The cleanup family's exit: run the cleanup handler if the goal left no choice point (pl-vmi.c)."
const I_EXITCLEANUP = code(130)
# PORT: pl-vmi.c I_FOPENNDET
"A non-deterministic foreign call's first word: the first-call context, then `foreign_redo` (pl-vmi.c)."
const I_FOPENNDET = code(131)
# PORT: pl-vmi.c I_FCALLNDETVA
"Call a non-deterministic foreign predicate with the `t0, ac, ctx` convention; operand: its index (pl-vmi.c)."
const I_FCALLNDETVA = code(132)
# PORT: pl-vmi.c I_FCALLNDET0
"Call a non-deterministic foreign predicate of 0 arguments, `a1, a2, …` convention; operand: its index (pl-vmi.c)."
const I_FCALLNDET0 = code(133)
# PORT: pl-vmi.c I_FCALLNDET1
"As `I_FCALLNDET0`, 1 argument (pl-vmi.c)."
const I_FCALLNDET1 = code(134)
# PORT: pl-vmi.c I_FCALLNDET2
"As `I_FCALLNDET0`, 2 arguments (pl-vmi.c)."
const I_FCALLNDET2 = code(135)
# PORT: pl-vmi.c I_FCALLNDET3
"As `I_FCALLNDET0`, 3 arguments (pl-vmi.c)."
const I_FCALLNDET3 = code(136)
# PORT: pl-vmi.c I_FCALLNDET4
"As `I_FCALLNDET0`, 4 arguments (pl-vmi.c)."
const I_FCALLNDET4 = code(137)
# PORT: pl-vmi.c I_FCALLNDET5
"As `I_FCALLNDET0`, 5 arguments (pl-vmi.c)."
const I_FCALLNDET5 = code(138)
# PORT: pl-vmi.c I_FCALLNDET6
"As `I_FCALLNDET0`, 6 arguments (pl-vmi.c)."
const I_FCALLNDET6 = code(139)
# PORT: pl-vmi.c I_FCALLNDET7
"As `I_FCALLNDET0`, 7 arguments (pl-vmi.c)."
const I_FCALLNDET7 = code(140)
# PORT: pl-vmi.c I_FCALLNDET8
"As `I_FCALLNDET0`, 8 arguments (pl-vmi.c)."
const I_FCALLNDET8 = code(141)
# PORT: pl-vmi.c I_FCALLNDET9
"As `I_FCALLNDET0`, 9 arguments (pl-vmi.c)."
const I_FCALLNDET9 = code(142)
# PORT: pl-vmi.c I_FCALLNDET10
"As `I_FCALLNDET0`, 10 arguments (pl-vmi.c)."
const I_FCALLNDET10 = code(143)
# PORT: pl-vmi.c I_FEXITNDET
"A non-deterministic foreign call's exit: done, failed, or a retry context kept with its choice point (pl-vmi.c)."
const I_FEXITNDET = code(144)
# PORT: pl-vmi.c I_FREDO
"Where a non-deterministic foreign call's choice point resumes: the redo context, then the call again (pl-vmi.c)."
const I_FREDO = code(145)
# PORT: pl-vmi.c I_SSU_CHOICE
"End of the head of a `Head ?=> Body` clause: fail it if the head bound the goal, else enter the body (pl-vmi.c; executed in SSU2)."
const I_SSU_CHOICE = code(146)
# PORT: pl-vmi.c I_SSU_COMMIT
"End of the head of a `Head => Body` clause: fail it if the head bound the goal, else commit to it and enter the body (pl-vmi.c; executed in SSU2)."
const I_SSU_COMMIT = code(147)
# PORT: pl-vmi.c S_SSU_DET
"Supervisor prefix of an SSU predicate (`P_SSU_DET`): mark the frame `FR_SSU_DET` (pl-vmi.c; executed in SSU2)."
const S_SSU_DET = code(148)
# PORT: pl-vmi.c S_DET
"Supervisor prefix of a `det/1` predicate (`P_DET`): mark the frame `FR_DET` (pl-vmi.c; SSU1b)."
const S_DET = code(149)
# PORT: pl-vmi.c I_CONTEXT
"After `I_ENTER`: a clause whose body module is not its predicate's sets the frame's context to it unless the predicate is transparent; operand: the module (pl-vmi.c; MOD3a)."
const I_CONTEXT = code(150)
# PORT: pl-vmi.c I_CALLM
"Call a procedure of another module than the clause's (`M:Goal` in a body); operands: the module, the procedure (pl-vmi.c; MOD3a)."
const I_CALLM = code(151)
# PORT: pl-vmi.c I_DEPARTM
"`I_CALLM` as the clause's last call: the frame takes the module as its context and departs, unless a choice point or `last_call` forbids it (pl-vmi.c; MOD3a)."
const I_DEPARTM = code(152)
# PORT: pl-vmi.c S_MQUAL
"Supervisor of a transparent `meta_predicate`: qualify the argument in the operand's slot with the frame's context module (pl-vmi.c; MOD4)."
const S_MQUAL = code(153)
# PORT: pl-vmi.c S_LMQUAL
"The last `S_MQUAL` of a supervisor: qualify the argument, then set the frame's context to its predicate's module (pl-vmi.c; MOD4)."
const S_LMQUAL = code(154)
# PORT: pl-vmi.c I_DEPARTATM
"`I_CALLATM` as the clause's last call: skip the `:`-qualifier operand and continue as `I_DEPARTM` (pl-vmi.c; MOD3b)."
const I_DEPARTATM = code(155)
# PORT: pl-vmi.c I_CALLATM
"Call a procedure with a fixed context module (`Goal@Module` in a body); operands: the procedure-module (for the decompiler, 0 = the clause's), the context module, the procedure (pl-vmi.c; MOD3b)."
const I_CALLATM = code(156)
# PORT: pl-vmi.c I_DEPARTATMV
"`I_CALLATMV` as the clause's last call: the frame takes the module in the variable as its context and departs, unless a choice point or `last_call` forbids it (pl-vmi.c; MOD3b)."
const I_DEPARTATMV = code(157)
# PORT: pl-vmi.c I_CALLATMV
"Call a procedure with the context module in a variable (`Goal@M` in a body); operands: the procedure-module, the variable, the procedure (pl-vmi.c; MOD3b)."
const I_CALLATMV = code(158)
# PORT: pl-vmi.c B_ARG_CF
"`arg(Int, Var, FirstVar)` inline in a body: operands the integer, the compound's variable, the first variable (pl-vmi.c)."
const B_ARG_CF = code(159)
# PORT: pl-vmi.c B_ARG_VF
"`arg(Var, Var, FirstVar)` inline in a body: operands the index variable, the compound's variable, the first variable (pl-vmi.c)."
const B_ARG_VF = code(160)
# PORT: pl-vmi.c I_YIELD
"`'\$yield'`: yield control from this engine (pl-vmi.c; `'\$engine_yield'/2`'s body). Compiled since LB4 b2; run: CONT1, in an engine S13YLD."
const I_YIELD = code(161)
# PORT: pl-vmi.c I_CUTCHP
"`'\$cut'`: cut every choice point after the one in the frame's first argument (pl-vmi.c; `prolog_cut_to/1`'s body)."
const I_CUTCHP = code(162)
# PORT: pl-vmi.c S_THREAD_LOCAL
"Supervisor of a thread-local predicate: continue in the calling thread's own definition of it (pl-vmi.c:3499-3508 at 18168e629eab)."
const S_THREAD_LOCAL = code(163)
# PORT: pl-vmi.c S_INCR_DYNAMIC
"Supervisor of an incremental dynamic predicate: add the IDG edge from the current table to the call's dynamic table, then `S_STATIC` (pl-vmi.c:3522-3553 at 18168e629eab; TAB1 TB6)."
const S_INCR_DYNAMIC = code(164)
# PORT: pl-vmi.c S_WRAP
"Supervisor of a closure's copy of a wrapped predicate: continue in the wrapped predicate's own supervisor (pl-vmi.c; TAB1-min declares it, WRAP1 ports the body)."
const S_WRAP = code(165)
# PORT: pl-vmi.c S_CALLWRAPPER
"Supervisor of a wrapped predicate: run the wrapper clause the operand names (pl-vmi.c); operands: the clause reference, the closure atom, the wrapper's name (TAB1-min declares it, WRAP1 ports the body)."
const S_CALLWRAPPER = code(166)
# PORT: pl-vmi.c S_TABLED
"Supervisor of the `table` wrapper of a variant tabled predicate: the answer trie of a complete table, else `S_CALLWRAPPER`; the operands are `S_CALLWRAPPER`'s (pl-vmi.c; TAB1-min declares it, the body is refused until TAB1)."
const S_TABLED = code(167)
# PORT: pl-vmi.c A_ENTER
"Enter arithmetic mode (pl-vmi.c); body: arithmetic-c."
const A_ENTER = code(168)
# PORT: pl-vmi.c A_INTEGER
"Push the operand (a signed code) as an integer on the arithmetic stack (pl-vmi.c)."
const A_INTEGER = code(169)
# PORT: pl-vmi.c A_MPZ
"Push an integer that is not tagged on the arithmetic stack; operand: its literal (pl-vmi.c)."
const A_MPZ = code(170)
# PORT: pl-vmi.c A_MPQ
"Push a rational that is not an integer on the arithmetic stack; operand: its literal (pl-vmi.c)."
const A_MPQ = code(171)
# PORT: pl-vmi.c A_DOUBLE
"Push a float on the arithmetic stack; operand: its literal (pl-vmi.c)."
const A_DOUBLE = code(172)
# PORT: pl-vmi.c A_VAR
"Push the value of the variable at the operand's slot on the arithmetic stack, evaluating it (pl-vmi.c)."
const A_VAR = code(173)
# PORT: pl-vmi.c A_VAR0
"`A_VAR` of slot 0 (pl-vmi.c)."
const A_VAR0 = code(174)
# PORT: pl-vmi.c A_VAR1
"`A_VAR` of slot 1 (pl-vmi.c)."
const A_VAR1 = code(175)
# PORT: pl-vmi.c A_VAR2
"`A_VAR` of slot 2 (pl-vmi.c)."
const A_VAR2 = code(176)
# PORT: pl-vmi.c A_FUNC0
"Run the operand's arithmetic function of no arguments (pl-vmi.c)."
const A_FUNC0 = code(177)
# PORT: pl-vmi.c A_FUNC1
"Run the operand's arithmetic function on the top number (pl-vmi.c)."
const A_FUNC1 = code(178)
# PORT: pl-vmi.c A_FUNC2
"Run the operand's arithmetic function on the top two numbers (pl-vmi.c)."
const A_FUNC2 = code(179)
# PORT: pl-vmi.c A_FUNC
"Run the first operand's arithmetic function on the top (second operand) numbers (pl-vmi.c)."
const A_FUNC = code(180)
# PORT: pl-vmi.c A_ROUNDTOWARDS_A
"Push the rounding mode found, set the operand's mode (`roundtoward/2` with an atom mode, pl-vmi.c)."
const A_ROUNDTOWARDS_A = code(181)
# PORT: pl-vmi.c A_ROUNDTOWARDS_V
"Push the rounding mode found, set the mode the operand's variable holds (`roundtoward/2`, pl-vmi.c)."
const A_ROUNDTOWARDS_V = code(182)
# PORT: pl-vmi.c A_ADD
"`A_FUNC2` of `+/2`: add the top two numbers (pl-vmi.c)."
const A_ADD = code(183)
# PORT: pl-vmi.c A_MUL
"`A_FUNC2` of `*/2`: multiply the top two numbers (pl-vmi.c)."
const A_MUL = code(184)
# PORT: pl-vmi.c A_LT
"`A < B` on the top two numbers (pl-vmi.c)."
const A_LT = code(185)
# PORT: pl-vmi.c A_LE
"`A =< B` on the top two numbers (pl-vmi.c)."
const A_LE = code(186)
# PORT: pl-vmi.c A_GT
"`A > B` on the top two numbers (pl-vmi.c)."
const A_GT = code(187)
# PORT: pl-vmi.c A_GE
"`A >= B` on the top two numbers (pl-vmi.c)."
const A_GE = code(188)
# PORT: pl-vmi.c A_EQ
"`A =:= B` on the top two numbers (pl-vmi.c)."
const A_EQ = code(189)
# PORT: pl-vmi.c A_NE
"`A =\\= B` on the top two numbers (pl-vmi.c)."
const A_NE = code(190)
# PORT: pl-vmi.c A_IS
"`A is B`: unify the argument pushed (body mode) with the number on top (pl-vmi.c)."
const A_IS = code(191)
# PORT: pl-vmi.c A_FIRSTVAR_IS
"`A is B`, `A` a first occurrence: the slot gets the number on top (pl-vmi.c)."
const A_FIRSTVAR_IS = code(192)
# PORT: pl-vmi.c I_RESET
"`'\$reset'`, first half: start the goal of `reset/3` (or `'\$tbl_reset'/6`) under a reset marker (pl-vmi.c). Compiled since LB4 b2; run: CONT1."
const I_RESET = code(193)
# PORT: pl-vmi.c I_EXITRESET
"`'\$reset'`, second half: the goal of `reset/3` exited, the continuation is 0 (pl-vmi.c). Compiled since LB4 b2; run: CONT1."
const I_EXITRESET = code(194)
# PORT: pl-vmi.c I_CALLCONT
"`'\$call_continuation'(Cont)` on a variable already seen: call a continuation (pl-vmi.c). Compiled since LB4 b2; run: CONT1."
const I_CALLCONT = code(195)
# PORT: pl-vmi.c I_SHIFT
"`'\$shift'(Ball)` on a variable already seen: shift to the nearest reset (pl-vmi.c). Compiled since LB4 b2; run: CONT1."
const I_SHIFT = code(196)
# PORT: pl-vmi.c I_SHIFTCP
"`'\$shift_for_copy'(Ball)` on a variable already seen: `I_SHIFT` for a copied continuation (pl-vmi.c). Compiled since LB4 b2; run: CONT1."
const I_SHIFTCP = code(197)
# TR4 (compiled tries): `S_TRIE_GEN` (pl-vmi.c:5937) and the `T_*` family (pl-vmi.c:6134-6660) in pl-vmi.c's order. `T_SMALLINTW`/
# `T_TRY_SMALLINTW` are not declared, as `H_SMALLINTW` (`CODES_PER_WORD == 1`: compile_trie never emits them, pl-trie.c:4645).
# OPERANDS (DIVERGES): `T_FUNCTOR`'s is the functor word and `T_ATOM`'s the atom word, as upstream's (a trie clause is never
# decompiled or indexed, so no literal is packed in, unlike `H_FUNCTOR`/`H_ATOM`); `T_SMALLINT`'s the tagged word, as
# `H_SMALLINT`'s; `T_FLOAT`/`T_MPZ`/`T_STRING` carry ONE word, the index of the value in the clause's literal table, as `H_FLOAT`
# (upstream: the double, or a `VM_DYNARGC` block); `T_DELAY`'s is the node handle `trie_node_handle` (upstream: the node pointer);
# a `T_TRY_*`'s first operand is the else offset, as upstream's (`CA1_JUMP`, filled by `fixup_else`).
# PORT: pl-vmi.c S_TRIE_GEN
"Supervisor of `trie_gen_compiled/2,3`: compile the trie in the first argument on demand and run its clause in the same frame (pl-vmi.c; TR4)."
const S_TRIE_GEN = code(198)
# PORT: pl-vmi.c T_TRIE_GEN2
"First instruction of a compiled trie of `trie_gen_compiled/2`: set up the trie state of the frame (pl-vmi.c; TR4)."
const T_TRIE_GEN2 = code(199)
# PORT: pl-vmi.c T_TRIE_GEN3
"First instruction of a compiled trie of `trie_gen_compiled/3`: set up the trie state of the frame (pl-vmi.c; TR4)."
const T_TRIE_GEN3 = code(200)
# PORT: pl-vmi.c T_VALUE
"Continue with the value of a compiled trie map: unwind the argument stack, the term is argument 2 (pl-vmi.c; TR4)."
const T_VALUE = code(201)
# PORT: pl-vmi.c T_DELAY
"Push the condition of a conditional answer of a compiled trie on the delay list; operand the node handle (pl-vmi.c; TR4 declares it, the body is TB4's)."
const T_DELAY = code(202)
# PORT: pl-vmi.c T_TRY_FUNCTOR
"`T_FUNCTOR` with an alternative: a CHP_JUMP choice point to the else operand (pl-vmi.c; TR4)."
const T_TRY_FUNCTOR = code(203)
# PORT: pl-vmi.c T_FUNCTOR
"Unify the current trie position with a compound of the functor operand and descend into it (pl-vmi.c; TR4)."
const T_FUNCTOR = code(204)
# PORT: pl-vmi.c T_POP
"Leave the current compound of a compiled trie (pl-vmi.c; TR4)."
const T_POP = code(205)
# PORT: pl-vmi.c T_POPN
"Leave N compounds of a compiled trie (pl-vmi.c; TR4)."
const T_POPN = code(206)
# PORT: pl-vmi.c T_TRY_VAR
"`T_VAR` with an alternative (pl-vmi.c; TR4)."
const T_TRY_VAR = code(207)
# PORT: pl-vmi.c T_VAR
"Unify the current trie position with trie variable N (pl-vmi.c; TR4)."
const T_VAR = code(208)
# PORT: pl-vmi.c T_TRY_ATTVARA
"`T_ATTVARA` with an alternative (pl-vmi.c; TR4)."
const T_TRY_ATTVARA = code(209)
# PORT: pl-vmi.c T_ATTVARA
"Start attributed trie variable N: create it on its first occurrence and descend into its attributes (pl-vmi.c; TR4)."
const T_ATTVARA = code(210)
# PORT: pl-vmi.c T_TRY_ATTVARZ
"`T_ATTVARZ` with an alternative (pl-vmi.c; TR4)."
const T_TRY_ATTVARZ = code(211)
# PORT: pl-vmi.c T_ATTVARZ
"End attributed trie variable N: bind the position it stands for (pl-vmi.c `t_attvarz`, istable false; TR4)."
const T_ATTVARZ = code(212)
# PORT: pl-vmi.c T_TRY_ATTVARZT
"`T_ATTVARZT` with an alternative (pl-vmi.c; TR4)."
const T_TRY_ATTVARZT = code(213)
# PORT: pl-vmi.c T_ATTVARZT
"`T_ATTVARZ` for a table's trie: a trailed assignment instead of `assignAttVar` (pl-vmi.c `t_attvarz`, istable true; TR4)."
const T_ATTVARZT = code(214)
# PORT: pl-vmi.c T_TRY_FLOAT
"`T_FLOAT` with an alternative (pl-vmi.c; TR4)."
const T_TRY_FLOAT = code(215)
# PORT: pl-vmi.c T_FLOAT
"Unify the current trie position with the float of the literal operand (pl-vmi.c; TR4)."
const T_FLOAT = code(216)
# PORT: pl-vmi.c T_TRY_MPZ
"`T_MPZ` with an alternative (pl-vmi.c; TR4)."
const T_TRY_MPZ = code(217)
# PORT: pl-vmi.c T_MPZ
"Unify the current trie position with the big integer (or other indirect) of the literal operand (pl-vmi.c; TR4)."
const T_MPZ = code(218)
# PORT: pl-vmi.c T_TRY_STRING
"`T_STRING` with an alternative (pl-vmi.c; TR4)."
const T_TRY_STRING = code(219)
# PORT: pl-vmi.c T_STRING
"Unify the current trie position with the string of the literal operand (pl-vmi.c; TR4)."
const T_STRING = code(220)
# PORT: pl-vmi.c T_TRY_ATOM
"`T_ATOM` with an alternative (pl-vmi.c; TR4)."
const T_TRY_ATOM = code(221)
# PORT: pl-vmi.c T_ATOM
"Unify the current trie position with the atom word operand (pl-vmi.c `t_const`; TR4)."
const T_ATOM = code(222)
# PORT: pl-vmi.c T_TRY_SMALLINT
"`T_SMALLINT` with an alternative (pl-vmi.c; TR4)."
const T_TRY_SMALLINT = code(223)
# PORT: pl-vmi.c T_SMALLINT
"Unify the current trie position with the tagged integer operand (pl-vmi.c `t_const`; TR4)."
const T_SMALLINT = code(224)
# PORT: pl-vmi.c T_CHECKWAKEUP
"Run the wakeup goals of a compiled trie's answer before `I_EXIT` (pl-vmi.c; TR4)."
const T_CHECKWAKEUP = code(225)

# PORT: pl-incl.h code_info
# DIVERGES: `arguments` counts the kernel's operand WORDS — a literal is one (see above), where
# upstream's `H_MPZ`/`H_MPQ`/`H_STRING` and their `B_` forms declare `VM_DYNARGC`. `argtype` is four
# kinds padded with 0, as upstream's (`VM_ARGC` is 4). No `code` field: the table is indexed by
# opcode + 1.
"What `codeTable` records of an instruction: its name, flags (`VIF_*`), operand words and operand kinds (pl-incl.h)."
struct code_info
    name::Symbol                    # name of the code
    flags::UInt8                    # Addional flags (VIF_*)
    arguments::Int                  # #args code takes
    argtype::NTuple{4, UInt8}       # Argument type(s) code takes
end

# the table `codeTable` reads, indexed by opcode + 1 (pl-codetable.c's array) — a comment, not a
# docstring, as for every module-level constant the global-state lint reads
const _CODE_TABLE = (
    code_info(:D_BREAK, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_NOP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:H_ATOM, 0x00, 1, (CA1_DATA, 0x00, 0x00, 0x00)),
    code_info(:H_SMALLINT, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:H_NIL, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:H_FLOAT, 0x00, 1, (CA1_FLOAT, 0x00, 0x00, 0x00)),
    code_info(:H_MPZ, 0x00, 1, (CA1_MPZ, 0x00, 0x00, 0x00)),
    code_info(:H_MPQ, 0x00, 1, (CA1_MPQ, 0x00, 0x00, 0x00)),
    code_info(:H_STRING, 0x00, 1, (CA1_STRING, 0x00, 0x00, 0x00)),
    code_info(:H_VOID, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:H_VOID_N, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:H_VAR, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:H_FIRSTVAR, 0x00, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:H_FUNCTOR, 0x00, 1, (CA1_FUNC, 0x00, 0x00, 0x00)),
    code_info(:H_RFUNCTOR, 0x00, 1, (CA1_FUNC, 0x00, 0x00, 0x00)),
    code_info(:H_LIST, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:H_RLIST, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:H_POP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:H_LIST_FF, 0x00, 2, (CA1_FVAR, CA1_FVAR, 0x00, 0x00)),
    code_info(:B_ATOM, VIF_LCO, 1, (CA1_DATA, 0x00, 0x00, 0x00)),
    code_info(:B_SMALLINT, VIF_LCO, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:B_NIL, VIF_LCO, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_FLOAT, 0x00, 1, (CA1_FLOAT, 0x00, 0x00, 0x00)),
    code_info(:B_MPZ, 0x00, 1, (CA1_MPZ, 0x00, 0x00, 0x00)),
    code_info(:B_MPQ, 0x00, 1, (CA1_MPQ, 0x00, 0x00, 0x00)),
    code_info(:B_STRING, 0x00, 1, (CA1_STRING, 0x00, 0x00, 0x00)),
    code_info(:B_ARGVAR, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:B_VAR0, VIF_LCO, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_VAR1, VIF_LCO, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_VAR2, VIF_LCO, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_VAR, VIF_LCO, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:B_ARGFIRSTVAR, 0x00, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:B_FIRSTVAR, 0x00, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:B_VOID, VIF_LCO, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_FUNCTOR, 0x00, 1, (CA1_FUNC, 0x00, 0x00, 0x00)),
    code_info(:B_RFUNCTOR, 0x00, 1, (CA1_FUNC, 0x00, 0x00, 0x00)),
    code_info(:B_LIST, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_RLIST, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_POP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CHP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_ENTER, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CALL, VIF_BREAK, 1, (CA1_LPROC, 0x00, 0x00, 0x00)),
    code_info(:I_DEPART, VIF_BREAK, 1, (CA1_LPROC, 0x00, 0x00, 0x00)),
    code_info(:I_EXIT, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_EXITFACT, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:L_NOLCO, 0x00, 1, (CA1_JUMP, 0x00, 0x00, 0x00)),
    code_info(:L_VAR, 0x00, 2, (CA1_FVAR, CA1_VAR, 0x00, 0x00)),
    code_info(:L_VOID, 0x00, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:L_ATOM, 0x00, 2, (CA1_FVAR, CA1_DATA, 0x00, 0x00)),
    code_info(:L_NIL, 0x00, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:L_SMALLINT, 0x00, 2, (CA1_FVAR, CA1_INTEGER, 0x00, 0x00)),
    code_info(:I_LCALL, 0x00, 1, (CA1_LPROC, 0x00, 0x00, 0x00)),
    code_info(:I_TCALL, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CUT, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_EXITQUERY, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_VIRGIN, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_UNDEF, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_STATIC, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_DYNAMIC, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_MULTIFILE, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_TRUSTME, 0x00, 1, (CA1_CLAUSEREF, 0x00, 0x00, 0x00)),
    code_info(:S_LIST, 0x00, 3, (CA1_INTEGER, CA1_CLAUSEREF, CA1_CLAUSEREF, 0x00)),
    code_info(:I_FCALLDETVA, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET0, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET1, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET2, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET3, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET4, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET5, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET6, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET7, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET8, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET9, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLDET10, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FEXITDET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_VAR, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_NONVAR, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_INTEGER, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_RATIONAL, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_FLOAT, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_NUMBER, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_ATOMIC, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_ATOM, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_STRING, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_COMPOUND, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_CALLABLE, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:A_ADD_FC, VIF_BREAK, 3, (CA1_FVAR, CA1_VAR, CA1_INTEGER, 0x00)),
    code_info(:B_UNIFY_FIRSTVAR, VIF_BREAK, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:B_UNIFY_VAR, VIF_BREAK, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:B_UNIFY_EXIT, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:B_UNIFY_FF, VIF_BREAK, 2, (CA1_FVAR, CA1_FVAR, 0x00, 0x00)),
    code_info(:B_UNIFY_VF, VIF_BREAK, 2, (CA1_FVAR, CA1_VAR, 0x00, 0x00)),
    code_info(:B_UNIFY_FV, VIF_BREAK, 2, (CA1_FVAR, CA1_VAR, 0x00, 0x00)),
    code_info(:B_UNIFY_VV, VIF_BREAK, 2, (CA1_VAR, CA1_VAR, 0x00, 0x00)),
    code_info(:B_UNIFY_FC, VIF_BREAK, 2, (CA1_FVAR, CA1_DATA, 0x00, 0x00)),
    code_info(:B_UNIFY_VC, VIF_BREAK, 2, (CA1_VAR, CA1_DATA, 0x00, 0x00)),
    code_info(:B_EQ_VV, VIF_BREAK, 2, (CA1_VAR, CA1_VAR, 0x00, 0x00)),
    code_info(:B_EQ_VC, VIF_BREAK, 2, (CA1_VAR, CA1_DATA, 0x00, 0x00)),
    code_info(:B_NEQ_VV, VIF_BREAK, 2, (CA1_VAR, CA1_VAR, 0x00, 0x00)),
    code_info(:B_NEQ_VC, VIF_BREAK, 2, (CA1_VAR, CA1_DATA, 0x00, 0x00)),
    code_info(:C_VAR, 0x00, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:I_FAIL, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_TRUE, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:C_JMP, 0x00, 1, (CA1_JUMP, 0x00, 0x00, 0x00)),
    code_info(:C_OR, 0x00, 1, (CA1_JUMP, 0x00, 0x00, 0x00)),
    code_info(:C_VAR_N, 0x00, 2, (CA1_FVAR, CA1_INTEGER, 0x00, 0x00)),
    code_info(:C_IFTHENELSE, 0x00, 2, (CA1_CHP, CA1_JUMP, 0x00, 0x00)),
    code_info(:C_IFTHEN, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_CUT, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_FASTCOND, 0x00, 2, (CA1_CHP, CA1_JUMP, 0x00, 0x00)),
    code_info(:C_FASTCUT, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_END, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:C_LCUT, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_LCUTIFTHEN, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_NOT, 0x00, 2, (CA1_CHP, CA1_JUMP, 0x00, 0x00)),
    code_info(:C_FAIL, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:C_SOFTIF, 0x00, 2, (CA1_CHP, CA1_JUMP, 0x00, 0x00)),
    code_info(:C_SOFTCUT, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_SOFTIFTHEN, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_SCUT, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:C_LSCUT, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:I_CALL1, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CALLN, VIF_BREAK, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:I_CATCH, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_EXITCATCH, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_DET, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:C_DET, 0x00, 2, (CA1_CHP, CA1_JUMP, 0x00, 0x00)),
    code_info(:C_DETTRUE, 0x00, 1, (CA1_CHP, 0x00, 0x00, 0x00)),
    code_info(:C_DETFALSE, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CALLCLEANUP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_EXITCLEANUP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_FOPENNDET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDETVA, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET0, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET1, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET2, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET3, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET4, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET5, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET6, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET7, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET8, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET9, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FCALLNDET10, 0x00, 1, (CA1_FOREIGN, 0x00, 0x00, 0x00)),
    code_info(:I_FEXITNDET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_FREDO, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_SSU_CHOICE, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_SSU_COMMIT, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_SSU_DET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_DET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CONTEXT, 0x00, 1, (CA1_MODULE, 0x00, 0x00, 0x00)),
    code_info(:I_CALLM, VIF_BREAK, 2, (CA1_MODULE, CA1_PROC, 0x00, 0x00)),
    code_info(:I_DEPARTM, VIF_BREAK, 2, (CA1_MODULE, CA1_PROC, 0x00, 0x00)),
    code_info(:S_MQUAL, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:S_LMQUAL, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_DEPARTATM, VIF_BREAK, 3, (CA1_MODULE, CA1_MODULE, CA1_PROC, 0x00)),
    code_info(:I_CALLATM, VIF_BREAK, 3, (CA1_MODULE, CA1_MODULE, CA1_PROC, 0x00)),
    code_info(:I_DEPARTATMV, VIF_BREAK, 3, (CA1_MODULE, CA1_VAR, CA1_PROC, 0x00)),
    code_info(:I_CALLATMV, VIF_BREAK, 3, (CA1_MODULE, CA1_VAR, CA1_PROC, 0x00)),
    code_info(:B_ARG_CF, VIF_BREAK, 3, (CA1_INTEGER, CA1_VAR, CA1_FVAR, 0x00)),
    code_info(:B_ARG_VF, VIF_BREAK, 3, (CA1_VAR, CA1_VAR, CA1_FVAR, 0x00)),
    code_info(:I_YIELD, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CUTCHP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_THREAD_LOCAL, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_INCR_DYNAMIC, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_WRAP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:S_CALLWRAPPER, 0x00, 3, (CA1_CLAUSEREF, CA1_DATA, CA1_DATA, 0x00)),
    code_info(:S_TABLED, 0x00, 3, (CA1_CLAUSEREF, CA1_DATA, CA1_DATA, 0x00)),
    code_info(:A_ENTER, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_INTEGER, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:A_MPZ, 0x00, 1, (CA1_MPZ, 0x00, 0x00, 0x00)),
    code_info(:A_MPQ, 0x00, 1, (CA1_MPQ, 0x00, 0x00, 0x00)),
    code_info(:A_DOUBLE, 0x00, 1, (CA1_FLOAT, 0x00, 0x00, 0x00)),
    code_info(:A_VAR, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:A_VAR0, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_VAR1, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_VAR2, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_FUNC0, 0x00, 1, (CA1_AFUNC, 0x00, 0x00, 0x00)),
    code_info(:A_FUNC1, 0x00, 1, (CA1_AFUNC, 0x00, 0x00, 0x00)),
    code_info(:A_FUNC2, 0x00, 1, (CA1_AFUNC, 0x00, 0x00, 0x00)),
    code_info(:A_FUNC, 0x00, 2, (CA1_AFUNC, CA1_INTEGER, 0x00, 0x00)),
    code_info(:A_ROUNDTOWARDS_A, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:A_ROUNDTOWARDS_V, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:A_ADD, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_MUL, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_LT, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_LE, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_GT, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_GE, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_EQ, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_NE, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_IS, VIF_BREAK, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:A_FIRSTVAR_IS, VIF_BREAK, 1, (CA1_FVAR, 0x00, 0x00, 0x00)),
    code_info(:I_RESET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_EXITRESET, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:I_CALLCONT, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_SHIFT, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:I_SHIFTCP, 0x00, 1, (CA1_VAR, 0x00, 0x00, 0x00)),
    code_info(:S_TRIE_GEN, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:T_TRIE_GEN2, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:T_TRIE_GEN3, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:T_VALUE, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:T_DELAY, 0x00, 1, (CA1_TRIE_NODE, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_FUNCTOR, 0x00, 2, (CA1_JUMP, CA1_FUNC, 0x00, 0x00)),
    code_info(:T_FUNCTOR, 0x00, 1, (CA1_FUNC, 0x00, 0x00, 0x00)),
    code_info(:T_POP, 0x00, 0, (0x00, 0x00, 0x00, 0x00)),
    code_info(:T_POPN, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_VAR, 0x00, 2, (CA1_JUMP, CA1_INTEGER, 0x00, 0x00)),
    code_info(:T_VAR, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_ATTVARA, 0x00, 2, (CA1_JUMP, CA1_INTEGER, 0x00, 0x00)),
    code_info(:T_ATTVARA, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_ATTVARZ, 0x00, 2, (CA1_JUMP, CA1_INTEGER, 0x00, 0x00)),
    code_info(:T_ATTVARZ, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_ATTVARZT, 0x00, 2, (CA1_JUMP, CA1_INTEGER, 0x00, 0x00)),
    code_info(:T_ATTVARZT, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_FLOAT, 0x00, 2, (CA1_JUMP, CA1_FLOAT, 0x00, 0x00)),
    code_info(:T_FLOAT, 0x00, 1, (CA1_FLOAT, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_MPZ, 0x00, 2, (CA1_JUMP, CA1_MPZ, 0x00, 0x00)),
    code_info(:T_MPZ, 0x00, 1, (CA1_MPZ, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_STRING, 0x00, 2, (CA1_JUMP, CA1_STRING, 0x00, 0x00)),
    code_info(:T_STRING, 0x00, 1, (CA1_STRING, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_ATOM, 0x00, 2, (CA1_JUMP, CA1_DATA, 0x00, 0x00)),
    code_info(:T_ATOM, 0x00, 1, (CA1_DATA, 0x00, 0x00, 0x00)),
    code_info(:T_TRY_SMALLINT, 0x00, 2, (CA1_JUMP, CA1_INTEGER, 0x00, 0x00)),
    code_info(:T_SMALLINT, 0x00, 1, (CA1_INTEGER, 0x00, 0x00, 0x00)),
    code_info(:T_CHECKWAKEUP, 0x00, 0, (0x00, 0x00, 0x00, 0x00))
)

# ── instructions and helpers with a name here and no code (VMIPLAN3: the `clear_unused_stack` form) ─────────
# PORT: pl-vmi.c H_SMALLINTW
# DIVERGES: `H_SMALLINTW` is `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1, so a tagged integer always fits one
# code word and the compiler uses `H_SMALLINT`); the kernel declares no code for it, and this function stands for the
# instruction by name only: it writes nothing and returns nothing.
"The instruction `H_SMALLINTW` (pl-vmi.c): `assert(0)` on a 64-bit build; its operand is one word. A no-op here."
function H_SMALLINTW(word::Int)::Nothing
    return nothing
end
# PORT: pl-vmi.c B_SMALLINTW
# DIVERGES: `B_SMALLINTW` is `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1, so a tagged integer always fits one
# code word and the compiler uses `B_SMALLINT`); the kernel declares no code for it, and this function stands for the
# instruction by name only: it writes nothing and returns nothing.
"The instruction `B_SMALLINTW` (pl-vmi.c): `assert(0)` on a 64-bit build; its operand is one word. A no-op here."
function B_SMALLINTW(word::Int)::Nothing
    return nothing
end
# PORT: pl-vmi.c L_SMALLINTW
# DIVERGES: `L_SMALLINTW` is `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1, so a tagged integer always fits one
# code word and the compiler uses `L_SMALLINT`); the kernel declares no code for it, and this function stands for the
# instruction by name only: it writes nothing and returns nothing.
"The instruction `L_SMALLINTW` (pl-vmi.c): `assert(0)` on a 64-bit build; its operand is one word. A no-op here."
function L_SMALLINTW(word::Int)::Nothing
    return nothing
end
# PORT: pl-vmi.c A_INTEGERW
# DIVERGES: `A_INTEGERW` is `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1, so a tagged integer always fits one
# code word and the compiler uses `A_INTEGER`); the kernel declares no code for it, and this function stands for the
# instruction by name only: it writes nothing and returns nothing.
"The instruction `A_INTEGERW` (pl-vmi.c): `assert(0)` on a 64-bit build; its operand is one word. A no-op here."
function A_INTEGERW(word::Int)::Nothing
    return nothing
end
# PORT: pl-vmi.c T_TRY_SMALLINTW
# DIVERGES: `T_TRY_SMALLINTW` is `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1, so a tagged integer always fits one
# code word and the compiler uses `T_TRY_SMALLINT`); the kernel declares no code for it, and this function stands for the
# instruction by name only: it writes nothing and returns nothing.
"The instruction `T_TRY_SMALLINTW` (pl-vmi.c): `assert(0)` on a 64-bit build; its operand is one word. A no-op here."
function T_TRY_SMALLINTW(word::Int)::Nothing
    return nothing
end
# PORT: pl-vmi.c T_SMALLINTW
# DIVERGES: `T_SMALLINTW` is `assert(0)` upstream on a 64-bit build (`CODES_PER_WORD` is 1, so a tagged integer always fits one
# code word and the compiler uses `T_SMALLINT`); the kernel declares no code for it, and this function stands for the
# instruction by name only: it writes nothing and returns nothing.
"The instruction `T_SMALLINTW` (pl-vmi.c): `assert(0)` on a 64-bit build; its operand is one word. A no-op here."
function T_SMALLINTW(word::Int)::Nothing
    return nothing
end
# PORT: pl-vmi.c B_THROW
# DIVERGES: `throw/1` compiles as a call to the predicate here, so the compiler puts no `B_THROW` into a clause
# (upstream's body, pl-vmi.c:4955, raises the term at the top of the argument frame and throws); the instruction can
# only come from `'$vm_assert'/3`, and the call to the predicate does the raising. This function stands for the
# instruction by name: it writes nothing and returns nothing.
"The instruction `B_THROW` (pl-vmi.c): raise the term in the first argument slot. A no-op here; `throw/1` is a call."
function B_THROW()::Nothing
    return nothing
end
# PORT: pl-vmi.c bvar_globalise
# DIVERGES: upstream's helper (pl-vmi.c:1125, the `isVar(*p)` arm of `B_VAR`) makes a variable in the frame a
# global-stack cell; a kernel slot is already a cell, and the run loop's `bvar_cont` moves words, so there is no
# label for it. This function stands for the helper by name: it writes nothing and returns nothing.
"The helper `bvar_globalise(voffset)` (pl-vmi.c): globalise the variable slot `voffset`. A no-op here; slots are cells."
function bvar_globalise(voffset::Int)::Nothing
    return nothing
end

# PORT: pl-codetable.c codeTable
# DIVERGES: a function over the declared subset (a constant tuple) instead of the array upstream
# generates from the `VMI()` declarations.
"The `code_info` of instruction `op` (pl-codetable.c `codeTable[op]`)."
function codeTable(op::code)::code_info
    op < length(_CODE_TABLE) || error("codeTable: $op is not a declared instruction")
    return _CODE_TABLE[op + 1]
end
