# UPSTREAM: swipl-devel src/pl-segstack.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-segstack.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# SEGGAP1 (pl-segstack.c): the chunked stack, a stack allocated in chunks of raw memory, used for cycle detection, `findall/3` answers,
# the compiler's pending arguments and the evaluator's argument stack. The kernel's callers keep `Vector`s and use them as stacks
# (src/pl-prims.jl, src/pl-bag.jl, src/pl-copyterm.jl, src/pl-tabling.jl: `push!`, `pop!`, `last`, `empty!`); this file is the chunk logic
# itself, as a MODEL OF THE MEMORY: no kernel code calls it, and the tests drive it directly.
#
# The memory model (ORIGINAL, no upstream counterpart): upstream's `char *` pointers are `Int` ADDRESSES, 0 being NULL. A `segchunk` owns
# `data`, its bytes after the header, at the virtual address `addr` (`CHUNK_DATA(c)` is `addr` plus the header); every chunk of one stack
# gets its own range from the stack's `next_addr`, with a gap behind it, so a pointer test such as scanSegStack's "is `top` inside this chunk"
# means what it means in C. A pointer is dereferenced by `segstack_read` / `_seg_write!`, which find the chunk that holds the address.
# `tmp_malloc` of a chunk is `segchunk(...)` (it cannot fail: the `NULL` return of pushSegStack_ is unwritten), `tmp_free` is dropping the
# last reference (Julia's collector), and `scanSegStack` is the same walk. The barriers of 11.1.0 are written where upstream has them.

# No upstream twin: `offsetof(segchunk, data)`: `char *top` (8), `size_t size` (8), `int allocated` (4, padded to 8), the two links (8 + 8).
const SEGCHUNK_HEADER = 40

# ORIGINAL: the first virtual address a stack hands out (so that 0 stays NULL).
const SEGSTACK_FIRST_ADDR = 4096

# PORT: pl-segstack.h segchunk
# DIVERGES: the links are `Union{Nothing, segchunk}` (NULL is `nothing`); `allocated` is a `Bool`; `top` is an address (see the file header);
# `addr` and `data` are the model of the chunk's memory (the header's `double data[1]` and what follows it: `size - SEGCHUNK_HEADER` bytes).
"A chunk of a chunked stack (pl-segstack.h `segchunk`): `top` when closed, `size` of the whole chunk, `allocated` (must be freed), the links."
mutable struct segchunk
    top::Int
    size::Int
    allocated::Bool
    next::Union{Nothing, segchunk}
    previous::Union{Nothing, segchunk}
    addr::Int
    data::Vector{UInt8}
end

# PORT: pl-segstack.h segstack
# DIVERGES: `first`, `last` are `Union{Nothing, segchunk}`; `base`, `top`, `max` are addresses; `next_addr` is the model's (ORIGINAL).
"A chunked stack (pl-segstack.h `segstack`)."
mutable struct segstack
    unit_size::Int
    chunk_count::Int
    first::Union{Nothing, segchunk}
    last::Union{Nothing, segchunk}
    base::Int
    top::Int
    max::Int
    next_addr::Int
end

# PORT: pl-segstack.h CHUNK_DATA
"The address of the data of chunk `c` (pl-segstack.h `CHUNK_DATA`)."
CHUNK_DATA(c::segchunk)::Int = c.addr + SEGCHUNK_HEADER

# PORT: pl-segstack.h segStackHasData
"Whether the current chunk of `stack` has data: `top` is not NULL and above `base` (pl-segstack.h `segStackHasData`)."
segStackHasData(stack::segstack)::Bool = stack.top != 0 && stack.top > stack.base

# PORT: pl-segstack.h segStackHasSpace
"Whether the current chunk of `stack` has room for `size` bytes (pl-segstack.h `segStackHasSpace`)."
segStackHasSpace(stack::segstack, size::Int)::Bool =
    stack.top != 0 && stack.top + size <= stack.max

# ORIGINAL: `tmp_malloc`'s block of `req` bytes in pl-alloc.c (`tmp_nalloc`, MMAP_STACK branch: `req` below a page, else whole pages holding
# `req` and the 16-byte region header, less the header), with the page size and `MMAP_THRESHOLD` of the build. wip/alloc1 has `tmp_nalloc`
# (src/pl-alloc.jl): this is that function until it lands, then `pushSegStack_` calls it.
function _chunk_nalloc(req::Int)::Int
    req < 32768 - 16 && return req
    pg = pgsize()
    return div(req + 16 + pg - 1, pg) * pg - 16
