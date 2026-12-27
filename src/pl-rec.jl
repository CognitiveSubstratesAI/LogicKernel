# UPSTREAM: swipl-devel src/pl-rec.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-rec.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# RECORDED TERMS (pl-rec.c), exactly these (and, since R2 F1a, the C interface over them, pl-fli.c's
# `PL_record`, `PL_recorded`, `PL_erase` and `PL_duplicate_record`, src/pl-fli.jl): `compileTermToHeap` — a term taken off the stacks, so
# that it survives backtracking — and `copyRecordToGlobal` — the term put back, its variables
# fresh. Their first caller is findall/3 (src/pl-bag.jl): an answer is recorded, the goal is
# backtracked into, and the answers are put back when it has no more.
#
# AS UPSTREAM (L1f f1a). `compile_term_to_heap` writes the term's CELLS as a byte code — a variable
# as its number among the term's variables, an atom or a functor as its word, a small integer as its
# value, a compound met again (a cycle, or a subterm met twice) as `PL_REC_CYCLE` and the offset of
# its first copy — with `gsize`, the global cells the copy takes, and `nvars`. `copy_record` lays
# the code out in ONE block of `gsize` cells at `gTop`, so a compound met twice is one compound in
# the copy, as swipl's (`same_term/2`). The visited marks are upstream's: while the term is
# compiled a variable cell holds its number as a var-link word (`TAG_ATOM|STG_GLOBAL`) and a
# compound's functor cell the offset of its copy (a tagged integer), restored after (`restoreVars`,
# `unvisit`).
#
# DIVERGES, representation only. An INDIRECT — a value-table word: a float, a string, a big
# integer, a rational — is recorded as its VALUE, in the record's `values` (`PL_REC_VALUE`, an
# ORIGINAL opcode), where upstream copies its bytes; it is put back as a new value-table entry whose
# box is one cell of the block (upstream: the indirect's header, data and header words, all in
# `gsize`). A ROOT variable takes one cell of the block, counted in `gsize`: the copy's term
# reference names a fresh cell here, where upstream's term reference is the variable itself.
#
# THE ORDER OF THE FRESH VARIABLES is upstream's by construction: a compound's cells are laid out
# when it is met, and a variable lives in the lowest of the cells that hold it (`copy_record`'s
# "right direction"), so the standard order of two fresh variables is the order of those cells.
#
# Since R2's D1, `erase/1` and `instance/2` for a CLAUSE reference (`pl_erase1_va`, `pl_instance2_va` with
# `fixup_ssu`, below the copying: the clause blobs of src/pl-dbref.jl); since D2 the recorded database
# (`recorda/3`, `recordz/3`, `recorded/3`, `current_key/1`, `erase/1` and `instance/2` of a record, the keys
# and their lists). The rest of pl-rec.c is LEFT: `term_complexity`.
# (The atom references, `markAtomsRecord` and `scanAtomsRecord`, are below.) The external record, both sides, is RECB4's (below).
#
# REC2: the helpers of the byte code that stand alone are ported as upstream's — `addUintBuffer`, `addChars`, `addAtomValue`,
# `fetchFloat`, `fetchExtFloat`, `fetchAtom`, `fetchAtomW`, `fetchChars`, `skipAtom`, `readSizeInt` (`skipSizeInt` and `skipLong` are REC1's, below),
# `rec_error`, `record_data`/`discard_record_data`, `init_copy_vars`/`free_copy_vars`, `init_cycle`, `initRecords`,
# `cleanupRecords`, `unregister_atom_rec`. `copyRecordToGlobal` and `compileTermToHeap` call the ones they need; the rest have their
# callers in the external record (`PL_record_external`, `PL_recorded_external`, `fast_write`, `fast_read`: RECB4), and are tested directly.
#
# RECB: the rest of the functions that stand on those — `addUnalignedBuf`, `addFloat`, `addAtom`, `addFunctor` (the external form's
# `compile_info.external`), `fetchOpCode` (`copy_info.version_map`), `is_external`, `PL_erase_external`, `freeRecord`,
# `unallocRecordRef`, `unallocRecordList` and `free_recordlist_symbol` (`cleanupRecords` calls it). Tested in test/db/test_recb.jl.
# RECB4: the external record. The WRITE side: `compile_external_record` (`compile_term_to_heap` in `info.external` mode writes the
# `PL_TYPE_EXT_*` forms, with the strings and big numbers inline: the kernel's own records keep those in `values`),
# `PL_record_external`, `fast_write/2`, and (pl-gmp.jl) `addMPZToBuffer`, `addMPQToBuffer`, `loadMPZFromCharp`, `loadMPQFromCharp`.
# The READ side: `copy_record` reads the `PL_TYPE_EXT_*`, `PL_TYPE_INTEGER`, `PL_TYPE_FLOAT`, `PL_TYPE_STRING`, `PL_REC_MPZ`, `PL_REC_MPQ`
# and `PL_TYPE_DICT` opcodes (and the older record versions' opcodes through `fetchOpCode`), `PL_recorded_external`, `fast_read/2`
# and the read direction of `fast_term_serialized/2`.
#
# ATTRIBUTED VARIABLES (AV6, as upstream's `O_ATTVAR` cases): `PL_TYPE_ATTVAR` records an attributed
# variable as a numbered variable followed by its attribute list, so findall/3 and bagof/3 give back
# the attributes; `PL_REC_ALLOCVAR` first when the record is that variable alone. While the term is
# compiled the attvar cell holds the var-link word, and `restoreVars` puts its saved word back.

# PORT: pl-rec.c PL_TYPE_VARIABLE
# DIVERGES: the opcodes of what the kernel's cells hold; an indirect of the kernel's own record is `PL_REC_VALUE` (ORIGINAL),
# not `PL_TYPE_INTEGER`, `PL_REC_MPZ`, `PL_REC_MPQ`, `PL_TYPE_FLOAT` or `PL_TYPE_STRING` (the external form writes those).
# DIVERGES (TAG1, docs/tag1_design.md Q1(a), deferred): no `PL_TYPE_PTRINT` (21, pl-rec.c af9e2e7e:263, "pointer integer, not external").
# Upstream writes it for `isPtrInt(w) && !info->external` (:554) and reads it back as `consPtrInt(val)` (:1517-1519, skipped at :2094), so a
# copy through a record keeps a pointer integer a pointer integer. No kernel term is a pointer integer, so the opcode is not declared and
# `PL_TYPE_TAGGED_INTEGER` below covers every integer word. The record is built and read by the calling thread's `ld` and holds no stack
# cell after `compile_term_to_heap` returns: a second thread reads the record bytes, not a cell, and GC has nothing in it to move.
"Record opcode: a variable, its number following (pl-rec.c)."
const PL_TYPE_VARIABLE = 0x01
"Record opcode: an atom, its word following (pl-rec.c)."
const PL_TYPE_ATOM = 0x02
"Record opcode: a tagged integer, its value following (pl-rec.c)."
const PL_TYPE_TAGGED_INTEGER = 0x04
"Record opcode: a compound, its functor word following (pl-rec.c)."
const PL_TYPE_COMPOUND = 0x07
"Record opcode: a list cell (pl-rec.c)."
const PL_TYPE_CONS = 0x08
"Record opcode: `[]` (pl-rec.c)."
const PL_TYPE_NIL = 0x09
"Record opcode: a compound met before, the offset of its copy following (pl-rec.c)."
const PL_REC_CYCLE = 0x11
"Record opcode: an attributed variable, its number following, then its attribute list (pl-rec.c)."
const PL_TYPE_ATTVAR = 0x0f
"Record opcode: a global cell for a root attributed variable, the `PL_TYPE_ATTVAR` following (pl-rec.c)."
const PL_REC_ALLOCVAR = 0x10
# ORIGINAL: see the file header.
"Record opcode: an indirect, its index in the record's `values` following."
const PL_REC_VALUE = 0x40

# RECB: the opcodes of the external form (and of a float or the dict atom as upstream records them), written by `addFloat`,
# `addAtom` and `addFunctor`; the kernel's own records use `PL_REC_VALUE` for a float, and have no dict atom or external opcode.
# PORT: pl-rec.c PL_TYPE_FLOAT
"Record opcode: a double, its 8 bytes in memory order following (pl-rec.c)."
const PL_TYPE_FLOAT = 0x05
# PORT: pl-rec.c PL_TYPE_DICT
"Record opcode: the reserved atom `dict` (pl-rec.c)."
const PL_TYPE_DICT = 0x0a
# PORT: pl-rec.c PL_TYPE_EXT_ATOM
"Record opcode: an external text atom, its length and bytes following (pl-rec.c)."
const PL_TYPE_EXT_ATOM = 0x0b
# PORT: pl-rec.c PL_TYPE_EXT_WATOM
"Record opcode: an external wide text atom, its length in bytes and its UCS-4 code points following (pl-rec.c)."
const PL_TYPE_EXT_WATOM = 0x0c
# PORT: pl-rec.c PL_TYPE_EXT_COMPOUND
"Record opcode: an external compound, its arity and its name atom following (pl-rec.c)."
const PL_TYPE_EXT_COMPOUND = 0x0d
# PORT: pl-rec.c PL_TYPE_EXT_FLOAT
"Record opcode: an external double, its 8 bytes in `double_byte_order` following (pl-rec.c)."
const PL_TYPE_EXT_FLOAT = 0x0e
# PORT: pl-rec.c PL_TYPE_INTEGER
"Record opcode: a big integer that fits an int64, the 8 bytes of its value following (pl-rec.c)."
const PL_TYPE_INTEGER = 0x03
# PORT: pl-rec.c PL_TYPE_STRING
"Record opcode: a string, the byte count of its cell's text and the bytes following (pl-rec.c)."
const PL_TYPE_STRING = 0x06
# PORT: pl-rec.c PL_REC_MPZ
"Record opcode: a GMP integer, `addMPZToBuffer`'s form following (pl-rec.c)."
const PL_REC_MPZ = 0x12
# PORT: pl-rec.c PL_REC_MPQ
"Record opcode: a GMP rational, `addMPQToBuffer`'s form following (pl-rec.c)."
const PL_REC_MPQ = 0x13
# PORT: pl-rec.c PL_TYPE_EXT_COMPOUND_V2
"Record opcode: an external compound of version 2 records, its arity and name atom following (pl-rec.c)."
const PL_TYPE_EXT_COMPOUND_V2 = 0x14

# PORT: pl-rec.c ENONE
# DIVERGES: the two enumerators of upstream's `typedef enum { ENONE, EFAST_SERIALIZE } cerror` are two constants: a `@enum` here would need a
# manifest entry for no reader.
"The error `compile_term_to_heap` may leave in `compile_info.error`: none (pl-rec.c `ENONE`)."
const ENONE = 0
# PORT: pl-rec.c EFAST_SERIALIZE
"A blob that has no external form met while recording (pl-rec.c `EFAST_SERIALIZE`)."
const EFAST_SERIALIZE = 1

# PORT: pl-rec.c compile_info
# DIVERGES: `vars` holds the variable cells' positions; an attributed variable's is two entries, its
# saved word (`reinterpret`ed) under its NEGATED position (upstream: the word under `mkAttVarP(p)`, the
# pointer's low bit set); `values` the indirects (see the file
# header); `marks` is upstream's `LD->cycle.lstack` of `cycle_mark` (the functor cell's position and
# its word); `econtext` holds atom WORDS. `external` is upstream's (RECB): `addFloat`, `addAtom` and `addFunctor` write the external
# form (`compile_external_record` sets it). The six-argument constructor leaves `error` `ENONE`, `econtext` two zero
# words, `external` and `lock` false.
"The state of one `compile_term_to_heap` (pl-rec.c `compile_info`)."
mutable struct compile_info{T}
    const code::Vector{UInt8}               # code buffer
    const vars::Vector{Int}                 # variable cells (positions; an attvar's: word, -position)
    const values::Vector{T}                 # (the indirects, see the file header)
    const marks::Vector{Tuple{Int, word}}   # (LD->cycle.lstack: functor cell, its word)
    size::Int                               # size on global stack
    nvars::Int                              # # variables
    error::Int                              # cerror: `ENONE` or `EFAST_SERIALIZE`
    econtext::NTuple{2, word}               # atoms to give the error context (2 entries; a tuple: no array per record, D-0245's allocation pin)
    external::Bool                          # Allow for external storage
    lock::Bool                              # lock compiled atoms
end

# ORIGINAL: the constructor of a `compile_info` with no error (upstream's `memset`/`init` of the fields it uses).
function compile_info{T}(
    code::Vector{UInt8}, vars::Vector{Int}, values::Vector{T},
    marks::Vector{Tuple{Int, word}}, size::Int, nvars::Int
) where {T}
    return compile_info{T}(
        code, vars, values, marks, size, nvars, ENONE, (word(0), word(0)), false, false
    )
end

# PORT: pl-rec.c addOpCode
"Add opcode `code` (pl-rec.c)."
@inline addOpCode(info::compile_info, code::UInt8)::Nothing =
    (push!(info.code, code); nothing)

# PORT: pl-rec.c addUintBuffer
# DIVERGES: the buffer `b` is a `Vector{UInt8}` (upstream's `Buffer`, `addBuffer(b, c, uchar)` is `push!`); `val` is a `UInt` (`size_t`).
# 7 bits per byte, most significant first, every byte but the last with its 8th bit set.
"Add the size `val` to the buffer `b`: 7 bits per byte, most significant first (pl-rec.c)."
function addUintBuffer(b::Vector{UInt8}, val::UInt)::Nothing
    # upstream's `!(val & ~0x7f)` on a size_t; `~0x7f` of a bare literal is the UInt8 0x80 in Julia, so the mask is a UInt
    if (val & ~UInt(0x7f)) == 0
        push!(b, val % UInt8)
    else
        zips = (sizeof(val) * 8 + 7 - 1) ÷ 7 - 1           # ((sizeof(val))*8+7-1)/7 - 1
        leading = true
        while zips >= 0
            d = (val >> (zips * 7)) & 0x7f
            if d != 0 || !leading
                zips != 0 && (d |= 0x80)
                push!(b, d % UInt8)
                leading = false
            end
            zips -= 1
        end
    end
    return nothing
end

# PORT: pl-rec.c addSizeInt
"Add the size `val` (a variable number, an offset, an index) to the code (pl-rec.c)."
function addSizeInt(info::compile_info, val::Int)::Nothing
    addUintBuffer(info.code, val % UInt)                        # addUintBuffer((Buffer)&info->code, val)
    return nothing
end

