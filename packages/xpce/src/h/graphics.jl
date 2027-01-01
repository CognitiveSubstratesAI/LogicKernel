# UPSTREAM: swipl-devel packages/xpce/src/h/graphics.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: graphics.h TYPE_TEXTURE
const TYPE_TEXTURE = "texture_name|stroke_style"
# PORT: graphics.h TYPE_FILL
const TYPE_FILL = "colour|gradient|image|{foreground,background}*"
# PORT: graphics.h TYPE_FILL_ARG
const TYPE_FILL_ARG = "[colour|gradient|image|{foreground,background}]*"
# PORT: graphics.h TYPE_FILL_3D
const TYPE_FILL_3D = "[colour|gradient|image|{foreground,background}|elevation]*"
# PORT: graphics.h MAX_WRAP_LINES
const MAX_WRAP_LINES = 100         # line-wraps in text-objects
# PORT: graphics.h GTK_BUTTON_MARGIN
const GTK_BUTTON_MARGIN = 5        # Lowered region of default button
# PORT: graphics.h PULLRIGHT_GAP
const PULLRIGHT_GAP = 3            # gap between item and => in popup
# PORT: graphics.h SCROLL_PAGE_PROM
const SCROLL_PAGE_PROM = 900       # Scroll one page
# PORT: graphics.h BUTTON_mask
const BUTTON_mask = 0x0ffff
# PORT: graphics.h BUTTON_control
const BUTTON_control = 0x00001
# PORT: graphics.h BUTTON_shift
const BUTTON_shift = 0x00002
# PORT: graphics.h BUTTON_meta
const BUTTON_meta = 0x00004
# PORT: graphics.h BUTTON_gui
const BUTTON_gui = 0x00008         # Windows key/Apple Command key
# PORT: graphics.h BUTTON_ms_left
const BUTTON_ms_left = 0x00010
# PORT: graphics.h BUTTON_ms_middle
const BUTTON_ms_middle = 0x00020
# PORT: graphics.h BUTTON_ms_right
const BUTTON_ms_right = 0x00040
# PORT: graphics.h BUTTON_ms_button4
const BUTTON_ms_button4 = 0x00080
# PORT: graphics.h BUTTON_ms_button5
const BUTTON_ms_button5 = 0x00100
# PORT: graphics.h CLICK_TYPE_mask
const CLICK_TYPE_mask = 0x070000
# PORT: graphics.h CLICK_TYPE_single
const CLICK_TYPE_single = 0x010000
# PORT: graphics.h CLICK_TYPE_double
const CLICK_TYPE_double = 0x020000
# PORT: graphics.h CLICK_TYPE_triple
const CLICK_TYPE_triple = 0x040000
# PORT: graphics.h TEXTFIELD_EDITABLE
const TEXTFIELD_EDITABLE = 0x01    # if editable field
# PORT: graphics.h TEXTFIELD_COMBO
const TEXTFIELD_COMBO = 0x02       # if combo-box displayed
# PORT: graphics.h TEXTFIELD_COMBO_DOWN
const TEXTFIELD_COMBO_DOWN = 0x04  # after combo-box has been clicked
# PORT: graphics.h TEXTFIELD_STEPPER
const TEXTFIELD_STEPPER = 0x08     # up/down stepper
# PORT: graphics.h TEXTFIELD_INCREMENT
const TEXTFIELD_INCREMENT = 0x10   # stepper in `increment' mode
# PORT: graphics.h TEXTFIELD_DECREMENT
const TEXTFIELD_DECREMENT = 0x20   # stepper in `increment' mode
# PORT: graphics.h LABEL_INACTIVE
const LABEL_INACTIVE = 0x1         # str_label() flags
# PORT: graphics.h INACTIVE_ALPHA
const INACTIVE_ALPHA = 0.4         # opacity of an inactive item
# PORT: graphics.h FIELD_RADIUS
const FIELD_RADIUS = 4             # corners of entry fields, editors, ...
# PORT: graphics.h CHECKBOX_SELECTED
const CHECKBOX_SELECTED = 0x1      # item is selected
# PORT: graphics.h CHECKBOX_ACTIVE
const CHECKBOX_ACTIVE = 0x2        # item is active
# PORT: graphics.h CHECKBOX_MULTIPLE
const CHECKBOX_MULTIPLE = 0x4      # more than one may be selected
# PORT: graphics.h MBX_INFORM
const MBX_INFORM = 0x1             # infomational message
# PORT: graphics.h MBX_CONFIRM
const MBX_CONFIRM = 0x2            # confirm action
# PORT: graphics.h MBX_ERROR
const MBX_ERROR = 0x4              # error message
# PORT: graphics.h MBX_NOTHANDLED
const MBX_NOTHANDLED = 0x0         # not handled by virtual controller
# PORT: graphics.h MBX_OK
const MBX_OK = 0x1                 # user confirmed
# PORT: graphics.h MBX_CANCEL
const MBX_CANCEL = 0x2             # user canceled
# PORT: graphics.h BRIGHT
const BRIGHT = toInt(65535)
# PORT: graphics.h NoPixel
const NoPixel = 1 << 30

# PORT: graphics.h stretch
mutable struct stretch
    ideal::Int
    minimum::Int
    maximum::Int
    stretch::Int
    shrink::Int
    size::Int
end
stretch() = stretch(0, 0, 0, 0, 0, 0)
# PORT: graphics.h fpoint
mutable struct fpoint
    x::Float64
    y::Float64
end
# PORT: graphics.h iarea
mutable struct iarea
    x::Int
    y::Int
    w::Int
    h::Int
end
iarea() = iarea(0, 0, 0, 0)
# PORT: graphics.h isegment
mutable struct isegment
    x1::Int
    y1::Int
    x2::Int
    y2::Int
end
# PORT: graphics.h update_area
mutable struct update_area
    area::iarea                    # Concerned area
    clear::Int
    deleted::Int
    size::Int
    next::Union{Nothing, update_area}
end
# PORT: graphics.h colour_context
mutable struct colour_context
    foreground::PceAny
    background::PceAny
    lock::Int
end
# PORT: graphics.h xref
mutable struct xref
    object::PceAny                 # Object (Cursor, Font, ...)
    display::PceAny                # Display for which to get ref
    xref::WsRef                    # Window-system reference
    next::Union{Nothing, xref}     # Next entry of table
end
# PORT: graphics.h device_draw_context
mutable struct device_draw_context
    x::PceInt
    y::PceInt
    w::PceInt
    h::PceInt
end
# PORT: graphics.h fill_state
mutable struct fill_state
    x::Int
    y::Int
end
# PORT: graphics.h builtin_image_data
"XPM lines, the only kind of built-in image (C: XPM_DATA of a union)."
struct builtin_image_data
    xpm::Vector{String}
end
# PORT: graphics.h isPointerDevice
isPointerDevice(d)::Bool =
    d.kind == NAME_mouse || d.kind == NAME_pen || d.kind == NAME_touch
# PORT: graphics.h OverlapArea
OverlapArea(ax::Int, ay::Int, aw::Int, ah::Int, bx::Int, by::Int, bw::Int, bh::Int)::Bool =
    !(by > ay + ah || by + bh < ay || bx > ax + aw || bx + bw < ax)