end

# PORT: pl-segstack.c next_chunk_size
# DIVERGES: `stack->last && stack->last->allocated` is the argument `last_size`: the `size` of the last chunk when there is one and it
# was `malloc`ed (`allocated`), else 0 (no chunk, or the first one is the stack's static chunk); `stack->unit_size` is `unit_size`.
"The size of the next chunk of a chunked stack: twice the last allocated chunk, else 1024 doubled to hold four units (pl-segstack.c `next_chunk_size`)."
function next_chunk_size(last_size::Int, unit_size::Int)::Int
    if last_size > 0
        return last_size * 2
    end
    size = 1024
    while size < 4 * unit_size
        size *= 2
    end
    return size
end

# ORIGINAL: `next_chunk_size(stack)` of the C call site: reads the two arguments off the stack.
function _next_chunk_size(stack::segstack)::Int
    last = stack.last
    return next_chunk_size(
        last !== nothing && last.allocated ? last.size : 0, stack.unit_size
    )
end

# ORIGINAL: a new chunk of `size` bytes in the stack's address range (the model of `tmp_malloc(size)` / the static buffer of initSegStack).
function _new_chunk!(stack::segstack, size::Int, allocated::Bool)::segchunk
    addr = stack.next_addr
    stack.next_addr = addr + div(size + 15, 16) * 16 + 16
    return segchunk(
        0, size, allocated, nothing, nothing, addr, zeros(UInt8, size - SEGCHUNK_HEADER)
    )
end

# ORIGINAL: the chunk of `stack` that holds the byte at `addr` (the model of dereferencing a `char *`).
function _seg_chunk_of(stack::segstack, addr::Int)::segchunk
    c = stack.last
    while c !== nothing
        CHUNK_DATA(c) <= addr < c.addr + c.size && return c
        c = c.previous
    end
    error("segstack: the address $(addr) is in no chunk of the stack")
end

# ORIGINAL: `memcpy(ptr, data, n)` into the stack (`ptr` an address in some chunk); `data` must hold `n` bytes.
function _seg_write!(
    stack::segstack, ptr::Int, data::AbstractVector{UInt8}, n::Int
)::Nothing
    length(data) >= n || error("segstack: $(n) bytes asked of a source of $(length(data))")
    c = _seg_chunk_of(stack, ptr)
    off = ptr - CHUNK_DATA(c)
    ptr + n <= c.addr + c.size ||
        error("segstack: a write of $(n) bytes at $(ptr) leaves its chunk")
    copyto!(c.data, off + 1, data, 1, n)
    return nothing
end

"The `n` bytes at address `ptr` of `stack` (ORIGINAL: what C reads through a `void *` the functions of pl-segstack.c answer)."
function segstack_read(stack::segstack, ptr::Int, n::Int)::Vector{UInt8}
    c = _seg_chunk_of(stack, ptr)
    off = ptr - CHUNK_DATA(c)
    ptr + n <= c.addr + c.size ||
        error("segstack: a read of $(n) bytes at $(ptr) leaves its chunk")
    return c.data[(off + 1):(off + n)]
end

# PORT: pl-segstack.c pushSegStack_
# SYNC: 11.1.0 00d20329f
# DIVERGES: `data` is the unit's bytes, `nothing` for NULL; the answer is the address of the unit (upstream's `void *`), 0 only for NULL, which
# upstream answers when `tmp_malloc` fails: a chunk here cannot fail to be allocated. Upstream does not count the new chunk in
# `chunk_count` (only popSegStack_ and popTopOfSegStack_ decrement it): kept as is.
"Push a unit of `stack->unit_size` bytes copied from `data` (or uninitialised), opening a new chunk when the current one is full; the address of the unit (pl-segstack.c `pushSegStack_`)."
function pushSegStack_(stack::segstack, data::Union{Nothing, Vector{UInt8}})::Int
    if segStackHasSpace(stack, stack.unit_size)
        ptr = stack.top

        if data !== nothing
            _seg_write!(stack, ptr, data, stack.unit_size)  # memcpy(ptr, data, stack->unit_size)
        end
        stack.top = ptr + stack.unit_size

        return ptr
    else
        chunksize = _chunk_nalloc(_next_chunk_size(stack))
        chunk = _new_chunk!(stack, chunksize, true)         # tmp_malloc(chunksize)

        last = stack.last
        chunk.previous = last
        chunk.top = CHUNK_DATA(chunk)                       # async scanning
        MEMORY_RELEASE()                                    # Sync with scanSegStack()
        if last !== nothing
            last.next = chunk
            last.top = stack.top
            stack.top = chunk.top                           # async scanning
            MEMORY_RELEASE()
            stack.last = chunk
        else
            stack.top = chunk.top                           # async scanning
            stack.last = stack.first = chunk
        end

        stack.base = CHUNK_DATA(chunk)
        stack.max = chunk.addr + chunk.size                 # addPointer(chunk, chunk->size)
        if data !== nothing
            _seg_write!(stack, CHUNK_DATA(chunk), data, stack.unit_size)
        end
        MEMORY_RELEASE()                                    # Sync with scanSegStack()
        stack.top = CHUNK_DATA(chunk) + stack.unit_size

        return CHUNK_DATA(chunk)
    end
