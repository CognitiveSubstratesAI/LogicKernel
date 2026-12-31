# UPSTREAM: swipl-devel packages/xpce/src/win/tile.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: tile.c gap_after_tile
"""
The gap after the member `t2` of `t`. A gap that can be dragged to resize the tiles next to
it is <-border wide, one that cannot <-fixed_border.
"""
@pce function gap_after_tile(t::TileObj, t2::TileObj)::Int
    canResizeTile(t2) &&                   # do not cache: the layout is
        return valInt(t.border)            # computed while building

    return valInt(t.fixed_border)
end

# PORT: tile.c Max as Max_tile
@inline Max_tile(a::PceAny, b::PceAny)::PceInt = valInt(a) > valInt(b) ? a : b
# PORT: tile.c Min as Min_tile
@inline Min_tile(a::PceAny, b::PceAny)::PceInt = valInt(a) < valInt(b) ? a : b
# C's MAX_TILE_MEMBERS (200) is the length of an array in layoutTile(); ours is as long as
# the members are.
# PORT: tile.c INT_INFINITE
const INT_INFINITE = toInt(PCE_MAX_INT)

# A tile manages a set of non-overlapping areas. It is used to manage the areas of the
# windows in a frame.

# CREATE/DESTROY

# PORT: tile.c initialiseTile
@pce function initialiseTile(t::TileObj, object::PceAny, w::PceInt, h::PceInt)::status
    if notNil(object)
        isDefault(w) && (w = getPCE(object, NAME_width))
        isDefault(h) && (h = getPCE(object, NAME_height))
    end

    @assign t enforced OFF                 # building stage
    @assign t idealWidth w                 # ideal size
    @assign t idealHeight h
    @assign t horStretch toInt(100)        # stretchabilities
    @assign t horShrink toInt(100)
    @assign t verStretch toInt(100)
    @assign t verShrink toInt(100)
    @assign t canResize DEFAULT
    @assign t resized NAME_none
    @assign t orientation NAME_none
    @assign t members NIL                  # subtiles
    @assign t super NIL                    # super-tile
    @assign t manager NIL                  # managing frame/device
    @assign t object object                # managed object
    # Actual area
    @assign t area newObject(GD.ClassArea, ZERO, ZERO, w, h)

    return obtainClassVariablesObject(t)
end

# PORT: tile.c unlinkTile
@pce function unlinkTile(t::TileObj)::status
    if notNil(t.members)
        clearChain(t.members)
        @assign t members NIL
    end

    return SUCCEED
end

# UNRELATE TILE

# PORT: tile.c cleanTile
"""
A member of this tile has been deleted. If there is only one member left, remove this tile
for the hierarchy.
"""
@pce function cleanTile(t::TileObj)::status
    if t.members.size == ONE
        child::TileObj = getHeadChain(t.members)

        if notNil(t.super)
            super = t.super

            replaceChain(super.members, t, child)
            @assign child super super
        else
            addCodeReference(t)            # child->super may be the last
            @assign child super NIL        # reference to t
            @assign child manager t.manager
            freeObject(t)
            delCodeReference(t)
        end

        invalidateCanResizeTile(getRootTile(child))
        computeTile(getRootTile(child))
    else
        invalidateCanResizeTile(getRootTile(t))
        computeTile(t)
    end

    return SUCCEED
end

# PORT: tile.c unrelateTile
@pce function unrelateTile(t::TileObj)::status
    if notNil(t.super)
        super = t.super

        deleteChain(t.super.members, t)
        @assign t super NIL
        @assign t manager NIL
        invalidateCanResizeTile(t)
        cleanTile(super)
    end

    return SUCCEED
end

# CREATING TILE HIERARCHY

# Splitting a tile puts a new super in its place among its siblings, so the super must
# present to them what the tile presented: its ideal size along the axis its parent divides.
# computeTile() cannot know that: on that axis it takes the largest of the members, which is
# the size the new window asks for and not the size there is room for.
#
# It does not take over the tile's stretchability there. A tile that the user has given a
# size (see setTile()) has none left, and inheriting that would freeze the new pair: no
# longer resizable and holding on to the new member's ideal size. A split rearranges, so the
# pair starts fresh.

# PORT: tile.c TILE_STRETCH
const TILE_STRETCH = toInt(100)

# PORT: tile.c commitLayoutTile
"""
Splitting one tile must not move the others. Their ideal sizes are what a layout starts
from, and those may have drifted from what is on the screen. Commit the layout as it stands
before the split, so that the split divides `t` and leaves the rest of the row alone.
"""
@pce function commitLayoutTile(t::TileObj)::Nothing
    if notNil(t.super) && t.super.enforced == ON
        orientation = t.super.orientation
        local cell

        @for_cell cell t.super.members begin
            t2 = TileObj(cell.value)
            size = orientation == NAME_horizontal ? t2.area.w : t2.area.h

            valInt(size) <= 0 &&           # not laid out (yet)
                continue

            if orientation == NAME_horizontal
                @assign t2 idealWidth size
            else
                @assign t2 idealHeight size
            end
        end
    end
end

# PORT: tile.c splitOfTile
@pce function splitOfTile(super::TileObj, t::TileObj, orientation::Name)::Nothing
    if orientation == NAME_horizontal      # parent divides the height
        @assign super idealHeight t.idealHeight
        @assign super verStretch TILE_STRETCH
        @assign super verShrink TILE_STRETCH
    else                                   # parent divides the width
        @assign super idealWidth t.idealWidth
        @assign super horStretch TILE_STRETCH
        @assign super horShrink TILE_STRETCH
    end
end

# PORT: tile.c toTile
@pce function toTile(obj::PceAny)::TileObj
    instanceOfObject(obj, GD.ClassTile) && return TileObj(obj)

    return answerObject(GD.ClassTile, obj)
end

# PORT: tile.c computeTile
@pce function computeTile(t::TileObj)::status
    w::PceInt = ZERO
    h::PceInt = ZERO
    vsh::PceInt = ZERO
    vst::PceInt = ZERO
    hsh::PceInt = ZERO
    hst::PceInt = ZERO
    local cell

    @DEBUG NAME_tile Cprintf("computeTile(%s) --> ", pp(t))

    if t.orientation == NAME_horizontal
        hsh = ZERO
        hst = ZERO
        vsh = INT_INFINITE
        vst = INT_INFINITE

        @for_cell cell t.members begin
            t2 = TileObj(cell.value)

            w = add(w, t2.idealWidth)
            h = Max_tile(h, t2.idealHeight)
            hsh = Max_tile(hsh, t2.horShrink)
            hst = Max_tile(hst, t2.horStretch)
            vsh = Min_tile(vsh, t2.verShrink)
            vst = Min_tile(vst, t2.verStretch)
            w = add(w, toInt(gap_after_tile(t, t2)))
        end

        @assign t idealWidth w
        @assign t horShrink hsh
        @assign t horStretch hst
        @assign t idealHeight h
        @assign t verShrink vsh
        @assign t verStretch vst
    elseif t.orientation == NAME_vertical
        vsh = ZERO
        vst = ZERO
        hsh = INT_INFINITE
        hst = INT_INFINITE

        @for_cell cell t.members begin
            t2 = TileObj(cell.value)

            w = Max_tile(w, t2.idealWidth)
            h = add(h, t2.idealHeight)
            hsh = Min_tile(hsh, t2.horShrink)
            hst = Min_tile(hst, t2.horStretch)
            vsh = Max_tile(vsh, t2.verShrink)
            vst = Max_tile(vst, t2.verStretch)
            h = add(h, toInt(gap_after_tile(t, t2)))
        end

        @assign t idealWidth w
        @assign t horShrink hsh
        @assign t horStretch hst
        @assign t idealHeight h
        @assign t verShrink vsh
        @assign t verStretch vst
    end

    @DEBUG NAME_tile begin
        if t.orientation == NAME_horizontal || t.orientation == NAME_vertical
            Cprintf(
                "%s, %dx%d, -%dx+%d, -%dy+%d\n",
                pp(t.orientation),
                valInt(w), valInt(h),
                valInt(hsh), valInt(hst),
                valInt(vsh), valInt(vst)
            )
        else
            Cprintf("\n")
        end
    end

    return SUCCEED
