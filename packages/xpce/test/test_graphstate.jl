# ORIGINAL: gra/graphstate.c, the stack of saved drawing states. The context is sdldraw's; what g_restore() sets is caught
# where C hands it to the window system.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE
const LOG = Pair{Symbol, Union{Float64, X.PceAny}}[]

@eval X r_thickness(pen::Float64) = (push!($LOG, :thickness => pen); nothing)
@eval X r_dash(texture::PceAny) = (push!($LOG, :dash => texture); nothing)
@eval X r_colour(c::PceAny) = (push!($LOG, :colour => c); nothing)
@eval X r_background(c::PceAny) = (push!($LOG, :background => c); nothing)

function setcontext(pen, texture, colour, background)
    c = X.S_sdldraw.context
    c.pen = pen
    c.texture = texture
    c.colour = colour
    c.background = background
    return nothing
end

@testset "g_save, g_restore" begin
    level() = X.S_graphstate.statelist === nothing ? 0 : X.S_graphstate.statelist.level
    a, b, c, d = X.rawptr(X.NAME_red), X.rawptr(X.NAME_none), X.NIL, X.DEFAULT
    @test level() == 0
    setcontext(1.5, b, a, c)
    X.g_save()
    @test level() == 1
    setcontext(2.0, a, d, b)
    X.g_save()
    @test level() == 2
    setcontext(9.0, c, c, c)

    X.g_restore()                         # the last saved comes first, in C's order of calls
    @test level() == 1
    @test LOG == [:thickness => 2.0, :dash => a, :colour => d, :background => b]
    empty!(LOG)
    X.g_restore()
    @test level() == 0
    @test LOG == [:thickness => 1.5, :dash => b, :colour => a, :background => c]
end
