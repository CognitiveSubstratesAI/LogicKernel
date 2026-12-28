# UPSTREAM: swipl-devel packages/semweb/skiplist.c @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/skiplist.h @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2012-2016, VU University Amsterdam
#
# S13RDF2: the ordered set behind the literals of the RDF database and the keys of its literal maps. A reader takes no
# lock; writers exclude each other by a lock of the caller.
#
# The differences from upstream, cited by number below:
# (1) C puts the payload in front of its cell and finds one from the other by the size. Here a cell has its payload as a
#     field, and a function that returns a payload pointer returns the cell: `cell.payload` is the payload.
# (2) C's `void **scp` points into the `next` array of the list or of a cell, and `scp--` is the same array one level
#     lower. Here it is that array and the level `h`; C's `*scp` is the cell itself. The slot of level `h` is `h + 1`.
# (3) C reads the slot below level 0 before its loop condition ends the loop; that read is not made.
# (4) the allocation callback is gone (Julia's GC owns a cell), and so is its default `sl_malloc`; with it the failure of
#     new_skipcell.
# (5) the DEBUG prints and skiplist_debug, which only sets their level, are not here: no file of the package calls
#     skiplist_debug, so the level is 0 and C never reaches a print (rdf_debug/1 has a level of its own, debug.jl).

# PORT: skiplist.h SKIPCELL_MAX_HEIGHT
const SKIPCELL_MAX_HEIGHT = 31

# PORT: skiplist.h skipcell
# DIVERGES: (1); no `magic`: a reference is always to a cell; the height is the length of `next`.
"A cell of a skip list and its payload (skiplist.h)."
mutable struct skipcell{P}
    const payload::P
    @atomic erased::Bool                                        # Cell is erased
    const next::AtomicMemory{Union{Nothing, skipcell{P}}}
end

# PORT: skiplist.h skiplist
# DIVERGES: (1), (4).
"A skip list of payloads `P`, ordered by `compare(key, payload, client_data)` (skiplist.h)."
mutable struct skiplist{P, C, F, D}
    const client_data::C                                        # Client data for call-backs
    const compare::F
    const destroy::D                                            # destroy(payload, client_data), or nothing
    @atomic height::Int                                         # highest cell
    @atomic count::Int                                          # #elements in skiplist
    const next::AtomicMemory{Union{Nothing, skipcell{P}}}
end

# PORT: skiplist.h skiplist_enum
# DIVERGES: no `list`: C needs it for the payload's size only, (1).
"The state of an enumeration of a skip list of payloads `P` (skiplist.h)."
mutable struct skiplist_enum{P}
    current::Union{Nothing, skipcell{P}}
end

# ORIGINAL: C's `memset(next, 0, ...)` on an array of links.
"`n` empty links to cells of payload `P`."
function _skip_links(::Type{P}, n::Int)::AtomicMemory{Union{Nothing, skipcell{P}}} where {P}
    links = AtomicMemory{Union{Nothing, skipcell{P}}}(undef, n)
    for i in 1:n
        @atomic :monotonic links[i] = nothing
    end
    return links
end

# ORIGINAL: C's `*scp`, (2).
"The cell the link of level `h` of `links` leads to."
_skip_get(links::AtomicMemory, h::Int) = @atomic :acquire links[h + 1]

# ORIGINAL: C's `*scp = cell`, (2). The release makes the cell's own links visible with it.
"Make the link of level `h` of `links` lead to `cell`."
function _skip_set!(
    links::AtomicMemory, h::Int, cell::Union{Nothing, skipcell}
)::Nothing
    @atomic :release links[h + 1] = cell
    return nothing
end

# ORIGINAL: C's `memcpy(p, payload, sl->payload_size)`: the search key of an insertion begins with the payload. A key type
# that holds more than the payload adds a method.
"The payload to store for the search key `key`."
_skip_payload(key) = key

# PORT: skiplist.c next as _skiplist_next
# The state of `my_rand`, one for the process as in C (skiplist.c).
const _skiplist_next = Threads.Atomic{UInt32}(1536581061)

# PORT: skiplist.c my_rand
"The next pseudo random number below 32768 (skiplist.c)."
function my_rand()::UInt32
    while true
        n0 = _skiplist_next[]
        n = n0 * 0x41c64e6d + 0x00003039                        # n0 * 1103515245 + 12345
        (n != n0 && Threads.atomic_cas!(_skiplist_next, n0, n) != n0) && continue
        return (n ÷ 0x00010000) % 0x00008000
    end
end

# PORT: skiplist.c cell_height
"A height for a new cell: `h` with probability 2^-h (skiplist.c)."
function cell_height()::Int
    h = 1
    r = Int(my_rand())
    if r == 32767                                               # all 1-s, create more bits
        r = Int(my_rand()) << 15
    end
    while (r & 0x1) != 0
        h += 1
        r >>= 1
    end
    return h
end

