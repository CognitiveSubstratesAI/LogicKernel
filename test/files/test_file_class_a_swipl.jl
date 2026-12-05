# ORIGINAL: PORT-Q7's gate — the class-A functions of pl-file.c (src/os/pl-file.jl): setFileNameStream_unlocked, symbol_not_a_stream, getExistingStreamContext, referenceStandardStreams, unreferenceStandardStreams, PL_acquire_stream, PL_release_stream_noerror, PL_get_stream_handle, PL_get_stream_from_blob, PL_current_input, PL_current_output, _PL_stream, _PL_streams, newline_domain_error and put/1,2; upstream has no such test.
# test/files/test_file_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's interface and the
# shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# The C-interface functions (PL_get_stream_handle ...) are not reachable from a Prolog goal, so their expected values are
# written from pl-file.c at the pin 18168e62 and from what swipl 10.1.20 answers to the goal that reaches the same error:
#   put(foo)                  -> type_error(character, foo)          put(1.5)  -> type_error(character, 1.5)
#   put(-1)                   -> type_error(character_code, -1)      put(_)    -> instantiation_error
#   put(nostream, 97)         -> existence_error(stream, nostream)   put(1, 97) -> domain_error(stream_or_alias, 1)
#   put(user_input, 97)       -> permission_error(write, stream, user_input)
#   get_char(user_output, _)  -> permission_error(read, stream, user_output)
#   open(F, write, S, [newline(detect)]) -> domain_error(newline, detect)
#   put(97), put(a) write `a`; put(98) writes `b`; put(233) writes the two bytes C3 A9 on a UTF-8 stream.
# A blob's culprit (a stream's blob, an exception term a goal cannot name) is checked as "an exception is pending" only.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/os/pl-file.jl, src/os/pl-stream.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _q7_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

_q7_formal_text(ld) = (f = _q7_formal(ld); f === nothing ? nothing : _rcanonical(f))

"A new term reference holding `v`."
function _q7_ref(ld, v::_R)::Int
    ref = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, ref + 1, v, LK.PutVarMap())
    return ref
end

"A memory output stream on UTF-8, with the buffer and size it writes into."
function _q7_memout()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    w.encoding = LK.ENC_UTF8
    return w, bufp, sizep
end

"A memory input stream on the bytes of `text`."
function _q7_memin(text::String)
    bytes = Vector{UInt8}(codeunits(text))
    return LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
end

"""
`goal` run with the current output a memory stream (optionally named `alias`): the answer lines and
the bytes the goal wrote. The current output before is restored; the memory stream is closed.
"""
function _q7_row(db::_RDB, goal::_R; alias::Union{Nothing, String}=nothing)
    ld = db.ld
    w, bufp, sizep = _q7_memout()
    slot = LK.SNO_CURRENT_OUTPUT + 1
    old = ld.IO_streams[slot]
    ld.IO_streams[slot] = w
    alias === nothing || LK.aliasStream(db.gd, w, _rs(alias))
    lines = try
        first.(_rcall(db, goal))
    finally
        ld.IO_streams[slot] = old
    end
    alias === nothing || LK.unaliasStream(db.gd, w, _rs(alias))
    LK.Sclose(w)
    return lines, sizep[] == 0 ? UInt8[] : copy(bufp[][1:sizep[]])
end

@testset "constants: SH_NOPAIR, SH_TRYLOCK and SIO_TRYLOCK are pl-file.c's and SWI-Stream.h's values" begin
    @test LK.SH_NOPAIR == 0x20
    @test LK.SH_TRYLOCK == 0x40
    @test LK.SIO_TRYLOCK == LK.SIO_CLOSING
    # distinct from the older SH_* bits, so a flag word keeps its meaning
    olds = (LK.SH_ERRORS, LK.SH_ALIAS, LK.SH_INPUT, LK.SH_OUTPUT)
    @test all(b -> (b & (LK.SH_NOPAIR | LK.SH_TRYLOCK)) == 0, olds)
end

