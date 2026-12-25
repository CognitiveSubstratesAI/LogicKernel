# ORIGINAL: white-box tests of packages/jpl/jpl_fli.jl (jpl.c 3585-4590, the natives of org.jpl7.fli.Prolog); no
# swipl-devel counterpart (test_jpl.pl needs a JVM and comes last). No JVM: the `JNIEnv` is a table of Julia
# functions. Expected values:
#   - the method names, the JNI signatures and their argument counts: src/main/java/org/jpl7/fli/Prolog.java;
#   - the failure value of each native: the C function's own (jpl.c 3585-4590);
#   - the table of numbers and the guards are ours (DIVERGES (2) and (3) of the file).
# NOT RUN when written (edit-only): test_s13jpl10_wb has no verdict.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
const _J10 = LogicKernel

const _j10_log = String[]
const _j10_text = Vector{UInt8}("12345\0")
function _j10_NewStringUTF(env::Ptr{Cvoid}, s::Cstring)::Ptr{Cvoid}
    push!(_j10_log, "new " * unsafe_string(s))
    return Ptr{Cvoid}(UInt(0x30))
end
function _j10_GetStringUTFChars(
    env::Ptr{Cvoid}, s::Ptr{Cvoid}, copy::Ptr{Cvoid}
)::Ptr{UInt8}
    push!(_j10_log, "get")
    return pointer(_j10_text)
end
function _j10_ReleaseStringUTFChars(env::Ptr{Cvoid}, s::Ptr{Cvoid}, p::Ptr{UInt8})::Cvoid
    push!(_j10_log, "release")
    return nothing
end
function _j10_AllocObject(env::Ptr{Cvoid}, class::Ptr{Cvoid})::Ptr{Cvoid}
    return class + 1
end

"Call `f(env)` with a fake `JNIEnv *`."
function _j10_with_env(f)
    table = fill(C_NULL, 216)
    s = _J10.jni_env_slot
    table[s.NewStringUTF + 1] = @cfunction(
        _j10_NewStringUTF, Ptr{Cvoid}, (Ptr{Cvoid}, Cstring)
    )
    table[s.GetStringUTFChars + 1] = @cfunction(
        _j10_GetStringUTFChars, Ptr{UInt8}, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid})
    )
    table[s.ReleaseStringUTFChars + 1] = @cfunction(
        _j10_ReleaseStringUTFChars, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8})
    )
    table[s.AllocObject + 1] = @cfunction(
        _j10_AllocObject, Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Cvoid})
    )
    box = Ref{Ptr{Ptr{Cvoid}}}(pointer(table))
    GC.@preserve table box begin
        empty!(_j10_log)
        return f(Ptr{Cvoid}(Base.unsafe_convert(Ptr{Ptr{Ptr{Cvoid}}}, box)))
    end
end

@testset "test_s13jpl10_wb: the JNI helpers" begin
    _j10_with_env() do env
        @test _J10._jpl_AllocObject(env, Ptr{Cvoid}(UInt(0x40))) == Ptr{Cvoid}(UInt(0x41))
        @test _J10._jpl_NewStringUTF(env, "ab") == Ptr{Cvoid}(UInt(0x30))
        @test _J10._jpl_GetStringUTFChars(env, Ptr{Cvoid}(UInt(0x50))) == "12345"
        @test _j10_log == ["new ab", "get", "release"]
        empty!(_j10_log)
        @test _J10._jpl_GetStringUTFChars(env, C_NULL) === nothing
        @test isempty(_j10_log)
        # get_c_lib_version needs no database
        @test _J10.Java_org_jpl7_fli_Prolog_get_1c_1lib_1version(env, C_NULL) ==
            Ptr{Cvoid}(UInt(0x30))
        @test _j10_log == ["new 7.6.1-stable"]
    end
    @test _J10._jpl_word(-1) == typemax(_J10.word)
end

