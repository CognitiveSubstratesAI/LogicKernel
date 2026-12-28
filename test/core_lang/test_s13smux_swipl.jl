# ORIGINAL: white-box rows of the stream mutex (pl-stream.c, at 18168e629eab); no goal calls these C functions
# The mutex of a stream (pl-stream.c at swipl-devel 18168e62: SLOCK/SUNLOCK/STRYLOCK 146-153, S__lock..Sunlock 322-390,
# Sshare 398-418, unallocStream 2224, S__close 2258-2330, Snew 3552-3560). No swipl differential: C functions no goal calls; the
# expected values are read off the C. Not covered here: the Prolog stream predicates, which take the lock through `getStream`.
# TERM TYPES PER CHUNK: REFERENCE — builds no term (the stream mutex of src/os/pl-stream.jl); every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_smux_stream(io::IOBuffer, flags::UInt32=LK.SIO_FBUF) =
    LK.Snew(LK.Sjulia_io(io, false), flags | LK.SIO_OUTPUT | LK.SIO_TEXT, LK.Siofunctions)

# `StryLock` as another task sees it; a lock it takes it gives back.
function _smux_other_try(s::LK.IOSTREAM)::Int
    return fetch(@async begin
        rc = LK.StryLock(s)
        rc == 0 && LK.Sunlock(s)
        rc
    end)
end

@testset "S13SMUX: which streams have a mutex" begin
    @test _smux_stream(IOBuffer()).mutex !== nothing
    @test _smux_stream(IOBuffer(), LK.SIO_FBUF | LK.SIO_NOMUTEX).mutex === nothing
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    for s in (LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld))
        @test s.mutex !== nothing
    end
end

@testset "S13SMUX: locking recurses in one task, Sunlock gives lock and reference back" begin
    s = _smux_stream(IOBuffer())
    @test LK.Slock(s) == 0
    @test LK.StryLock(s) == 0
    @test (s.locks, s.references[]) == (2, 2)
    @test LK.Sunlock(s) == 0
    @test (s.locks, s.references[]) == (1, 1)
    @test _smux_other_try(s) == -1                  # still held
    @test LK.Sunlock(s) == 0
    @test (s.locks, s.references[]) == (0, 0)
    @test _smux_other_try(s) == 0                   # free
    @test_throws AssertionError LK.Sunlock(s)       # assert(0): not locked
end

# pl-file.c, at 18168e629eab:
#   getStream(s):     if ( s && s->magic == SIO_MAGIC && Slock(s) == 0 ) ... return s;
#   releaseStream(s): if ( s->magic == SIO_MAGIC ) return Sunlock(s) == 0; return true;
# pl-stream.c: S__lock does `s->locks++; Sreference(s);`, Sunlock `--s->locks` and `Sunreference(s)`.
@testset "S13SMUX: releaseStream gives back the lock and reference of one getStream" begin
    s = _smux_stream(IOBuffer())
    @test LK.getStream(s) === s
    @test LK.getStream(s) === s
    @test (s.locks, s.references[]) == (2, 2)
    @test LK.releaseStream(s)
    @test (s.locks, s.references[]) == (1, 1)
    @test _smux_other_try(s) == -1                  # still held
    @test LK.releaseStream(s)
    @test (s.locks, s.references[]) == (0, 0)
    @test _smux_other_try(s) == 0                   # free
end

@testset "S13SMUX: releaseStream of a stream without SIO_MAGIC is true and unlocks nothing" begin
    s = _smux_stream(IOBuffer())
    @test LK.Slock(s) == 0
    s.magic = LK.SIO_CMAGIC
    @test LK.releaseStream(s)
    @test (s.locks, s.references[]) == (1, 1)
    s.magic = LK.SIO_MAGIC
    @test LK.Sunlock(s) == 0
end

@testset "S13SMUX: an erased stream is not locked and its mutex is released" begin
    s = _smux_stream(IOBuffer())
    s.erased = true
    @test LK.Slock(s) == -1
    @test (s.locks, s.references[]) == (0, 0)
    @test !islocked(s.mutex.lock)