# PORT: graphics.h CHANGING_GRAPHICAL
macro CHANGING_GRAPHICAL(gr, code)
    return quote
        local g = Graphical($(esc(gr)))
        local a = g.area
        local x, y, w, h, device = a.x, a.y, a.w, a.h, g.device
        $(esc(code))
        a = g.area
        if !(EQ(x, a.x) && EQ(y, a.y) && EQ(w, a.w) && EQ(h, a.h)) && EQ(device, g.device)
            changedAreaGraphical(g, x, y, w, h)
        end
    end
end

# PORT: graphics.h ABSTRACT_GRAPHICAL
@ABSTRACT struct ABSTRACT_GRAPHICAL
    ABSTRACT_VISUAL
    device::Device                 # device on which displayed
    area::Area                     # area (bounding box)
    displayed::BoolObj             # is graphical object displayed?
    pen::Num                       # pen thickness for this object
    texture::PceAny                # texture_name or stroke_style
    colour::PceAny                 # colour of the graphical
    opacity::Num                   # 0.0..1.0; 1.0 = opaque
    handles::Chain                 # handles connected to graphical
    connections::Chain             # Available connections
    name::Name                     # name to find it
    selected::BoolObj              # is graphical selected?
    inverted::BoolObj              # inverted image
    active::BoolObj                # (de)activated
    cursor::CursorObj              # cursor of the graphical
    layout_interface::LayoutInterface # Interface to layout manager
    request_compute::PceAny        # graphical needs recomputed
end

# PORT: graphics.h ABSTRACT_DEVICE
@ABSTRACT struct ABSTRACT_DEVICE
    ABSTRACT_GRAPHICAL
    level::PceInt                  # Level from root
    offset::Point                  # Origin offset
    clip_area::Area                # Visible subarea
    graphicals::Chain              # Displayed graphicals
    pointed::Chain                 # Graphicals on last event
    layout_manager::LayoutManager  # Manage graphicals layout
    format::Format                 # Row/Column formatting
    badFormat::BoolObj             # Formats needs to be recomputed
    badBoundingBox::BoolObj        # BoundingBox needs recomputed
    recompute::Chain               # Graphicals requesting recompute
end

# PORT: graphics.h ABSTRACT_FIGURE
@ABSTRACT struct ABSTRACT_FIGURE
    ABSTRACT_DEVICE
    status::Name                   # Which members are displayed?
    background::PceAny             # Pattern for background
    border::Num                    # border around graphicals
    radius::Num                    # radius of outline
    elevation::Elevation           # elevation of outline
    transform::Transform           # optional 2D affine on contents
    local_area::Area               # children bbox in local coords
    shadow::PceAny                 # Drop shadow (shadow*)
    clip_path::PceAny              # Clip contents to (path*)
    blend::Name                    # Blend mode for compositing
end

# PORT: graphics.h ABSTRACT_DIALOGITEM
@ABSTRACT struct ABSTRACT_DIALOGITEM
    ABSTRACT_GRAPHICAL
    label::PceAny                  # Label of the item
    label_font::FontObj            # Font used for the label
    label_width::PceInt            # Width of the label
    label_format::Name             # Alignment of label in box
    background::PceAny             # Colour for background
    status::Name                   # inactive, focus, preview, execute
    message::Code                  # Execution message
    popup::PopupObj                # Popup associated with item
    look::Name                     # Look and feel switch
    auto_align::BoolObj            # Item is automatically aligned
    reference::Point               # Reference point of item
    above::DialogItem              # Item above me
    below::DialogItem              # Item below me
    right::DialogItem              # Item right of me
    left::DialogItem               # Item left of me
    alignment::Name                # Align in the column?
    auto_label_align::BoolObj      # Automatically align label?
    auto_value_align::BoolObj      # Automatically align value?
    accelerator::Name              # Associated accelerator
    accelerator_fixed::BoolObj     # Not assigned automatically
end

# PORT: graphics.h ABSTRACT_JOINT
@ABSTRACT struct ABSTRACT_JOINT
    ABSTRACT_GRAPHICAL
    first_arrow::Graphical         # arrow on start point
    second_arrow::Graphical        # arrow on end point
end

# PORT: graphics.h ABSTRACT_LINE
@ABSTRACT struct ABSTRACT_LINE
    ABSTRACT_JOINT
    start_x::PceInt                # X-start point
    start_y::PceInt                # Y-start point
    end_x::PceInt                  # X-end point
    end_y::PceInt                  # Y-end point
end

# PORT: graphics.h graphical as Graphical
@NewClass struct Graphical
    ABSTRACT_GRAPHICAL
end

# PORT: graphics.h device as Device
@NewClass struct Device
    ABSTRACT_DEVICE
end

# PORT: graphics.h figure as Figure
@NewClass struct Figure
    ABSTRACT_FIGURE
end

# PORT: graphics.h ABSTRACT_DIALOG_GROUP
@ABSTRACT struct ABSTRACT_DIALOG_GROUP
    ABSTRACT_DEVICE
    label::PceAny                  # Displayed textual-label
    label_font::FontObj            # Font used for label
    label_format::Name             # Alignment of the label
    elevation::Elevation           # Elevation for the box
    radius::PceInt                 # corners rounding radius
    size::Size                     # Size of the drawing area
    gap::Size                      # Layout gap for items (dialog)
    border::Size                   # Border around graphicals
    auto_align::BoolObj            # Align in dialog window?
    alignment::Name                # Row alignment
end

# PORT: graphics.h dialog_group as DialogGroup
@NewClass struct DialogGroup
    ABSTRACT_DIALOG_GROUP
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: graphics.h tab as Tab
@NewClass struct Tab
    ABSTRACT_DIALOG_GROUP
    label_size::Size               # Size of the label-box
    label_offset::PceInt           # X-Offset of the label-box
    editable_label::BoolObj        # Label can be edited in place
    closable::BoolObj              # Label carries a close button
    icon::Image                    # Image left of the label text
    status::Name                   # {on_top, hidden}
    previous_top::Name             # Name of element on top before me
    label_limit::PceInt            # Widest the stack lets my label be
    shown_label::CharArray         # Label as shown if shortened
end

# PORT: graphics.h label_box as LabelBox
@NewClass struct LabelBox
    ABSTRACT_DIALOG_GROUP
    label_width::PceInt            # Width of box holding the label
    auto_label_align::BoolObj      # Automatically align label
    message::Code                  # associated message
    default_value::PceAny          # default
    modified::BoolObj              # item has been modified
    accelerator::Name              # Alt-key to focus my first item
    accelerator_fixed::BoolObj     # Not assigned automatically
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: graphics.h tab_stack as TabStack
@NewClass struct TabStack
    ABSTRACT_DEVICE
    hide_single_label::BoolObj     # Drop the label of a lone tab
    label_room::PceInt             # Width the labels must fit in
end

