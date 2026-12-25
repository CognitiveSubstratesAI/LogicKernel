# ORIGINAL: white-box rows of the pl-file.c functions LEFTROWS11 ported (PL_get_stream, tryGetStream, closeFiles, get_nonblank with
# get/1,2, size_stream with $size_stream/2, sys_io_stream, readLine, the stream blob's write/acquire/save/load hooks, file_name_to_atom)
# on an unbooted database — no swipl-devel counterpart: swipl cannot be asked for a C call (the static helpers) and the predicates
# get/1,2 and $size_stream/2 are UNREGISTERED here (the boot-image pin step adds the PL_extension rows), so the rows call the `_va`
# function or the C function directly.
# test/core_lang/test_file_leftrows11.jl — the expected values are written from src/os/pl-file.c at the pin 18168e62 (a comment per
# row names the line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS11.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones (src/os/pl-file.jl is outside the ALL form: its path is not a `src/<file>.jl` name)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _lr_engine()
    gd = LK.setupProlog(_LR)
    ld = LK.PL_local_data{_LR}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A new unbound term reference."
function _lr_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"A new term reference holding the integer `i`."
function _lr_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding the stream blob of `s` (as `open/3` unifies it)."
function _lr_blob(ld, s::LK.IOSTREAM)
    t = _lr_var(ld)
    @test LK.unify_stream_ref(ld, t, s)
    return t
end

"An input string stream on the text `txt` (ISO Latin-1, as `Sopen_string` opens it)."
_lr_in(txt::String)::LK.IOSTREAM =
    LK.Sopen_string(Vector{UInt8}(codeunits(txt)), length(codeunits(txt)), "r")

"The pending exception's formal as `(name, first argument text)`, and clear the exception."
function _lr_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    LK.PL_clear_exception(ld)
    return name, a1
