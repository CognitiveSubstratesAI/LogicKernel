# QLFB8d mutant-row generator (NOT YET RUN against Julia: the rows are counted against the source only).
# Run from ~/code/lk-lane-qlfb as:  python3 -I evidence/QLFB/qlfb8_rows_gen.py
# It counts every `old` in src/pl-qlf.jl (must be exactly 1), then WRITES tools/mutants/QLFB8.py (all QLFB8-* rows). A "COUNT <tag> <n>" line means that
# `old` text must be fixed against the real source; fix or drop the row, never loosen the check. No row removes an index advance (a loop would never end).
# Afterwards: python3 -I tools/mutate_ci.py plan tools/mutants/QLFB8.py (exit 0).
import sys

Q = "/home/shivaji1012/code/lk-lane-qlfb/src/pl-qlf.jl"
M = "/home/shivaji1012/code/lk-lane-qlfb/tools/mutants/QLFB8.py"
src = open(Q).read()
rows = []


def row(tag, desc, kill, old, new):
    rows.append((tag, desc, kill, old, new))


R = 'saveWicClause round trip'
# ── _pin_number / _kernel_pin_op / _qlf_literal_bigint ─────────────────────────────────────────────────────────────────────────────────
row('P1', "_pin_number answers the 1-based index, not the pin's number", 'saveWicClause exact bytes',
    '_PIN_VMI_NAMES[i] === name && return i - 1', '_PIN_VMI_NAMES[i] === name && return i')
row('P2', '_kernel_pin_op reads the table one entry early', R,
    'return _KERNEL_PIN_OPS[Int(kop) + 1]', 'return _KERNEL_PIN_OPS[Int(kop)]')
row('P3', '_qlf_literal_bigint takes a small integer for a big one', R + ': head arguments (H_MPZ)',
    'return integer_is_int64(lit) ? BigInt(int64_value(lit)) : bigint_value(lit)', 'return !integer_is_int64(lit) ? BigInt(int64_value(lit)) : bigint_value(lit)')
# ── _qlf_put_string_operand ────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('S1', 'a byte string counts no marker in its length', R + ': head arguments (H_STRING B)',
    'qlfPutInt64(Int64(length(cps) + 1), fd)                 # the length counts the marker', 'qlfPutInt64(Int64(length(cps)), fd)                 # the length counts the marker')
row('S2', 'a byte string is marked W', R + ': head arguments (H_STRING B)',
    "Sputc(Int('B'), fd)\n        for c in cps", "Sputc(Int('W'), fd)\n        for c in cps")
row('S3', 'a wide string is marked B', R + ': head arguments (H_STRING W)',
    "Sputc(Int('W'), fd)\n        fd.encoding = ENC_UTF8", "Sputc(Int('B'), fd)\n        fd.encoding = ENC_UTF8")
row('S4', 'a wide string counts one code point too many', R + ': head arguments (H_STRING W)',
    "qlfPutInt64(Int64(length(cps)), fd)\n        Sputc(Int('W'), fd)", "qlfPutInt64(Int64(length(cps) + 1), fd)\n        Sputc(Int('W'), fd)")
row('S5', 'a byte string writes its first code point twice', R + ': head arguments (H_STRING B)',
    'for c in cps\n            Sputc(c, fd)\n        end', 'for c in cps\n            Sputc(c, fd)\n            Sputc(c, fd)\n        end')
# ── _qlf_save_operand! ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('O1', 'CA1_PROC always writes the first procedure', R + ': body arguments and calls (I_CALLM)',
    'saveXRProc(ld, state, clause.procedures[Int(w)])', 'saveXRProc(ld, state, clause.procedures[1])')
row('O2', 'CA1_LPROC always writes the first procedure', R + ': body arguments and calls (I_CALL)',
    'def = clause.procedures[Int(w)].definition', 'def = clause.procedures[1].definition')
row('O3', "CA1_LPROC writes the functor one arity too high", R + ': body arguments and calls (I_DEPART)',
    'saveXRFunctor(ld, state, lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity))\n    elseif kind == CA1_MODULE',
    'saveXRFunctor(ld, state, lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity + 1))\n    elseif kind == CA1_MODULE')
row('O4', 'CA1_MODULE writes module 0 as the first module', 'saveWicClause: I_CONTEXT',
    'saveXRModule(ld, state, w == 0 ? nothing : gd.modules[Int(w)])', 'saveXRModule(ld, state, w == 0 ? gd.modules[1] : gd.modules[Int(w)])')
