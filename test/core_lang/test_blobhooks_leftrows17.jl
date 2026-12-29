# ORIGINAL: white-box rows of the blob write/save/load/release hooks LEFTROWS17 ported as plain functions: pl-dbref.c write_clause_ref,
# save_clause_ref, load_clause_ref, write_record_ref; pl-undo.c write_undo_ref, save_undo_ref, load_undo_ref; pl-wrap.c acquire_closure,
# release_closure, save_closure, load_closure — on an unbooted database. No swipl-devel counterpart: the hooks are C function pointers of
# PL_blob_t (the last testset goes through the installed slots); swipl cannot be asked for their text: the `%p` of upstream is the
# number the object has in the database's table (hex, `0x` prefix), so the rows write expected text from the C format strings
# (pl-dbref.c:75, :101, :150, pl-undo.c:70, :92, :101, pl-wrap.c:84, :112, :121) and from the table numbers, never from this kernel's output.
# test/core_lang/test_blobhooks_leftrows17.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS17.py (groups K, R, U, W).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the blobs ride the term layer: src/pl-dbref.jl, src/pl-undo.jl, src/pl-wrap.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh unbooted engine: `(gd, ld)` with the foreign frame open."
function _bh_engine()
    gd = LK.setupProlog(_BH)
    ld = LK.PL_local_data{_BH}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _bh_written(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"What `f()` answers and the text it wrote to user_error (`warning` writes `ERROR: <text>` there when the boot session flag is set)."
function _bh_error_text(gd, ld, f)
    buf = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, buf)
    old = gd.bootsession
    gd.bootsession = true                       # warning(): `!GD->bootsession` false: no call of print_message/2
    # the flag `debug_on_error` makes `vwarning` switch the tracer on (pl-init.c:2412), whose silent messages an engine without the
    # boot files cannot print
    dbg = LK.truePrologFlag(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    r = f()
    dbg && LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    gd.bootsession = old
    return r, String(take!(buf))
end

"Call the system predicate `name` on `args`: `(status, answers)`; status `:true`, `:false` or `:exception`."
function _bh_kcall(gd::LK.PL_global_data{T}, ld, name::String, args::Vector{T}) where {T}
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(T, Symbol(name))), length(args), LK.MODULE_system(gd)
    )
    @assert proc !== nothing "no system predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    status = :false
    ans = T[]
    rc = LK.PL_next_solution(gd, ld, qid)
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        status = :true
        ans = lk_answers(ld, [a + i - 1 for i in 1:length(args)]...)
    elseif rc == LK.PL_S_EXCEPTION
        status = :exception
        ans = T[lk_answer(ld, LK.PL_exception(ld, qid))]
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return status, ans
end

_bh_var() = mk_var(_BH, LK.fresh_var_keys!(1))
_bh_d(n::Int) = mk_expr(_BH, _BH[lk_sym(_BH, :d), lk_gnd(_BH, n)])

"The clause blobs of `n` asserted clauses `d(1)`..`d(n)`, in the order of their first reference."
function _bh_clrefs(gd, ld, n::Int)
    refs = _BH[]
    for i in 1:n
        st, a = _bh_kcall(gd, ld, "assertz", _BH[_bh_d(i), _bh_var()])
        @test st === :true
        push!(refs, a[2])
    end
    return refs
end

"The record blobs of `n` records `recordz(k, i, Ref)`, in the order of their first reference."
function _bh_recrefs(gd, ld, n::Int)
    refs = _BH[]
    for i in 1:n
        st, a = _bh_kcall(
            gd, ld, "recordz", _BH[lk_sym(_BH, :k), lk_gnd(_BH, i), _bh_var()]
        )
        @test st === :true
        push!(refs, a[3])
    end
    return refs
end

"A new term reference holding the integer `i`."
function _bh_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

@testset "write_clause_ref (pl-dbref.c:75): <clause>(%p), the clause's number in hex" begin
    gd, ld = _bh_engine()
    refs = _bh_clrefs(gd, ld, 17)
    @test all(r -> is_blob(r) && blob_type(r) === :clause, refs)
    # the numbers are the order of the first reference: 1 .. 17 (`%p` prints hex with 0x)
    r, bytes = _bh_written(w -> LK.write_clause_ref(w, gd, refs[1], 0))
    @test r === true
    @test String(bytes) == "<clause>(0x1)"
    r, bytes = _bh_written(w -> LK.write_clause_ref(w, gd, refs[10], 99))   # flags are unused
    @test r === true
    @test String(bytes) == "<clause>(0xa)"
    r, bytes = _bh_written(w -> LK.write_clause_ref(w, gd, refs[16], 0))
    @test String(bytes) == "<clause>(0x10)"
    r, bytes = _bh_written(w -> LK.write_clause_ref(w, gd, refs[17], 0))
    @test String(bytes) == "<clause>(0x11)"
    # the number is the clause's: it is read through the clause (gd.clause_serials)
    c = LK.clause_clref(gd, refs[10])
    @test gd.clause_serials[c] == 10
