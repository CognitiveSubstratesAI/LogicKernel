# ORIGINAL: (S13ATREF3) white-box: the atom references of JPL (jpl.c 975-1000, 4110-4125, 4540-4552); no swipl-devel
# counterpart (test_jpl.pl needs a JVM). No JVM: the `JNIEnv` is a table of Julia functions, as in test_s13jpl10_wb.jl.
# Expected values, read off jpl.c: a Java String unified with a term leaves no reference of its own; an `atom_t` of
# Prolog.new_atom holds one reference, which Prolog.unregister_atom drops.
# NOT RUN when written (edit-only).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A3J = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _a3j_string = Vector{UInt16}(collect(codeunits("s13atref3_jstring")))
const _a3j_holder = Ref{Int64}(0)                       # the one `atom_t`

_a3j_IsInstanceOf(env::Ptr{Cvoid}, o::Ptr{Cvoid}, c::Ptr{Cvoid})::UInt8 = UInt8(1)
_a3j_GetStringLength(env::Ptr{Cvoid}, s::Ptr{Cvoid})::Int32 = Int32(length(_a3j_string))
_a3j_GetStringChars(env::Ptr{Cvoid}, s::Ptr{Cvoid}, copy::Ptr{UInt8})::Ptr{UInt16} =
    pointer(_a3j_string)
_a3j_ReleaseStringChars(env::Ptr{Cvoid}, s::Ptr{Cvoid}, p::Ptr{UInt16})::Cvoid = nothing
_a3j_AllocObject(env::Ptr{Cvoid}, c::Ptr{Cvoid})::Ptr{Cvoid} = Ptr{Cvoid}(UInt(0x40))
_a3j_GetLongField(env::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid})::Int64 = _a3j_holder[]
function _a3j_SetLongField(env::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid}, v::Int64)::Cvoid
    _a3j_holder[] = v
    return nothing
end

# A `@cfunction` signature names no local variable.
const P = Ptr{Cvoid}

"Call `f(env)` with a fake `JNIEnv *`."
function _a3j_with_env(f)
    table = fill(C_NULL, 230)
    s = LK.jni_env_slot
    table[s.IsInstanceOf + 1] = @cfunction(_a3j_IsInstanceOf, UInt8, (P, P, P))
    table[s.GetStringLength + 1] = @cfunction(_a3j_GetStringLength, Int32, (P, P))
    table[s.GetStringChars + 1] = @cfunction(
        _a3j_GetStringChars, Ptr{UInt16}, (P, P, Ptr{UInt8})
    )
    table[s.ReleaseStringChars + 1] = @cfunction(
        _a3j_ReleaseStringChars, Cvoid, (P, P, Ptr{UInt16})
    )
    table[s.AllocObject + 1] = @cfunction(_a3j_AllocObject, Ptr{Cvoid}, (P, P))
    table[s.GetLongField + 1] = @cfunction(_a3j_GetLongField, Int64, (P, P, P))
    table[s.SetLongField + 1] = @cfunction(_a3j_SetLongField, Cvoid, (P, P, P, Int64))
    box = Ref{Ptr{Ptr{Cvoid}}}(pointer(table))
    GC.@preserve table box _a3j_string begin
        return f(Ptr{Cvoid}(Base.unsafe_convert(Ptr{Ptr{Ptr{Cvoid}}}, box)))
    end
end

"The reference count of the atom of the Java String."
function _a3j_count(ld)::Int
    w = LK._atom_word!(ld, lk_sym(_A3J, :s13atref3_jstring))
    return Int(LK.ATOM_REF_COUNT((@atomic LK.atomValue(ld.atoms, w).references)))
end

@testset "jpl.c jni_jobject_to_term: a String's atom keeps no reference ($LK_TERM_IMPL)" begin
    ld = LK.PL_local_data{_A3J}(LK.PL_global_data{_A3J}())
    LK.PL_register_atom(ld, lk_sym(_A3J, :s13atref3_jstring))       # one reference of the test: a count too low is read, not below 0
    c = _a3j_count(ld)
    @test c >= 1
    _a3j_with_env() do env
        t = LK.PL_new_term_ref(ld)
        @test_logs min_level = Base.CoreLogging.Warn begin          # no "OOPS: ... -1 references"
            @test LK.jni_jobject_to_term(
                LK.jpl_statics(), ld, Ptr{Cvoid}(UInt(0x10)), t, env
            )
        end
        @test lk_eq(LK.PL_get_atom(ld, t), lk_sym(_A3J, :s13atref3_jstring))
    end
    @test _a3j_count(ld) == c
end

# 10.1.21 (packages-jpl 1c86cd0): the term is made a variable first, then unified with the String.
@testset "jpl.c Prolog.put_atom_chars: replaces what the term holds ($LK_TERM_IMPL)" begin
    gd = LK.PL_global_data{_A3J}()
    ld = LK.PL_local_data{_A3J}(gd)
    c = _a3j_count(ld)
    st = LK.jpl_native_state
    old, old_ld = st.ldmain, LK.GLOBAL_LD()
    st.ldmain = ld
    gd.jpl.jpl_status = LK.JPL_INIT_OK
    LK.TLD_set_LD(ld)
    try
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_integer(ld, t, 42)
        _a3j_holder[] = Int64(t)                        # the term_t_holder's value
        _a3j_with_env() do env
            @test LK.Java_org_jpl7_fli_Prolog_put_1atom_1chars(
                env, C_NULL, Ptr{Cvoid}(UInt(0x40)), Ptr{Cvoid}(UInt(0x10))
            ) == 1
            @test lk_eq(LK.PL_get_atom(ld, t), lk_sym(_A3J, :s13atref3_jstring))
            @test LK.PL_put_integer(ld, t, 42)
            @test LK.Java_org_jpl7_fli_Prolog_put_1atom_1chars(
                env, C_NULL, Ptr{Cvoid}(UInt(0x40)), C_NULL
            ) == 0
        end
        @test _a3j_count(ld) == c
    finally
        st.ldmain = old
        LK.TLD_set_LD(old_ld)
    end
end

@testset "jpl.c Prolog.new_atom: the atom_t holds a reference ($LK_TERM_IMPL)" begin
    gd = LK.PL_global_data{_A3J}()
    ld = LK.PL_local_data{_A3J}(gd)
    LK.PL_register_atom(ld, lk_sym(_A3J, :s13atref3_jstring))       # as above
    c = _a3j_count(ld)
    @test c >= 1
    st = LK.jpl_native_state
    old, old_ld = st.ldmain, LK.GLOBAL_LD()
    st.ldmain = ld
    gd.jpl.jpl_status = LK.JPL_INIT_OK
    LK.TLD_set_LD(ld)
    try
        _a3j_with_env() do env
            holder = LK.Java_org_jpl7_fli_Prolog_new_1atom(
                env, C_NULL, Ptr{Cvoid}(UInt(0x10))
            )
            @test holder == Ptr{Cvoid}(UInt(0x40))
            @test LK._jpl_word(_a3j_holder[]) ==
                LK._atom_word!(ld, lk_sym(_A3J, :s13atref3_jstring))
            @test _a3j_count(ld) == c + 1
            LK.Java_org_jpl7_fli_Prolog_unregister_1atom(env, C_NULL, holder)
            @test _a3j_count(ld) == c
        end
    finally
        st.ldmain = old
        LK.TLD_set_LD(old_ld)
    end
end
