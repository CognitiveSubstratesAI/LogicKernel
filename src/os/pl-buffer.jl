# UPSTREAM: swipl-devel src/os/pl-buffer.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-buffer.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2024, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# BUF1 (pl-buffer.c): the growable byte buffer (`Buffer`) and the stack of string buffers (`LD->fli.string_buffers`) that
# `PL_get_chars(..., BUF_STACK)` hands its C strings out of; a foreign frame, or `PL_release_string_buffers_from_mark`, gives them back.
# DIVERGES (file-wide): upstream's `char *base, *top, *max` are positions in raw memory; here a `Buffer` holds its block as a
# `Vector{UInt8}` (`data`, whose `length` is `max - base`) and `top` as an offset from `base`; `base == static_buffer` is
# `data === static_buffer`; a NULL `base` is an empty `data` that is not the static buffer. The stack and the discardable buffer are
# one `fli_buffers`, the field `ld.fli`.
# What upstream guarantees, and what is left of it here (S13BUFRING):
#   1. a `BUF_DISCARDABLE` text lives until the next `findBuffer(BUF_DISCARDABLE)` of the thread;
#   2. a `BUF_STACK` text lives until its entry is popped: by the `PL_STRINGS_RELEASE` of the innermost mark around it, else when the
#      frame that was the environment at the push exits or is backtracked over (`ALERT_BUFFER`), else never;
#   3. pops are in stack order, `unfindBuffer` gives back the top entry only; the depth has a tripwire (`string_stack_tripwire`);
#   4. a `BUF_MALLOC` text is the caller's own: it may write to it and it outlives every buffer;
#   5. a string's text is in the global stack: without `BUF_ALLOW_STACK` it is moved out of it before a collection can move it.
# `f__allocFromBuffer` (pl-buffer.h), which takes `bytes` at `top` and grows the block when they do not fit, is `growBuffer` and the step of `top` here.
# The callers of `PL_get_text`, `PL_mb_text` and `PL_get_nchars` here keep the `Vector{UInt8}` of the text, some after the frame or the
# mark has ended, as Julia's collector keeps it alive.
# A forced difference: so 1, 2 and 5 cannot end a text's life: an entry taken by the text functions of src/os/pl-text.jl holds no bytes (they are
# the `PL_chars_t`'s vector) and a popped entry leaves the text readable. The rest is observable and is upstream's: which conversions
# take an entry, the frame it belongs to, when it goes, the depth and its tripwire, and 4.
# MEMORY/THREAD: no raw memory; a `fli_buffers` belongs to one thread, as `LD->fli` does.

"`STATIC_BUFFER_SIZE` of pl-buffer.h: the static array of a `tmp_buffer`."
const STATIC_BUFFER_SIZE = 100
"`SMALL_STATIC_BUFFER_SIZE` of pl-buffer.h: the static array of a `tmp_small_buffer`, and so of a `string_buffer`."
const SMALL_STATIC_BUFFER_SIZE = 512
"`BUFFER_DISCARD_ABOVE` of pl-buffer.h: a buffer whose block is at least this large is released when emptied."
const BUFFER_DISCARD_ABOVE = 4096
"`MAX_LG_STACKED_STRINGS` of pl-buffer.h: the number of chunks of the string stack (the stack holds 2^20 - 1 buffers at most)."
const MAX_LG_STACKED_STRINGS = 20
"`BUF_DISCARDABLE` of SWI-Prolog.h: text goes to the single thread-local buffer."
const BUF_DISCARDABLE = Int(0x00000000)
"`BUF_STACK` of SWI-Prolog.h: text goes to the stack of buffers."
const BUF_STACK = Int(0x00010000)
"`BUF_MALLOC` of SWI-Prolog.h: text goes to a block of its own, the caller's (here: a vector no one else holds)."
const BUF_MALLOC = Int(0x00020000)
"`BUF_ALLOW_STACK` of SWI-Prolog.h: the text of a string may stay on the global stack (no string buffer is taken for it)."
const BUF_ALLOW_STACK = Int(0x00040000)
"`BUF_RING` of SWI-Prolog.h: the legacy name of `BUF_STACK`."
const BUF_RING = BUF_STACK