row('O5', 'CA1_MODULE writes a module as NULL', 'saveWicClause: I_CONTEXT',
    'saveXRModule(ld, state, w == 0 ? nothing : gd.modules[Int(w)])', 'saveXRModule(ld, state, nothing)')
row('O6', 'CA1_FUNC writes the packed operand, not the functor word', R + ': head arguments (H_FUNCTOR)',
    'saveXRFunctor(ld, state, functor_operand_word(w))', 'saveXRFunctor(ld, state, w)')
row('O7', 'CA1_AFUNC writes the next arithmetic function', R + ': arithmetic (A_FUNC)',
    '(aname, aarity) = functorArithFunction(Int(w))', '(aname, aarity) = functorArithFunction(Int(w) + 1)')
row('O8', 'CA1_DATA takes H_ATOM literal operands for plain indexes', R + ': head arguments (H_ATOM)',
    "lit = (name === :H_ATOM || name === :B_ATOM || name === :L_ATOM) ? atom_literal(w) : Int(w)",
    "lit = (name === :B_ATOM || name === :L_ATOM) ? atom_literal(w) : Int(w)")
row('O9', 'CA1_DATA takes B_ATOM literal operands for plain indexes', R + ': body arguments and calls (B_ATOM)',
    "lit = (name === :H_ATOM || name === :B_ATOM || name === :L_ATOM) ? atom_literal(w) : Int(w)",
    "lit = (name === :H_ATOM || name === :L_ATOM) ? atom_literal(w) : Int(w)")
row('O10', 'CA1_DATA swaps the literal choice', R + ': head arguments (H_ATOM)',
    "? atom_literal(w) : Int(w)", "? Int(w) : atom_literal(w)")
row('O11', 'CA1_JUMP computes the target one word short', R + ': jumps and labels',
    'push_wlabel(lstate, pc + 1 + nargs + Int(reinterpret(Int64, w)))', 'push_wlabel(lstate, pc + nargs + Int(reinterpret(Int64, w)))')
row('O12', 'CA1_JUMP writes label 0', R + ': jumps and labels',
    'qlfPutUInt32(lbl.id, fd)', 'qlfPutUInt32(UInt32(0), fd)')
row('O13', 'a variable operand is written as the raw word', R + ': head arguments (variables)',
    'qlfPutInt64(Int64(VARNUM(w)), fd)', 'qlfPutInt64(Int64(w), fd)')
row('O14', 'a choice-point slot operand has no writer', R + ': jumps and labels (C_OR)',
    'kind == CA1_VAR || kind == CA1_FVAR || kind == CA1_CHP\n        qlfPutInt64(Int64(VARNUM(w)), fd)', 'kind == CA1_VAR || kind == CA1_FVAR\n        qlfPutInt64(Int64(VARNUM(w)), fd)')
row('O15', 'a first-variable operand has no writer', R + ': head arguments (variables)',
    'kind == CA1_VAR || kind == CA1_FVAR || kind == CA1_CHP\n        qlfPutInt64(Int64(VARNUM(w)), fd)', 'kind == CA1_VAR || kind == CA1_CHP\n        qlfPutInt64(Int64(VARNUM(w)), fd)')
row('O16', 'CA1_FLOAT writes the negated float', R + ': head arguments (H_FLOAT)',
    'qlfPutDouble(float_value(clause.literals[Int(w)]), fd)', 'qlfPutDouble(-float_value(clause.literals[Int(w)]), fd)')
row('O17', 'CA1_STRING writes the first literal', R + ': head arguments (H_STRING)',
    'string_value(clause.literals[Int(w)])', 'string_value(clause.literals[1])')
row('O18', 'CA1_MPZ writes the negated number', R + ': head arguments (H_MPZ)',
    'x = _qlf_literal_bigint(clause.literals[Int(w)])', 'x = -_qlf_literal_bigint(clause.literals[Int(w)])')
row('O19', 'an operand kind with no writer is no longer an error', 'saveWicClause: operand kinds with no writer',
    'CA1_TRIE_NODE, ...\n        error("No support for VM argtype $kind (arg $(n - 1) of $name)")', 'CA1_TRIE_NODE, ...\n        nothing')
# ── _qlf_save_instruction! ─────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('I1', 'the label records are never written', R + ': jumps and labels',
    'emit_wlabels(lstate, pc, fd)                                # emit_wlabels(&lstate, si, fd)', 'nothing')