end

# PORT: pl-segstack.c pushRecordSegStack
# SYNC: 11.1.0 00d20329f
# DIVERGES: a `Record` is a pointer upstream and is stored as its 8 bytes; a kernel `record{T}` is an object that has no bytes, so `r` is
# the record's handle as an `Int` (little-endian bytes, as the build's machines hold a pointer).
"Push the record handle `r` on a stack of records (pl-segstack.c `pushRecordSegStack`); `false` if no memory."
function pushRecordSegStack(stack::segstack, r::Int)::Bool
    if stack.top + 8 <= stack.max                           # stack->top + sizeof(r) <= stack->max
        _seg_write!(stack, stack.top, collect(reinterpret(UInt8, [r])), 8)
        MEMORY_RELEASE()                                    # Sync with scanSegStack()
        stack.top += 8

        return true
    else
        return pushSegStack_(stack, collect(reinterpret(UInt8, [r]))) != 0
    end
end

# PORT: pl-segstack.c popSegStack_
# DIVERGES: `data` is the buffer the unit is copied to, `nothing` for NULL; `tmp_free(chunk)` of a popped chunk is dropping it.
"Pop the top unit into `data` (or just drop it); `false` if the stack is empty (pl-segstack.c `popSegStack_`)."
function popSegStack_(stack::segstack, data::Union{Nothing, Vector{UInt8}})::Bool
    while true
        if segStackHasData(stack)
            stack.top -= stack.unit_size
            if data !== nothing
                copyto!(
                    data,
                    1,
                    segstack_read(stack, stack.top, stack.unit_size),
                    1,
                    stack.unit_size
                )
            end

            return true
        else
            chunk = stack.last

            if chunk !== nothing
                prev = chunk.previous
                if prev !== nothing
                    stack.last = prev
                    prev.next = nothing
                    # if ( chunk->allocated ) tmp_free(chunk)

                    chunk = prev
                    stack.base = CHUNK_DATA(chunk)
                    stack.max = chunk.addr + chunk.size
                    stack.top = chunk.top
                    stack.chunk_count -= 1
                    continue                                # goto again
                end
            end

            return false
        end
    end
end

# PORT: pl-segstack.c topOfSegStack
# DIVERGES: the answer is an address, 0 for NULL (read it with `segstack_read`); upstream's `assert` is an error here.
"The address of the top unit of `stack`, 0 if there is none (pl-segstack.c `topOfSegStack`)."
function topOfSegStack(stack::segstack)::Int
    if stack.top >= stack.base + stack.unit_size
        return stack.top - stack.unit_size
    else
        last = stack.last
        chunk = last === nothing ? nothing : last.previous
        if chunk !== nothing
            chunk.top - stack.unit_size >= CHUNK_DATA(chunk) ||
                error("topOfSegStack: assertion failed")
            return chunk.top - stack.unit_size
        end
    end

    return 0
end