# PORT: graphics.h format as Format
@NewClass struct Format
    direction::Name                # horizontal, vertical
    width::PceInt                  # Width/Height
    columns::BoolObj               # W/H in columns (@on)/pixels (@off)
    column_sep::PceInt             # separation between columns
    row_sep::PceInt                # separation between rows
    adjustment::PceVector          # left/center/right vector for comlumn mode
end

# PORT: graphics.h tileobj as TileObj
@NewClass struct TileObj
    idealWidth::PceInt             # Desired width of the tile
    idealHeight::PceInt            # Idem for height
    horStretch::PceInt             # Horizontal stretchability
    horShrink::PceInt              # Horizontal shrinkability
    verStretch::PceInt             # Vertical stretchability
    verShrink::PceInt              # Vertical shrinkability
    canResize::BoolObj             # Can be resized by user?
    resized::Name                  # Sizes given by hand (see setTile())
    border::PceInt                 # Border between subtiles
    border_root::PceInt            # Border around the root tile
    fixed_border::PceInt           # Border between non-resizable tiles
    gap_colour::Colour             # Colour between the tiles
    border_colour::Colour          # Colour around the root tile
    orientation::Name              # none, horizontal, vertical
    members::Chain                 # subtiles
    super::TileObj                 # Super tile
    object::PceAny                 # Object managed
    manager::PceAny                # Frame/device managing the root
    area::Area                     # Current area of the tile
    enforced::BoolObj              # Enfore layout
end

# PORT: graphics.h tree as Tree
@NewClass struct Tree
    ABSTRACT_FIGURE
    root::Node                     # the real root root node
    displayRoot::Node              # node displayed as root
    auto_layout::BoolObj           # Enforce automatic layout?
    levelGap::PceInt               # distance parent/son
    neighbourGap::PceInt           # distance sons
    linkGap::PceInt                # distance link and graphical
    direction::Name                # NAME_horizonal/vertical/list
    link::Link                     # link  between son/parent
    parentHandle::Handle           # connection parent handle
    sonHandle::Handle              # connection son handle
    rootHandlers::Chain            # handlers for root node
    leafHandlers::Chain            # handlers for leaf nodes
    nodeHandlers::Chain            # handlers for other nodes
    collapsedHandlers::Chain       # handlers for collapsed nodes
end

# PORT: graphics.h connection as Connection
@NewClass struct Connection
    ABSTRACT_LINE
    link::Link                     # link description of connection
    from::Graphical                # `from' side graphical
    to::Graphical                  # `to' side graphical
    from_handle::Name              # Handle-name `from'
    to_handle::Name                # Handle-name `to'
    fixed_from::BoolObj            # From is fixed
    fixed_to::BoolObj              # To is fixed
end

# PORT: graphics.h link as Link
@NewClass struct Link
    line::Line                     # line to connect objects with
    from::Name                     # handle kind 'from'
    to::Name                       # handle kind 'to'
    connection_class::Class        # Class to create connection from
end

# PORT: graphics.h arc as ArcObj
@NewClass struct ArcObj
    ABSTRACT_JOINT
    position::Point                # Center of the arc
    size::Size                     # width and height
    start_angle::PceInt            # Start angle (Num, degrees)
    size_angle::PceInt             # Size angle (Num, degrees)
    close::Name                    # {none,chord,pie_slice}
    fill::Image                    # Filled with this pattern
end

# PORT: graphics.h circle as Circle
@NewClass struct Circle
    ABSTRACT_GRAPHICAL
    fill::Image                    # image to fill the circle
    shadow::PceAny                 # Drop shadow (shadow*)
end

# PORT: graphics.h ellipse as EllipseObj
@NewClass struct EllipseObj
    ABSTRACT_GRAPHICAL
    shadow::PceAny                 # Drop shadow (shadow*)
    fill::Image                    # fill pattern
end

# PORT: graphics.h bezier as Bezier
@NewClass struct Bezier
    ABSTRACT_JOINT
    start::Point
    var"end"::Point
    control1::Point                # Quadratic Bezier Curve
    control2::Point                # Cubic Bezier Curve
end

# PORT: graphics.h box as Box
@NewClass struct Box
    ABSTRACT_GRAPHICAL
    radius::PceInt                 # if displayed as a rounded box
    shadow::PceAny                 # Drop shadow (shadow*)
    fill::Image                    # fill box with this
    fill_offset::Point             # Offset for filling
end

# PORT: graphics.h arrow as Arrow
@NewClass struct Arrow
    ABSTRACT_GRAPHICAL
    tip::Point                     # tip of the arrow head
    reference::Point               # reference point for the arrow
    length::PceInt                 # length of the arrow head
    wing::PceInt                   # wing (width) of the arrow head
    fill::Image                    # bitmap used to fill the arrow head
    style::Name                    # open or closed arrow
    left::Point
    right::Point                   # together with tip make up the arrow head
end

# PORT: graphics.h textobj as TextObj
@NewClass struct TextObj
    ABSTRACT_GRAPHICAL
    string::CharArray              # the string itself
    font::FontObj                  # font
    format::Name                   # NAME_left, NAME_center, NAME_right
    margin::PceInt                 # Right margin (pixels)
    underline::BoolObj             # Underline the text?
    position::Point                # reference position of text
    caret::PceInt                  # current insertion/deletion point
    show_caret::PceAny             # show the caret (default OFF)
    background::PceAny             # Background of text
    border::PceInt                 # Border around actual text
    wrap::Name                     # Clip to width
    x_offset::PceInt               # Shift in X-direction (length > 0)
    x_caret::PceInt                # Caret X, relative to graphical
    y_caret::PceInt                # Caret Y, relative to graphical
    selection::PceInt              # Represented selection
    style::PceAny                  # Style (font, colour, ...) or NIL
end

# PORT: graphics.h joint as Joint
@NewClass struct Joint
    ABSTRACT_JOINT
end

# PORT: graphics.h line as Line
@NewClass struct Line
    ABSTRACT_LINE
end

# PORT: graphics.h curve_point as CurvePoint
@NewClass struct CurvePoint
    ABSTRACT_POINT
    control1::Point                # (first) control point
    control2::Point                # second control point or NIL
end

# PORT: graphics.h arc_point as ArcPoint
@NewClass struct ArcPoint
    ABSTRACT_POINT
    rx::Num                        # radii of the ellipse
    ry::Num
    rotation::Num                  # rotation of the x-axis (degrees)
    large::BoolObj                 # take the large arc
    sweep::BoolObj                 # draw in positive-angle direction
end

# PORT: graphics.h move_point as MovePoint
@NewClass struct MovePoint
    ABSTRACT_POINT
    closed::BoolObj                # close this sub-path (NIL: as path)
end

# PORT: graphics.h path as Path
@NewClass struct Path
    ABSTRACT_JOINT
    offset::Point                  # offset of the points
    kind::Name                     # poly_line, smooth_line
    radius::PceInt                 # Round corners of poly-line
    intervals::PceInt              # Number of iteration intervals
    points::Chain                  # Points of the poly-line
    fill::Image                    # Fill the path with this pattern
    mark::Image                    # Mark used for points
    closed::BoolObj                # Line from end back to start
    interpolation::Chain           # interpolated points
    fill_rule::Name                # winding or even_odd
    event_area::Name               # auto, painted, area, outline
