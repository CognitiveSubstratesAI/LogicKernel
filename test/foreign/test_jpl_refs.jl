# ORIGINAL: white-box tests of packages/jpl/jpl_refs.jl (jpl.c piece 3) without a JVM; no swipl-devel counterpart.
# The `JNIEnv` is a table of Julia `@cfunction`s. The expected values are read off the C. NOT RUN when written
# (edit-only): test_jpl_refs has no verdict.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

# A local reference is `id`, its global one `id + 0x10000`: two references name one object if their ids agree.
const _jr_hash = Ref{Dict{UInt, Int32}}(Dict{UInt, Int32}())    # id -> identityHashCode
const _jr_local_deleted = UInt[]
const _jr_global_deleted = UInt[]
const _jr_exception = Ref(false)
const _jr_cleared = Ref(0)
const _jr_hashed = Ref(0)
const _jr_units = UInt16[]                                       # the text of the one Java String
const _jr_released = Ref(0)

_jr_id(p::Ptr{Cvoid}) = UInt(p) & 0xffff
function _jr_call_int(
    env::Ptr{Cvoid}, class::Ptr{Cvoid}, m::Ptr{Cvoid}, args::Ptr{UInt64}
)::Int32
    id = UInt(unsafe_load(args)) & 0xffff
    _jr_hashed[] += 1
    return get(_jr_hash[], id, Int32(id))
end
_jr_occurred(env::Ptr{Cvoid})::Ptr{Cvoid} = Ptr{Cvoid}(UInt(_jr_exception[]))
_jr_clear(env::Ptr{Cvoid})::Cvoid = (_jr_exception[]=false; _jr_cleared[] += 1; nothing)
_jr_same(env::Ptr{Cvoid}, a::Ptr{Cvoid}, b::Ptr{Cvoid})::UInt8 =
    UInt8(_jr_id(a) == _jr_id(b))
_jr_new_global(env::Ptr{Cvoid}, p::Ptr{Cvoid})::Ptr{Cvoid} = p + 0x10000
_jr_del_global(env::Ptr{Cvoid}, p::Ptr{Cvoid})::Cvoid =
    (push!(_jr_global_deleted, UInt(p)); nothing)
_jr_del_local(env::Ptr{Cvoid}, p::Ptr{Cvoid})::Cvoid =
    (push!(_jr_local_deleted, UInt(p)); nothing)
function _jr_new_string(env::Ptr{Cvoid}, p::Ptr{UInt16}, n::Int32)::Ptr{Cvoid}
    empty!(_jr_units)
    for i in 1:n
        push!(_jr_units, unsafe_load(p, i))
    end
    return Ptr{Cvoid}(UInt(0x99))
end
_jr_length(env::Ptr{Cvoid}, s::Ptr{Cvoid})::Int32 = Int32(length(_jr_units))
_jr_chars(env::Ptr{Cvoid}, s::Ptr{Cvoid}, copy::Ptr{UInt8})::Ptr{UInt16} =
    pointer(_jr_units)
_jr_release(env::Ptr{Cvoid}, s::Ptr{Cvoid}, p::Ptr{UInt16})::Cvoid =
    (_jr_released[] += 1; nothing)

# A `@cfunction` signature names no local variable.
const P = Ptr{Cvoid}
function _jr_table()::Vector{Ptr{Cvoid}}
    table = fill(C_NULL, 233)
    s = LK.jni_env_slot
    table[s.CallStaticIntMethodA + 1] = @cfunction(
        _jr_call_int, Int32, (P, P, P, Ptr{UInt64})
    )
    table[s.ExceptionOccurred + 1] = @cfunction(_jr_occurred, P, (P,))
    table[s.ExceptionClear + 1] = @cfunction(_jr_clear, Cvoid, (P,))
    table[s.IsSameObject + 1] = @cfunction(_jr_same, UInt8, (P, P, P))
    table[s.NewGlobalRef + 1] = @cfunction(_jr_new_global, P, (P, P))
    table[s.DeleteGlobalRef + 1] = @cfunction(_jr_del_global, Cvoid, (P, P))
    table[s.DeleteLocalRef + 1] = @cfunction(_jr_del_local, Cvoid, (P, P))
    table[s.NewString + 1] = @cfunction(_jr_new_string, P, (P, Ptr{UInt16}, Int32))
    table[s.GetStringLength + 1] = @cfunction(_jr_length, Int32, (P, P))
    table[s.GetStringChars + 1] = @cfunction(_jr_chars, Ptr{UInt16}, (P, P, Ptr{UInt8}))
    table[s.ReleaseStringChars + 1] = @cfunction(_jr_release, Cvoid, (P, P, Ptr{UInt16}))
    return table
