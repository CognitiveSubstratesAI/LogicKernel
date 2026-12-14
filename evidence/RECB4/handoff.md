# RECB4 handoff (wip/recb, piece 1 = the WRITE side). Nothing was run (edit-only).

## Commits on wip/recb (on top of bf59cd222, the RECB3 note)
- d780054d8 ADDED: addMPZToBuffer, addMPQToBuffer, loadMPZFromCharp, loadMPQFromCharp (+ helpers add_mpz_size_buffer, _mpz_magnitude_bytes,
  add_mpz_bits_buffer, load_mpz_size, load_abs_mpz_size, load_mpz_bits) in src/pl-gmp.jl; loaders take `(data::Vector{UInt8}, pos::Int)` and return `(value, newpos)`.
- 5a70c536d ADDED: compile_external_record, PL_record_external, `_new_record_data`, `_add_external_value`, `_string_cell_bytes`, the external mode of
  compile_term_to_heap, consts PL_TYPE_INTEGER/STRING, PL_REC_MPZ/MPQ, PL_TYPE_EXT_COMPOUND_V2; header comments rewritten.
- d2c2064e6 ADDED: pl_fast_term_serialized2_va (WRITE direction only; a bound A2 raises `error`), pl_fast_write2_va, `_external_record_bytes`.
  NOT registered in `PL_predicates_from_rec` (register all three with fast_read in piece 2). Manifest rows for every new method are in.

## UNCOMMITTED in the worktree (cap hit before the commit): `git diff` shows two small src/pl-rec.jl edits, commit them first
1. `_add_external_value`: an integer indirect is `PL_TYPE_TAGGED_INTEGER`+addInt64 when `PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT`, else ALWAYS `PL_REC_MPZ`
   (swipl 10.1.20 measured: every integer past 2^56, down to -2^56-1, and typemax(Int64) is opcode 18; PL_TYPE_INTEGER is never written). Comment added.
2. `compile_external_record`: the root-variable `info.size += 1` is REMOVED (swipl writes `[98,2,0,1,1,0]` for a bare variable); piece 2's reader
   (`PL_recorded_external`) must take that one cell itself (gsize + 1 when code[1] == PL_TYPE_VARIABLE) before `copy_record`.
Commit message suggestion: "ADDED: external integers past the tagged range as PL_REC_MPZ; a root variable's record has swipl's size byte".

## STILL TO DO in piece 1: tests + mutants (the test edit was blocked by the cap; nothing of it is written)
Add to test/db/test_recb.jl (append; header comment lines 1-14 still carry the old absence wording: rewrite them without it). Design:
`const _RBX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})`; helpers all `::Type{T}`: `_rbx_engine(T)` = `_rb_engine(T)` + `LK.PL_open_foreign_frame(ld)`;
atom: `PL_new_term_ref`, `PL_put_atom(ld, t, lk_sym(T, name))`; value: `LK.setSlotValue!(ld, t+1, lk_gnd(T, v))`; float `PL_put_float`; int `PL_put_int64`; `[]` `PL_put_nil`;
variable `PL_put_variable`; compound `LK.PL_cons_functor(ld, h, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(T,name)), N), args...)`; list cells `functor_dot2`.
Record: `LK.PL_record_external(ld, t)`. Context for the `_va` functions: `ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)`, args `a = PL_new_term_refs(ld, 2)`.
Stream: `bufp = Ref{Union{Nothing,Vector{UInt8}}}(nothing); sizep = Ref(0); s = LK.Sopenmem(bufp, sizep, "w"); LK.Ssetenc(s, LK.ENC_OCTET)`, `LK.PL_unify_stream(ld, a, s)`,
then `pl_fast_write2_va(ld, a, 2, ctx)`, `LK.Sclose(s)`, bytes `bufp[][1:sizep[]]`; a text stream (no Ssetenc) -> FFALSE (permission_error), nothing written.
Shared subterm / cycle: lay cells by hand (`LK._alloc_compound!(ld, fd, n)`, `ld.gstack[p+i] = consPtr(q, TAG_COMPOUND|STG_GLOBAL)`, `ld.slots[t+1] = word`).