end

# PORT: graphics.h dialog_item as DialogItem
@NewClass struct DialogItem
    ABSTRACT_DIALOGITEM
end

# PORT: graphics.h label as Label
@NewClass struct Label
    ABSTRACT_DIALOGITEM
    font::FontObj                  # Font of the text
    wrap::Name                     # How to handle long text
    length::PceInt                 # Length in characters
    width::PceInt                  # Width of field in pixels
    selection::PceAny              # Currently displayed value
    border::PceInt                 # additional space
    elevation::Elevation           # Elevation of the area
end

# PORT: graphics.h button as Button
@NewClass struct Button
    ABSTRACT_DIALOGITEM
    radius::PceInt                 # Rounding radius
    shadow::PceInt                 # shadow around button
    popup_image::Image             # Image to indicate popup
    default_button::BoolObj        # Button is the default button
    danger::BoolObj                # Button starts a destructive action
    show_focus_border::BoolObj     # Show wide border around focus
end

# PORT: graphics.h ABSTRACT_TEXTITEM
@ABSTRACT struct ABSTRACT_TEXTITEM
    ABSTRACT_DIALOGITEM
    selection::PceAny              # Current selection
    default_value::PceAny          # The default (initial) value
    placeholder::CharArray         # Placeholder string
    print_name::StringObj          # Print-name of selection
    type::PceType                  # Type of the value
    value_set::PceAny              # Set of possible values
    advance::Name                  # Clear value after return?
    length::PceInt                 # Length in x's
    value_font::FontObj            # Font for entry-field
    show_label::BoolObj            # Show the label
    value_text::TextObj            # Displayed text value
    editable::BoolObj              # TextItem is editable
    value_width::PceInt            # Width of value-field in pixels
    hor_stretch::PceInt            # Horizontal stretchability
    style::Name                    # normal, combo_box
    clear_image::Image             # Optional clear-field image
    icon::Image                    # Clickable image right of the field
    icon_message::Code             # Executed when <-icon is clicked
end

# PORT: graphics.h textitem as TextItem
@NewClass struct TextItem
    ABSTRACT_TEXTITEM
end

# PORT: graphics.h slider as Slider
@NewClass struct Slider
    ABSTRACT_DIALOGITEM
    selection::PceAny              # Current value (selection)
    default_value::PceAny          # Default valur (or function)
    displayed_value::PceAny        # Currently displayed value
    value_font::FontObj            # Font of the value
    show_label::BoolObj            # Display the label
    show_value::BoolObj            # Display the value numerical
    format::Name                   # format for the value
    low::PceAny
    high::PceAny                   # Low and high values
    width::PceInt                  # Width in pixels
    drag::BoolObj                  # Dragging gives messages
    step::PceAny                   # Step of the cursor keys
    page_step::PceAny              # Step of Page-Up/Down
end

# PORT: graphics.h bool_item as BoolItem
@NewClass struct BoolItem
    ABSTRACT_DIALOGITEM
    selection::BoolObj             # Current value (selection)
    default_value::PceAny          # Default value (or function)
    displayed_value::BoolObj       # Currently displayed value
    show_label::BoolObj            # Display the label
    switch_size::Size              # Size of the track
    on_colour::Colour              # Track colour if @on
    off_colour::Colour             # Track colour if @off
    knob_colour::Colour            # Colour of the knob
    knob_position::PceInt          # 0..100: position of the knob
    timer::PceTimer                # Animates the knob
end

# PORT: graphics.h ABSTRACT_MENU
@ABSTRACT struct ABSTRACT_MENU
    ABSTRACT_DIALOGITEM
    selection::PceAny              # Current selection
    members::Chain                 # Chain of menu-items
    default_value::PceAny          # Function or default value
    kind::Name                     # Kind of menu
    preview::MenuItem              # Item in preview state
    focus_item::MenuItem           # Item with the keyboard focus
    preview_feedback::Name         # Feedback given for this
    feedback::Name                 # Visual feedback
    multiple_selection::BoolObj    # radio-button?
    show_label::BoolObj            # Show label of menu?
    value_font::FontObj            # Font of the value
    value_width::PceInt            # Minimum width for a value
    max_value_width::PceInt        # Maximum width of a cycle or @nil
    layout::Name                   # Horizontal or vertical
    columns::PceInt                # Number of columns
    format::Name                   # {left,center,right}
    vertical_format::Name          # {top,center,bottom}
    gap::Size                      # Space between items
    border::PceInt                 # Space around item
    on_image::Image                # Image if selected == @on
    off_image::Image               # Image if selected == @off
    accelerator_font::FontObj      # Font for accelerators
    accelerator_colour::Colour     # Colour for accelerators
    margin::PceInt                 # Margin at the left/right
    left_offset::PceInt            # Space box and item-image
    right_offset::PceInt           # Same at right side
    item_offset::Point             # Offset of first item
    item_size::Size                # Size of each item
    label_area::Area               # Area for the label
end

# PORT: graphics.h menu as Menu
@NewClass struct Menu
    ABSTRACT_MENU
end

# PORT: graphics.h popupobj as PopupObj
@NewClass struct PopupObj
    ABSTRACT_MENU
    context::PceAny                # Invoking context
    update_message::Code           # Message sent to allow for update
    pullright::PopupObj            # Currently shown pullright menu
    selected_item::PceAny          # What has been selected?
    button::Name                   # Invoking button
    default_item::Name             # Initial previewed item
    show_current::BoolObj          # Show current selection?
end

# PORT: graphics.h menu_bar as MenuBar
@NewClass struct MenuBar
    ABSTRACT_DIALOGITEM
    members::Chain                 # The popups
    format::Name                   # format of labels in their box
    current::PopupObj              # Currently visible popup
    button::Name                   # Button that activated me
    buttons::Chain                 # Chain of buttons
    gap::PceInt                    # distance between buttons
    radius::PceInt                 # radius for the buttons
end

# PORT: graphics.h pen as Pen
@NewClass struct Pen
    thickness::PceInt              # drawing pen thickness
    texture::Name                  # dash-pattern
    colour::PceAny                 # look
end

# PORT: graphics.h node as Node
@NewClass struct Node
    ABSTRACT_VISUAL
    image::Graphical               # image displayed as the node
    tree::Tree                     # tree in which node resides
    level::PceInt                  # distance from the root
    sons::Chain                    # chain of son nodes
    parents::Chain                 # chain of parent nodes
    collapsed::BoolObj             # greyed out and collapsed
    displayed::BoolObj             # Non-visible node
    sons_size::PceInt              # total height of sub-tree
    my_size::PceInt                # size of my graphical
    computed::Name                 # height has been computed
end