end

function _jr_with_env(f::F) where {F}
    empty!(_jr_hash[])
    empty!(_jr_local_deleted)
    empty!(_jr_global_deleted)
    empty!(_jr_units)
    _jr_exception[] = false
    table = _jr_table()
    cell = [pointer(table)]
    GC.@preserve table cell f(Ptr{Cvoid}(pointer(cell)))
end

_jr_ref(id::Integer) = Ptr{Cvoid}(UInt(id))
_jr_glob(id::Integer) = Int(id) + 0x10000
_jr_chain(e) = e === nothing ? Int[] : Int[Int(UInt(e.obj)) - 0x10000; _jr_chain(e.next)]

_jr_ctx() = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)

function _jr_engine(n::Int)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    return ld, LK.PL_new_term_refs(ld, n)
end

@testset "jni_hr: create, intern, rehash, delete (jpl.c:1271-1481)" begin
    _jr_with_env() do env
        jpl = LK.jpl_statics()
        @test !LK.jni_hr_create(jpl, 0)
        @test !LK.jni_hr_del(jpl, env, 1)                   # no table
        @test LK.jni_hr_create(jpl, 4)
        @test !LK.jni_hr_create(jpl, 4)                     # there is one
        @test (jpl.hr_table.length, jpl.hr_table.threshold, jpl.hr_table.count) == (4, 3, 0)

        for id in 1:3
            @test LK.jni_hr_add(jpl, env, _jr_ref(id)) == (LK.JNI_HR_ADD_NEW, _jr_glob(id))
        end
        @test _jr_local_deleted == UInt[1, 2, 3]
        @test LK.jni_hr_add(jpl, env, _jr_ref(2)) == (LK.JNI_HR_ADD_OLD, _jr_glob(2))
        @test (jpl.hr_table.length, jpl.hr_table.count) == (4, 3)

        @test LK.jni_hr_add(jpl, env, _jr_ref(4)) == (LK.JNI_HR_ADD_NEW, _jr_glob(4))
        @test (jpl.hr_table.length, jpl.hr_table.threshold, jpl.hr_table.count) == (9, 6, 4)
        for id in 1:4
            @test LK.jni_hr_add(jpl, env, _jr_ref(id)) == (LK.JNI_HR_ADD_OLD, _jr_glob(id))
        end

        @test LK.jni_hr_del(jpl, env, _jr_glob(3))
        @test !LK.jni_hr_del(jpl, env, _jr_glob(3))
        @test jpl.hr_table.count == 3
        @test _jr_global_deleted == UInt[_jr_glob(3)]

        _jr_exception[] = true
        @test LK.jni_hr_add(jpl, env, _jr_ref(7)) == (LK.JNI_HR_ADD_FAIL, 0)
        @test jpl.hr_table.count == 3

        t = jpl.hr_table
        @test LK.jni_hr_free_table(t)
        @test t.count == 0 && all(isnothing, t.slots)
        @test !LK.jni_hr_free_table(nothing)
    end
end