end

@testset "save_clause_ref (pl-dbref.c:112): a warning, false; load_clause_ref: <saved-clause-ref>" begin
    gd, ld = _bh_engine()
    refs = _bh_clrefs(gd, ld, 17)
    @test LK.truePrologFlag(ld, LK.PLFLAG_REPORT_ERROR)         # the precondition of the text rows: `warning` reports
    r, txt = _bh_error_text(gd, ld, () -> LK.save_clause_ref(gd, ld, refs[1]))
    @test r === false
    @test txt == "ERROR: Cannot save reference to <clause>(0x1)\n"
    r, txt = _bh_error_text(gd, ld, () -> LK.save_clause_ref(gd, ld, refs[17]))
    @test r === false
    @test txt == "ERROR: Cannot save reference to <clause>(0x11)\n"

    a = LK.load_clause_ref(ld, LK.Sopen_string(UInt8[], 0, "r"))
    at = LK.atomValue(gd.atoms, a)                             # `name` holds the NUL padding of a text atom: `length` bytes
    @test String(at.name[1:(at.length)]) == "<saved-clause-ref>"
    @test LK.atomValue(gd.atoms, a).type === LK.text_atom
end

@testset "write_record_ref (pl-dbref.c:142): <record>(%p), the reference's number in hex" begin
    gd, ld = _bh_engine()
    refs = _bh_recrefs(gd, ld, 17)
    @test all(r -> is_blob(r) && blob_type(r) === :record, refs)
    rr(i) = LK.recref_record(gd, refs[i])::LK.RecordRef{_BH}
    r, bytes = _bh_written(w -> LK.write_record_ref(w, rr(1), 0))
    @test r === true
    @test String(bytes) == "<record>(0x1)"
    @test rr(10).serial == 10
    r, bytes = _bh_written(w -> LK.write_record_ref(w, rr(10), 99))         # flags are unused
    @test r === true
    @test String(bytes) == "<record>(0xa)"
    r, bytes = _bh_written(w -> LK.write_record_ref(w, rr(16), 0))
    @test String(bytes) == "<record>(0x10)"
    r, bytes = _bh_written(w -> LK.write_record_ref(w, rr(17), 0))
    @test String(bytes) == "<record>(0x11)"
end

@testset "write_undo_ref, save_undo_ref, load_undo_ref (pl-undo.c:64, :86, :95)" begin
    gd, ld = _bh_engine()
    ws = [LK.save_undo(gd, ld, _bh_int(ld, i)) for i in 1:17]   # one blob per recorded goal: numbers 1 .. 17
    @test length(gd.undo_refs) == 17
    @test LK._undo_serial(gd, ws[1]) == 1
    @test LK._undo_serial(gd, ws[17]) == 17
    r, bytes = _bh_written(w -> LK.write_undo_ref(w, gd, ws[1], 0))
    @test r === true
    @test String(bytes) == "<undo>(0x1)"
    r, bytes = _bh_written(w -> LK.write_undo_ref(w, gd, ws[10], 99))       # flags are unused
    @test r === true
    @test String(bytes) == "<undo>(0xa)"
    r, bytes = _bh_written(w -> LK.write_undo_ref(w, gd, ws[16], 0))
    @test String(bytes) == "<undo>(0x10)"
    r, bytes = _bh_written(w -> LK.write_undo_ref(w, gd, ws[17], 0))
    @test String(bytes) == "<undo>(0x11)"

    @test LK.truePrologFlag(ld, LK.PLFLAG_REPORT_ERROR)
    r, txt = _bh_error_text(gd, ld, () -> LK.save_undo_ref(gd, ld, ws[2]))
    @test r === false
    @test txt == "ERROR: Cannot save reference to <undo>(0x2)\n"
    r, txt = _bh_error_text(gd, ld, () -> LK.save_undo_ref(gd, ld, ws[17]))
    @test txt == "ERROR: Cannot save reference to <undo>(0x11)\n"

    a = LK.load_undo_ref(ld, LK.Sopen_string(UInt8[], 0, "r"))
    at = LK.atomValue(gd.atoms, a)                             # `name` holds the NUL padding of a text atom: `length` bytes
    @test String(at.name[1:(at.length)]) == "<saved-undo-ref>"
    @test LK.atomValue(gd.atoms, a).type === LK.text_atom

    # acquire_undo_blob (pl-undo.c:78): an empty body; the table is untouched
    @test LK.acquire_undo_blob(ws[1]) === nothing
    @test length(gd.undo_refs) == 17
