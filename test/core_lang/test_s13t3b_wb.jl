# ORIGINAL: S13T3B — a reader of the atom hash table publishes the table and the bucket it walks (src/pl-atom.jl), so that
# `destroyAtom` keeps an atom of such a bucket and `maybe_free_atom_tables` keeps such a table.
# WHITE BOX: no goal can stop a lookup half way, so the expected values are read from the pin 18168e629eab: pl-atom.c
# acquire/release macros (:703-735), lookupBlob (:923-1046), destroyAtom (:1242-1290), maybe_free_atom_tables, rehashAtoms (:1870-1935).
# A lookup is stopped inside its walk by a byte vector that runs a callback the first time it is read while the reader is published.
# With one thread in the default pool the two-task rows still run, but prove nothing (an @info says so).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the readers of the atom hash table: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T3BT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

Threads.threadpoolsize(:default) >= 2 ||
    @info "S13T3B: one thread in the default pool: the two-task rows prove nothing"

_t3b_bytes(s::String) = Vector{UInt8}(codeunits(s))

"The bytes of a text; `run()` is called once, at the first read for which `when()` is true."
mutable struct _T3BBytes{W, R} <: AbstractVector{UInt8}
    const bytes::Vector{UInt8}
    const when::W
    const run::R
    fired::Bool
end
Base.size(v::_T3BBytes) = size(v.bytes)
Base.IndexStyle(::Type{<:_T3BBytes}) = IndexLinear()
function Base.getindex(v::_T3BBytes, i::Int)
    if !v.fired && v.when()
        v.fired = true
        v.run()
    end
    return v.bytes[i]
end

_t3b_look(atoms, s::AbstractVector{UInt8}, ld) =
    LK.lookupBlob(atoms, s, length(s), LK.text_atom, nothing, ld)
_t3b_collect(gd) =
    LK.collectAtoms(gd.atoms, gd.atoms.invalid_atoms, nothing, nothing, nothing, gd)
_t3b_words(ld) = (
    (@atomic ld.thread_info.access_atom_table),
    (@atomic ld.thread_info.access_atom_bucket)
)
"Nothing is published: no word of `ld`, and no reader without local data."
_t3b_quiet(atoms, ld) =
    _t3b_words(ld) == (UInt64(0), UInt64(0)) && (@atomic atoms.unnamed_readers) == 0
"Whether the walk of a reader (`ld`, or `nothing`) is published."
_t3b_walking(atoms, ld) =
    if ld === nothing
        (@atomic atoms.unnamed_readers) != 0
    else
        (@atomic ld.thread_info.access_atom_bucket) != 0
    end

"A database whose garbage atoms are all collected."
function _t3b_clean()
    gd = LK.PL_global_data{_T3BT}()
    ld = LK.PL_local_data{_T3BT}(gd)
    while _t3b_collect(gd) > 0
    end
    return gd, ld
end

"`_t3b_clean` with one bucket for every new atom, and a count of atoms that never asks for a rehash."
function _t3b_one_bucket()
    gd, ld = _t3b_clean()
    @atomic gd.atoms.table = LK.atom_table(1)
    @atomic gd.atoms.statistics_atoms = -1_000_000
    return gd, ld
end

_t3b_value(atoms, s::String) =
    LK.atomValue(atoms, LK.lookupAtom(atoms, _t3b_bytes(s)))
"An atom without references: the next collection takes it."
function _t3b_garbage(atoms, s::String)
    a = _t3b_value(atoms, s)
    LK.unregister_atom(atoms, a)
    return a
end
_t3b_free(a) = (@atomic a.references) == UInt32(0)

"The times `a` is on a chain of the table."
function _t3b_chained(atoms, a)
    n = 0
    t = @atomic atoms.table
    for v in 1:(t.buckets)
        b = @atomic t.table[v]
        while b !== nothing
            n += b === a
            b = @atomic b.next
        end
    end
    return n
end