@testset "jni_hr: one chain, the default table, a negative hash" begin
    _jr_with_env() do env
        jpl = LK.jpl_statics()
        for id in 1:3
            _jr_hash[][UInt(id)] = Int32(5)
            LK.jni_hr_add(jpl, env, _jr_ref(id))
        end
        @test (jpl.hr_table.length, jpl.hr_table.threshold) == (101, 75)
        @test _jr_chain(jpl.hr_table.slots[6]) == [3, 2, 1]          # inserted at the front
        @test LK.jni_hr_del(jpl, env, _jr_glob(2))                   # the middle one
        @test _jr_chain(jpl.hr_table.slots[6]) == [3, 1]
        @test LK.jni_hr_del(jpl, env, _jr_glob(3))                   # the first one
        @test _jr_chain(jpl.hr_table.slots[6]) == [1]

        _jr_hash[][UInt(9)] = Int32(-1)                              # (-1 & 0x7fffffff) % 101 == 33
        LK.jni_hr_add(jpl, env, _jr_ref(9))
        @test _jr_chain(jpl.hr_table.slots[34]) == [9]
    end
end

# 10.1.21 (packages-jpl 04a58cf): the entry is looked up by the hash of its object; every slot only when that fails.
@testset "jni_hr_del_unlocked and jni_hr_unlink: one slot, or all without a hash" begin
    _jr_with_env() do env
        jpl = LK.jpl_statics()
        LK.jni_hr_create(jpl, 10)
        for id in 1:4
            LK.jni_hr_add(jpl, env, _jr_ref(id))
        end
        hashed, cleared = _jr_hashed[], _jr_cleared[]
        @test !LK.jni_hr_del(jpl, env, 0)                            # iref == 0: no JNI call
        @test _jr_hashed[] == hashed
        @test LK.jni_hr_del(jpl, env, _jr_glob(1))
        @test (_jr_hashed[], _jr_cleared[]) == (hashed + 1, cleared)

        _jr_hash[][UInt(2)] = Int32(7)                               # its entry is in the slot of 2: not found
        @test !LK.jni_hr_del(jpl, env, _jr_glob(2))
        @test jpl.hr_table.count == 3

        _jr_exception[] = true                                       # no hash: the exception is cleared, all slots
        @test LK.jni_hr_del(jpl, env, _jr_glob(2))
        @test (_jr_exception[], _jr_cleared[]) == (false, cleared + 1)
        @test jpl.hr_table.count == 2
        _jr_exception[] = true
        @test !LK.jni_hr_del(jpl, env, _jr_glob(9))
        @test _jr_cleared[] == cleared + 2

        @test !LK.jni_hr_unlink(env, jpl.hr_table, 4, _jr_glob(4))   # the slot of 3
        @test LK.jni_hr_unlink(env, jpl.hr_table, 5, _jr_glob(4))
        @test _jr_global_deleted == UInt[_jr_glob(1), _jr_glob(2), _jr_glob(4)]
    end
end

@testset "the jref blob (jpl.c:474-547)" begin
    @test LK.jref_blob.flags == LK.PL_BLOB_UNIQUE | LK.PL_BLOB_LOCAL
    ld, t = _jr_engine(4)
    jpl = LK._query_gd(ld).jpl
    iref = 0x1234
    bytes = collect(reinterpret(UInt8, Int[iref]))
    @test LK.PL_unify_blob(ld, t, bytes, length(bytes), LK.jref_blob)
    a = LK.PL_get_atom(ld, t)
    @test LK.jni_tag_to_iref(jpl, ld, a) == iref
    @test LK.jni_tag_to_iref(jpl, ld, _rs("abc")) === nothing

    @test LK.jni_tag_to_iref_plc(ld, t, 2, _jr_ctx()) == LK.FTRUE
    @test LK.PL_get_integer(ld, t + 1) == iref

    word = LK._atom_word!(ld, a)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.write_jref_handle(ld, s, word, 0)
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) == "<jref>(0x1234)"
    @test !LK.save_jref(ld, word, s)
end

