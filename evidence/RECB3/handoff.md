# RECB3 handoff (wip/recb, stacked on RECB2 head 0fd2065b7). Design note only: NO src edit landed, nothing run.

The agent hit the 150k cap after reading; the first edit (pl-gmp.jl append) was blocked by the hook. Everything below is verified
reading of the branch and of pl-rec.c at 18168e629eab. The next agent writes the code (piece 1 first, commit, then piece 2).

## Callees: all present on the branch (so all five can be ported)
- Streams: `PL_get_stream(ld, t, flags::UInt32)` -> `IOSTREAM|nothing` (src/os/pl-file.jl:409), `PL_release_stream(ld, s)` (src/pl-string.jl:1016,
  = streamStatus), `Sgetc(s)`, `Sfread(data::Vector{UInt8}, size, elms, s)`, `Sfwrite(data, size, elms, s)` (src/os/pl-stream.jl), `s.encoding == ENC_OCTET`.
- `PL_permission_error(ld, "fast_write", "stream", t)` (pl-fli.jl:1057), `PL_syntax_error(ld, msg, nothing)` (pl-string.jl:837; the stream form is
  left: location unbound, as `readSizeInt` already does), `text_representation_error(ld, ENC_ISO_LATIN_1)` (pl-string.jl:872).
- Text: `PL_get_text(ld, t, CVT_STRING|CVT_EXCEPTION)` + `PL_canonicalise_text_ex` (as put_token, pl-write.jl:2634-2640), `PL_unify_chars(ld, t, PL_STRING, len, bytes)` (pl-fli.jl:966).
- Term: `PL_get_int64(ld,t)` -> `Int|nothing`; `_deref_loc(ld, -(t+1))` -> (k, w, loc), `k == DU_WORD && isAtomW(w)` is an atom word; `PL_put_int64`, `PL_put_nil`,
  `PL_put_atom(ld,t,_atom_value(ld,w))`; `resortDictsInTerm(ld, t)` (pl-dict.jl:369); `ATOM_dict` word const (pl-dict.jl:28; record its symbol with
  `_atom_word!(ld, mk_reserved_symbol(T, :dict))` as `dict_functor` does); `lookupFunctorDef(ld.functors, nameword, arity)`.
- NOT on the branch: `addMPZToBuffer`, `addMPQToBuffer`, `loadMPZFromCharp`, `loadMPQFromCharp` (pl-gmp.c:728-940). Port them in src/pl-gmp.jl (end of file) as
  `addMPZToBuffer(b::Vector{UInt8}, ::BigInt)`, `addMPQToBuffer(b, ::Rational{BigInt})`, `loadMPZFromCharp(data, pos) -> (BigInt, pos)`, `loadMPQFromCharp(data, pos)
  -> (Rational{BigInt}, pos)` with helpers `add_mpz_size_buffer` (4-byte big endian signed byte count, negative for a negative number), `add_mpz_bits_buffer`
  (magnitude, most significant byte first: `reverse(digits(UInt8, abs(z); base=256))`, size `(ndigits(abs(z); base=2)+7)÷8`), `load_mpz_size`, `load_abs_mpz_size`,
  `load_mpz_bits`. MPQ: both counts first, then both magnitudes.