@testset "test_s13jpl10_wb: without a database each native gives its failure value" begin
    st = _J10.jpl_native_state
    old = st.ldmain
    st.ldmain = nothing
    try
        n = C_NULL
        @test _J10.Java_org_jpl7_fli_Prolog_action_1abort(n, n) === Int32(-2)
        @test _J10.Java_org_jpl7_fli_Prolog_attach_1engine(n, n, n) === Int32(-2)
        @test _J10.Java_org_jpl7_fli_Prolog_create_1engine(n, n) === Int32(-2)
        @test _J10.Java_org_jpl7_fli_Prolog_destroy_1engine(n, n) === Int32(-2)
        @test _J10.Java_org_jpl7_fli_Prolog_compare(n, n, n, n) === Int32(-2)
        @test _J10.Java_org_jpl7_fli_Prolog_term_1type(n, n, n) === Int32(-1)
        @test _J10.Java_org_jpl7_fli_Prolog_cons_1functor_1v(n, n, n, n, n) === 0x01    # TRUE, as the C
        @test _J10.Java_org_jpl7_fli_Prolog_next_1solution(n, n, n) === 0x00
        @test _J10.Java_org_jpl7_fli_Prolog_current_1engine_1is_1pool(n, n) === 0x00
        @test _J10.Java_org_jpl7_fli_Prolog_new_1term_1ref(n, n) == C_NULL
        @test _J10.Java_org_jpl7_fli_Prolog_atom_1chars(n, n, n) == C_NULL
        @test _J10.Java_org_jpl7_fli_Prolog_put_1variable(n, n, n) === nothing
    finally
        st.ldmain = old
    end
end

@testset "test_s13jpl10_wb: the guards and the numbers of objects" begin
    st = _J10.jpl_native_state
    old = st.ldmain
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    st.ldmain = ld
    try
        @test _J10._jpl_native((jpl, gd, ldmain) -> ldmain === ld ? 1 : 2, -7) == 1
        out = mktemp() do path, io
            r = redirect_stderr(io) do
                _J10._jpl_native((jpl, gd, ldmain) -> error("boom_s13jpl10"), -7)
            end
            flush(io)
            (r, read(path, String))
        end
        @test out[1] == -7                              # no exception reaches the caller
        @test occursin("boom_s13jpl10", out[2])
        h = _J10._jpl_handle(ld)
        @test h >= 1
        @test _J10._jpl_handle(ld) == h                 # one number per object
        @test _J10._jpl_object(h) === ld
        @test _J10._jpl_object(0) === nothing
        @test _J10._jpl_object(length(st.handles) + 1) === nothing
    finally
        st.ldmain = old
    end
end

@testset "test_s13jpl10_wb: the registration rows" begin
    rows = _J10.jpl_fli_natives
    @test length(rows) == 44
    names = [r[1] for r in rows]
    @test allunique(names)
    @test issubset(
        ["action_abort", "atom_chars", "put_atom_chars", "discard_foreign_frame"], names
    )
    sig = Dict(r[1] => r[2] for r in rows)
    @test sig["open_query"] ==
        "(Lorg/jpl7/fli/module_t;ILorg/jpl7/fli/predicate_t;Lorg/jpl7/fli/term_t;)Lorg/jpl7/fli/qid_t;"
    @test sig["predicate"] ==
        "(Ljava/lang/String;ILjava/lang/String;)Lorg/jpl7/fli/predicate_t;"
    @test sig["put_integer"] == "(Lorg/jpl7/fli/term_t;J)V"
    @test sig["get_name_arity"] ==
        "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/StringHolder;Lorg/jpl7/fli/IntHolder;)Z"
    @test sig["new_term_refs"] == "(I)Lorg/jpl7/fli/term_t;"
    @test all(r -> r[3]() != C_NULL, rows)
    # the arguments of each signature, plus env and jProlog, are those of the Julia method
    for r in rows
        inside = split(r[2][2:end], ')')[1]
        n = length(collect(eachmatch(r"L[^;]*;|[IJDZ]", inside)))
        f = getfield(_J10, Symbol("Java_org_jpl7_fli_Prolog_", replace(r[1], "_" => "_1")))
        @test only(methods(f)).nargs - 1 == n + 2
    end
end