# PORT: skiplist.c skiplist_init
# DIVERGES: returns the new list, where C fills the caller's; (4).
"An empty skip list of payloads `P` (skiplist.c)."
function skiplist_init(
    ::Type{P}, client_data::C, compare::F, destroy::D
)::skiplist{P, C, F, D} where {P, C, F, D}
    return skiplist{P, C, F, D}(
        client_data, compare, destroy, 1, 0, _skip_links(P, SKIPCELL_MAX_HEIGHT)
    )
end

# PORT: skiplist.c skiplist_destroy
# DIVERGES: C frees nothing itself and leaves the links; its `destroy` frees each cell with its payload. `cd` is what
# `destroy` gets, C's `sl->client_data`: the caller's engine where `destroy` needs one (atom_map.jl).
"Call the destroy function of `sl` on each payload (skiplist.c)."
function skiplist_destroy(sl::skiplist{P}, cd::C=sl.client_data)::Nothing where {P, C}
    sc = _skip_get(sl.next, 0)
    while sc !== nothing
        next = _skip_get(sc.next, 0)
        sl.destroy === nothing || sl.destroy(sc.payload, cd)
        sc = next
    end
    return nothing
end

# PORT: skiplist.c new_skipcell
"A new cell of random height for `payload` (skiplist.c)."
function new_skipcell(sl::skiplist{P}, payload::P)::skipcell{P} where {P}
    h = cell_height()
    return skipcell{P}(payload, false, _skip_links(P, h))
end

# PORT: skiplist.c skiplist_find
# DIVERGES: (1), (2), (3).
"The cell of `sl` whose payload equals `payload`; `nothing` if there is none or it is erased (skiplist.c)."
function skiplist_find(
    sl::skiplist{P}, payload::K
)::Union{Nothing, skipcell{P}} where {P, K}
    h = (@atomic :acquire sl.height) - 1                        # h>=1
    scp = sl.next
    scpp = nothing                                              # the array that leads to `sc`
    sc = nothing                                                # the cell of `scp`; nothing: the list
    while h >= 0
        if scpp !== nothing && sc !== nothing
            diff = sl.compare(payload, sc.payload, sl.client_data)::Int
            if diff == 0
                return (@atomic :acquire sc.erased) ? nothing : sc
            elseif diff < 0                                     # cell payload > target
                while true
                    h -= 1                                      # scpp--; scp = *scpp; h--
                    h >= 0 || break
                    sc = _skip_get(scpp, h)
                    sc === nothing || break
                end
                sc === nothing || (scp = sc.next)
                continue
            end
        end
        nscp = _skip_get(scp, h)
        if nscp !== nothing
            scpp = scp
            sc = nscp
            scp = nscp.next
        else
            h -= 1                                              # scpp--; scp--; h--
        end
    end
    return nothing
end

# PORT: skiplist.c skiplist_find_first
# DIVERGES: (1), (2), (3); `payload === nothing` is C's NULL.
"""
The first cell of `sl` whose payload is not before `payload` — the first of all for `nothing` — skipping erased cells;
`nothing` if there is none. `en` is left at the cell after it, for `skiplist_find_next` (skiplist.c).
"""
function skiplist_find_first(
    sl::skiplist{P}, payload::K, en::skiplist_enum{P}
)::Union{Nothing, skipcell{P}} where {P, K}
    if payload === nothing
        found = _skip_get(sl.next, 0)
    else
        found = _skip_lower_bound(sl, payload)
    end
    found === nothing && return nothing
    en.current = _skip_get(found.next, 0)                       # found:
    return (@atomic :acquire found.erased) ? skiplist_find_next(en) : found
end

# ORIGINAL: the search loop of skiplist_find_first, whose `goto found` is this return.
"The first cell of `sl`, erased or not, whose payload is not before `payload`."
function _skip_lower_bound(
    sl::skiplist{P}, payload::K
)::Union{Nothing, skipcell{P}} where {P, K}
    h = (@atomic :acquire sl.height) - 1                        # h>=1
    scp = sl.next
    scpp = nothing
    sc = nothing
    while h >= 0
        if scpp !== nothing && sc !== nothing
            diff = sl.compare(payload, sc.payload, sl.client_data)::Int
            diff == 0 && return sc
            if diff < 0                                         # cell payload > target
                h == 0 && return sc
                while true
                    h -= 1
                    h >= 0 || break
                    sc = _skip_get(scpp, h)
                    sc === nothing || break
                end
                sc === nothing || (scp = sc.next)
                continue
            end
        end
        nscp = _skip_get(scp, h)
        if nscp !== nothing
            scpp = scp
            sc = nscp
            scp = nscp.next
        else
            h -= 1
        end
    end
    return nothing
end

# PORT: skiplist.c skiplist_find_next
# DIVERGES: (1). An erased cell keeps its links, so an enumeration that stands on one goes on.
"The next cell of the enumeration `en` that is not erased, or `nothing` (skiplist.c)."
function skiplist_find_next(en::skiplist_enum{P})::Union{Nothing, skipcell{P}} where {P}
    while true
        sc = en.current
        sc === nothing && return nothing
        en.current = _skip_get(sc.next, 0)
        (@atomic :acquire sc.erased) || return sc
    end
