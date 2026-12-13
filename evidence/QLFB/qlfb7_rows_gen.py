# QLFB7b mutant-row generator (NOT YET RUN: the context cap hit before the first run).
# Run from ~/code/lk-lane-qlfb as:  python3 -I evidence/QLFB/qlfb7_rows_gen.py
# It counts every `old` in src/pl-qlf.jl (must be exactly 1), then WRITES tools/mutants/QLFB7.py (all QLFB7-* rows). A "COUNT <tag> <n>" line means that `old` text must be
# fixed against the real source (the texts were typed from memory of src/pl-qlf.jl lines 3611-3980);
# fix or drop the row, never loosen the check. Afterwards: python3 -I tools/mutate_ci.py plan (exit 0).
import sys

Q = "/home/shivaji1012/code/lk-lane-qlfb/src/pl-qlf.jl"
M = "/home/shivaji1012/code/lk-lane-qlfb/tools/mutants/QLFB7.py"
src = open(Q).read()
rows = []


def row(tag, desc, kill, old, new):
    rows.append((tag, desc, kill, old, new))


# saveUCSAtom / putAtom
row('U1', 'saveUCSAtom counts the wide text in bytes, not code points', 'saveUCSAtom / putAtom',
    'len = a.length ÷ sizeof(UInt32)', 'len = a.length')
row('A1', 'putAtom writes a text atom as a blob (the type test inverted)', 'saveUCSAtom / putAtom',
    'if a.type != text_atom\n        Sputc(XR_BLOB, fd)', 'if a.type == text_atom\n        Sputc(XR_BLOB, fd)')
row('A2', "putAtom never uses the wide text type's save hook", 'saveUCSAtom / putAtom',
    'if a.type == ucs_atom                       # a->type->save', 'if false                       # a->type->save')
row('A3', 'putAtom ignores the identifier map', 'saveUCSAtom / putAtom',
    '    if state.idMap !== nothing\n        mapped = lookupHTable(state.idMap, w)\n        if mapped != 0\n            @assert isAtomW(mapped)\n            w = mapped\n        end\n    end\n',
    '')
row('A4', 'putAtom writes a text atom with the code of a string', 'saveUCSAtom / putAtom',
    'Sputc(XR_ATOM, fd)\n        qlfPutString(a.name, UInt(a.length), fd)', 'Sputc(XR_STRING, fd)\n        qlfPutString(a.name, UInt(a.length), fd)')
row('A5', 'putAtom writes one byte too few of the data of a blob with no save hook', 'saveUCSAtom / putAtom',
    'qlfPutString(a.name, UInt(a.length), fd)\n        end\n    else', 'qlfPutString(a.name, UInt(a.length - 1), fd)\n        end\n    else')
# saveXR
row('X1', 'saveXR writes the integer plus one', 'saveXR',
    'qlfPutInt64(valInt(xr), fd)', 'qlfPutInt64(valInt(xr) + 1, fd)')
row('X2', 'saveXR takes an untagged integer above the tagged range for an XR_INT', 'saveXR',
    'i !== nothing && PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT', 'i !== nothing && PLMINTAGGEDINT <= i')
row('X3', 'saveXR writes a float with the code of a string', 'saveXR',
    'Sputc(XR_FLOAT, fd)', 'Sputc(XR_STRING, fd)')
row('X4', 'saveXR writes a string of code points up to 0xff as UTF-8 (the Latin-1 test is strict)', 'saveXR',
    'if all(<=(UInt32(0xff)), cps)', 'if all(<(UInt32(0xff)), cps)')
row('X5', 'saveXR writes a wide string with the code of a byte string', 'saveXR',
    'Sputc(XR_STRING_UTF8, fd)\n                qlfPutStringW(cps', 'Sputc(XR_STRING, fd)\n                qlfPutStringW(cps')
row('X6', 'saveXR writes the count of a byte string one short', 'saveXR',
    'qlfPutString(UInt8[UInt8(c) for c in cps], UInt(length(cps)), fd)', 'qlfPutString(UInt8[UInt8(c) for c in cps], UInt(length(cps) - 1), fd)')
row('X7', 'saveXR writes [] as the list constructor', 'saveXR',
    'if xr == ld.atom_nil_w\n        Sputc(XR_NIL, fd)', 'if xr == ld.atom_nil_w\n        Sputc(XR_CONS, fd)')