end

# PORT: tile.c borderTile
"""
->border used to be the only border there was, so it sets both: whoever asks for no border
at all is asking for none around the hierarchy either. ->border_root afterwards is what
tells them apart.
"""
@pce function borderTile(t::TileObj, border::PceInt)::status
    @assign t border border
    @assign t border_root border

    return SUCCEED
end

# PORT: tile.c redrawGapsTile
"""
The colours between and around the tiles are drawn by the manager of the root: a frame fills
its background with them and a tab_frame shows the gap colour in its gaps.
"""
@pce function redrawGapsTile(t::TileObj)::Nothing
    if getRootTile(t) == t
        mgr = t.manager

        if instanceOfObject(mgr, GD.ClassFrame)
            redrawGapsFrame(mgr)
        elseif instanceOfObject(mgr, GD.ClassGraphical)
            sendPCE(mgr, NAME_redraw)
        end
    end
end

# PORT: tile.c gapColourTile
@pce function gapColourTile(t::TileObj, c::Colour)::status
    if t.gap_colour != c
        @assign t gap_colour c
        redrawGapsTile(t)
    end

    return SUCCEED
end

# PORT: tile.c borderColourTile
@pce function borderColourTile(t::TileObj, c::Colour)::status
    if t.border_colour != c
        @assign t border_colour c
        redrawGapsTile(t)
    end

    return SUCCEED
end

# PORT: tile.c inheritTile
"""
A tile put above another takes over its appearance. It may be the root of the hierarchy now,
and <-border_root is the manager's business.
"""
@pce function inheritTile(t::TileObj, from::TileObj)::Nothing
    @assign t border from.border
    @assign t border_root from.border_root
    @assign t fixed_border from.fixed_border
    @assign t gap_colour from.gap_colour
    @assign t border_colour from.border_colour
    @assign t enforced from.enforced
end

# PORT: tile.c nonDelegatingLeftRightTile
@pce function nonDelegatingLeftRightTile(t::TileObj, t2::TileObj, where_::Name)::status
    local super::TileObj
    split = false

    t = getRootTile(t)
    manager = managerTile(t2)
    manager === nothing && (manager = managerTile(t))

    if notNil(t2.super) && t2.super.orientation == NAME_horizontal
        super = t2.super

        if where_ == NAME_right
            insertAfterChain(super.members, t, t2)
        else
            insertBeforeChain(super.members, t, t2)
        end

        @assign t super super
    else
        commitLayoutTile(t2)
        super = newObject(GD.ClassTile, NIL, ZERO, ZERO)

        if where_ == NAME_right
            ch = newObject(GD.ClassChain, t2, t)
        else
            ch = newObject(GD.ClassChain, t, t2)
        end

        @assign super orientation NAME_horizontal
        @assign super members ch
        @assign super.area x t.area.x
        @assign super.area y t.area.y
        if notNil(t2.super)
            replaceChain(t2.super.members, t2, super)
            @assign super super t2.super
        end
        @assign t2 super super
        @assign t super super
        inheritTile(super, t2)
        split = true
    end

    relatedTile(t, t2, manager)

    @TRY computeTile(super)
    split && splitOfTile(super, t2, NAME_horizontal)

    return SUCCEED
end

# PORT: tile.c leftTile
@pce function leftTile(t::TileObj, obj::PceAny, delegate::BoolObj)::status
    t2 = toTile(obj)
    local super::TileObj

    delegate == OFF && return nonDelegatingLeftRightTile(t, t2, NAME_left)

    # One already has a super tile
    if notNil(t.super) && (t.super.orientation == NAME_vertical || notNil(t.super.super))
        return leftTile(t.super, t2, ON)
    end
    if notNil(t2.super) && (t2.super.orientation == NAME_vertical || notNil(t2.super.super))
        return leftTile(t, t2.super, ON)
    end
    # both left-to-right
    if notNil(t.super) && notNil(t2.super)
        return leftTile(t.super, t2.super, ON)
    end

    manager = managerTile(t2)
    manager === nothing && (manager = managerTile(t))

    if notNil(t.super)
        super = t.super
        appendChain(super.members, t2)
    elseif notNil(t2.super)
        super = t2.super
        prependChain(super.members, t)
    else
        super = newObject(GD.ClassTile, NIL, ZERO, ZERO)
        @assign super orientation NAME_horizontal
        @assign super members newObject(GD.ClassChain, t, t2)
        @assign super.area x t.area.x
        @assign super.area y t.area.y
        inheritTile(super, notNil(t2.manager) ? t2 : t) # the old root
    end

    @assign t super super
    @assign t2 super super
    relatedTile(t, t2, manager)
    computeTile(super)

    return SUCCEED
end

# PORT: tile.c rightTile
@pce function rightTile(t::TileObj, obj::PceAny, delegate::BoolObj)::status
    delegate == OFF && return nonDelegatingLeftRightTile(t, toTile(obj), NAME_right)

    return leftTile(toTile(obj), t, ON)
end

# PORT: tile.c nonDelegatingAboveBelowTile
@pce function nonDelegatingAboveBelowTile(t::TileObj, t2::TileObj, where_::Name)::status
    local super::TileObj
    split = false

    t = getRootTile(t)
    manager = managerTile(t2)
    manager === nothing && (manager = managerTile(t))

    if notNil(t2.super) && t2.super.orientation == NAME_vertical
        super = t2.super

        if where_ == NAME_below
            insertAfterChain(super.members, t, t2)
        else
            insertBeforeChain(super.members, t, t2)
        end

        @assign t super super
    else
        commitLayoutTile(t2)
        super = newObject(GD.ClassTile, NIL, ZERO, ZERO)

        if where_ == NAME_below
            ch = newObject(GD.ClassChain, t2, t)
        else
            ch = newObject(GD.ClassChain, t, t2)
        end

        @assign super orientation NAME_vertical
        @assign super members ch
        @assign super.area x t.area.x
        @assign super.area y t.area.y
        if notNil(t2.super)
            replaceChain(t2.super.members, t2, super)
            @assign super super t2.super
        end
        @assign t2 super super
        @assign t super super
        inheritTile(super, t2)
        split = true
    end

    relatedTile(t, t2, manager)

    @TRY computeTile(super)
    split && splitOfTile(super, t2, NAME_vertical)

    return SUCCEED
