# ORIGINAL: S13ACQ — what a blob type's `acquire` hook is given, and `PL_put_blob`'s answer (pl-atom.c lookupBlob, pl-fli.c
# PL_new_blob/PL_unify_blob/PL_put_blob, time.c acquire_alarm_symbol, memfile.c acquire_memfile_symbol at the pin). Not
# visible from Prolog: the expected values are read from the C.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/S13ACQ.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the hooks are reached through the term layer (`PL_new_blob`'s term): src/pl-fli.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AQT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine with a foreign frame open."
function _aq_engine()
    gd = LK.PL_global_data{_AQT}()
    ld = LK.PL_local_data{_AQT}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"What the hook below was given: the data and the atom word."
const _AQ_SEEN = Vector{Tuple{Any, UInt64}}()
_aq_acquire(data, aref) = push!(_AQ_SEEN, (data, aref))

_aq_type(flags, name) = LK.PL_blob_t(
    flags, name, nothing, nothing, nothing, _aq_acquire, nothing, nothing
)

@testset "acquire is given the atom's bytes: the copy, or for PL_BLOB_NOCOPY the caller's" begin
    gd, ld = _aq_engine()
    empty!(_AQ_SEEN)
    copied = UInt8[1, 2, 3]
    w = LK.blob_handle(
        LK.PL_new_blob(ld, copied, 3, _aq_type(LK.PL_BLOB_UNIQUE, "s13acq_copy"))
    )
    @test length(_AQ_SEEN) == 1 && _AQ_SEEN[1][2] == w
    @test _AQ_SEEN[1][1] === LK.atomValue(ld.atoms, w).name
    @test _AQ_SEEN[1][1] == copied && _AQ_SEEN[1][1] !== copied
    mine = UInt8[4, 5]
    LK.PL_new_blob(ld, mine, 2, _aq_type(LK.PL_BLOB_NOCOPY, "s13acq_nocopy"))
    @test _AQ_SEEN[2][1] === mine
end

# pl-atom.c same_name (18168e629eab:911-915): `s == a->name`, the pointer, which the kernel's data encode
@testset "a unique PL_BLOB_NOCOPY blob: the same pointer is the same atom" begin
    gd, ld = _aq_engine()
    empty!(_AQ_SEEN)
    type = _aq_type(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_NOCOPY, "s13acq_pointer")
    pointer_bytes(p) = collect(reinterpret(UInt8, UInt[p]))
    t = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_put_blob(ld, t, pointer_bytes(0x1230), 8, type) === true
    @test LK.PL_put_blob(ld, t + 1, pointer_bytes(0x1230), 8, type) === false   # found, in another vector
    @test LK.PL_put_blob(ld, t + 2, pointer_bytes(0x1240), 8, type) === true
    @test LK.PL_compare(ld, t, t + 1) == 0 && LK.PL_compare(ld, t, t + 2) != 0
    @test LK.PL_unify_blob(ld, t, pointer_bytes(0x1230), 8, type)
    @test !LK.PL_unify_blob(ld, t, pointer_bytes(0x1240), 8, type)
    @test length(_AQ_SEEN) == 2                                                 # one `acquire` for each pointer
end

@testset "acquire is given the caller's object, by each of the three functions; PL_put_blob answers lookupBlob's new" begin
    gd, ld = _aq_engine()
    empty!(_AQ_SEEN)
    type = _aq_type(LK.PL_BLOB_UNIQUE, "s13acq_object")
    obj = Ref(1)
    t = LK.PL_new_term_refs(ld, 3)
    w = LK.blob_handle(LK.PL_new_blob(ld, UInt8[1], 1, type, obj))
    @test LK.PL_unify_blob(ld, t, UInt8[2], 1, type, obj)
    @test LK.PL_put_blob(ld, t + 1, UInt8[3], 1, type, obj) === true
    @test length(_AQ_SEEN) == 3 && all(s -> s[1] === obj, _AQ_SEEN) && _AQ_SEEN[1][2] == w
    @test LK.PL_put_blob(ld, t + 2, UInt8[3], 1, type, obj) === false       # found: no hook
    @test length(_AQ_SEEN) == 3
end

# time.c acquire_alarm_symbol, memfile.c acquire_memfile_symbol: `obj->symbol = symbol`
@testset "the alarm's and the memory file's hooks store the atom in the object" begin
    gd, ld = _aq_engine()
    ev = LK.clib_event{_AQT}(
        1, LK.word(0), nothing, 0, nothing, nothing, 0, LK.EV_MAGIC, 0, 0
    )
    a = LK.PL_new_blob(ld, UInt8[1, 0, 0, 0, 0, 0, 0, 0], 8, LK.alarm_blob, ev)
    @test ev.symbol == LK.blob_handle(a)
    mf = LK._new_clib_memfile()
    m = LK.PL_new_blob(ld, UInt8[0, 0, 0, 0, 0, 0, 0, 1], 8, LK.memfile_blob, mf)
    @test mf.symbol == LK.blob_handle(m)
end
