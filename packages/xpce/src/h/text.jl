# UPSTREAM: swipl-devel packages/xpce/src/h/text.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: text.h TXT_X_MARGIN
const TXT_X_MARGIN = 5             # Margin between text and box of textimage
# PORT: text.h TXT_Y_MARGIN
const TXT_Y_MARGIN = 2
# PORT: text.h TXT_HIGHLIGHTED
const TXT_HIGHLIGHTED = 0x1        # highlighted character (inverse video)
# PORT: text.h TXT_GREYED
const TXT_GREYED = 0x2             # greyed character
# PORT: text.h TXT_BOLDEN
const TXT_BOLDEN = 0x4             # bold character
# PORT: text.h TXT_HIDDEN
const TXT_HIDDEN = 0x8             # invisible fragment
# PORT: text.h TXT_ITALIC
const TXT_ITALIC = 0x10            # slanted character
# PORT: text.h FRAG_INCLUDES_START
const FRAG_INCLUDES_START = 0x1    # <-start is included
# PORT: text.h FRAG_INCLUDES_END
const FRAG_INCLUDES_END = 0x2      # <-end is included
# PORT: text.h EOB
const EOB = -1                     # end-of-buffer
# PORT: text.h TEXT_SCAN_FOR
const TEXT_SCAN_FOR = 0
# PORT: text.h TEXT_SKIP_OVER
const TEXT_SKIP_OVER = 1
# PORT: text.h CHAR_ASCII
const CHAR_ASCII = 0               # ASCII character
# PORT: text.h CHAR_GRAPHICAL
const CHAR_GRAPHICAL = 1           # graphical object
# PORT: text.h CHAR_IMAGE
const CHAR_IMAGE = 2               # image object

# PORT: text.h TXT_FRAGMENT_START
const TXT_FRAGMENT_START = 0
# PORT: text.h TXT_FRAGMENT_END
const TXT_FRAGMENT_END = 1
# PORT: text.h TXT_FRAGMENT_CHAR
const TXT_FRAGMENT_CHAR = 2
# PORT: text.h lsp_pos
mutable struct lsp_pos
    line::Int
    pos::Int
end
# PORT: text.h SeekFunction
"C: `void f(Any, long)`."
struct SeekFunction <: AlienWord
    f::Function
end
# PORT: text.h ScanFunction
"C: `long f(Any, long, int, int, int, int *)`; the last argument is a `Ref{Int}`."
struct ScanFunction <: AlienWord
    f::Function
end
# PORT: text.h FetchFunction
"C: `long f(Any, TextChar)`."
struct FetchFunction <: AlienWord
    f::Function
end
# PORT: text.h MarginFunction
"C: `void f(Any, int *, int *)`, both `Ref{Int}`."
struct MarginFunction <: AlienWord
    f::Function
end
# PORT: text.h RewindFunction
"C: `void f(Any)`."
struct RewindFunction <: AlienWord
    f::Function
end
# the get-methods <-_seek_function, <-_scan_function, ... answer such a pointer as an `Any`, and C casts it back
for F in (:SeekFunction, :ScanFunction, :FetchFunction, :MarginFunction, :RewindFunction)
    @eval begin
        Base.convert(::Type{PceAny}, p::$F) = pointer_record(p)
        $F(o::instance)::$F = o.slots[1]::$F
        Base.convert(::Type{$F}, o::instance) = $F(o)
    end
end
# PORT: text.h text_char
mutable struct text_char
    value::Union{Int, Graphical, Image}   # by `type`: CHAR_ASCII, CHAR_GRAPHICAL, CHAR_IMAGE
    font::Union{Nothing, FontObj}  # Font of this character
    colour::Union{Nothing, Colour} # Colour of this character
    background::PceAny             # Background for the characters
    underline::PceAny              # Underline style (bool|colour*)
    index::Int                     # Index in line (relative)
    x::Float32                     # X-position in line (pixels)
    vcol::Int                      # Visual column (0-based); 0 for combiners
    gap::Int                       # Pixels of space after an image
    attributes::UInt8              # Its attributes
    type::Int
end
text_char() =
    text_char(0, nothing, nothing, nothing, nothing, 0, 0.0f0, 0, 0, 0x00, CHAR_ASCII)
"C's struct assignment `*to = *from`."
function assignChar(to::text_char, from::text_char)::text_char
    for i in 1:fieldcount(text_char)
        setfield!(to, i, getfield(from, i))
    end
    return to
end
# PORT: text.h text_line
mutable struct text_line
    start::Int                     # Start index (relative)
    var"end"::Int                  # Last index (relative)
    y::Int                         # Y-position in pixels
    h::Int                         # Height in pixels
    w::Int                         # Width of displayed text
    base::Int                      # Baseline (relative to y)
    length::Int                    # Number of characters displayed
    allocated::Int                 # Size of chars array
    changed::Int                   # Line has been changed?
    ends_because::Int              # END_WRAP; END_EOF; END_NL
    chars::Vector{text_char}       # Character descriptions