end

# PORT: tile.c aboveTile
@pce function aboveTile(t::TileObj, obj::PceAny, delegate::BoolObj)::status
    t2 = toTile(obj)
    local super::TileObj

    delegate == OFF && return nonDelegatingAboveBelowTile(t, t2, NAME_above)

    # One already has a super tile
    if notNil(t.super) && (t.super.orientation == NAME_horizontal || notNil(t.super.super))
        return aboveTile(t.super, t2, ON)
    end
    if notNil(t2.super) &&
        (t2.super.orientation == NAME_horizontal || notNil(t2.super.super))
        return aboveTile(t, t2.super, ON)
    end

    if notNil(t.super) && notNil(t2.super)
        return aboveTile(t.super, t2.super, ON)
    end

    manager = managerTile(t2)
    manager === nothing && (manager = managerTile(t))

    if notNil(t.super)
        super = t.super
        appendChain(super.members, t2)
    elseif notNil(t2.super)
        super = t2.super
        prependChain(super.members, t)
    else
        super = newObject(GD.ClassTile, NIL, ZERO, ZERO)
        @assign super orientation NAME_vertical
        @assign super members newObject(GD.ClassChain, t, t2)
        @assign super.area x t.area.x
        @assign super.area y t.area.y
        inheritTile(super, notNil(t2.manager) ? t2 : t) # the old root
    end

    @assign t super super
    @assign t2 super super

    relatedTile(t, t2, manager)
    computeTile(super)

    return SUCCEED
end

# PORT: tile.c belowTile
@pce function belowTile(t::TileObj, obj::PceAny, delegate::BoolObj)::status
    delegate == OFF && return nonDelegatingAboveBelowTile(t, toTile(obj), NAME_below)

    return aboveTile(toTile(obj), t, ON)
end

# LAYOUT MANAGEMENT

# PORT: tile.c managerTile
"""
The <-manager of a tile hierarchy is the object that owns it: the frame whose windows these
are, or (see class tab_frame in library(tab_frame)) the device that displays them. It is
what makes `window ->below' and friends work for both: relateWindow() asks the target
hierarchy who runs it and leaves the attaching and detaching to that object, which does so
with ->attach_window and ->detach_window.

The manager is kept on the root, as that is the only tile that is there for as long as the
hierarchy is. Relating two hierarchies may introduce a new root and dropping a member may
take one away, so both move it.
"""
@pce function managerTile(t::TileObj)::PceAny
    t = getRootTile(t)

    return isNil(t.manager) ? nothing : t.manager
end

# PORT: tile.c setManagerTile
@pce function setManagerTile(t::TileObj, manager::PceAny)::Nothing
    if manager !== nothing
        root = getRootTile(t)
        @assign root manager manager
    end
end

# PORT: tile.c invalidateCanResizeTile
"""
<-can_resize says whether the gap after a tile can be dragged. It is derived from where the
tile sits among its siblings and from what they can do, and cached, as it is asked for on
every pointer move. Relating or dropping a tile changes both, for tiles all over the
hierarchy, so the cache goes. An explicit ->can_resize goes with it: it answers a question
about an arrangement that no longer holds.
"""
@pce function invalidateCanResizeTile(t::TileObj)::Nothing
    @assign t canResize DEFAULT

    if notNil(t.members)
        local cell

        @for_cell cell t.members begin
            invalidateCanResizeTile(cell.value)
        end
    end
end

# PORT: tile.c relatedTile
"""
Called after `t1` and `t2` have been related. The tiles that used to be roots may no longer
be one, so the manager moves to the new root, and the hierarchy has to work out again what
it can resize.
"""
@pce function relatedTile(t1::TileObj, t2::TileObj, manager::PceAny)::Nothing
    if notNil(t1.super)
        @assign t1 manager NIL
    end
    if notNil(t2.super)
        @assign t2 manager NIL
    end

    setManagerTile(t1, manager)
    invalidateCanResizeTile(getRootTile(t1))
end

# PORT: tile.c getManagerTile
@pce function getManagerTile(t::TileObj)::PceAny
    manager = managerTile(t)

    manager !== nothing && return manager

    return nothing
end

# PORT: tile.c managerTileMethod
@pce function managerTileMethod(t::TileObj, manager::PceAny)::status
    root = getRootTile(t)
    @assign root manager manager

    return SUCCEED
end

# PORT: tile.c getRootTile
@pce function getRootTile(t::TileObj)::TileObj
    while notNil(t.super)
        t = t.super
    end

    return t
end

# PORT: tile.c distribute_stretches
@pce function distribute_stretches(s::Vector{stretch}, n::Int, w::Int)::status
    ok = false
    maxloop = n

    if w <= 0
        for i in 1:n
            s[i].size = 0
        end

        return SUCCEED
    end

    while !ok && maxloop > 0
        maxloop -= 1
        total_ideal = 0
        total_stretch = 0
        total_shrink = 0

        for i in 1:n
            total_ideal += s[i].ideal
            total_stretch += s[i].stretch
            total_shrink += s[i].shrink
            @DEBUG NAME_tile Cprintf(
                "%-2d %-3d <- %-3d -> %-3d\n", i - 1, s[i].shrink, s[i].ideal, s[i].stretch
            )
        end

        grow = w - total_ideal

        if grow < 0 && total_shrink == 0
            is_pos = 0
            for i in 1:n                   # who still has something
                # to give
                if (s[i].ideal > 0 || s[i].shrink > 0) && s[i].ideal > s[i].minimum
                    is_pos += 1
                end
            end
            is_pos == 0 && (is_pos = n)    # nobody can: share it out over all
        else
            is_pos = n
        end

        @DEBUG NAME_tile Cprintf("grow = %d, is_pos = %d\n", grow, is_pos)

        growed = 0
        for i in 1:n
            if grow >= 0
                grow_this = if total_stretch == 0
                    div(grow, n)
                else
                    div(grow * s[i].stretch, total_stretch)
                end
            else
                # a tile that is as small as it may get has nothing to give: what it would
                # have given has to come from the others
                if (s[i].ideal == 0 && s[i].shrink == 0) || s[i].ideal <= s[i].minimum
                    grow_this = 0
                else
                    grow_this = if total_shrink == 0
                        div(grow, is_pos)
                    else
                        div(grow * s[i].shrink, total_shrink)
                    end
                end
            end
            s[i].size = s[i].ideal + grow_this
            growed += grow_this
        end

        if grow != growed
            do_grow = grow > 0

            @DEBUG NAME_tile Cprintf("Show grow %d, done %d\n", grow, growed)

            if grow < 0                    # normalise
                grow = -grow
                growed = -growed
            end

            stretchables = 0
            for i in 1:n
                (do_grow ? s[i].stretch : s[i].shrink) > 0 && (stretchables += 1)
            end
            # No one wants, so all have to
            if stretchables == 0
                stretchables = is_pos
                stretchall = false
            else
                stretchall = true
            end
            # distribute outside --> inside
            per_stretchable = div(grow - growed + stretchables - 1, stretchables)

            i = 0
            m = n
            while growed < grow && m > 0
                m -= 1
                j = i % 2 != 0 ? i : n - i - 1

                if stretchall || (do_grow ? s[j + 1].stretch : s[i + 1].shrink) > 0
                    to_grow = grow - growed
                    to_grow < per_stretchable || (to_grow = per_stretchable)

                    # don't go below the minimum
                    if !do_grow && to_grow > s[j + 1].size - s[j + 1].minimum
                        to_grow = s[j + 1].size - s[j + 1].minimum
                    end
                    # already past zero: leave it to the minimum check below, which pins it
                    # and shares the rest out again
                    to_grow < 0 && (to_grow = 0)

                    s[j + 1].size += do_grow ? to_grow : -to_grow
                    growed += to_grow
                end
                i += 1
            end
        end

        ok = true
        for i in 1:n                       # Accept min and max
            sp = s[i]
            if sp.size < sp.minimum
                sp.ideal = sp.minimum
                sp.shrink = 0
                @DEBUG NAME_tile Cprintf(
                    "%d is too small; setting to %d\n", i - 1, sp.minimum
                )
                ok = false
            elseif sp.size > sp.maximum
                sp.ideal = sp.maximum
                sp.stretch = 0
                @DEBUG NAME_tile Cprintf(
                    "%d is too large; setting to %d\n", i - 1, sp.maximum
                )
                ok = false
            end
        end
    end

    return SUCCEED