end

# PORT: skiplist.c skiplist_find_destroy
"End the enumeration `en`: nothing to do (skiplist.c)."
skiplist_find_destroy(en::skiplist_enum)::Nothing = nothing

# PORT: skiplist.c skiplist_check
# DIVERGES: a violated `assert` throws; `print` is the stream of the counts, `nothing` for C's false. C compares two
# payloads with the function that takes a search key first: here the caller's `key` makes one of a payload.
"Check the order of `sl` at every level; print the cells per level on `print` (skiplist.c)."
function skiplist_check(
    sl::skiplist{P}, print::Union{Nothing, IOSTREAM}, key::G=identity
)::Bool where {P, G}
    for h in (SKIPCELL_MAX_HEIGHT - 1):-1:0
        sc = _skip_get(sl.next, h)
        prev = nothing
        count = 0
        while sc !== nothing
            count += 1
            if h == 0
                for i in 1:(length(sc.next) - 1)
                    next1 = _skip_get(sc.next, i)
                    if next1 !== nothing
                        next0 = _skip_get(sc.next, i - 1)
                        ordered =
                            next0 !== nothing &&
                            sl.compare(key(next0.payload), next1.payload, sl.client_data) <=
                            0
                        ordered ||
                            error("skiplist_check: links of level $i are not ordered")
                    end
                end
            end
            if prev !== nothing
                sl.compare(key(prev.payload), sc.payload, sl.client_data) < 0 ||
                    error("skiplist_check: cells of level $h are not ordered")
            end
            prev = sc
            sc = _skip_get(sc.next, h)
        end
        print === nothing || Sdprintf(print, "%-4d: %-4d\n", h, count)
    end
    return true
end

# PORT: skiplist.c skiplist_insert
# DIVERGES: (1), (2), (3); returns `(cell, is_new)`, where C writes `*is_new`.
"The cell of `sl` whose payload equals `payload`, made if there is none, and whether it was made (skiplist.c)."
function skiplist_insert(sl::skiplist{P}, payload::K)::Tuple{skipcell{P}, Bool} where {P, K}
    rc = skiplist_find(sl, payload)
    rc === nothing || return (rc, false)
    new = new_skipcell(sl, _skip_payload(payload)::P)
    height = length(new.next)
    height > (@atomic :monotonic sl.height) && (@atomic :release sl.height = height)
    h = (@atomic :monotonic sl.height) - 1
    scp = sl.next
    scpp = nothing
    sc = nothing
    while h >= 0
        if scpp !== nothing && sc !== nothing
            diff = sl.compare(payload, sc.payload, sl.client_data)::Int
            @assert diff != 0
            if diff < 0                                         # cell payload > target
                if h < height
                    _skip_set!(new.next, h, sc)                 # new->next[h] = scp
                    _skip_set!(scpp, h, new)                    # *scpp = &new->next[h]
                end                                             # else: new one is too low
                h -= 1                                          # scpp--; scp = *scpp; h--
                if h >= 0
                    sc = _skip_get(scpp, h)
                    sc === nothing || (scp = sc.next)
                end
                continue
            end
        end
        nscp = _skip_get(scp, h)
        if nscp === nothing
            height > h && _skip_set!(scp, h, new)               # *scp = &new->next[h]
            h -= 1                                              # scpp--; scp--; h--
            continue
        end
        scpp = scp
        sc = nscp
        scp = nscp.next
    end
    @atomic sl.count += 1
    return (new, true)
end

# PORT: skiplist.c skiplist_delete
# DIVERGES: (1), (2), (3).
"Take the cell whose payload equals `payload` out of `sl`, marked erased; `nothing` if there is none (skiplist.c)."
function skiplist_delete(
    sl::skiplist{P}, payload::K
)::Union{Nothing, skipcell{P}} where {P, K}
    h = (@atomic :monotonic sl.height) - 1
    h < 0 && return nothing                                     # empty
    scp = sl.next
    scpp = nothing
    sc = nothing
    while h >= 0
        if scpp !== nothing && sc !== nothing
            diff = sl.compare(payload, sc.payload, sl.client_data)::Int
            if diff <= 0
                if diff == 0
                    @atomic :release sc.erased = true
                    _skip_set!(scpp, h, _skip_get(sc.next, h))  # *scpp = (void**)*scp
                    if h == 0
                        @atomic sl.count -= 1
                        return sc
                    end
                end
                h -= 1                                          # scpp--; scp = *scpp; h--
                if h >= 0
                    sc = _skip_get(scpp, h)
                    sc === nothing || (scp = sc.next)
                end
                continue
            end
        end
        nscp = _skip_get(scp, h)
        if nscp === nothing
            h -= 1                                              # scpp--; scp--; h--
            continue
        end
        scpp = scp
        sc = nscp
        scp = nscp.next
    end
    return nothing
end

# PORT: skiplist.c skiplist_erased_payload
"Whether the cell `sc`, which one of the functions above returned, is erased (skiplist.c)."
skiplist_erased_payload(sc::skipcell)::Bool = @atomic :acquire sc.erased