row('I2', 'a clause ending inside an instruction is read past its end', 'saveWicClause: a clause that ends inside an instruction',
    'pc + nargs <= length(clause.codes) ||', 'pc + nargs <= length(clause.codes) + 1 ||')
row('I3', 'H_SMALLINT and B_SMALLINT swap their pseudo ops', 'saveWicClause exact bytes',
    'qlfPutUInt32(UInt32(name === :H_SMALLINT ? V_H_INTEGER : V_B_INTEGER), fd)', 'qlfPutUInt32(UInt32(name === :H_SMALLINT ? V_B_INTEGER : V_H_INTEGER), fd)')
row('I4', 'a small integer is written as the raw word', 'saveWicClause exact bytes',
    'qlfPutInt64(valInt(clause.codes[pc + 1]), fd)           # the operand is the tagged word', 'qlfPutInt64(Int64(clause.codes[pc + 1]), fd)           # the operand is the tagged word')
row('I5', 'A_INTEGER is written as the pseudo op of a head integer', R + ': arithmetic (A_INTEGER)',
    'qlfPutUInt32(UInt32(V_A_INTEGER), fd)', 'qlfPutUInt32(UInt32(V_H_INTEGER), fd)')
row('I6', 'A_INTEGER writes the tagged value of its raw word', R + ': arithmetic (A_INTEGER)',
    'qlfPutInt64(reinterpret(Int64, clause.codes[pc + 1]), fd)\n        return', 'qlfPutInt64(valInt(clause.codes[pc + 1]), fd)\n        return')
row('I7', 'the trie instructions and wrapper supervisors are written', 'saveWicClause: refused instructions',
    '_pin_refused(name) && throw(NotPortedError{T}(mk_sym(T, name), "saving', 'false && throw(NotPortedError{T}(mk_sym(T, name), "saving')
row('I8', "the pin's number is written one too high", R,
    'qlfPutUInt32(UInt32(num), fd)                               # qlfPutUInt32(op, fd)', 'qlfPutUInt32(UInt32(num + 1), fd)                               # qlfPutUInt32(op, fd)')
row('I9', 'the operands are not counted', R,
    'n += 1\n        _qlf_save_operand!', '_qlf_save_operand!')
# ── saveWicClause ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('C1', "the clause record is not marked C", 'saveWicClause exact bytes',
    "Sputc(Int('C'), fd)\n    qlfPutUInt32(obf", "Sputc(Int('D'), fd)\n    qlfPutUInt32(obf")
row('C2', 'an obfuscated state writes the line', 'saveWicClause exact bytes',
    'qlfPutUInt32(obf ? UInt32(0) : UInt32(clause.line_no), fd)', 'qlfPutUInt32(UInt32(clause.line_no), fd)')
row('C3', 'an obfuscated state writes the owner file', 'saveWicClause exact bytes',
    'saveXRSourceFile(ld, state, obf ? nothing : indexToSourceFile(gd, clause.owner_no))', 'saveXRSourceFile(ld, state, indexToSourceFile(gd, clause.owner_no))')
row('C4', 'an obfuscated state writes the source file', 'saveWicClause exact bytes',
    'saveXRSourceFile(ld, state, obf ? nothing : indexToSourceFile(gd, clause.source_no))', 'saveXRSourceFile(ld, state, indexToSourceFile(gd, clause.source_no))')
row('C5', 'the variable counts are swapped', R,
    'qlfPutUInt32(UInt32(clause.prolog_vars), fd)\n    qlfPutUInt32(UInt32(clause.variables), fd)', 'qlfPutUInt32(UInt32(clause.variables), fd)\n    qlfPutUInt32(UInt32(clause.prolog_vars), fd)')
row('C6', 'the clause flags are not written', 'saveWicClause exact bytes',
    'qlfPutUInt32(clauseFlags(clause), fd)', 'qlfPutUInt32(UInt32(0), fd)')
row('C7', 'the last instruction is not written', 'saveWicClause exact bytes',
    'while pc <= length(clause.codes)\n        pc = _qlf_save_instruction!', 'while pc < length(clause.codes)\n        pc = _qlf_save_instruction!')
# ── openPredicateWic ───────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('W1', 'the current predicate is written again', 'openPredicateWic',
    'if state.currentPred !== def\n        fd = state.wicFd::IOSTREAM', 'if true\n        fd = state.wicFd::IOSTREAM')
