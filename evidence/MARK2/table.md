# MARK2 table: marker rows for names whose code exists (swipl-devel 18168e629eab; wip/wam1 over f94693d45)

Dedup (one pass over the 1505 `wip/*` refs: 932 distinct `src` trees, 3941 distinct .jl blobs, `git cat-file --batch`, the
marker regex of tools/port_check.jl): no ref carries a marker for any of the 15 names below; the one hit is
`pl-setup.jl initPrologLocalData as initPrologLocalData!` (wip/init2 b558ca2f3, SETUP1): initPrologLocalData is left out here.

A marker needs a definition of its Julia name directly after it (port_check MARKER-ORPHAN / DEF-MISMATCH; two markers stacked above
one definition orphan the first). So a name whose work is inline in a bigger Julia function got a small function of its own that the
old code now calls; each is behaviour-neutral (same expression, same operands). Edit-only: nothing was run.

## Marked (12 names; src/pl-comp.jl, src/pl-wam.jl; manifest rows in test/static_analysis_manifest.jl, all reference-type `true` rows)

| C name | Julia | why the existing code is the port | DIVERGES |
|---|---|---|---|
| fisInteger (pl-comp.c:4664/4666, both `#if O_BIGNUM` variants: one row) | `fisInteger(w)` | `return isInteger(w)`; was the `k == 1` arm of `_type_test` | the argument is the term, not its word; no function pointer in `type_tests` (the table's own DIVERGES) |
| fisRational (:4668) | `fisRational(w)` | `isRational(w)`; was arm 2 | same |
| fisFloat (:4669) | `fisFloat(w)` | `isFloat(w)`; arm 3 | same |
| fisNumber (:4670) | `fisNumber(w)` | `isNumber(w)`; arm 4 | same |
| fisAtomic (:4671) | `fisAtomic(w)` | `isAtomic(w)`; arm 5 | same |
| fisAtom (:4672) | `fisAtom(w)` | `isTextAtom(w)` as C; arm 6 | same |
| fisString (:4673) | `fisString(w)` | `isString(w)`; arm 7 | same |
| fisCompound (:4674) | `fisCompound(w)` | `isTerm(w)` as C; arm 8 | same |
| fisCallable (:4675) | `fisCallable(w)` | `isCallable(w)` (C's `GET_LD` fetches the thread data; the Julia test takes the term alone and needs no `ld`); arm 9 | same |
| mergeSeq (pl-comp.c:1844-1860) | `mergeSeq(c2, op, ac, av)` | builds the entry C builds (`code = c2`, `how = VMI_REPLACE`, `merge_op = op`, `merge_ac = ac`, `merge_av`); `initVMIMerge` calls it for the 11 entries that were `vmi_merge(...)` literals (the old trailing comments named the C calls) | returns the entry; C's `addMerge(c1, &m)` appends it to `merge_def[c1]`, the tuple `initVMIMerge` returns here; `c1` is not an argument; one `av` at most |
| mergeStep (:1862-1871) | `mergeStep(c2)` | the zeroed entry with `code = c2`, `how = VMI_STEP_ARGUMENT` | same |
| setContextModule__ (pl-wam.c:1759-1763) | `setContextModule__!(fr, context)` | the two statements `fr.context = context` and `FR_CONTEXT` set in the flags, which were `setContextModule!`'s body; `setContextModule!` (C :1766-1769, a call of the `__` form) now calls it | the module is an index |

`type_tests` (already marked) keeps its branch form: `_type_test(k, w)` calls the nine functions in table order.

## Refused (3 names; the Julia code does not do what the C function does)

| C name | where the census pointed | reason |
|---|---|---|
| output_indirect (pl-comp.c:4754) | pl-comp.jl:2567 | C copies the indirect value's words into the code array (`Output_0(ci, op); Output_an(ci, p, codesize)`). Julia stores the number in the clause's literal table (`addLiteral!`) and emits one operand, the index (`Output_1!`). The text at :2567 is a comment, and no code copies indirect words. A port would be a different representation of the compiled operand, not a rename. |
| dieIO (os/pl-file.c:1477) | pl-init.jl:64 | C, when `GD->io_initialised`: clears it, `noprotocol()`, `closeFiles(true)` (closes every stream), destroys `streamAliases` and `streamContext`, frees the three standard streams' contexts, restores the tty. Julia flushes `user_output` and `user_error` only (pl-init.jl:62-65), and has none of `closeFiles`, `noprotocol` or the `io_initialised` reset. A flush is a part of the C function. |
| outOfCore (pl-alloc.c:793) | pl-alloc.jl:430 | C is `fatalError("Could not allocate memory: %s", OsError())`. pl-alloc.jl:430 is a comment (the room tests of `push_overflow_context`); :547 is the DIVERGES note of `outOfStack!`, which says an allocation Julia cannot make is its `OutOfMemoryError`. No code ends the process with that message. |

## Left out on the coordinator's word

initPrologLocalData (pl-incl.jl:1317 is a comment on `ld_transaction`): SETUP1 coded `initPrologLocalData!` in src/pl-setup.jl (wip/init2 b558ca2f3) with its own marker; a second one would double it.