end

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _lr_written(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

@testset "tryGetStream (pl-file.c:620): the stream when open, NULL when closed" begin
    gd, ld = _lr_engine()
    s = _lr_in("x")
    @test LK.tryGetStream(s) === s                  # s->magic == SIO_MAGIC: locked and returned
    @test LK.tryGetStream(nothing) === nothing      # a NULL stream
    LK.Sclose(s)                                    # magic is SIO_CMAGIC now
    @test LK.tryGetStream(s) === nothing
end

@testset "PL_get_stream (pl-file.c:1167): the blob of an open stream, else the error of not_a_stream" begin
    gd, ld = _lr_engine()
    s = _lr_in("x")
    t = _lr_blob(ld, s)
    # the blob names the stream; SIO_INPUT asks for an input stream
    @test LK.PL_get_stream(ld, t, LK.SIO_INPUT) === s

    # a term that is no atom: not_a_stream(t, flags) with SH_ALIAS clear in the flags = domain_error(stream, T)
    @test LK.PL_get_stream(ld, _lr_int(ld, 7), LK.SIO_INPUT) === nothing
    @test _lr_formal(ld) == ("domain_error", "stream")

    # a closed stream's blob: get_stream_handle's no_stream = existence_error(stream, S)
    @test LK.closeStream(ld, s)
    @test LK.PL_get_stream(ld, t, LK.SIO_INPUT) === nothing
    @test _lr_formal(ld) == ("existence_error", "stream")

    # SIO_NOERROR clears SH_ERRORS: the same failure raises nothing
    @test LK.PL_get_stream(ld, t, LK.SIO_INPUT | LK.SIO_NOERROR) === nothing
    @test LK.PL_exception(ld, 0) == 0
end

@testset "get_nonblank and get/1,2 (pl-file.c:3697, :3723, :3731): the next non-blank code, -1 at the end" begin
    gd, ld = _lr_engine()
    ctx = LK.foreign_context{_LR}(LK.FRG_FIRST_CALL, UInt(0), nothing)

    # get_nonblank(0, chr): the current input; blanks (space, newline) are skipped, 'x' is code 120
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = _lr_in("  \n x")
    c = _lr_var(ld)
    @test LK.get_nonblank(ld, 0, c)
    @test LK.PL_get_integer(ld, c) == 120
    # nothing is left: PL_unify_integer(chr, -1), then streamStatus
    c = _lr_var(ld)
    @test LK.get_nonblank(ld, 0, c)
    @test LK.PL_get_integer(ld, c) == -1

    # get/1 is get_nonblank(0, A1)
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = _lr_in("\t\n7")
    c = _lr_var(ld)
    @test LK.pl_get1_va(ld, c, 1, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, c) == Int('7')

    # get/2 is get_nonblank(A1, A2): A1 the stream blob
    s = _lr_in(" a b")
    a = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_stream_ref(ld, a, s)
    @test LK.pl_get2_va(ld, a, 2, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, a + 1) == Int('a')
    # a second call continues after the first non-blank
    b = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_stream_ref(ld, b, s)
    @test LK.pl_get2_va(ld, b, 2, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, b + 1) == Int('b')

    # a result that does not unify: get(S, 0'r) when the next non-blank is 'q' fails
    s2 = _lr_in("q")
    d = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_stream_ref(ld, d, s2)
    @test LK.PL_put_integer(ld, d + 1, Int('r'))
    @test LK.pl_get2_va(ld, d, 2, ctx) == LK.FFALSE
end

@testset "size_stream and \$size_stream/2 (pl-file.c:6423-6451): the size of a file, a permission error for the rest" begin
    gd, ld = _lr_engine()
    ctx = LK.foreign_context{_LR}(LK.FRG_FIRST_CALL, UInt(0), nothing)

    # a memory stream has no data object: Ssize < 0 and S__seterror(s) with ESPIPE (pl-stream.c:2041), so the stream is in error and
    # PL_release_stream (streamStatus) reports io_error(read, S) (swipl 10.1.20: open(pipe(cat), read, S), '$size_stream'(S, X) raises it,
    # "Illegal seek"), before the permission_error(reposition, stream, A1) after it is reached
    ms = _lr_in("abc")
    a = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_stream_ref(ld, a, ms)
    @test !LK.size_stream(ld, a, a + 1)
    @test _lr_formal(ld) == ("io_error", "read")

    # a file of 5 bytes: Ssize = 5, unified with A2
    mktempdir() do dir
        path = joinpath(dir, "five.txt")
        write(path, "12345")
        fs, errno = LK.Sopen_file(path, "r")
        @test fs !== nothing
        b = LK.PL_new_term_refs(ld, 2)
        @test LK.unify_stream_ref(ld, b, fs)
        @test LK.size_stream(ld, b, b + 1)
        @test LK.PL_get_integer(ld, b + 1) == 5
        # the predicate's body is the same call; a wrong size does not unify
        c = LK.PL_new_term_refs(ld, 2)
        @test LK.unify_stream_ref(ld, c, fs)
        @test LK.PL_put_integer(ld, c + 1, 6)
        @test LK.pl_size_stream2_va(ld, c, 2, ctx) == LK.FFALSE
        d = LK.PL_new_term_refs(ld, 2)
        @test LK.unify_stream_ref(ld, d, fs)
        @test LK.PL_put_integer(ld, d + 1, 5)
        @test LK.pl_size_stream2_va(ld, d, 2, ctx) == LK.FTRUE
        LK.closeStream(ld, fs)
    end

    # a term that is no stream: term_stream_handle raises domain_error(stream_or_alias, T) (SH_ALIAS is set)
    e = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_integer(ld, e, 3)
    @test !LK.size_stream(ld, e, e + 1)
    @test _lr_formal(ld) == ("domain_error", "stream_or_alias")
end

@testset "sys_io_stream (pl-file.c:6389): the descriptor of a standard stream, -1 and domain_error(file_stream, T) for another" begin
    gd, ld = _lr_engine()
    ui = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("x"))
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    t = _lr_int(ld, 9)

    # `ref` true (s is the standard stream): the descriptor, without the error (Sfileno: 0, 1, 2)
    @test LK.sys_io_stream(ld, ui, true, t) == 0
    @test LK.sys_io_stream(ld, uo, true, t) == 1
    @test LK.sys_io_stream(ld, ue, true, t) == 2
    @test LK.PL_exception(ld, 0) == 0

    # a stream with no descriptor that is not `ref`: -1 and domain_error(file_stream, T)
    ms = _lr_in("x")
    @test LK.sys_io_stream(ld, ms, false, t) == -1
    @test _lr_formal(ld) == ("domain_error", "file_stream")

    # s == ref with fd < 0: the test is `s != ref && fd < 0`: -1, no error
    @test LK.sys_io_stream(ld, ms, true, t) == -1
    @test LK.PL_exception(ld, 0) == 0