row('W2', 'the previous predicate is not closed', 'openPredicateWic',
    'closePredicateWic(state)\n        state.currentPred = def', 'state.currentPred = def')
row('W3', 'the current predicate is not recorded', 'openPredicateWic',
    'state.currentPred = def\n\n        def.module_ == 0', '\n        def.module_ == 0')
row('W4', 'a predicate of the source module is written as another module', 'openPredicateWic',
    'if def.module_ != ld.modules_source\n            Sputc(Int(\'O\'), fd)', 'if def.module_ == ld.modules_source\n            Sputc(Int(\'O\'), fd)')
row('W5', 'a predicate of another module is marked P', 'openPredicateWic',
    "Sputc(Int('O'), fd)\n            saveXR", "Sputc(Int('P'), fd)\n            saveXR")
row('W6', 'a predicate of the source module is marked O', 'openPredicateWic',
    "Sputc(Int('P'), fd)\n        end", "Sputc(Int('O'), fd)\n        end")
row('W7', 'the module written is the source module', 'openPredicateWic',
    'saveXR(ld, state, _atom_word!(ld, _query_gd(ld).modules[def.module_].atom))', 'saveXR(ld, state, _atom_word!(ld, _query_gd(ld).modules[ld.modules_source].atom))')
row('W8', 'the flags ignore the class', 'openPredicateWic',
    'mode = predicateFlags(def, sclass)', 'mode = predicateFlags(def, mk_sym(T, :user))')
row('W9', 'the flags are not written', 'openPredicateWic',
    'qlfPutUInt32(mode, fd)\n    end\n    return nothing', 'qlfPutUInt32(UInt32(0), fd)\n    end\n    return nothing')
row('W10', 'the functor is written one arity too high', 'openPredicateWic',
    'def.arity))\n        qlfPutUInt32(mode, fd)', 'def.arity + 1))\n        qlfPutUInt32(mode, fd)')
row('W11', 'a definition with no module is not an error', 'openPredicateWic',
    'def.module_ == 0 && error("openPredicateWic', 'false && error("openPredicateWic')
# ── writeWicHeader ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('H1', 'the header carries the magic of a .qlf file', 'writeWicHeader',
    'putMagic(saveMagic, fd)', 'putMagic(qlfMagic, fd)')
row('H2', 'the header carries the next save version', 'writeWicHeader',
    'qlfPutInt64(Int64(PL_QLF_VERSION), fd)\n    qlfPutInt64(Int64(VM_SIGNATURE), fd)\n    if home', 'qlfPutInt64(Int64(PL_QLF_VERSION) + 1, fd)\n    qlfPutInt64(Int64(VM_SIGNATURE), fd)\n    if home')
row('H3', 'the header carries another VM signature', 'writeWicHeader',
    'qlfPutInt64(Int64(VM_SIGNATURE), fd)\n    if home', 'qlfPutInt64(Int64(VM_SIGNATURE) + 1, fd)\n    if home')
row('H4', 'a home is written as no home and the reverse', 'writeWicHeader',
    'if home !== nothing\n        qlfPutString(home, STR_NOLEN, fd)', 'if home === nothing\n        qlfPutString(home, STR_NOLEN, fd)')
row('H5', 'no home is written as another text', 'writeWicHeader',
    'qlfPutString("<no home>", STR_NOLEN, fd)', 'qlfPutString("<nohome>", STR_NOLEN, fd)')
row('H6', 'the home is written with a trailing slash', 'writeWicHeader',
    'qlfPutString(home, STR_NOLEN, fd)', 'qlfPutString(home * "/", STR_NOLEN, fd)')
row('H7', 'the XR administration is not started', 'writeWicHeader',
    'initXR(state)\n    return true', 'return true')
row('H8', 'writeWicHeader answers false', 'writeWicHeader',
    'initXR(state)\n    return true', 'initXR(state)\n    return false')
# ── qlfOpen ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('Q1', 'the state file is opened for reading', 'qlfOpen / qlfClose',
    '(out, _) = Sopen_file(name, "wb")', '(out, _) = Sopen_file(name, "rb")')
row('Q2', 'a stream that opened is a permission error', 'qlfOpen / qlfClose',
    'if out === nothing\n        PL_error(ld, "", 0, "", ERR_PERMISSION', 'if out !== nothing\n        PL_error(ld, "", 0, "", ERR_PERMISSION')