Expected records (swipl 10.1.20 `fast_term_serialized/2`, measured 2026-12-12, header+code; "ours" = the size byte this kernel writes: ONE cell per indirect, swipl n+2):
- 5 [118,1,5]; -5 [118,1,251]; 10^12 [118,6,0,232,212,165,16,0]; abc [122,11,3,97,98,99]; [] [122,9]; bare variable [98,2,0,1,1,0]
- f(a) [114,8,2,13,1,11,1,102,11,1,97]; f(X,X) [98,9,3,1,13,2,11,1,102,1,0,1,0]; f(_) [98,7,2,1,13,1,11,1,102,1,0]; [a|b] [114,7,3,8,11,1,97,11,1,98]
- f(a,[b,c]) [114,17,9,13,2,11,1,102,11,1,97,8,11,1,98,8,11,1,99,9]; g(a,b,7) [114,14,4,13,3,11,1,103,11,1,97,11,1,98,4,1,7]
- shared `H=h(_), g(H,H)` [98,14,5,1,13,2,11,1,103,13,1,11,1,104,1,0,17,3]; cycle `C=f(C)` [114,7,2,13,1,11,1,102,17,0]
- with an indirect (code identical to swipl, size byte ours): f(1.5) swipl [114,14,5,...] ours [114,14,3,13,1,11,1,102,14,0,0,0,0,0,0,248,63]; f(a,1.5) ours size 4 (swipl 6), code len 17;
  f(0.5,"a") ours size 5 (swipl 9), code [13,2,11,1,102,14,0,0,0,0,0,0,224,63,6,2,66,97] len 18; f("abc") code [..,6,4,66,97,98,99] len 11, ours size 3 (swipl 5);
  f("") [..6,1,66] len 8; f("é") [..6,2,66,233] len 9; f("€x") [..6,12,87,0,0,0,172,32,0,0,120,0,0,0] len 19 (a wide string cell: 'W' then 3 zero bytes then UCS-4 little endian);
  f(2^64+1) [..18,0,0,0,9,1,0,0,0,0,0,0,0,1] len 19; f(-2^64) [..18,255,255,255,247,1,0,0,0,0,0,0,0,0]; f(2^62) [..18,0,0,0,8,64,0,0,0,0,0,0,0] len 18 (needs the uncommitted edit 1);
  f(typemax(Int64)) [..18,0,0,0,8,127,255*7]; f(1r3) [..19,0,0,0,1,0,0,0,1,1,3] len 16; f(-2r3) [..19,255,255,255,255,0,0,0,1,2,3]; every "ours" size byte is 3 for f(<one indirect>).
- gmp bytes (after the opcode): 2^64+1 [0,0,0,9,1,0,0,0,0,0,0,0,1]; -2^64 [255,255,255,247,1,0*8]; 2^62 [0,0,0,8,64,0*7]; -2^62-5 [255,255,255,248,64,0,0,0,0,0,0,5]; typemax [0,0,0,8,127,255*7];
  1r3 [0,0,0,1,0,0,0,1,1,3]; -2r3 [255,255,255,255,0,0,0,1,2,3]. Round trips of the four gmp functions at a position inside a larger vector.
- fast_term_serialized write direction: A2 unbound -> a string whose characters are the record's bytes (compare with `PL_unify(ld, A2, <gnd String(Char.(bytes))>)`).
- a root blob (no text): compile_external_record false, `info.error == EFAST_SERIALIZE`, `PL_record_external === nothing`; a blob inside g(X,blob): nothing and the cells restored.
Mutants (tools/mutants/RECB.py; file P="src/pl-rec.jl" or "src/pl-gmp.jl"; targets test_recb.jl, test_rec_helpers.jl, test_record_swipl.jl, test_findall_swipl.jl for pl-rec): e.g. addAtom external branch in
compile_term_to_heap, addFunctor branch, `info.size += arity + 1`, MPZ vs tagged choice, `_string_cell_bytes` B/W, 4-byte size shifts in add_mpz_size_buffer, `neg` sign, load_mpz_bits shift, MPQ order of counts/magnitudes,
`data.simple ? ... : vcat`, header `nvars > 0`, `REC_GROUND` when nvars == 0. Each `old` occurs once (count with `python -I`).