# PORT: pl-segstack.c popTopOfSegStack_
# DIVERGES: `assert(0)` (an empty stack) is an error; the freed chunk is dropped (`tmp_free(del)`).
"Drop the top unit of `stack`, discarding the chunk if it is the last unit of it (pl-segstack.c `popTopOfSegStack_`)."
function popTopOfSegStack_(stack::segstack)::Nothing
    while true
        if stack.top >= stack.base + stack.unit_size
            stack.top -= stack.unit_size
            return nothing
        else
            chunk = stack.last

            if chunk !== nothing
                prev = chunk.previous
                if prev !== nothing
                    stack.chunk_count -= 1
                    stack.last = prev
                    prev.next = nothing
                    chunk = prev
                    stack.top = chunk.top
                    Threads.atomic_fence()                  # MEMORY_BARRIER(): Sync with scanSegStack()
                    stack.base = CHUNK_DATA(chunk)
                    stack.max = chunk.addr + chunk.size

                    # if ( del->allocated ) tmp_free(del)
                    continue                                # goto again
                end
            end

            error("popTopOfSegStack_: the stack is empty")  # assert(0)
        end
    end
end

# PORT: pl-segstack.c scan_chunk
# DIVERGES: `func` is called with the ADDRESS of each cell (upstream's `void *`); read it with `segstack_read`.
"Call `func` on the cells of one chunk from `top` down to `base`, last first (pl-segstack.c `scan_chunk`)."
function scan_chunk(stack::segstack, top::Int, base::Int, func::F)::Nothing where {F}
    while top >= base + stack.unit_size
        top -= stack.unit_size
        func(top)
    end
    return nothing
end

# PORT: pl-segstack.c scanSegStack
# SYNC: 11.1.0 00d20329f
"Call `func` on every living cell of `stack`, last to first (pl-segstack.c `scanSegStack`)."
function scanSegStack(stack::segstack, func::F)::Nothing where {F}
    chunk = stack.last
    if chunk !== nothing                                    # something there
        MEMORY_ACQUIRE()                                    # Sync with push
        if stack.base == CHUNK_DATA(chunk)
            top = stack.top

            MEMORY_ACQUIRE()                                # Sync with push

            if !(top > chunk.addr && top <= chunk.addr + chunk.size)
                top = chunk.top                             # top has moved to new chunk
            end
            scan_chunk(stack, top, CHUNK_DATA(chunk), func)
            chunk = chunk.previous
        end
        while chunk !== nothing
            scan_chunk(stack, chunk.top, CHUNK_DATA(chunk), func)
            chunk = chunk.previous
        end
    end
    return nothing
end

# PORT: pl-segstack.c free_segstack_chunks
# DIVERGES: `tmp_free(c)` is dropping the chunk; its links are cut so that a chunk kept by mistake does not reach the others (ORIGINAL).
"Free the chunk `c` and the chunks after it (pl-segstack.c `free_segstack_chunks`)."
function free_segstack_chunks(c::Union{Nothing, segchunk})::Nothing
    while c !== nothing
        n = c.next
        c.next = nothing                                    # tmp_free(c)
        c.previous = nothing
        c = n
    end
    return nothing
end

# PORT: pl-segstack.c clearSegStack_
# DIVERGES: the caller tests `s->first` (clearSegStack): a stack with no chunk is a `TypeError` here. The `memset(s, 0)`
# zeroes `unit_size` too, as upstream; `next_addr` is the model's and stays.
"Empty `stack`, keeping its static first chunk (pl-segstack.c `clearSegStack_`)."
function clearSegStack_(s::segstack)::Nothing
    c = s.first::segchunk

    if !c.allocated                                         # statically allocated first chunk
        n = c.next

        c.next = nothing
        s.last = c
        s.base = s.top = c.top
        s.max = c.addr + c.size
        s.chunk_count = 1

        free_segstack_chunks(n)
    else                                                    # all dynamic chunks
        free_segstack_chunks(c)
        s.unit_size = 0                                     # memset(s, 0, sizeof(*s))
        s.chunk_count = 0
        s.first = nothing
        s.last = nothing
        s.base = 0
        s.top = 0
        s.max = 0
    end
    return nothing
end

# PORT: pl-segstack.h initSegStack
# DIVERGES: the stack is returned (upstream fills one the caller declared) and `len` bytes are the static first chunk's size, header included:
# the caller's `char buf[len]` (data is not an argument: the model allocates it, `allocated` false). `len` not above the header is an error
# (upstream's `assert(len > sizeof(*chunk))` is O_DEBUG only).
"A new empty chunked stack of units of `unit_size` bytes, with a static first chunk of `len` bytes when `len` is not 0 (pl-segstack.h `initSegStack`)."
function initSegStack(unit_size::Int, len::Int)::segstack
    stack = segstack(unit_size, 0, nothing, nothing, 0, 0, 0, SEGSTACK_FIRST_ADDR)

    if len != 0
        len > SEGCHUNK_HEADER ||
            error("initSegStack: a first chunk of $(len) bytes holds no data")
        chunk = _new_chunk!(stack, len, false)
        chunk.size = len
        stack.base = stack.top = chunk.top = CHUNK_DATA(chunk)
        stack.last = stack.first = chunk
        stack.max = chunk.addr + len                        # addPointer(chunk, len)
        stack.chunk_count = 1
        chunk.allocated = false
        chunk.next = nothing
        chunk.previous = nothing
    end
    return stack