## Piece 1: the write side (compile_external_record) in src/pl-rec.jl
1. `compile_term_to_heap` (pl-rec.jl:303): it must return false and not always true. In `info.external` mode:
   - atom cell (the `isAtomW(w)` branch, line ~350): `addAtom(ld, info, w) || return false` instead of the inlined nil/PL_TYPE_ATOM (non-external keeps the inline form).
   - compound cell (line ~360): `addFunctor(ld, info, fd) || return false` after the mark and `info.size += arity+1` (the kernel inlines CONS/COMPOUND; keep that for non-external).
   - indirect (`_is_vword(w) || _is_side_word(w)`, line ~379): external mode writes the value inline, not `PL_REC_VALUE`; `info.size += 1` stays (the block takes one cell per indirect;
     DIVERGES from upstream's `n+2` sizes: header gsize is the kernel's, so a record is read back by this port only). By kind `v = _indirect_value(ld, w)`:
     * float: `addFloat(info, float_value(v))` (external -> PL_TYPE_EXT_FLOAT);
     * integer: `integer_is_int64(v)` -> `PL_TYPE_INTEGER` (opcode 3) + `addInt64`; else `PL_REC_MPZ` (18) + `addMPZToBuffer(info.code, bigint_value(v))`;
     * rational (`number_kind(v) === NUM_RATIONAL`): `PL_REC_MPQ` (19) + `addMPQToBuffer(info.code, rational_value(v))`;
     * string (`isString`): `PL_TYPE_STRING` (6) + `addChars`: upstream stores the string cell's bytes INCLUDING the leading marker byte: `'B'` + the ISO Latin-1 bytes when every
       char <= 0xff, else `'W'` + the UCS-4 code points, 4 bytes each, little endian (`len` = the byte count incl. the marker).
     New consts needed: `PL_TYPE_INTEGER = 0x03`, `PL_TYPE_STRING = 0x06`, `PL_REC_MPZ = 0x12`, `PL_REC_MPQ = 0x13`, `PL_TYPE_EXT_COMPOUND_V2 = 0x14` (add `# PORT:` markers).
     A `NUM_OTHER` value: `error` (upstream's `assert(0)`); mention in a DIVERGES.
2. `compile_external_record(ld, t, data::record_data{T})::Bool` (pl-rec.c:835-905), with an ORIGINAL helper `_new_record_data(::Type{T})` building
   `record_data{T}(false, compile_info{T}(UInt8[], Int[], T[], Tuple{Int,word}[], 0, 0), UInt8[])`:
   - `first = REC_HDR`; `info.external = true`; `PL_get_int64(ld,t)` non-nothing: `first |= REC_INT|REC_GROUND`, `addOpCode(first)`, `addInt64`, `simple = true`;
   - else `_deref_loc` word an atom: `first |= REC_ATOM|REC_GROUND`, `addOpCode`, `addAtom(ld, info, w) || return false` (upstream returns false WITHOUT rec_error here), `simple = true`;
   - else `simple = false`; agenda `ld.walk_agenda`, `initCellAgenda!(a, 1, -(t+1))`, `compile_term_to_heap`, `clearCellAgenda!`, `nvars == 0 && (first |= REC_GROUND)`, `restoreVars`,
     `unvisit`, `rc || return rec_error(ld, info)`, then (ORIGINAL, as `compileTermToHeap`) `info.code[1] == PL_TYPE_VARIABLE && (info.size += 1)`;
     header: `push!(hdr, first % UInt8)`, `addUintBuffer(hdr, length(code) % UInt)`, `addUintBuffer(hdr, info.size % UInt)`, `nvars > 0 && addUintBuffer(hdr, nvars % UInt)`.
3. `PL_record_external(ld, t)::Union{Nothing, Vector{UInt8}}` (nothing = NULL; `length(rec)` = `*len`): simple -> `copy(code)`, else `vcat(hdr, code)`; `discard_record_data`.
4. `fast_term_serialized` (`pl_fast_term_serialized2_va(ld, PL__t0, PL__ac, PL__ctx)::foreign_t`, A1 = PL__t0): `PL_is_variable(string)` -> compile; bytes = simple ? code : vcat(hdr, code);
   `PL_unify_chars(ld, A2, PL_STRING, n, bytes)` (upstream's `'B'` prefix in `globalBlob` is the string cell's own marker: the text is hdr+code); else `PL_get_text` as put_token, wide ->
   `text_representation_error`, `is_external(bytes, n)`, `PL_recorded_external`, `PL_unify`.
5. `fast_write` (`pl_fast_write2_va`): `PL_get_stream(ld, A1, SIO_OUTPUT)`; `out.encoding == ENC_OCTET` else `PL_permission_error(ld,"fast_write","stream",A1)`; `Sfwrite(code,1,len,out) == len`
   (hdr then code when not simple); `PL_release_stream(ld, out) && rc`.

## Piece 2: the read side (PL_TYPE_EXT_* in copy_record) in src/pl-rec.jl
- `copy_record` (line 711): replace the raw `tag = code[b.data]` by `fetchOpCode(code, b)` (version_map); cases to add: `PL_TYPE_DICT` (`_rec_put!(ld, slot, p, ATOM_dict)` after recording the symbol),
  `PL_TYPE_EXT_ATOM` / `PL_TYPE_EXT_WATOM` (`fetchAtom` / `fetchAtomW`), `PL_TYPE_INTEGER` (`mk_gnd(T, fetchInt64)`), `PL_REC_MPZ`/`PL_REC_MPQ` (`loadMPZFromCharp(code, b.data)`, set `b.data`),
  `PL_TYPE_FLOAT` / `PL_TYPE_EXT_FLOAT` (`fetchFloat` / `fetchExtFloat`, `mk_gnd(T, f)`), `PL_TYPE_STRING` (`len = fetchSizeInt`; bytes[1] `'B'`: Latin-1 text; `'W'`: UInt32 code points; `mk_gnd(T, String)`),
  each value laid exactly as the `PL_REC_VALUE` case (`box = b.gstore; b.gstore += 1; w = _vword_at!(ld, v, box); p == 0 ? _slot_link_loc!(ld, slot, (DU_VALUE, w, box)) : ld.gstack[p] = w`: factor it into an ORIGINAL helper);
  `PL_TYPE_EXT_COMPOUND` (arity = `fetchSizeInt`, then `fetchOpCode` for the name: EXT_ATOM / EXT_WATOM / NIL / DICT (`b.dicts += 1`), `fdef = lookupFunctorDef(ld.functors, name, arity)`) and
  `PL_TYPE_EXT_COMPOUND_V2` (arity, `fetchAtom`): both join the COMPOUND branch (`compound:`), whose `fdef` computation moves above it. The "no external opcode" sentence of the DIVERGES goes.
- `copy_info` needs the `dicts::Int` field (upstream `uint dicts`) at the END; keep the 4-arg and 5-arg (`version_map`) constructors (test files call both). It was "NOT KEPT" in the DIVERGES: update it.
- Consts: `REC_32 = 0x01`, `REC_VMASK = 0xe0`, `REC_SZMASK`, `REC_SZ = REC_64`, `REC_COMPAT(m)`, `v2_map` (indexed by opcode PLUS ONE: opcodes 0..17 -> `0,1,...,9, 11, 12, 20, 14, 15, 16, 17, 18`)
  and `v_maps` (8 entries: `nothing, nothing, v2_map, nothing...`; index = version + 1).
- `PL_recorded_external(ld, rec::Vector{UInt8}, t::term_t)::Bool` (pl-rec.c:1860-1950): `b = copy_info(1, Int[], 0, 0)`; first byte `m`; `!REC_COMPAT(m)`: size bits differ -> false (the `Sdprintf` diagnostic is
  left out), else `b.version_map = v_maps[version+1]`, `nothing` -> false; `m & (REC_INT|REC_ATOM)`: `REC_INT` -> `PL_put_int64(ld, t, fetchInt64)`; else `fetchOpCode`: NIL -> `PL_put_nil`, DICT ->
  `PL_put_atom(ld, t, mk_reserved_symbol(T, :dict))`, EXT_ATOM/EXT_WATOM -> `PL_put_atom(ld, t, _atom_value(ld, fetchAtom|fetchAtomW))`, else `error` (assert(0)).
  Otherwise `skipSizeInt`, `gsize = fetchSizeInt`, `ensureGlobalSpace(ld, gsize, 0, :PL_recorded_external)`, `gbase = gsize > 0 ? allocGlobalCells!(ld, gsize) : ld.gTop + 1`,
  `b = copy_info(b.data, Int[], gbase, gbase)` with `dicts = 0`, `nvars = (m & REC_GROUND) == 0 ? fetchSizeInt : 0`, `init_copy_vars`, `copy_record(ld, t+1, record{T}(gsize, nvars, rec, T[]), b)`,
  `free_copy_vars`, `@assert b.gstore == ld.gTop + 1`, `b.dicts > 0 && resortDictsInTerm(ld, t)`.
- `fast_read` (`pl_fast_read2_va`): `PL_get_stream(ld, A1, SIO_INPUT)`; `in.encoding == ENC_OCTET` else `PL_permission_error(ld,"fast_read","stream",A1)`; `m = Sgetc(in)`: -1 -> `PL_unify_atom(ld, A2, end_of_file)`;
  `REC_HDR|REC_INT|REC_GROUND`: size byte `Sgetc & 0xff`, `<= 8`, `Sfread` the bytes, else `PL_syntax_error(ld, "fastrw_integer", nothing)`; `REC_HDR|REC_ATOM|REC_GROUND`: `op = Sgetc`: NIL/DICT unify directly,
  EXT_WATOM/EXT_ATOM `readSizeInt` (ported: returns `(bytes, size)` after writing into `to`) then `Sfread` (syntax errors `fastrw_atom`, `fastrw_atom_type`); `REC_HDR|REC_GROUND` and `REC_HDR`: `readSizeInt` x2 (x3 when not ground) then `Sfread` of `codes`
  (`fastrw_term`); else `fastrw_magic_expected`. `FASTRW_FAST = 512` and `realloc_record` are C buffer plumbing: build the record in a growing `Vector{UInt8}` (DIVERGES). Then `PL_recorded_external` and `PL_unify(A2, tmp)`; `PL_release_stream(ld, in) && rc`.
- Registration: append `PL_extension("fast_term_serialized", 2, pl_fast_term_serialized2_va, PL_FA_VARARGS)`, `fast_write`, `fast_read` to `PL_predicates_from_rec` (upstream order, after `current_key`), update its DIVERGES.

## Also owed with the code
- Manifest rows (test/static_analysis_manifest.jl): `_manifest_index(T)` rows for every method that names a term type or `LD` (compile_external_record, PL_record_external, PL_recorded_external, the three
  `pl_*_va`, `_new_record_data`, the value-laying helper); `_DISPATCH_MANIFEST_TUPLE` rows for the pl-gmp byte functions (`Tuple{Vector{UInt8}, BigInt}` etc.).
- Header comments of pl-rec.jl lines 38-54 and the `compile_info`, `record_data`, `compile_term_to_heap`, `copy_record` DIVERGES still describe the external records as left out: rewrite them (avoid the phrases the absence hook blocks).
- Tests: rows in test/db/test_recb.jl (round trips on all three term types: int, atom, `[]`, dict atom, a compound with vars/shared subterm/cycle, float, string Latin-1 and wide, bigint, rational, attvar;
  `is_external` of each; `fast_term_serialized` both directions; `fast_write` then `fast_read` through a memory stream (octet) and the `end_of_file` / syntax error rows; incompatible header byte -> false).
  Expected bytes: query the swipl oracle (`fast_term_serialized/2`) where possible and note the gsize difference. Mutants: extend tools/mutants/RECB.py (each `old` once; `python -I`), TARGETS test_recb.jl + test_rec_helpers.jl + test_record_swipl.jl + test_findall_swipl.jl (+ the bag tests: `compile_term_to_heap` and `copy_record` serve findall).
- Risks to watch: `copy_record`'s hot path gains `fetchOpCode` (negligible); external `gsize` differs from upstream's (stated DIVERGES); registering three predicates may move a test that counts system predicates; `mk_gnd(T, ::String)`/`rational` on the fixture type
  `Term{Union{BigInt, Float64, String}}` is unverified; `digits(UInt8, ::BigInt; base=256)` unverified (no Julia run).

## State
Commits on the branch for this step: none besides this note. Worktree ~/code/lk-lane-recb, branch wip/recb. Nothing was run.