## Piece 2 (read side) notes beyond RECB3's handoff
- Reader must add the root-variable cell (see edit 2). `copy_record` PL_REC_MPZ/MPQ: `loadMPZFromCharp(code, b.data)` returns `(BigInt, pos)`; set `b.data = pos`; value is `mk_gnd(T, ::BigInt)` (needs a payload that holds BigInt:
  unverified for the default fixture). String cell: PL_TYPE_STRING len includes the marker byte; `'W'` is followed by 3 zero bytes then 4-byte little endian code points.
- Register `fast_term_serialized`, `fast_write`, `fast_read` in `PL_predicates_from_rec` (update its DIVERGES: "the fast-term family is left out") and fill the read branch of `pl_fast_term_serialized2_va`
  (currently `error(...)` when A2 is bound).

## Gate steps owed (nothing run): fmt, tools/warm.sh check, test_recb.jl on all three term types, test/test_type_discipline.jl, pkgtest_way.sh test/db/test_recb.jl, mutants push, branch-gate, term scan (D-0164).
Risks: `digits`-free magnitude loop on BigInt unverified; `UInt32(c)` for chars; `setSlotValue!` with a BigInt/Rational gnd on `_RBX`; `PL_get_stream` over `PL_unify_stream` memory stream; a manifest row's `T` for `_string_cell_bytes`.

# RECB4-2 (agent 2, edit-only, hit the 150k cap): THE READ SIDE IS WRITTEN IN src/pl-rec.jl (one commit), tests + mutants + manifest STILL OWED
Nothing was run. Written (all in src/pl-rec.jl, committed together with this note):
- `copy_info` has the 6th field `dicts::Int`; the 4-arg and 5-arg (version_map) constructors kept (both call the 6-arg).
- consts `REC_32`, `REC_VMASK`, `REC_SZMASK`, `REC_SZ`, `REC_COMPAT(m)`, `v2_map`, `v_maps` (indexed version+1) before `is_external`.
- helpers `_rec_value!(ld, slot, p, b, v)` (one box cell, as the PL_REC_VALUE case; that case now calls it), `_rec_integer!` (a tagged integer is its word via
  `_tagged_int_word`, box cell left unused), `_string_from_cell_bytes(::Vector{UInt8})` ('B' Latin-1 / 'W' + 3 pad + UCS-4 LE).
- `copy_record`: opcode by `fetchOpCode`; new cases PL_TYPE_DICT, EXT_ATOM, EXT_WATOM, PL_TYPE_INTEGER, PL_REC_MPZ (`put_mpz`), PL_REC_MPQ (`_put_big`), FLOAT/EXT_FLOAT
  (NaN canonical), STRING (`mk_gnd(T, String)`), and EXT_COMPOUND / EXT_COMPOUND_V2 joined to the COMPOUND branch (dict name counts `b.dicts`).
- `PL_recorded_external(ld, rec::Vector{UInt8}, t)::Bool` after the REC consts/`is_external`: root-variable cell (`rec[b.data] == PL_TYPE_VARIABLE` -> gsize+1);
  `@assert b.gstore <= ld.gTop + 1` (DIVERGES: a swipl-made record with indirects has a larger gsize; leftover cells stay unbound; upstream asserts ==).
- `pl_fast_term_serialized2_va` read branch (PL_get_text CVT_STRING|CVT_EXCEPTION, canonicalise, wide -> text_representation_error, `is_external`, `PL_recorded_external`, `PL_unify`),
  `_fast_read_size!`, `pl_fast_read2_va`, and `PL_predicates_from_rec` now registers fast_term_serialized/2, fast_write/2, fast_read/2.
