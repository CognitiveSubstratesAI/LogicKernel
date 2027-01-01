# UPSTREAM: swipl-devel packages/xpce/src/ker/glob.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# glob.c compiles the h/ headers once with GLOBAL defined empty, which allocates every global variable. Here they are the
# fields of the one object GD (h/state.jl), so only the function for Apple's linker is left.

@static if Sys.isapple()
    # PORT: glob.c IAmAGlobalFunctionToMakeMeLoad
    "Oops. The MacOS X (darwin) linker needs one function here; ker/self.c calls it."
    @pce function IAmAGlobalFunctionToMakeMeLoad()::Int
        return 42
    end
end