# PORT: pl-rec.c addInt64
"Add the signed `v`: its byte count, then its bytes, most significant first (pl-rec.c)."
function addInt64(info::compile_info, v::Int64)::Nothing
    i = if v == 0
        1
    elseif v == typemin(Int64)                              # PLMININT
        8
    else
        (MSB64(v > 0 ? v : -v) + 9) ÷ 8
    end
    push!(info.code, i % UInt8)
    while (i -= 1) >= 0
        push!(info.code, (v >> (i * 8)) % UInt8)            # & 0xff
    end
    return nothing
end

# PORT: pl-rec.c addWord
# DIVERGES: the word's bytes least significant first (upstream: `memcpy`, the machine's order).
"Add the word `w` (an atom's, a functor's) to the code (pl-rec.c)."
function addWord(info::compile_info, w::word)::Nothing
    for i in 0:7
        push!(info.code, (w >> (8 * i)) % UInt8)
    end
    return nothing
end

# PORT: pl-rec.c addChars
# DIVERGES: `data` is a byte vector, its first `len` bytes are added (`addMultipleBuffer(&info->code, data, len, char)`).
"Add `len` bytes of `data` to the code, after their count (pl-rec.c)."
function addChars(info::compile_info, len::Int, data::AbstractVector{UInt8})::Nothing
    addSizeInt(info, len)
    append!(info.code, view(data, 1:len))
    return nothing
end

# PORT: pl-rec.c addAtomValue
# DIVERGES: the atom is the table's `atom` (src/pl-atom.jl), its text `a.name`'s first `a.length` bytes.
"Add the text of the atom `a` to the code, after its length (pl-rec.c)."
function addAtomValue(info::compile_info, a::atom)::Nothing
    addSizeInt(info, a.length)
    append!(info.code, view(a.name, 1:(a.length)))
    return nothing
end

# PORT: pl-rec.c addUnalignedBuf
# DIVERGES: the buffer `b` is a `Vector{UInt8}` and `ptr` a byte vector, its first `bytes` bytes are added (`memcpy` after `growBuffer`:
# `append!` grows the vector, no `outOfCore`).
"Add the first `bytes` bytes of `ptr` to the buffer `b` (pl-rec.c)."
function addUnalignedBuf(b::Vector{UInt8}, ptr::AbstractVector{UInt8}, bytes::Int)::Nothing
    append!(b, view(ptr, 1:bytes))
    return nothing
end

# PORT: pl-rec.c addFloat
# DIVERGES: `val` is the `Float64` (upstream: `void *` to the double); its bytes in memory order are the little endian ones (as `addWord`'s).
"Add the double `val` to the code: external, its bytes in `double_byte_order` after `PL_TYPE_EXT_FLOAT`, else `PL_TYPE_FLOAT` and its bytes (pl-rec.c)."
function addFloat(info::compile_info, val::Float64)::Nothing
    bits = reinterpret(UInt64, val)
    cl = UInt8[(bits >> (8 * i)) % UInt8 for i in 0:(sizeof(Float64) - 1)]  # unsigned char *cl = val
    if info.external
        addOpCode(info, PL_TYPE_EXT_FLOAT)
        for i in 1:sizeof(Float64)
            push!(info.code, cl[double_byte_order[i] + 1])          # cl[double_byte_order[i]]
        end
    else
        addOpCode(info, PL_TYPE_FLOAT)
        addUnalignedBuf(info.code, cl, sizeof(Float64))
    end
    return nothing
end

# PORT: pl-rec.c addAtom
# DIVERGES: the atom is its WORD; the atom table is the engine's (`atomValue` takes `GD->atoms` there); `isUCSAtom(ap)` is `ap.type === ucs_atom`
# (pl-fli.c); the context atom is `econtext[1]`.
"Add the atom `a` to the code; false, with `info.error` `EFAST_SERIALIZE` and the atom as context, for an external blob that is no text (pl-rec.c)."
function addAtom(ld::PL_local_data, info::compile_info, a::word)::Bool
    if a == ATOM_nil
        addOpCode(info, PL_TYPE_NIL)
    elseif a == ATOM_dict
        addOpCode(info, PL_TYPE_DICT)
    elseif info.external
        ap = atomValue(ld.atoms, a)
        if (ap.type.flags & PL_BLOB_TEXT) != 0                      # ison(ap->type, PL_BLOB_TEXT)
            addOpCode(info, ap.type === ucs_atom ? PL_TYPE_EXT_WATOM : PL_TYPE_EXT_ATOM)
            addAtomValue(info, ap)
        else
            info.error = EFAST_SERIALIZE
            info.econtext = (a, info.econtext[2])
            return false
        end
    else
        addOpCode(info, PL_TYPE_ATOM)
        addWord(info, a)
        info.lock && PL_register_atom(ld.atoms, a)                  # if ( info->lock ) PL_register_atom(a)
    end
    return true
end

# PORT: pl-rec.c addFunctor
# DIVERGES: the functor is its WORD; the functor table is the engine's (`valueFunctor` takes `GD->functors` there).
"Add the functor `f` to the code: a list cell is `PL_TYPE_CONS`; external, its arity and name atom; else its word (pl-rec.c)."
function addFunctor(ld::PL_local_data, info::compile_info, f::word)::Bool
    if f == FUNCTOR_dot2
        addOpCode(info, PL_TYPE_CONS)
    elseif info.external
        fd = valueFunctor(ld.functors, f)
        addOpCode(info, PL_TYPE_EXT_COMPOUND)
        addSizeInt(info, fd.arity)
        return addAtom(ld, info, fd.name)
    else
        addOpCode(info, PL_TYPE_COMPOUND)
        addWord(info, f)
    end
    return true
end

# ORIGINAL: `_string_cell_bytes` is the text of a string cell as upstream's `globalString` and
# `globalWString` lay it (the marker byte included): `'B'` and the ISO Latin-1 bytes when every code
# point is at most 0xff; else `'W'`, three zero bytes and the code points, 4 bytes each, little endian.
"The bytes of the string cell holding `s`, its marker byte first (pl-alloc.c `globalString`, `globalWString`)."
function _string_cell_bytes(s::String)::Vector{UInt8}
    cps = UInt32[UInt32(c) for c in s]
    if all(cp -> cp <= 0xff, cps)
        data = UInt8[0x42]                                  # 'B'
        append!(data, (cp % UInt8 for cp in cps))
    else
        data = UInt8[0x57, 0x00, 0x00, 0x00]                # 'W' and its padding
        for cp in cps
            for i in 0:3
                push!(data, (cp >> (8 * i)) % UInt8)
            end
        end
    end
    return data
end

# ORIGINAL: `_add_external_value` is the part of upstream's `TAG_INTEGER`, `TAG_STRING` and `TAG_FLOAT` cases
# that writes the opcode and the bytes; a value of no SWI type is upstream's `assert(0)`, an `error`.
# An integer past the tagged range is `PL_REC_MPZ`, as swipl's own bytes show (measured 2026-12-12 at 10.1.20: 2^56 and up, down
# to -2^56-1, and `typemax(Int64)`, all `18`; the edge is 2^55 and -2^55-1 with the 8 mask bits of af9e2e7e): upstream's `get_rational` answers `V_MPZ` for it, so `PL_TYPE_INTEGER`
# (`V_INTEGER`) is never written here.
"Write the indirect value `v` of an external record inline: float, int64, big integer, rational or string (pl-rec.c)."
function _add_external_value(info::compile_info{T}, v::T)::Nothing where {T}
    kind = number_kind(v)
    if kind === NUM_FLOAT
        addFloat(info, float_value(v))
    elseif kind === NUM_INTEGER
        if integer_is_int64(v) && PLMINTAGGEDINT <= int64_value(v) <= PLMAXTAGGEDINT
            addOpCode(info, PL_TYPE_TAGGED_INTEGER)         # (a tagged integer held as a value)
            addInt64(info, int64_value(v))
        else
            addOpCode(info, PL_REC_MPZ)
            addMPZToBuffer(info.code, bigint_value(v))
        end
    elseif kind === NUM_RATIONAL
        addOpCode(info, PL_REC_MPQ)
        addMPQToBuffer(info.code, rational_value(v))
    elseif kind === NUM_STRING
        addOpCode(info, PL_TYPE_STRING)
        data = _string_cell_bytes(string_value(v))
        addChars(info, length(data), data)
    else
        error("compile_term_to_heap: no external form for $(repr(v))")    # assert(0)
    end
    return nothing
end

# PORT: pl-rec.c compile_term_to_heap
# DIVERGES: on locations (`ld.walk_agenda`, dereferenced here); the cases of the kernel's words (see
# the file header); false only for an external record's blob that has no text (`addAtom`). An external
# record holds an indirect INLINE (`_add_external_value`: its opcode and bytes, as upstream's) where the
# kernel's own record holds its index in `values`; `info.size` counts ONE cell per indirect either way
# (upstream: the indirect's words plus two), so an external record's `gsize` is this kernel's and the
# record is read back by this port only. An attributed variable's `goto again` on its attribute list
# is the inner loop. The root may be an unbound variable in a slot (S13LV3): it is the whole term, met once, so neither its number
# nor its `info.vars` entry is needed (a negative entry is an attributed variable's).
"Compile the term of agenda `a` into `info` (pl-rec.c `compile_term_to_heap`)."
function compile_term_to_heap(
    ld::PL_local_data{T}, a::cell_agenda, info::compile_info{T}
)::Bool where {T}
    while true
        p = nextCellAgendaNoDeRef!(a)
        p == 0 && return true
        if p < 0                                            # the root: a slot
            w = ld.slots[-p]
            w == SLOT_VALUE && (w = _side_word(-p))         # a side value (f3-1): an indirect
        else
            w = ld.gstack[p]
        end
        while isRef(w)                                      # deRef(p)
            if storage(w) == STG_LOCAL                      # the root's reference to a slot (S13LVFOL)
                p = -unRef(w)
                w = ld.slots[-p]
                w == SLOT_VALUE && (w = _side_word(-p))
            else
                p = unRef(w)
                w = ld.gstack[p]
            end
        end
        while isAttVar(w)                                   # TAG_ATTVAR (a global cell: p > 0)
            n = info.nvars
            info.nvars += 1
            ap = valPtr(w)                                  # Word ap = valPAttVar(w)
            if isempty(info.code)                           # isEmptyBuffer(&info->code)
                addOpCode(info, PL_REC_ALLOCVAR)            # only an attributed var
                info.size += 1
            end
            push!(info.vars, reinterpret(Int, w))           # addBuffer(&info->vars, *p, word): save value
            ld.gstack[p] = consPtr(n, TAG_ATOM | STG_GLOBAL)   # *p = consPtr(n, TAG_ATOM|STG_GLOBAL)
            push!(info.vars, -p)                            # addBuffer(&info->vars, mkAttVarP(p), Word)
            addOpCode(info, PL_TYPE_ATTVAR)
            addSizeInt(info, n)
            info.size += 3
            p = ap                                          # p = ap; deRef(p); goto again
            w = ld.gstack[p]
            while isRef(w)
                p = unRef(w)
                w = ld.gstack[p]
            end
        end
        if isVar(w)                                         # TAG_VAR
            n = info.nvars
            info.nvars += 1
            if p > 0                                        # a slot is the root alone (S13LV3)
                ld.gstack[p] = consPtr(n, TAG_ATOM | STG_GLOBAL)   # *p = consPtr(n, TAG_ATOM|STG_GLOBAL)
                push!(info.vars, p)
            end
            addOpCode(info, PL_TYPE_VARIABLE)
            addSizeInt(info, n)
        elseif isFunctor(w)                                 # TAG_ATOM, STG_GLOBAL: a var-link
            addOpCode(info, PL_TYPE_VARIABLE)
            addSizeInt(info, Int(w >> LMASK_BITS))
        elseif isAtomW(w)                                   # TAG_ATOM: addAtom
            if info.external
                addAtom(ld, info, w) || return false        # a blob without text: `info.error`
            elseif w == ld.atom_nil_w
                addOpCode(info, PL_TYPE_NIL)
            else
                addOpCode(info, PL_TYPE_ATOM)
                addWord(info, w)
                info.lock && PL_register_atom(ld.atoms, w)  # if ( info->lock ) PL_register_atom(a)
            end
        elseif isTaggedIntW(w)                              # TAG_INTEGER, isTaggedInt
            addOpCode(info, PL_TYPE_TAGGED_INTEGER)
            addInt64(info, valInt(w))
        elseif _is_gcompound(w)                             # TAG_COMPOUND
            f = valPtr(w)
            fd = ld.gstack[f]
            if isTaggedIntW(fd)                             # isInteger(f->definition): met before
                addOpCode(info, PL_REC_CYCLE)
                addSizeInt(info, Int(valInt(fd)))
            else
                arity = arityFunctor(ld.functors, fd)
                push!(info.marks, (f, fd))                  # pushSegStack(&LD->cycle.lstack, mark)
                ld.gstack[f] = consUInt(UInt64(info.size))  # f->definition = consUInt(info->size)
                info.size += arity + 1
                if info.external
                    addFunctor(ld, info, fd) || return false
                elseif fd == ld.functor_dot2                # addFunctor
                    addOpCode(info, PL_TYPE_CONS)
                else
                    addOpCode(info, PL_TYPE_COMPOUND)
                    addWord(info, fd)
                end
                pushWorkCellAgenda!(a, arity, f + 1)
            end
        elseif _is_vword(w) || _is_side_word(w)             # an indirect (see the file header)
            v = _indirect_value(ld, w)
            info.size += 1                                  # (its box)
            if info.external
                _add_external_value(info, v)
            else
                push!(info.values, v)
                addOpCode(info, PL_REC_VALUE)
                addSizeInt(info, length(info.values))
            end
        else
            error("compile_term_to_heap: not a cell word: $(repr(w))")   # assert(0)
        end
    end
end

# PORT: pl-rec.c init_cycle
# DIVERGES: nothing to set. Upstream sets `LD->cycle.lstack.unit_size = sizeof(cycle_mark)`, the element size of a segstack; the
# marks are a `Vector{Tuple{Int, word}}` (`compile_info.marks`), which knows its element type.
"Prepare the stack of the marks `compile_term_to_heap` leaves on the compounds it visits (pl-rec.c): nothing to do."
init_cycle(ld::PL_local_data)::Nothing = nothing

# PORT: pl-rec.c unvisit
# DIVERGES: the marks are `info`'s (upstream: `LD->cycle.lstack`).
"Give every compound `compile_term_to_heap` visited its functor back (pl-rec.c)."
function unvisit(ld::PL_local_data, info::compile_info)::Nothing
    m = info.marks
    while !isempty(m)
        f, fd = pop!(m)
        ld.gstack[f] = fd                                   # mark.term->definition = mark.fdef
    end
    return nothing
end