@testset "put/1 and put/2 write a code to the current output / a stream, as put_code/1,2" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    @test _q7_row(db, _rf("put", _rg(97))) == (["put(97)"], UInt8[0x61])
    @test _q7_row(db, _rf("put", _rs("a"))) == (["put(a)"], UInt8[0x61])
    @test _q7_row(db, _rf("put", _rg(233))) == (["put(233)"], UInt8[0xc3, 0xa9])
    lines, out = _q7_row(db, _rf("put", _rs("q7out"), _rg(98)); alias="q7out")
    @test (lines, out) == (["put(q7out,98)"], UInt8[0x62])
    # the errors, written from swipl 10.1.20 (header)
    for (goal, formal) in (
        (_rf("put", _rs("foo")), "type_error(character,foo)"),
        (_rf("put", _rg(1.5)), "type_error(character,1.5)"),
        (_rf("put", _rg(-1)), "type_error(character_code,-1)"),
        (_rf("put", _rv(1)), "instantiation_error"),
        (_rf("put", _rs("nostream"), _rg(97)), "existence_error(stream,nostream)"),
        (_rf("put", _rg(1), _rg(97)), "domain_error(stream_or_alias,1)"),
        (_rf("put", _rs("user_input"), _rg(97)), "permission_error(write,stream,user_input)")
    )
        lines, out = _q7_row(db, goal)
        @test lines == ["exception(" * formal * ")"]
        @test isempty(out)                       # nothing was written
    end
end

@testset "PL_get_stream_handle: an alias or a blob names its stream, else the error is raised" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    gd, ld = db.gd, db.ld
    LK.PL_open_foreign_frame(ld)
    r = _q7_ref(ld, _rs("user_output"))
    @test LK.PL_get_stream_handle(ld, r) === LK.Suser_output(ld)
    @test ld.exception_term == 0
    r = _q7_ref(ld, _rs("user_input"))
    @test LK.PL_get_stream_handle(ld, r) === LK.Suser_input(ld)
    r = _q7_ref(ld, _rs("foo"))
    @test LK.PL_get_stream_handle(ld, r) === nothing
    @test _q7_formal_text(ld) == "existence_error(stream,foo)"
    r = _q7_ref(ld, _rg(Int64(1)))
    @test LK.PL_get_stream_handle(ld, r) === nothing
    @test _q7_formal_text(ld) == "domain_error(stream_or_alias,1)"
    # a stream's blob names the stream; once it is closed the blob names nothing
    s = _q7_memin("x")
    r = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, r, s)
    @test LK.PL_get_stream_handle(ld, r) === s
    @test ld.exception_term == 0
    LK.Sclose(s)
    @test LK.PL_get_stream_handle(ld, r) === nothing
    @test ld.exception_term != 0
    LK.PL_clear_exception(ld)
end