# PORT: graphics.h scrollbar as ScrollBar
@NewClass struct ScrollBar
    ABSTRACT_GRAPHICAL
    message::Code                  # Message executed
    object::Graphical              # Scrolling this graphical
    placement::Chain               # Relative placement
    distance::PceInt               # Distance to <-object
    status::Name                   # {inactive, active, running}
    orientation::Name              # {horizontal, vertical}
    view::PceInt                   # length of visual part of object
    start::PceInt                  # start of visual part of object
    length::PceInt                 # Total length of object
    bubble_start::PceInt           # Start of bubble in pixels
    bubble_length::PceInt          # Length of bubble in pixels
    look::Name                     # Look and feel
    drag::BoolObj                  # Issue dragging updates?
    amount::PceInt                 # Amount to scroll
    direction::Name                # Direction in which to scroll
    unit::Name                     # Unit to scroll
    offset::PceInt                 # offset of down from bubble-start
    auto_hide::BoolObj             # if @on, hide automatically
    hover::BoolObj                 # pointer is inside the bar
end

# PORT: graphics.h menu_item as MenuItem
@NewClass struct MenuItem
    ABSTRACT_VISUAL
    menu::Menu                     # Menu I'm part of
    value::PceAny                  # Value represented
    message::Code                  # Message send
    label::PceAny                  # Label of the item
    font::FontObj                  # Font of the label
    colour::Colour                 # Colour to use
    background::Colour             # Colour for the background
    selected::BoolObj              # Currently selected
    active::BoolObj                # Can be selected?
    condition::Code                # Determines <->active
    end_group::BoolObj             # Ends logical group of items
    popup::PopupObj                # Popup (sub-popups and menu-bars)
    accelerator::Name              # Shortcut shown, e.g. Ctrl-S
    mnemonic::Name                 # Underlined letter (Alt-<letter>)
    mnemonic_fixed::BoolObj        # Not assigned automatically
end

# PORT: graphics.h popup_gesture as PopupGesture
@NewClass struct PopupGesture
    ABSTRACT_GESTURE
    popup::PopupObj                # Popup shown
    current::PopupObj              # Currently visible popup
    context::PceAny                # Execution context parameter
    max_drag_distance::PceInt      # Cancel after dragging this far
end

# PORT: graphics.h ABSTRACT_MOVEGESTURE
@ABSTRACT struct ABSTRACT_MOVEGESTURE
    ABSTRACT_GESTURE
    offset::Point                  # Offset of down to graphical
end

# PORT: graphics.h move_gesture as MoveGesture
@NewClass struct MoveGesture
    ABSTRACT_MOVEGESTURE
end

# PORT: graphics.h move_outline_gesture as MoveOutlineGesture
@NewClass struct MoveOutlineGesture
    ABSTRACT_MOVEGESTURE
    outline::Box                   # Outline dragged
end

# PORT: graphics.h ABSTRACT_RESIZEGESTURE
@ABSTRACT struct ABSTRACT_RESIZEGESTURE
    ABSTRACT_GESTURE
    h_mode::Name                   # Horizontal resize mode
    v_mode::Name                   # Vertical resize mode
    min_size::Size                 # Minimum size
    max_size::Size                 # Maximum size
end

# PORT: graphics.h resize_gesture as ResizeGesture
@NewClass struct ResizeGesture
    ABSTRACT_RESIZEGESTURE
end

# PORT: graphics.h resize_outline_gesture as ResizeOutlineGesture
@NewClass struct ResizeOutlineGesture
    ABSTRACT_RESIZEGESTURE
    outline::Box                   # Outline dragged
    outline_gesture::ResizeGesture # Recoigniser of the outline
end

# PORT: graphics.h click_gesture as ClickGesture
@NewClass struct ClickGesture
    ABSTRACT_GESTURE
    multiclick::Name               # {single,double,tripple}
    down_position::Point           # Position of the ->down event
    execute_message::Code          # Message sent on up inside area
    preview_message::Code          # Message sent on down
    cancel_message::Code           # Message sent on up outside area
    execute_cursor::CursorObj      # Cursor while executing
    max_drag_distance::PceInt      # Cancel after dragging this far
end

# PORT: graphics.h connect_gesture as ConnectGesture
@NewClass struct ConnectGesture
    ABSTRACT_GESTURE
    device::Device                 # Device used for feedback
    line::Line                     # Line for feedback (cf. outline)
    mark::Image                    # Bitmap used to mark handles
    link::Link                     # Link to realise connection
    from_indicators::Chain         # Indicator bitmaps at from side
    to_indicators::Chain           # Indicator bitmaps at to side
    from_handle::Name              # Handle at from side
    to_handle::Name                # Handle at to side
    to::Graphical                  # Graphical at to side
end

# PORT: graphics.h edit_text_gesture as EditTextGesture
@NewClass struct EditTextGesture
    ABSTRACT_GESTURE
    selection_origin::PceInt       # Start of the selection
    max_drag_distance::PceInt      # Max distance for dragging
    activate::BoolObj              # @on: focus on ->terminate
end

# PORT: graphics.h key_binding as KeyBinding
@NewClass struct KeyBinding
    ABSTRACT_RECOGNISER
    name::Name                     # Global name of this table
    bindings::Sheet                # Key-name --> function
    defaults::Chain                # Default tables to be used
    default_function::PceAny       # Function if not defined
    prefix::Name                   # Parsed prefix
    argument::PceInt               # Universal argument
    status::Name                   # {universal_argument}*
    saved_column::PceInt           # {next,previous}_line column
    condition::Code                # General condition for activation
end

# PORT: graphics.h list_browser as ListBrowser
@NewClass struct ListBrowser
    ABSTRACT_DEVICE
    dict::PceDict                  # dict in which items reside
    text_image::TextImage          # The text area
    scroll_bar::ScrollBar          # The scrollbar
    label_text::MarkupText         # Markup text to display the label
    status::Name                   # active/inactive
    key_binding::KeyBinding        # Keybinding table
    selection::PceAny              # DictItem (Chain) of selected
    selection_style::Style         # Style object for selection
    multiple_selection::BoolObj    # Multiple selections (def: OFF)
    select_message::Code           # Message on left button click
    open_message::Code             # Message on left-double click
    cancel_message::Code           # Send on drag with `up' outside
    popup::PopupObj                # Associated popup
    font::FontObj                  # Font for text
    styles::Sheet                  # Name --> style mapping
    drop_unrenderable::BoolObj     # Drop items the style cannot show
    focus_border::BoolObj          # Field look: rounded, focus border
    icon_gap::PceInt               # Space between icon and label
    size::Size                     # Size in characters
    start::PceInt                  # Index of first item shown
    search_origin::PceInt          # Origin of incremental search
    search_hit::PceInt             # Current item found
    search_string::StringObj       # Incremental search string
    caret::PceInt                  # Index of `caret' item
    selection_origin::PceInt       # Origin of select-range
    start_cell::Cell               # Cell corresponding to <-start
    selection_depth::Int           # Nesting of selection changes
    # C packs this `int` into the word of selection_depth; the variable table counts a word for each, as here
    selection_dirty::Int           # Selection changed in this nesting
    selection_before::PceAny       # Selection when the nesting started
end

