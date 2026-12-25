# ORIGINAL: LK-ONLY — S13DICTLK: the `Dict`s that stand for upstream's tables are read and written under the mutex upstream
# takes (or, where upstream's table needs none, a mutex all the same). The mutex counts its takings; upstream has no table to
# test against.
# TERM TYPES PER CHUNK: REFERENCE — the cases are about mutexes and streams, which hold no terms but atoms; src/os/pl-file.jl
using LogicKernel, Test
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DKT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database of this test's own, its locks on, and an engine of it."
function _dk_engine()
    gd = LK.PL_global_data_from_template(_DKT)
    gd.thread_enabled = true
    return gd, LK.PL_local_data{_DKT}(gd)
end
_dk_count(gd, id) = gd.mutexes[id + 1].count
"Run `f` and answer how often it took the mutex `id`."
function _dk_takes(f, gd, id)
    n = _dk_count(gd, id)
    f()
    return Int(_dk_count(gd, id) - n)
end
"Run `f` holding the mutex `id`."
function _dk_holding(f, gd, id)
    LK.PL_LOCK(gd, id)
    try
        return f()
    finally
        LK.PL_UNLOCK(gd, id)
    end
end
_dk_stream() = LK.Sopen_string(Vector{UInt8}("a"), 1, "r")

@testset "S13DICTLK: the alias table is read and written under L_FILE" begin
    gd, ld = _dk_engine()
    s = _dk_stream()
    a = LK.mk_sym(_DKT, :dk_alias)
    LK.getStreamContext(ld, s)
    _dk_holding(() -> LK.aliasStream(ld, gd, s, a), gd, LK.L_FILE)
    find() = LK.get_stream_handle(ld, a, LK.SH_ALIAS | LK.SH_UNLOCKED)
    @test _dk_takes(() -> (@test find() === s), gd, LK.L_FILE) == 1
    # a caller that holds L_FILE already (upstream's `$alias_stream`) does not take it twice
    @test _dk_takes(
        () -> _dk_holding(() -> (@test find() === s), gd, LK.L_FILE), gd, LK.L_FILE
    ) == 1
    @test _dk_takes(() -> LK.freeStream(ld, s), gd, LK.L_FILE) == 1
    @test isempty(gd.stream_aliases)
    @test !LK.holdsLock(gd, LK.L_FILE)
end

@testset "S13DICTLK: a stream's alias names are read under L_FILE" begin
    gd, ld = _dk_engine()
    s = _dk_stream()
    a = LK.mk_sym(_DKT, :dk_name)
    LK.getStreamContext(ld, s)
    _dk_holding(() -> LK.aliasStream(ld, gd, s, a), gd, LK.L_FILE)
    t = LK.PL_new_term_ref(ld)
    @test _dk_takes(() -> (@test LK.PL_unify_stream_or_alias(ld, t, s)), gd, LK.L_FILE) == 1
    @test lk_eq(LK.PL_get_atom(ld, t), a)                   # the other term types have no `==`
    @test _dk_takes(() -> (@test LK.stream_alias_prop(ld, s, t)), gd, LK.L_FILE) == 1
    @test _dk_takes(
        () -> (@test lk_eq(LK._stream_or_alias_term(ld, s), a)), gd, LK.L_FILE
    ) == 1
    @test !LK.holdsLock(gd, LK.L_FILE)
end

@testset "S13DICTLK: a stream's file name is recorded and read under L_FILE" begin
    gd, ld = _dk_engine()
    s = _dk_stream()
    a = LK.mk_sym(_DKT, :dk_file)
    @test _dk_takes(() -> LK.setFileNameStream(ld, gd, s, a), gd, LK.L_FILE) == 1
    @test _dk_takes(() -> (@test lk_eq(LK.fileNameStream(gd, s), a)), gd, LK.L_FILE) == 1
    held() = @test lk_eq(LK.fileNameStream(gd, s), a)
    @test _dk_takes(() -> _dk_holding(held, gd, LK.L_FILE), gd, LK.L_FILE) == 1
    @test !LK.holdsLock(gd, LK.L_FILE)
end

@testset "S13DICTLK: the closed streams a blob still holds are read and dropped under L_FILE" begin
    gd, ld = _dk_engine()
    s = _dk_stream()
    n = LK.getStreamContext(ld, s)
    LK.Sacquire(s)                                          # a blob's reference keeps it
    LK.freeStream(ld, s)
    @test haskey(gd.stream_erased, n)
    @test _dk_takes(() -> (@test LK._blob_stream(gd, n) === s), gd, LK.L_FILE) == 1
    @test _dk_takes(() -> LK._forget_erased(gd, n), gd, LK.L_FILE) == 1
    @test !haskey(gd.stream_erased, n)
    @test !LK.holdsLock(gd, LK.L_FILE)
end

@testset "S13DICTLK: the stream-context flags are set and read under L_FILE" begin
    gd, ld = _dk_engine()
    s = _dk_stream()
    n = LK.getStreamContext(ld, s)
    @test _dk_takes(() -> LK.setStreamContextFlag(gd, s, LK.IO_SEE), gd, LK.L_FILE) == 1
    @test _dk_takes(
        () -> (@test LK._stream_context_flags(gd, n) == LK.IO_SEE), gd, LK.L_FILE
    ) == 1
    @test !LK.holdsLock(gd, LK.L_FILE)
end

@testset "S13DICTLK: the flag table is read and added to under L_FLAG, one flag per key" begin
    gd, ld = _dk_engine()
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, LK.mk_sym(_DKT, :dk_flag))
    key = LK.getKeyEx(ld, t)
    local f
    @test _dk_takes(() -> (f = LK.lookupFlagEntry(gd, key)), gd, LK.L_FLAG) == 1
    @test _dk_takes(() -> (@test LK.lookupFlagEntry(gd, key) === f), gd, LK.L_FLAG) == 1
    @test _dk_takes(() -> (@test LK._lookup_flag(gd, key) === f), gd, LK.L_FLAG) == 1
    @test length(gd.flags_order) == length(gd.flags_table)
    @test !LK.holdsLock(gd, LK.L_FLAG)
end

@testset "S13DICTLK: a record list is looked up, made and linked under L_RECORD" begin
    gd, ld = _dk_engine()
    k = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, k, LK.mk_sym(_DKT, :dk_record))
    key = LK.getKeyEx(ld, k)
    add() = @test LK.PL_record_az(ld, key, k, 0, LK.RECORDZ)
    @test _dk_takes(add, gd, LK.L_RECORD) == 1
    find() = @test LK.isCurrentRecordList(gd, key, true) !== nothing
    @test _dk_takes(find, gd, LK.L_RECORD) == 1
    @test _dk_takes(() -> _dk_holding(find, gd, LK.L_RECORD), gd, LK.L_RECORD) == 1
    @test !LK.holdsLock(gd, LK.L_RECORD)
end

@testset "S13DICTLK2: the size of the dirty-definition table is read under L_TABLE (DK-8)" begin
    gd, ld = _dk_engine()
    @test isempty(gd.procedures_dirty)                      # nothing to collect: the size is all that is read
    run() = @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _dk_takes(run, gd, LK.L_TABLE) == 1
    @test !LK.holdsLock(gd, LK.L_TABLE)
end