row('Q3', 'the state does not remember the file name', 'qlfOpen / qlfClose',
    'state.wicFile = name\n    state.mkWicFile = name', 'state.mkWicFile = name')
row('Q4', 'the state does not remember the file under construction', 'qlfOpen / qlfClose',
    'state.mkWicFile = name\n    state.wicFd = out', 'state.wicFd = out')
row('Q5', 'the XR administration is not started', 'qlfOpen / qlfClose',
    'initXR(state)\n    initSourceMarks(state)', 'initSourceMarks(state)')
row('Q6', 'the source marks are not started', 'qlfOpen / qlfClose',
    'initSourceMarks(state)\n\n    putMagic(qlfMagic, out)', 'putMagic(qlfMagic, out)')
row('Q7', 'the file carries the magic of a state', 'qlfOpen / qlfClose',
    'putMagic(qlfMagic, out)', 'putMagic(saveMagic, out)')
row('Q8', 'the file carries the next save version', 'qlfOpen / qlfClose',
    'qlfPutInt64(Int64(PL_QLF_VERSION), out)', 'qlfPutInt64(Int64(PL_QLF_VERSION) + 1, out)')
row('Q9', 'the file carries another VM signature', 'qlfOpen / qlfClose',
    'qlfPutInt64(Int64(VM_SIGNATURE), out)', 'qlfPutInt64(Int64(VM_SIGNATURE) + 1, out)')
row('Q10', 'the file carries another absolute name', 'qlfOpen / qlfClose',
    'qlfPutString(absname, STR_NOLEN, out)', 'qlfPutString(absname * "x", STR_NOLEN, out)')
# ── qlfClose ───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('Z1', 'a state with a parent is closed', 'qlfOpen / qlfClose',
    'state.parent === nothing ||\n        error("qlfClose', 'true ||\n        error("qlfClose')
row('Z2', 'the open predicate is not closed', 'qlfOpen / qlfClose',
    'closePredicateWic(state)\n    writeSourceMarks(state)', 'writeSourceMarks(state)')
row('Z3', 'the source marks are not written', 'qlfOpen / qlfClose',
    'writeSourceMarks(state)\n    rc = Sclose', 'rc = Sclose')
row('Z4', 'a stream that closed is a failure', 'qlfOpen / qlfClose',
    'return rc == 0', 'return rc != 0')
row('Z5', 'the stream is kept in the state', 'qlfOpen / qlfClose',
    'state.wicFd = nothing\n    state.wicFile = nothing', 'state.wicFile = nothing')
row('Z6', 'the file name is kept in the state', 'qlfOpen / qlfClose',
    'state.wicFile = nothing\n    state.mkWicFile = nothing\n    destroyXR(state)', 'state.mkWicFile = nothing\n    destroyXR(state)')
row('Z7', 'the file under construction is kept in the state', 'qlfOpen / qlfClose',
    'state.mkWicFile = nothing\n    destroyXR(state)', 'destroyXR(state)')
row('Z8', 'the XR administration is kept', 'qlfOpen / qlfClose',
    'destroyXR(state)\n\n    ld.qlf_write_state = nothing', 'ld.qlf_write_state = nothing')
# ── qlfSaveSource ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('F1', 'no source mark is recorded', 'qlfSaveSource / part writers',
    "sourceMark(state)\n    Sputc(Int('F'), fd)", "Sputc(Int('F'), fd)")
row('F2', 'a source entry is not marked F', 'qlfSaveSource / part writers',
    "Sputc(Int('F'), fd)\n    qlfSaveFileName", "Sputc(Int('G'), fd)\n    qlfSaveFileName")
row('F3', 'the source name is not written', 'qlfSaveSource / part writers',
    'qlfSaveFileName(state, f.name)\n    qlfSaveFileHash', 'qlfSaveFileHash')
row('F4', 'the content hash is not written', 'qlfSaveSource / part writers',
    'qlfSaveFileHash(state, f.name)\n    qlfPutDouble(f.mtime, fd)', 'qlfPutDouble(f.mtime, fd)')
row('F5', 'the modification time is not written', 'qlfSaveSource / part writers',
    'qlfPutDouble(f.mtime, fd)\n    Sputc(src_file_status(f), fd)', 'Sputc(src_file_status(f), fd)')
