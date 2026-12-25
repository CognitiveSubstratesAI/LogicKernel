# ORIGINAL: white-box rows for what S13WRITE4 repaired by reading src/pl-write.jl against pl-write.c function by function.
# test/core_lang/test_s13write4_wb.jl
#   * UNVERIFIED on the kernel: written without a Julia run, the gate decides;
#   * swipl's answers are 10.1.20's (the pin), asked for the rows that Prolog text reaches; addresses are compared by shape.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-write.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _s4_new()
    gd = LK.PL_global_data{_S4}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_S4}(gd)
    ld.GD = gd
    return gd, ld
end

"What `f(stream)` answers and the text it writes to a memory stream."
function _s4_write(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(ld, bufp, sizep, "w")
    s.encoding = LK.ENC_UTF8
    r = f(s)
    LK.Sclose(s, ld)
    b = bufp[]
    return r, b === nothing ? "" : String(b[1:sizep[]])
end

"The texts `A` for which `user:Name(A)` holds after `program` is loaded."
function _s4_answers(ld, gd, program::String, name::Symbol)
    return mktempdir() do dir
        file = joinpath(dir, "s13write4.pl")
        write(file, replace(program, "@DIR@" => dir))
        st, ball = LK.load_file!(gd, ld, file)
        @test st === :ok && ball === nothing
        goal = LK.mk_expr(_S4, _S4[lk_sym(_S4, name), lk_var(_S4, UInt64(1))])
        q = LK.mk_expr(_S4, _S4[lk_sym(_S4, Symbol(":")), lk_sym(_S4, :user), goal])
        [LK.sym_text(LK.child(LK.child(a, 3), 2)) for a in LK.query_answers(ld, q)]
    end
end

# swipl: `<zipper>(0x5d09fce57dc0)`, and `a=<zipper>(0x...)` with no space (pl-zip.c write_zipper: Sfprintf)
@testset "a zipper is written <zipper>(0x...), raw (pl-write.c writeAtom)" begin
    gd, ld = _s4_new()
    got = _s4_answers(
        ld,
        gd,
        """
        s4_zip(A) :-
            open('@DIR@/a.zip', write, S, [type(binary)]),
            zip_open_stream(S, Z, []),
            format(atom(A), '~w ~q', [Z, a=Z]).
        """,
        :s4_zip
    )
    @test length(got) == 1
    @test occursin(r"^<zipper>\(0x[0-9a-f]+\) a=<zipper>\(0x[0-9a-f]+\)$", only(got))
end