@testset "jni_hr_info_plc and jni_hr_table_plc (jpl.c:1201-1253)" begin
    ld, t = _jr_engine(8)
    jpl = LK._query_gd(ld).jpl
    saved = (jpl.hr_table, jpl.hr_add_count, jpl.hr_old_count, jpl.hr_del_count)
    jpl.hr_table = nothing
    @test LK.jni_hr_create(jpl, 2)
    jpl.hr_table.slots[2] = LK.Hr_Entry(Ptr{Cvoid}(UInt(0x50)), Int32(1), nothing)
    jpl.hr_table.count = 1
    jpl.hr_add_count, jpl.hr_old_count, jpl.hr_del_count = 3, 4, 5
    @test LK.jni_hr_info_plc(ld, t, 4, _jr_ctx()) == LK.FTRUE
    @test [LK.PL_get_integer(ld, t + i) for i in 0:3] == [1, 3, 4, 5]

    @test LK.jni_hr_table_plc(ld, t + 4, 1, _jr_ctx()) == LK.FTRUE        # [[], [1-80]]
    l, h, inner, pair = t + 4, t + 5, t + 6, t + 7
    @test LK.PL_get_list(ld, l, h, l) && LK.PL_get_nil(ld, h)
    @test LK.PL_get_list(ld, l, inner, l)
    @test LK.PL_get_list(ld, inner, pair, inner) && LK.PL_get_nil(ld, inner)
    @test LK.PL_get_arg(ld, 1, pair, h) && LK.PL_get_integer(ld, h) == 1
    @test LK.PL_get_arg(ld, 2, pair, h) && LK.PL_get_integer(ld, h) == 0x50
    @test LK.PL_get_nil(ld, l)
    jpl.hr_table, jpl.hr_add_count, jpl.hr_old_count, jpl.hr_del_count = saved
end

@testset "Java Strings (jpl.c:1058-1178)" begin
    _jr_with_env() do env
        ld, t = _jr_engine(2)
        jpl = LK.jpl_statics()
        @test LK.jni_new_string(jpl, env, UInt8[0x61, 0xe9, 0x62], 2) ==
            Ptr{Cvoid}(UInt(0x99))
        @test _jr_units == UInt16[0x61, 0xe9]
        @test LK.jni_new_wstring(jpl, env, UInt32[0x1f600, 0x61], 2) ==
            Ptr{Cvoid}(UInt(0x99))
        @test _jr_units == UInt16[0xd83d, 0xde00, 0x61]

        released = _jr_released[]
        @test LK.jni_String_to_atom(jpl, ld, env, C_NULL) === nothing
        @test lk_eq(
            LK.jni_String_to_atom(jpl, ld, env, Ptr{Cvoid}(UInt(0x99))), _rs("\U0001f600a")
        )
        @test _jr_released[] == released + 1

        # 10.1.21 (packages-jpl 1c86cd0): jni_unify_String
        @test !LK.jni_unify_String(jpl, ld, env, C_NULL, t)
        @test LK.PL_is_variable(ld, t)
        @test LK.jni_unify_String(jpl, ld, env, Ptr{Cvoid}(UInt(0x99)), t)
        @test lk_eq(LK.PL_get_atom(ld, t), _rs("\U0001f600a"))
        @test LK.jni_unify_String(jpl, ld, env, Ptr{Cvoid}(UInt(0x99)), t)     # the same atom
        @test LK.PL_put_atom_chars(ld, t, codeunits("xy"))
        @test !LK.jni_unify_String(jpl, ld, env, Ptr{Cvoid}(UInt(0x99)), t)
        @test _jr_released[] == released + 4
        @test LK.jni_String_to_text(jpl, ld, env, C_NULL, 0) == (false, nothing)

        @test LK.jni_atom_to_String(jpl, ld, env, _rs("abc")) == Ptr{Cvoid}(UInt(0x99))
        @test _jr_units == UInt16[0x61, 0x62, 0x63]
        @test LK.jni_atom_to_String(jpl, ld, env, _rs("\u03b1")) == Ptr{Cvoid}(UInt(0x99))
        @test _jr_units == UInt16[0x3b1]

        @test LK.PL_put_atom_chars(ld, t, codeunits("xy"))
        @test LK.jni_string_to_String(jpl, ld, env, t) == Ptr{Cvoid}(UInt(0x99))
        @test _jr_units == UInt16[0x78, 0x79]
        @test LK.PL_put_integer(ld, t + 1, 1)
        @test LK.jni_string_to_String(jpl, ld, env, t + 1) === nothing
    end
end