row('F6', 'the status is always that of a user file', 'qlfSaveSource / part writers',
    'Sputc(src_file_status(f), fd)\n    state.currentSource = f', "Sputc(Int('u'), fd)\n    state.currentSource = f")
row('F7', 'the source is not made the current one', 'qlfSaveSource / part writers',
    'state.currentSource = f\n\n    return true', 'return true')
row('F8', 'qlfSaveSource answers false', 'qlfSaveSource / part writers',
    'state.currentSource = f\n\n    return true', 'state.currentSource = f\n\n    return false')
# ── qlfStartModule ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
row('M1', 'the open predicate is not closed by a module', 'qlfStartModule',
    "closePredicateWic(state)\n    Sputc(Int('Q'), fd)\n    Sputc(Int('M'), fd)", "Sputc(Int('Q'), fd)\n    Sputc(Int('M'), fd)")
row('M2', 'a module part is not marked Q', 'qlfStartModule',
    "Sputc(Int('Q'), fd)\n    Sputc(Int('M'), fd)", "Sputc(Int('R'), fd)\n    Sputc(Int('M'), fd)")
row('M3', 'a module is not marked M', 'qlfStartModule',
    "Sputc(Int('M'), fd)\n    saveXR(ld, state, _atom_word!(ld, m.atom))\n\n    f =", "Sputc(Int('N'), fd)\n    saveXR(ld, state, _atom_word!(ld, m.atom))\n\n    f =")
row('M4', 'a module has no file', 'qlfStartModule',
    'f = m.file == 0 ? nothing : indexToSourceFile(gd, m.file)', 'f = nothing')
row('M5', 'a module with a file is written as one with none', 'qlfStartModule',
    'f = m.file == 0 ? nothing : indexToSourceFile(gd, m.file)', 'f = m.file != 0 ? nothing : indexToSourceFile(gd, m.file)')
row('M6', 'the line of the module is not written', 'qlfStartModule',
    'qlfSaveSource(state, f)\n        qlfPutInt64(Int64(m.line_no), fd)', 'qlfSaveSource(state, f)')
row('M7', 'a module with no file is not marked -', 'qlfStartModule',
    "Sputc(Int('-'), fd)\n    end\n\n    Sputc(Int('C'), fd)", "Sputc(Int('+'), fd)\n    end\n\n    Sputc(Int('C'), fd)")
row('M8', 'the class is not marked C', 'qlfStartModule',
    "Sputc(Int('C'), fd)\n    saveXR(ld, state, _atom_word!(ld, m.class))", "Sputc(Int('D'), fd)\n    saveXR(ld, state, _atom_word!(ld, m.class))")
row('M9', 'the class written is the name', 'qlfStartModule',
    'saveXR(ld, state, _atom_word!(ld, m.class))', 'saveXR(ld, state, _atom_word!(ld, m.atom))')
row('M10', 'a super is not marked S', 'qlfStartModule',
    "for s in m.supers\n        Sputc(Int('S'), fd)", "for s in m.supers\n        Sputc(Int('T'), fd)")
row('M11', 'the super written is the module itself', 'qlfStartModule',
    'saveXR(ld, state, _atom_word!(ld, gd.modules[s].atom))', 'saveXR(ld, state, _atom_word!(ld, m.atom))')
row('M12', 'an export is not marked E', 'qlfStartModule',
    "Sputc(Int('E'), fd)", "Sputc(Int('F'), fd)")
row('M13', 'an export is written one arity too high', 'qlfStartModule',
    "def.arity))\n    end\n\n    Sputc(Int('X'), fd)", "def.arity + 1))\n    end\n\n    Sputc(Int('X'), fd)")
row('M14', 'the exports are written in reverse', 'qlfStartModule',
    'for key in m.public_order', 'for key in reverse(m.public_order)')
row('M15', 'a module part is not ended with X', 'qlfStartModule',
    "    end\n\n    Sputc(Int('X'), fd)", "    end\n\n    Sputc(Int('Y'), fd)")
# ── qlfStartSubModule / qlfStartFile / qlfEndPart ──────────────────────────────────────────────────────────────────────────────────────
row('B1', 'a sub-module does not close the open predicate', 'qlfStartSubModule',
    "closePredicateWic(state)\n    Sputc(Int('M'), fd)", "Sputc(Int('M'), fd)")
