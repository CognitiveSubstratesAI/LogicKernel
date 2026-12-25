# ORIGINAL: white-box rows of S13FLIREST: PL_query(PL_QUERY_ARGV) (pl-fli.c:6050) and PL_version_info's two signatures
# (pl-fli.c:6174-6175; pl-ext.c registerBuiltins `signonly`; mkvmi.c). The numbers are the kernel's own (its tables are not
# upstream's), so no swipl answer exists: each is rebuilt here from the tables. NOT RUN when written (edit-only).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — PL_query takes the database and the engine: src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "PL_query(PL_QUERY_ARGV) answers the argument vector (pl-fli.c:6050)" begin
    gd = LK.setupProlog(_FR)
    ld = LK.PL_local_data{_FR}(gd)
    gd.cmdline.appl_argv = ["swipl", "x"]
    v = LK.PL_query(gd, ld, LK.PL_QUERY_ARGV)
    @test v === gd.cmdline.appl_argv                        # the vector itself, not a copy
    @test v == ["swipl", "x"]
    @test LK.PL_query(gd, ld, LK.PL_QUERY_ARGC) === 2
    gd.cmdline.appl_argv = String[]
    @test LK.PL_query(gd, ld, LK.PL_QUERY_ARGV) === gd.cmdline.appl_argv
end

@testset "_sign_builtins: the XOR of predicate_signature (pl-ext.c registerBuiltins, signonly)" begin
    base = LK.P_FOREIGN | LK.HIDE_CHILDS | LK.P_LOCKED
    sig(text) =
        LK.MurmurHashAligned2(Vector{UInt8}(text), ncodeunits(text), LK.SIGNATURE_SEED)
    user = sig("p/1/0x" * string(base | LK.TRACE_ME; base=16))     # userpred: TRACE_ME
    sys = sig("\$q/2/0x" * string(base; base=16))                  # a `$` name: no TRACE_ME
    one = Tuple{String, Int, UInt8}[("p", 1, 0x00)]
    two = Tuple{String, Int, UInt8}[("p", 1, 0x00), ("\$q", 2, 0x00)]
    @test LK._sign_builtins(UInt32(0), one) === user
    @test LK._sign_builtins(UInt32(0), two) === user ⊻ sys
    @test LK._sign_builtins(user, one) === UInt32(0)               # XOR into the given signature
end

@testset "PL_version_info(PL_VERSION_BUILT_IN): every built-in table (pl-fli.c:6175)" begin
    want = UInt32(0)
    for table in (LK.foreigns, LK._PRED_TABLES...), e in table
        defflags = startswith(e.predicate_name, '$') ? UInt64(0) : LK.TRACE_ME
        flags = LK.builtin_pred_flags(e.flags, defflags)
        want ⊻= LK.predicate_signature(e.predicate_name, Int(e.arity), flags)
    end
    @test LK.PL_version_info(LK.PL_VERSION_BUILT_IN) === want
    @test want != 0
end

@testset "PL_version_info(PL_VERSION_VM): the instruction table (pl-fli.c:6174, mkvmi.c)" begin
    text = ""
    for i in 0:(length(LK._CODE_TABLE) - 1)
        info = LK.codeTable(LK.code(i))
        kinds = join([string(Int(a)) for a in info.argtype if a != 0x00], ",")
        text *= string(info.name, "&", info.arguments, "&", kinds, "&")
    end
    @test startswith(text, "D_BREAK&0&&I_NOP&0&&H_ATOM&1&$(Int(LK.CA1_DATA))&")
    want = LK.MurmurHashAligned2(Vector{UInt8}(text), ncodeunits(text), 0x12345678)
    @test LK.PL_version_info(LK.PL_VERSION_VM) === want
    @test want != LK.PL_version_info(LK.PL_VERSION_BUILT_IN)
end