end
text_line() = text_line(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, text_char[])
# PORT: text.h text_screen
mutable struct text_screen
    skip::Int                      # Skip this many screen lines
    length::Int                    # Number of lines displayed
    allocated::Int                 # Allocated entries of the array
    lines::Vector{text_line}       # The actual line structure
end

# PORT: text.h text_buffer as TextBuffer
@NewClass struct TextBuffer
    ABSTRACT_SOURCE_SINK
    first_fragment::Fragment       # first fragment
    last_fragment::Fragment        # last fragment
    editors::Chain                 # editors associated buffer
    modified::BoolObj              # has textbuffer been modified?
    undo_buffer_size::PceInt       # Size of the undo-buffer
    syntax::SyntaxTable            # Syntax description
    indent_tabs::BoolObj           # Indent with tabs?
    generation::PceInt             # Increments on each change
    lsp_changes::Chain             # Collect change events
    changed_start::Int             # start of changed region
    changed_end::Int               # end of changed region
    gap_start::Int                 # first location of the gap
    gap_end::Int                   # last location of the gap
    size::Int                      # # characters in buffer
    lines::Int                     # total number of lines
    allocated::Int                 # allocated size
    undo_buffer::Union{Nothing, undo_buffer} # Undo log
    buffer::PceString              # Actual buffer (with gap)
    lsp_line::Int                  # <-lsp_offset cache: line (SYNC: 11.1.0 xpce 691b348c4)
    lsp_sol::Int                   # <-lsp_offset cache: its start
end

# PORT: text.h fragment as Fragment
@NewClass struct Fragment
    textbuffer::TextBuffer         # text buffer fragment associated
    next::Fragment                 # next fragment
    prev::Fragment                 # previous fragment
    style::Name                    # style of fragment (via editor)
    start::Int                     # start of fragment
    length::Int                    # length of fragment (> 0)
    attributes::Int                # FRAG_...
end

# PORT: text.h text_event
"C has a union of `fragment` and `character`, told apart by `type`. It stands here because Julia wants `Fragment` first."
mutable struct text_event
    type::Int
    fragment::Union{Nothing, Fragment}
    character::Int
end

# PORT: text.h style as Style
@NewClass struct Style
    font::FontObj                  # font of fragment
    colour::Colour                 # colour of fragment
    background::PceAny             # Background for drawing
    underline::PceAny              # Bool, texture name, or colour
    strikethrough::PceAny          # Bool, texture name, or colour
    icon::Image                    # margin marker
    left_margin::PceInt            # left margin in pixels
    right_margin::PceInt           # right margin in pixels
    attributes::Int                # style attributes
end

# PORT: text.h editor as Editor
@NewClass struct Editor
    ABSTRACT_DEVICE
    text_buffer::TextBuffer        # Buffer editor operates on
    text_image::TextImage          # The text area
    scroll_bar::ScrollBar          # The scrollbar
    margin::TextMargin             # The margin
    text_cursor::TextCursor        # The cursor
    label_text::MarkupText         # Markup text for the label
    font::FontObj                  # editors default font
    bold_font::FontObj             # editors default bold font
    size::Size                     # Size in characters
    caret::PceInt                  # position of the caret
    mark::PceInt                   # position of the marker
    mark_status::Name              # active,inactive,highlight
    mark_ring::PceVector           # ring of old marks
    tab_distance::PceInt           # distance between tabs
    selection_style::Style         # style for the <-selection
    nfd_style::Style               # Style for NFD grapheme clusters
    selected_fragment::Fragment    # Currently selected fragment
    selected_fragment_style::Style # style of selected_fragment
    styles::Sheet                  # Style-name --> Style-object
    bindings::KeyBinding           # Key bindings
    focus_function::Name           # Function in focus
    fill_mode::BoolObj             # Auto fill
    exact_case::BoolObj            # Search and replace do exact case
    kill_location::Name            # Processing kill sequences
    search_direction::Name         # direction of the search
    search_string::StringObj       # Target of search
    search_origin::PceInt          # Incremental search started here
    search_base::PceInt            # Currently searching from here
    search_wrapped::Name           # Whether search is wrapped
    search_wrapped_warned::BoolObj # ISearch hit end of buffer
    selection_unit::Name           # Selection unit (char, word, line)
    selection_origin::PceAny       # Original start of selection (C: Name, but it holds an Int)
    editable::BoolObj              # Text may be changed by user
    error_message::Code            # Forward error messages
    modified_message::Code         # Forward <->modified changed
    left_margin::PceInt            # Left margin indentation
    right_margin::PceInt           # Right margin
    indent_increment::PceInt       # Steps taken by region in/undent1
    auto_newline::BoolObj          # Auto newline on ->append
    file::SourceSink               # Name of file or NIL
    dabbrev_target::Name           # Base of the dabbrev expansion
    dabbrev_reject::Chain          # Hits rejected by dabbrev
    dabbrev_pos::PceInt            # Current search position
    dabbrev_origin::PceInt         # Start of dabbrev word
    dabbrev_mode::Name             # Current dabbrev mode
    dabbrev_candidates::Chain      # Dabbrev user candidates
    placeholder::CharArray         # Shown while I hold no text
    focus_border::BoolObj          # Field look: rounded, focus border
    internal_mark::Int             # Internally used mark
    fragment_cache::Union{Nothing, fragment_cache} # Cache to compute frament overlap
    isearch_cache::Union{Nothing, isearch_cache} # Cache for highlighting search hits