end

"A closure over the definition of system:atom_length/2: `(c, def)` (`unify_closure` makes the blob; the supervisor is the definition's own)."
function _bh_closure(gd, ld)
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_BH, :atom_length)), 2, LK.MODULE_system(gd)
    )
    @test proc !== nothing
    def = proc.definition
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    @test LK.unify_closure(gd, ld, t, def, def.codes, LK.ClauseRef{_BH}[])
    a = LK.PL_get_atom(ld, t)
    @test a !== nothing && is_blob(a)
    c = LK.closure_of_word(gd, blob_handle(a))
    @test c isa LK.closure{_BH}
    return c, def, blob_handle(a)
end

@testset "acquire_closure, release_closure, save_closure, load_closure (pl-wrap.c:88, :95, :107, :117)" begin
    gd, ld = _bh_engine()
    c, def, aref = _bh_closure(gd, ld)
    name = LK._autoload_predicate_name(gd, c.def)
    @test endswith(name, "atom_length/2")                      # predicateName(&c->def)

    # acquire_closure: reads the pointer only, nothing edits
    codes = c.def.codes
    @test LK.acquire_closure(c) === nothing
    @test c.def.codes === codes && c.predicate === def

    # save_closure: PL_warning("Cannot save closure <closure>(%s)", predicateName(&c->def)) is false
    @test LK.truePrologFlag(ld, LK.PLFLAG_REPORT_ERROR)
    r, txt = _bh_error_text(gd, ld, () -> LK.save_closure(gd, ld, c))
    @test r === false
    @test txt == "ERROR: Cannot save closure <closure>(" * name * ")\n"

    # load_closure: the atom <saved-closure>
    a = LK.load_closure(ld, LK.Sopen_string(UInt8[], 0, "r"))
    at = LK.atomValue(gd.atoms, a)                             # `name` holds the NUL padding of a text atom: `length` bytes
    @test String(at.name[1:(at.length)]) == "<saved-closure>"
    @test LK.atomValue(gd.atoms, a).type === LK.text_atom

    # release_closure: freeCodesDefinition(def, false) on the closure's copy: its supervisor is the shared virgin one afterwards;
    # the wrapped predicate is not touched; true
    wrapped_codes = def.codes
    @test c.def.codes === c.def.code_data.wrapper               # the precondition: the wrapper block (unify_closure)
    @test c.def.codes !== c.def.code_data.virgin
    @test LK.release_closure(ld, aref) === true
    @test c.def.codes === c.def.code_data.virgin
    @test LK.closure_of_word(gd, aref) === nothing             # its slot of gd.closure_refs is empty
    @test def.codes === wrapped_codes
    @test c.predicate === def
    # a second release finds no closure: nothing to do, still true
    @test LK.release_closure(ld, aref) === true
    @test c.def.codes === c.def.code_data.virgin
end

# The slots, as the C initialisers name them (pl-dbref.c:97-148, pl-undo.c:104-114, pl-wrap.c:118-128). The expected text is
# hand-written: swipl prints an address, `<clause>(0x...)`, which cannot be compared.
@testset "the write and save slots of the clause, record, undo and closure blobs" begin
    @test LK.clause_blob.release === LK.release_clause_blob
    @test LK.clause_blob.write === LK.write_clause_ref
    @test LK.clause_blob.save === LK.save_clause_ref
    @test LK.record_blob.write === LK.write_record_ref
    @test LK.record_blob.release === LK.release_record
    @test LK.record_blob.save === nothing                       # NULL upstream
    @test LK.undo_blob.write === LK.write_undo_ref
    @test LK.undo_blob.save === LK.save_undo_ref
    @test LK.closure_blob.save === LK.save_closure
    @test LK.closure_blob.release === LK.release_closure
    @test LK.closure_blob.write === LK.write_closure

    gd, ld = _bh_engine()
    refs = _bh_clrefs(gd, ld, 2)
    w = blob_handle(refs[2])
    r, bytes = _bh_written(s -> LK.clause_blob.write(ld, s, w, 0))
    @test r === true
    @test String(bytes) == "<clause>(0x2)"
    r, txt = _bh_error_text(
        gd, ld, () -> LK.clause_blob.save(ld, w, LK.Sopen_string(UInt8[], 0, "r"))
    )
    @test r === false
    @test txt == "ERROR: Cannot save reference to <clause>(0x2)\n"

    # `write/1` of the blob goes through the slot: the number, not the atom word
    r, bytes = _bh_written(s -> LK.writeAtom(refs[2], LK.write_options(gd, ld, s)))
    @test r == 1
    @test String(bytes) == "<clause>(0x2)"

    u = LK.save_undo(gd, ld, _bh_int(ld, 1))
    r, bytes = _bh_written(s -> LK.undo_blob.write(ld, s, u, 0))
    @test r === true
    @test String(bytes) == "<undo>(0x1)"