end

# PORT: tile.c sum_stretches
"Combine stretches in their `natural' direction."
@pce function sum_stretches(sp::AbstractVector{stretch}, len::Int, r::stretch)::Nothing
    r.ideal = 0
    r.minimum = 0
    r.maximum = 0
    r.shrink = 0
    r.stretch = 0

    for i in 1:len
        r.shrink = max(r.shrink, sp[i].shrink)
        r.stretch = max(r.stretch, sp[i].stretch)
        r.ideal += sp[i].ideal
        r.minimum += sp[i].minimum
        if r.maximum < INT_MAX
            r.maximum += sp[i].maximum
            if r.maximum > INT_MAX || r.maximum < 0
                r.maximum = INT_MAX
            end
        end
    end
end

# PORT: tile.c join_stretches
"""
Join a sequence of stretches that have to be forced to be the same width. Minimum and
maximum are easy. The ideal is deduced by starting at the average and then using the
applicable stretch or schrink to arrive at a new weighted average. This process is iterated
for at most 4 times.

The shrink and stretchability of the join should be a weighted average, where low values
have more weight.
"""
@pce function join_stretches(
    stretches::AbstractVector{stretch}, len::Int, r::stretch
)::Nothing
    r.minimum = 0
    r.maximum = INT_MAX

    @DEBUG NAME_stretch Cprintf("Joining %d stretches\n", len)

    for i in 1:len
        sp = stretches[i]
        r.minimum = max(r.minimum, sp.minimum)
        r.maximum = min(r.maximum, sp.maximum)
        @DEBUG NAME_stretch Cprintf(
            "\t%d %d..%d <-%d ->%d\n",
            sp.ideal,
            sp.minimum, sp.maximum,
            sp.shrink, sp.stretch
        )
    end

    avg = 0
    for i in 1:len
        avg += stretches[i].ideal
    end
    avg = div(avg, len)

    for _ in 1:4
        wavg = 0
        tw = 0

        for i in 1:len
            sp = stretches[i]
            w0 = sp.ideal < avg ? sp.stretch : sp.shrink

            if w0 != 0
                w0 = max(div(1000, w0), 1)
            else
                w0 = 100000
            end

            wavg += sp.ideal * w0
            tw += w0
        end
        wavg = div(wavg + div(tw, 2), tw)
        wavg == avg && break
        avg = wavg
    end

    r.ideal = avg

    stretchavg = 0
    shrinkavg = 0
    twstretch = 0
    twshrink = 0

    for i in 1:len
        sp = stretches[i]

        w0 = sp.stretch != 0 ? max(div(1000, sp.stretch), 1) : 100000
        stretchavg += sp.stretch * w0
        twstretch += w0

        w0 = sp.shrink != 0 ? max(div(1000, sp.shrink), 1) : 100000
        shrinkavg += sp.shrink * w0
        twshrink += w0
    end

    r.shrink = div(stretchavg + div(twstretch, 2), twstretch)
    r.stretch = div(shrinkavg + div(twshrink, 2), twshrink)

    @DEBUG NAME_stretch Cprintf(
        "--> %d %d..%d <-%d ->%d\n",
        r.ideal,
        r.minimum, r.maximum,
        r.shrink, r.stretch
    )
end

# A tile is given a size for either of two reasons. The window in it asks for the room its
# content needs -- a dialog that has laid its items out afresh sends ->request_geometry, see
# requestGeometryWindow() in window.c -- or somebody hands out sizes: the user dragging the
# gap after a tile, or a manager giving its panes their share. The latter arrives through
# `tile ->width' and ->height and is what `hand' says.
#
# Only a size given by hand makes the tile hold on to it: a menu bar that grows a row asks
# for the room and is laid out again like anything else. Holding on to a size means giving
# up stretch and shrink, which is what ICanResizeTile() reads to see whether the user may
# drag an edge, so a tile that could be resized before is marked <-resized to say that it
# still can. It is only ever a mark on what a tile could already do: a strip that was fixed
# stays fixed, or the user could drag it shut -- and a strip dragged shut cannot be opened
# again.

# PORT: tile.c markResizedTile
@pce function markResizedTile(t::TileObj, dim::Name)::Nothing # NAME_width or NAME_height
    if t.resized == NAME_none
        @assign t resized dim
    elseif t.resized != dim
        @assign t resized NAME_both
    end
end

# PORT: tile.c isResizedTile
@pce function isResizedTile(t::TileObj, dim::Name)::Bool
    return t.resized == dim || t.resized == NAME_both
end

# PORT: tile.c freezeBeforeTile
"""
Must the tiles before `t` hold on to the size they have? A size given by hand is a share: it
is held, and the ones before it hold theirs, or the layout hands the room straight back. A
window asking for the room its content needs is not, and then there has to be something
after it to give way.
"""
@pce function freezeBeforeTile(t::TileObj, hand::Bool)::Bool
    hand && return true

    tail = t.super.members.tail
    return notNil(tail) && tail.value != t
end

