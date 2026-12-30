# UPSTREAM: swipl-devel packages/xpce/src/ker/alloc.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2012, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The memory of objects. alloc.c defines USE_MALLOC, so only that branch is compiled and only that branch is here: every object is
# one block of the C library, here one `instance` with an address of its own that is not used again. The functions of the other branch
# are not here: allocate, and with ALLOC_DEBUG count_zone_chain and checkFreeChains.

# PORT: alloc.c alloc
"""
    alloc(n)

A block of `n` bytes (`structsize(T)` for an object): a record with the slot words that lie behind the three words of the header.
Its words are NULL, where C's are undefined until the caller fills them.
"""
@pce function alloc(n::Int)::instance
    S_alloc.allocbytes += n

    p = instance(UInt(0), UInt(0), S_alloc.next, max(cld(n, 8) - 3, 0))
    S_alloc.next += UInt((max(n, 1) + 15) & ~15)    # malloc: multiples of 16, no two blocks alike
    allocRange(p, n)

    return p
end

# PORT: alloc.c unalloc
@pce function unalloc(n::Int, p::PceAny)::Nothing
    S_alloc.allocbytes -= n

    p isa instance && delete!(S_alloc.objects, p.address)
end

# PORT: alloc.c pceInitAlloc
@pce function pceInitAlloc()::Nothing
    S_alloc.wastedbytes = S_alloc.allocbytes = 0
    S_alloc.allocTop = UInt(0)
    S_alloc.allocBase = ~UInt(0)

    alloc(8)                       # initialise Top/Base; C: sizeof(intptr_t)
end

# PORT: alloc.c allocRange
"""
The `size` bytes at `low` hold an object of ours, one from `alloc` or a static one: `isAddress` accepts its address from now on
and `objectAt` finds it.
"""
@pce function allocRange(low::instance, size::Int)::Nothing
    l = low.address

    if l < S_alloc.allocBase
        S_alloc.allocBase = l
    end
    if l + size > S_alloc.allocTop
        S_alloc.allocTop = l + size
    end
    S_alloc.objects[l] = low
end

# PORT: alloc.c listWastedCorePce
@pce function listWastedCorePce(pce::Pce, ppcells::BoolObj)::status
    return SUCCEED
end

# PORT: alloc.c save_string
"C copies the text into a block of its own; a `String` cannot change, so only the bytes are counted."
@pce function save_string(s::String)::String
    S_alloc.allocbytes += sizeof(s) + 1

    return s
end