# PORT: pl-rec.c restoreVars
# DIVERGES: an attributed variable's entry is its negated position over its saved word (see
# `compile_info`).
"Make every variable cell `compile_term_to_heap` numbered unbound again, every attributed variable's cell its word (pl-rec.c)."
function restoreVars(ld::PL_local_data, info::compile_info)::Nothing
    v = info.vars
    while !isempty(v)
        p = pop!(v)
        if p < 0                                            # if ( isAttVarP(*p) )
            ld.gstack[-p] = reinterpret(word, pop!(v))      # *addr = *(Word)p
        else
            ld.gstack[p] = word(0)                          # setVar(**p)
        end
    end
    return nothing
end

# PORT: pl-rec.c compileTermToHeap_ex as compileTermToHeap
# DIVERGES: the record is the code with `gsize`, `nvars`, `flags` and the indirects (see the file header). NOT
# PORTED: `allocate` and `ctx` (the caller's allocator). `R_EXTERNAL` is `compile_external_record`'s (upstream passes it
# to no call of this function), so `lock` reads `R_NOLOCK` alone.
"""
    compileTermToHeap(ld, t, flags) -> record

Record the term `t` references (pl-rec.c): a byte code that no longer needs the stacks, and that
undoing the bindings it was made under does not change. The record holds a reference on each of its atoms, which
`freeRecord` gives back, unless `flags` has `R_NOLOCK`.
"""
function compileTermToHeap(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::record{T} where {T}
    @assert (flags & R_EXTERNAL) == 0
    init_cycle(ld)
    info = compile_info{T}(UInt8[], Int[], T[], Tuple{Int, word}[], 0, 0)    # initBuffer
    info.lock = (flags & R_NOLOCK) == 0                     # !(info.external || (flags&R_NOLOCK))
    a = ld.walk_agenda
    initCellAgenda!(a, 1, -(t + 1))                         # initTermAgenda(&agenda, 1, valTermRef(t))
    rc = compile_term_to_heap(ld, a, info)
    clearCellAgenda!(a)
    restoreVars(ld, info)
    unvisit(ld, info)
    @assert rc                                              # (no external record: see above)
    info.code[1] == PL_TYPE_VARIABLE && (info.size += 1)    # (a root variable: its cell)
    return record{T}(info.size, info.nvars, flags, info.code, info.values)
end

# PORT: pl-rec.c record_data
# DIVERGES: `info` is the `compile_info`; `hdr` the header's bytes (`tmp_buffer`, a `Vector{UInt8}`). The record's header and its
# code are written by `compile_external_record` (RECB4).
"A record being made for the external form: whether it has no header, its compile state and its header (pl-rec.c `record_data`)."
mutable struct record_data{T}
    simple::Bool                        # no header
    const info::compile_info{T}
    const hdr::Vector{UInt8}
end

# PORT: pl-rec.c discard_record_data
# DIVERGES: `discardBuffer` empties the vector and gives its memory back (`sizehint!` 0); the memory is Julia's GC's.
"Discard the code buffer of `data` and, when it has a header, the header's (pl-rec.c)."
function discard_record_data(data::record_data)::Nothing
    empty!(data.info.code)                                      # discardBuffer(&data->info.code)
    sizehint!(data.info.code, 0)
    if !data.simple
        empty!(data.hdr)                                        # discardBuffer(&data->hdr)
        sizehint!(data.hdr, 0)
    end
    return nothing
end

# PORT: pl-rec.c rec_error
# DIVERGES: the error is `info`'s `error` as a constant; `econtext[0]` is `info.econtext[1]`, an atom WORD (`_atom_value` gives the
# atom the error names); upstream's `assert(0)` for a code it does not know is an `error`.
"Raise the error `info` holds (pl-rec.c): `permission_error(fast_serialize, blob, Atom)`; false."
function rec_error(ld::PL_local_data{T}, info::compile_info{T})::Bool where {T}
    if info.error == EFAST_SERIALIZE
        t = PL_new_term_ref(ld)
        return t != 0 &&
               PL_put_atom(ld, t, _atom_value(ld, info.econtext[1])) &&
               PL_permission_error(ld, "fast_serialize", "blob", t)
    end
    error("rec_error: error code $(info.error)")                # assert(0)
end

# ORIGINAL: a `record_data` with no code yet, the state `compile_external_record` starts from (upstream: a stack
# variable `record_data data`, filled by it).
"A fresh `record_data{T}`: not simple, empty code, variables and header."
function _new_record_data(::Type{T})::record_data{T} where {T}
    info = compile_info{T}(UInt8[], Int[], T[], Tuple{Int, word}[], 0, 0)
    return record_data{T}(false, info, UInt8[])
end

# PORT: pl-rec.c compile_external_record
# DIVERGES: `first` is `magic` (it would shadow Base); `data` is made by `_new_record_data` (upstream: `PL_record_external`'s local); `init_cycle` and
# the buffers' `initBuffer` are no-ops (the vectors exist). `info.size`, the global cells of the record, counts
# one cell per indirect (see `compile_term_to_heap`), so an external record with an indirect is read back by this port
# only. The root variable's cell that `compileTermToHeap` counts (`info.code[1] == PL_TYPE_VARIABLE`) is NOT counted: the bytes
# of a root variable are swipl's (`[98,2,0,1,1,0]`), and the reader (`PL_recorded_external`) takes the cell.
"Make the external record of the term `t` references in `data`; false when a blob without text stops it (pl-rec.c)."
function compile_external_record(
    ld::PL_local_data{T}, t::term_t, data::record_data{T}
)::Bool where {T}
    magic = REC_HDR
    init_cycle(ld)
    data.info.external = true
    v = PL_get_int64(ld, t)                                 # get_int64(*p, &v)
    if v !== nothing                                        # integer-only record
        magic |= (REC_INT | REC_GROUND)
        addOpCode(data.info, magic % UInt8)
        addInt64(data.info, v)
        data.simple = true
        return true
    end
    k, w, _ = _deref_loc(ld, -(t + 1))
    if k == DU_WORD && isAtomW(w)                           # atom-only record
        magic |= (REC_ATOM | REC_GROUND)
        addOpCode(data.info, magic % UInt8)
        addAtom(ld, data.info, w) || return false           # (no rec_error: as upstream)
        data.simple = true
        return true
    end
    data.simple = false                                     # the real stuff
    data.info.size = 0
    data.info.nvars = 0
    a = ld.walk_agenda
    initCellAgenda!(a, 1, -(t + 1))
    rc = compile_term_to_heap(ld, a, data.info)
    clearCellAgenda!(a)
    data.info.nvars == 0 && (magic |= REC_GROUND)
    restoreVars(ld, data.info)
    unvisit(ld, data.info)
    rc || return rec_error(ld, data.info)
    scode = length(data.info.code)
    hdr = data.hdr
    push!(hdr, magic % UInt8)                               # magic code
    addUintBuffer(hdr, scode % UInt)                        # code size
    addUintBuffer(hdr, data.info.size % UInt)               # size on stack
    data.info.nvars > 0 && addUintBuffer(hdr, data.info.nvars % UInt)   # Number of variables
    return true
end

# PORT: pl-rec.c PL_record_external
# DIVERGES: returns the record's bytes, or `nothing` where upstream returns NULL; the length is `length(rec)` (upstream: `*len`);
# `malloc` and `memcpy` are Julia's `copy`/`vcat`.
"The external form of the term `t` references, as bytes, or `nothing` when it has none (pl-rec.c)."
function PL_record_external(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    data = _new_record_data(T)
    compile_external_record(ld, t, data) || return nothing
    rec = data.simple ? copy(data.info.code) : vcat(data.hdr, data.info.code)
    discard_record_data(data)
    return rec
end

# PORT: pl-rec.c copy_info
# DIVERGES: `data` an index into the record's code; `vars` the variable cells' positions, 0 for not
# met yet; `version_map` (RECB) is upstream's, `nothing` for `NULL`, else indexed by the opcode PLUS ONE; `dicts` (the number of
# dicts `copy_record` found, upstream `uint dicts`) is the last field. NOT KEPT: `base` (the code's
# first byte is index 1), `avars`, `vars_buf` (no `avars`: no attributed variable's value is stored apart; the vector is
# the buffer). The four- and five-argument constructors leave `version_map` `nothing` (and `dicts` 0).
"The state of one `copy_record` (pl-rec.c `copy_info`)."
mutable struct copy_info
    data::Int                           # the next byte of the code
    const vars::Vector{Int}             # variable cells (0: not met)
    gbase::Int                          # base of term on global stack
    gstore::Int                         # current storage location
    version_map::Union{Nothing, NTuple{18, Int}}    # map of the opcodes of an older record version
    dicts::Int                          # number of dicts found
end

# ORIGINAL: the constructors of a `copy_info`: for the current record version (upstream: `b.version_map = NULL`), or for a
# version map; no dict met yet.
function copy_info(data::Int, vars::Vector{Int}, gbase::Int, gstore::Int)
    return copy_info(data, vars, gbase, gstore, nothing, 0)
end
function copy_info(
    data::Int, vars::Vector{Int}, gbase::Int, gstore::Int,
    version_map::Union{Nothing, NTuple{18, Int}}
)
    return copy_info(data, vars, gbase, gstore, version_map, 0)
end

# PORT: pl-rec.c init_copy_vars
# DIVERGES: `info.vars` is the vector the call sizes (no `vars_buf`, no `malloc`: no `MEMORY_OVERFLOW`); always true. 0 is "not met
# yet" (upstream: `NULL`).
"Make room for the `n` variables of a record in `info`, none met yet (pl-rec.c)."
function init_copy_vars(info::copy_info, n::Int)::Bool
    resize!(info.vars, max(n, 0))                               # info->vars = (n > 0 ? vars_buf or malloc : NULL)
    fill!(info.vars, 0)                                         # *p++ = NULL
    return true
end

# PORT: pl-rec.c free_copy_vars
# DIVERGES: the vector is Julia's GC's: it is emptied (upstream frees the `malloc`ed one, never `vars_buf`).
"Release the variables table of `info` (pl-rec.c)."
function free_copy_vars(info::copy_info)::Nothing
    empty!(info.vars)                                           # free(info->vars)
    return nothing
end

# PORT: pl-rec.c fetchSizeInt
"The size at the copy's position, advanced past it (pl-rec.c)."
function fetchSizeInt(code::Vector{UInt8}, b::copy_info)::Int
    r = 0
    while true
        d = code[b.data]
        b.data += 1
        r = (r << 7) | (d & 0x7f)
        (d & 0x80) == 0 && return r
    end
end

# PORT: pl-rec.c fetchInt64
"The signed integer at the copy's position, advanced past it (pl-rec.c)."
function fetchInt64(code::Vector{UInt8}, b::copy_info)::Int64
    val = UInt64(0)
    bytes = Int(code[b.data])
    b.data += 1
    sign = UInt64(1) << (bytes * 8 - 1)
    while (bytes -= 1) >= 0
        val = (val << 8) | code[b.data]
        b.data += 1
    end
    return reinterpret(Int64, (val ⊻ sign) - sign)
end

# PORT: pl-rec.c fetchWord
"The word at the copy's position, advanced past it (pl-rec.c; see `addWord`)."
function fetchWord(code::Vector{UInt8}, b::copy_info)::word
    w = word(0)
    for i in 0:7
        w |= word(code[b.data + i]) << (8 * i)
    end
    b.data += 8
    return w
end

# PORT: pl-rec.c fetchOpCode
# DIVERGES: the code is an argument; a `version_map` is indexed by the opcode PLUS ONE.
"The opcode at the copy's position, advanced past it, mapped by `b.version_map` if it has one (pl-rec.c)."
function fetchOpCode(code::Vector{UInt8}, b::copy_info)::Int
    tag = code[b.data]
    b.data += 1
    vm = b.version_map
    return vm === nothing ? Int(tag) : vm[Int(tag) + 1]
end

# ORIGINAL: upstream's atom is its word and nothing more; here a word that goes into a cell must have an interface symbol
# (`_atom_value`), which `_atom_word!` records when the atom comes from a term. An atom made from bytes has none: this gives it
# the symbol of its text (a code point per element of `chars`), unless it has one. The word is the answer, as it is.
"The atom word `w`, made from the code points `chars`, with its interface symbol recorded."
function _fetched_atom!(
    ld::PL_local_data{T}, w::word, chars::AbstractVector{<:Integer}
)::word where {T}
    i = indexAtom(w)
    if atomSymbol(ld.atom_symbols, i) === nothing
        v = _atom_from_text(T, String(Char[Char(c) for c in chars]))
        setAtomSymbol!(ld.atom_symbols, i, v)
    end
    return w
end

# PORT: pl-rec.c fetchAtom
# DIVERGES: the atom word is the answer (upstream writes `*a`); the table is `ld.atoms`; the atom's interface symbol is recorded
# (`_fetched_atom!`), so the word can go into a cell (`_atom_value`); a text with the character 0 is `_atom_from_text`'s refusal.
"The text atom of the bytes at the copy's position, advanced past them (pl-rec.c)."
function fetchAtom(ld::PL_local_data, code::Vector{UInt8}, b::copy_info)::word
    len = fetchSizeInt(code, b)
    bytes = code[b.data:(b.data + len - 1)]
    a = lookupAtom(ld.atoms, bytes, len, ld)
    b.data += len
    return _fetched_atom!(ld, a, bytes)
end

# PORT: pl-rec.c fetchAtomW
# DIVERGES: as `fetchAtom`; the code points are `UInt32`s (`pl_wchar_t` on Linux), read in the machine's byte order.
"The wide text atom of the code points at the copy's position, advanced past them (pl-rec.c)."
function fetchAtomW(ld::PL_local_data, code::Vector{UInt8}, b::copy_info)::word
    len = fetchSizeInt(code, b)
    chars = Vector{UInt32}(reinterpret(UInt32, code[b.data:(b.data + len - 1)]))
    a = lookupUCSAtom(ld.atoms, chars, len ÷ sizeof(UInt32), ld)
    b.data += len
    return _fetched_atom!(ld, a, chars)
end

# PORT: pl-rec.c double_byte_order
# DIVERGES: the little endian order only (upstream: `{ 7,6,5,4,3,2,1,0 }` with `WORDS_BIGENDIAN`), as `addWord`'s.
"Where byte `i` (counting from 1) of a stored double goes in the double's memory, from 0 (pl-rec.c)."
const double_byte_order = (0, 1, 2, 3, 4, 5, 6, 7)

# PORT: pl-rec.c fetchFloat
# DIVERGES: the float is the answer (upstream writes through `void *f`: the destination might not be double-aligned); the eight
# bytes are `fetchWord`'s, as `fetchBuf(b, f, double)` and `fetchBuf(b, &val, word)` are the same `memcpy` of 8 bytes.
"The float at the copy's position, advanced past it (pl-rec.c)."
function fetchFloat(code::Vector{UInt8}, b::copy_info)::Float64
    return reinterpret(Float64, fetchWord(code, b))
end

# PORT: pl-rec.c fetchExtFloat
# DIVERGES: the float is the answer (upstream writes the bytes through `unsigned char *dst`).
"The float of the external form at the copy's position, its bytes in `double_byte_order`, advanced past it (pl-rec.c)."
function fetchExtFloat(code::Vector{UInt8}, b::copy_info)::Float64
    bits = UInt64(0)
    for i in 1:length(double_byte_order)
        bits |= UInt64(code[b.data]) << (8 * double_byte_order[i])   # dst[double_byte_order[i]] = *b->data++
        b.data += 1
    end
    return reinterpret(Float64, bits)
end

# PORT: pl-rec.c fetchChars
# DIVERGES: `to` is a byte vector (upstream: a `Word` to the cells of a string), its first `len` bytes are written.
"Copy the `len` bytes at the copy's position into `to`, advanced past them (pl-rec.c)."
function fetchChars(
    code::Vector{UInt8}, b::copy_info, len::Int, to::AbstractVector{UInt8}
)::Nothing
    copyto!(to, 1, code, b.data, len)                           # fetchMultipleBuf(b, (char *)to, len, char)
    b.data += len
    return nothing
end

# PORT: pl-rec.c skipAtom
"Advance the copy's position past an atom's text (pl-rec.c)."
function skipAtom(code::Vector{UInt8}, b::copy_info)::Nothing
    len = fetchSizeInt(code, b)
    b.data += len
    return nothing
end

# ORIGINAL: `_vword!` with its box at position `p` of the block `copy_record` lays out (upstream lays
# an indirect at `gstore`), not at `gTop + 1`; the boxes stay in the order of their positions.
"The word of a new value-table entry holding `v`, boxed at global position `p`."
@inline function _vword_at!(ld::PL_local_data{T}, v::T, p::Int)::word where {T}
    push!(ld.vtable, v)
    push!(ld.vbox, p)
    push!(ld.vblob, _value_blob!(ld, v))
    w = consPtr(length(ld.vtable), TAG_COMPOUND | STG_RESERVED)
    ld.gstack[p] = w
    return w
end

# ORIGINAL: `*p = w` for `copy_record`, where location 0 is the root: the term reference's slot.
@inline function _rec_put!(ld::PL_local_data, slot::Int, p::Int, w::word)::Nothing
    if p == 0
        ld.slots[slot] = w
    else
        ld.gstack[p] = w
    end
    return nothing
end

# ORIGINAL: the laying of a value of the value table by `copy_record` (the `PL_REC_VALUE` case, and the inline numbers and
# strings of an external record): one box cell of the block at `b.gstore`, the value's word in the location `p` (0: the
# root, the slot's side).
@inline function _rec_value!(
    ld::PL_local_data{T}, slot::Int, p::Int, b::copy_info, v::T
)::Nothing where {T}
    box = b.gstore
    b.gstore += 1
    w = _vword_at!(ld, v, box)
    if p == 0
        _slot_link_loc!(ld, slot, (DU_VALUE, w, box))
    else
        ld.gstack[p] = w
    end
    return nothing
end

# ORIGINAL: an inline integer of an external record: a tagged integer is its word (the block keeps its box cell unused,
# see `PL_recorded_external`), any other the value of `_rec_value!`.
@inline function _rec_integer!(
    ld::PL_local_data{T}, slot::Int, p::Int, b::copy_info, v::T
)::Nothing where {T}
    tw = _tagged_int_word(T, v)
    if tw != 0
        _rec_put!(ld, slot, p, tw)
    else
        _rec_value!(ld, slot, p, b, v)
    end
    return nothing
end

# ORIGINAL: the string of the bytes of a string cell, marker first, as `_string_cell_bytes` lays them: `'B'` and ISO
# Latin-1 bytes, or `'W'`, three bytes of padding and 4-byte little endian code points (pl-alloc.c `globalString`,
# `globalWString`).
"The string of the cell bytes `data` of a string indirect (marker byte first)."
function _string_from_cell_bytes(data::Vector{UInt8})::String
    if data[1] == 0x57                                      # 'W'
        n = (length(data) - 4) ÷ 4
        chars = Char[]
        for i in 0:(n - 1)
            cp = UInt32(0)
            for j in 0:3
                cp |= UInt32(data[5 + 4 * i + j]) << (8 * j)
            end
            push!(chars, Char(cp))
        end
        return String(chars)
    end
    return String(Char[Char(c) for c in view(data, 2:length(data))])   # 'B'
end

# PORT: pl-rec.c variantRecords
# DIVERGES: the record is `record{T}` (the code vector and the indirect values): two records are variants when `gsize`, `nvars`
# and the code are equal and the indirects are equal pairwise in SWI's identity (`gnd_equal`; upstream compares the bytes after
# the header, the indirects among them). Used by the tries (TAB1 TR1).
"Whether the records `r1` and `r2` hold variant terms: a record's code numbers the variables by first occurrence (pl-rec.c)."
function variantRecords(r1::record{T}, r2::record{T})::Bool where {T}
    (r1.gsize == r2.gsize && r1.nvars == r2.nvars && r1.code == r2.code) || return false
    length(r1.values) == length(r2.values) || return false
    for i in eachindex(r1.values)
        gnd_equal(r1.values[i], r2.values[i]) || return false
    end
    return true
end

# PORT: pl-rec.c copy_record
# DIVERGES: location 0 is the root, slot `slot` (upstream's `valTermRef(copy)`): a root variable is a
# cell of the block, an indirect stored as `_slot_link_loc!` stores one; the agenda is
# `ld.walk_agenda`; the cells were laid out unbound by `allocGlobalCells!` (setVar). `goto
# right_recursion` (`PL_REC_ALLOCVAR`, `PL_TYPE_ATTVAR`) is `continue` with the new `p`. The opcodes
# of an older record version are mapped by `fetchOpCode`; nothing allocates fallibly (no `MEMORY_OVERFLOW`). The
# external opcodes (`PL_TYPE_EXT_*`, `PL_TYPE_INTEGER`, `PL_TYPE_FLOAT`, `PL_TYPE_STRING`, `PL_REC_MPZ`, `PL_REC_MPQ`,
# `PL_TYPE_DICT`) lay a value as the value table's entry (`_rec_value!`: ONE box cell, where upstream lays the indirect's
# header, words and header: an external record's `gsize` is the kernel's, see `compile_term_to_heap`); the atoms of the
# external form are made from their bytes (`fetchAtom`, `fetchAtomW`, which record the interface symbol).
"Lay record `r`'s code out from `b.gstore`, its root in slot `slot` (pl-rec.c `copy_record`)."
function copy_record(
    ld::PL_local_data{T}, slot::Int, r::record{T}, b::copy_info
)::Nothing where {T}
    a = ld.walk_agenda
    code = r.code
    p = 0
    is_compound = false
    while true
        tag = fetchOpCode(code, b)
        if tag == PL_TYPE_VARIABLE
            n = fetchSizeInt(code, b) + 1
            if p == 0                                       # (a root variable: its cell)
                c = b.gstore
                b.gstore += 1
                b.vars[n] = c
                ld.slots[slot] = makeRefG(c)
            elseif b.vars[n] != 0
                v = b.vars[n]
                if p > v                                    # ensure the reference is in the
                    ld.gstack[p] = makeRefG(v)              # right direction!
                else
                    ld.gstack[p] = ld.gstack[v]             # wrong way.  make sure b->vars[n]
                    ld.gstack[v] = makeRefG(p)              # stays at the real variable
                    b.vars[n] = p
                end
            else
                ld.gstack[p] = word(0)                      # setVar(*p)
                b.vars[n] = p
            end
        elseif tag == PL_REC_ALLOCVAR                       # (a root attributed variable)
            c = b.gstore
            ld.gstack[c] = word(0)                          # setVar(*b->gstore)
            _rec_put!(ld, slot, p, makeRefG(c))             # *p = makeRefG(b->gstore)
            p = c                                           # p = b->gstore++
            b.gstore += 1
            continue                                        # goto right_recursion
        elseif tag == PL_TYPE_ATTVAR
            n = fetchSizeInt(code, b) + 1
            g = b.gstore
            register_attvar(ld, g)                          # register_attvar(b->gstore)
            ld.gstack[g + 1] = consPtr(g + 2, TAG_ATTVAR | STG_GLOBAL)   # b->gstore[1] = consPtr(&b->gstore[2], …)
            _rec_put!(ld, slot, p, makeRefG(g + 1))         # *p = makeRefG(&b->gstore[1])
            b.vars[n] = p                                   # b->vars[n] = p
            p = g + 2                                       # p = &b->gstore[2]
            b.gstore += 3
            continue                                        # goto right_recursion
        elseif tag == PL_TYPE_NIL
            _rec_put!(ld, slot, p, ld.atom_nil_w)
        elseif tag == PL_TYPE_ATOM
            _rec_put!(ld, slot, p, fetchWord(code, b))
        elseif tag == PL_TYPE_TAGGED_INTEGER
            _rec_put!(ld, slot, p, consInt(fetchInt64(code, b)))
        elseif tag == PL_REC_VALUE                          # (see the file header)
            _rec_value!(ld, slot, p, b, r.values[fetchSizeInt(code, b)])
        elseif tag == PL_TYPE_DICT
            _rec_put!(ld, slot, p, _atom_word!(ld, mk_reserved_symbol(T, :dict)))   # *p = ATOM_dict
        elseif tag == PL_TYPE_EXT_ATOM
            name = fetchAtom(ld, code, b)
            _rec_put!(ld, slot, p, name)                    # *p = atom2word(a)
            PL_unregister_atom(ld.atoms, name, ld)          # PL_unregister_atom(a): fetchAtom's reference
        elseif tag == PL_TYPE_EXT_WATOM
            name = fetchAtomW(ld, code, b)
            _rec_put!(ld, slot, p, name)                    # *p = atom2word(a)
            PL_unregister_atom(ld.atoms, name, ld)          # PL_unregister_atom(a): fetchAtomW's reference
        elseif tag == PL_TYPE_INTEGER
            _rec_integer!(ld, slot, p, b, mk_gnd(T, fetchInt64(code, b)))
        elseif tag == PL_REC_MPZ
            rz = loadMPZFromCharp(code, b.data)::Tuple{BigInt, Int}
            b.data = rz[2]
            _rec_integer!(ld, slot, p, b, put_mpz(T, rz[1]))
        elseif tag == PL_REC_MPQ
            rq = loadMPQFromCharp(code, b.data)::Tuple{Rational{BigInt}, Int}
            b.data = rq[2]
            _rec_value!(ld, slot, p, b, _put_big(T, rq[1]))
        elseif tag == PL_TYPE_FLOAT || tag == PL_TYPE_EXT_FLOAT
            f = tag == PL_TYPE_FLOAT ? fetchFloat(code, b) : fetchExtFloat(code, b)
            isnan(f) && (f = PL_nan())
            _rec_value!(ld, slot, p, b, mk_gnd(T, f))
        elseif tag == PL_TYPE_STRING
            len = fetchSizeInt(code, b)
            data = Vector{UInt8}(undef, len)
            fetchChars(code, b, len, data)
            _rec_value!(ld, slot, p, b, mk_gnd(T, _string_from_cell_bytes(data)))
        elseif tag == PL_REC_CYCLE
            off = fetchSizeInt(code, b)
            _rec_put!(ld, slot, p, consPtr(b.gbase + off, TAG_COMPOUND | STG_GLOBAL))
        elseif tag == PL_TYPE_COMPOUND || tag == PL_TYPE_CONS ||
            tag == PL_TYPE_EXT_COMPOUND || tag == PL_TYPE_EXT_COMPOUND_V2
            if tag == PL_TYPE_CONS
                fdef = ld.functor_dot2
            elseif tag == PL_TYPE_COMPOUND
                fdef = fetchWord(code, b)
            elseif tag == PL_TYPE_EXT_COMPOUND
                arity = fetchSizeInt(code, b)
                opcode_atom = fetchOpCode(code, b)
                if opcode_atom == PL_TYPE_EXT_ATOM
                    name = fetchAtom(ld, code, b)
                elseif opcode_atom == PL_TYPE_EXT_WATOM
                    name = fetchAtomW(ld, code, b)
                elseif opcode_atom == PL_TYPE_NIL
                    name = ld.atom_nil_w
                elseif opcode_atom == PL_TYPE_DICT
                    b.dicts += 1
                    name = _atom_word!(ld, mk_reserved_symbol(T, :dict))
                else
                    error("copy_record: opcode $opcode_atom as a functor name")   # assert(0)
                end
                fdef = lookupFunctorDef(ld.functors, name, arity)
            else                                            # PL_TYPE_EXT_COMPOUND_V2
                arity = fetchSizeInt(code, b)
                fdef = lookupFunctorDef(ld.functors, fetchAtom(ld, code, b), arity)
            end
            arity = arityFunctor(ld.functors, fdef)
            c = b.gstore
            _rec_put!(ld, slot, p, consPtr(c, TAG_COMPOUND | STG_GLOBAL))
            ld.gstack[c] = fdef
            b.gstore += arity + 1
            if !is_compound
                is_compound = true
                initCellAgenda!(a, arity, c + 1)
            else
                pushWorkCellAgenda!(a, arity, c + 1)
            end
        else
            error("copy_record: opcode $tag")               # assert(0)
        end
        is_compound || break
        p = nextCellAgendaNoDeRef!(a)
        p == 0 && break
    end
    clearCellAgenda!(a)
    return nothing
end

# PORT: pl-rec.c copyRecordToGlobal
# DIVERGES: the block is `allocGlobalCells!`'s (it grows the stack on demand: `ensureGlobalSpace` is
# the limit's check, see src/pl-alloc.jl); `flags` goes to `ensureGlobalSpace` (G1-GC: the safe
# points of docs/g1gc_safe_points.md pass ALLOW_GC, the collector itself is left to G1-6).
"""
    copyRecordToGlobal(ld, copy, r, flags=0) -> Bool

Make term reference `copy` hold the term of record `r`, its variables fresh (pl-rec.c); false, the
overflow raised, when its cells do not fit.
"""
function copyRecordToGlobal(
    ld::PL_local_data{T}, copy::term_t, r::record{T}, flags::Int=0
)::Bool where {T}
    ensureGlobalSpace(ld, r.gsize, flags, :copyRecordToGlobal) || return false   # G1-GC safe point: copyRecordToGlobal (flags from the caller, as upstream)
    gbase = r.gsize > 0 ? allocGlobalCells!(ld, r.gsize) : ld.gTop + 1   # gTop += r->gsize
    b = copy_info(1, Int[], gbase, gbase)
    init_copy_vars(b, Int(r.nvars))
    copy_record(ld, copy + 1, r, b)
    free_copy_vars(b)
    @assert b.gstore == ld.gTop + 1                         # assert(b.gstore == gTop)
    return true
end

# ── the recorded database (pl-rec.c), since R2's D2 ──────────────────────────────────────────────
# The records of a key are a `RecordList` (src/pl-incl.jl), found by the key's WORD in `gd.record_lists`
# (upstream's `GD->recorded_db.record_lists`, a hash table) and enumerated in `gd.record_lists_order`.
# DIVERGES, representation only: the enumeration is by creation of the key's list, upstream's by the hash
# table (FLG H1; the rows compare sorted answers for an unbound key). The table is a `Dict`: its reads take L_RECORD too
# (upstream's lock-free `lookupHTableWP`), and `PL_record_az` holds it over the look-up, the add and the link;
# `cleanupRecords` calls `free_recordlist_symbol` for each list (`PL_cleanup`). A new list of an atom key takes a
# reference on it (`PL_register_atom`); no call gives it back, as upstream: a list stays in the table.

# PORT: pl-rec.c initRecords
# DIVERGES: the database is the argument and its tables are made with it (`const` fields): the call empties them, as a table made
# new is empty; no `free_symbol` hook (`free_recordlist_symbol` is `cleanupRecords`'s call, `destroyHTableWP` there).
"Start the recorded database empty (pl-rec.c): no key has a record list."
function initRecords(gd::PL_global_data)::Nothing
    empty!(gd.record_lists)                                     # GD->recorded_db.record_lists = newHTableWP(8)
    empty!(gd.record_lists_order)
    return nothing
end

# PORT: pl-rec.c cleanupRecords
# DIVERGES: the database is the argument; the tables are emptied, not destroyed (`const` fields); `destroyHTableWP` gives each list to
# its `free_symbol`, `free_recordlist_symbol`, which is called here, in the table's order.
"Drop every record list of the database (pl-rec.c): `PL_cleanup`'s part of the recorded database."
function cleanupRecords(gd::PL_global_data)::Nothing
    for (key, l) in gd.record_lists
        free_recordlist_symbol(gd, key, l)                          # t->free_symbol(name, value)
    end
    empty!(gd.record_lists)                                     # destroyHTableWP(t)
    empty!(gd.record_lists_order)
    return nothing
end

# PORT: pl-rec.c lookupRecordList
# DIVERGES: the database is the argument; a new list is appended to `gd.record_lists_order` too.
"The record list of `key` (a key word, `getKeyEx`), made if there is none; the caller holds L_RECORD (pl-rec.c)."
function lookupRecordList(gd::PL_global_data{T}, key::word)::RecordList{T} where {T}
    l = get(gd.record_lists, key, nothing)                      # lookupHTableWP(…, key)
    l !== nothing && return l
    isAtomW(key) && PL_register_atom(gd.atoms, key)             # if ( isAtom(key) ) PL_register_atom(key)
    l = RecordList{T}(nothing, nothing, key, UInt32(0), 0)      # memset(l, 0, …); l->key = key
    gd.record_lists[key] = l                                    # addNewHTableWP(…, key, l)
    registry_add!(gd.record_lists_order, l)                     # (read without a lock)
    return l
end

# PORT: pl-rec.c firstRecordRecordList
"The first record of `rl` that is not erased, or `nothing` (pl-rec.c)."
function firstRecordRecordList(rl::RecordList{T})::Union{Nothing, RecordRef{T}} where {T}
    record = rl.firstRecord
    while record !== nothing
        (record.flags & R_ERASED) == 0 && return record         # isoff(record->record, R_ERASED)
        record = record.next
    end
    return nothing
end

# PORT: pl-rec.c isCurrentRecordList
# DIVERGES: the database is the argument.
"The record list of `key` if there is one — with a record that is not erased when `must_be_non_empty` — or `nothing` (pl-rec.c)."
function isCurrentRecordList(
    gd::PL_global_data{T}, key::word, must_be_non_empty::Bool
)::Union{Nothing, RecordList{T}} where {T}
    # DIVERGES: the table is a `Dict`, so the look-up is under L_RECORD with the walk (upstream takes it for the walk only)
    taken = PL_LOCK_unheld(gd, L_RECORD)
    try
        rl = get(gd.record_lists, key, nothing)
        rl === nothing && return nothing
        if must_be_non_empty
            record = firstRecordRecordList(rl)                  # pl-rec.c:134-136
            return record !== nothing ? rl : nothing
        end
        return rl
    finally
        PL_UNLOCK_taken(gd, L_RECORD, taken)
    end
end

# PORT: pl-rec.c remove_record
"Unlink the record reference `r` from its list and free it (pl-rec.c)."
function remove_record(ld::PL_local_data{T}, r::RecordRef{T})::Nothing where {T}
    l = r.list
    prev = r.prev
    next = r.next
    if prev !== nothing
        prev.next = next                                        # r->prev->next = r->next
    else
        l.firstRecord = next
    end
    if next !== nothing
        next.prev = prev                                        # r->next->prev = r->prev
    else
        l.lastRecord = prev
    end
    freeRecordRef(ld, r)
    return nothing
end

# PORT: pl-rec.c cleanRecordList
"Remove the erased records of `rl` (pl-rec.c): no `recorded/3` runs over it any more."
function cleanRecordList(ld::PL_local_data{T}, rl::RecordList{T})::Nothing where {T}
    r = rl.firstRecord
    while r !== nothing
        next = r.next
        (r.flags & R_ERASED) != 0 && remove_record(ld, r)           # ison(r->record, R_ERASED)
        r = next
    end
    return nothing
end

# PORT: pl-rec.c freeRecord
# DIVERGES: a record is immutable and has no `references`: each holder `PL_duplicate_record` made has its own references on the
# atoms (src/pl-fli.jl), so each call gives one holder's back and the sum is upstream's. `PL_free` is Julia's GC. `db` is the local
# data, or the database where there is none: the owner of the atom and functor tables. Always true.
"Free the record `rec` (pl-rec.c): give back the references it holds on its atoms; the memory is Julia's GC's."
function freeRecord(ld::PL_local_data{T}, rec::record{T})::Bool where {T}
    if (rec.flags & (R_EXTERNAL | R_NOLOCK)) == 0           # isoff(record, (R_EXTERNAL|R_NOLOCK))
        scanAtomsRecord(ld, rec, a -> PL_unregister_atom(ld.atoms, a, ld))
    end
    return true
end
function freeRecord(gd::PL_global_data{T}, rec::record{T})::Bool where {T}
    if (rec.flags & (R_EXTERNAL | R_NOLOCK)) == 0           # isoff(record, (R_EXTERNAL|R_NOLOCK))
        scanAtomsRecord(gd, rec, a -> PL_unregister_atom(gd.atoms, a))
    end
    return true
end

# ORIGINAL: upstream's `references++` of an `R_DUPLICATE` record (`PL_duplicate_record`): one more holder's references.
"Take one more reference on every atom of `rec`, for a second holder; `freeRecord` gives them back."
function _register_record_atoms!(
    db::Union{PL_local_data{T}, PL_global_data{T}}, rec::record{T}
)::Nothing where {T}
    if (rec.flags & (R_EXTERNAL | R_NOLOCK)) == 0
        scanAtomsRecord(db, rec, a -> PL_register_atom(db.atoms, a))
    end
    return nothing
end

# PORT: pl-rec.c freeRecordRef
# DIVERGES: `freeHeap` is Julia's GC: the record is dropped (`r->record = NULL`, which
# upstream does when a blob still names the reference, `R_DBREF`); a reference no blob names is reached by
# nothing after its unlinking, so the two cases answer alike. `R_NOLOCK` is read from the reference's `flags` too, where
# `unallocRecordList` sets it.
"Free the record of `r` (pl-rec.c): a blob naming `r` answers an erased reference from now on."
function freeRecordRef(
    db::Union{PL_local_data{T}, PL_global_data{T}}, r::RecordRef{T}
)::Nothing where {T}
    rec = r.record
    if rec !== nothing && (r.flags & R_NOLOCK) == 0
        freeRecord(db, rec)                                     # freeRecord(r->record)
    end
    r.record = nothing                                          # r->record = NULL
    return nothing
end

# PORT: pl-rec.c unallocRecordList
# DIVERGES: `freeHeap(rl, sizeof(*rl))` is Julia's GC; `R_NOLOCK` is set on the reference's `flags` (`record` is
# immutable here). Its caller is `free_recordlist_symbol`, which `cleanupRecords` calls for each list.
"""
    unallocRecordList(gd, rl)

Free every record reference of `rl` (pl-rec.c), as when memory is cleaned for `PL_cleanup()`: each
reference gets `R_NOLOCK` first (no needless update of the atom references in `freeRecord`).
"""
function unallocRecordList(gd::PL_global_data{T}, rl::RecordList{T})::Nothing where {T}
    r = rl.firstRecord                                          # for(r = rl->firstRecord; r; r=n)
    while r !== nothing
        n = r.next                                              # n = r->next
        r.flags |= R_NOLOCK                                     # set(r->record, R_NOLOCK)
        freeRecordRef(gd, r)
        r = n
    end
    return nothing
end

# PORT: pl-rec.c free_recordlist_symbol
# DIVERGES: `name` (the table key) is the key word, unused as upstream; `cleanupRecords` calls it.
"The record table's `free_symbol` (pl-rec.c): free the list `l` of the key `name`."
function free_recordlist_symbol(
    gd::PL_global_data{T}, name::word, l::RecordList{T}
)::Nothing where {T}
    unallocRecordList(gd, l)
    return nothing
end

# PORT: pl-rec.c unallocRecordRef
# DIVERGES: `freeHeap(r, sizeof(*r))` is Julia's GC: nothing to free, the reference is the argument and stays
# as it is (a blob that named it is gone: `release_record`).
"Free the reference `r` of an erased record whose last blob is gone (pl-rec.c); Julia's GC does it."
function unallocRecordRef(r::RecordRef{T})::Nothing where {T}
    return nothing
end

# PORT: pl-rec.c skipSizeInt
"Skip the size at the copy's position (pl-rec.c)."
function skipSizeInt(code::Vector{UInt8}, b::copy_info)::Nothing
    while (code[b.data] & 0x80) != 0                            # while( b->data[0] & 0x80 )
        b.data += 1
    end
    b.data += 1
    return nothing
end

# PORT: pl-rec.c skipLong
"Skip the signed integer at the copy's position: its byte count, then its bytes (pl-rec.c)."
function skipLong(code::Vector{UInt8}, b::copy_info)::Nothing
    b.data += Int(code[b.data]) + 1                             # b->data += b->data[0] + 1
    return nothing
end

# PORT: pl-rec.c scanAtomsRecord
# DIVERGES: `func` is called with the atom's WORD (an atom here is its cell word); the record is
# the argument and the scan starts at its first byte. The kernel's `record` writes an indirect as `PL_REC_VALUE` (ORIGINAL,
# skipped: it holds no atom) and the dict atom as `PL_TYPE_ATOM`; the arms of the other opcodes are upstream's, for the code
# that `addAtom`, `addFloat` and `_add_external_value` write for an external record.
# `ld` is the local data, or the database where there is none. Its callers are `freeRecord` and `markAtomsRecord`.
"""
    scanAtomsRecord(ld, r, func)

Call `func(atom_word)` for every atom `r`'s code names, in the order of the code (pl-rec.c): a `[]` (`PL_TYPE_NIL`),
the atom `dict` (`PL_TYPE_DICT`) and an atom (`PL_TYPE_ATOM`); the scan ends when the opcodes of the one term are used up
(`work`).
"""
function scanAtomsRecord(
    ld::Union{PL_local_data{T}, PL_global_data{T}}, r::record{T}, func::F
)::Nothing where {T, F}
    code = r.code
    b = copy_info(1, Int[], 0, 0)                               # ci.base = ci.data = dataRecord(record)
    work = 0
    while true                                                  # do { … } while ( work-- )
        tag = code[b.data]                                      # fetchOpCode(b)
        b.data += 1
        if tag == PL_TYPE_VARIABLE || tag == PL_REC_CYCLE
            skipSizeInt(code, b)
        elseif tag == PL_REC_ALLOCVAR
            work += 1
        elseif tag == PL_TYPE_ATTVAR
            skipSizeInt(code, b)
            work += 1
        elseif tag == PL_TYPE_NIL
            func(ATOM_nil)                                      # (*func)(ATOM_nil)
        elseif tag == PL_TYPE_DICT
            func(ATOM_dict)                                     # (*func)(ATOM_dict)
        elseif tag == PL_TYPE_ATOM
            func(fetchWord(code, b))                            # (*func)(word2atom(fetchWord(b)))
        elseif tag == PL_TYPE_EXT_ATOM || tag == PL_TYPE_EXT_WATOM
            skipAtom(code, b)
        elseif tag == PL_TYPE_TAGGED_INTEGER || tag == PL_TYPE_INTEGER
            skipLong(code, b)
        elseif tag == PL_REC_MPZ
            b.data = skipMPZOnCharp(code, b.data)
        elseif tag == PL_REC_MPQ
            b.data = skipMPQOnCharp(code, b.data)
        elseif tag == PL_TYPE_FLOAT || tag == PL_TYPE_EXT_FLOAT
            b.data += sizeof(Float64)                           # skipBuf(b, double)
        elseif tag == PL_TYPE_STRING
            len = fetchSizeInt(code, b)
            b.data += len
        elseif tag == PL_REC_VALUE                              # (see the file header)
            skipSizeInt(code, b)
        elseif tag == PL_TYPE_COMPOUND
            fdef = fetchWord(code, b)
            work += arityFunctor(ld.functors, fdef)             # work += arityFunctor(fdef)
        elseif tag == PL_TYPE_EXT_COMPOUND
            arity = fetchSizeInt(code, b)
            skipAtom(code, b)
            work += arity
        elseif tag == PL_TYPE_CONS
            work += 2
        else
            error("scanAtomsRecord: opcode $tag")               # assert(0)
        end
        work == 0 && break                                      # while ( work-- )
        work -= 1
    end
    @assert b.data == length(code) + 1                          # assert(ci.data == addPointer(record, record->size))
    return nothing
end

# PORT: pl-rec.c markAtomsRecord
# DIVERGES: the first argument is the local data, or the database where there is none; the `assert(record->magic == REC_MAGIC)` has no
# field to read (`REC_MAGIC` is a debug build's, and the kernel's `record` keeps none) and the final `assert(ci.data == ...)` is
# `scanAtomsRecord`'s own. Upstream's callers: pl-bag.c:299 and :399 (the findall bag), pl-thread.c:5032 and :7944 (queued messages).
"Mark every atom the record `record` names for the atom GC (pl-rec.c): for the records whose atoms hold no reference (`R_NOLOCK`)."
function markAtomsRecord(
    ld::Union{PL_local_data{T}, PL_global_data{T}}, record::record{T}
)::Nothing where {T}
    atoms = ld.atoms
    markAtomsRecord(ld, record, a -> markAtom(atoms, a))
    return nothing
end

# (the second method of `markAtomsRecord`: the marking function is the argument `markAtom`, called with the atom's WORD)
"Call `markAtom(atom_word)` for every atom the record `record` names (pl-rec.c `markAtomsRecord`)."
function markAtomsRecord(
    ld::Union{PL_local_data{T}, PL_global_data{T}}, record::record{T}, markAtom::F
)::Nothing where {T, F}
    scanAtomsRecord(ld, record, markAtom)               # ci.version_map = NULL; scanAtomsRecord(&ci, markAtom)
    return nothing
end

# PORT: pl-rec.c unifyKey
# DIVERGES: the local data is the argument; an atom key as its atom (`_atom_value`) and a small integer by
# its value (`PL_unify_integer`), where upstream unifies the word (`PL_unify_atomic`); a functor key by its
# name and arity (`PL_unify_functor`).
"Unify `key` with the key word `val` (pl-rec.c): an atom, a small integer, or a functor's most general term."
function unifyKey(ld::PL_local_data{T}, key::term_t, val::word)::Bool where {T}
    if isAtomW(val)                                             # isAtom(val)
        return PL_unify_atomic(ld, key, _atom_value(ld, val))
    elseif isTaggedIntW(val)                                    # isTaggedInt(val)
        return PL_unify_integer(ld, key, Int(valInt(val)))
    else
        name = _atom_value(ld, nameFunctor(ld.functors, val))   # PL_unify_functor(key, (functor_t) val)
        return PL_unify_functor(ld, key, name, arityFunctor(ld.functors, val))
    end
end

# PORT: pl-rec.c getKeyEx
# DIVERGES: returns the key word, or `nothing` after the error, where upstream writes `*w` and returns a
# Bool; on the WORDS (`_deref_loc`): an atom's or a small integer's word, a compound's functor word.
"The key word of `key` (pl-rec.c): an atom, a small integer or a compound's functor; else `type_error(key, Key)` and `nothing`."
function getKeyEx(ld::PL_local_data{T}, key::term_t)::Union{Nothing, word} where {T}
    k, w, _ = _deref_loc(ld, -(key + 1))                        # Word k = valTermRef(key); deRef(k)
    if (k == DU_WORD && isAtomW(w)) || (k == DU_VALUE && isTaggedIntW(w))
        return w                                                # isAtom(*k) || isTaggedInt(*k)
    elseif k == DU_WORD && _is_gcompound(w)                     # isTerm(*k)
        return ld.gstack[valPtr(w)]                             # (word)functorTerm(*k)
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :key), key)
    return nothing
