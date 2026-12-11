# FLI1 plan: gaps of src/pl-fli.c (swipl-devel 18168e629eab), docs only

Lane ~/code/lk-lane-read1, branch wip/read1, BASE 39ef92cd8. No Julia process, no daemon, no push. Read with
`git -C ~/dev-zone/swipl-devel show 18168e629eab:src/pl-fli.c` (6188 lines). Scripts in this directory: `extract.py`
(C function list, output `cdefs.tsv`), `refs2.py` (marker scan over every ref).

## Method (repeatable)
1. extract.py: every column-0 `{` and its header (the `(name)(args)` form of pl-fli.c's public wrappers included), plus every
   `API_STUB(type)` site. Result: 344 definition sites = 294 bodies + 50 API_STUB sites, 306 DISTINCT names. PRED_IMPL: none in this
   file at the pin (`grep -c PRED_IMPL` is 0; pl-fli.c defines no predicate).
2. refs2.py: over the 1011 distinct `src` trees of the 1,700+ refs (every local wip/*, gate/*, backup/*, origin/*; one tree is read once):
   every `# PORT: <file> <name> [as <alias>]` line and every `function`/`const` name. A name counts as coded when `# PORT: pl-fli.c <name>`
   exists on any ref, or an `as` alias of it, or (for the API stubs whose body only validates and calls the inline form) the same
   name carries `# PORT: pl-fli.h|pl-error.c|pl-attvar.c <name>`. A marker is checked to sit above a real definition (defcheck on
   d387, next1, ar1-pin, clib1, init2, surge-s12, port-q5, stacka, threads-j1: 0 bare markers).
3. Marker names are NOT enough for the API stubs: upstream's stub and its LD form share one name (pl-builtin.h:277 `API_STUB`), the
   kernel tells them apart as `<name>_api` (src/pl-fli.jl:82, 97: `# PORT: pl-fli.c PL_new_term_refs as PL_new_term_refs_api`).
   Only 2 of the 50 stubs have an `_api` form on any ref: see section D.

## Counts (306 distinct names)
| class | n |
|---|---|
| coded on wip/read1 (this branch) | 129 |
| coded on other refs only (122 on the stack line wip/ar1-pin, d387, zip1, ... carried by 40-190 refs; 27 on 1-5 refs, listed in B) | 149 |
| coded through an alias (`_sz` twin: PL_get_arg, _PL_get_arg, PL_get_name_arity, PL_get_compound_name_arity, PL_strip_module, PL_unify_arg) | 6 |
| coded through the twin of another C file (pl-fli.h: PL_is_atom, PL_is_atomic, PL_is_attvar, PL_is_functor, PL_is_number, PL_is_variable, PL_put_atom, PL_put_int64, PL_put_variable; pl-error.c PL_get_uint64_ex; pl-attvar.c PL_get_attr) | 11 |
| name-level gaps (section A) | 11: codable now 3, blocked 4+2, reasoned 2 (see A) |
| API stubs as `_api` forms (section D, a family, not counted above) | 48 uncoded of 50 |

Hand-back counts (name level, 306): coded elsewhere 295 (129+149+6+11), codable now 3 (PL_get_arg_values, _PL_yield_address,
input_on_stream), blocked 6 (PL_free_blob; PL_register_foreign, PL_register_foreign_in_module, register_foreignv; PL_load_extensions,
bindExtensions), reasoned 2 (initForeign, linkVal). Plus the stub family D (48) and the validateAPI gate (E) as codable-after-merge work.

## A. The 11 names with no marker on any ref
| name (pl-fli.c line) | class | reason / callees |
|---|---|---|
| PL_get_arg_values (1755) | codable now | needs a Julia `pl_value_t` (type, length, value union) and the `PL_VARIABLE/PL_FLOAT/PL_INT64/PL_INTEGER/PL_RATIONAL/PL_NIL/PL_BLOB/PL_ATOM/PL_STRING/PL_LIST_PAIR/PL_DICT/PL_TERM` constants (check src/SWI-Prolog.jl), `PL_get_text`, `PL_mb_text`, `is_text_value` and `get_value_text` (both on wip/ar1-pin and wip/d387, pl-fli.jl:2270-2300, written for this caller: the DIVERGES there says "owner FLI1"), `promoteToFloatNumber`, `PL_error` ERR_TYPE/ERR_REPRESENTATION, `pushWordAsTermRef`. Base: wip/d387 (not this branch: it lacks the two helpers). `PL_STRINGS_MARK_IF_MALLOC` and `BUF_MALLOC` are reasoned (Julia's GC owns the bytes): the `error:` path frees nothing |
| _PL_yield_address (4848) | codable now (one read owed) | sibling of `_PL_retry_address` (coded as `PL_retry_address`); body `ForeignYieldPtr(v)` after the alignment check; read pl-incl.h `FRG_*`/`ForeignYieldPtr` and the kernel's foreign-control encoding before coding |
| input_on_stream (5686) | codable now, low value | `poll(fd,1,0) != 0` on `Sfileno(in)` (HAVE_POLL branch); the Windows branch is `win_input_ready`, the `#else` branch the macro `1`; one caller, `PL_dispatch` (coded on wip/surge-s12 as `PL_dispatch_hook` only: check that ref first) |
| PL_free_blob (4449) | blocked | `PL_blob_t` carries `flags` and `name` only (src/SWI-Prolog.jl:435), so the `release` hook has no field; `PL_blob_gc_released` (pl-atom.c) is uncoded on every ref (marker scan); atom GC family (D-0634 D5) |
| PL_register_foreign, PL_register_foreign_in_module, register_foreignv (5210-5260) | blocked: design | `Func f` is a C function pointer; the kernel dispatches a foreign predicate by index into `_FOREIGN_VA` (src/pl-ext.jl:28 "User registration (`PL_register_foreign`) will need its own design"); needs the Opus word. `bindForeign!` and `PL_register_extensions(_in_module)` are on wip/clib1 |
| bindExtensions (5185), PL_load_extensions (5263) | blocked on wip/clib1 | clib1 (pl-fli.jl:1655-1683) loops `bindForeign!` inside `PL_register_extensions_in_module`, which is `bindExtensions`'s body; `PL_load_extensions` is the deprecated one-line alias of `PL_register_extensions_in_module(NULL, ext)`: a 2-function commit after clib1 lands |
| initForeign (6185) | reasoned | only `initUCSAtoms()` = `PL_register_blob_type(&ucs_atom)`; the kernel's `ucs_atom` is a `const` (pl-fli.jl on clib1:1688) and needs no registration |
| linkVal (277) | reasoned | inside `#if 0` at the pin |

## B. Coded on 1-5 refs only (merge candidates, not gaps; the lane that owns each)
wip/next1 (NEXT10, NEXT11): check_term_t, check_user_term_t, check_functor_t, check_atom_t, check_dict_key, in_foreign_argv, in_query_arguments, PL_get_list_slice, bArgVar, bindConsVal, globalizeTermRef, linkValG, linkValNoG. wip/init2: PL_abort_hook, PL_abort_unhook, PL_initialise_hook, cleanAbortHooks, cleanupInitialiseHooks, initialiseForeign, registerForeignLicenses, resetForeign. wip/clib1: PL_register_extensions, PL_register_extensions_in_module. wip/surge-s12 (gate/wip-surge-s12): PL_dispatch_hook, _PL_unregister_keys. wip/next1, wip/port-q5: PL_cvt_o_address, PL_cvt_set_encoding.

## C. Coded, with a named refusal owned by FLI1 (a sub-case, not a name gap)
PL_query(PL_QUERY_ARGV) (a `char **`: pl-fli.jl on d387:3693), PL_version_info(PL_VERSION_VM, PL_VERSION_BUILT_IN) (hashes of the instruction and builtin tables; d387:3749), PL_unify_blob/PL_put_blob/PL_new_blob of `reserved_symbol` and of PL_BLOB_TEXT types other than `text_atom` (d387:3195; next1 PL_new_blob), loadUCSAtom/saveUCSAtom (whole-function refusals, owner LD2: the QLF reader), codeToAtom/PL_put_list_nchars/PL_unify_list_nchars NUL byte (ATOM1), get_value_text for a target other than REP_UTF8, PL_get_nchars/PL_put_chars/PL_unify_chars/PL_new_atom_mbchars/PL_atom_mbchars non-UTF-8 targets.

## D. The API_STUB family (50 sites; 2 coded as `PL_new_term_refs_api`, `PL_new_term_ref_api`)
Each stub is `valid_term_t(..)`/`valid_user_term_t`/`valid_atom_t`/`valid_functor_t` (or the foreign-environment check, or `initFunctors`) and a call of the
LD form. `<name>_api(ld, args...)` forms: 48 uncoded (regenerate the list: STUBDEF rows of cdefs.tsv minus the two coded). pl-wam.jl:1142 already
calls `PL_new_term_ref_api`; no kernel caller needs the others (kernel ports call the LD forms): they serve the foreign-interface surface
and the `validate_api` flag. Pieces of 8 (order = file order; each stub is a 4-line function):
- S1: PL_free_term_ref(user), PL_reset_term_refs, PL_copy_term_ref, PL_new_functor_sz (initFunctors), PL_cons_functor (term+functor), PL_cons_list, PL_get_bool, PL_get_stdbool
- S2: PL_get_atom, PL_get_integer, PL_get_long, PL_get_int64, PL_get_uint64_ex (`pl_get_uint64(t,i,true)`: pl-error.c twin), PL_get_intptr, PL_get_pointer, PL_get_name_arity_sz
- S3: PL_get_functor, PL_get_attr (term + user term), PL_get_list (term, user, user), PL_get_nil, PL_is_variable, PL_is_atom, PL_is_attvar
- S4: PL_is_functor, PL_is_list, PL_is_atomic, PL_is_number, PL_put_variable (user), PL_put_atom (user + atom), PL_put_int64, PL_put_integer
- S5: PL_put_term (user, term), PL_unify_atom, PL_unify_functor, PL_unify_integer, PL_unify_int64, PL_unify_pointer, PL_unify_float, PL_unify_bool
- S6: PL_unify_arg_sz, PL_unify_list (term, user, user), PL_unify_nil, PL_unify_termv, PL_unify_term, PL_unify_atomic, PL_get_blob, PL_unify, PL_strip_module (49 listed: the 50th site is the second `PL_cons_functor` text at 1499/1511; fold into S1/S6 when coding: count while generating)

## E. Prerequisite P0: the validateAPI gate (pl-fli.h:130-152, owner FLI1; 6 small functions)
`validateAPI()` = flag `PLFLAG_VALIDATE_API` (default ON: `!GD->cmdline.optimise`, src/pl-init.jl:757; CMake option VALIDATE_API ON), `valid_term_t`, `valid_user_term_t`,
`valid_atom_t`, `valid_functor_t`, `valid_dict_key`: each `validateAPI(ld) && check_*(ld, x)`. They need `check_*` from wip/next1 (NEXT10): code P0 and S1-S6 on
top of wip/next1, never on this branch (it lacks them). `_api_error` and `_in_foreign_frame_idx` there are stand-ins for INIT2b's `PL_api_error` and CLAFLI's `in_foreign_frame`: replace when the lines meet.

## Code pieces (each <= 8 functions; order)
1. F1: PL_get_arg_values + `pl_value_t` + constants (3 names, base wip/d387)
2. F2: _PL_yield_address, input_on_stream (after reading `ForeignYieldPtr` and PL_dispatch on surge-s12)
3. F3: PL_load_extensions, bindExtensions (after clib1 lands)
4. P0 (6 gate functions), then S1-S6 (6 pieces, on wip/next1)
5. Opus design: PL_register_foreign family, PL_free_blob (release hook), section C refusals

## Test-case design: the first 10 codable-now names (expected values: swipl 10.1.20 has no `PL_get_arg_values` (added later), so every value is hand-derived from the C with its line; the stubs' valid rows compare with the LD form, the invalid rows quote the message of check_term_t pl-fli.c:183-215 (verify through python ctypes on libswipl 10.1.20 first: the stubs exist there, a bad handle prints the fatal message; not checked in this step))
| # | name | rows | mutant ideas |
|---|---|---|---|
| 1 | PL_get_arg_values | `f(a,1,2.5,"s",X,[1],g(1))`: from=1,count=7 -> types PL_ATOM (a), PL_INT64 (1; 1:1761-1795), PL_FLOAT (2.5), PL_STRING, PL_VARIABLE, PL_LIST_PAIR, PL_TERM (1:1851-1857) | swap PL_LIST_PAIR/PL_TERM test; drop the dict arm |
| 2 | PL_get_arg_values | range guards (1782): from=0 -> false; from=arity+1,count=0 -> true; count > arity+1-from -> false; non-compound with and without CVT_EXCEPTION (1777: type_error(compound,t)) | `>` vs `>=` on from; drop the exception flag test |
| 3 | PL_get_arg_values | CVT_FLOAT: 3 -> PL_INT64 with `value.f == 3.0` (1809); a bigint -> promoteToFloatNumber; 1<<70 with CVT_FLOAT gives a double | ignore CVT_FLOAT in the V_INTEGER arm |
| 4 | PL_get_arg_values | CVT_ATOM on atom `ab`: type PL_ATOM, text (1842-1849: get_value_text), length 2; without CVT_ATOM no text; PL_NIL for `[]`, PL_BLOB for a blob atom (1842) | PL_NIL/PL_BLOB swapped |
| 5 | PL_get_arg_values | integer outside int64 without CVT_INTEGER|CVT_RATIONAL: false, with CVT_EXCEPTION representation_error(int64_t) (1823-1832); a rational: type_error(integer,..) | exception test inverted |
| 6 | _PL_yield_address | aligned address -> the yield word; unaligned (low bits of FRG_REDO_MASK) -> `PL_fatal_error("PL_yield_address(%p): bad alignment")` (4850) | mask test dropped; message of retry_address used |
| 7 | input_on_stream | a pipe with pending bytes -> true; an empty pipe -> false (poll timeout 0, 5698); a closed write end -> true (POLLHUP counts: `!= 0`) | `== 0`; timeout 1 |
| 8 | validateAPI + valid_term_t | flag on, bad handle -> `check_term_t` error text; flag off (set `validate_api` false) -> no check, returns | gate reads the wrong flag bit |
| 9 | PL_get_atom_api / PL_is_atom_api / PL_put_atom_api | valid handle: equal to the LD form on atom, integer, var; freed handle -> "illegal term_t N (freed)" | check on `t` only, not on `a` (PL_put_atom_api validates BOTH t (user) and the atom) |
| 10 | PL_get_list_api / PL_unify_list_api | `h` and `t` are `valid_user_term_t`, `l` is `valid_term_t`: a head handle that is an argument of the running predicate (not made in a foreign frame) is refused, the same handle as `l` is accepted (2693, 3940) | swap user/plain |

## Risks for the coder
- wip/next1 is 29 commits ahead of this branch and carries unmerged NEXT10/NEXT11/MISC1 work: base F-pieces on the ref that owns their callees (d387 for F1, next1 for P0/S).
- A new struct (`pl_value_t`) is a changed struct: the warm daemon restarts by itself.
- Names in pl-fli.c's `(name)(args)` form are the int-arity public twins of the `_sz` functions: the kernel merges both under the `_sz` marker (alias markers above); do not code them again.
- The gapscan cache (`~/backups/lk-reports/gapscan`, name-level, equal names across LD form and stub) cannot see section D: a name search listed 28 names where the proper count is 11 plus the stub family.

## Questions for the dispatcher (numbered, a recommendation)
1. Port the 48 validating stubs as `<name>_api`? A: yes, after P0 (mechanical, observable only under `validate_api`, one piece each of 8). B: no, record the gate as reasoned (the kernel's ports never call a stub). Recommendation: A for S1-S2 only (term-ref and getters, the path foreign packages take), decide S3-S6 after P0 shows the cost.
2. PL_register_foreign design (Func as a Julia callable): Opus step; recommend deferring until a package other than clib needs run-time registration.