# PORT: pl-buffer.h buffer as Buffer
# DIVERGES: see the file header. `static_buffer` is the buffer's own static array (its `length` is `sizeof(static_buffer)`: 100 for a
# `tmp_buffer`, 512 for a `tmp_small_buffer`, `sizeof(char *)` for a plain `buffer`); `mmapped` is the `map_region` header flag of the
# block `data` (pl-alloc.c `tmp_malloc`), which `tmp_nrealloc` reads and is false for the static buffer and for NULL.
"A growable byte buffer: `base`..`max` is `data`, `top` the bytes used (pl-buffer.h `struct buffer`)."
mutable struct Buffer
    data::Vector{UInt8}
    top::Int
    mmapped::Bool
    static_buffer::Vector{UInt8}
end

# ORIGINAL: a `Buffer` as `initBuffer` leaves it: empty, on its static array of `static_size` bytes.
"A new buffer after `initBuffer`: empty, on a static array of `static_size` bytes."
function newBuffer(static_size::Int)::Buffer
    s = zeros(UInt8, static_size)
    return Buffer(s, 0, false, s)
end

# ORIGINAL: a `Buffer` as zeroed memory holds it (`LD->fli._discardable_buffer`): `base` NULL, nothing used.
"A new buffer of NULL `base` (zero-initialised memory), with a static array of `static_size` bytes."
function newNullBuffer(static_size::Int)::Buffer
    return Buffer(UInt8[], 0, false, zeros(UInt8, static_size))
end

# ORIGINAL: `b->base == b->static_buffer`.
"Whether `b` is on its static array."
isStaticBuffer(b::Buffer)::Bool = b.data === b.static_buffer

# ORIGINAL: `!b->base` (a NULL base is an empty block that is not the static array: a real block is at least 512 bytes).
"Whether `b` has no block (a NULL `base`)."
isNullBuffer(b::Buffer)::Bool = !isStaticBuffer(b) && isempty(b.data)

# PORT: pl-buffer.h initBuffer
"Make `b` empty on its static array (pl-buffer.h `initBuffer`)."
function initBuffer!(b::Buffer)::Nothing
    b.data = b.static_buffer
    b.top = 0
    b.mmapped = false
    return nothing
end

# PORT: pl-buffer.h discardBuffer_ as discardBuffer!
# DIVERGES: `tmp_free(base)` is dropping the block (Julia's collector frees it); `b` is left as
# a NULL base, so a use before `initBuffer!` finds an empty block.
"Release the block of `b` unless it is the static array (pl-buffer.h `discardBuffer_`)."
function discardBuffer!(b::Buffer)::Nothing
    if !isNullBuffer(b) && !isStaticBuffer(b)
        b.data = UInt8[]
        b.top = 0
        b.mmapped = false
    end
    return nothing
end

# PORT: pl-buffer.h emptyBuffer_ as emptyBuffer!
# DIVERGES: `emptysize` is `length(b.static_buffer)` (upstream's macro passes `sizeof((b)->static_buffer)`).
"Empty `b`: keep a block smaller than `discardsize`, release a larger one for the static array (pl-buffer.h `emptyBuffer_`)."
function emptyBuffer!(b::Buffer, discardsize::Int)::Nothing
    if length(b.data) < discardsize
        b.top = 0
    else
        discardBuffer!(b)
        b.data = b.static_buffer
        b.top = 0
        b.mmapped = false
    end
    return nothing
end

# PORT: pl-buffer.c growBuffer
# DIVERGES: `tmp_malloc` / `tmp_realloc` are `Vector`s (a block of `sz` bytes; `resize!` keeps the bytes as `realloc` does), so
# `false` for "no memory" never happens (Julia raises its own `OutOfMemoryError`; the C-heap `outOfCore` of src/pl-alloc.jl is not on this path). The size comes from
# `tmp_nalloc` / `tmp_nrealloc` as upstream's; `b.mmapped` follows the header `tmp_malloc` writes: a block of `sz` bytes is mapped
# when `sz + SA_OFFSET >= MMAP_THRESHOLD`, and stays mapped when grown.
"Make room for `minfree` more bytes at the top of `b`; true when there is (pl-buffer.c `growBuffer`)."
function growBuffer!(b::Buffer, minfree::Int)::Bool
    osz = length(b.data)
    sz = osz
    top = b.top
    if osz - top >= minfree
        return true
    end
    if sz < 512
        sz = 512                                    # minimum reasonable size
    end
    while top + minfree > sz
        sz *= 2
    end
    if isStaticBuffer(b)
        sz = tmp_nalloc(sz)
        nb = Vector{UInt8}(undef, sz)
        copyto!(nb, 1, b.static_buffer, 1, osz)     # memcpy(new, b->static_buffer, osz)
        b.data = nb
        b.mmapped = sz + SA_OFFSET >= MMAP_THRESHOLD
    else
        sz = tmp_nrealloc(b.mmapped, sz)
        resize!(b.data, sz)                         # tmp_realloc(b->base, sz)
        b.mmapped = b.mmapped || sz + SA_OFFSET >= MMAP_THRESHOLD
    end
    b.top = top
    return true