end

# PORT: text.h text_cursor as TextCursor
@NewClass struct TextCursor
    ABSTRACT_GRAPHICAL
    style::Name                    # Block, arrow, bitmap
    image::Image                   # If there is an image; this is it
    hot_spot::Point                # Hot spot of the bitmap image
end

# PORT: text.h text_margin as TextMargin
@NewClass struct TextMargin
    ABSTRACT_GRAPHICAL
    editor::Editor                 # Editor we are associated with
    gap::Size                      # X and Y distance between icons
    icon_size::Size                # Size for scaling icons
    background::PceAny             # background of the margin
    armed::Fragment                # Hovering (armed) fragment
end

# PORT: text.h text_change as TextChange
@NewClass struct TextChange
    start_line::PceInt             # 0-based start of change
    start_position::PceInt         # 0-based UTF-16 location of change
    end_line::PceInt               # Corresponding end
    end_position::PceInt
    length::PceInt                 # UTF-16 length of range
    replacement::StringObj         # Replacement text
end

# PORT: text.h text_image as TextImage
@NewClass struct TextImage
    ABSTRACT_GRAPHICAL
    text::PceAny                   # Text we are operation on
    background::PceAny             # Background of text
    start::PceInt                  # Start offset
    var"end"::PceInt               # First non-visible character
    wrap::Name                     # Wrap mode in effect
    tab_distance::PceInt           # Tab distance in pixels
    tab_stops::PceVector           # Vector of tab-stops (pixels)
    pointed::Graphical             # Graphical under the pointer
    eof_in_window::BoolObj         # EOF is in the window
    elevation::Elevation           # Box elevation
    w::Int                         # Used width in pixels
    h::Int                         # Used height in pixels
    change_start::Int              # Start of changes
    change_end::Int                # End of changes
    inserted::Int                  # Number of chars inserted/deleted
    seek::Union{Nothing, SeekFunction} # Seek to position
    scan::Union{Nothing, ScanFunction} # Scan for character type
    fetch::Union{Nothing, FetchFunction} # Function to fetch characters
    margin::Union{Nothing, MarginFunction} # Function to fetch margins
    rewind::Union{Nothing, RewindFunction} # Rewind (prepare) input
    map::Union{Nothing, text_screen} # Describes the text object
end

# PORT: text.h terminal_image as TerminalImage
@NewClass struct TerminalImage
    ABSTRACT_GRAPHICAL
    bindings::KeyBinding           # Key bindings
    font::FontObj                  # Basic font
    bold_font::FontObj             # Boldened font
    italic_font::FontObj           # Slanted font
    bold_italic_font::FontObj      # Boldened slanted font
    background::Colour             # Background colour
    selection_style::Style         # Style for selected text
    isearch_style::Style           # ... while searching for it
    isearch_other_style::Style     # ... and its other matches
    nfd_style::Style               # Style for NFD grapheme clusters
    link_style::Style              # Style for hyperlinks
    link_armed_style::Style        # Style for the hovered link
    fold_style::Style              # Style for the fold marker
    ansi_colours::PceVector        # The 16 ANSI colour codes
    armed_link::BoolObj            # Hovering over link
    armed_fold::BoolObj            # Hovering over a fold marker
    link_message::Code             # Handle a clicked link
    hover_message::Code            # Pointer moved on/off a link
    hover_link::Name               # Link last reported to it
    auto_links::Chain              # Patterns that make links
    scroll_bar::ScrollBar          # Associated scrollbar
    save_lines::PceInt             # # saved lines
    scroll_past_end::BoolObj       # Last line may scroll to the top
    scroll_on_output::BoolObj      # Output scrolls a scrolled back view
    syntax::SyntaxTable            # Word description
    focus_function::Name           # Function in focus
    search_string::StringObj       # Target of the search
    selection_string::StringObj    # Selection we highlight matches of
    search_direction::Name         # Direction of the search
    search_wrapped_warned::BoolObj # Search hit the end of the buffer
    exact_case::BoolObj            # Search is case sensitive
    search_word::BoolObj           # Search matches whole words
    working_directory::Name        # Directory the client reported
    host::Name                     # ... and the host it is on
    blocks::Chain                  # terminal_block objects, oldest first
    drag_scroll_timer::PceTimer    # Scrolls while dragging outside
    foreground_timer::PceTimer     # Looks again for a new program
    data::Union{Nothing, rlc_data} # The buffered data
end

# PORT: text.h terminal_block as TerminalBlock
@NewClass struct TerminalBlock
    terminal::TerminalImage        # Terminal it belongs to, or @nil
    id::PceInt                     # Handle that survives scrolling
    folded::BoolObj                # Its output is collapsed
    running::BoolObj               # `C' seen, no `D' yet
    anchors::Union{Nothing, rlc_anchors} # Where its marks landed
end
