# ORIGINAL: (S13DIVQLF) a state file written by the boot compilation: pl-qlf.c compileFile (:4691) and compileFileList (:4783) with a
# stream, read back by loadWicFromStream (:996); and the read state a blob's `load` hook uses: getBlob (:890), PL_qlf_get_atom (:4903).
# swipl-devel has no test file of its own for them: `swipl -b` is run by its build only.
# HAND-WRITTEN from the C text: swipl cannot be asked for the bytes of a state on a stream of ours, nor for a blob type of a test's own.
# The round trips compare what the database that compiled the file answers with what the database that loaded the state answers, through
# one extractor, both sides not empty.
# test/core_lang/test_qlf_state_s13divqlf.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "..", "qlf_error_text.jl"))  # `qlf_error_text`
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rg`, `_rv`, `_rf`, `_RDB`, `_rcall`

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _qs_fd(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

_qs_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")

"The message of the error `f()` throws, or the empty text."
function _qs_msg(f)
    try
        f()
    catch e
        return sprint(showerror, e)
    end
    return ""
end

# ── compileFile and compileFileList with a state ─────────────────────────────────────────────────

const _QS_PROGRAM = """
:- if(true).
qs_a(1).
:- else.
qs_a(2).
:- endif.
qs_a(X) :- qs_b(X), X > 3.
qs_b(4).
qs_b(1).
:- assertz(user:qs_ran(recorded)).
'\$:-'(assertz(user:qs_ran(not_recorded))).
'\$:-'((assertz(user:qs_e(1), Ref), '\$qlf_assert_clause'(Ref, development))).
qs_c(f(Y, Y), "text", 2.5).
"""

"`compileFileList` over `files` in a boot session of `db`, to a memory stream: its answer and the bytes."
function _qs_compile(db::_RDB, files::Vector{String})
    db.gd.bootsession = true
    r = _qs_fd(w -> LK.compileFileList(db.gd, db.ld, w, files))
    db.gd.bootsession = false
    return r
end

"Load the state `bytes` into a new database, as PL_initialise does (pl-init.c:1650-1654)."
function _qs_load(bytes::Vector{UInt8}, home::String)
    db = _RDB()
    db.gd.defaults_home = home                       # the home of the writer: no path translation
    db.gd.bootsession = true
    rc = LK.loadWicFromStream(db.ld, "qs.qlf", _qs_in(bytes))
    db.gd.bootsession = false
    return rc, db
end

_qs_source(db, path) =
    LK.lookupSourceFile_unlocked(db.gd, LK.mk_sym(_R, Symbol(path)), false)

@testset "compileFileList with a stream: the state holds the file, its directives and its clauses" begin
    mktempdir() do d
        f = joinpath(realpath(d), "qs.pl")
        write(f, _QS_PROGRAM)
        wdb = _RDB()
        wdb.gd.defaults_home = "/qs/home"
        rc, bytes = _qs_compile(wdb, [f])
        @test rc
        @test wdb.ld.qlf_write_state === nothing
        # writeWicHeader is first, writeWicTrailer's `X` and `T` are last
        _, head = _qs_fd() do w
            st = LK.wic_state{_R}()
            st.wicFd = w
            LK.writeWicHeader(wdb.ld, st)
        end
        @test !isempty(head) && bytes[1:length(head)] == head
        # the file's part comes next: `Q`, `F` and the name
        @test bytes[(length(head) + 1):(length(head) + 2)] == UInt8['Q', 'F']
        @test findfirst(codeunits(f), bytes) !== nothing
        # qlfEndPart's `X`, then the trailer
        @test bytes[(end - 2):end] == UInt8['X', 'X', 'T']

        lrc, rdb = _qs_load(bytes, "/qs/home")
        @test lrc
        # qs_e is written by the predicate its directive calls: LD->qlf.write_state is the state while the files compile
        for g in (
            _rf("qs_a", _rv(1)), _rf("qs_b", _rv(1)), _rf("qs_c", _rv(1), _rv(2), _rv(3)),
            _rf("qs_e", _rv(1))
        )
            want = _rcall(wdb, g)
            @test !isempty(want)
            @test _rcall(rdb, g) == want
        end
        @test length(_rcall(rdb, _rf("qs_a", _rv(1)))) == 2           # qs_a(2) is in the part not compiled
        # `:- G` is recorded and runs again at the load; `'$:-'(G)` ran at the compile only
        ran(db) = [t for (t, _) in _rcall(db, _rf("qs_ran", _rv(1)))]
        @test ran(wdb) == ["qs_ran(recorded)", "qs_ran(not_recorded)"]
        @test ran(rdb) == ["qs_ran(recorded)"]
        # the source record: the time LastModifiedFile gave, a system file as every file of a boot session
        ws, rs = _qs_source(wdb, f), _qs_source(rdb, f)
        @test ws !== nothing && rs !== nothing
        @test ws.mtime == mtime(f) && rs.mtime == ws.mtime
        @test ws.system && rs.system
        # the part counts the file (qlfActivateSource, pl-qlf.c:1966) and the clauses' XR_FILE, saved once, counts it again (:861)
        @test rs.count == 2
    end
end

@testset "compileFileList with a stream: two files, `-c` ends the list" begin
    mktempdir() do d
        f1, f2, f3 = (joinpath(realpath(d), "qs$i.pl") for i in 1:3)
        write(f1, "qs_one(1).\n")
        write(f2, "qs_two(2).\n")
        write(f3, "qs_three(3).\n")
        wdb = _RDB()
        wdb.gd.defaults_home = "/qs/home"
        rc, bytes = _qs_compile(wdb, [f1, f2, "-c", f3])
        @test rc
        lrc, rdb = _qs_load(bytes, "/qs/home")
        @test lrc
        @test length(_rcall(rdb, _rf("qs_one", _rv(1)))) == 1
        @test length(_rcall(rdb, _rf("qs_two", _rv(1)))) == 1
        @test _qs_source(rdb, f2) !== nothing && _qs_source(rdb, f3) === nothing
    end
end

@testset "compileFileList with a stream: a file that does not open ends it without a trailer, the state left (pl-qlf.c:4804)" begin
    mktempdir() do d
        missing_file = joinpath(realpath(d), "none.pl")
        wdb = _RDB()
        rc, bytes = _qs_compile(wdb, [missing_file])
        @test !rc
        @test wdb.ld.qlf_write_state !== nothing                     # upstream's process halts here
        wdb.ld.qlf_write_state = nothing
        LK.PL_clear_exception(wdb.ld)
        _, head = _qs_fd() do w
            st = LK.wic_state{_R}()
            st.wicFd = w
            LK.writeWicHeader(wdb.ld, st)
        end
        @test bytes == head
    end
end

@testset "compileFile: the name goes through AbsoluteFile (variables, the working directory, `..`)" begin
    mktempdir() do d
        dir = realpath(d)
        f = joinpath(dir, "qs.pl")
        write(f, "qs_v(1).\n")
        withenv("S13DIVQLF_DIR" => dir) do
            db = _RDB()
            LK.setPrologFlagMask!(db.ld, LK.PLFLAG_FILEVARS)          # the flag file_name_variables
            @test LK.compileFile(db.gd, db.ld, nothing, "\$S13DIVQLF_DIR/qs.pl")
            @test _qs_source(db, f) !== nothing
            @test length(_rcall(db, _rf("qs_v", _rv(1)))) == 1
        end
        cd(dir) do
            db = _RDB()
            LK.PL_changed_cwd(db.ld)
            @test LK.compileFile(db.gd, db.ld, nothing, "sub/../qs.pl")
            @test _qs_source(db, f) !== nothing
        end
    end
end

# ── the read state of a blob's load hook ─────────────────────────────────────────────────────────

"A blob type of a test's own."
_qs_type(name; save=nothing, load=nothing) =
    LK.PL_blob_t(LK.PL_BLOB_UNIQUE, name, nothing, nothing, nothing, nothing, save, load)

"A state writing to `w`, the write state of the local data `ld`."
function _qs_wstate(ld, w)
    st = LK.wic_state{_R}()
    st.wicFd = w
    LK.initXR(st)
    ld.qlf_write_state = st
    return st
end

"A state reading `bytes`, with a load state that moved nothing and a fresh XR table."
function _qs_rstate(bytes::Vector{UInt8})
    st = LK.wic_state{_R}()
    st.wicFd = _qs_in(bytes)
    st.saved_version = LK.PL_QLF_VERSION
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    return st
end

"The head of a blob entry: XR_BLOB, XR_BLOB_TYPE, the type's name (fewer than 64 bytes)."
_qs_head(name::String) = vcat(
    UInt8[LK.XR_BLOB, LK.XR_BLOB_TYPE, 0x80 | UInt8(2 * ncodeunits(name))],
    Vector{UInt8}(codeunits(name))
)

@testset "PL_qlf_put_atom in a save hook, PL_qlf_get_atom in the load hook: the atom comes back" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    a = _rs("qs_saved_atom")
    seen = Ref{Any}(nothing)
    save(ld_, w_, fd) = LK.PL_qlf_put_atom(ld_, a, fd)
    function load(ld_, fd)
        seen[] = ld_.qlf_read_state
        return LK._atom_word!(ld_, LK.PL_qlf_get_atom(ld_, fd)::_R)
    end
    type = _qs_type("s13divqlf_atom"; save=save, load=load)
    w = LK.lookupBlob(gd.atoms, Vector{UInt8}("b"), 1, type)[1]
    _, bytes = _qs_fd(s -> LK.saveXR(ld, _qs_wstate(ld, s), w))
    ld.qlf_write_state = nothing
    text = Vector{UInt8}("qs_saved_atom")
    @test bytes == vcat(
        _qs_head("s13divqlf_atom"), UInt8[LK.XR_ATOM, 0x80 | UInt8(2 * length(text))], text
    )

    st = _qs_rstate(bytes)
    @test LK.loadXR(ld, st) == LK._atom_word!(ld, a)
    @test seen[] === st                                              # LD->qlf.read_state = state
    @test ld.qlf_read_state === nothing                              # and NULL after the hook
end

@testset "PL_qlf_get_atom: an entry that is no atom, a stream that is not the state's, a hook that raises" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    other = _qs_in(Vector{UInt8}("abc"))
    loads = (
        s13divqlf_int=(ld_, fd) -> begin
            a = LK.PL_qlf_get_atom(ld_, fd)
            a === nothing ? UInt64(0) : LK._atom_word!(ld_, a)
        end,
        s13divqlf_other=(ld_, fd) ->
            LK._atom_word!(ld_, LK.PL_qlf_get_atom(ld_, other)::_R),
        s13divqlf_raise=(ld_, fd) -> error("the hook raises")
    )
    for (name, load) in pairs(loads)                                 # registers the types by their names
        LK.lookupBlob(gd.atoms, Vector{UInt8}("b"), 1, _qs_type(String(name); load=load))
    end
    _, int = _qs_fd(s -> LK.qlfPutInt64(Int64(5), s))
    entry(name) = vcat(_qs_head(name), UInt8[LK.XR_INT], int)
    # an entry that is no atom: the hook's NULL, and the error is pending
    @test LK.loadXR(ld, _qs_rstate(entry("s13divqlf_int"))) == 0
    @test qlf_error_text(ld) == "Expected atom in QLF blob"
    @test ld.qlf_read_state === nothing
    for (name, text) in (
        (
            "s13divqlf_other",
            "PL_qlf_get_atom() can only be used from a blob load function (at index "
        ),
        ("s13divqlf_raise", "raised: the hook raises")
    )
        @test startswith(fatal_text(() -> LK.loadXR(ld, _qs_rstate(entry(name))), ld), text)
        @test ld.qlf_read_state === nothing
    end
end

@testset "XR_NIL is the database's own []: the text atom of --traditional (pl-qlf.c:737, written by :2553)" begin
    for traditional in (false, true)
        ld = LK.PL_local_data{_R}(LK.setupProlog(_R, traditional))
        st = LK.wic_state{_R}()
        st.wicFd = _qs_in(UInt8[LK.XR_NIL])
        LK.pushXrIdTable(st)
        w = LK.loadXR(ld, st)
        @test w == ld.atom_nil_w
        # ATOM_nil is the text atom '[]' with --traditional only (pl-atom.c resetListAtoms), else a reserved symbol
        @test (w == LK._atom_word!(ld, LK.mk_sym(_R, LK.NIL_NAME))) == traditional
    end
end

# ── the diagnostics reach the error stream (audit D-1665) ───────────────────

"What `f()` writes to the engine's stream number `n` (LK.SNO_*), a memory stream in UTF-8 for the call."
function _qs_stream(f, ld, n::Int)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[n + 1]
    iob = n < length(ld.S__iob)                 # user_*: also the process's own stream (Sdprintf writes to Serror)
    oldp = iob ? ld.S__iob[n + 1] : nothing
    ld.IO_streams[n + 1] = s
    iob && (ld.S__iob[n + 1] = s)
    try
        f()
    finally
        ld.IO_streams[n + 1] = old
        iob && (ld.S__iob[n + 1] = oldp)
    end
    LK.Sclose(s)
    return sizep[] == 0 ? "" : String(bufp[][1:sizep[]])
end

@testset "Sdprintf and PL_write_term(Serror, ..) of the kernel write to the error stream and keep the text" begin
    db = _RDB()
    ld = db.ld
    ld.GD = db.gd
    n = length(ld.messages)
    # the text is an argument, not a format: `%` stays
    @test _qs_stream(
        () -> LK._qlf_Sdprintf!(ld, "S13 \u00e9 100% %s\n"), ld, LK.SNO_USER_ERROR
    ) ==
        "S13 \u00e9 100% %s\n"
    @test length(ld.messages) == n + 1 && ld.messages[end][1] === :error
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, _rf("s13_f", _rs("A b")), LK.PutVarMap())
    @test _qs_stream(() -> LK._qlf_pl_write!(ld, t), ld, LK.SNO_USER_ERROR) == "s13_f(A b)"      # flags 0: not quoted
    @test length(ld.messages) == n + 2
end

@testset "a clause that does not compile: the text on the error stream, the clause on the current output (pl-qlf.c:3236)" begin
    mktempdir() do d
        path = joinpath(realpath(d), "bad.pl")
        write(path, "atom_length(a, b).\nqs_after(1).\n")
        db = _RDB()
        db.gd.bootsession = false                    # a user file: the head is a protected system predicate
        err = Ref("")
        out = _qs_stream(db.ld, LK.SNO_CURRENT_OUTPUT) do
            err[] = _qs_stream(db.ld, LK.SNO_USER_ERROR) do
                LK.compileFile(db.gd, db.ld, nothing, path)
            end
        end
        @test occursin("Failed to compile: \n", err[])
        @test out == "atom_length(a,b)"
    end
end

# ── file names and stream positions of a state file ─────────────────────────────

"The text of the atom that the argument numbers `path` lead to in the term of `t`."
function _qs_atom_at(ld, t, path::Int...)
    a = LK.PL_copy_term_ref(ld, t)
    for n in path
        b = LK.PL_new_term_ref(ld)
        LK._PL_get_arg(ld, n, a, b)
        a = b
    end
    return String(LK.sym_text(LK.PL_get_atom(ld, a)::_R))
end

"The bytes of `s`, one character each: what `PL_put_atom_chars` makes of a file name."
_qs_latin1(s::String) = String(Char[Char(b) for b in codeunits(s)])

@testset "open_qlf_file: the file of the error is the atom of the name's bytes (pl-qlf.c:3516)" begin
    # swipl: catch('$qlf_sources'('/tmp/\u00e9.qlf', _), error(F, _), true) binds F to
    #   existence_error(source_sink, '/tmp/\u00c3\u00a9.qlf')
    db = _RDB()
    ld = db.ld
    ld.GD = db.gd
    @test _qs_latin1("/tmp/\u00e9.qlf") == "/tmp/\u00c3\u00a9.qlf"
    for name in ("s13_none.qlf", "s13_\u00e9.qlf")
        path = joinpath(tempdir(), "s13divqlf5_no_such_dir", name)
        @test LK.open_qlf_file(ld, path) === nothing
        ex = LK.PL_exception(ld, 0)
        @test ex != 0
        @test _qs_atom_at(ld, ex, 1, 1) == "source_sink"
        @test _qs_atom_at(ld, ex, 1, 2) == _qs_latin1(path)
        LK.PL_clear_exception(ld)
    end
end

@testset "qlfCleanup: the message names the file by its bytes, the file is removed (pl-qlf.c:4835)" begin
    # swipl, '$qlf_open'('\u00e95.qlf') then halt, the message a message_hook sees:
    #   qlf(removed_after_error('\u00c3\u00a95.qlf'))
    mktempdir() do d
        path = joinpath(realpath(d), "\u00e95.qlf")
        write(path, "x")
        db = _RDB()
        ld = db.ld
        ld.GD = db.gd
        _radd!(
            db,
            _rf("message_hook", _rv(1), _rv(2), _rv(3)),
            _rf("assertz", _rf(":", _rs("user"), _rf("qs_msg", _rv(1))))
        )
        st = LK.wic_state{_R}()
        st.mkWicFile = path
        ld.qlf_write_state = st
        @test LK.qlfCleanup(ld) === nothing
        @test !isfile(path) && ld.qlf_write_state === nothing
        answers = first.(_rcall(db, _rf("qs_msg", _rv(1))))
        @test length(answers) == 1
        @test occursin("removed_after_error('" * _qs_latin1(path) * "')", only(answers))
    end
end

@testset "qlfError: a state without a file is <unknown>, an empty name stays (pl-qlf.c:3335)" begin
    db = _RDB()
    ld = db.ld
    ld.GD = db.gd
    for (file, text) in ((nothing, "<unknown>"), ("", ""), ("x.qlf", "x.qlf"))
        st = LK.wic_state{_R}()
        st.wicFile = file
        @test !LK.qlfError(ld, st, "s13 message")
        ex = LK.PL_exception(ld, 0)
        @test _qs_atom_at(ld, ex, 1, 1) == text
        @test _qs_atom_at(ld, ex, 1, 2) == "s13 message"
        LK.PL_clear_exception(ld)
    end
end

@testset "the streams of qlfOpen and loadWicFile keep no position (TRACK_POS, pl-qlf.c:68)" begin
    mktempdir() do d
        db = _RDB()
        ld = db.ld
        ld.GD = db.gd
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, _rs(joinpath(realpath(d), "pos.qlf")))
        st = LK.qlfOpen(ld, t)::LK.wic_state{_R}
        @test st.wicFd.position === nothing
        at = LK.Stell(st.wicFd)
        @test LK.qlfClose(ld, st)
        @test filesize(joinpath(realpath(d), "pos.qlf")) == at + 4   # Stell answers without a position: only the count of marks follows

        # a state whose module name is a blob: its load hook sees the stream loadWicFile opened
        seen = Ref{Any}(missing)
        function load(ld_, fd)
            seen[] = fd.position
            return LK._atom_word!(ld_, _rs("qs_pos_module"))
        end
        type = _qs_type("s13divqlf_pos"; load=load)
        LK.lookupBlob(db.gd.atoms, Vector{UInt8}("b"), 1, type)      # registers the type
        _, header = _qs_fd(s -> LK.writeWicHeader(ld, _qs_wstate(ld, s)))
        ld.qlf_write_state = nothing
        path = joinpath(realpath(d), "pos.state")
        write(path, vcat(header, UInt8['M'], _qs_head("s13divqlf_pos"), UInt8['X', 'T']))
        @test LK.loadWicFile(ld, path)
        @test seen[] === nothing
    end
end