end

@testset "readLine (pl-file.c): a line into the buffer, false at the end of the file" begin
    gd, ld = _lr_engine()
    uo_io = IOBuffer()
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, uo_io)

    # without tty_control nothing is echoed; the line ends at the newline, which is not stored
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
    buf = UInt8[]
    @test LK.readLine(ld, _lr_in("ab\ncd\n"), uo, buf)
    @test buf == UInt8[0x61, 0x62]

    # a carriage return ends the line too
    buf = UInt8[]
    @test LK.readLine(ld, _lr_in("xy\r"), uo, buf)
    @test buf == UInt8[0x78, 0x79]

    # the end of the file is false (c != EOF), what was read stays in the buffer
    buf = UInt8[]
    @test !LK.readLine(ld, _lr_in("ab"), uo, buf)
    @test buf == UInt8[0x61, 0x62]
    @test !LK.readLine(ld, _lr_in(""), uo, UInt8[])

    # DEL without tty_control is an ordinary character
    buf = UInt8[]
    @test LK.readLine(ld, _lr_in("a\x7f\n"), uo, buf)
    @test buf == UInt8[0x61, 0x7f]

    # with tty_control DEL erases: "\b \b" is echoed and the last byte dropped; the typed characters are echoed
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
    take!(uo_io)
    buf = UInt8[]
    @test LK.readLine(ld, _lr_in("ab\x7f\n"), uo, buf)
    @test buf == UInt8[0x61]
    LK.Sflush(uo)
    @test String(take!(uo_io)) == "ab\b \b"

    # a backspace at the start of the line (buffer empty) is stored as a character, as upstream falls through
    buf = UInt8[]
    @test LK.readLine(ld, _lr_in("\b\n"), uo, buf)
    @test buf == UInt8[0x08]
end

@testset "the stream blob hooks (pl-file.c:835, :850, :982, :992)" begin
    gd, ld = _lr_engine()

    # write_stream_ref: <stream>(%p) with the read side, else the write side; both: <stream>(%p,%p)
    r, bytes = _lr_written(w -> LK.write_stream_ref(w, LK.stream_ref(255, 0), 0))
    @test r === true
    @test String(bytes) == "<stream>(0xff)"
    r, bytes = _lr_written(w -> LK.write_stream_ref(w, LK.stream_ref(0, 16), 0))
    @test String(bytes) == "<stream>(0x10)"
    r, bytes = _lr_written(w -> LK.write_stream_ref(w, LK.stream_ref(1, 2), 0))
    @test String(bytes) == "<stream>(0x1,0x2)"

    # acquire_stream_ref: Sacquire of each side that is set
    s = _lr_in("x")
    n = LK.getStreamContext(gd, s)
    t = _lr_in("y")
    m = LK.getStreamContext(gd, t)
    r0, w0 = s.references[], t.references[]
    LK.acquire_stream_ref(gd, LK.stream_ref(n, 0))
    @test s.references[] == r0 + 1 && t.references[] == w0
    LK.acquire_stream_ref(gd, LK.stream_ref(0, m))
    @test s.references[] == r0 + 1 && t.references[] == w0 + 1
    LK.acquire_stream_ref(gd, LK.stream_ref(n, m))
    @test s.references[] == r0 + 2 && t.references[] == w0 + 2

    # save_stream_ref: PL_warning(...) returns false
    @test LK.save_stream_ref(gd, ld, LK.stream_ref(1, 2)) === false

    # load_stream_ref: the atom <saved-stream-ref>
    a = LK.load_stream_ref(ld, LK.Sopen_string(UInt8[], 0, "r"))
    # pl-atom.c: the record's name carries the NUL padding of a text atom after its `length` bytes
    v = LK.atomValue(gd.atoms, a)
    @test v.length == 18 && String(v.name[1:(v.length)]) == "<saved-stream-ref>"