end

# PORT: pl-buffer.h addMultipleBuffer
# DIVERGES: the macro copies `times` objects of `type`; here the bytes of the objects, which a caller has built. `outOfCore()` for a
# failed `growBuffer` is not reached (`growBuffer!` never returns false).
"Append `src` at the top of `b`, growing it as needed (pl-buffer.h `addMultipleBuffer`)."
function addMultipleBuffer!(b::Buffer, src::Vector{UInt8})::Nothing
    len = length(src)
    if length(b.data) - b.top < len
        growBuffer!(b, len)
    end
    copyto!(b.data, b.top + 1, src, 1, len)
    b.top += len
    return nothing
end

# PORT: pl-buffer.h string_buffer
"One entry of the string stack: the frame it was taken in, and its buffer, on a 512 byte static array (pl-buffer.h `struct string_buffer`)."
mutable struct string_buffer
    frame::Int
    buf::Buffer
end

# ORIGINAL: a `string_buffer` as `malloc` and `initBuffer` leave it.
"A new `string_buffer`: frame 0, an empty buffer on its 512 byte static array."
newStringBuffer()::string_buffer = string_buffer(0, newBuffer(SMALL_STATIC_BUFFER_SIZE))

# PORT: pl-buffer.h string_stack
# DIVERGES: `buffers[k]` (the chunk of `2^k` entries, numbered `2^k` .. `2^(k+1) - 1`, kept as a pointer lowered by `2^k` so that
# `buffers[MSB(i)][i]` is entry `i`) is a `Vector{string_buffer}` indexed `i - 2^k + 1` (`nothing` for NULL) in `buffers[k + 1]`; an
# entry of a chunk is made when `allocNewStringBuffer` hands it out (upstream's `malloc` leaves it uninitialised).
"The stack of string buffers: `top` in use, `allocated` entries made, a warning at `tripwire` (pl-buffer.h `struct string_stack`)."
mutable struct string_stack
    top::Int
    allocated::Int
    tripwire::Int
    buffers::Vector{Union{Nothing, Vector{string_buffer}}}
end

# ORIGINAL: a `string_stack` as zeroed memory holds it (`LD->fli.string_buffers` before the first use).
"A new, empty string stack."
function newStringStack()::string_stack
    chunks = Vector{Union{Nothing, Vector{string_buffer}}}(nothing, MAX_LG_STACKED_STRINGS)
    return string_stack(0, 0, 0, chunks)
end

# ORIGINAL: `&stack->buffers[MSB(i)][i]`.
"Entry `i` (1-based) of the string stack: its chunk is `MSB(i)`, its place in the chunk `i - 2^MSB(i)`."
function _string_stack_entry(stack::string_stack, i::Int)::string_buffer
    k = MSB(i)
    chunk = stack.buffers[k + 1]::Vector{string_buffer}
    return chunk[i - (1 << k) + 1]
end

# ORIGINAL: `LD->fli.string_buffers` and `LD->fli._discardable_buffer`, which the local data of the kernel does not hold.
"The two buffer stores of a thread's foreign interface: the string stack and the discardable buffer."
mutable struct fli_buffers
    string_buffers::string_stack
    discardable::Buffer
end

# ORIGINAL: `LD->fli` after `init_fli`'s zeroing: an empty string stack, the discardable buffer with a NULL base (a plain `buffer`
# has a static array of `sizeof(char *)` bytes).
"The buffer stores of a new thread."
newFliBuffers()::fli_buffers = fli_buffers(newStringStack(), newNullBuffer(8))