@testset "PL_get_stream_from_blob: the SIO_* flags ask the mode, SIO_NOERROR keeps the error back" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    gd, ld = db.gd, db.ld
    LK.PL_open_foreign_frame(ld)
    w, _, _ = _q7_memout()
    r = _q7_memin("abc")
    LK.aliasStream(gd, w, _rs("q7w"))
    LK.aliasStream(gd, r, _rs("q7r"))
    # no mode asked: the stream, whatever its direction; an `Int` flag word is taken as the `UInt32`
    @test LK.PL_get_stream_from_blob(ld, _rs("q7w"), UInt32(0)) === w
    @test LK.PL_get_stream_from_blob(ld, _rs("q7r"), 0) === r
    @test LK.PL_get_stream_from_blob(ld, _rs("q7w"), LK.SIO_OUTPUT) === w
    @test LK.PL_get_stream_from_blob(ld, _rs("q7r"), LK.SIO_INPUT) === r
    # both modes asked: each is allowed, so the stream of either direction is the answer
    @test LK.PL_get_stream_from_blob(ld, _rs("q7r"), LK.SIO_INPUT | LK.SIO_OUTPUT) === r
    @test LK.PL_get_stream_from_blob(ld, _rs("q7w"), LK.SIO_INPUT | LK.SIO_OUTPUT) === w
    @test ld.exception_term == 0
    # the wrong mode: the permission error, or none with SIO_NOERROR
    @test LK.PL_get_stream_from_blob(ld, _rs("q7w"), LK.SIO_INPUT) === nothing
    @test _q7_formal_text(ld) == "permission_error(read,stream,q7w)"
    @test LK.PL_get_stream_from_blob(ld, _rs("q7r"), LK.SIO_OUTPUT) === nothing
    @test _q7_formal_text(ld) == "permission_error(write,stream,q7r)"
    @test LK.PL_get_stream_from_blob(ld, _rs("q7w"), LK.SIO_INPUT | LK.SIO_NOERROR) === nothing
    @test ld.exception_term == 0
    @test LK.PL_get_stream_from_blob(ld, _rs("q7r"), LK.SIO_OUTPUT | LK.SIO_NOERROR) === nothing
    @test ld.exception_term == 0
    # SIO_NOERROR does not hide the stream
    @test LK.PL_get_stream_from_blob(ld, _rs("q7w"), LK.SIO_OUTPUT | LK.SIO_NOERROR) === w
    # an unknown alias: the existence error, or none with SIO_NOERROR
    @test LK.PL_get_stream_from_blob(ld, _rs("q7none"), UInt32(0)) === nothing
    @test _q7_formal_text(ld) == "existence_error(stream,q7none)"
    @test LK.PL_get_stream_from_blob(ld, _rs("q7none"), LK.SIO_NOERROR) === nothing
    @test ld.exception_term == 0
    # the standard streams, as put/2 sees them (swipl: put(user_input, 97))
    @test LK.PL_get_stream_from_blob(ld, _rs("user_input"), LK.SIO_OUTPUT) === nothing
    @test _q7_formal_text(ld) == "permission_error(write,stream,user_input)"
    @test LK.PL_get_stream_from_blob(ld, _rs("user_output"), LK.SIO_OUTPUT) === LK.Suser_output(ld)
    # a stream's blob
    b = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, b, w)
    a = LK.PL_get_atom(ld, b)
    @test LK.PL_get_stream_from_blob(ld, a, LK.SIO_OUTPUT) === w
    @test LK.PL_get_stream_from_blob(ld, a, LK.SIO_INPUT) === nothing
    @test ld.exception_term != 0                 # (the culprit is the blob: only "pending" is checked)
    LK.PL_clear_exception(ld)
    @test LK.PL_get_stream_from_blob(ld, a, LK.SIO_INPUT | LK.SIO_NOERROR) === nothing
    @test ld.exception_term == 0
    LK.unaliasStream(gd, w, nothing)
    LK.unaliasStream(gd, r, nothing)
    LK.Sclose(w)
    LK.Sclose(r)
end

@testset "symbol_not_a_stream and newline_domain_error raise the domain errors, false" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    @test LK.symbol_not_a_stream(ld, _rs("foo")) === false
    @test _q7_formal_text(ld) == "domain_error(stream_or_alias,foo)"
    # swipl: open(F, write, S, [newline(detect)]) -> domain_error(newline, detect)
    @test LK.newline_domain_error(ld, _rs("detect"), "detect only allowed for input streams") ===
          false
    @test _q7_formal_text(ld) == "domain_error(newline,detect)"
end

@testset "setFileNameStream_unlocked / fileNameStream; getExistingStreamContext" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    gd, ld = db.gd, db.ld
    s = _q7_memin("x")
    @test LK.fileNameStream(gd, s) === nothing
    @test LK.setFileNameStream_unlocked(gd, s, _rs("f.pl")) === nothing
    @test lk_name(LK.fileNameStream(gd, s)) == "f.pl"
    # a new name replaces the old; `''` and `nothing` forget it
    LK.setFileNameStream_unlocked(gd, s, _rs("g.pl"))
    @test lk_name(LK.fileNameStream(gd, s)) == "g.pl"
    LK.setFileNameStream_unlocked(gd, s, _rs(""))
    @test LK.fileNameStream(gd, s) === nothing
    LK.setFileNameStream_unlocked(gd, s, _rs("h.pl"))
    LK.setFileNameStream_unlocked(gd, s, nothing)
    @test LK.fileNameStream(gd, s) === nothing
    # setFileNameStream is the unlocked function and `true`
    @test LK.setFileNameStream(gd, s, _rs("k.pl")) === true
    @test lk_name(LK.fileNameStream(gd, s)) == "k.pl"
    @test LK.setFileNameStream(gd, s, nothing) === true
    @test LK.fileNameStream(gd, s) === nothing
    # the name belongs to its stream
    t = _q7_memin("y")
    LK.setFileNameStream_unlocked(gd, s, _rs("only-s"))
    @test LK.fileNameStream(gd, t) === nothing
    # getExistingStreamContext: nothing for a stream Prolog does not know, its number once it does
    @test LK.getExistingStreamContext(t) === nothing
    n = LK.getStreamContext(gd, t)
    @test n > 0
    @test LK.getExistingStreamContext(t) == n
    # the standard streams are known from initIO
    for std in (LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld))
        @test LK.getExistingStreamContext(std) isa Int
        @test LK.getExistingStreamContext(std) == std.context
    end
    LK.Sclose(s)
    LK.Sclose(t)
