# ORIGINAL: streams over objects (packages/xpce/src/itf/iostream.c). The expected values are read from iostream.c, whose lines are
# named; the objects are text buffers, the streams the kernel's.
include("booted_streams.jl")

"The record of a stream over `obj` with this encoding."
opened(obj, enc) = X.open_object(X.instance(obj), 0, enc)
function read_(h, n)
    buf = zeros(UInt8, n * WCHAR)
    r = X.Sread_object(h, buf, length(buf))
    return (r, r < 0 ? "" : narrow(buf, r))
end
write_(h, s) = X.Swrite_object(h, wide(s), length(s) * WCHAR)

@testset "reading (iostream.c:57-119)" begin
    h = opened(buffer("héλlo"), X.ENC_WCHAR)
    @test read_(h, 2) == (2WCHAR, "hé") && h.point == 2
    @test read_(h, 9) == (3WCHAR, "λlo") && h.point == 5
    @test read_(h, 9) == (0, "")

    h = opened(buffer("héllo"), X.ENC_OCTET)
    buf = zeros(UInt8, 9)
    @test X.Sread_object(h, buf, 3) == 3 && buf[1:4] == [0x68, 0xe9, 0x6c, 0x00] &&
        h.point == 3
    @test X.Sread_object(h, buf, 9) == 2 && buf[1:2] == b"lo" && h.point == 5
    # wide text as bytes: nothing is stored, but the count is the text's (iostream.c:102-107)
    h = opened(buffer("λμ"), X.ENC_OCTET)
    fill!(buf, 0xff)
    @test X.Sread_object(h, buf, 9) == 2 && all(==(0xff), buf) && h.point == 2
end

@testset "writing (iostream.c:122-181)" begin
    tb = buffer("")
    h = opened(tb, X.ENC_WCHAR)
    @test write_(h, "héllo") == 5WCHAR && h.point == 5
    @test write_(h, "λ") == WCHAR && h.point == 6 && content(tb) == "hélloλ"
    @test X.Swrite_object(h, wide("!?"), WCHAR) == WCHAR && content(tb) == "hélloλ!"

    tb = buffer("")
    h = opened(tb, X.ENC_OCTET)
    @test X.Swrite_object(h, UInt8[0x61, 0xe9, 0x62], 2) == 2 && h.point == 2 &&
        content(tb) == "aé"

    # an object that cannot be written
    h = opened(kept(X.Stream(new(:ClassStream))), X.ENC_OCTET)
    @test caught(
        () -> failing(() -> X.Swrite_object(h, UInt8[0x61], 1)), X.NAME_cannotSeekNonFile
    ) ==
        ((-1, Libc.EIO), X.NAME_cannotSeekNonFile)
    @test h.point == 0
end

@testset "seeking (iostream.c:188-225)" begin
    h = opened(buffer("hello"), X.ENC_WCHAR)
    @test X.Sseek_object(h, 2WCHAR, X.SIO_SEEK_SET) == 2WCHAR && h.point == 2
    @test X.Sseek_object(h, WCHAR, X.SIO_SEEK_CUR) == 3WCHAR && h.point == 3
    @test X.Sseek_object(h, -2WCHAR, X.SIO_SEEK_CUR) == WCHAR && h.point == 1      # `usize` is an int: a signed division
    @test X.Sseek_object(h, 2WCHAR, X.SIO_SEEK_END) == 3WCHAR && h.point == 3
    @test failing(() -> X.Sseek_object(h, 0, 3)) == (-1, Libc.EINVAL) && h.point == 3
    h = opened(buffer("hello"), X.ENC_OCTET)
    @test X.Sseek_object(h, 3, X.SIO_SEEK_SET) == 3 &&
        X.Sseek_object(h, 1, X.SIO_SEEK_END) == 4 && h.point == 4
    h = opened(kept(X.Stream(new(:ClassStream))), X.ENC_OCTET)                     # no size_as_file
    @test failing(() -> X.Sseek_object(h, 0, X.SIO_SEEK_END)) == (-1, Libc.EPIPE)
end

@testset "a freed object (iostream.c:65, 131, 197, 232)" begin
    tb = buffer("abc")
    h = opened(tb, X.ENC_WCHAR)
    X.freeObject(tb)
    @test failing(() -> read_(h, 1)[1]) == (-1, Libc.EIO)
    @test failing(() -> write_(h, "x")) == (-1, Libc.EIO)
    @test failing(() -> X.Sseek_object(h, 0, X.SIO_SEEK_SET)) == (-1, Libc.EIO)
    @test failing(() -> X.Sclose_object(h)) == (-1, Libc.EIO)
end