"Double the table of `atoms`, then keep a further rehash from being asked for."
function _t3b_rehash(atoms)
    @atomic atoms.statistics_atoms = 2 * (@atomic atoms.table).buckets + 1
    LK.rehashAtoms(atoms)
    @atomic atoms.statistics_atoms = -1_000_000
    return nothing
end

@testset "a walked bucket keeps its atoms until the reader has left (a lookup that finds)" begin
    for named in (true, false)
        gd, ld = _t3b_one_bucket()
        atoms = gd.atoms
        reader = named ? ld : nothing
        tgt = _t3b_value(atoms, "lk_t3b_tgt")
        gbg = _t3b_value(atoms, "lk_t3b_gbg")               # at the head: the walk compares it first
        seen = Ref{Any}(nothing)
        s = _T3BBytes(
            _t3b_bytes("lk_t3b_tgt"),
            () -> _t3b_walking(atoms, reader),
            () -> begin
                LK.unregister_atom(atoms, gbg)
                unnamed = @atomic atoms.unnamed_readers
                seen[] = (unnamed, _t3b_collect(gd))
            end,
            false
        )
        @test _t3b_look(atoms, s, reader) == (tgt.atom, false)
        @test seen[] == (named ? 0 : 1, 0)
        @test !_t3b_free(gbg) && gbg in atoms.invalid_atoms
        @test _t3b_quiet(atoms, ld)
        @test _t3b_collect(gd) == 1
        @test _t3b_free(gbg) && !(gbg in atoms.invalid_atoms)
    end
end

@testset "a rehash under a walk: the lookup starts again, the old table counts (a miss: redo)" begin
    for named in (true, false)
        gd, ld = _t3b_one_bucket()
        atoms = gd.atoms
        reader = named ? ld : nothing
        _t3b_value(atoms, "lk_t3b_tgt")
        gbg = _t3b_value(atoms, "lk_t3b_gbg")
        old = @atomic atoms.table
        seen = Ref{Any}(nothing)
        s = _T3BBytes(
            _t3b_bytes("lk_t3b_new"),
            () -> _t3b_walking(atoms, reader),
            () -> begin
                _t3b_rehash(atoms)
                LK.unregister_atom(atoms, gbg)
                n = _t3b_collect(gd)
                seen[] = (n, (@atomic atoms.table).prev === old)
            end,
            false
        )
        w, new = _t3b_look(atoms, s, reader)
        @test new
        a = LK.atomValue(atoms, w)
        @test a.name[1:(a.length)] == _t3b_bytes("lk_t3b_new")        # without the padding of lookupBlob
        # without local data no table is named, so the old one is dropped at once; the atom stays for the reader count
        @test seen[] == (0, named)
        @test !_t3b_free(gbg)
        @test _t3b_quiet(atoms, ld)                          # one release for each acquire, also before `goto redo`
        @test _t3b_collect(gd) == 1
        @test _t3b_free(gbg)
        @test (@atomic atoms.table).prev === nothing
    end
end

@testset "a reader without local data: nothing is destroyed while one is counted" begin
    gd, _ = _t3b_one_bucket()
    atoms = gd.atoms
    gbg = _t3b_garbage(atoms, "lk_t3b_gbg")
    @atomic atoms.unnamed_readers = 1
    @test _t3b_collect(gd) == 0
    @test !_t3b_free(gbg)
    @atomic atoms.unnamed_readers = 0
    @test _t3b_collect(gd) == 1
    @test _t3b_free(gbg)
end

@testset "destroyAtom: the word of the atom's bucket keeps it, in the newest table and in a previous one" begin
    atoms = LK.do_init_atoms!(LK.atoms_t())
    a = _t3b_value(atoms, "lk_t3b_destroy")
    old = @atomic atoms.table
    v(t) = (a.hash_value & UInt32(t.buckets - 1)) + 1
    other(t) = v(t) == 1 ? 2 : 1
    @test !LK.destroyAtom(atoms, a, [LK._bucket_word(old, v(old))])
    newer = LK.atom_table(2 * old.buckets, old)
    @atomic atoms.table = newer
    @test !LK.destroyAtom(atoms, a, [LK._bucket_word(newer, v(newer))])
    @test !LK.destroyAtom(atoms, a, [LK._bucket_word(old, v(old))])
    @test !_t3b_free(a)
    @test LK.destroyAtom(
        atoms, a, [LK._bucket_word(old, other(old)), LK._bucket_word(newer, other(newer))]
    )
    @test _t3b_free(a)