# PORT: graphics.h ABSTRACT_WINDOW
@ABSTRACT struct ABSTRACT_WINDOW
    ABSTRACT_DEVICE
    scale::PceInt                  # Scaling
    frame::FrameObj                # Frame we are member of
    decoration::PceWindow          # Window holding decorations
    subwindows::Chain              # Displayed sub windows
    parent::PceWindow              # Window I'm a subwindow of
    bounding_box::Area             # Union of graphicals
    tile::TileObj                  # Area managing tile
    resize_message::Code           # Message send after a resize
    displayed_cursor::CursorObj    # Currently displayed cursor
    input_focus::BoolObj           # Window has the input focus
    keyboard_focus::Graphical      # Graphical in focus of keyboard
    focus::Graphical               # Graphical in focus
    focus_recogniser::Recogniser   # Recorniser in focus
    focus_cursor::CursorObj        # Cursor during focus
    focus_button::Name             # Button that initiated focus
    focus_event::EventObj          # Event that grabbed the focus
    scroll_offset::Point           # Amount scrolled
    fixed_graphicals::Chain        # Graphicals that do not scroll
    popup::PopupObj                # Associated popup
    current_event::EventObj        # Currently processed event
    sensitive::BoolObj             # Sensitive to events
    restrict_scroll::BoolObj       # Clamp scroll to <-bounding_box
    subpixel_events::BoolObj       # Event positions keep fractions
    smooth_scroll::BoolObj         # Wheel events for every step
    background::PceAny             # Background colour of the window
    has_pointer::BoolObj           # We own the pointer
    selection_feedback::PceAny     # Feedback for selection
    changes_data::Union{Nothing, update_area} # Recorded changes
    ws_ref::WsRef                  # Window system reference
end

# PORT: graphics.h ABSTRACT_IMAGE
@ABSTRACT struct ABSTRACT_IMAGE
    ABSTRACT_VISUAL
    name::Name                     # Name of the image
    kind::Name                     # {pixmap,bitmap}
    file::SourceSink               # Resolved file
    access::Name                   # {read,both}
    size::Size                     # Size of the image
    bitmap::BitmapObj              # Bitmap for read-write's
    hot_spot::Point                # Indication of hot-spot
    ws_ref::WsRef                  # Window system reference
    bits::Union{Nothing, builtin_image_data} # Data for built-in images
end

# PORT: graphics.h image as Image
@NewClass struct Image
    ABSTRACT_IMAGE
end

# PORT: graphics.h pixmapobj as PixmapObj
@NewClass struct PixmapObj
    ABSTRACT_IMAGE
end

# PORT: graphics.h bitmapobj as BitmapObj
@NewClass struct BitmapObj
    ABSTRACT_GRAPHICAL
    image::Image                   # Image of the bitmap
    animation::Animation           # Animation shown or @nil
    frame::PceInt                  # Index of the frame shown
    timer::PceTimer                # Plays the animation
    loops::PceInt                  # Times the animation was played
end

# PORT: graphics.h cursorobj as CursorObj
@NewClass struct CursorObj
    name::Name                     # Name of the cursor
    image::PceAny                  # User image or animation
    hot_spot::Point                # User-defined hot_spot
    kind::Name                     # standard, x11, image, animation
    summary::CharArray             # Description
    ws_ref::WsRef                  # Window system reference
end

# PORT: graphics.h ABSTRACT_COLOUR
@ABSTRACT struct ABSTRACT_COLOUR
    name::Name                     # Name of the colour (red, ...)
    kind::Name                     # `named', `rgb' or `theme'
    rgba::PceInt                   # 32-bit encoded RGBA
end

# PORT: graphics.h colour as Colour
@NewClass struct Colour
    ABSTRACT_COLOUR
end

# PORT: graphics.h theme_colour as ThemeColour
@NewClass struct ThemeColour
    ABSTRACT_COLOUR
    derived_from::PceAny           # Name or colour it is derived from
    summary::StringObj             # Description of its role
end

# PORT: graphics.h gradient as Gradient
@NewClass struct Gradient
    kind::Name                     # `linear' or `radial'
    p0::Point                      # Start point (linear) / start-circle center (radial)
    p1::Point                      # End   point (linear) / end-circle   center (radial)
    r0::Num                        # Num*, radial start-circle radius
    r1::Num                        # Num*, radial end-circle radius
    stops::Chain                   # Chain of tuple(fraction, colour)
    extend::Name                   # none, pad, repeat, reflect
    units::Name                    # user or bounding_box
end

# PORT: graphics.h canvas as Canvas
@NewClass struct Canvas
    ABSTRACT_GRAPHICAL
    ws_ref::WsRef                  # Recording and drawing state
end

# PORT: graphics.h markup_text as MarkupText
@NewClass struct MarkupText
    ABSTRACT_GRAPHICAL
    markup::CharArray              # Pango markup
    font::FontObj                  # Font for unmarked text
    width::PceInt                  # Wrap width or NIL
    alignment::Name                # left, center, right
    justify::BoolObj               # Justify wrapped lines
    ellipsize::Name                # none, start, middle, end
    line_spacing::Num              # Factor; 0: font's
end

# PORT: graphics.h stroke_style as StrokeStyle
@NewClass struct StrokeStyle
    cap::Name                      # butt, round, square
    join::Name                     # miter, round, bevel
    miter_limit::Num               # Bevel longer miters
    dash::PceAny                   # texture_name, vector or NIL
    dash_offset::Num               # Start offset into the dashes
    paint::PceAny                  # colour, gradient or NIL
end

# PORT: graphics.h shadow as Shadow
@NewClass struct Shadow
    x_offset::PceInt               # Horizontal offset
    y_offset::PceInt               # Vertical offset
    blur::PceInt                   # Width of the blurred edge
    colour::Colour                 # Colour (with alpha)
    spread::PceInt                 # Growth of the shape
end

# PORT: graphics.h elevation as Elevation
@NewClass struct Elevation
    name::PceAny                   # logical name (type "name|int*")
    height::PceInt                 # Height of the top
    colour::PceAny                 # Colour of the top
    background::PceAny             # Colour when down
    relief::PceAny                 # Relief colour
    shadow::PceAny                 # Shadow colour
    kind::Name                     # How elevation is painted
end

# PORT: graphics.h ABSTRACT_FONT
@ABSTRACT struct ABSTRACT_FONT
    family::Name                   # Font family
    style::Name                    # Style
    weight::PceAny                 # Weight
    points::Num                    # Point size
    ascent::Num                    # Height above baseline
    descent::Num                   # Depth below baseline
    ex::Num                        # Height of an x in this font
    avg_char_width::Num            # Average char width
    fixed_width::BoolObj           # Is this a fixed width font?
    ws_ref::WsRef                  # Window system reference
end

# PORT: graphics.h fontobj as FontObj
@NewClass struct FontObj
    ABSTRACT_FONT
end

# PORT: graphics.h theme_font as ThemeFont
@NewClass struct ThemeFont
    ABSTRACT_FONT
    name::Name                     # Alias, e.g., `normal'
    derived_from::FontObj          # Font it stands for
    summary::StringObj             # Description of its role
end

