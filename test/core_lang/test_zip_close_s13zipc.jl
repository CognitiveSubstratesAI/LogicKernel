# ORIGINAL: direct calls of pl-zip.c's close paths (`close_zipper`, `Sclose_zip_entry`, `zip_close_/2`; src/pl-zip.jl, step S13ZIPC): which local data a
# close reports in, what is raised and which atom references the delayed close takes. Expected values from the C text of the pin
# (src/pl-zip.c @ 18168e629eab); swipl 10.1.20 on `/dev/full` reports `I/O error in write on stream ... (No space left on device)` at `zip_close/1`.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer, through the local data the closes raise in: src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _ZCLD = LK.PL_local_data{_ZC}

"Two engines on one database, each with its foreign frame open."
function _zc_engines()
    gd = LK.setupProlog(_ZC)
    a, b = _ZCLD(gd), _ZCLD(gd)
    LK.PL_open_foreign_frame(a)
    LK.PL_open_foreign_frame(b)
    return gd, a, b
end

_zc_zipper() = LK.zipper{_ZCLD}("p", UInt64(0), 0)

# the reference count of the atom of a zipper's blob
function _zc_refs(ld, z)
    a = LK.fetchAtomArray(ld.atoms, LK.indexAtom(z.symbol))
    return @atomic a.references
end

@testset "S13ZIPC: a failed close of a file archive is raised in the closing local data" begin
    if ispath("/dev/full")
        _, ld, _ = _zc_engines()
        # without local data: the minizip error only
        z = _zc_zipper()
        z.writer = LK.zipOpen2_64("/dev/full", Cint(0), nothing, LK.ZFileSource())
        @test LK.close_zipper(z) != 0
        @test LK.PL_exception(ld, 0) == 0
        # with it: pl-zip.c zclose_file is Sclose, which raises
        z = _zc_zipper()
        z.writer = LK.zipOpen2_64("/dev/full", Cint(0), nothing, LK.ZFileSource())
        me = LK.GLOBAL_LD()
        LK.TLD_set_LD(ld)                       # Sclose reports in the engine of the calling thread
        try
            @test LK.close_zipper(z, ld) != 0
        finally
            LK.TLD_set_LD(me)
        end
        @test LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
    end
end

@testset "S13ZIPC: the input stream a zipper closes is closed in the closing local data" begin
    if ispath("/dev/full")
        _, ld, _ = _zc_engines()
        s, eno = LK.Sopen_file("/dev/full", "wb")
        @test s isa LK.IOSTREAM && eno == 0
        @test LK.Sfputs(Vector{UInt8}("x"), s) != -1
        z = _zc_zipper()
        z.input_type = LK.ZIP_STREAM
        z.input = s
        z.flags = LK.ZIP_CLOSE_STREAM_ON_CLOSE
        @test LK.close_zipper(z, ld) == 0        # pl-zip.c close_zipper ignores Sclose(in)
        @test z.input === nothing
        @test LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
    end
end

@testset "S13ZIPC: zip_close_/2 releases the stream in the caller's local data" begin
    _, a, b = _zc_engines()
    s, _ = LK.Sopen_file(joinpath(mktempdir(), "s.zip"), "wb")
    src = LK.ZStreamSource(a)
    z = _zc_zipper()
    z.writer = LK.zipOpen2_64(s, Cint(0), nothing, src)
    t = LK.PL_new_term_refs(b, 2)
    @test LK.unify_zipper(b, t, z)
    LK.PL_put_variable(b, t + 1)
    ctx = LK.foreign_context{_ZC}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    LK.Slock(s)                                 # the lock of zip_open_stream/3's PL_get_stream, which zclose_stream releases
    @test LK.pl_zip_close2_va(b, t, 2, ctx) == LK.FTRUE
    @test src.ld === b                          # PL_release_stream(s) of zclose_stream is the caller's
    LK.Sclose(s)
end

@testset "S13ZIPC: Sclose_zip_entry closes a delayed zipper and registers its atom (pl-zip.c 768-791)" begin
    _, a, b = _zc_engines()
    s, _ = LK.Sopen_file(joinpath(mktempdir(), "d.zip"), "wb")
    src = LK.ZStreamSource(a)
    z = _zc_zipper()
    zi = LK.zipOpen2_64(s, Cint(0), nothing, src)
    t = LK.PL_new_term_refs(b, 2)
    @test LK.unify_zipper(b, t, z)
    LK.PL_put_variable(b, t + 1)
    before = _zc_refs(b, z)
    z.state = LK.ZIP_READ_ENTRY
    ctx = LK.foreign_context{_ZC}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_zip_close2_va(b, t, 2, ctx) == LK.FTRUE      # delayed
    @test _zc_refs(b, z) == before + 1
    z.writer = zi
    e = LK.ZipEntry(z, b)
    LK.Slock(s)                                 # as above
    LK.Sfilter_close(e)
    @test z.writer === nothing                  # close_zipper ran
    @test src.ld === b                          # in the local data of the entry
    @test _zc_refs(b, z) == before + 2          # PL_register_atom(z->symbol)
    LK.Sclose(s)
end

@testset "S13ZIPC: an entry stream keeps the local data that opened it" begin
    _, ld, _ = _zc_engines()
    w = LK.zip_open_archive(ld, joinpath(mktempdir(), "e.zip"), 0)
    s = LK.SopenZIP(ld, w, "x.txt", LK.RC_WRONLY)
    e = s.filter[]
    @test e.ld === ld
    @test LK.Sclose(s) == 0
    @test LK.zip_close_archive(w) == 0
end

@testset "a zipper has one owner: another thread waits until it is given back (pl-zip.c 102-165, S13PIN10)" begin
    gd, a, b = _zc_engines()
    # a second thread of the database, with a record of its own (two engines the host makes share the main thread's); `a` has 1
    b.thread_info = LK.alloc_thread(gd)
    b.thread_info.pl_tid = 5
    done(t) = timedwait(() -> istaskdone(t), 60.0) === :ok
    waits(z, t) =
        timedwait(60.0) do
            istaskdone(t) || Base.@lock z.lock.cond !isempty(z.lock.cond)
        end === :ok && !istaskdone(t)

    z = _zc_zipper()
    @test LK.zlock(a, z) && LK.zlock(a, z)      # the owner locks again: counted
    @test (z.owner, z.lock_count) == (1, 2)
    t = Threads.@spawn LK.zlock(b, z)
    @test waits(z, t) && z.owner == 1
    @test LK.zunlock(a, z)
    @test !istaskdone(t) && (z.owner, z.lock_count) == (1, 1)
    @test LK.zunlock(a, z)
    @test done(t) && (z.owner, z.lock_count) == (5, 1)
    @test LK.zunlock(b, z) && z.owner == 0 && !z.lock.locked

    # the owner gives it back; another thread does not: swipl 11.1.0 ends at zdisown's assert when a second thread closes the entry
    z = _zc_zipper()
    @test LK.zacquire(a, z, LK.ZIP_SCAN, "goto") == (true, LK.ZIP_IDLE)
    t = Threads.@spawn LK.zacquire(b, z, LK.ZIP_SCAN, "goto")
    @test waits(z, t) && z.owner == 1
    @test_throws AssertionError LK.zrelease(z, 5)
    @test z.owner == 1 && z.lock.locked
    c = Threads.@spawn LK.zrelease(z, 1)
    @test done(c) && done(t) && fetch(t) == (true, LK.ZIP_IDLE)
    @test z.owner == 5 && z.state == LK.ZIP_SCAN
    @test LK.zrelease(z, 5) && z.owner == 0 && !z.lock.locked
end