end

# PORT: pl-rec.c current_key as pl_current_key1_va
# (PRED_IMPL("current_key", 1, current_key, PL_FA_NONDETERMINISTIC))
# DIVERGES: the enumeration state is the next index in `gd.record_lists_order`, handed back as an integer
# (`PL_retry`, upstream: a `TableEnum`, `ForeignRedoPtr`), so a cut has nothing to free.
"`current_key(?Key)` (pl-rec.c): `Key` is a key with a record that is not erased."
function pl_current_key1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)
    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, A1)
            e = 1                                               # e = newTableEnumWP(…)
        else
            k = getKeyEx(ld, A1)
            (k !== nothing && isCurrentRecordList(gd, k, true) !== nothing) && return FTRUE
            return FFALSE
        end
    elseif ctl == FRG_REDO
        e = PL_foreign_context(PL__ctx)                         # e = CTX_PTR
    else                                                        # FRG_CUTTED: freeTableEnum(e)
        return FTRUE
    end

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        while e <= length(gd.record_lists_order)                # while(advanceTableEnum(e, NULL, &sv))
            rl = gd.record_lists_order[e]
            e += 1
            PL_LOCK(gd, L_RECORD)                               # pl-rec.c:2032
            record = try
                firstRecordRecordList(rl)
            finally
                PL_UNLOCK(gd, L_RECORD)                         # pl-rec.c:2034
            end
            if record !== nothing && unifyKey(ld, A1, rl.key)
                PL_close_foreign_frame(ld, fid)
                return PL_retry(e)                              # ForeignRedoPtr(e)
            end
            PL_rewind_foreign_frame(ld, fid)
        end
        PL_close_foreign_frame(ld, fid)
    end
    return FFALSE                                               # freeTableEnum(e)