UNCOMMITTED/UNDONE (blocked by the cap): (a) the DIVERGES comment of `pl_fast_read2_va` should read: "the kernel's `readSizeInt` raises `fastrw_size` itself where upstream returns NULL
for a size int longer than 10 bytes, and the caller's `fastrw_term`/`fastrw_atom` follows as upstream's does after EOF" (the committed text says something vaguer); (b) the header comment
lines 38-55 and the DIVERGES of `copy_record` ("No external opcode") / `PL_predicates_from_rec` were rewritten only partly: reread lines 38-55 (they still say the read side is LEFT).
STILL OWED, in this order: 1. manifest rows in test/static_analysis_manifest.jl (grep how `pl_fast_write2_va`, `compile_external_record`, `loadMPZFromCharp`, `_string_cell_bytes` are listed: none were found by this
agent; rows needed for PL_recorded_external, pl_fast_read2_va, _fast_read_size!, _rec_value!, _rec_integer!, _string_from_cell_bytes, REC_COMPAT, and `copy_info` with 6 fields if a row names the constructor);
2. test/db/test_recb.jl: rewrite header lines 1-14 and append the write-side + read-side testsets per the "Design"/"Expected records" lists above (read side: every expected record read back and
   compared by writing it again with PL_record_external == the same bytes; swipl's own f(1.5) bytes [98..] `[114,14,5,13,1,11,1,102,14,0,0,0,0,0,0,248,63]` read back with leftover cells; a bare
   variable record [98,2,0,1,1,0]; dict atom; incompatible header byte -> false; fast_term_serialized read direction; fast_write then fast_read through Sopenmem "w" then "r" (bufp/sizep, SIO_OCTET via Ssetenc);
   fast_read of an empty stream -> end_of_file; bad magic -> syntax error); 3. tools/mutants/RECB.py rows (file P=src/pl-rec.jl or src/pl-gmp.jl, `old` once, count with python -I) for the read opcodes
   (PL_REC_MPZ/MPQ case, `b.dicts += 1`, REC_COMPAT mask, v2_map entry 12, root variable `gsize += 1`, `<=` vs `==`, 'W' vs 'B' branch, EXT_COMPOUND_V2 fetchAtom, fast_read size <= 8 bound, end_of_file);
