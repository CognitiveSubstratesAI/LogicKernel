# ORIGINAL: VMIPLAN3 rows — the pl-vmi.c names that have a marker and no code here (no upstream test file covers an instruction by name).
# The six `*W` forms, `B_THROW` and the helper `bvar_globalise` are no-op functions in src/pl-vmi.jl (the `clear_unused_stack` form):
# each exists, takes the operand upstream's declaration lists, and returns nothing; `I_NOP` keeps its opcode constant.
# EVERY expected value is read off the declarations of pl-vmi.c at swipl-devel 18168e629eab (docs/port_inventory.md rows `H_SMALLINTW`
# ... `T_SMALLINTW`, `B_THROW`; `VMH(bvar_globalise, 1, (int), (voffset))`) and the kernel's own opcode table.
using Test, LogicKernel

const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — no term is built; the file is the same on every type and loads the harness like its siblings
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

@testset "VMIPLAN3: pl-vmi.c names with no code here" begin
    wide = (
        :H_SMALLINTW, :B_SMALLINTW, :L_SMALLINTW, :A_INTEGERW, :T_TRY_SMALLINTW,
        :T_SMALLINTW
    )
    @testset "$n: a function of one word operand that returns nothing" for n in wide
        f = getfield(LK, n)
        @test f isa Function
        @test f(0) === nothing
        @test f(typemax(Int)) === nothing
        @test hasmethod(f, Tuple{Int})
        @test !hasmethod(f, Tuple{})            # the operand is not optional
        @test_throws MethodError f()
        @test !(f isa LK.code)                  # a name, not an opcode constant
    end

    @testset "B_THROW takes no operand" begin
        @test LK.B_THROW() === nothing
        @test hasmethod(LK.B_THROW, Tuple{})
        @test !hasmethod(LK.B_THROW, Tuple{Int})
        @test_throws MethodError LK.B_THROW(0)
    end

    @testset "bvar_globalise(voffset)" begin
        @test LK.bvar_globalise(0) === nothing
        @test LK.bvar_globalise(7) === nothing
        @test hasmethod(LK.bvar_globalise, Tuple{Int})
        @test_throws MethodError LK.bvar_globalise()
    end

    @testset "I_NOP keeps its opcode and its table row" begin
        @test LK.I_NOP isa LK.code
        @test LK.I_NOP == LK.code(1)            # the second VMI() of pl-vmi.c, after D_BREAK
        ci = LK.codeTable(LK.I_NOP)
        @test ci.name === :I_NOP
        @test ci.arguments == 0
        @test !(:I_NOP in LK.VMI_RUN)
    end

    @testset "none of the eight is a row of the code table" begin
        names = Set(LK.codeTable(LK.code(i)).name for i in 0:(length(LK._CODE_TABLE) - 1))
        for n in (wide..., :B_THROW)
            @test !(n in names)
        end
    end
end
