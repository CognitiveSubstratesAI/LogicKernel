# ORIGINAL: (S13DG) the blob entries of a state file: pl-qlf.c putAtom (:2313), getBlob (:891), getAtom (:526) with the `save` and `load`
# hooks of `PL_blob_t`, and pl-fli.c saveUCSAtom / loadUCSAtom (:950, :963). swipl-devel has no test file of its own for them.
# FROM swipl (qcompile of a file whose term_expansion/2 puts a trie, a stream, a clause reference, a mutex and a message queue into
# clauses, then load_files of the .qlf): per blob the warning `Cannot save reference to <T>(..)` then `Blob save hook for type T failed`,
# the qcompile goes on, the file loads with the atoms '<saved-trie-ref>', '<saved-stream-ref>', '<saved-clause-ref>',
# '<saved-mutex-ref>', '<saved-message-queue-ref>', and a wide atom comes back with its code points. The number in `<T>(..)` is an
# address there and the database's table number here, so it is matched by a pattern.
# HAND-WRITTEN from the C text (swipl cannot be asked for bytes, for a blob type of a test's own, or for a type it has no way to put
# in a clause): the byte rows. An XR entry: XR_BLOB 11, the type (XR_BLOB_TYPE 12 and the name, its length as qlfPutInt64: one byte
# 0x80 | 2n for n < 64), then what `save` writes, or without a `save` the atom's length and bytes.
# A record reference is not asked of swipl: our kernel answers an error of its own when one is read (there is no saved form for it).
# No cost rows, as the neighbouring blob and qlf test files have none.
# test/core_lang/test_blobqlf_s13dg.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/S13DB.py.
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — the blobs ride the term layer: src/pl-qlf.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rg`, `_rv`, `_rf`, `_RDB`, `_rcall`
include(joinpath(@__DIR__, "..", "qlf_error_text.jl"))  # `qlf_error_text`

_dg_atom(s) = LK.mk_sym(_R, Symbol(s))

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _dg_fd(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"A writer's state (XR administration started) on the stream `w`."
function _dg_wstate(w)
    st = LK.wic_state{_R}()
    st.wicFd = w
    LK.initXR(st)
    return st
end

"A state reading `bytes`, with a load state that moved nothing and a fresh XR table."
function _dg_rstate(bytes::Vector{UInt8})
    st = LK.wic_state{_R}()
    st.wicFd = LK.Sopen_string(copy(bytes), length(bytes), "r")
    st.saved_version = 72
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    return st
end

"The head of a blob entry: XR_BLOB, XR_BLOB_TYPE, the type's name (fewer than 64 bytes)."
_dg_head(name::String) =
    vcat(UInt8[11, 12, 0x80 | UInt8(2 * ncodeunits(name))], Vector{UInt8}(codeunits(name)))

"What `f()` answers and the text written to user_error (`warning` writes `ERROR: <text>` there while the boot session flag is set)."
function _dg_error_text(db, f)
    buf = IOBuffer()
    LK.set_standard_stream!(db.ld, LK.SNO_USER_ERROR, buf)
    old = db.gd.bootsession
    db.gd.bootsession = true
    r = f()
    db.gd.bootsession = old
    return r, String(take!(buf))
end

"The answers of the system predicate `name` on `args`, which must succeed."
function _dg_kcall(db, name::String, args::Vector{_R})::Vector{_R}
    gd, ld = db.gd, db.ld
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_R, Symbol(name))), length(args), LK.MODULE_system(gd)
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
    rc = LK.PL_next_solution(gd, ld, qid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    ans = lk_answers(ld, [a + i - 1 for i in 1:length(args)]...)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

_dg_var() = mk_var(_R, LK.fresh_var_keys!(1))

"A term reference holding the term `t`."
function _dg_put(ld, t::_R)::Int
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"A trie, a stream, a clause reference, a mutex and a message queue of `db`: `(kind, blob term, type name, loaded atom)`."
function _dg_blobs(db)
    trie = _dg_kcall(db, "trie_new", _R[_dg_var()])[1]
    stream = _dg_kcall(db, "current_output", _R[_dg_var()])[1]
    clause = _dg_kcall(db, "assertz", _R[_rf("dg_zz", _rg(1)), _dg_var()])[2]
    mutex = _dg_kcall(db, "mutex_create", _R[_dg_var()])[1]
    queue = _dg_kcall(db, "message_queue_create", _R[_dg_var()])[1]
    return (
        ("trie", trie, "trie", "<saved-trie-ref>"),
        ("stream", stream, "stream", "<saved-stream-ref>"),
        ("clause", clause, "clause", "<saved-clause-ref>"),
        ("mutex", mutex, "mutex", "<saved-mutex-ref>"),
        ("queue", queue, "message_queue", "<saved-message-queue-ref>")
    )
end

"The name of the atom `x`: its `length` bytes (`name` also holds the NUL padding of a text atom)."
_dg_name(gd, x) = (at=LK.atomValue(gd.atoms, x); String(at.name[1:(at.length)]))

const _DG_WIDE = "αβγ-wide-€"

@testset "a module part with blobs in its clauses (swipl: two lines per blob, the file is written, the loaded atoms)" begin
    mktempdir() do d
        path = joinpath(d, "dg.qlf")
        wdb = _RDB()
        gd, ld = wdb.gd, wdb.ld
        blobs = _dg_blobs(wdb)
        @test all(b -> is_blob(b[2]), blobs)

        m = LK.lookupModule(gd, _dg_atom("dgm"))
        sf = LK.lookupSourceFile(gd, _dg_atom("/dg/dgm.pl"), true)
        sf.isfile = true
        sf.system = false
        sf.mtime = 2.5
        m.file = sf.index
        m.line_no = 1
        ld.modules_source = m.index
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, _dg_atom(path))
        st = LK.qlfOpen(ld, t)
        @test st !== nothing
        file = _dg_atom("/dg/dgm.pl")
        @test LK.qlfStartModule(ld, st, m)
        for (kind_, blob, type, _) in blobs
            clause = _dg_put(ld, _rf("dg_h", _rs(kind_), blob))
            r, txt = _dg_error_text(wdb, () -> LK.addClauseWic(gd, ld, st, clause, file))
            @test r === true                                    # the writing goes on
            @test occursin(
                Regex(
                    "^ERROR: Cannot save reference to <$type>\\([0-9a-fx,]+\\)\n" *
                    "Blob save hook for type $type failed\n\$"
                ),
                txt
            )
        end
        @test LK.addClauseWic(gd, ld, st, _dg_put(ld, _rf("dg_w", _rs(_DG_WIDE))), file)
        @test LK.addClauseWic(gd, ld, st, _dg_put(ld, _rf("dg_last", _rs("ok"))), file)
        @test LK.qlfEndPart(st)
        # writeSourceMarks (pl-qlf.c, f3321f88d): the failed hooks left SIO_FERR on the stream, so no mark is written,
        # qlfClose answers false and reportStreamError raises io_error(write, Stream) (pl-file.c).
        @test !LK.qlfClose(ld, st)
        ex = LK.PL_exception(ld, 0)
        @test ex != 0
        formal, op = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        LK._PL_get_arg(ld, 1, ex, formal)
        name, arity = LK.PL_get_name_arity(ld, formal)
        @test (String(LK.sym_text(name)), arity) == ("io_error", 2)
        LK._PL_get_arg(ld, 1, formal, op)
        @test String(LK.sym_text(LK.PL_get_atom(ld, op))) == "write"
        LK.PL_clear_exception(ld)
        ld.modules_source = wdb.user.index

        rdb = _RDB()
        rdb.ld.modules_source = rdb.user.index
        rst = LK.wic_state{_R}()
        fd, _ = LK.Sopen_file(path, "rb")
        rst.wicFd = fd
        ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test LK.qlfLoad(rdb.ld, rst, ref)
        mdb = _RDB(rdb.gd, rdb.ld, LK.lookupModule(rdb.gd, _dg_atom("dgm")))
        answers(g) = String[s for (s, _) in _rcall(mdb, g)]
        @test answers(_rf("dg_h", _rv(1), _rv(2))) == [
            "dg_h(trie,'<saved-trie-ref>')",
            "dg_h(stream,'<saved-stream-ref>')",
            "dg_h(clause,'<saved-clause-ref>')",
            "dg_h(mutex,'<saved-mutex-ref>')",
            "dg_h(queue,'<saved-message-queue-ref>')"
        ]
        @test answers(_rf("dg_w", _rv(1))) == ["dg_w('$_DG_WIDE')"]
        @test answers(_rf("dg_last", _rv(1))) == ["dg_last(ok)"]
    end
end

@testset "putAtom: a refusing save writes the type and nothing else, sets SIO_FERR; getBlob: the load hook reads nothing" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    for (_, blob, type, saved) in _dg_blobs(db)
        w = blob_handle(blob)
        @test LK.atomValue(gd.atoms, w).type.name == type
        fd_state = Ref((UInt32(0), ""))
        r, bytes = _dg_fd() do s
            st = _dg_wstate(s)
            _, txt = _dg_error_text(db, () -> LK.saveXR(ld, st, w))
            fd_state[] = (s.flags & LK.SIO_FERR, something(s.message, ""))
            # what is written after the failure is written out too
            LK.saveXR(ld, st, LK._atom_word!(ld, _dg_atom("after")))
            return txt
        end
        @test endswith(r, "Blob save hook for type $type failed\n")
        @test fd_state[] == (LK.SIO_FERR, "Failed to save blob")
        # XR_ATOM 3, length 5 (0x8a)
        @test bytes == vcat(_dg_head(type), UInt8[3, 0x8a], Vector{UInt8}("after"))

        rst = _dg_rstate(_dg_head(type))
        x = LK.loadXR(ld, rst)
        @test LK.atomValue(gd.atoms, x).type === LK.text_atom
        @test _dg_name(gd, x) == saved
        @test String(sym_text(LK._atom_value(ld, x))) == saved
    end
end

@testset "a database that made no wide atom knows the type ucs_text (initForeign, pl-setup.c:120) and reads one" begin
    for db in (_RDB_unbooted(), _RDB())
        gd, ld = db.gd, db.ld
        reg = LK.PL_find_blob_type(gd.atoms, "ucs_text")
        @test reg !== nothing && reg.type === LK.ucs_atom
        # swipl: blob_type_property(ucs_text, rank(2)), padding(4)
        @test reg !== nothing && (reg.rank, reg.padding) == (2, 4)
        @test reg !== nothing &&
            String(sym_text(LK._atom_value(ld, reg.atom_name))) == "ucs_text"
    end
    gd = LK.setupProlog(_R)
    pos(t) = findfirst(r -> r.type === t, gd.atoms.types)
    # swipl lists the types as text, reserved_symbol, ucs_text, record
    @test pos(LK.reserved_symbol) < pos(LK.ucs_atom) < pos(LK.record_blob)
end

@testset "a wide-character atom: saveUCSAtom and loadUCSAtom through the slots of ucs_atom (pl-fli.c:950-975)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    w = LK._atom_word!(ld, _dg_atom(_DG_WIDE))
    @test LK.atomValue(gd.atoms, w).type === LK.ucs_atom
    cps = UInt32[UInt32(c) for c in _DG_WIDE]
    _, want = _dg_fd(s -> LK.qlfPutStringW(cps, UInt(length(cps)), s))
    @test !isempty(want)

    r, data = _dg_fd(s -> LK.ucs_atom.save(ld, w, s))
    @test r === true
    @test data == want
    @test LK.ucs_atom.load(ld, LK.Sopen_string(copy(data), length(data), "r")) == w

    _, bytes = _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w))
    @test bytes == vcat(_dg_head("ucs_text"), want)
    @test LK.loadXR(ld, _dg_rstate(bytes)) == w

    # a database that has not made the atom: the atom read has its symbol, as a plain text atom read has (`_qlf_record_atom!`)
    for text in (_DG_WIDE, "\U1f600", "€\0b")
        w = LK._atom_word!(ld, LK.mk_sym(_R, LK._sym_of_text(text)))
        @test LK.atomValue(gd.atoms, w).type === LK.ucs_atom
        _, bytes = _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w))
        other = _RDB()
        x = LK.loadXR(other.ld, _dg_rstate(bytes))
        @test LK.atomValue(other.gd.atoms, x).type === LK.ucs_atom
        @test sym_text(LK._atom_value(other.ld, x)) == text
        @test LK._atom_word!(other.ld, LK.mk_sym(_R, LK._sym_of_text(text))) == x
    end
end

"A blob type of a test's own."
_dg_type(name; acquire=nothing, save=nothing, load=nothing) =
    LK.PL_blob_t(LK.PL_BLOB_UNIQUE, name, nothing, nothing, nothing, acquire, save, load)

"The word of the blob of `type` with the bytes of `text`."
_dg_blob(gd, type, text::String, data=nothing) =
    LK.lookupBlob(gd.atoms, Vector{UInt8}(text), ncodeunits(text), type, data)[1]

@testset "a type without hooks: putAtom writes its bytes, getAtom reads the same blob" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    type = _dg_type("s13dg_plain")
    w = _dg_blob(gd, type, "xyz")
    _, bytes = _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w))
    @test bytes == vcat(_dg_head("s13dg_plain"), UInt8[0x86], Vector{UInt8}("xyz"))
    x = LK.loadXR(ld, _dg_rstate(bytes))
    @test x == w
    @test LK.atomValue(gd.atoms, x).type === type
end

@testset "a save that answers true: no line on user_error, no error on the stream" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    type = _dg_type("s13dg_saves"; save=(ld_, w_, fd) -> (LK.Sputc(Int('Q'), fd); true))
    w = _dg_blob(gd, type, "a")
    flags = Ref(UInt32(1))
    r, bytes = _dg_fd() do s
        _, txt = _dg_error_text(db, () -> LK.saveXR(ld, _dg_wstate(s), w))
        flags[] = s.flags & LK.SIO_FERR
        return txt
    end
    @test r == ""
    @test flags[] == 0
    @test bytes == vcat(_dg_head("s13dg_saves"), UInt8['Q'])
end

@testset "a save that answers false with a pending exception: the exception goes on the stream and is cleared (putAtom's (*) arm)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    fid = LK.PL_open_foreign_frame(ld)
    function save(ld_, w_, fd)
        t = LK.PL_new_term_ref(ld_)
        LK.PL_put_atom(ld_, t, _dg_atom("s13dg_ball"))
        LK.PL_raise_exception(ld_, t)
        return false
    end
    w = _dg_blob(gd, _dg_type("s13dg_raises"; save=save), "a")
    seen = Ref((UInt32(0), false, -1))
    r, bytes = _dg_fd() do s
        _, txt = _dg_error_text(db, () -> LK.saveXR(ld, _dg_wstate(s), w))
        seen[] = (s.flags & LK.SIO_FERR, s.exception !== nothing, LK.PL_exception(ld, 0))
        return txt
    end
    @test r == ""                                   # no `Blob save hook ... failed`
    @test seen[] == (LK.SIO_FERR, true, 0)
    @test bytes == _dg_head("s13dg_raises")
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "a load hook that makes a text atom: its symbol is recorded, as getAtom does" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    load(ld_, fd) = LK.lookupAtom(ld_.atoms, Vector{UInt8}("s13dg_loaded_only_here"))
    type = _dg_type("s13dg_loads"; save=(ld_, w_, fd) -> true, load=load)
    _dg_blob(gd, type, "a")                              # registers the type by its name
    x = LK.loadXR(ld, _dg_rstate(_dg_head("s13dg_loads")))
    @test _dg_name(gd, x) == "s13dg_loaded_only_here"
    @test LK.atomSymbol(ld.atom_symbols, LK.indexAtom(x)) !== nothing
end

@testset "a blob of another type gets its symbol too, made by a load hook or by getAtom; a hook's 0 is returned (getBlob)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    made = _dg_type("s13dg_made")
    load(ld_, fd) = LK.lookupBlob(ld_.atoms, Vector{UInt8}("m1"), 2, made, nothing)[1]
    type = _dg_type("s13dg_makes"; save=(ld_, w_, fd) -> true, load=load)
    _dg_blob(gd, type, "a")
    x = LK.loadXR(ld, _dg_rstate(_dg_head("s13dg_makes")))
    @test LK.atomValue(gd.atoms, x).type === made
    @test LK.atomSymbol(ld.atom_symbols, LK.indexAtom(x)) !== nothing
    @test blob_handle(LK._atom_value(ld, x)) == x         # the operand of a clause

    plain = _dg_type("s13dg_plain2")
    w = _dg_blob(gd, plain, "xyz")
    _, bytes = _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w))
    y = LK.loadXR(ld, _dg_rstate(bytes))
    @test y == w
    @test blob_handle(LK._atom_value(ld, y)) == y

    none = _dg_type("s13dg_none"; save=(ld_, w_, fd) -> true, load=(ld_, fd) -> UInt64(0))
    _dg_blob(gd, none, "a")
    @test LK.loadXR(ld, _dg_rstate(_dg_head("s13dg_none"))) == 0
end

"The message of the exception `f()` throws."
function _dg_msg(f)
    try
        f()
    catch e
        return sprint(showerror, e)
    end
    return ""
end

@testset "a record reference has no saved form here: saved as its bytes, reading it raises (our own error; swipl is not asked)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ref = _dg_kcall(db, "recordz", _R[_rs("dg_k"), _rg(1), _dg_var()])[3]
    w = blob_handle(ref)
    @test LK.atomValue(gd.atoms, w).type === LK.record_blob
    _, bytes = _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w))
    name = LK.atomValue(gd.atoms, w).name[1:8]
    @test bytes == vcat(_dg_head("record"), UInt8[0x90], name)
    @test occursin(
        "A blob of type record has no saved form here: it cannot be read",
        _dg_msg(() -> LK.loadXR(ld, _dg_rstate(bytes)))
    )
end

@testset "a type with acquire and no load raises before acquire runs; an unknown blob type is an error" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    runs = Ref(0)
    type = _dg_type("s13dg_acquires"; acquire=(data, w_) -> (runs[] += 1; nothing))
    w = _dg_blob(gd, type, "a")
    @test runs[] == 1
    _, bytes = _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w))
    @test occursin(
        "A blob of type s13dg_acquires has no saved form here",
        _dg_msg(() -> LK.loadXR(ld, _dg_rstate(bytes)))
    )
    @test runs[] == 1
    # pl-qlf.c loadXRc: a type that is not registered is qlfLoadError, and getBlob's 0 goes through with that error pending
    @test LK.loadXR(ld, _dg_rstate(_dg_head("s13dg_nosuch"))) == 0
    @test startswith(qlf_error_text(ld), "Invalid QLF record at ")
end

@testset "the save slot of zipper_blob: the warning with the zipper's number; load_zipper's atom" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    z = LK.zipper()
    w = LK.lookupBlob(gd.atoms, LK._zipper_bytes(26), 8, LK.zipper_blob, z)[1]
    r, txt = _dg_error_text(
        db, () -> LK.zipper_blob.save(ld, w, LK.Sopen_string(UInt8[], 0, "r"))
    )
    @test r === false
    @test txt == "ERROR: Cannot save reference to <zipper>(0x1a)\n"
    _, txt = _dg_error_text(db, () -> _dg_fd(s -> LK.saveXR(ld, _dg_wstate(s), w)))
    @test txt ==
        "ERROR: Cannot save reference to <zipper>(0x1a)\nBlob save hook for type zipper failed\n"
    x = LK.loadXR(ld, _dg_rstate(_dg_head("zipper")))
    @test _dg_name(gd, x) == "<zipper>"
end

# swipl 11.1.0 (af9e2e7e): qcompile of `zzq_m10_p(zzq_m10_only_in_this_clause).`, then in a new process load_files of the .qlf,
# garbage_collect_atoms and `zzq_m10_p(X)` answer `zzq_m10_p(zzq_m10_only_in_this_clause)`
@testset "a loaded clause keeps an atom nothing else names across an atom collection (SYM-A10)" begin
    mktempdir() do d
        src = joinpath(d, "m10.pl")
        write(src, "zzq_m10_p(zzq_m10_only_in_this_clause).\n")
        wdb = _RDB()                                        # its own atom table: the loading database has not seen the atom
        _dg_kcall(wdb, "qcompile", _R[_dg_atom(src)])
        rm(src)
        rdb = _RDB()
        _dg_kcall(rdb, "load_files", _R[_dg_atom(joinpath(d, "m10.qlf")), _rnil()])
        _dg_kcall(rdb, "garbage_collect_atoms", _R[])
        for i in 1:2000                                     # a freed atom's place is taken again
            LK._atom_word!(rdb.ld, _dg_atom("zzq_m10_new$i"))
        end
        @test _rcall(rdb, _rf("zzq_m10_p", _dg_var())) ==
            [("zzq_m10_p(zzq_m10_only_in_this_clause)", true)]
    end
end