end

# Hand-written from pl-file.c acquire_stream_ref/release_stream_ref: the counts are C state, which swipl cannot be asked.
# The atom collector's own calls are in test/core_lang/test_s13b1c_wb.jl.
@testset "a stream blob holds one reference per side until released; closing does not wait for it" begin
    gd, ld = _lr_engine()
    @test LK.stream_blob.release === LK.release_stream_ref
    s = _lr_in("x")
    fid = LK.PL_open_foreign_frame(ld)
    r0 = s.references[]
    b = _lr_blob(ld, s)
    @test s.references[] == r0 + 1                            # acquired by the new blob
    a = LK.PL_get_atom(ld, b)
    w = LK.blob_handle(a)
    @test LK.release_stream_ref(ld, w)
    @test s.references[] == r0
    LK.acquire_stream_ref(ld, w)
    @test s.references[] == r0 + 1
    n = s.context
    @test LK.closeStream(ld, s)                             # closed with the reference still held
    @test s.magic != LK.SIO_MAGIC
    @test s.erased
    @test gd.stream_table[n] === nothing                    # the closed stream is not held by the table
    @test LK.release_stream_ref(ld, w)                      # its number names no stream any more
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "closeFiles (pl-file.c): close every stream that is not SIO_NOCLOSE, with the close_on_abort message" begin
    gd, ld = _lr_engine()
    s = _lr_in("x")
    LK.getStreamContext(gd, s)
    keep = _lr_in("y")
    keep.flags |= LK.SIO_NOCLOSE
    LK.getStreamContext(gd, keep)

    LK.closeFiles(ld, false)
    @test LK.tryGetStream(s) === nothing            # closed
    @test s.magic != LK.SIO_MAGIC
    @test LK.tryGetStream(keep) === keep            # SIO_NOCLOSE is left alone when `all` is false
    @test LK.PL_exception(ld, 0) == 0
end

@testset "file_name_to_atom (pl-file.c): the filename bytes in the REP_FN encoding" begin
    gd, ld = _lr_engine()
    w = LK.file_name_to_atom(ld, Vector{UInt8}(codeunits("a/b.pl")))
    @test w == LK.file_name_to_atom(ld, Vector{UInt8}(codeunits("a/b.pl")))     # one atom per text
    @test w != LK.file_name_to_atom(ld, Vector{UInt8}(codeunits("a/c.pl")))
    # the same text as the atom the term layer makes
    @test w == LK._atom_word!(ld, lk_sym(_LR, Symbol("a/b.pl")))
    # SWI-Prolog.h: REP_FN is REP_MB, the locale's multibyte, but on Windows REP_UTF8
    @test LK.REP_FN == (Sys.iswindows() ? LK.REP_UTF8 : LK.REP_MB)
    # a multibyte name is decoded (the tests run in a UTF-8 locale), the same atom as the text "é.pl"
    @test LK.file_name_to_atom(ld, Vector{UInt8}(codeunits("é.pl"))) ==
        LK._atom_word!(ld, lk_sym(_LR, Symbol("é.pl")))
    @test LK.file_name_to_atom(ld, UInt8[]) == LK._atom_word!(ld, lk_sym(_LR, Symbol("")))
end
