# UPSTREAM: swipl-devel packages/xpce/src/h/types.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# The typedefs of the struct pointers are the views `@NewClass` declares; the GLOBAL variables are fields of `GD` (state.jl).

# PORT: types.h CLASSINDEX_OBJECT
const CLASSINDEX_OBJECT = 1
# PORT: types.h CLASSINDEX_TYPE
const CLASSINDEX_TYPE = 2
# PORT: types.h CLASSINDEX_CLASS
const CLASSINDEX_CLASS = 3
# PORT: types.h CLASSINDEX_NAME
const CLASSINDEX_NAME = 4
# PORT: types.h CLASSINDEX_CHAR_ARRAY
const CLASSINDEX_CHAR_ARRAY = 5
# PORT: types.h CLASSINDEX_START
const CLASSINDEX_START = 6

# PORT: types.h EventId
const EventId = PceAny
# PORT: types.h Expression
const Expression = PceAny
# PORT: types.h cell
mutable struct cell <: AlienWord
    next::cell
    value::PceAny
    cell() = (c=new(); c.value=nothing; c.next=c; c)
    cell(next::cell, value) = new(next, value)
end
const Cell = cell
"C's `(Cell)NIL`: the end of every list of cells."
const NILCell = cell()

"A struct behind a `WsRef`, the window system's part of an object (the types are in sdl/)."
abstract type WsStruct end
const WsRef = Union{Nothing, WsStruct}
