# ORIGINAL: the headers of src/box
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/box/boxes.h @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: boxes.h MAXHBOXES
const MAXHBOXES = 512              # max per line

# PORT: boxes.h ABSTRACT_HBOX
@ABSTRACT struct ABSTRACT_HBOX
    width::PceInt                  # total width
    ascent::PceInt                 # height above baseline
    descent::PceInt                # depth below baseline
    rubber::Rubber                 # h/v stretchability
end

# PORT: boxes.h hbox as HBox
@NewClass struct HBox
    ABSTRACT_HBOX
end

# PORT: boxes.h tbox as TBox
@NewClass struct TBox
    ABSTRACT_HBOX
    text::CharArray                # represented text
    style::Style                   # used style parameters
end

# PORT: boxes.h grbox as GrBox
@NewClass struct GrBox
    ABSTRACT_HBOX
    graphical::Graphical           # Held in-line graphical
    alignment::PceAny              # top, bottom, center, left, right
end

# PORT: boxes.h rubber as Rubber
@NewClass struct Rubber
    stretch::PceInt                # Get bigger
    shrink::PceInt                 # Get smaller
    level::PceInt                  # hfil/hfill/hfilll (1/2/3)
    natural::PceInt                # Natural desired size
    minimum::PceInt                # Minimum size
    maximum::PceInt                # Maximum size
    linebreak::Name                # @nil, allow, force
end

# PORT: boxes.h parbox as ParBox
@NewClass struct ParBox
    ABSTRACT_DEVICE                # graphical device
    line_width::PceInt             # Max width of a line
    content::PceVector             # Contained hboxes
    alignment::Name                # left,right,center,justify
    auto_crop::BoolObj             # Crop content
    sel_start_box::PceInt          # Selection start: hbox index (NIL: none)
    sel_start_char::PceInt         # Selection start: char in tbox
    sel_end_box::PceInt            # Selection end:   hbox index
    sel_end_char::PceInt           # Selection end:   char in tbox
    sel_mark_box::PceInt           # Drag anchor:     hbox index
    sel_mark_char::PceInt          # Drag anchor:     char in tbox
end

# PORT: boxes.h lbox as LBox
@NewClass struct LBox
    ABSTRACT_DEVICE
    left_margin::PceInt            # width of left margin
    right_margin::PceInt           # with of right margin
    top_sep::PceInt                # separation above
    item_sep::PceInt               # separation between items
    label_sep::PceInt              # label to item distance
    label_width::PceInt            # Width of label box
end

# PORT: boxes.h _parcell as parcell
mutable struct parcell
    box::Union{Nothing, HBox}      # box displayed here
    x::Int                         # Relative X-position
    w::Int                         # Width (stretch!)
    flags::Int                     # PC_* flags
end
parcell() = parcell(nothing, 0, 0, 0)

# PORT: boxes.h _parline as parline
mutable struct parline
    x::Int                         # X, relative to device
    y::Int                         # Y, relative to device
    w::Int                         # Total width of the line
    minx::Int                      # left side
    maxx::Int                      # Natural width
    ascent::Int                    # Total ascent of the line
    descent::Int                   # Total descent of the line
    size::Int                      # # hboxes contained
    graphicals::Int                # # graphicals on line
    shape_graphicals::Int          # # left/right aligned graphicals
    end_of_par::Int                # Last line?
    rlevel::Int                    # Highest rubber-level
    hbox::Vector{parcell}          # array of cells
end
parline() = parline(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, [parcell() for _ in 1:MAXHBOXES]
)