# PORT: graphics.h displayobj as DisplayObj
@NewClass struct DisplayObj
    ABSTRACT_VISUAL
    name::Name                     # Human name of the display
    number::PceInt                 # Number of <-geometry
    primary::BoolObj               # Display is the primary display
    area::Area                     # Area occupied by this display
    work_area::Area                # Area for applications
    removed::BoolObj               # Display is being removed
    frames::Chain                  # Created frames on this display
    inspect_handlers::Chain        # Event-handlers for inspector
    foreground::Colour             # Window default foreground
    background::Colour             # Window default background
    display_manager::DisplayManager # Global display manager
    busy_locks::PceInt             # Lock count of ->busy_cursor
    bell_sound::Sound              # Sound of the last ->bell
    ws_ref::WsRef                  # Window System Reference
end

# PORT: graphics.h display_manager as DisplayManager
@NewClass struct DisplayManager
    ABSTRACT_VISUAL
    members::Chain                 # Available displays
    test_queue::BoolObj            # Test queue during redraw
    focus_message::Code
    system_colours_message::Code
    inspect_handlers::Chain        # Shared by all displays
    audio_output::BoolObj          # [bool]: a device to play sound on
end

# PORT: graphics.h application as Application
@NewClass struct Application
    ABSTRACT_VISUAL
    name::Name                     # name of the application
    leader::FrameObj               # Leader of the app
    members::Chain                 # its member frames
    kind::Name                     # {user,service}
    modal::Chain                   # Stack of modal frames
end

# PORT: graphics.h frameobj as FrameObj
@NewClass struct FrameObj
    ABSTRACT_VISUAL
    name::Name                     # Name of the frame
    label::Name                    # Label of the frame
    application::Application       # Application it belongs too
    display::DisplayObj            # Display it is displayed on
    area::Area                     # Area of the frame
    geometry::Name                 # X11-style geometry spec
    placed::BoolObj                # User tried to fix placement
    members::Chain                 # Windows displayed
    kind::Name                     # Kind of frame
    transient_for::FrameObj        # Sub frame of who?
    transients::Chain              # Sub frames
    modal::Name                    # Modal operation
    return_value::PceAny           # ->return saved value
    input_focus::BoolObj           # @on: focus for keyboard events
    sensitive::BoolObj             # @on: accept user input
    status::Name                   # {unmapped,iconic,open}
    can_delete::BoolObj            # User can delete the frame
    can_resize::BoolObj            # User can resize the frame
    confirm_done::BoolObj          # User must confirm delete
    keep_alive::BoolObj            # Application must not end
    fitting::BoolObj               # We are running ->fit
    wm_protocols::Sheet            # WM protocols understood
    ws_ref::WsRef                  # Window-System reference
end

# PORT: graphics.h sound as Sound
@NewClass struct Sound
    file::FileObj                  # File it was loaded from
    frequency::PceInt              # Samples per second
    channels::PceInt               # 1: mono, 2: stereo, ...
    duration::PceInt               # Length in seconds
    message::Code                  # Executed when a play finished
    ws_ref::WsRef                  # The samples
end

# PORT: graphics.h tray_icon as TrayIcon
@NewClass struct TrayIcon
    image::Image                   # Icon shown in the tray
    tooltip::CharArray             # Tooltip or @nil
    popup::PopupObj                # Menu or @nil
    ws_ref::WsRef                  # SDL_Tray and its entries
end

# PORT: graphics.h animation as Animation
@NewClass struct Animation
    file::SourceSink               # Loaded from
    frames::PceVector              # Images of the frames
    delays::PceVector              # Milliseconds per frame
    loop_count::PceInt             # Times to play; 0: forever
    size::Size                     # Size of the frames
    title::CharArray               # Metadata
    author::CharArray
    description::CharArray
    copyright::CharArray
    recording::PceAny              # Frame or window recorded
    timer::PceTimer                # Records frames
end

# PORT: graphics.h camera as Camera
@NewClass struct Camera
    name::Name                     # Name of the device or @nil
    image::Image                   # The last frame
    status::Name                   # closed, waiting, open, denied
    message::Code                  # Executed for each frame
    status_message::Code           # Executed if <-status changes
    texture::SdlTexture            # Receives frames instead of image
    writer::VideoWriter            # Also gets the frames
    ws_ref::WsRef                  # SDL_Camera
end

# PORT: graphics.h video as Video
@NewClass struct Video
    ABSTRACT_SOURCE_SINK
    source::PceAny                 # File or URL, @nil: written to
    texture::SdlTexture            # Shows the current frame
    status::Name                   # closed, paused, playing, finished
    loop::BoolObj                  # Start again at the end
    message::Code                  # Executed at the end
    audio::BoolObj                 # Play the audio
    volume::Num                    # Gain of the audio
    status_message::Code           # Executed if <-status changes
    options::Sheet                 # Options for opening, or @nil
    ws::WsRef                      # Reader and frame queue
end

# PORT: graphics.h video_writer as VideoWriter
@NewClass struct VideoWriter
    target::PceAny                 # File, URL or code
    size::Size                     # Size of the frames
    frame_rate::Num                # Frames per second
    codec::Name                    # Encoder or @nil
    quality::PceInt                # 0..100 or @nil
    frames::PceInt                 # Frames appended
    audio_frequency::PceInt        # Samples/second or @nil
    audio_channels::PceInt         # Channels or @nil
    audio_codec::Name              # Audio encoder or @nil
    status::Name                   # new, open, closed
    format::Name                   # Container or @nil
    live::BoolObj                  # Drop frames rather than wait
    bitrate::PceInt                # Bits/second or @nil
    dropped::PceInt                # Frames dropped (live)
    recording::PceAny              # Frame or window recorded
    timer::PceTimer                # Records frames
    record_start::Num              # Time at frame 0 when recording
    ws::WsRef                      # Encoder and frame queue
end

# PORT: graphics.h sdl_texture as SdlTexture
@NewClass struct SdlTexture
    hot_spot::Point                # Origin for placing it, or @nil
    surface::WsRef                 # Pixels in their own format
end

# PORT: graphics.h sdl_mesh as SdlMesh
@NewClass struct SdlMesh
    layers::Chain                  # sdl_layer objects showing it
    data::WsRef                    # Vertices and indices
end

# PORT: graphics.h sdl_canvas as SdlCanvas
@NewClass struct SdlCanvas
    size::Size                     # Size in pixels
    layers::Chain                  # sdl_layer objects, bottom first
    background::PceAny             # Colour or @nil
    clear::BoolObj                 # Clear before drawing the layers
    generation::Int                # Incremented on each change
end

# PORT: graphics.h sdl_layer as SdlLayer
@NewClass struct SdlLayer
    texture::PceAny                # sdl_texture, sdl_canvas or @nil
    source::Area                   # Part of the texture or @nil
    area::Area                     # Where in the window or @nil
    scale::Name                    # stretch, fit, fill, none, tile
    alpha::PceAny                  # Opacity (0.0..1.0)
    angle::PceAny                  # Clockwise rotation in degrees
    flip::Name                     # none, horizontal, vertical, both
    transform::Transform           # Final mapping or @nil
    blend::Name                    # blend, add, mod, mul, none
    tint::Colour                   # Multiply colours by this or @nil
    scale_mode::Name               # linear, nearest, pixelart
    offset::Point                  # Shift of the tiles or @nil
    slices::Area                   # Centre part for 9-grid or @nil
    mesh::SdlMesh                  # Triangles to draw or @nil
    displayed::BoolObj             # Visible?
    device::PceAny                 # sdl_window, sdl_canvas or @nil