end

@testset "_PL_stream, _PL_streams, PL_current_input, PL_current_output" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    @test LK._PL_streams(ld) === ld.IO_streams
    @test length(LK._PL_streams(ld)) == 6
    @test LK._PL_stream(ld, LK.SNO_USER_INPUT) === LK.Suser_input(ld)
    @test LK._PL_stream(ld, 1) === LK.Suser_output(ld)
    @test LK._PL_stream(ld, LK.SNO_USER_ERROR) === LK.Suser_error(ld)
    @test LK._PL_stream(ld, LK.SNO_CURRENT_OUTPUT) === LK.Scurout(ld)
    @test LK._PL_stream(ld, LK.SNO_CURRENT_INPUT) === LK.Scurin(ld)
    @test LK._PL_stream(ld, LK.SNO_PROTOCOL) === nothing
    for i in 0:5
        @test LK._PL_stream(ld, i) === LK._PL_streams(ld)[i + 1]
    end
    # the current streams are those of the local data, set
    @test LK.Scurout(ld) !== nothing && LK.Scurin(ld) !== nothing
    @test LK.PL_current_output(ld) === LK.Scurout(ld)
    @test LK.PL_current_input(ld) === LK.Scurin(ld)
    # a closed current stream is `nothing`; so is an unset one
    w, _, _ = _q7_memout()
    r = _q7_memin("x")
    old_out = ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1]
    old_in = ld.IO_streams[LK.SNO_CURRENT_INPUT + 1]
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = w
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = r
    @test LK.PL_current_output(ld) === w
    @test LK.PL_current_input(ld) === r
    LK.Sclose(w)
    LK.Sclose(r)
    @test LK.PL_current_output(ld) === nothing
    @test LK.PL_current_input(ld) === nothing
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = nothing
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = nothing
    @test LK.PL_current_output(ld) === nothing
    @test LK.PL_current_input(ld) === nothing
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = old_out
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = old_in
end

@testset "PL_acquire_stream, PL_release_stream_noerror" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    w, _, _ = _q7_memout()
    @test LK.PL_acquire_stream(w) === w
    @test LK.PL_release_stream_noerror(ld, w) === true
    @test ld.exception_term == 0
    LK.Sclose(w)
    @test w.magic == LK.SIO_CMAGIC
    @test LK.PL_acquire_stream(w) === nothing
    @test LK.PL_release_stream_noerror(ld, w) === true      # a closed stream: still true, no exception
    @test ld.exception_term == 0
    @test LK.PL_acquire_stream(LK.Suser_output(ld)) === LK.Suser_output(ld)
end

@testset "referenceStandardStreams / unreferenceStandardStreams: one reference per standard index" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    # the current streams are the user streams, the protocol is unset: user_output is held twice
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = LK.Suser_input(ld)
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = LK.Suser_output(ld)
    ld.IO_streams[LK.SNO_PROTOCOL + 1] = nothing
    counts = IdDict{Any, Int}()
    for s in ld.IO_streams
        s === nothing || (counts[s] = get(counts, s, 0) + 1)
    end
    @test length(counts) == 3
    @test counts[LK.Suser_input(ld)] == 2 && counts[LK.Suser_output(ld)] == 2
    @test counts[LK.Suser_error(ld)] == 1
    before = IdDict{Any, Int}(s => s.references for s in keys(counts))
    @test LK.referenceStandardStreams(ld) === nothing
    for (s, n) in counts
        @test s.references == before[s] + n
    end
    @test LK.unreferenceStandardStreams(ld) === nothing
    for s in keys(counts)
        @test s.references == before[s]
    end
    # an unset index holds no reference: with the current output unset, user_output is held once
    ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = nothing
    LK.referenceStandardStreams(ld)
    @test LK.Suser_output(ld).references == before[LK.Suser_output(ld)] + 1
    @test LK.Suser_input(ld).references == before[LK.Suser_input(ld)] + 2
    LK.unreferenceStandardStreams(ld)
    @test LK.Suser_output(ld).references == before[LK.Suser_output(ld)]
end