end

# S13CM: the slots of the other blob types (pl-file.c:822, pl-thread.c:1651 and :5529, pl-trie.c:174, pl-zip.c:545). The
# expected texts are hand-written from the C format strings; `%p` is the number in the database's table. swipl prints an
# address there (`<stream>(0x...)`, `<thread>(Id,0x...)`, `<message_queue>(0x...)`, `<trie>(0x...)`), which cannot be compared.
@testset "the slots of the stream, thread, message_queue, trie and zipper blobs, and the load slots" begin
    gd, ld = _bh_engine()
    fd() = LK.Sopen_string(UInt8[], 0, "r")
    name(a) = (at=LK.atomValue(gd.atoms, a); String(at.name[1:(at.length)]))   # without the NUL padding

    # every load slot gives a text atom (the C's atom_t)
    for (b, text) in (
        (LK.clause_blob, "<saved-clause-ref>"), (LK.undo_blob, "<saved-undo-ref>"),
        (LK.closure_blob, "<saved-closure>"), (LK.stream_blob, "<saved-stream-ref>"),
        (LK.thread_blob, "<saved-thread-handle>"),
        (LK.message_queue_blob, "<saved-message-queue-ref>"),
        (LK.trie_blob, "<saved-trie-ref>"), (LK.zipper_blob, "<zipper>")
    )
        a = b.load(ld, fd())
        @test name(a) == text
        @test LK.atomValue(gd.atoms, a).type === LK.text_atom
    end

    # write and save through the slot, and write/1 through the writer: `(word of the blob, type, text)`
    stream_w, _ = LK.lookupBlob(
        gd.atoms, LK._stream_ref_bytes(LK.stream_ref(10, 17)), 16, LK.stream_blob, ld
    )
    queue_w, _ = LK.lookupBlob(gd.atoms, LK._mqref_bytes(10), 8, LK.message_queue_blob)
    tr = LK.trie_create(_BH)
    trie_w = LK.trie_symbol(gd, tr)
    trie_text = "<trie>(0x" * string(tr.serial; base=16) * ")"
    info = LK.alloc_thread(gd)
    h = LK.create_thread_handle(gd, info)
    thread_text =
        "<thread>(" * string(info.pl_tid) * ",0x" * string(h.serial; base=16) * ")"

    for (w, b, text, saved) in (
        (stream_w, LK.stream_blob, "<stream>(0xa,0x11)", "<stream>(0xa,0x11)"),
        (queue_w, LK.message_queue_blob, "<message_queue>(0xa)", "<message_queue>(0xa)"),
        (trie_w, LK.trie_blob, trie_text, trie_text),
        (blob_handle(h.symbol), LK.thread_blob, thread_text, thread_text)
    )
        r, bytes = _bh_written(s -> b.write(ld, s, w, 0))
        @test r === true
        @test String(bytes) == text
        a = LK._blob_term!(gd.atoms, gd.atom_symbols, _BH, w)
        r, bytes = _bh_written(s -> LK.writeAtom(a, LK.write_options(gd, ld, s)))
        @test r == 1
        @test String(bytes) == text
        r, txt = _bh_error_text(gd, ld, () -> b.save(ld, w, fd()))
        @test r === false
        @test txt == "ERROR: Cannot save reference to " * saved * "\n"
    end

    # the record blob's write slot, through write/1
    ref = _bh_recrefs(gd, ld, 1)[1]
    r, bytes = _bh_written(s -> LK.writeAtom(ref, LK.write_options(gd, ld, s)))
    @test r == 1
    @test String(bytes) == "<record>(0x1)"                      # swipl: `<record>(0x...)`, an address
end