row('X8', 'saveXR writes the list constructor as []', 'saveXR',
    'if xr == _atom_word!(ld, mk_sym(T, LIST_CONS_NAME))\n        Sputc(XR_CONS, fd)', 'if xr == _atom_word!(ld, mk_sym(T, LIST_CONS_NAME))\n        Sputc(XR_NIL, fd)')
row('X9', 'saveXR never refers back to an atom saved before', 'saveXR',
    'savedXRConstant(ld, state, xr) && return nothing\n\n    if isAtomW(xr)', 'false && return nothing\n\n    if isAtomW(xr)')
# saveXRModule
row('M1', 'saveXRModule writes NULL as another code', 'saveXRModule',
    'if m === nothing\n        Sputc(XR_NULL, fd)', 'if m === nothing\n        Sputc(XR_NIL, fd)')
row('M2', 'saveXRModule never refers back to a module saved before', 'saveXRModule',
    'savedXRPointer(ld, state, m) && return nothing', 'false && return nothing')
row('M3', 'saveXRModule writes the module with the code of an atom', 'saveXRModule',
    'Sputc(XR_MODULE, fd)\n    saveXR(ld, state, _atom_word!(ld, m.atom))', 'Sputc(XR_ATOM, fd)\n    saveXR(ld, state, _atom_word!(ld, m.atom))')
# saveXRFunctor
row('F1', 'saveXRFunctor never refers back to a functor saved before', 'saveXRFunctor',
    'savedXRConstant(ld, state, f) && return nothing\n\n    if state.idMap', 'false && return nothing\n\n    if state.idMap')
row('F2', 'saveXRFunctor ignores the identifier map', 'saveXRFunctor',
    'mapped != 0 && (f = mapped)', 'mapped != 0 && (f = f)')
row('F3', 'saveXRFunctor writes the arity plus one', 'saveXRFunctor',
    'qlfPutInt64(Int64(arityFunctor(ld.functors, f)), fd)', 'qlfPutInt64(Int64(arityFunctor(ld.functors, f)) + 1, fd)')
row('F4', 'saveXRFunctor writes the functor with the code of a procedure', 'saveXRFunctor',
    'Sputc(XR_FUNCTOR, fd)\n    saveXR(ld, state, nameFunctor(ld.functors, f))', 'Sputc(XR_PRED, fd)\n    saveXR(ld, state, nameFunctor(ld.functors, f))')
# saveXRProc
row('P1', 'saveXRProc never refers back to a procedure saved before', 'saveXRProc',
    'savedXRPointer(ld, state, p) && return nothing\n\n    def = p.definition', 'false && return nothing\n\n    def = p.definition')
row('P2', 'saveXRProc writes the procedure with the code of a functor', 'saveXRProc',
    'Sputc(XR_PRED, fd)\n    saveXRFunctor', 'Sputc(XR_FUNCTOR, fd)\n    saveXRFunctor')
# src_file_status / saveXRSourceFile
row('S1', 'src_file_status swaps the letters of a system and a user file', 'src_file_status / saveXRSourceFile',
    "function src_file_status(f::SourceFile{T})::Int where {T}\n    if f.isfile\n        return f.system ? Int('s') : Int('u')", "function src_file_status(f::SourceFile{T})::Int where {T}\n    if f.isfile\n        return f.system ? Int('u') : Int('s')")
row('S2', 'src_file_status swaps the letters of a system and a user non-file', 'src_file_status / saveXRSourceFile',
    "function src_file_status(f::SourceFile{T})::Int where {T}\n    if f.isfile\n        return f.system ? Int('s') : Int('u')\n    else\n        return f.system ? Int('S') : Int('U')", "function src_file_status(f::SourceFile{T})::Int where {T}\n    if f.isfile\n        return f.system ? Int('s') : Int('u')\n    else\n        return f.system ? Int('U') : Int('S')")
row('S3', 'src_file_status takes a file for a non-file', 'src_file_status / saveXRSourceFile',
    "function src_file_status(f::SourceFile{T})::Int where {T}\n    if f.isfile\n", "function src_file_status(f::SourceFile{T})::Int where {T}\n    if !f.isfile\n")
row('S4', 'saveXRSourceFile never refers back to a file saved before', 'src_file_status / saveXRSourceFile',
    'savedXRPointer(ld, state, f) && return nothing\n\n    Sputc(XR_FILE, fd)', 'false && return nothing\n\n    Sputc(XR_FILE, fd)')
row('S5', 'saveXRSourceFile writes NULL as another letter', 'src_file_status / saveXRSourceFile',
    "Sputc(Int('-'), fd)", "Sputc(Int('+'), fd)")