end

# PORT: pl-rec.c record as record_term
# DIVERGES: named `record_term` (`record` is the type of a recorded term, pl-incl.h `struct record`); the
# local data is the argument; `ref` 0 is upstream's NULL (no reference wanted).
"`recorda`/`recordz`'s body (pl-rec.c `record`): record `term` under `key`, `ref` (unbound) its reference."
function record_term(
    ld::PL_local_data{T}, key::term_t, term::term_t, ref::term_t, az::Int
)::Bool where {T}
    k = getKeyEx(ld, key)
    k === nothing && return false
    if ref != 0 && !PL_is_variable(ld, ref)
        return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, ref)   # PL_uninstantiation_error(ref)
    end
    return PL_record_az(ld, k, term, ref, az)
end

# PORT: pl-rec.c PL_record_az
# DIVERGES: the local data is the argument; no `PL_no_memory` (Julia's allocator); on a failed `ref`
# unification nothing is freed (Julia's GC: upstream's `PL_erase(copy)`, `freeHeap`).
"Record `term` under the key word `k` at the front (`RECORDA`) or the end (`RECORDZ`) of its list (pl-rec.c)."
function PL_record_az(
    ld::PL_local_data{T}, k::word, term::term_t, ref::term_t, az::Int
)::Bool where {T}
    gd = _query_gd(ld)
    copy = compileTermToHeap(ld, term, UInt32(0))                          # compileTermToHeap(term, 0)
    r = RecordRef{T}(copy)                                      # r = allocHeapOrHalt(…); r->record = copy
    if ref != 0 && !PL_unify_recref(gd, ld, ref, r)
        return false
    end

    PL_LOCK(gd, L_RECORD)                                       # pl-rec.c:2087
    try
        l = lookupRecordList(gd, k)
        r.list = l

        first = l.firstRecord
        if first === nothing                                        # if ( !l->firstRecord )
            r.next = r.prev = nothing
            l.firstRecord = l.lastRecord = r
        elseif az == RECORDA
            r.prev = nothing
            r.next = first
            first.prev = r
            l.firstRecord = r
        else
            last = l.lastRecord::RecordRef{T}
            r.next = nothing
            r.prev = last
            last.next = r
            l.lastRecord = r
        end
    finally
        PL_UNLOCK(gd, L_RECORD)                                 # pl-rec.c:2106
    end
    return true
