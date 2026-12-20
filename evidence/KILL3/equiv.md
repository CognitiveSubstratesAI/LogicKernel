# KILL3 equivalents (D-1104 item 5): two survivors that cannot be killed from the Julia side

Both read from the source at the base 75d8d7e38 (the s04e tip 5c510e521 plus the KILL2 rows); nothing was run (edit-only step).

## A7-M21 (THR-A7, src/pl-trace.jl:659, `in_clause_jump`)

Mutant diff:

```
-            if cl !== nothing && 1 <= c.value_pc <= length(cl.codes)
+            if cl !== nothing && 0 <= c.value_pc <= length(cl.codes)
```

Argument. The only difference between the two conditions is the value `c.value_pc == 0`. The original takes the `else` path of the function and
answers `-1` (the final `return -1` of the function). The mutant takes the `if` body and answers `c.value_pc - 1`, which is `0 - 1 = -1`. Both answers are the same
`Int`, so no caller can tell them apart. The callers are the two in the file: `choice_type_atom` (src/pl-trace.jl:674) compares the result to `-1`, and the `pc` key
of `prolog_choice_attribute/3` (src/pl-trace.jl:718) tests `offset != -1`; `in_clause_jump` has no other use in src/. The upstream function
(pl-trace.c:2722-2735 at the pin) answers `(size_t)-1` for a pc outside `[cl->codes, &cl->codes[code_size])`; the port's `-1` for the pointer
below the first code word and the arithmetic `value_pc - 1` for the 1-based index `0` coincide because the offset of "one before the first word" is `-1`, the
sentinel. The row the survivor sat beside (`setJumpChoice!(ld, h.bad, 0)` answers `-1`, test_thr_a7_class_a_swipl.jl) is right, and passes under the mutant as well:
the same value from a different path. EQUIVALENT.

## A11-M32 (THR-A11, src/pl-read.jl:1819, `scan_decimal`)

Mutant diff:

```
-                return scan_decimal_mpz(b, s0, zero, negative, n, grouped)
+                return scan_decimal_mpz(b, s0, zero, negative, n, false)
```

Argument. When `scan_decimal` leaves the Int64 range it calls `scan_decimal_mpz` with `s0`, the START of the number, not with the current position
(src/pl-read.jl:1819; the C resumes in place, the port restarts, see the DIVERGES line above `scan_decimal_mpz`). `scan_decimal_mpz` runs its own first loop over the whole
number from `s0` (src/pl-read.jl:1726-1737): it skips every digit group with the same `skip_decimal_separator(b, s, zero)` at the same positions the caller visited, and sets
`grouped = true` at each skipped separator. A separator the caller saw before the overflow point is therefore seen again by this loop, since it lies between `s0` and the overflow
point and the digits in front of it are identical. The `grouped` argument passed in matters only for the value it holds when no separator lies in the number; then the caller's value is `false`
as well (it became `true` only at a skipped separator). So the third result of `scan_decimal_mpz` is the same with the argument `grouped` and with `false`.
The result is read at src/pl-read.jl:2058 and 2068 and only after a `NUM_OK`: on a failure the caller returns before `grouped` is read (`rc != NUM_OK && return`).
In upstream (pl-read.c:2706-2776 at the pin) `*grouped` is a single flag the loops write; the value after the call is "a separator was skipped anywhere in the number",
which is exactly what the rescan computes. EQUIVALENT.

## Audit ruling (D-1575, 2026-12-20) — class EQUIVALENT, not counted as kills
- A7-M21 (src/pl-trace.jl:659): RULED EQUIVALENT. Condition: holds while the body is `return c.value_pc - 1` and the fallthrough is `-1`; a step that alters either reopens it.
- A11-M32 (src/pl-read.jl:1819): RULED EQUIVALENT. Condition: holds while scan_decimal_mpz restarts at s0 and rescans for separators; resuming in place (as the C does) reopens it.
- Both leave the survivor list of the s04e land.