# PORT: tile.c set_tile
@pce function set_tile(
    t::TileObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt, hand::Bool
)::status
    local cell

    @DEBUG NAME_tile begin
        Cprintf("setTile(%s, %s, %s, %s, %s) ", pp(t), pp(x), pp(y), pp(w), pp(h))
        Cprintf("enforced = %s\n", pp(t.enforced))
    end

    # Give a tile at least the border as its size, so it cannot become too small to resize.
    # A size of exactly 0 means there is nothing to show, though: keep that, or an empty
    # window (e.g. a dialog holding only a natively displayed menu_bar) still claims a
    # visible strip. A size given by hand does not say that: dragging a gap shut puts the
    # tile out of reach of the pointer and there is no way back.
    if notDefault(w) && (hand || valInt(w) > 0) && valInt(w) < valInt(t.border)
        w = t.border
    end
    if notDefault(h) && (hand || valInt(h) > 0) && valInt(h) < valInt(t.border)
        h = t.border
    end

    if notDefault(w)
        @assign t idealWidth w

        if t.enforced == ON && notNil(t.super) && freezeBeforeTile(t, hand)
            before = true
            hs = 0
            hg = 0

            @for_cell cell t.super.members begin
                t2 = TileObj(cell.value)

                if before
                    if t2 != t && valInt(t2.area.w) > 0
                        # the size they have: it is not <-ideal_width once anything has had
                        # to give way
                        @assign t2 idealWidth t2.area.w
                    end
                    if hand && ICanResizeTile(t2, NAME_horizontal)
                        markResizedTile(t2, NAME_width) # but stay resizable, see
                    end
                    @assign t2 horStretch ZERO # ICanResizeTile()
                    @assign t2 horShrink ZERO # hold on to the size they have
                    t2 == t && (before = false)
                else
                    hs += valInt(t2.horShrink)
                    hg += valInt(t2.horStretch)
                end
            end
            if hs == 0 || hg == 0
                before = true

                @for_cell cell t.super.members begin
                    t2 = TileObj(cell.value)

                    if before
                        t2 == t && (before = false)
                    else
                        if hs == 0
                            @assign t2 horShrink ONE
                        end
                        if hg == 0
                            @assign t2 horStretch ONE
                        end
                    end
                end
            end
        end
    end
    if notDefault(h)
        @assign t idealHeight h

        if t.enforced == ON && notNil(t.super) && freezeBeforeTile(t, hand)
            before = true
            vs = 0
            vg = 0

            @for_cell cell t.super.members begin
                t2 = TileObj(cell.value)

                if before
                    if t2 != t && valInt(t2.area.h) > 0
                        @assign t2 idealHeight t2.area.h # see above
                    end
                    if hand && ICanResizeTile(t2, NAME_vertical)
                        markResizedTile(t2, NAME_height)
                    end
                    @assign t2 verStretch ZERO
                    @assign t2 verShrink ZERO
                    t2 == t && (before = false)
                else
                    vs += valInt(t2.verShrink)
                    vg += valInt(t2.verStretch)
                end
            end
            if vs == 0 || vg == 0
                before = true

                @for_cell cell t.super.members begin
                    t2 = TileObj(cell.value)

                    if before
                        t2 == t && (before = false)
                    else
                        if vs == 0
                            @assign t2 verShrink ONE
                        end
                        if vg == 0
                            @assign t2 verStretch ONE
                        end
                    end
                end
            end
        end
    end

    if t.enforced != ON
        super = t.super
        while notNil(super)
            computeTile(super)
            super = super.super
        end
    else
        if notNil(t.super)
            layoutTile(getRootTile(t), DEFAULT, DEFAULT, DEFAULT, DEFAULT)
        else
            layoutTile(t, x, y, w, h)
        end
    end

    return SUCCEED
end

# PORT: tile.c setTile
@pce function setTile(t::TileObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt)::status
    return set_tile(t, x, y, w, h, false)
end

# PORT: tile.c unenforceTile
@pce function unenforceTile(t::TileObj)::status
    @assign t enforced OFF

    if notNil(t.members)
        local cell

        @for_cell cell t.members begin
            unenforceTile(cell.value)
        end
    end

    return SUCCEED
end

# PORT: tile.c enforceTile
@pce function enforceTile(t::TileObj, val::BoolObj)::status
    if val == OFF
        unenforceTile(t)
        computeTile(t)
    else
        if t.enforced == OFF
            @assign t enforced ON

            layoutTile(t, DEFAULT, DEFAULT, t.idealWidth, t.idealHeight)
        end
    end

    return SUCCEED
end

# PORT: tile.c non_empty_tile
"""
A member that has no ideal size and cannot stretch will be laid out with size 0. Such a
member must not get a separating border either, or it contributes a visible gap while
showing nothing. This happens for a dialog holding only a menu_bar that is displayed
natively (see ws_has_native_menubar()): without this the frame shows a double border above
its content.
"""
@pce function non_empty_tile(t::TileObj, t2::TileObj)::Bool
    if t.orientation == NAME_horizontal
        return valInt(t2.idealWidth) > 0 || valInt(t2.horStretch) > 0
    else
        return valInt(t2.idealHeight) > 0 || valInt(t2.verStretch) > 0
    end
end

# PORT: tile.c gaps_tile
"The total size of the gaps between the non-empty members of `t`."
@pce function gaps_tile(t::TileObj)::Int
    local cell
    prev::Union{Nothing, TileObj} = nothing
    gaps = 0

    @for_cell cell t.members begin
        t2 = TileObj(cell.value)

        if non_empty_tile(t, t2)
            prev !== nothing && (gaps += gap_after_tile(t, prev))
            prev = t2
        end
    end

    return gaps
end

# PORT: tile.c shrinkability
"""
<->hor_shrink and <->ver_shrink are an encouragement to get smaller, and
distribute_stretches() shares what has to be given up in proportion to it. On its own that
asks a small tile for as many pixels as a large one, which drives the small one to nothing.
What a tile has to give is the encouragement over what it is: turn it into that.
"""
@pce function shrinkability(weight::Int, ideal::Int)::Int
    (weight <= 0 || ideal <= 0) && return 0

    return div(weight * ideal + 99, 100)   # never 0 for a tile that may give
end

# PORT: tile.c MIN_TILE_SIZE
"""
A tile is never laid out smaller than this, so that the window in it stays visible and can
be grabbed: a pane squeezed to nothing cannot be dragged back. A tile that wants less than
this keeps what it wants; the minimum is an offer of room, not a demand for it.
"""
const MIN_TILE_SIZE = 20

# PORT: tile.c tile_minimum
@pce function tile_minimum(t::TileObj, horizontal::Bool)::Int
    ideal = valInt(horizontal ? t.idealWidth : t.idealHeight)

    if t.orientation == NAME_none ||       # a window, or nothing inside
        isNil(t.members)               # to ask
        return ideal < MIN_TILE_SIZE ? ideal : MIN_TILE_SIZE
    end

    along = (t.orientation == NAME_horizontal) == horizontal
    min_ = 0
    local cell

    @for_cell cell t.members begin
        m = tile_minimum(cell.value, horizontal)

        if along
            min_ += m                      # they sit next to each other
        elseif m > min_
            min_ = m                       # they cover one another
        end
    end

    along && (min_ += gaps_tile(t))

    return min_ < ideal ? min_ : ideal     # never more than it asks for
end