end

@testset "a collection keeps the atom of the walked bucket only" begin
    gd, ld = _t3b_clean()
    atoms = gd.atoms
    @atomic atoms.statistics_atoms = -1_000_000
    t = @atomic atoms.table
    bucket(s) =
        (
            LK.MurmurHashAligned2(_t3b_bytes(s), ncodeunits(s), LK.MURMUR_SEED) &
            UInt32(t.buckets - 1)
        ) + 1
    names = String[]
    for i in 1:1000
        s = "lk_t3b_e$i"
        any(n -> bucket(n) == bucket(s), names) || push!(names, s)
        length(names) == 3 && break
    end
    made = [_t3b_garbage(atoms, s) for s in names]
    @atomic ld.thread_info.access_atom_bucket = LK._bucket_word(t, bucket(names[2]))
    @test _t3b_collect(gd) == 2
    @test map(_t3b_free, made) == [true, false, true]
    @test atoms.invalid_atoms == [made[2]]
    @atomic ld.thread_info.access_atom_bucket = UInt64(0)
    @test _t3b_collect(gd) == 1
    @test _t3b_free(made[2]) && isempty(atoms.invalid_atoms)
end

@testset "the acquire hook of a new atom sees the reader; a hook that raises releases it" begin
    for named in (true, false)
        gd, ld = _t3b_one_bucket()
        atoms = gd.atoms
        reader = named ? ld : nothing
        seen = Ref{Any}(nothing)
        raises = Ref(false)
        hook = (data, aref) -> begin
            seen[] = (_t3b_words(ld), @atomic atoms.unnamed_readers)
            raises[] && error("lk_t3b hook")
            nothing
        end
        type = LK.PL_blob_t(
            LK.PL_BLOB_UNIQUE, "lk_t3b_hook", nothing, nothing, nothing, hook, nothing,
            nothing
        )
        t = @atomic atoms.table
        words = (LK._access_word(t), LK._bucket_word(t, 1))
        expected = named ? (words, 0) : ((UInt64(0), UInt64(0)), 1)
        @test last(LK.lookupBlob(atoms, UInt8[1, 2], 2, type, nothing, reader))
        @test seen[] == expected
        @test _t3b_quiet(atoms, ld)
        raises[] = true
        seen[] = nothing
        @test_throws ErrorException LK.lookupBlob(
            atoms, UInt8[3, 4], 2, type, nothing, reader
        )
        @test seen[] == expected
        @test _t3b_quiet(atoms, ld)
    end
end

@testset "a lookup whose rehash raises releases the reader" begin
    for named in (true, false)
        gd, ld = _t3b_one_bucket()
        atoms = gd.atoms
        reader = named ? ld : nothing
        @atomic atoms.statistics_atoms = 3                   # one bucket: the next new text asks for a rehash
        LK.countingMutexLock(atoms.rehash_lock)
        try
            @test_throws ErrorException _t3b_look(
                atoms, _t3b_bytes("lk_t3b_locked"), reader
            )
        finally
            LK.countingMutexUnlock(atoms.rehash_lock)
        end
        @test _t3b_quiet(atoms, ld)
    end
end

@testset "a blob that is not unique publishes nothing" begin
    for named in (true, false)
        gd, ld = _t3b_one_bucket()
        atoms = gd.atoms
        seen = Ref{Any}(nothing)
        hook =
            (data, aref) ->
                (seen[]=(_t3b_words(ld), @atomic atoms.unnamed_readers); nothing)
        type = LK.PL_blob_t(
            UInt32(0), "lk_t3b_plain", nothing, nothing, nothing, hook, nothing, nothing
        )
        LK.lookupBlob(atoms, UInt8[1, 2], 2, type, nothing, named ? ld : nothing)
        @test seen[] == ((UInt64(0), UInt64(0)), 0)
        @test _t3b_quiet(atoms, ld)
    end