@testset "the functions of the stream (iostream.c:246-251)" begin
    tb = buffer("hello")
    h = opened(tb, X.ENC_OCTET)
    # the `size` bytes of the stream's buffer from `from` on
    mem = fill(0xff, 6)
    @test X.Sfilter_read(h, mem, 3, 2) == 2 &&
        mem == [0xff, 0xff, UInt8('h'), UInt8('e'), 0xff, 0xff]
    @test X.Sfilter_write(h, UInt8['-', 'a', 'b', '-'], 2, 2) == 2 &&
        content(tb) == "heabllo"
    @test X.Sfilter_seek64(h, 1, X.SIO_SEEK_SET) == (1, 0)
    @test failing(() -> X.Sfilter_seek64(h, 1, 3))[1] == (-1, Libc.EINVAL)
    @test X.Sfilter_seek_slots(h) == X.SSLOT_SEEK
end

@testset "a stream over an object (iostream.c:337-384)" begin
    tb = buffer("hello")
    flags(mode) = (s=X.Sopen_object(tb, mode); f=s.flags; X.Sclose(s); f)
    @test flags("r") == X.SIO_TEXT | X.SIO_RECORDPOS | X.SIO_INPUT
    @test flags("w") == X.SIO_TEXT | X.SIO_RECORDPOS | X.SIO_OUTPUT
    @test flags("rb") == X.SIO_RECORDPOS | X.SIO_INPUT
    @test flags("rr") == X.SIO_TEXT | X.SIO_INPUT
    @test flags("wbr") == X.SIO_OUTPUT

    s = X.Sopen_object(tb, "r")
    @test s.encoding == over(s).encoding == X.ENC_WCHAR && over(s).object == tb &&
        over(s).point == 0
    @test X.codeRefsObject(tb) == 1                              # the stream's (iostream.c:372)
    @test X.Sclose(s) == 0 && closed(s) && X.codeRefsObject(tb) == 0 && !X.isFreedObj(tb)
    s = X.Sopen_object(tb, "rb")
    @test s.encoding == over(s).encoding == X.ENC_OCTET
    X.Sclose(s)

    for mode in ("a", "", "rx", "wbt")
        @test failing(() -> X.Sopen_object(tb, mode)) == (nothing, Libc.EINVAL)
    end
    @test X.codeRefsObject(tb) == 0

    # closing frees an object nobody else refers to (iostream.c:237-238)
    tb = X.TextBuffer(new(:ClassTextBuffer))
    s = X.Sopen_object(tb, "r")
    @test X.Sclose(s) == 0 && X.isFreedObj(tb)
end

@testset "characters through the kernel's stream (iostream.c:246-251, 372-384)" begin
    tb = buffer("héλ\nlo")
    s = X.Sopen_object(tb, "r")
    @test [X.Sgetcode(s) for _ in 1:7] == [Int.(collect("héλ\nlo")); X.EOF]
    @test s.posbuf.lineno == 2 && over(s).point == 6
    @test X.Sseek(s, 2WCHAR, X.SIO_SEEK_SET) == 0 && X.Sgetcode(s) == Int('λ')
    @test X.Sclose(s) == 0
    s = X.Sopen_object(buffer("aé"), "rb")
    @test [X.Sgetc(s) for _ in 1:3] == [0x61, 0xe9, X.EOF] && X.Sclose(s) == 0

    # what is written is in the stream's buffer until it is flushed or closed
    tb = buffer("old")
    s = X.Sopen_object(tb, "w")
    @test all(c -> X.Sputcode(Int(c), s) == Int(c), "λ1") && content(tb) == "old"
    @test X.Sflush(s) == 0 && content(tb) == "λ1old" && over(s).point == 2
    @test X.Sputcode(Int('.'), s) == Int('.') && X.Sclose(s) == 0 && content(tb) == "λ1.old"

    # an object that is freed: the kernel sees the function's -1
    s = X.Sopen_object(tb, "r")
    X.freeObject(tb)
    @test X.Sgetcode(s) == X.EOF && X.Sferror(s) != 0 && X.Sclose(s) == -1
end

# ── files and resources ──────────────────────────────────────────────────────────────────────────

"What opening a file gives, what the function that reads the byte order mark says, and the calls."
const FILE = Ref{Any}(nothing)
const BOM = Ref(true)
const STEPS = Any[]
standin(:Sopen_iri_or_file, (path, mode) -> (push!(STEPS, (:open, path, mode)); FILE[]))
standin(:doBOMFile, f -> (push!(STEPS, (:bom, f.status, f.fd)); BOM[]))
standin(
    :setStreamEncodingSourceSink,
    (f, s) -> (push!(STEPS, (:encoding, X.FileObj(f).status, s)); true)
)
standin(:closeFile, f -> true)
steps() = (seen=copy(STEPS); empty!(STEPS); seen)