# PORT: pl-buffer.c discardStringStack
# DIVERGES: the chunks are set to `nothing` after the `free`; `top` and `allocated` are left
# as they are, as upstream's.
"Release every buffer of the stack and its chunks, at thread exit (pl-buffer.c `discardStringStack`)."
function discardStringStack(stack::string_stack)::Nothing
    i = stack.allocated
    while i > 0
        discardBuffer!(_string_stack_entry(stack, i).buf)
        i -= 1
    end
    k = 1
    while k <= MAX_LG_STACKED_STRINGS && stack.buffers[k] !== nothing
        stack.buffers[k] = nothing                  # free(ptr)
        k += 1
    end
    return nothing
end

# PORT: pl-buffer.c allocNewStringBuffer
# DIVERGES: the string stack holds no engine: `fatalError` finds it through the calling task (src/pl-init.jl); the entry is made here (see `string_stack`).
"Take the next entry of the string stack, making its chunk when it is the first of it (pl-buffer.c `allocNewStringBuffer`)."
function allocNewStringBuffer(stack::string_stack)::string_buffer
    k = MSB(stack.allocated + 1)
    if k >= MAX_LG_STACKED_STRINGS
        fatalError_noreturn(nothing, "Too many stacked strings")
    end
    if stack.buffers[k + 1] === nothing
        nelem = 1 << k
        stack.buffers[k + 1] = Vector{string_buffer}(undef, nelem)
    end
    stack.allocated += 1
    stack.top = stack.allocated
    chunk = stack.buffers[k + 1]::Vector{string_buffer}
    sb = newStringBuffer()
    chunk[stack.allocated - (1 << k) + 1] = sb
    return sb
end

# PORT: pl-buffer.c allocStringBuffer
# DIVERGES: the tripwire message `Sdprintf`s to `stderr` (the kernel's `Sdprintf` writes to a local data this stack is not part of);
# `print_c_backtrace` is the fallback's no-op.
"Push a string buffer: an entry kept from an earlier use, or a new one (pl-buffer.c `allocStringBuffer`)."
function allocStringBuffer(stack::string_stack)::string_buffer
    if stack.top < stack.allocated
        stack.top += 1
        b = _string_stack_entry(stack, stack.top)
    else
        b = allocNewStringBuffer(stack)
        initBuffer!(b.buf)
    end
    if stack.top == stack.tripwire
        print(
            _std_io(Base.stderr, 2),
            "String stack reached tripwire at ", stack.tripwire, ".  C-Stack:\n"
        )
        print_c_backtrace("stacked strings")
    end
    return b
end

# PORT: pl-buffer.c currentBuffer
# DIVERGES: `nothing` is upstream's NULL.
"The top string buffer, `nothing` when the stack is empty (pl-buffer.c `currentBuffer`)."
function currentBuffer(stack::string_stack)::Union{Nothing, string_buffer}
    if stack.top != 0
        return _string_stack_entry(stack, stack.top)
    end
    return nothing
end

# PORT: pl-buffer.c popStringBuffer
# DIVERGES: `assert(stack->top)` and `assert(k == MSB(stack->top))` are `error`s; `free(ptr)` of the chunk is setting its slot to `nothing`.
"Pop the top string buffer: from a power of two above 4 the chunk goes, else the buffer is emptied; the new `top` (pl-buffer.c `popStringBuffer`)."
function popStringBuffer(stack::string_stack)::Int
    stack.top == 0 && error("assertion failed: stack->top")
    if count_ones(stack.top) == 1 && stack.top > 4
        k = MSB(stack.allocated)
        MSB(stack.top) == k || error("assertion failed: k == MSB(stack->top)")
        i = stack.allocated
        while i >= stack.top
            discardBuffer!(_string_stack_entry(stack, i).buf)
            i -= 1
        end
        stack.buffers[k + 1] = nothing              # free(ptr)
        stack.top -= 1
        stack.allocated = stack.top
    else
        i = stack.top
        stack.top -= 1
        discard = i > 16 ? 0 : BUFFER_DISCARD_ABOVE >> i    # discard higher buffers earlier
        emptyBuffer!(_string_stack_entry(stack, i).buf, discard)
    end
    return stack.top