end

# PORT: graphics.h audio_recorder as AudioRecorder
@NewClass struct AudioRecorder
    sound::Sound                   # Recorded sound
    level_message::Code            # Executed with the input level
    recording::BoolObj             # Currently recording
    sink::PceAny                   # Where the samples go, or @nil
    ws_ref::WsRef                  # Recording stream
end

# PORT: graphics.h audio_stream as AudioStream
@NewClass struct AudioStream
    ABSTRACT_SOURCE_SINK
    format::Name                   # Sample format or `encoded`
    frequency::PceInt              # Samples per second
    channels::PceInt               # 1: mono, 2: stereo, ...
    volume::PceAny                 # Gain (0.0..1.0)
    low_water::PceAny              # Seconds
    low_water_message::Code        # Executed if less is queued
    message::Code                  # Executed when all is played
    playing::BoolObj               # ->play was called
    ws_ref::WsRef                  # Device stream, decoder
end

# PORT: graphics.h PointerState
"C's `struct pointer_state *`: the struct itself is declared in evt/event.jl."
abstract type PointerState end

# PORT: graphics.h ABSTRACT_INPUT_DEVICE
@ABSTRACT struct ABSTRACT_INPUT_DEVICE
    kind::Name                     # mouse, pen, touch, ...
    id::PceInt                     # Window system id
    name::Name                     # Human readable name
    pointer::Union{Nothing, PointerState} # State for events (event.c)
end

# PORT: graphics.h input_device as InputDevice
@NewClass struct InputDevice
    ABSTRACT_INPUT_DEVICE
end

# PORT: graphics.h keyboard as Keyboard
@NewClass struct Keyboard
    ABSTRACT_INPUT_DEVICE
end

# PORT: graphics.h gamepad as Gamepad
@NewClass struct Gamepad
    ABSTRACT_INPUT_DEVICE
    ws_ref::WsRef                  # SDL_Gamepad, NULL if removed
end

# PORT: graphics.h event_detail as EventDetail
@NewClass struct EventDetail
end

# PORT: graphics.h pen_state as PenState
@NewClass struct PenState
    pressure::PceInt               # 0..1
    xtilt::PceInt                  # -90..90 degrees
    ytilt::PceInt                  # -90..90 degrees
    hover_distance::PceInt         # 0..1
    barrel_rotation::PceInt        # -180..180 degrees
    slider::PceInt                 # 0..1
    tangential_pressure::PceInt    # 0..1
    eraser::BoolObj                # Eraser end is used
    barrel_buttons::PceInt         # Mask of pressed barrel buttons
end

# PORT: graphics.h touch_point as TouchPoint
@NewClass struct TouchPoint
    finger::PceInt                 # Finger id
    pressure::PceInt               # 0..1
    dx::PceInt                     # Motion in pixels
    dy::PceInt
end

# PORT: graphics.h pinch_data as PinchData
@NewClass struct PinchData
    scale::PceInt                  # Change since last update
end

# PORT: graphics.h gamepad_input as GamepadInput
@NewClass struct GamepadInput
    control::Name                  # Button or axis
    value::PceInt                  # 0/1 (button), -1..1 (axis)
end

# PORT: graphics.h wheel_data as WheelData
@NewClass struct WheelData
    dx::PceInt                     # Horizontal scroll (notches)
    dy::PceInt                     # Vertical scroll (notches)
    flipped::BoolObj               # Natural scrolling
end

# PORT: graphics.h key_data as KeyData
@NewClass struct KeyData
    key::Name                      # event<-key of the key-down
    repeat::BoolObj                # Auto-repeated key-down
end

# PORT: graphics.h drop_data as DropData
@NewClass struct DropData
    path::Name                     # Dropped file
    text::StringObj                # Dropped text
    source::Name                   # Application that dropped
end

# PORT: graphics.h eventobj as EventObj
@NewClass struct EventObj
    frame::PceAny                  # Original frame
    window::PceAny                 # Targeted window
    receiver::PceAny               # Receiver of the event
    id::PceAny                     # Event identifier
    buttons::PceInt                # Bit mask of button positions
    x::PceInt                      # X coordinate relative to window
    y::PceInt                      # Y coordinate relative to window
    rotation::PceInt               # Wheel rotation (degrees) or NIL
    device::InputDevice            # Device that generated the event
    detail::PceAny                 # event_detail* with device data
    position::Point                # Computed Position
    time::UInt                     # Time of event in milliseconds
end

# PORT: graphics.h event_nodeobj as EventNodeObj
@NewClass struct EventNodeObj
    value::Name                    # value of the event_node
    parent::EventNodeObj           # Super event_node
    sons::Chain                    # Sub event_nodes
    summary::StringObj             # What the event type means
end

# PORT: graphics.h event_treeobj as EventTreeObj
@NewClass struct EventTreeObj
    root::EventNodeObj             # Root of the event_tree
    table::HashTable               # Value -> EventNodeObj
end

# PORT: graphics.h windowobj as PceWindow
@NewClass struct PceWindow
    ABSTRACT_WINDOW
end

# PORT: graphics.h window_decorator as WindowDecorator
@NewClass struct WindowDecorator
    ABSTRACT_WINDOW
    window::PceWindow              # Client (decorated) window
    horizontal_scrollbar::ScrollBar # Horizontal scrollbar
    vertical_scrollbar::ScrollBar  # Vertical scrollbar
    label_text::MarkupText         # Markup text to display label
end

# PORT: graphics.h picture as PictureObj
@NewClass struct PictureObj
    ABSTRACT_WINDOW
end

# PORT: graphics.h tile_adjuster as TileAdjuster
@NewClass struct TileAdjuster
    ABSTRACT_WINDOW
    client::TileObj                # Tile I adjust
    orientation::Name              # Direction of resize
    down_offset::PceInt            # Offset when processing
end

# PORT: graphics.h dialog as Dialog
@NewClass struct Dialog
    ABSTRACT_WINDOW
    gap::Size                      # X-Y gap between items
    border::Size                   # border around objects
    size_given::Name               # Size given by user: no recompute
end

# PORT: graphics.h sdl_window as SdlWindow
@NewClass struct SdlWindow
    ABSTRACT_WINDOW
    layers::Chain                  # sdl_layer objects, bottom first
end

# PORT: graphics.h view as View
@NewClass struct View
    ABSTRACT_WINDOW
    editor::Editor                 # Editor implementing view
end

# PORT: graphics.h browser as Browser
@NewClass struct Browser
    ABSTRACT_WINDOW
    list_browser::ListBrowser      # ListBrowser implementing browser
end

# PORT: graphics.h timer as PceTimer
@NewClass struct PceTimer
    interval::Num                  # interval as a float
    message::Code                  # message when timer fires
    status::Name                   # {idle,interval,once}
    service::BoolObj               # Operating in service mode?
    times::PceInt                  # Times left to fire; NIL: no limit
    sdl_timer::PceInt              # The SDL timer reference
end