# PORT: tile.c layoutTile
@pce function layoutTile(
    t::TileObj, ax::PceInt, ay::PceInt, aw::PceInt, ah::PceInt
)::status
    gaps = isNil(t.members) ? 0 : gaps_tile(t)
    prev::Union{Nothing, TileObj} = nothing # last tile placed

    @assign t enforced ON

    notDefault(aw) && valInt(aw) < 0 && (aw = ZERO)
    notDefault(ah) && valInt(ah) < 0 && (ah = ZERO)

    setArea(t.area, ax, ay, aw, ah)
    x = valInt(t.area.x)
    y = valInt(t.area.y)
    w = valInt(t.area.w)
    h = valInt(t.area.h)

    if isNil(t.super)                      # the outer border is its own: a manager may want none of it and
        root = valInt(t.border_root)       # still separate the tiles inside

        x += root
        y += root
        w -= root * 2
        h -= root * 2
    end

    if t.orientation == NAME_none
        return sendPCE(t.object, NAME_doSet, toInt(x), toInt(y), toInt(w), toInt(h))
    end

    x0 = x                                 # where the box starts
    y0 = y
    local cell

    @DEBUG NAME_tile Cprintf("enter: layoutTile(%s) (%s)\n", pp(t), pp(t.orientation))
    if t.orientation == NAME_horizontal
        s = stretch[]

        @for_cell cell t.members begin
            t2 = TileObj(cell.value)
            sp = stretch()

            sp.minimum = tile_minimum(t2, true)
            sp.maximum = INT_MAX
            sp.ideal = valInt(t2.idealWidth)
            sp.stretch = valInt(t2.horStretch)
            sp.shrink = shrinkability(valInt(t2.horShrink), sp.ideal)
            push!(s, sp)
        end

        distribute_stretches(s, length(s), w - gaps)

        i = 1
        @for_cell cell t.members begin
            t2 = TileObj(cell.value)
            sp = s[i]
            size = sp.size > 0 ? sp.size : 0 # if the minimums do not
            room = x0 + w - x              # fit, a size can be negative

            if sp.size > 0 && prev !== nothing
                x += gap_after_tile(t, prev)
            end
            # the minimums do not fit: keep it inside rather than out of reach
            size > room && (size = room > 0 ? room : 0)
            layoutTile(t2, toInt(x), toInt(y), toInt(size), toInt(h))
            x += size
            sp.size > 0 && (prev = t2)
            i += 1
        end
    else                                   # if ( t->orientation == NAME_vertical )
        s = stretch[]

        @for_cell cell t.members begin
            t2 = TileObj(cell.value)
            sp = stretch()

            sp.minimum = tile_minimum(t2, false)
            sp.maximum = INT_MAX
            sp.ideal = valInt(t2.idealHeight)
            sp.stretch = valInt(t2.verStretch)
            sp.shrink = shrinkability(valInt(t2.verShrink), sp.ideal)
            push!(s, sp)
        end

        distribute_stretches(s, length(s), h - gaps)

        i = 1
        @for_cell cell t.members begin
            t2 = TileObj(cell.value)
            sp = s[i]
            size = sp.size > 0 ? sp.size : 0 # if the minimums do not
            room = y0 + h - y              # fit, a size can be negative

            if sp.size > 0 && prev !== nothing
                y += gap_after_tile(t, prev)
            end
            # the minimums do not fit: keep it inside rather than out of reach
            size > room && (size = room > 0 ? room : 0)
            layoutTile(t2, toInt(x), toInt(y), toInt(w), toInt(size))
            y += size
            sp.size > 0 && (prev = t2)
            i += 1
        end
    end

    @DEBUG NAME_tile Cprintf("exit: layoutTile(%s)\n", pp(t))

    return SUCCEED
end

# PORT: tile.c areaTile
@pce function areaTile(t::TileObj, a::Area)::status
    return setTile(t, a.x, a.y, a.w, a.h)
end

# PORT: tile.c positionTile
@pce function positionTile(t::TileObj, p::Point)::status
    return setTile(t, p.x, p.y, DEFAULT, DEFAULT)
end

# PORT: tile.c sizeTile
@pce function sizeTile(t::TileObj, s::Size)::status
    return setTile(t, DEFAULT, DEFAULT, s.w, s.h)
end