row('S6', 'saveXRSourceFile writes no modification time', 'src_file_status / saveXRSourceFile',
    'qlfPutDouble(f.mtime, fd)', 'qlfPutDouble(0.0, fd)')
# do_save_qlf_term
row('T1', 'do_save_qlf_term tests for the functor $VAR/1, not $VAR$/1', 'do_save_qlf_term',
    'fname == _atom_word!(ld, mk_sym(T, Symbol("\\$VAR\\$")))     # f == FUNCTOR_dvard1', 'fname == _atom_word!(ld, mk_sym(T, Symbol("\\$VAR")))     # f == FUNCTOR_dvard1')
row('T2', 'do_save_qlf_term takes any $VAR$ compound for a variable', 'do_save_qlf_term',
    'if arity == 1 && fname ==', 'if fname ==')
row('T3', 'do_save_qlf_term numbers a variable one too high', 'do_save_qlf_term',
    'id = valInt(wa) % Int32', 'id = valInt(wa) % Int32 + 1')
row('T4', 'do_save_qlf_term writes a variable with the byte of a term', 'do_save_qlf_term',
    "Sputc(Int('v'), fd)\n            qlfPutInt64(Int64(id), fd)", "Sputc(Int('t'), fd)\n            qlfPutInt64(Int64(id), fd)")
row('T5', 'do_save_qlf_term writes a compound with the byte of a variable', 'do_save_qlf_term',
    "Sputc(Int('t'), fd)\n            saveXRFunctor(ld, state, f)", "Sputc(Int('v'), fd)\n            saveXRFunctor(ld, state, f)")
row('T6', 'do_save_qlf_term writes the arguments last to first', 'do_save_qlf_term',
    'for n in 1:arity\n                _PL_get_arg(ld, n, t, c)', 'for n in arity:-1:1\n                _PL_get_arg(ld, n, t, c)')
# saveQlfTerm
row('Q1', 'saveQlfTerm numbers with the functor $VAR/1', 'saveQlfTerm',
    'options = nv_options{T}(mk_sym(T, Symbol("\\$VAR\\$")), 0, AV_SKIP, 0, true)', 'options = nv_options{T}(mk_sym(T, Symbol("\\$VAR")), 0, AV_SKIP, 0, true)')
row('Q2', 'saveQlfTerm writes the variable count plus one', 'saveQlfTerm',
    'qlfPutInt64(Int64(nvars), fd)', 'qlfPutInt64(Int64(nvars) + 1, fd)')
row('Q3', 'saveQlfTerm keeps the numbering bound (no foreign frame discard)', 'saveQlfTerm',
    '    PL_discard_foreign_frame(ld, cid)\n\n    return rc\nend\n\n# PORT: pl-qlf.c push_wlabel', '    return rc\nend\n\n# PORT: pl-qlf.c push_wlabel')
# push_wlabel / emit_wlabels
row('L1', 'push_wlabel treats a higher address as a lower one', 'push_wlabel / emit_wlabels',
    'elseif to < cur.address', 'elseif to > cur.address')
row('L2', 'push_wlabel buffers the current label itself, not a copy', 'push_wlabel / emit_wlabels',
    'push!(state.buf, vm_wlabel(cur.address, cur.id))', 'push!(state.buf, cur)')
row('L3', 'push_wlabel searches the buffer the wrong way', 'push_wlabel / emit_wlabels',
    'while prev > 1 && to > buf[prev - 1].address', 'while prev > 1 && to < buf[prev - 1].address')
row('L4', 'push_wlabel never finds a buffered label again', 'push_wlabel / emit_wlabels',
    'if prev > 1 && buf[prev - 1].address == to', 'if false')
row('L5', 'push_wlabel appends a new label instead of inserting it in order', 'push_wlabel / emit_wlabels',
    'insert!(buf, prev, vm_wlabel(to, state.next_id))', 'push!(buf, vm_wlabel(to, state.next_id))')
row('L6', 'push_wlabel gives a lower label no new id', 'push_wlabel / emit_wlabels',
    '            cur.address = to\n            state.next_id += UInt32(1)\n            cur.id = state.next_id\n            return cur\n        else',
    '            cur.address = to\n            cur.id = state.next_id\n            return cur\n        else')
row('L7', 'push_wlabel gives the first label no new id', 'push_wlabel / emit_wlabels',
    '        cur.address = to\n        state.next_id += UInt32(1)\n        cur.id = state.next_id\n        return cur\n    end\nend',
    '        cur.address = to\n        cur.id = state.next_id\n        return cur\n    end\nend')