@testset "a file (iostream.c:261-312)" begin
    f = kept(X.FileObj(new(:ClassFile, name("/tmp/s13x38"))))
    path = X.strName(X.getOsNameFile(f))
    other = memory()
    f.fd = other
    s = memory()
    FILE[] = (s, 0)
    empty!(STEPS)
    # reading: the mark first, then the encoding; writing: the encoding first. While they run the file is the open one
    @test X.Sopen_object(f, "r") === s
    @test steps() ==
        [(:open, path, "r"), (:bom, X.NAME_read, s), (:encoding, X.NAME_read, s)]
    @test X.Sopen_object(f, "w") === s
    @test steps() ==
        [(:open, path, "w"), (:encoding, X.NAME_write, s), (:bom, X.NAME_write, s)]
    @test f.fd === other && f.status == X.NAME_closed
    @test X.Sopen_object(f, "wb") === s && steps() == [(:open, path, "wb")]
    # another mode has no mark, and `rc = 0` makes it fail
    @test X.Sopen_object(f, "a") === nothing &&
        [c[1] for c in steps()] == [:open, :encoding]
    BOM[] = false
    @test X.Sopen_object(f, "r") === nothing && [c[1] for c in steps()] == [:open, :bom]
    @test X.Sopen_object(f, "w") === nothing && f.fd === other && f.status == X.NAME_closed
    BOM[] = true

    for (mode, newline) in (
        (X.NAME_posix, X.SIO_NL_POSIX),
        (X.NAME_dos, X.SIO_NL_DOS),
        (name("detect"), X.SIO_NL_DETECT)
    )
        X.@assign f newline_mode mode
        X.Sopen_object(f, "r")
        @test s.newline == newline
    end

    FILE[] = (nothing, Libc.ENOENT)
    @test caught(() -> X.Sopen_object(f, "r"), X.NAME_openFile) ==
        (nothing, X.NAME_openFile)
    f.fd = nothing
end

@testset "a resource (iostream.c:313-343)" begin
    rc = kept(X.RC(new(:ClassRC, name("icon"))))
    T = X.GD.TheCallbackFunctions
    asked = Any[]
    s = memory()
    answer = Ref{Any}(s)
    T.rc_open = (nm, class, mode) -> (push!(asked, (nm, class, mode)); answer[])
    T.setHostContext = ctx -> (push!(asked, ctx); X.instance(X.NAME_pce))
    @test X.Sopen_object(rc, "rb") === s && asked == [("icon", nothing, "rb")]     # no context: it is not set
    empty!(asked)
    X.@assign rc rc_class name("image")
    X.@assign rc context X.NAME_user
    @test X.Sopen_object(rc, "r") === s
    @test asked == [X.NAME_user, ("icon", "image", "r"), X.NAME_pce]               # and the old one again
    answer[] = nothing
    @test caught(() -> X.Sopen_object(rc, "r"), X.NAME_openFile) ==
        (nothing, X.NAME_openFile)

    # without a host that opens resources it is an object like another
    T.rc_open = T.setHostContext = nothing
    @test over(X.Sopen_object(rc, "r")).object == rc
end

if !Sys.iswindows()
    @testset "a file on a path (file.c:1254)" begin
        dir = mktempdir()
        touch(joinpath(dir, "tmp"))
        f = kept(X.FileObj(new(:ClassFile, name("tmp"))))
        # there is no such variable: that directory is passed over, and is not taken for "/"
        @test X.findFile(f, text("\$S13XRD6_NONE:" * dir), X.DEFAULT)
        @test str(f.path) == joinpath(dir, "tmp")
    end
end

@testset "a format with a character over its third byte (error.c:730)" begin
    id = name("s13xrd5")
    new(:ClassError, id, X.CtoString("aé%s"))
    @test caught(() -> X.errorPce(X.GD.PCE, id, X.NAME_box), id) == (false, id)
end

# ── what a saved object holds: a `char`, which is signed (save.c:773, 833) ───────────────────────────
# from here on errors are noted only: this one ends the process
const LOAD_ERRORS = Any[]
standin(
    :errorPce, (o, id, args...) -> (push!(LOAD_ERRORS, (id, map(X.valInt, args)...)); false)
)

@testset "a byte above 127 in a saved object" begin
    X.GD.restoreVersion = X.SAVEVERSION
    @test !X.loadExtensionsObject(X.instance(X.GD.PCE), memory("\xe9"))
    @test LOAD_ERRORS == [(X.NAME_illegalCharacter, -23, 1)]
    empty!(LOAD_ERRORS)

    word(n) = String(UInt8[0, 0, 0, n])
    saved = word(length(X.SAVEMAGIC)) * X.SAVEMAGIC * word(X.SAVEVERSION) * "n\xe9"
    f = kept(X.FileObj(new(:ClassFile, name("/tmp/s13xrd5"))))
    FILE[] = (memory(saved), 0)
    @test X.getObjectSourceSink(f) === nothing
    @test LOAD_ERRORS == [(X.NAME_illegalCharacter, -23, ncodeunits(saved))]
end