end

# PORT: pl-buffer.c findBuffer
# DIVERGES: `ld` is upstream's `LD` (annotated with the abstract type, `PL_local_data` being defined after this file); the
# `DEBUG(MSG_STRING_BUFFER)` message is not written.
"A buffer for text: a new entry of the string stack for `BUF_STACK`, else the discardable buffer, emptied (pl-buffer.c `findBuffer`)."
function findBuffer(ld::AbstractLocalData, flags::Int)::Buffer
    fb = ld.fli
    if (flags & BUF_STACK) != 0
        sb = allocStringBuffer(fb.string_buffers)
        # sb->frame = environment_frame ? consTermRef(environment_frame) : 0x0;
        sb.frame = ld.environment_frame != 0 ? ld.frames[ld.environment_frame].base : 0
        b = sb.buf
        @atomic ld.alerted |= ALERT_BUFFER                  # LD->alerted |= ALERT_BUFFER
    else
        b = fb.discardable
        if isNullBuffer(b)
            initBuffer!(b)
        else
            emptyBuffer!(b, BUFFER_DISCARD_ABOVE)
        end
    end
    return b
end

# PORT: pl-buffer.c buffer_string
# DIVERGES: `s` is the bytes of the C string without its NUL (upstream: `strlen(s)`), the result is the buffer `b`, whose
# `baseBuffer(b, char)` is upstream's returned pointer: `b.data[1:b.top]` is the string with its NUL.
"Copy the C string `s` and its NUL into a buffer from `findBuffer`; the buffer (pl-buffer.c `buffer_string`)."
function buffer_string(ld::AbstractLocalData, s::Vector{UInt8}, flags::Int)::Buffer
    b = findBuffer(ld, flags)
    addMultipleBuffer!(b, push!(copy(s), 0x00))
    return b
end

# PORT: pl-buffer.c unfindBuffer
# DIVERGES: an empty stack (upstream compares `b` with a NULL entry's address) is "not the top buffer"; the `OOPS` message is
# written to `stderr`, upstream's `Sdprintf`.
"Give back the buffer `b` of `findBuffer(BUF_STACK)` if it is the top one; whether `flags` named the stack (pl-buffer.c `unfindBuffer`)."
function unfindBuffer(fb::fli_buffers, b::Buffer, flags::Int)::Bool
    if (flags & BUF_STACK) != 0
        sb = currentBuffer(fb.string_buffers)
        if sb !== nothing && b === sb.buf
            popStringBuffer(fb.string_buffers)
        else
            print(_std_io(Base.stderr, 2), "OOPS: unfindBuffer(): not top buffer\n")
        end
        return true
    end
    return false
end

# PORT: pl-buffer.c PL_mark_string_buffers
# DIVERGES: the mark is returned (upstream writes `*mark`); the API stub and the `DECL_LD` function are one.
# The pair of API stubs (pl-buffer.c:289,293) is the equivalents row `NAME:src/os/pl-buffer.c:API_STUB` (D-1482).
"The mark to release string buffers back to: the depth of the string stack (pl-buffer.c `PL_mark_string_buffers`)."
PL_mark_string_buffers(fb::fli_buffers)::Int = fb.string_buffers.top

# PORT: pl-buffer.c PL_release_string_buffers_from_mark
"Pop the string buffers above `mark` (pl-buffer.c `PL_release_string_buffers_from_mark`)."
function PL_release_string_buffers_from_mark(fb::fli_buffers, mark::Int)::Nothing
    while fb.string_buffers.top > mark
        popStringBuffer(fb.string_buffers)
    end
    return nothing
end

# PORT: pl-buffer.c release_string_buffers_from_frame
# DIVERGES: `offset` is `consTermRef(fr)`, the reference the caller computes from the frame.
"Pop the string buffers taken in the frame at `offset` or above (pl-buffer.c `release_string_buffers_from_frame`)."
function release_string_buffers_from_frame(fb::fli_buffers, offset::Int)::Nothing
    while true
        sb = currentBuffer(fb.string_buffers)
        if sb !== nothing && sb.frame >= offset
            popStringBuffer(fb.string_buffers)
        else
            break
        end
    end
    return nothing
end