row('L8', 'emit_wlabels writes the id before the V_LABEL', 'push_wlabel / emit_wlabels',
    'qlfPutUInt32(UInt32(V_LABEL), fd)\n        qlfPutUInt32(cur.id, fd)', 'qlfPutUInt32(cur.id, fd)\n        qlfPutUInt32(UInt32(V_LABEL), fd)')
row('L9', 'emit_wlabels takes the bottom of the buffer, not the top', 'push_wlabel / emit_wlabels',
    'e = pop!(state.buf)', 'e = popfirst!(state.buf)')
row('L10', 'emit_wlabels leaves a label standing when the buffer is empty', 'push_wlabel / emit_wlabels',
    '        else\n            cur.address = 0\n        end\n    end\n    return nothing', '        else\n            cur.address = 1\n        end\n    end\n    return nothing')
# GMP numbers
row('G1', 'put_mpz_size counts one byte too many', 'put_mpz_size / put_mpz_bits',
    'size = (ndigits(abs(mpz), base = 2) + 7) ÷ 8', 'size = (ndigits(abs(mpz), base = 2) + 8) ÷ 8')
row('G2', 'put_mpz_size writes the sign of zero as negative', 'put_mpz_size / put_mpz_bits',
    'hdrsize = mpz < 0 ? -size : size', 'hdrsize = mpz <= 0 ? -size : size')
row('G3', 'put_mpz_bits writes the number with its sign', 'put_mpz_size / put_mpz_bits',
    '    a = abs(mpz)\n    bytes = UInt8[]', '    a = mpz\n    bytes = UInt8[]')
row('G4', 'put_mpz_bits does not pad an odd count of hex digits', 'put_mpz_size / put_mpz_bits',
    '    isodd(length(hex)) && (hex = "0" * hex)\n', '')
row('G5', 'put_mpz_bits does not check the size', 'put_mpz_size / put_mpz_bits',
    '@assert length(bytes) == size ', '@assert true ')
row('G6', 'put_mpz_bits writes the least significant byte first', 'put_mpz_size / put_mpz_bits',
    'for b in bytes\n        Sputc(Int(b), fd)', 'for b in reverse(bytes)\n        Sputc(Int(b), fd)')
row('G7', 'put_mpz_bits exports zero as one byte', 'put_mpz_size / put_mpz_bits',
    'if !iszero(a)\n        hex = string(a, base = 16)', 'if true\n        hex = string(a, base = 16)')

bad = 0
for tag, d, k, old, new in rows:
    c = src.count(old)
    if c != 1:
        print("COUNT", tag, c)
        bad += 1
ids = [t for t, *_ in rows]
assert len(set(ids)) == len(ids)
if bad:
    sys.exit(1)
out = []
for tag, d, k, old, new in rows:
    out.append("    dict(id=%r,\n         file=Q, targets=TARGETS,\n         old=%r,\n         new=%r),\n"
               % ('QLFB7-%s %s (KILL `%s`)' % (tag, d, k), old, new))
head = """# ORIGINAL: QLFB7's mutant list; no swipl-devel counterpart.
# tools/mutants/QLFB7.py: the mutation battery of the save side of pl-qlf.c that QLFB7a ported in src/pl-qlf.jl: saveUCSAtom, putAtom, saveXR,
# saveXRModule, saveXRFunctor, saveXRProc, src_file_status, saveXRSourceFile, do_save_qlf_term, saveQlfTerm, push_wlabel, emit_wlabels,
# put_mpz_size, put_mpz_bits. Run ONCE, in CI (.github/workflows/mutation.yml); a push to mutants/QLFB7 takes this list. A separate list from
# QLFB.py: that one holds 288 rows and a matrix is at most 256 jobs (tools/mutate_ci.py plan).
# Format: tools/mutate_drive.py's (as QLFB.py): `id`, `file`, `old` (must occur EXACTLY once), `new`. Each id names the function it KILLs.
# Verdicts: written by the battery, not yet run (no Julia was run by the coding agent; the `old` strings were counted once by a script at write time).
# TARGETS (audit D-0238): only test/core_lang/test_qlfb_save.jl calls these functions (nothing else saves a state file by them).
TARGETS = ["test/core_lang/test_qlfb_save.jl"]
Q = "src/pl-qlf.jl"
MUTANTS = [
"""
open(M, 'w').write(head + ''.join(out) + ']\n')
print(len(rows), "rows written")