# PORT: tile.c xTile
@pce function xTile(t::TileObj, x::PceInt)::status
    return setTile(t, x, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: tile.c yTile
@pce function yTile(t::TileObj, y::PceInt)::status
    return setTile(t, DEFAULT, y, DEFAULT, DEFAULT)
end

# ->width and ->height are how a size is handed out: the frame's separator drag (see
# tileResizeEvent() in frame.c), the resize gesture of a manager and the shares it gives its
# panes all end here.

# PORT: tile.c widthTile
@pce function widthTile(t::TileObj, w::PceInt)::status
    return set_tile(t, DEFAULT, DEFAULT, w, DEFAULT, true)
end

# PORT: tile.c heightTile
@pce function heightTile(t::TileObj, h::PceInt)::status
    return set_tile(t, DEFAULT, DEFAULT, DEFAULT, h, true)
end

# PORT: tile.c cornerTile
@pce function cornerTile(t::TileObj, pos::Point)::status
    return setTile(t, DEFAULT, DEFAULT, sub(pos.x, t.area.x), sub(pos.y, t.area.y))
end

# PORT: tile.c centerTile
@pce function centerTile(t::TileObj, pos::Point)::status
    return setTile(t, dif(pos.x, t.area.w), dif(pos.y, t.area.h), DEFAULT, DEFAULT)
end

# SET OPERATIONS

# PORT: tile.c forAllTile
@pce function forAllTile(t::TileObj, msg::Code)::status
    if notNil(t.object)
        @TRY forwardCodev(msg, 1, PceAny[t.object])
    end

    if notNil(t.members)
        local st

        @for_chain t.members st begin
            @TRY forAllTile(st, msg)
        end
    end

    return SUCCEED
end

# RESIZE SUPPORT

# Find the tile in a tile-stack that is above/left-of the separation line in which `pos'
# lies. This is used by resizeTileEventFrame() to find the tile to resize.
#
# A tile is considered only a candidate for resizing if it can be resized and there is at
# least one tile below/right of it that can be resized.

# PORT: tile.c ICanResizeTile
"""
Can `t` take part in a resize along `dir`? A tile that has been given a size by hand no
longer stretches -- set_tile() takes that away so that it holds the size it was given -- but
it can be given another one, which is what dragging its edge does. A tile that never
stretched is fixed by whoever built it and stays that way.
"""
@pce function ICanResizeTile(t::TileObj, dir::Name)::status
    if dir == NAME_horizontal
        if isResizedTile(t, NAME_width) || t.horShrink != ZERO || t.horStretch != ZERO
            return SUCCEED
        end
    else
        if isResizedTile(t, NAME_height) || t.verShrink != ZERO || t.verStretch != ZERO
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: tile.c canResizeTile
"""
Whether the gap after `t` can be dragged, from where `t` sits among its siblings and what
they can do. Not cached: see getCanResizeTile().
"""
@pce function canResizeTile(t::TileObj)::Bool
    notDefault(t.canResize) && return t.canResize == ON

    if notNil(t.super) && ICanResizeTile(t, t.super.orientation)
        local cell
        before = true

        @for_cell cell t.super.members begin
            t2 = TileObj(cell.value)

            if before
                t == t2 && (before = false)
            elseif ICanResizeTile(t2, t.super.orientation)
                return true
            end
        end
    end

    return false
end

# PORT: tile.c getCanResizeTile
@pce function getCanResizeTile(t::TileObj)::BoolObj
    if isDefault(t.canResize)
        @assign t canResize (canResizeTile(t) ? ON : OFF)
    end

    return t.canResize
end

# PORT: tile.c rebalanceTile
"""
After a hand resize the tiles left of (above) the dragged edge hold the size they were
given: setTile() takes their stretch and shrink away for that. What is left is a stack in
which one tile takes all that a resize of the frame brings and the others take none, so the
panes no longer keep the relative sizes the user just gave them. ->rebalance turns the
layout as it is now into the wish: every tile asks for the size it has, and asks for its
share of what is added in proportion to that size.

<->hor_shrink is proportional already: layoutTile() hands it to distribute_stretches()
through shrinkability(), which multiplies it by the ideal size. <->hor_stretch is a flat
weight, so it is the one that has to be made proportional. The weights are normalised to
average 100, the default.

A tile that never stretched is fixed by whoever built it and must stay that way;
ICanResizeTile() tells it from one that set_tile() has zeroed after a size was given by
hand, which is marked <-resized. A tile laid out with no size at all is left alone as well:
a share of nothing is nothing, and it would never come back.
"""
@pce function rebalanceTile(t::TileObj)::status
    local cell

    (isNil(t.members) || t.orientation == NAME_none) && return SUCCEED

    horizontal = t.orientation == NAME_horizontal
    total = 0
    n = 0

    @for_cell cell t.members begin
        t2 = TileObj(cell.value)
        size = valInt(horizontal ? t2.area.w : t2.area.h)

        if size > 0 && ICanResizeTile(t2, t.orientation)
            total += size
            n += 1
        end
    end

    @for_cell cell t.members begin
        t2 = TileObj(cell.value)
        size = valInt(horizontal ? t2.area.w : t2.area.h)

        if total > 0 && size > 0 && ICanResizeTile(t2, t.orientation)
            weight = div(100 * n * size + div(total, 2), total)

            weight < 1 && (weight = 1)     # it must keep a say

            @DEBUG NAME_tile Cprintf("rebalance %s: %d (%d)\n", pp(t2), size, weight)

            if horizontal
                @assign t2 idealWidth toInt(size)
                @assign t2 horStretch toInt(weight)
                @assign t2 horShrink toInt(100)
            else
                @assign t2 idealHeight toInt(size)
                @assign t2 verStretch toInt(weight)
                @assign t2 verShrink toInt(100)
            end
        end
    end

    @for_cell cell t.members begin
        rebalanceTile(cell.value)
    end

    return SUCCEED
end

# PORT: tile.c forResizeAreaTile
"""
Calls `func(ctx, tile, x, y, w, h)` for every gap that can be dragged, until one answers
something. `ctx` is whatever the caller's function wants, C's pointer without a type, so
this one is no `@pce` function.
"""
function forResizeAreaTile(t::TileObj, func::F, ctx) where {F}
    if notNil(t.members)
        local cell

        @for_cell cell t.members begin
            t2 = TileObj(cell.value)
            rc = forResizeAreaTile(t2, func, ctx)

            rc !== nothing && return rc

            if notNil(cell.next)
                t3 = TileObj(cell.next.value)
            else
                break
            end

            if t.orientation == NAME_horizontal
                if getCanResizeTile(t2) == ON
                    x0 = valInt(t2.area.x) + valInt(t2.area.w)
                    x1 = valInt(t3.area.x)

                    if x1 > x0             # there is a gap: see below
                        rc = func(ctx, t2, toInt(x0), t.area.y, toInt(x1 - x0), t.area.h)

                        rc !== nothing && return rc
                    end
                end
            else
                if getCanResizeTile(t2) == ON
                    y0 = valInt(t2.area.y) + valInt(t2.area.h)
                    y1 = valInt(t3.area.y)

                    if y1 > y0             # there is a gap: see below
                        rc = func(ctx, t2, t.area.x, toInt(y0), t.area.w, toInt(y1 - y0))

                        rc !== nothing && return rc
                    end
                end
            end
        end
    end

    return nothing
end

# <-resize_areas returns a chain of areas that cover the gaps between resizable sub-tiles.
# The frame paints these using the window system (see ws_draw_resize_frame()). A tile
# hierarchy that lives inside a graphical device (see class tab_frame) paints them itself
# and thus needs the areas.
#
# A member laid out with no size at all leaves no gap after it -- see the comment at
# non_empty_tile(), which is what withholds the border in that case. Reporting one anyway is
# worse than useless: the gap is a rectangle of zero height, ws_draw_resize_area_frame()
# draws a line down the middle of it, and the middle of nothing is the first row of the tile
# that follows.

# PORT: tile.c add_resize_area_tile
@pce function add_resize_area_tile(
    ctx::PceAny, t::TileObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::PceAny
    ch = Chain(ctx)

    appendChain(ch, newObject(GD.ClassArea, x, y, w, h))

    return nothing                         # continue
end

# PORT: tile.c getResizeAreasTile
@pce function getResizeAreasTile(t::TileObj)::Chain
    ch::Chain = answerObject(GD.ClassChain)

    forResizeAreaTile(t, add_resize_area_tile, ch)

    return ch
end

# PORT: tile.c getSubTileToResizeTile
@pce function getSubTileToResizeTile(t::TileObj, pos::Point)::Union{Nothing, TileObj}
    if pointInArea(t.area, pos) && notNil(t.members)
        local cell

        @DEBUG NAME_tile Cprintf(
            "getSubTileToResizeTile() at %s, %s: ", pp(pos.x), pp(pos.y)
        )

        # in the area of a sub-tile
        @for_cell cell t.members begin
            t2 = TileObj(cell.value)

            if pointInArea(t2.area, pos) && notNil(t2.members)
                t3 = getSubTileToResizeTile(t2, pos)

                t3 !== nothing && return t3
            end
        end

        @for_cell cell t.members begin
            t2 = TileObj(cell.value)

            if notNil(cell.next)
                t3 = TileObj(cell.next.value)
            else
                break
            end

            # +/- 1: be a bit relaxed
            if t.orientation == NAME_horizontal
                if valInt(pos.x) >= valInt(t2.area.x) + valInt(t2.area.w) - 1 &&
                    valInt(pos.x) <= valInt(t3.area.x) + 1
                    if getCanResizeTile(t2) == ON
                        @DEBUG NAME_tile Cprintf("%s\n", pp(t2))
                        return t2
                    else
                        @goto no
                    end
                end
            else
                if valInt(pos.y) >= valInt(t2.area.y) + valInt(t2.area.h) - 1 &&
                    valInt(pos.y) <= valInt(t3.area.y) + 1
                    if getCanResizeTile(t2) == ON
                        @DEBUG NAME_tile Cprintf("%s\n", pp(t2))
                        return t2
                    else
                        @goto no
                    end
                end
            end
        end
    end

    @label no
    @DEBUG NAME_tile Cprintf("NONE\n")
    return nothing
end

# CLASS DECLARATION

# Type declarations

# PORT: tile.c T_initialise as T_initialise_tile
const T_initialise_tile = ["object=object*", "width=[int]", "height=[int]"]

# PORT: tile.c T_xADintD_yADintD_widthADintD_heightADintD as T_xADintD_yADintD_widthADintD_heightADintD_tile
const T_xADintD_yADintD_widthADintD_heightADintD_tile = [
    "x=[int]", "y=[int]", "width=[int]", "height=[int]"
]

# PORT: tile.c T_associate as T_associate_tile
const T_associate_tile = ["object", "delegate=[bool]"]

# Instance Variables

# PORT: tile.c var_tile
const var_tile = vardecl[
    IV(NAME_idealWidth, "int", IV_BOTH, NAME_dimension, "Desired width of the tile"),
    IV(NAME_idealHeight, "int", IV_BOTH, NAME_dimension, "Desired height of the tile"),
    IV(NAME_horStretch, "int", IV_BOTH, NAME_resize, "Encouragement to get wider"),
    IV(NAME_horShrink, "int", IV_BOTH, NAME_resize, "Encouragement to get smaller"),
    IV(NAME_verStretch, "int", IV_BOTH, NAME_resize, "Encouragement to get higher"),
    IV(NAME_verShrink, "int", IV_BOTH, NAME_resize, "Encouragement to get lower"),
    IV(NAME_canResize, "[bool]", IV_SEND, NAME_resize, "Can be resized by user?"),
    IV(
        NAME_resized, "{none,width,height,both}", IV_NONE,
        NAME_resize, "Has been given a size by ->width and ->height"
    ),
    SV(
        NAME_border, "int", IV_GET | IV_STORE, borderTile,
        NAME_appearance, "Distance between areas that can be resized"
    ),
    IV(NAME_borderRoot, "int", IV_BOTH, NAME_appearance, "Distance around the root tile"),
    IV(
        NAME_fixedBorder, "int", IV_BOTH,
        NAME_appearance, "Distance between areas that cannot be resized"
    ),
    SV(
        NAME_gapColour, "colour", IV_GET | IV_STORE, gapColourTile,
        NAME_appearance, "Colour between the tiles"
    ),
    SV(
        NAME_borderColour, "colour", IV_GET | IV_STORE, borderColourTile,
        NAME_appearance, "Colour of <-border_root around the tiles"
    ),
    IV(
        NAME_orientation, "{none,horizontal,vertical}", IV_GET,
        NAME_layout, "Direction of adjacent sub-tiles"
    ),
    IV(NAME_members, "chain*", IV_GET, NAME_organisation, "Managed tiles (subtiles)"),
    IV(NAME_super, "tile*", IV_GET, NAME_organisation, "Tile that manages me"),
    IV(NAME_object, "object*", IV_GET, NAME_client, "Object managed"),
    IV(
        NAME_manager, "object*", IV_NONE,
        NAME_organisation, "Frame or device managing the hierarchy"
    ),
    SV(
        NAME_area, "area", IV_GET | IV_STORE, areaTile,
        NAME_dimension, "Area of the object"
    ),
    IV(
        NAME_enforced, "bool", IV_GET,
        NAME_layout, "If @on, the tile's layout will be enforced"
    )
]

# Send Methods

# PORT: tile.c send_tile
const send_tile = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_tile, initialiseTile,
        DEFAULT, "Create from object, width and height"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTile, DEFAULT, "Unlink sub and super-tiles"),
    SM(NAME_center, 1, "point", centerTile, NAME_dimension, "Set center by moving tile"),
    SM(NAME_corner, 1, "point", cornerTile, NAME_dimension, "Set point opposite to origin"),
    SM(NAME_height, 1, "int", heightTile, NAME_dimension, "Set H of tile"),
    SM(NAME_position, 1, "point", positionTile, NAME_dimension, "Set XY of the tile"),
    SM(
        NAME_set, 4, T_xADintD_yADintD_widthADintD_heightADintD_tile, setTile,
        NAME_dimension, "Set XYWH of entire tile"
    ),
    SM(NAME_size, 1, "size", sizeTile, NAME_dimension, "Set WH of the tile"),
    SM(NAME_width, 1, "int", widthTile, NAME_dimension, "Set W of tile"),
    SM(NAME_x, 1, "int", xTile, NAME_dimension, "Set X of the tile"),
    SM(NAME_y, 1, "int", yTile, NAME_dimension, "Set Y of the tile"),
    SM(NAME_forAll, 1, "code", forAllTile, NAME_iterate, "Iterate over all <-object's"),
    SM(NAME_above, 2, T_associate_tile, aboveTile, NAME_layout, "Place a tile above me"),
    SM(NAME_below, 2, T_associate_tile, belowTile, NAME_layout, "Place a tile below me"),
    SM(NAME_enforce, 1, "[bool]", enforceTile, NAME_layout, "Enforce the tile layout"),
    SM(
        NAME_layout, 4, T_xADintD_yADintD_widthADintD_heightADintD_tile, layoutTile,
        NAME_layout, "Compute subtile layout and adjust objects"
    ),
    SM(NAME_left, 2, T_associate_tile, leftTile, NAME_layout, "Place a tile to my left"),
    SM(NAME_right, 2, T_associate_tile, rightTile, NAME_layout, "Place a tile to my right"),
    SM(
        NAME_compute, 0, nothing, computeTile,
        NAME_update, "Compute ideal sizes from sub-tiles"
    ),
    SM(
        NAME_unrelate, 0, nothing, unrelateTile,
        NAME_layout, "Remove me from my super-tile"
    ),
    SM(
        NAME_manager, 1, "object*", managerTileMethod,
        NAME_organisation, "Object that manages this hierarchy"
    ),
    SM(
        NAME_rebalance, 0, nothing, rebalanceTile,
        NAME_resize, "Ask for the current sizes, and shares in proportion"
    )
]

