# PORT-Q8 handoff (src/pl-write.c class A, 13 queue entries)

Branch wip/port-q8 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code + manifest + architecture row) is
committed; PORT-Q8b wrote the test file (piece 2): test/core_text/test_write_class_a_swipl.jl, every row below, expected values
from swipl 10.1.20 (probed again 2026-12-05) except the hand-written ones named in its header. Nothing was run.
The manifest rows were re-read against the constructors: `limit_size_stream` follows the `qcursor`/`trie_choice` rows (`Tuple{}` only),
`wframe{T}` keeps its `Tuple{T}` row, `LD` and `foreign_context{T}` are the names the neighbouring rows use: no change needed.

## Ported (src/pl-write.jl)
- `$needs_quotes/1`: `needs_quotes(ld, A1)` + `pl_needs_quotes1_va`, entry added to `PL_predicates_from_write` (after `$put_token`).
- `PutVarPrefix` (new); `PutVarName` now calls it when `out_var_prefix` is non-zero (it is 0 here, so no behaviour change).
- `PutWStringN(str, from, length, s)` (vector of code points, 1-based `from`), `wcs_backskip(s, len)` (= s - len; SIZEOF_WCHAR_T 4 only).
- `truePrologFlagNoLD(ld, flag)` (= truePrologFlag; ld is an argument).
- `writeAtomText(s::IOSTREAM, text::String)::Int` (printed chars or -1).
- `writeReleasedBlob(a, options)`: `<Type>(freed)`; not wired into `writeAtom` (no released-blob state in the kernel).
- Dict level: wframe gained `dict_order::Vector{Int}`, `dict_pairs`, `dict_av`; `W_KEY/W_VALUE/W_TAG`; `discard_wframe(f)` (called at the
  three upstream sites in `writeTerm`); `writeDictKey`; `writeTermResume` handles WF_DICT_TAG/KEY/VALUE (writeDictStart, a B function, is
  the next step's, so no dict is written yet).
- `limit_size_stream` (+ `errno` field), `Swrite_lss(lss, buf::AbstractVector{UInt8}, size)` (native 4-byte wchar buffer), `Sclose_lss`.
  `write_size` still uses the memory-stream route (S2b owns the stream function sets); these two are callable directly.
- Marker `# PORT: pl-write.c writing_attvar` replaces the `ORIGINAL (BP2)` line on the already ported function.

## Already ported under another name
- `write_term` (queue name of the PRED_IMPL): `pl_write_term2_va`/`pl_write_term3_va` (src/pl-write.jl "write_term2 as ...").
- `writing_attvar` (existing function; marker added now).

## Manifest / docs
test/static_analysis_manifest.jl: block after `PutOpenBrace` (T-dependent rows) and after `PutStringN` (non-T rows), comment `PORT-Q8`.
docs/architecture.md pl-write row extended.

## Piece 2 (the test), written by PORT-Q8b — rows: test/core_text/test_write_class_a_swipl.jl
Header `# ORIGINAL: ...` and `# TERM TYPES PER CHUNK: ALL — src/pl-write.jl`; model: ~/code/lk-portq5/test/foreign/test_fli_class_a_swipl.jl
(`_q5_engine`, `_q5_formal`, `_q5_is`; includes term_under_test.jl and core_lang/rules_common.jl). Planned rows with expected values:
- `needs_quotes(ld, t)` on atoms; swipl 10.1.20 answers (`'$needs_quotes'(A)`): abc no; 'A b' yes; [] yes (use `LK.mk_nil(_R)`); {} no; + no;
  '+a' yes; '' yes; a1 no; 'Abc' yes; ! no; ; no; ',' yes; '|' yes; é no; 日本 no; 'a.b' yes; '[|]' yes; \ no; '_x' yes; 'a-b' yes; 'Ünï' yes.
  Integer 1: false with `type_error(atom,1)`; unbound variable: `instantiation_error` (swipl: same).
- `writeAtomText(s, text)`: stream from `LK.Sopenmem(bufp, sizep, "w")` with `s.encoding = LK.ENC_UTF8`, `LK.Sclose(s)`, text = `String(bufp[][1:sizep[]])`.
  Expected = swipl `writeq` text and its length: abc -> abc 3; 'A b' -> `'A b'` 5; `it's` -> `'it\'s'` 7; "a\nb" -> `'a\nb'` 6; é -> é 1;
  日本 -> 日本 2; '' -> `''` 2; + -> + 1; `x\y` -> `'x\\y'` 6; "a\tb" -> `'a\tb'` 6; "a\x7f" b -> `'a\x7F\b'` 9; "ab́" -> `'ab` U+0301 `'` 5.
- `Swrite_lss` with `limit_size_stream()` (set `max_width`/`max_height`), buffer = UInt32 code points as bytes (`reinterpret(UInt8, UInt32.(collect(s)))`);
  swipl `write_size` widths/heights to compare: abc 3/1; "a\nb" 1/2; 日本 4/1; "a\tb" 9/1; '' 0/0; "ab\ncdef\n" 4/3; max_width(3) on abcd: -1 and
  `errno == LK.EINVAL`; max_height(1) on "a\nb": -1; fits: returns `size`. `Sclose_lss(lss) == 0`.
- `PutWStringN` ([0x61,0x65e5,0x62], 1, 3 -> "a日b"; from 2 length 1 -> "日"; length 0 -> ""); `wcs_backskip(10,3) == 7`;
  `truePrologFlagNoLD` before/after `LK.setPrologFlagMask!(ld, LK.PLFLAG_ISO)`.
- `PutVarName("_G1", options)` -> `_G1`; `PutVarPrefix` with prefix 0 writes one NUL character and leaves `out.lastc == LK.EOF` (hand-written: the
  mechanical result of upstream's code for prefix 0; comment why). `options = LK.write_options(db.gd, ld, s)`.
- `writeReleasedBlob`: text atom -> `<text>(freed)`; `LK.mk_blob(_R, UInt64(5), :stream, -3)` -> `<stream>(freed)`.
- `discard_wframe`: `LK.wframe{_R}(LK.mk_nil(_R))`, kind WF_DICT_KEY with `dict_order = [1,0]` -> emptied; kind WF_LEAF -> unchanged.
- `writeDictKey` / `writeTermResume` dict kinds: dict from `LK.PL_get_dict_ex(ld, listref, tagref, dictref, LK.DICT_GET_PAIRS)` over `[a-1, b-2]`;
  frame `f.t = dict`, `f.dict_order = LK.pl_dict_sort_indexes(ld, dict, 2)`, `f.dict_pairs = 2`, `f.dict_av = LK.PL_new_term_refs(ld, 2)`;
  `writeDictKey` returns `LK.WF_SUB`, `f.kind == WF_DICT_KEY`, `sub.prec == 1200`, key at `av` reads `a`; with `f.n = 2` it writes `}` and returns 1;
  resume of WF_DICT_KEY writes `:` and asks `av+1` at prec 999; WF_DICT_VALUE with n=0, pairs=2 writes `,`; WF_DICT_TAG writes `{`.

## First-run risks
- `wframe` struct changed (three fields, constructor `wframe{T}(z)` updated): a warm daemon restarts by itself.
- `limit_size_stream()` outer constructor and the default constructors: manifest row `(LK.limit_size_stream, Tuple{}, false)` only; the gate may
  want the 6-argument constructor handled as the other structs are.
- manifest flags: `wcs_backskip` and `Sclose_lss` are `true` (no allocation); `Swrite_lss` uses `reinterpret(view)` and may allocate (false).
- `PutWStringN` has an `AbstractVector{<:Union{Integer,Char}}` argument; the manifest row uses `Vector{UInt32}`.
- docs/port_inventory.md generated rows (pl-write.c markers, status counts) need `julia --project=. tools/port_check.jl --write-inventory`
  (and r2_status) — not hand-edited. No `OWNER:` line was added (test_r2_status floor untouched).
- `writeAtomText` writes `Int(ch)` per Julia Char of a String (not Latin-1 bytes), as `writeText` does.

## Not done (B/C, other steps)
`$put_quoted/4`, `$put_token` (done earlier), `writeBlob`, `writeDictStart`, `write_wchars`, `mpz_get_str_ex`, `var_name_ptr`.

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/core_text/test_write_class_a_swipl.jl on the three term types (once written);
test/test_type_discipline.jl; the static-analysis manifest; port_check --write-inventory; tools/pkgtest_way.sh <test file>.