end

# PORT: pl-segstack.h emptySegStack
"Whether `s` holds no unit (pl-segstack.h `emptySegStack`)."
function emptySegStack(s::segstack)::Bool
    last = s.last
    return s.top == s.base && (last === nothing || last.previous === nothing)
end

# PORT: pl-segstack.h popSegStack
# DIVERGES: the macro of `type`; the unit is `unit_size` bytes, copied to the buffer `to`.
"Pop the top unit into `to` (pl-segstack.h `popSegStack`); `false` if the stack is empty."
function popSegStack(stack::segstack, to::Vector{UInt8})::Bool
    if segStackHasData(stack)
        stack.top -= stack.unit_size
        copyto!(to, 1, segstack_read(stack, stack.top, stack.unit_size), 1, stack.unit_size)
        return true
    end
    last = stack.last
    (last === nothing || last.previous === nothing) && return false
    return popSegStack_(stack, to)
end

# PORT: pl-segstack.h pushSegStack
# DIVERGES: the macro of `type`; the unit is the `unit_size` bytes of `data`.
"Push the unit `data` (pl-segstack.h `pushSegStack`); `false` if no memory."
function pushSegStack(stack::segstack, data::Vector{UInt8})::Bool
    if segStackHasSpace(stack, stack.unit_size)
        _seg_write!(stack, stack.top, data, stack.unit_size)
        stack.top += stack.unit_size
        return true
    end
    return pushSegStack_(stack, data) != 0
end

# PORT: pl-segstack.h clearSegStack
"Empty `s` if it has a chunk (pl-segstack.h `clearSegStack`)."
function clearSegStack(s::segstack)::Nothing
    if s.first !== nothing
        clearSegStack_(s)
    end
    return nothing
end

# PORT: pl-segstack.h discardSegStack
"Free the dynamic chunks of `s` (pl-segstack.h `discardSegStack`); the stack is not usable afterwards."
function discardSegStack(s::segstack)::Nothing
    c = s.first

    if c !== nothing
        if !c.allocated
            c = c.next
        end
        free_segstack_chunks(c)
    end
    return nothing
end

# PORT: pl-segstack.h topsOfSegStack
# DIVERGES: the addresses are the answer (a vector of `count`), not an output array; running out of chunks is an error (undefined upstream).
# Upstream re-reads `stack->last->previous` at every step: a third chunk is never reached, the second one is read again (kept as is).
"The addresses of the top `count` units of `stack`, top first (pl-segstack.h `topsOfSegStack`)."
function topsOfSegStack(stack::segstack, count::Int)::Vector{Int}
    tops = Int[]
    p = stack.top - stack.unit_size
    base = stack.base

    while true
        while count > 0 && p >= base
            push!(tops, p)
            p -= stack.unit_size
            count -= 1
        end

        if count > 0
            last = stack.last
            chunk = last === nothing ? nothing : last.previous
            chunk === nothing && error("topsOfSegStack: the stack holds fewer units")
            p = chunk.top - stack.unit_size
            base = CHUNK_DATA(chunk)
        else
            break
        end
    end
    return tops
end

# PORT: pl-segstack.h quickPopTopOfSegStack
"Drop the top unit if that does not discard a chunk (pl-segstack.h `quickPopTopOfSegStack`)."
function quickPopTopOfSegStack(stack::segstack)::Bool
    if stack.top >= stack.base + stack.unit_size
        stack.top -= stack.unit_size
        return true
    end
    return false
end

# PORT: pl-segstack.h popTopOfSegStack
"Drop the top unit (pl-segstack.h `popTopOfSegStack`)."
function popTopOfSegStack(stack::segstack)::Nothing
    if !quickPopTopOfSegStack(stack)
        popTopOfSegStack_(stack)
    end
    return nothing
end