4. gate steps: fmt, `tools/warm.sh check`, test_recb.jl x3 term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/db/test_recb.jl`, push mutants/RECB4, branch-gate, term scan (D-0164).
Risks: `(z, b.data) = loadMPZFromCharp(...)` destructuring into a field (check it parses/infers); `copy_record` is a hot path (findall) and gained `fetchOpCode` plus ~9 elseif tests AFTER the old ones; registering 3 predicates may
move a test that counts system predicates; a test fixture `Term{Union{BigInt,Float64,String}}` holds Int64 as BigInt (`_tagged_int_word` returns 0 there: ints go through `_rec_value!`); `PL_get_stream` over a `PL_unify_stream` memory stream unverified.

# RECB4-3 (agent 3, edit-only, hit the 150k cap): comments, manifest rows, test_recb.jl write+read testsets WRITTEN, mutants/RECB.py rows STILL OWED
Nothing was run. Commits on wip/recb after 840a85cc9: e63e718f7 (pl-rec.jl comments: header, copy_record, pl-fast-read DIVERGES with the handoff's exact text; the `(z, b.data) = ...`
destructuring in copy_record's MPZ/MPQ cases rewritten as `rz = loadMPZFromCharp(code, b.data)::Tuple{BigInt, Int}; b.data = rz[2]` and the MPQ twin), 5f5dc6565 (manifest rows: PL_recorded_external,
_fast_read_size!, _rec_value!, _rec_integer! in the per-type block, pl_fast_read2_va in the `_va` comprehension, _string_from_cell_bytes and REC_COMPAT(Tuple{Int}) in the no-term-type block, all `false`
= may allocate), 68e08ac1c (test_recb.jl: header rewritten, write side). The READ-SIDE testsets of test_recb.jl (round trips, values, swipl size bytes, header refusals, fast_term_serialized read
direction, fast_write/fast_read through binary memory streams, text-stream permission errors, syntax errors) are appended and committed with this note (the commit may carry the label
"TEST: ... read side"); the term-type header stays `ALL — src/pl-rec.jl` as the file had it (test_gate_split.jl names no pl-rec).
UNCHECKED, read before the first run (nothing was executed): (1) `foreign_t` / FTRUE type: `_rbx_fast_read` pushes results into `Int[]` (alter to `Vector{typeof(LK.FTRUE)}` if foreign_t is not Int);
(2) `lk_value` on a BigInt/Rational gnd of `_RBX` and `lk_gnd(T, Int64)` words; (3) `PL_unify_stream(ld, a, s)` over a Sopenmem stream and `PL_get_stream` on it; (4) NUL characters in the string
of a `fast_term_serialized` read row (bytes 0); (5) `LK.PL_exception(ld, 0) == 0` meaning "none pending"; (6) the dict-compound read (`_{a:1}`, b.dicts, resortDictsInTerm) is NOT tested: only the dict atom;
(7) the comment line above the opcode-3 rows mentions PL_TYPE_EXT_FLOAT; the row uses 5 (PL_TYPE_FLOAT); the EXT_FLOAT read is covered by the f(1.5) rows.
STILL OWED: tools/mutants/RECB.py rows (file P=src/pl-rec.jl or src/pl-gmp.jl, `old` once, count with `python -I`; TARGETS test/db/test_recb.jl, test_rec_helpers.jl, test_record_swipl.jl, test_findall_swipl.jl)
for: copy_record cases MPZ/MPQ (`rz[2]`), `b.dicts += 1`, REC_COMPAT mask, v2_map entry 12, root variable `gsize += 1` in PL_recorded_external, `<=` vs `==` in the assert, the 'W' vs 'B' branch of
_string_from_cell_bytes, EXT_COMPOUND_V2 fetchAtom, fast_read `size <= 8`, end_of_file; and the write side (addAtom external branch, addFunctor branch, `info.size += arity + 1`, MPZ vs tagged choice,
_string_cell_bytes B/W, add_mpz_size_buffer shifts, `neg` sign, load_mpz_bits shift, MPQ order, `data.simple ?`, header `nvars > 0`, `REC_GROUND` when nvars == 0). The mutants file name must be RECB.py.
Gate steps owed: fmt (JuliaFormatter, margin 92; long test lines certainly need it), tools/warm.sh check, test_recb.jl on all three term types, test/test_type_discipline.jl, pkgtest_way.sh test/db/test_recb.jl,
mutants push at the WIP SHA, branch-gate, term scan (D-0164). A daemon: none used by this agent.

# RECB4-4 (agent 4, edit-only): MUTANT ROWS WRITTEN, the two small risks resolved
Nothing was run (no Julia). Written:
- tools/mutants/RECB.py: the file already existed (164 lines, the earlier RECB functions); 80 rows APPENDED (132 rows in all; `G = "src/pl-gmp.jl"` added next to `P`). IDs RECB-EA/EF/CT/AV/SC/CE/PR/EB/G/RD/SR/RC/PE/FT/FW/RF.
  Every `old` occurs exactly once in its file (a python -I count over all 132 rows, 0 bad); ids are unique; `python3 -I tools/mutate_ci.py plan tools/mutants/RECB.py` exits 0 (count=132, TARGETS = the four files).
  Repaired the old row RECB-CP1 (`old` no longer matched: copy_info's 4-argument constructor now passes `nothing, 0`).
  Declared EQUIVALENT (code reason in the row): RECB-PR3, RECB-G8, RECB-G18 (plus the old AF6, FR2). Verdicts are the battery's.
  TEST GAPS found while choosing rows (no mutant written, a row would SURVIVE today; header comment of RECB.py lists them): big number/rational followed by more code, a version 2 compound
  record (v2_map entry 12), `[]`-named and dict compounds (`b.dicts`), the tagged branch of `_add_external_value`, a short `Sfwrite`, a non-canonical NaN, the PLMINTAGGEDINT/PLMAXTAGGEDINT boundaries, count bytes of 256+.
  A test agent may add those rows to test_recb.jl first, then the mutants.
- test/db/test_recb.jl: `_rbx_fast_read` collected into `Int[]`; foreign_t is `UInt` (src/SWI-Prolog.jl:97), `push!` converted and `==` against `FTRUE` held, but the vector is now `typeof(LK.FTRUE)[]`.
  The comment above the opcode-3 rows named PL_TYPE_EXT_FLOAT where the row uses PL_TYPE_FLOAT (5): reworded (the EXT_FLOAT read is the f(1.5) row at line 673).
Left: gate steps (nothing run): fmt (JuliaFormatter margin 92; RECB.py is not Julia), `tools/warm.sh check`, test_recb.jl on all three term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/db/test_recb.jl`
(one at a time), push `mutants/RECB4` at the WIP SHA, branch-gate, term scan (D-0164), then `gate/recb4` and `mutants/RECB4` at the same SHA. First run may show test failures the edit-only agents could not see (see the UNCHECKED lists above).
Risks: rows that sit on test gaps may survive only if a gap row listed above is wrong; RECB-FT3 now maps ENC_WCHAR -> ENC_OCTET (a wide text is no longer refused); RECB-RF13 and CE-rows depend on the test reading a size int of 1 byte at least; a daemon: none used.