end

@testset "findAtomSelf releases the reader, found or not" begin
    gd, ld = _t3b_clean()
    atoms = gd.atoms
    a = _t3b_value(atoms, "lk_t3b_self")
    elsewhere = _t3b_value(LK.do_init_atoms!(LK.atoms_t()), "lk_t3b_self")
    for reader in (ld, nothing)
        @test LK.findAtomSelf(atoms, a, reader)
        @test _t3b_quiet(atoms, ld)
        @test !LK.findAtomSelf(atoms, elsewhere, reader)
        @test _t3b_quiet(atoms, ld)
    end
end

@testset "\$atom_hashstat releases the table, on both answers" begin
    gd, ld = _t3b_clean()
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_integer(ld, t, 0)
    @test LK.pl_atom_hashstat(ld, t, t + 1) == LK.FTRUE
    @test _t3b_quiet(gd.atoms, ld)
    LK.PL_put_integer(ld, t, -1)
    LK.PL_put_variable(ld, t + 1)
    @test LK.pl_atom_hashstat(ld, t, t + 1) == LK.FFALSE
    @test _t3b_quiet(gd.atoms, ld)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "maybe_free_atom_tables drops a previous table only when no reader names it" begin
    gd, ld = _t3b_clean()
    atoms = gd.atoms
    for held in (false, true)
        t1 = LK.atom_table(1)
        t2 = LK.atom_table(2, t1)
        newest = LK.atom_table(4, t2)
        @atomic atoms.table = newest
        @atomic ld.thread_info.access_atom_table = held ? LK._access_word(t1) : UInt64(0)
        LK.maybe_free_atom_tables(atoms, gd)
        @test newest.prev === t1                            # the loop steps past the table it links in
        LK.maybe_free_atom_tables(atoms, gd)
        @test newest.prev === (held ? t1 : nothing)
    end
    @atomic ld.thread_info.access_atom_table = UInt64(0)
end

@testset "a reader task against a task that makes garbage in its bucket and collects" begin
    gd, ld = _t3b_one_bucket()
    atoms = gd.atoms
    tgt = _t3b_value(atoms, "lk_t3b_tgt")
    done = Threads.Atomic{Bool}(false)
    collector = Threads.@spawn begin
        for i in 1:300
            _t3b_garbage(atoms, "lk_t3b_g0$(mod(i, 10))")   # the same length as `tgt`
            _t3b_collect(gd)
            yield()
        end
        done[] = true
    end
    wrong = 0
    text = _t3b_bytes("lk_t3b_tgt")
    while !done[]
        wrong += _t3b_look(atoms, text, ld) != (tgt.atom, false)
        yield()
    end
    wait(collector)
    @test wrong == 0
    @test _t3b_chained(atoms, tgt) == 1
    @test _t3b_quiet(atoms, ld)
end

@testset "a reader task against a task that rehashes" begin
    gd, ld = _t3b_one_bucket()
    atoms = gd.atoms
    tgt = _t3b_value(atoms, "lk_t3b_tgt")
    done = Threads.Atomic{Bool}(false)
    rehasher = Threads.@spawn begin
        for _ in 1:10
            LK.countingMutexLock(atoms.rehash_lock)
            _t3b_rehash(atoms)
            LK.maybe_free_atom_tables(atoms, gd)
            LK.countingMutexUnlock(atoms.rehash_lock)
            yield()
        end
        done[] = true
    end
    wrong = 0
    text = _t3b_bytes("lk_t3b_tgt")
    while !done[]
        wrong += _t3b_look(atoms, text, ld) != (tgt.atom, false)
        yield()
    end
    wait(rehasher)
    @test wrong == 0
    @test (@atomic atoms.table).buckets == 1024
    @test _t3b_chained(atoms, tgt) == 1
    @test _t3b_quiet(atoms, ld)
end
