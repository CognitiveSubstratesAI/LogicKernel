# ORIGINAL: REC2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/REC2.py - the mutation battery of REC2 (the pl-rec.c helpers of src/pl-rec.jl: addUintBuffer, addChars, addAtomValue,
# init_cycle, discard_record_data, rec_error, initRecords, cleanupRecords, readSizeInt, unregister_atom_rec, init_copy_vars,
# free_copy_vars, fetchFloat, fetchExtFloat, fetchChars, fetchAtom, fetchAtomW, skipAtom, skipSizeInt, skipLong), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as ZIP1.py): `id`, `file`, `old` (must
# occur EXACTLY once), `new`, optional `equivalent` and `targets`. UNTESTED, nothing compiled: verdicts are the battery's.
# Every `old` was checked to occur exactly once in src/pl-rec.jl at the wip/rec2 head (a text count, no Julia).
# Killed by the testsets of test/db/test_rec_helpers.jl (named in each id's KILL as the testset's function names).
# TARGETS (audit D-0238): the four files that exercise the mutated code. test_rec_helpers.jl calls the helpers directly; the other three
# reach addUintBuffer/addChars/addAtomValue (compileTermToHeap), fetchSizeInt/fetchAtom/fetchFloat/skip* (copyRecordToGlobal) and
# init_cycle/init_copy_vars/free_copy_vars end to end (test_record_swipl.jl, test_findall_swipl.jl, test_slot_indirects.jl).
# UNREACHABLE / EQUIVALENT notes:
#  - init_cycle (src/pl-rec.jl:291) has no behaviour: its only mutant (REC2-IC) alters the declared return type and dies as a TypeError.
#  - record_data (src/pl-rec.jl:345-351) is a struct: its behaviour is discard_record_data's (REC2-DR-*).
#  - readSizeInt's `d == -1` guard (src/pl-rec.jl:1294): REC2-RS-eof is EQUIVALENT: Sgetc keeps answering -1, (char)-1 = 0xff has the 8th bit
#    set, so the loop runs on until `n > 10` raises the same fastrw_size error with the same `nothing`.
#  - TEST GAP, not equivalent: REC2-RS-n10 (`n > 10` -> `n > 11`) SURVIVES the present rows: the 11-byte row of 0x81 hits the overflow test
#    (`r > typemax>>7`) first. A row of eleven 0x80 bytes (value stays 0) would kill it; the lane's next agent may add it (then drop this note).
T = [
    "test/db/test_rec_helpers.jl",
    "test/db/test_record_swipl.jl",
    "test/core_lang/test_findall_swipl.jl",
    "test/core_lang/test_slot_indirects.jl",
]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-rec.jl"
MUTANTS = [
    # --- addUintBuffer (and fetchSizeInt, its inverse) ---
    dict(id="REC2-AU1 addUintBuffer: a size below 128 takes the multi-byte branch (KILL addUintBuffer rows 0, 3, 127)", file=P, targets=T,
         old="if (val & ~UInt(0x7f)) == 0",
         new="if (val & ~UInt(0x7f)) != 0"),
    dict(id="REC2-AU2 addUintBuffer: the one byte of a small size has the 8th bit set (KILL addUintBuffer rows 0, 3, 127)", file=P, targets=T,
         old="push!(b, val % UInt8)\n    else",
         new="push!(b, (val % UInt8) | 0x80)\n    else"),
    dict(id="REC2-AU3 addUintBuffer: one group of 7 bits too few (KILL the typemax(UInt) row)", file=P, targets=T,
         old="zips = (sizeof(val) * 8 + 7 - 1) ÷ 7 - 1 ",
         new="zips = (sizeof(val) * 8 + 7 - 1) ÷ 7 - 2 "),
    dict(id="REC2-AU5 addUintBuffer: a zero group after the first is dropped (KILL rows 128, 16384)", file=P, targets=T,
         old="if d != 0 || !leading",
         new="if d != 0"),
    dict(id="REC2-AU6 addUintBuffer: the continuation bit is missing on the group before the last (KILL rows 128, 201, 16384)", file=P, targets=T,
         old="zips != 0 && (d |= 0x80)",
         new="zips != 1 && (d |= 0x80)"),
    dict(id="REC2-FS2 fetchSizeInt: stops at a byte with the 8th bit set (KILL rows 128, 201)", file=P, targets=T,
         old="(d & 0x80) == 0 && return r",
         new="(d & 0x80) != 0 && return r"),
    # --- addChars, addAtomValue ---
    dict(id="REC2-AC1 addChars: the text is one byte late (KILL addChars, fetchAtom testset)", file=P, targets=T,
         old="append!(info.code, view(data, 1:len))",
         new="append!(info.code, view(data, 2:(len + 1)))"),
    dict(id="REC2-AV1 addAtomValue: the count is one too large (KILL addAtomValue rows, narrow and wide)", file=P, targets=T,
         old="addSizeInt(info, a.length)",
         new="addSizeInt(info, a.length + 1)"),
    # --- init_cycle ---
    dict(id="REC2-IC init_cycle answers true, not nothing: the declared type refuses it (KILL init_cycle `=== nothing`; every compile)", file=P, targets=T,
         old="init_cycle(ld::PL_local_data)::Nothing = nothing",
         new="init_cycle(ld::PL_local_data)::Nothing = true"),
    # --- discard_record_data ---
    dict(id="REC2-DR1 discard_record_data: the header is emptied of a simple record, kept of the others (KILL record_data both rows)", file=P, targets=T,
         old="if !data.simple",
         new="if data.simple"),
    dict(id="REC2-DR2 discard_record_data: the code stays (KILL record_data `isempty(data.info.code)`)", file=P, targets=T,
         old="    empty!(data.info.code)",
         new="    nothing"),
    dict(id="REC2-DR3 discard_record_data: the header of a record with one stays (KILL record_data, simple = false)", file=P, targets=T,
         old="        empty!(data.hdr)",
         new="        nothing"),
    # --- rec_error ---
    dict(id="REC2-RE1 rec_error: every code but EFAST_SERIALIZE raises the permission error (KILL rec_error rows ENONE, 99)", file=P, targets=T,
         old="if info.error == EFAST_SERIALIZE",
         new="if info.error != EFAST_SERIALIZE"),
    dict(id="REC2-RE2 rec_error: the type of the culprit is blobs (KILL rec_error's formal)", file=P, targets=T,
         old="PL_permission_error(ld, \"fast_serialize\", \"blob\", t)",
         new="PL_permission_error(ld, \"fast_serialize\", \"blobs\", t)"),
    dict(id="REC2-RE4 rec_error: an unknown code answers false, no error (KILL rec_error `@test_throws ErrorException`)", file=P, targets=T,
         old="error(\"rec_error: error code $(info.error)\")",
         new="return false"),
    # --- initRecords, cleanupRecords ---
    dict(id="REC2-IR1 initRecords: the lists are kept (KILL initRecords `isempty(gd.record_lists)`)", file=P, targets=T,
         old="function initRecords(gd::PL_global_data)::Nothing\n    empty!(gd.record_lists)",
         new="function initRecords(gd::PL_global_data)::Nothing\n    nothing"),
    dict(id="REC2-CR1 cleanupRecords: the lists are kept (KILL cleanupRecords: a new list after the call)", file=P, targets=T,
         old="    empty!(gd.record_lists)                                     # destroyHTableWP(t)",
         new="    nothing                                                     # destroyHTableWP(t)"),
    # --- readSizeInt ---
    dict(id="REC2-RS-eof readSizeInt: the end of the stream is -2 (EQUIVALENT: the loop then ends in the n > 10 error, same answer)", file=P, targets=T,
         old="if d == -1\n            PL_syntax_error",
         new="if d == -2\n            PL_syntax_error",
         equivalent="src/pl-rec.jl:1294 - Sgetc answers -1 for ever, (char)-1 is 0xff (8th bit set), the loop reaches `n > 10` and raises the same fastrw_size error and returns nothing"),
    dict(id="REC2-RS-n10 readSizeInt: eleven bytes are still read (TEST GAP, expected survivor: see the header)", file=P, targets=T,
         old="if n > 10 || r > (typemax(UInt) >> 7)",
         new="if n > 11 || r > (typemax(UInt) >> 7)"),
    dict(id="REC2-RS2 readSizeInt: the largest size (10 bytes, r = typemax>>7 before the last) is refused (KILL readSizeInt typemax row)", file=P, targets=T,
         old="r > (typemax(UInt) >> 7)",
         new="r >= (typemax(UInt) >> 7)"),
    dict(id="REC2-RS5 readSizeInt: reads on after the last byte (KILL readSizeInt rows: the byte after stays in the stream)", file=P, targets=T,
         old="(d & 0x80) != 0 || break\n    end\n    return (n, r)",
         new="(d & 0x80) == 0 || break\n    end\n    return (n, r)"),
    # --- unregister_atom_rec ---
    dict(id="REC2-UA unregister_atom_rec: no call to PL_unregister_atom, so no refusal (KILL unregister_atom_rec `@test_throws NotPortedError`)", file=P, targets=T,
         old="PL_unregister_atom(ld, a)\n    return nothing",
         new="return nothing"),
    # --- init_copy_vars, free_copy_vars ---
    dict(id="REC2-CV1 init_copy_vars: at least one cell even for zero variables (KILL init_copy_vars `isempty(b.vars)`)", file=P, targets=T,
         old="resize!(info.vars, max(n, 0))",
         new="resize!(info.vars, max(n, 1))"),
    dict(id="REC2-CV2 init_copy_vars: the variables start as met (KILL init_copy_vars `b.vars == [0, 0, 0]`; copyRecordToGlobal)", file=P, targets=T,
         old="fill!(info.vars, 0)",
         new="fill!(info.vars, 1)"),
    dict(id="REC2-CV4 free_copy_vars: the table is kept (KILL free_copy_vars `isempty(b.vars)`)", file=P, targets=T,
         old="    empty!(info.vars)",
         new="    nothing"),
    # --- fetchFloat, fetchExtFloat, fetchChars ---
    dict(id="REC2-FF1 fetchFloat: the sign is flipped (KILL fetchFloat rows 1.5, -0.0, ...)", file=P, targets=T,
         old="return reinterpret(Float64, fetchWord(code, b))",
         new="return -reinterpret(Float64, fetchWord(code, b))"),
    dict(id="REC2-FE1 fetchExtFloat: the bytes land in the reverse order (KILL fetchExtFloat rows, 1.5)", file=P, targets=T,
         old="<< (8 * double_byte_order[i])",
         new="<< (8 * (7 - double_byte_order[i]))"),
    dict(id="REC2-FE4 double_byte_order is the big endian order (KILL `double_byte_order == (0, ..., 7)`, fetchExtFloat rows)", file=P, targets=T,
         old="const double_byte_order = (0, 1, 2, 3, 4, 5, 6, 7)",
         new="const double_byte_order = (7, 6, 5, 4, 3, 2, 1, 0)"),
    dict(id="REC2-FC1 fetchChars: the copy starts one byte late (KILL fetchChars `to == [10, 11, 12, 0, 0]`)", file=P, targets=T,
         old="copyto!(to, 1, code, b.data, len)",
         new="copyto!(to, 1, code, b.data + 1, len)"),
    # --- fetchAtom, fetchAtomW ---
    dict(id="REC2-FA1 fetchAtom: the text reaches one byte too far (KILL fetchAtom rows: a BoundsError)", file=P, targets=T,
         old="bytes = code[b.data:(b.data + len - 1)]",
         new="bytes = code[b.data:(b.data + len)]"),
    dict(id="REC2-FA4 fetchAtom: the interface symbol is not recorded (KILL fetchAtom `_atom_value(ld, w)`)", file=P, targets=T,
         old="return _fetched_atom!(ld, a, bytes)",
         new="return a"),
    dict(id="REC2-FW1 fetchAtomW: the count of code points is the byte count over 2 (KILL fetchAtomW `w == lookupUCSAtom(...)`)", file=P, targets=T,
         old="len ÷ sizeof(UInt32)",
         new="len ÷ sizeof(UInt16)"),
    dict(id="REC2-FW2 fetchAtomW: one code point too few is read (KILL fetchAtomW rows)", file=P, targets=T,
         old="code[b.data:(b.data + len - 1)]))\n    a = lookupUCSAtom",
         new="code[b.data:(b.data + len - 5)]))\n    a = lookupUCSAtom"),
    # --- skipAtom, skipSizeInt, skipLong ---
    dict(id="REC2-SA1 skipAtom: the position moves one byte too far (KILL skipAtom `b.data == 5`, 2)", file=P, targets=T,
         old="len = fetchSizeInt(code, b)\n    b.data += len\n",
         new="len = fetchSizeInt(code, b)\n    b.data += len + 1\n"),
    dict(id="REC2-SS1 skipSizeInt: the loop runs while the 8th bit is CLEAR (KILL skipSizeInt rows; a BoundsError)", file=P, targets=T,
         old="while (code[b.data] & 0x80) != 0",
         new="while (code[b.data] & 0x80) == 0"),
    dict(id="REC2-SL1 skipLong: the byte count's own byte is not skipped (KILL skipLong rows)", file=P, targets=T,
         old="b.data += Int(code[b.data]) + 1",
         new="b.data += Int(code[b.data])"),
    dict(id="REC2-SL2 skipLong: one byte too far (KILL skipLong rows: the 0x55 behind)", file=P, targets=T,
         old="b.data += Int(code[b.data]) + 1",
         new="b.data += Int(code[b.data]) + 2"),
]