end

# PORT: pl-rec.c recorda as pl_recordava_va
# (PRED_IMPL("recorda", va, recorda, 0); PRED_SHARE for recorda/2 and recorda/3)
"`recorda(+Key, +Term)`, `recorda(+Key, +Term, -Ref)` (pl-rec.c): record `Term` first under `Key`."
function pl_recordava_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if record_term(ld, PL__t0, PL__t0 + 1, PL__ac == 3 ? PL__t0 + 2 : 0, RECORDA)
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-rec.c recordz as pl_recordzva_va
# (PRED_IMPL("recordz", va, recordz, 0); PRED_SHARE for recordz/2 and recordz/3)
"`recordz(+Key, +Term)`, `recordz(+Key, +Term, -Ref)` (pl-rec.c): record `Term` last under `Key`."
function pl_recordzva_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if record_term(ld, PL__t0, PL__t0 + 1, PL__ac == 3 ? PL__t0 + 2 : 0, RECORDZ)
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-rec.c save_state
# DIVERGES: the state is a pool record from the first call on (`recorded_state`), so saving it marks it and
# returns its index.
"Keep `recorded/3`'s state `k` for the redo (pl-rec.c): its pool index."
function save_state(ld::PL_local_data{T}, k::Int)::Int where {T}
    ld.recorded_states.states[k].saved = true                   # newstate->saved = true
    return k
end

# PORT: pl-rec.c free_state
# DIVERGES: the pool record is given back whether or not it was saved (see `save_state`); no `TableEnum`
# to free.
"Drop `recorded/3`'s state `k` (pl-rec.c): its list loses a reference and is cleaned at the last; the caller holds L_RECORD."
function free_state(ld::PL_local_data{T}, k::Int)::Nothing where {T}
    state = ld.recorded_states.states[k]
    r = state.r
    if r !== nothing
        rl = r.list
        rl.references -= 1
        (rl.references == 0 && (rl.flags & RL_DIRTY) != 0) && cleanRecordList(ld, rl)
    end
    state.r = nothing
    state.e = 0
    state.saved = false
    free_foreign_state!(ld.recorded_states, k)                  # freeForeignState(state, …)
    return nothing
end

# PORT: pl-rec.c advance_state
# DIVERGES: the local data is an argument (`cleanRecordList` gives atom references back through it).
"""
    advance_state(ld, state)

Set `state` to the next record that is not erased (pl-rec.c); leaving the list drops its reference and cleans it at
the last. The caller holds L_RECORD.
"""
function advance_state(
    ld::PL_local_data{T}, state::recorded_state{T}
)::Union{Nothing, RecordRef{T}} where {T}
    r = state.r::RecordRef{T}
    while true
        next = r.next
        if next === nothing                                     # if ( !r->next )
            rl = r.list
            rl.references -= 1
            (rl.references == 0 && (rl.flags & RL_DIRTY) != 0) && cleanRecordList(ld, rl)
            r = nothing
            break
        end
        r = next
        (r.flags & R_ERASED) != 0 || break                      # while ( r && ison(r->record, R_ERASED) )
    end
    state.r = r
    return r
end

# PORT: pl-rec.c recorded as pl_recordedva_va
# (PRED_IMPL("recorded", va, recorded, PL_FA_NONDETERMINISTIC); PRED_SHARE for recorded/2 and recorded/3)
# DIVERGES: the state is a pool record (`recorded_state`), allocated where upstream's `memset` clears the
# stack state; `goto next` (a new key's list found) re-enters the record loop through the outer one, as its
# condition holds; `goto error` leaves both loops (`err`). The
# local `record` is `rec` (`record` is the type of the recorded term). What follows the `switch` is `_recorded_answer`, called with
# L_RECORD held; each `PL_UNLOCK(L_RECORD)` of upstream's exits is the one `finally`, which a Julia error passes too. With a bound
# key the lock is taken before `isCurrentRecordList` (upstream: after it), so the list still has its record when the walk starts; a
# reference whose record is gone once the lock is held is an erased one: false.
"`recorded(?Key, ?Term)`, `recorded(?Key, ?Term, ?Ref)` (pl-rec.c): `Term` is recorded under `Key`, `Ref` its reference."
function pl_recordedva_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    key = PL__t0                                                # term_t key  = A1
    term = PL__t0 + 1                                           # term_t term = A2
    ref = PL__ac == 3 ? PL__t0 + 2 : 0                          # term_t ref  = (CTX_ARITY == 3 ? A3 : 0)

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        if ref != 0 && !PL_is_variable(ld, ref)                 # recorded(?,?,+)
            rec = PL_get_recref(gd, ld, ref)
            rec === nothing && return FFALSE
            PL_LOCK(gd, L_RECORD)                               # pl-rec.c:2211
            try
                heap = rec.record
                heap === nothing && return FFALSE
                if unifyKey(ld, key, rec.list.key)
                    copy = PL_new_term_ref(ld)
                    rc =
                        copyRecordToGlobal(ld, copy, heap, ALLOW_GC) &&   # G1-GC safe point: copyRecordToGlobal
                        PL_unify(ld, term, copy)
                else
                    rc = false
                end
                return rc ? FTRUE : FFALSE
            finally
                PL_UNLOCK(gd, L_RECORD)                         # pl-rec.c:2219
            end
        end

        if PL_is_variable(ld, key)
            k = alloc_foreign_state!(ld.recorded_states)        # memset(state, 0, sizeof(*state))
            state = ld.recorded_states.states[k]
            state.r = nothing
            state.saved = false
            state.e = 1                                         # state->e = newTableEnumWP(…)
            PL_LOCK(gd, L_RECORD)                               # pl-rec.c:2229
        else
            kw = getKeyEx(ld, key)
            kw === nothing && return FFALSE
            PL_LOCK(gd, L_RECORD)                               # pl-rec.c:2235
            rl = isCurrentRecordList(gd, kw, true)
            if rl === nothing
                PL_UNLOCK(gd, L_RECORD)
                return FFALSE
            end
            k = alloc_foreign_state!(ld.recorded_states)
            state = ld.recorded_states.states[k]
            state.e = 0
            state.saved = false
            rl.references += 1
            state.r = rl.firstRecord
            ((state.r::RecordRef{T}).flags & R_ERASED) != 0 && advance_state(ld, state)
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)                 # state = CTX_PTR
        PL_LOCK(gd, L_RECORD)                                   # pl-rec.c:2247
    else                                                        # FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)
        PL_LOCK(gd, L_RECORD)                                   # pl-rec.c:2252
        try
            free_state(ld, k)
        finally
            PL_UNLOCK(gd, L_RECORD)                             # pl-rec.c:2254
        end
        return FTRUE
    end

    try
        return _recorded_answer(ld, gd, k, key, term, ref)
    finally
        PL_UNLOCK(gd, L_RECORD)                                 # pl-rec.c:2293, 2319, 2323, 2336
    end
end

