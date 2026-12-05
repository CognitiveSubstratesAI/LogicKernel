# SURGE-S6 handoff (src/os/pl-text.c class A, 10 queue entries)

Branch wip/surge-s6 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (src/os/pl-text.jl, appended at the end; header comment updated)
- `bufsize_text(text, len)`: 1 byte per unit, 4 for ENC_WCHAR, `error` for any other encoding (upstream `assert(0)`).
- `utf16_text_length(text)`: upstream's `#if SIZEOF_WCHAR_T == 2` function, reads native 16-bit units of an ENC_WCHAR vector
  (the kernel's own wide texts have 4-byte units; DIVERGES says so).
- `ui64toa(val, out, pos, base)`: digits at `out[pos]`, NUL, returns the index of the NUL; 21-byte temp as upstream
  (a value of more than 20 digits raises BoundsError where upstream writes before tmpBuf); `out` grows when short.
- `globalSpaceRequirement(text)`: 2 + (len + 8) / 8 words, wide len = (length+1)*4.
- `utf8tobuffer(c, buf)`, `wctobuffer(c, buf)` (Buffer = Vector{UInt8}; wctobuffer drops `mbs`: UTF-8 locale, refuses
  a surrogate, a negative value and one above 0x10ffff, appends nothing then).
- `flip_shorts(s, len)`, `native_byte_order(enc)` (Base.ENDIAN_BOM).
- `PL_unify_text_units(ld, term, text, offset, len, type)`, `PL_text_unit_offset(text, index)` (-1 for (size_t)-1);
  units are the vector's units, which are code points (SIZEOF_WCHAR_T 4), so they use `unify_text_between` and `PL_seek_text`.
Markers `# PORT: pl-text.c <name>` on each. Manifest rows (all must_not_allocate=false) after `PL_mb_text` and after
`unify_text_between`; docs/architecture.md pl-text.jl row extended.

## Already exists
- `flip_shorts`' purpose: `utf16_to_text` in src/pl-string.jl reads the byte order explicitly (its DIVERGES names flip_shorts);
  the function itself did not exist: ported now. `i64toa` (not in this lane's list) is inline `string(...; base)` in `PL_get_text`.
- `PL_unify_text_units` / `PL_text_unit_offset` were named in comments only (pl-string.jl: "is unify_text_between / PL_seek_text"),
  no function: ported as thin wrappers.
No marker for any of the ten names exists on any ref (`git log --all -S"PORT: pl-text.c <name>"` empty).

## Blocked on
Nothing in the ten rows. Not in the list and not done: PL_save_text / PL_from_stack_text (storage classes, GC), PL_demote_text, i64toa.

## Test: test/core_text/test_text_class_a_swipl.jl
Header ALL term types (include term_under_test.jl, rules_common.jl). Expected values hand-written from the C source
(swipl cannot be asked for these helpers; none is a predicate; header says so), independent Base conversions for ui64toa and the UTF-8
bytes. Pinned differences: wctobuffer's bound, ui64toa's BoundsError for base 2, flip_shorts' odd-len BoundsError.

## First-run risks
- `lk_value(...) == "bcd"` for a PL_STRING answer and `LK.child(list, 2/3)` for the code list (term_under_test helper semantics assumed).
- `lk_name(...) == Symbol("")` for the empty atom; `@assert` in PL_unify_text_units raises AssertionError.
- `b"0123456789abcdef"` indexing in `ui64toa`; `reinterpret(UInt16, ...)` comparisons in flip_shorts rows.
- No struct changed (no daemon restart). Gate order left: fmt, check, the file on three term types, test_type_discipline,
  port_check --write-inventory (docs/port_inventory.md is generated, not hand-edited), pkgtest_way.sh on the test file.