# Get Methods

# PORT: tile.c get_tile
const get_tile = getdecl[
    GM(
        NAME_root, 0, "tile", nothing, getRootTile,
        NAME_organisation, "Root of the tile-hierarchy"
    ),
    GM(
        NAME_subTileToResize, 1, "tile", "point", getSubTileToResizeTile,
        NAME_event, "Tile above or left-of gap at point"
    ),
    GM(NAME_canResize, 0, "bool", nothing, getCanResizeTile, NAME_resize, nothing),
    GM(
        NAME_resizeAreas, 0, "chain", nothing, getResizeAreasTile,
        NAME_resize, "New chain of area for the resizable gaps"
    ),
    GM(
        NAME_manager, 0, "object", nothing, getManagerTile,
        NAME_organisation, "Object that manages this hierarchy"
    )
]

# Resources

# PORT: tile.c rc_tile
const rc_tile = classvardecl[
    RC(NAME_border, "int", "4", "Border between subtiles that can be resized"),
    RC(NAME_borderRoot, "int", "4", "Border around the root tile"),
    RC(NAME_fixedBorder, "int", "0", "Border between subtiles that cannot be resized"),
    RC(NAME_gapColour, "colour", "ui_tile_gap", "Colour between the tiles"),
    RC(
        NAME_borderColour, "colour", "ui_tile_border",
        "Colour of <-border_root around the tiles"
    ),
    RC(
        NAME_separatorColour, "colour*", "ui_tile_separator",
        "Colour of the separator lines (@nil: foreground)"
    ),
    RC(NAME_separatorPen, "0..", "1", "Thickness of the separator lines (0: no line)")
]

# Class Declaration

# PORT: tile.c tile_termnames
const tile_termnames = [NAME_object, NAME_idealWidth, NAME_idealHeight]

# PORT: tile.c tile_decls
const tile_decls = ClassDecl(var_tile, send_tile, get_tile, rc_tile, 1, tile_termnames)


# PORT: tile.c makeClassTile
@pce function makeClassTile(class::Class)::status
    return declareClass(class, tile_decls)
end
