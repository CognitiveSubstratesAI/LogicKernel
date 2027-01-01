# ORIGINAL: the headers of src/ker
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/ker/allocdata.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/h/kernel.h @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1985-2007, University of Amsterdam
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# allocdata.h, and of kernel.h the variables `allocBase` and `allocTop` with the two macros that read them. name.h only includes the
# generated names (h/names.jl); version.h is empty. The free chains of allocdata.h (`struct zone`, `freeChains`, `spaceptr`, `spacefree`)
# serve the allocator that alloc.c leaves out when USE_MALLOC is defined, which it is.

# PORT: allocdata.h ALLOCSIZE as ALLOCSIZE_alloc
const ALLOCSIZE_alloc = 65000      # size of allocation space
# PORT: allocdata.h ALLOCFAST
const ALLOCFAST = 1024
# PORT: allocdata.h MINALLOC
const MINALLOC = 16                # C: sizeof(struct zone) - offsetof(struct zone, start), two words
# PORT: allocdata.h ROUNDALLOC
const ROUNDALLOC = 8
# PORT: allocdata.h roundAlloc
@inline roundAlloc(n::Int)::Int =
    n <= MINALLOC ? MINALLOC : (n + (ROUNDALLOC - 1)) & ~(ROUNDALLOC - 1)

"""
The variables `allocbytes` and `wastedbytes` of allocdata.h, `allocBase` and `allocTop` of kernel.h, and what stands for C's heap:
`next`, the address the next object gets, and `objects`, the record at each address that `allocRange` was told of.
"""
mutable struct alloc_state
    allocbytes::Int                # number of bytes allocated
    wastedbytes::Int               # core in allocation chains
    allocBase::UInt                # lowest allocated memory
    allocTop::UInt                 # highest allocated memory
    next::UInt
    const objects::Dict{UInt, instance}
end
"The heap starts far above the static objects of h/kernel.jl (`S_static`)."
const S_alloc = alloc_state(
    0, 0, UInt(0), UInt(0), UInt(0x10000000), Dict{UInt, instance}()
)

"The object at address `addr`, `nothing` where none is (C casts the number to a pointer)."
objectAt(addr::UInt)::Union{Nothing, instance} = get(S_alloc.objects, addr, nothing)

"The bits of a word: C's `(uintptr_t)(a)`."
@inline wordbits(a::UInt)::UInt = a
@inline wordbits(::Nothing)::UInt = UInt(0)
@inline wordbits(a::TaggedNum)::UInt = a.u
@inline wordbits(a::instance)::UInt = a.address
@inline wordbits(a::PcePtr)::UInt = instance(a).address
# PORT: kernel.h validAddress
@inline validAddress(a)::Bool = S_alloc.allocBase <= wordbits(a) < S_alloc.allocTop
# PORT: kernel.h isAddress
@inline isAddress(a)::Bool = validAddress(a) && wordbits(a) & 7 == 0