row('B2', 'a sub-module is not marked M', 'qlfStartSubModule',
    "Sputc(Int('M'), fd)\n    saveXR(ld, state, _atom_word!(ld, m.atom))\n\n    return true", "Sputc(Int('N'), fd)\n    saveXR(ld, state, _atom_word!(ld, m.atom))\n\n    return true")
row('B3', 'a sub-module does not write its name', 'qlfStartSubModule',
    "saveXR(ld, state, _atom_word!(ld, m.atom))\n\n    return true", "return true")
row('B4', 'a file part does not close the open predicate', 'qlfStartFile',
    "closePredicateWic(state)\n    Sputc(Int('Q'), fd)\n    qlfSaveSource", "Sputc(Int('Q'), fd)\n    qlfSaveSource")
row('B5', 'a file part is not marked Q', 'qlfStartFile',
    "Sputc(Int('Q'), fd)\n    qlfSaveSource(state, f)", "Sputc(Int('R'), fd)\n    qlfSaveSource(state, f)")
row('B6', 'a file part does not write its source', 'qlfStartFile',
    "Sputc(Int('Q'), fd)\n    qlfSaveSource(state, f)\n\n    return true", "Sputc(Int('Q'), fd)\n\n    return true")
row('B7', 'the end of a part does not close the open predicate', 'qlfEndPart',
    "closePredicateWic(state)\n    Sputc(Int('X'), fd)\n\n    return true", "Sputc(Int('X'), fd)\n\n    return true")
row('B8', 'the end of a part is not marked X', 'qlfEndPart',
    "closePredicateWic(state)\n    Sputc(Int('X'), fd)\n\n    return true", "closePredicateWic(state)\n    Sputc(Int('Y'), fd)\n\n    return true")
row('B9', 'the end of a part answers false', 'qlfEndPart',
    "closePredicateWic(state)\n    Sputc(Int('X'), fd)\n\n    return true", "closePredicateWic(state)\n    Sputc(Int('X'), fd)\n\n    return false")

bad = 0
for tag, d, k, old, new in rows:
    c = src.count(old)
    if c != 1:
        print("COUNT", tag, c)
        bad += 1
    if old == new:
        print("SAME", tag)
        bad += 1
ids = [t for t, *_ in rows]
assert len(set(ids)) == len(ids)
assert len(rows) <= 256
if bad:
    sys.exit(1)
out = []
for tag, d, k, old, new in rows:
    out.append("    dict(id=%r,\n         file=Q, targets=TARGETS,\n         old=%r,\n         new=%r),\n"
               % ('QLFB8-%s %s (KILL `%s`)' % (tag, d, k), old, new))
head = """# ORIGINAL: QLFB8's mutant list; no swipl-devel counterpart.
# tools/mutants/QLFB8.py: the mutation battery of the clause and file-open group of the save side of pl-qlf.c that QLFB8 ported in src/pl-qlf.jl:
# _pin_number, _kernel_pin_op, _qlf_literal_bigint, _qlf_put_string_operand, _qlf_save_operand!, _qlf_save_instruction!, saveWicClause, openPredicateWic,
# writeWicHeader, qlfOpen, qlfClose, qlfSaveSource, qlfStartModule, qlfStartSubModule, qlfStartFile, qlfEndPart. Run ONCE, in CI
# (.github/workflows/mutation.yml); a push to mutants/QLFB8 takes this list. A separate list from QLFB.py and QLFB7.py (a matrix is at most 256 jobs).
# Format: tools/mutate_drive.py's (as QLFB7.py): `id`, `file`, `old` (must occur EXACTLY once), `new`. Each id names the testset it KILLs.
# Verdicts: written by the battery, not yet run (no Julia was run by the coding agent; the `old` strings were counted once by a script at write time).
# Not written (see evidence/QLFB/state.md, QLFB8e): the CA1_MPQ operand and a true big integer (no value of the reference term type is one), the
# `num >= 0` and `n == nargs` guards of _qlf_save_instruction! and the owner/source swap of saveWicClause (no test row reaches them), and every row that
# would remove the position advance of the instruction loop (the loop would not end).
# TARGETS (audit D-0238): the new test file, and test_qlfb.jl, whose loadPredicate rows read the clause records the saver writes.
TARGETS = ["test/core_lang/test_qlfb_save2.jl", "test/core_lang/test_qlfb.jl"]
Q = "src/pl-qlf.jl"
MUTANTS = [
"""
open(M, 'w').write(head + ''.join(out) + ']\n')
print(len(rows), "rows written")