# ORIGINAL: the part of upstream's `recorded` below its `switch` (pl-rec.c:2261-2337), apart so that its caller holds the lock around it.
"The next answer of `recorded/2,3` from its state `k`, or its end (pl-rec.c `recorded`); the caller holds L_RECORD."
function _recorded_answer(
    ld::PL_local_data{T}, gd::PL_global_data{T}, k::Int, key::term_t, term::term_t,
    ref::term_t
)::foreign_t where {T}
    state = ld.recorded_states.states[k]
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        answered = false
        copy = 0
        err = false

        while !answered
            while state.r !== nothing                           # for( ; state->r; advance_state(state) )
                rec = state.r::RecordRef{T}                     # next: record = state->r

                copy == 0 && (copy = PL_new_term_ref(ld))
                if !copyRecordToGlobal(ld, copy, rec.record::record{T}, ALLOW_GC)   # G1-GC safe point: copyRecordToGlobal
                    err = true                                  # goto error
                    break
                end

                if PL_unify(ld, term, copy) &&
                    (ref == 0 || PL_unify_recref(gd, ld, ref, rec))
                    if state.e != 0 && !unifyKey(ld, key, rec.list.key)
                        err = true                              # goto error: stack overflow
                        break
                    end
                else
                    if PL_exception(ld, 0) != 0
                        err = true                              # goto error
                        break
                    end
                    PL_rewind_foreign_frame(ld, fid)
                    advance_state(ld, state)
                    continue
                end

                answered = true

                next = rec.next
                if next !== nothing
                    state.r = next
                    PL_close_foreign_frame(ld, fid)
                    return PL_retry_address(save_state(ld, k))  # ForeignRedoPtr(save_state(state))
                end
                advance_state(ld, state)
            end
            err && break

            if state.e != 0                                     # if ( state->e )
                found = false
                while state.e <= length(gd.record_lists_order)  # while(advanceTableEnum(state->e, NULL, &sv))
                    rl = gd.record_lists_order[state.e]
                    state.e += 1
                    r = firstRecordRecordList(rl)
                    if r !== nothing
                        rl.references += 1
                        state.r = r
                        answered && break
                        found = true                            # goto next: try next list
                        break
                    end
                end
                found && continue
            end

            if answered
                PL_close_foreign_frame(ld, fid)
                if state.e != 0
                    return PL_retry_address(save_state(ld, k))  # ForeignRedoPtr(save_state(state))
                else
                    free_state(ld, k)
                    return FTRUE
                end
            end

            break
        end

        PL_close_foreign_frame(ld, fid)                         # error:
    end

    free_state(ld, k)
    return FFALSE
end

# PORT: pl-rec.c erase as pl_erase1_va
# (PRED_IMPL("erase", 1, erase, 0))
# DIVERGES: the database is the running query's (`_query_gd`). The RECORD branch (since D2): the flags
# `R_ERASED` and `RL_DIRTY` of a list a `recorded/3` still runs over, else `remove_record`; the event hook
# (`callEventHook(PLEV_ERASED_RECORD, r)`, pl-rec.c:2468) is src/pl-event.jl's (EV1; true with no listener), called before L_RECORD is taken. A record that is
# gone once the lock is held was erased by another thread: false, as for any erased reference. A static predicate's clause is
# `permission_error(clause, erase, Ref)` with `erase/1` as the context's predicate (`PL_error("erase", 1, NULL, …)`: not
# `system:erase/1`, which the other errors of this predicate show); the answer for an erased clause is
# false, no error (`PL_get_dbref` returns NULL).
"`erase(+Ref)` (pl-rec.c): retract the clause `Ref` names; the predicate must be dynamic."
function pl_erase1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ref = PL__t0                                                # term_t ref = A1
    gd = _query_gd(ld)
    r = PL_get_dbref(gd, ld, ref)
    r === nothing && return FFALSE
    type, ptr = r
    if type == DB_REF_CLAUSE                                    # CLAUSE: the erase branch of a clause
        clause = ptr::Clause{T}
        def = clause.predicate
        if (def.flags & P_DYNAMIC) == 0
            PL_error(
                ld, "erase", 1, "", ERR_PERMISSION, mk_sym(T, :clause), mk_sym(T, :erase),
                ref
            )
            return FFALSE
        end
        return retractClauseDefinition!(gd, ld, def, clause, true) ? FTRUE : FFALSE
    else
        rref = ptr::RecordRef{T}
        rc = callEventHook(gd, ld, PLEV_ERASED_RECORD, rref)    # rc = callEventHook(PLEV_ERASED_RECORD, r)
        PL_LOCK(gd, L_RECORD)                                   # pl-rec.c:2469
        try
            rref.record === nothing && return FFALSE
            l = rref.list                                       # l = r->list
            if l.references != 0                                # a recorded has choicepoints
                rref.flags |= R_ERASED                          # set(r->record, R_ERASED)
                l.flags |= RL_DIRTY                             # set(l, RL_DIRTY)
            else
                remove_record(ld, rref)
            end
        finally
            PL_UNLOCK(gd, L_RECORD)                             # pl-rec.c:2477
        end
        return rc ? FTRUE : FFALSE
    end
end

# PORT: pl-rec.c fixup_ssu
# DIVERGES: `PL_unify_term(out, PL_FUNCTOR, FUNCTOR_ssu_commit2, PL_TERM, head, PL_TERM, body)` is
# `PL_cons_functor` into a new reference and `PL_unify`; the atom `!` is compared by `sym_key` with the
# compiler's `ATOM_cut`. The reference arithmetic (`--g`, `g > guard`: the goals before the cut sit in
# CONSECUTIVE term references) is upstream's, AS IS: swipl 10.1.19 drops the guard goal of
# `p ?=> g1, !, b` (one goal before the cut) and repeats goals when three or more precede the cut
# (rows n04, n06 pin its answers).
"Rewrite `p ?=> g1, g2, !, body` (`in`) to `p, g1, g2 => body` and unify it with `out`; a term with no cut is unified as it is (pl-rec.c)."
function fixup_ssu(ld::PL_local_data{T}, in::term_t, out::term_t)::Bool where {T}
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)
    body = PL_new_term_ref(ld)
    guard = PL_new_term_ref(ld)
    comma = _err_functor(ld, Symbol(","), 2)                    # FUNCTOR_comma2

    _PL_get_arg(ld, 1, in, head)
    _PL_get_arg(ld, 2, in, body)

    while PL_is_functor(ld, body, mk_sym(T, Symbol(",")), 2)    # PL_is_functor(body, FUNCTOR_comma2)
        g = PL_new_term_ref(ld)
        g == 0 && return false

        _PL_get_arg(ld, 1, body, g)
        _PL_get_arg(ld, 2, body, body)

        a = PL_get_atom(ld, g)
        if a !== nothing && sym_key(a) == gd.subclause_names.atom_cut   # a == ATOM_cut
            g -= 1
            PL_put_term(ld, guard, g) || return false           # PL_put_term(guard, --g)
            while (g -= 1) > guard                              # while(--g > guard)
                PL_cons_functor(ld, guard, comma, g, guard) || return false
                PL_cons_functor(ld, head, comma, head, guard) || return false
            end

            res = PL_new_term_ref(ld)
            PL_cons_functor(ld, res, clause_functor(ld, SSU_COMMIT_CLAUSE), head, body) ||
                return false
            return PL_unify(ld, out, res)
        end
    end

    return PL_unify(ld, in, out)
end

# PORT: pl-rec.c instance as pl_instance2_va
# (PRED_IMPL("instance", 2, instance, 0))
# DIVERGES: ONE predicate with its two branches, as upstream. The CLAUSE branch is upstream's, on the two
# sides `decompile!` gives (`_rule_term` builds the clause term upstream's `decompile` returns: `Neck(h, b)`,
# or for a fact the bare head, which this branch wraps as `(h :- true)`). The RECORD branch (since D2) copies
# the record to the global stack (`copyRecordToGlobal`) and unifies it with `Term`. A goal clause (`GOAL_CLAUSE`) and a clause not visible in the frame's generation fail.
"`instance(+Ref, -Term)` (pl-rec.c): `Term` is the clause (`Head :- Body`, `Head => Body`, a fact as `Head :- true`) a reference names."
function pl_instance2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ref, term = PL__t0, PL__t0 + 1                              # term_t ref = A1, term = A2
    gd = _query_gd(ld)
    r = PL_get_dbref(gd, ld, ref)
    r === nothing && return FFALSE                              # if ( !(ptr=PL_get_dbref(ref, &type)) )
    type, ptr = r
    if type != DB_REF_CLAUSE                                    # RECORD: the instance branch of a record
        rref = ptr::RecordRef{T}
        t = PL_new_term_ref(ld)
        if copyRecordToGlobal(ld, t, rref.record::record{T}, ALLOW_GC)    # copyRecordToGlobal(t, rref->record, ALLOW_GC)   # G1-GC safe point: copyRecordToGlobal
            return PL_unify(ld, term, t) ? FTRUE : FFALSE
        end
        return FFALSE
    end
    clause = ptr::Clause{T}
    generation = generationFrame(ld.frames[ld.environment_frame])

    if (clause.flags & GOAL_CLAUSE) != 0 || !visibleClause(ld, clause, generation)
        return FFALSE
    end

    h = PL_new_term_ref(ld)
    b = PL_new_term_ref(ld)
    if (clause.flags & UNIT_CLAUSE) != 0
        decompile!(ld, clause, h, b) || return FFALSE
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, mk_sym(T, Symbol("true")))           # PL_ATOM, ATOM_true
        res = PL_new_term_ref(ld)
        PL_cons_functor(ld, res, _err_functor(ld, Symbol(":-"), 2), h, t) || return FFALSE
        return PL_unify(ld, term, res) ? FTRUE : FFALSE         # PL_unify_term(term, PL_FUNCTOR, FUNCTOR_prove2, …)
    elseif (clause.flags & SSU_CHOICE_CLAUSE) != 0
        decompile!(ld, clause, h, b) || return FFALSE
        tmp = _rule_term(ld, clause, h, b)                      # decompile(clause, tmp, 0)
        return fixup_ssu(ld, tmp, term) ? FTRUE : FFALSE
    else
        decompile!(ld, clause, h, b) || return FFALSE
        return PL_unify(ld, term, _rule_term(ld, clause, h, b)) ? FTRUE : FFALSE   # decompile(clause, term, 0)
    end
end

# PORT: pl-rec.c readSizeInt
# DIVERGES: `to` is a byte vector of at least 11 bytes (the largest size int: upstream writes `*t++` to a `char *`) and the answer is
# `(t - to, sz)`, the number of bytes read and the size, where upstream returns `t` and writes `*sz`; `nothing` after the error. The
# syntax error is `PL_syntax_error(msg, NULL)`'s (src/pl-string.jl): its location stays unbound, where upstream's names the stream.
"Read a size int (see `addUintBuffer`) from `in` into `to`: `(bytes read, size)`, or a syntax error `fastrw_size` and `nothing` (pl-rec.c)."
function readSizeInt(
    ld::PL_local_data, in::IOSTREAM, to::Vector{UInt8}
)::Union{Nothing, Tuple{Int, UInt}}
    r = UInt(0)
    n = 0                                                       # t - to
    while true
        d = Sgetc(in)
        if d == -1
            PL_syntax_error(ld, "fastrw_size", nothing)
            return nothing
        end
        n += 1
        to[n] = d % UInt8                                       # *t++ = (char)d
        if n > 10 || r > (typemax(UInt) >> 7)
            PL_syntax_error(ld, "fastrw_size", nothing)
            return nothing
        end
        r = (r << 7) | UInt(d & 0x7f)
        (d & 0x80) != 0 || break
    end
    return (n, r)
end

# PORT: pl-rec.c unregister_atom_rec
# DIVERGES: compiled upstream only with `O_DEBUG_ATOMGC`. It is `PL_unregister_atom`; no code calls it.
"Give back the reference to the atom `a` a record held (pl-rec.c, `O_DEBUG_ATOMGC`)."
function unregister_atom_rec(ld::PL_local_data{T}, a::T)::Nothing where {T}
    PL_unregister_atom(ld, a)
    return nothing
end

# PORT: pl-rec.c REC_64
"External form's first byte: the word is 64 bits (pl-rec.c)."
const REC_64 = 0x02
# PORT: pl-rec.c REC_INT
"External form's first byte: the record is just an integer (pl-rec.c)."
const REC_INT = 0x04
# PORT: pl-rec.c REC_ATOM
"External form's first byte: the record is just an atom (pl-rec.c)."
const REC_ATOM = 0x08
# PORT: pl-rec.c REC_GROUND
"External form's first byte: the record is ground (pl-rec.c)."
const REC_GROUND = 0x10
# PORT: pl-rec.c REC_VSHIFT
"External form's first byte: the shift of the version (pl-rec.c)."
const REC_VSHIFT = 5
# PORT: pl-rec.c REC_HDR
# DIVERGES: `REC_SZ` is `REC_64` (a 64-bit word: the kernel's `word` is a `UInt64`).
"External form's first byte for this word size and record version, before the flags of the record (pl-rec.c)."
const REC_HDR = REC_64 | (PL_REC_VERSION << REC_VSHIFT)

# PORT: pl-rec.c REC_32
"External form's first byte: the word is 32 bits (pl-rec.c)."
const REC_32 = 0x01
# PORT: pl-rec.c REC_VMASK
"External form's first byte: the mask of the version (pl-rec.c)."
const REC_VMASK = 0xe0
# PORT: pl-rec.c REC_SZMASK
"External form's first byte: the mask of the word size (pl-rec.c)."
const REC_SZMASK = REC_32 | REC_64
# PORT: pl-rec.c REC_SZ
# DIVERGES: `REC_64` only (a 64-bit word: the kernel's `word` is a `UInt64`), as `REC_HDR`.
"External form's first byte: the word size of this kernel (pl-rec.c)."
const REC_SZ = REC_64

# PORT: pl-rec.c REC_COMPAT
"Whether the first byte `m` of an external record is of this version and word size (pl-rec.c)."
REC_COMPAT(m::Integer)::Bool = (m & (REC_VMASK | REC_SZMASK)) == REC_HDR

# PORT: pl-rec.c v2_map
# DIVERGES: indexed by the opcode PLUS ONE (a Julia tuple: a module-level table is frozen, test_lint_globals.jl), as `copy_info.version_map` is.
"The opcodes of the record version 2 as the current version's (pl-rec.c)."
const v2_map = (
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9,                           # variable..string
    11, 12, Int(PL_TYPE_EXT_COMPOUND_V2), 14, 15, 16, 17, 18
)::NTuple{18, Int}

# PORT: pl-rec.c v_maps
# DIVERGES: indexed by the version PLUS ONE; `nothing` for `NULL`; a tuple (frozen), as `v2_map`.
"The opcode map of each record version, 3 bits of version (pl-rec.c)."
const v_maps = convert(
    NTuple{8, Union{Nothing, NTuple{18, Int}}},
    (nothing, nothing, v2_map, nothing, nothing, nothing, nothing, nothing)
)