end

@testset "S13SMUX: an unbuffered stream gets its temporary buffer at every first lock" begin
    io = IOBuffer()
    s = _smux_stream(io, LK.SIO_NBUF)
    for round in 1:2
        @test LK.Slock(s) == 0
        @test s.bufsize == LK.TMPBUFSIZE
        @test LK.Sputcode(Int('a'), s) >= 0
        @test LK.Sunlock(s) == 0
        @test s.bufsize == 0
        @test position(io) == round                  # written out at the last release
    end
end

@testset "S13SMUX: two tasks writing one stream: whole lines" begin
    io = IOBuffer()
    s = _smux_stream(io)
    lines, width = 100, 20
    writer(c::Char) =
        @async for _ in 1:lines
            LK.Slock(s)
            for _ in 1:width
                LK.Sputcode(Int(c), s)
                yield()                              # the other task runs here, and must wait
            end
            LK.Sputcode(Int('\n'), s)
            LK.Sunlock(s)
        end
    foreach(wait, (writer('a'), writer('b')))
    @test LK.Sflush(s) == 0
    @test _smux_other_try(s) == 0                  # the flush released the mutex
    out = split(String(take!(io)), '\n'; keepempty=false)
    @test length(out) == 2 * lines
    @test count(==("a"^width), out) == lines
    @test count(==("b"^width), out) == lines
end

@testset "S13SMUX: Svfprintf releases the mutex it takes" begin
    s = _smux_stream(IOBuffer())
    @test LK.Svfprintf(s, "abc\n", LK.SvaArg[]) == 4
    @test _smux_other_try(s) == 0
end

@testset "S13SMUX: Sshare makes the mutex, held as often as the stream is locked" begin
    s = _smux_stream(IOBuffer(), LK.SIO_FBUF | LK.SIO_NOMUTEX)
    @test LK.Slock(s) == 0
    @test LK.Slock(s) == 0
    @test LK.Sshare(s) == 0
    @test s.mutex !== nothing && (s.flags & LK.SIO_NOMUTEX) == 0
    @test _smux_other_try(s) == -1
    @test LK.Sunlock(s) == 0
    @test _smux_other_try(s) == -1                  # the second level
    @test LK.Sunlock(s) == 0
    @test _smux_other_try(s) == 0
    m = s.mutex
    @test LK.Sshare(s) == 0 && s.mutex === m        # it has one: kept
end

@testset "S13SMUX: close removes the buffer locks and drops the mutex" begin
    s = _smux_stream(IOBuffer())
    @test LK.Slock(s) == 0
    @test LK.Sclose(s) == 0
    @test (s.locks, LK.SIO_REF_COUNT(s.references[])) == (0, 0)
    @test s.mutex === nothing && s.erased              # 10.1.21: every closed stream is
end

@testset "S13SMUX: a referenced stream is erased at close, its mutex released" begin
    s = _smux_stream(IOBuffer())
    LK.Sacquire(s)
    m = s.mutex
    @test LK.Sclose(s) == 0
    @test s.erased && s.mutex === m
    @test !islocked(m.lock)
end

@testset "S13SMUX: SIO_CLOSE_TRYLOCK gives up on a held stream, SIO_CLOSE_FORCE does not" begin
    s = _smux_stream(IOBuffer())
    taken, done = Channel{Nothing}(1), Channel{Nothing}(1)
    holder = @async begin
        LK.Slock(s)
        put!(taken, nothing)
        take!(done)
    end
    take!(taken)
    @test LK.Sgcclose(s, LK.SIO_CLOSE_TRYLOCK) == -1
    @test s.magic == LK.SIO_MAGIC && s.locks == 1
    @test LK.Sgcclose(s, LK.SIO_CLOSE_FORCE) == 0
    @test s.magic == LK.SIO_CMAGIC && s.locks == 0 && s.mutex === nothing
    put!(done, nothing)
    wait(holder)
end
