# THR-A13 (REVIEW-THRA13): static review of wip/thra3, THR-A9 done, THR-A11 started

Worktree ~/code/lk-lane-thra3, branch wip/thra3. Edit-only, nothing run (no Julia, no tests).

## Commits of this step (over cfe3ab234)
- ae7cce9f9 src/pl-trace.jl (THR-A9 block):
  - pl_trace, pl_notrace, pl_tracing were one-line `f(ld::PL_local_data{T})::foreign_t where {T} = ...`: Julia
    binds the where to the return type, so T is undefined in the argument (the 2d946febe trap). Long form now.
  - put_frame_port's exception port read `ld.exception_term`; upstream reads `LD->exception.pending`:
    now `ld.exception_pending` (a term_t, set by pl-setup.jl:172).
  - code lines over the 92-column margin split: put_frame_port's pcn (now a nested `if`, `pcn = PC.pc - 1`),
    put_frame_message and PL_get_context signatures, frameAtLevel's level test (now an `if` block).
- 0973b4c4f test/core_lang/test_thr_a9_swipl.jl and tools/mutants/THR-A9.py:
  - the exception row sets `ld.exception_pending` (saved and restored); five test lines over 92 columns wrapped;
    the `swipl_help = string(` arguments indented to 8 spaces (fmt would reindent them).
  - 13 mutant olds re-fitted (M37-M40, M71-M77, M120, M121). Count: 122 mutants, every `old` occurs exactly once
    in src/pl-trace.jl (python3 -I; script at the scratchpad count.py: exec the file, str.count per mutant).
  - help text of `_help_trace_text` re-derived in Python from `_TRACE_COMMANDS`: equals the test's swipl_help.

## THR-A9 checked and found right (by reading, against pl-trace.c in ~/dev-zone/swipl-devel)
tracemode, PL_get_size_ex(ld, t, UInt64), PL_unify_functor/arg, PL_cons_functor_v, lookupFunctorDef(ld.functors, word,
arity), _atom_word!(ld, T), localFrame fields (predicate::Union{Nothing,Definition}, clause, programPointer::Code,
level::UInt32, flags::UInt32), queryFrame.registers_pc::Code{T} (never nothing), Code{T}.pc::Int, Suser_error,
PutString, PL_get_context / PL_step_context / frameAtLevel against pl-trace.c:1296-1320 and 1671-1710, clear_skip,
portPrompt, put_frame_port/message against pl-trace.c:1033-1126. Manifest rows of A9 (arity and types) match the
methods. test expected values traced by hand for prolog_skip_level (very_deep, redo_in_skip, 2^63, errors),
clear_skip, put_frame_*, frameAtLevel, PL_step_context: consistent.
The four help-text lines containing "abort" are untouched.

## THR-A11: NOT finished. Done by reading: the signatures and existence of PlCatW, pl_cat_is_*, pl_to*, clearNumber,
skip_digit_separator, skip_decimal_separator, digitValue, isDecimal, utf8_get_char, str_number, _PL_put_number, _query_gd,
Sopen_string, Sopen_text, init_read_data, PL_put_variable, read_term(term, rd), PL_raise_exception, PL_put_term, Sclose,
_atom_from_text(T, String), _message_term(ld, name, a...), printMessage(ld, severity, msg), PL_chars_t (4 fields), the
`number` struct fields (type, i, f, mpz, mpq), U_CAT_* names. `String(::AbstractVector{Char})` exists (checkASCII ok).
All of those match their uses in the A11 hunks.

### Left for the next agent (A11)
1. Format: src/pl-read.jl `tryparse(BigInt, String(copy(b)); base = base)` must be `base=base` (whitespace_in_kwargs=false).
2. Format/margin: in PL_put_term_from_chars the 2-line nested ternary for `stream.encoding` is 96 columns; replace by
   `enc = (flags & (REP_UTF8 | REP_MB)) != 0 ? ENC_UTF8 : ENC_ISO_LATIN_1` and `stream.encoding = enc`.
   Then list every non-comment, non-docstring line over 92 columns in the A11 hunks of src/pl-read.jl (awk
   'length($0)>92 && $0 !~ /^ *#/') and in test/core_lang/test_thr_a11_swipl.jl; also `git diff a60aeb409 cfe3ab234`.
3. Not yet grepped (the grep was cut by the context cap): that `REP_ISO_LATIN_1` / `REP_MB` / `digit_chars` /
   `NUM_IOVERFLOW` / `strnumstat` / `CVT_EXCEPTION` (UInt32?) / `ENC_ISO_LATIN_1` / `ld.read_source` exist exactly once or
   with the same value, and that `ld.read_source` is a field.
   Record for the dispatcher (do not change): wip/next1 and wip/port-q5 define REP_ISO_LATIN_1 (0x00000000) and REP_MB
   (0x00200000) with the same values as wip/thra3's src/SWI-Prolog.jl; the merge is a same-value constant.
4. Check test/core_lang/test_thr_a11_swipl.jl: helper names/arity against src, expected values against the Julia code
   (scan_decimal_mpz returns `(status, next, grouped)`; scan_number_mpz `(status, next)`; mpz_from_digits(b::Vector{UInt8},
   base, negative, n::number)), `lk_eq`/`lk_gnd` use, term-type helpers taking `::Type{T}`, the "TERM TYPES" line.
5. test/static_analysis_manifest.jl rows of A11 (15 added lines in cfe3ab234..a60aeb409): each signature must match a method
   (checkASCII has 3 args (ld, AbstractVector{UInt8}, String); PL_put_term_from_chars (ld, term_t, UInt32, Int, AbstractVector{UInt8});
   PL_chars_to_term (ld, AbstractVector{UInt8}, term_t); PL_wchars_to_term (ld, String, term_t)).
6. tools/mutants/THR-A11.py: count every `old` exactly once with the same count.py approach (per-mutant targets, no TARGETS
   name); re-fit those hit by the edits of items 1-2 (the `base = base` line and the `stream.encoding` lines).
7. One more scan: any other short-form `f(...)::R where {T} = ...` in the A4-A11 hunks (a regex over src/ found only the three
   pl_trace ones; multi-line forms were not searched).

No push, no gate. Daemon status: not touched (no lanes.conf or daemon action).
