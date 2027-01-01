# UPSTREAM: swipl-devel packages/xpce/src/gra/graphstate.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Upstream's sdl/sdldraw.c includes this file for its static `context`; here that is `S_sdldraw.context`.

# PORT: graphstate.c graphics_state
mutable struct graphics_state
    level::Int
    thickness::Float64
    texture::PceAny                # texture_name or stroke_style
    foreground::PceAny
    background::PceAny
    savedstate::Union{Nothing, graphics_state}   # previous state
end
const GraphicsState = Union{Nothing, graphics_state}

"The changing statics of graphstate.c."
mutable struct graphstate_state
    statelist::GraphicsState
    statechange::Int
end
const S_graphstate = graphstate_state(nothing, 0)

# PORT: graphstate.c g_save
@pce function g_save()::Nothing
    context = S_sdldraw.context
    statelist = S_graphstate.statelist

    S_graphstate.statelist = graphics_state(
        statelist !== nothing ? statelist.level + 1 : 1,
        context.pen,
        context.texture,
        context.colour,
        context.background,
        statelist
    )
end

# PORT: graphstate.c g_restore
@pce function g_restore()::Nothing
    gs = S_graphstate.statelist

    if gs === nothing
        errorPce(NAME_gRestore, NAME_nestMisMatch)
        return nothing
    end

    r_thickness(gs.thickness)
    r_dash(gs.texture)
    r_colour(gs.foreground)
    r_background(gs.background)

    S_graphstate.statelist = gs.savedstate
end