# PORT: pl-rec.c is_external
# DIVERGES: `code` a byte vector (upstream `rec`), indexed from 1 (upstream `info.base` is index 1); the bytes in `code` at least as far as the form's
# own size fields reach. Upstream's `assert(0)` for a first byte that is no header is an `error`. A `REC_ATOM` record whose opcode
# is none of the four falls into the compound's case, as in the C (no `break`).
"Whether the first `len` bytes of `code` are exactly one external record (pl-rec.c): its own size fields add up to `len`."
function is_external(code::Vector{UInt8}, len::Int)::Bool
    if len >= 2
        info = copy_info(1, Int[], 0, 0)
        m = Int(code[info.data])
        info.data += 1                                          # fetchBuf(&info, &m, uchar)
        fallthrough = false
        if m == (REC_HDR | REC_INT | REC_GROUND)
            bytes = Int(code[info.data])
            info.data += 1                                      # *info.data++
            return len == bytes + 2
        elseif m == (REC_HDR | REC_ATOM | REC_GROUND)
            op = Int(code[info.data])
            info.data += 1                                      # fetchBuf(&info, &op, uchar)
            if op == PL_TYPE_NIL || op == PL_TYPE_DICT
                return len == 2
            elseif op == PL_TYPE_EXT_WATOM || op == PL_TYPE_EXT_ATOM
                bytes = fetchSizeInt(code, info)
                return len == (info.data - 1) + bytes           # (info.data-info.base)+bytes
            end
            fallthrough = true                                  # no `break`: the next case
        end
        if fallthrough || m == (REC_HDR | REC_GROUND) || m == REC_HDR
            codes = fetchSizeInt(code, info)
            skipSizeInt(code, info)                             # global stack size
            (m & REC_GROUND) == 0 && skipSizeInt(code, info)    # # variables
            return len == (info.data - 1) + codes
        end
        error("is_external: not the first byte of an external record: $m")  # assert(0)
    end
    return false
end

# PORT: pl-rec.c PL_erase_external
# DIVERGES: `PL_free(rec)` is Julia's GC: the vector is left as it is. Always true.
"Release the external form `rec` made by `PL_record_external()` (pl-rec.c)."
function PL_erase_external(rec::Vector{UInt8})::Bool
    return true
end

# PORT: pl-rec.c PL_recorded_external
# DIVERGES: `rec` is the record's bytes, indexed from 1 (upstream: a `const char *`); `copy_record` lays the code of `rec`
# as a `record` with no values; the diagnostics `Sdprintf` writes for an incompatible word length or version are left out
# (the answer is false). The global cells are the record's `gsize` (see `compile_term_to_heap`: an external record of
# this kernel counts one cell per indirect, swipl's own more): a record made by swipl is read, its cells left over
# unbound (`b.gstore <= gTop`, where upstream asserts `==`). A ROOT variable takes one cell, which `gsize` of the
# record does not count (as the swipl's does not: the variable is the term reference there). The reference
# `fetchAtom` takes on an atom is given back once the atom is in the term.
"Make term reference `t` hold the term of the external record `rec`; false when its word size or version is not understood (pl-rec.c)."
function PL_recorded_external(
    ld::PL_local_data{T}, rec::Vector{UInt8}, t::term_t
)::Bool where {T}
    b = copy_info(1, Int[], 0, 0)
    m = Int(rec[b.data])
    b.data += 1                                             # fetchBuf(&b, &m, uchar)

    if !REC_COMPAT(m)
        (m & REC_SZMASK) != REC_SZ && return false          # incompatible word length
        save_version = (m & REC_VMASK) >> REC_VSHIFT
        b.version_map = v_maps[save_version + 1]
        b.version_map === nothing && return false           # incompatible version
    end

    if (m & (REC_INT | REC_ATOM)) != 0                      # primitive cases
        if (m & REC_INT) != 0
            return PL_put_int64(ld, t, fetchInt64(rec, b))
        end
        code = fetchOpCode(rec, b)
        if code == PL_TYPE_NIL
            return PL_put_nil(ld, t)
        elseif code == PL_TYPE_DICT
            return PL_put_atom(ld, t, mk_reserved_symbol(T, :dict))      # ATOM_dict
        elseif code == PL_TYPE_EXT_ATOM
            a = fetchAtom(ld, rec, b)
        elseif code == PL_TYPE_EXT_WATOM
            a = fetchAtomW(ld, rec, b)
        else
            error("PL_recorded_external: opcode $code of an atom record")   # assert(0)
        end
        rc = PL_put_atom(ld, t, _atom_value(ld, a))
        PL_unregister_atom(ld.atoms, a, ld)                 # PL_unregister_atom(a): fetchAtom's reference
        return rc
    end

    skipSizeInt(rec, b)                                     # code-size
    gsize = fetchSizeInt(rec, b)
    nvars = (m & REC_GROUND) == 0 ? fetchSizeInt(rec, b) : 0
    rec[b.data] == PL_TYPE_VARIABLE && (gsize += 1)         # (a root variable: its cell)
    ensureGlobalSpace(ld, gsize, 0, :PL_recorded_external) || return false   # G1-GC safe point: PL_recorded_external
    gbase = gsize > 0 ? allocGlobalCells!(ld, gsize) : ld.gTop + 1   # allocGlobal(gsize)
    b.gbase = gbase
    b.gstore = gbase
    b.dicts = 0
    init_copy_vars(b, nvars)
    copy_record(ld, t + 1, record{T}(gsize, nvars, R_EXTERNAL, rec, T[]), b)
    free_copy_vars(b)
    @assert b.gstore <= ld.gTop + 1                         # assert(b.gstore == gTop)
    b.dicts > 0 && resortDictsInTerm(ld, t)
    return true
end

# ORIGINAL: the bytes of a finished external record, `data.info.code` alone when it is simple, else the header and the code.
"The bytes of the external record in `data` (what `PL_record_external` and `fast_write` write)."
function _external_record_bytes(data::record_data)::Vector{UInt8}
    return data.simple ? data.info.code : vcat(data.hdr, data.info.code)
end

# PORT: pl-rec.c fast_term_serialized as pl_fast_term_serialized2_va
# (PRED_IMPL("fast_term_serialized", 2, fast_term_serialized, 0))
# DIVERGES: the string of the write direction (`A2` unbound) is made by `PL_unify_chars` of the record's bytes as ISO
# Latin-1 text, which is what upstream's `PL_unify_string_nchars` and its `'B'` + header + code string cell hold. The read
# direction (`A2` bound): `PL_get_nchars(A2, …, CVT_STRING|BUF_STACK|REP_ISO_LATIN_1|CVT_EXCEPTION)` is `PL_get_text` and
# `PL_canonicalise_text_ex`, then the refusal of a wide text (`representation_error(encoding)` for ISO Latin-1, as
# upstream's `PL_mb_text`); the bytes are a fresh vector (`txt.text`, of `txt.length` bytes).
"`fast_term_serialized(?Term, ?String)`: the external record of `Term` as a string, or the term of the record `String` holds (pl-rec.c)."
function pl_fast_term_serialized2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    if PL_is_variable(ld, A2)
        data = _new_record_data(T)
        compile_external_record(ld, A1, data) || return FFALSE
        bytes = _external_record_bytes(data)
        rc = PL_unify_chars(ld, A2, PL_STRING, length(bytes), bytes)
        discard_record_data(data)
        return rc ? FTRUE : FFALSE
    end
    txt = PL_get_text(ld, A2, CVT_STRING | CVT_EXCEPTION)
    txt === nothing && return FFALSE
    PL_canonicalise_text_ex(ld, txt) || return FFALSE
    txt.encoding === ENC_WCHAR &&
        return text_representation_error(ld, ENC_ISO_LATIN_1) ? FTRUE : FFALSE
    len = txt.length
    rec = txt.text[1:len]
    tmp = PL_new_term_ref(ld)
    return if (
        tmp != 0 && is_external(rec, len) && PL_recorded_external(ld, rec, tmp) &&
        PL_unify(ld, A1, tmp)
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-rec.c fast_write as pl_fast_write2_va
# (PRED_IMPL("fast_write", 2, fast_write, 0))
# DIVERGES: `PL_get_stream(A1, &out, SIO_OUTPUT)` is `PL_get_stream(ld, A1, SIO_OUTPUT)`, the stream or `nothing`; the header
# and the code are written as one vector (upstream: two `Sfwrite`, the second only when the first wrote everything).
"`fast_write(+Stream, +Term)`: write the external record of `Term` to the binary `Stream` (pl-rec.c)."
function pl_fast_write2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    out = PL_get_stream(ld, A1, SIO_OUTPUT)
    out === nothing && return FFALSE
    if out.encoding == ENC_OCTET
        data = _new_record_data(T)
        rc = compile_external_record(ld, A2, data)
        if rc
            bytes = _external_record_bytes(data)
            rc = Sfwrite(bytes, 1, length(bytes), out) == length(bytes)
            discard_record_data(data)
        end
    else
        rc = PL_permission_error(ld, "fast_write", "stream", A1)
    end
    return (PL_release_stream(ld, out) && rc) ? FTRUE : FFALSE
end

# ORIGINAL: `fast_read`'s growing buffer of the record being read (upstream: `fast[FASTRW_FAST]` and `realloc_record`): the
# `n` bytes of a size int `readSizeInt` read into `to` go to the end of `rec`.
function _fast_read_size!(
    ld::PL_local_data, in::IOSTREAM, rec::Vector{UInt8}
)::Union{Nothing, UInt}
    to = Vector{UInt8}(undef, 11)
    r = readSizeInt(ld, in, to)
    r === nothing && return nothing
    (n, sz) = r
    append!(rec, view(to, 1:n))
    return sz
end

# PORT: pl-rec.c fast_read as pl_fast_read2_va
# (PRED_IMPL("fast_read", 2, fast_read, 0))
# DIVERGES: the record is built in a growing `Vector{UInt8}` (upstream: `fast[FASTRW_FAST]`, `realloc_record`, `free`); the
# syntax errors are `PL_syntax_error(msg, NULL)`'s (location unbound, where upstream's names the stream); the kernel's
# `readSizeInt` raises `fastrw_size` itself where upstream returns NULL for a size int longer than 10 bytes, and the caller's
# `fastrw_term`/`fastrw_atom` follows as upstream's does after EOF; `PL_get_stream(A1, &in, SIO_INPUT)` is
# `PL_get_stream(ld, A1, SIO_INPUT)`, the stream or `nothing`.
"`fast_read(+Stream, -Term)`: read the external record `fast_write/2` wrote from the binary `Stream` (pl-rec.c)."
function pl_fast_read2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    in = PL_get_stream(ld, A1, SIO_INPUT)
    in === nothing && return FFALSE
    if in.encoding != ENC_OCTET
        rc = PL_permission_error(ld, "fast_read", "stream", A1)
        return (PL_release_stream(ld, in) && rc) ? FTRUE : FFALSE
    end
    rec = UInt8[]
    m = Sgetc(in)
    rc = false
    if m == -1
        rc = PL_unify_atom(ld, A2, mk_sym(T, :end_of_file))
        return (PL_release_stream(ld, in) && rc) ? FTRUE : FFALSE
    elseif m == (REC_HDR | REC_INT | REC_GROUND)
        size = Sgetc(in) & 0xff
        if size <= 8
            push!(rec, m % UInt8)
            push!(rec, size % UInt8)
            body = Vector{UInt8}(undef, size)
            if Sfread(body, 1, size, in) != size
                rc = PL_syntax_error(ld, "fastrw_integer", nothing)
            else
                append!(rec, body)
                rc = true
            end
        else
            rc = PL_syntax_error(ld, "fastrw_integer", nothing)
        end
    elseif m == (REC_HDR | REC_ATOM | REC_GROUND)
        op = Sgetc(in)
        if op == PL_TYPE_NIL
            rc = PL_unify_nil(ld, A2)
            return (PL_release_stream(ld, in) && rc) ? FTRUE : FFALSE
        elseif op == PL_TYPE_DICT
            rc = PL_unify_atom(ld, A2, mk_reserved_symbol(T, :dict))
            return (PL_release_stream(ld, in) && rc) ? FTRUE : FFALSE
        elseif op == PL_TYPE_EXT_WATOM || op == PL_TYPE_EXT_ATOM
            push!(rec, m % UInt8)
            push!(rec, op % UInt8)
            bytes = _fast_read_size!(ld, in, rec)
            if bytes !== nothing
                body = Vector{UInt8}(undef, Int(bytes))
                if Sfread(body, 1, Int(bytes), in) == Int(bytes)
                    append!(rec, body)
                    rc = true
                end
            end
            rc || (rc = PL_syntax_error(ld, "fastrw_atom", nothing))
        else
            rc = PL_syntax_error(ld, "fastrw_atom_type", nothing)
        end
    elseif m == (REC_HDR | REC_GROUND) || m == REC_HDR
        push!(rec, m % UInt8)
        codes = _fast_read_size!(ld, in, rec)
        gsize = codes === nothing ? nothing : _fast_read_size!(ld, in, rec)
        nvars = if (gsize === nothing || (m & REC_GROUND) != 0)
            gsize
        else
            _fast_read_size!(ld, in, rec)
        end
        if nvars !== nothing && codes !== nothing
            body = Vector{UInt8}(undef, Int(codes))
            if Sfread(body, 1, Int(codes), in) == Int(codes)
                append!(rec, body)
                rc = true
            end
        end
        rc || (rc = PL_syntax_error(ld, "fastrw_term", nothing))
    else
        rc = PL_syntax_error(ld, "fastrw_magic_expected", nothing)
    end
    if rc
        tmp = PL_new_term_ref(ld)
        rc = tmp != 0 && PL_recorded_external(ld, rec, tmp) && PL_unify(ld, A2, tmp)
    end
    return (PL_release_stream(ld, in) && rc) ? FTRUE : FFALSE
end

# PORT: pl-rec.c BeginPredDefs as PL_predicates_from_rec
# DIVERGES: `PRED_DEF` and `PRED_SHARE` or in `PL_FA_VARARGS` (the arity is
# the call's `PL__ac`: recorded/2,3, recordz/2,3 and recorda/2,3 each share ONE function over both arities).
"pl-rec.c's registration table (`BeginPredDefs(rec)`), in upstream's order: the ported entries."
const PL_predicates_from_rec = (
    PL_extension("recorded", 2, pl_recordedva_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("recorded", 3, pl_recordedva_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("recordz", 2, pl_recordzva_va, PL_FA_VARARGS),
    PL_extension("recordz", 3, pl_recordzva_va, PL_FA_VARARGS),
    PL_extension("recorda", 2, pl_recordava_va, PL_FA_VARARGS),
    PL_extension("recorda", 3, pl_recordava_va, PL_FA_VARARGS),
    PL_extension("erase", 1, pl_erase1_va, PL_FA_VARARGS),
    PL_extension("instance", 2, pl_instance2_va, PL_FA_VARARGS),
    PL_extension(
        "current_key", 1, pl_current_key1_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("fast_term_serialized", 2, pl_fast_term_serialized2_va, PL_FA_VARARGS),
    PL_extension("fast_write", 2, pl_fast_write2_va, PL_FA_VARARGS),
    PL_extension("fast_read", 2, pl_fast_read2_va, PL_FA_VARARGS)
)
