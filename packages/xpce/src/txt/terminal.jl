# UPSTREAM: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/txt/rlcdata.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# A terminal emulator in xpce. A terminal is connected to a Prolog thread, the _client_. Typed characters are encoded as UTF-8
# and written to the client using rlc_send(): on Unix the master side of the pty, on Windows the input handle of the pseudo
# console. The client reads them as a normal terminal, so the line discipline (or the ConPTY) does the echoing and line editing.
#
# terminal.c is split by its line numbers. This file: rlcdata.h, all types, constants and macros of terminal.c, and its lines
# 1-1370. The others, included at the end of this file, are ORIGINAL files whose UPSTREAM-PARTS line names terminal.c.
#
# What every part keeps to:
# * A `uchar_t *` text is a `Vector{uchar_t}` that ends with a 0 as in C, so ucslen() and a scan up to the 0 are C's; `text+n`
#   is `@view text[n+1:end]`. `uchar_t *` that may be NULL: `Union{Nothing, Vector{uchar_t}}`.
# * Lines and cells are C's indices, from 0: `b->lines[i]` is `b.lines[i + 1]`, `tl->text[i]` is `tl.text[i + 1]`.
# * A line of the ring is one record that stays in its slot, since C points at slots: `b->lines[i] = b->lines[j]` is
#   `copy_text_line!(b.lines[i + 1], b.lines[j + 1])`, the assignment of the struct; the `text` and `links` move along as pointers.
# * A cell is a value: `tl->text[i].flags.link = 1` is `tl.text[i + 1] = with_flags(tl.text[i + 1]; link = true)`.
# * Memory is Julia's (CONVENTION.md, section 3): C's calls of rlc_malloc(), rlc_realloc() and rlc_free() are left out.
# * XPCE_TERM_TRACE is not defined, as in every build of upstream: xpce_term_trace_init() and the calls of tlog() are left out.
# * `int *` and `size_t *` results are `Ref{Int}`, as everywhere.

# ── rlcdata.h ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: rlcdata.h ANSI_MAX_ARGC
const ANSI_MAX_ARGC = 10               # Ansi-escape sequence argv
# PORT: rlcdata.h ANSI_MAX_LINK
const ANSI_MAX_LINK = 4096             # 4-K max URL length
# PORT: rlcdata.h OSC52_MAX
# SYNC 11.0.4: 1b6e91cae
const OSC52_MAX = 16 << 20             # max OSC 52 payload (base64)

# PORT: rlcdata.h text_flags
"""
Packed per-cell metadata, one 32-bit word, C's bit fields from the lowest bit on: `width` 2 (display width: 0 combining, 1 normal,
2 wide), `bold`, `underline`, `inverse`, `link` (inside a hyperlink), `strike` (SGR 9), `italic` (SGR 3), one bit each, `fg` and `bg`
12 each, indices into the palette of the buffer; `PAL_DEFAULT` says "the terminal's or style's default for this slot". The word is
`f.raw`; `text_flags(f; bold = true)` is `f` with one field changed.
"""
struct text_flags
    raw::UInt32
end
@inline function Base.getproperty(f::text_flags, s::Symbol)
    r = getfield(f, :raw)
    s === :raw && return r
    s === :width && return Int(r & 0x3)
    s === :bold && return r & 0x04 != 0
    s === :underline && return r & 0x08 != 0
    s === :inverse && return r & 0x10 != 0
    s === :link && return r & 0x20 != 0
    s === :strike && return r & 0x40 != 0
    s === :italic && return r & 0x80 != 0
    s === :fg && return Int((r >> 8) & 0xfff)
    s === :bg && return Int(r >> 20)
    return getfield(f, s)
end
@inline function text_flags(
    f::text_flags;
    width::Int=f.width, bold::Bool=f.bold, underline::Bool=f.underline,
    inverse::Bool=f.inverse, link::Bool=f.link, strike::Bool=f.strike,
    italic::Bool=f.italic, fg::Int=f.fg, bg::Int=f.bg
)::text_flags
    return text_flags(
        UInt32(width & 0x3) | UInt32(bold) << 2 | UInt32(underline) << 3 |
        UInt32(inverse) << 4 | UInt32(link) << 5 | UInt32(strike) << 6 |
        UInt32(italic) << 7 | UInt32(fg & 0xfff) << 8 | UInt32(bg & 0xfff) << 20
    )
end

# PORT: rlcdata.h PAL_DEFAULT
const PAL_DEFAULT = 4095               # sentinel: use default fg/bg
# PORT: rlcdata.h PAL_LIMIT
const PAL_LIMIT = 4095                 # exclusive upper bound: valid 0..4094
# PORT: rlcdata.h PAL_ANSI_RESERVED
const PAL_ANSI_RESERVED = 16           # slots 0..15 mirror ti->ansi_colours
# PORT: rlcdata.h TF_DEFAULT
const TF_DEFAULT = text_flags(text_flags(0x00000000); fg=PAL_DEFAULT, bg=PAL_DEFAULT)

# PORT: rlcdata.h text_char as text_char_terminal
# (C has the tag `struct text_char` of h/text.h and this typedef side by side; Julia has one name for each)
struct text_char_terminal
    code::uchar_t                      # character code
    flags::text_flags                  # width + style + palette indices
end
"The cell with some fields of its flags changed: C's assignments to `tc->flags.<field>`."
@inline with_flags(tc::text_char_terminal; kw...)::text_char_terminal =
    text_char_terminal(tc.code, text_flags(tc.flags; kw...))

# PORT: rlcdata.h href
mutable struct href
    link::Vector{uchar_t}              # Hyperlink target
    start::Int                         # start of label
    length::Int                        # #chars of label
    autolink::Bool                     # Found by <-auto_links, not OSC 8
    next::Union{Nothing, href}         # Next in chain
end

# PORT: rlcdata.h rlc_text_line
"One line of the ring; `rlc_text_line()` is C's memory of zeros."
Base.@kwdef mutable struct rlc_text_line
    text::Union{Nothing, Vector{text_char_terminal}} = nothing # the storage
    links::Union{Nothing, href} = nothing # Hyperlinks
    size::Int = 0                      # #characters in line
    adjusted::Bool = false             # line has been adjusted?
    changed::Bool = false              # line needs redraw
    softreturn::Bool = false           # wrapped line
    eol_erased::Bool = false           # paint the tail using eol_flags
    folded::Bool = false               # inside a closed fold: not painted
    fold_head::Bool = false            # the line that carries its marker
    eol_flags::text_flags = text_flags(0x00000000) # background colour erase (bce)
    line_no::Int = 0                   # The number of the line
    autolink_hash::UInt32 = 0x00000000 # What the auto links were found in
end
# PORT: rlcdata.h RlcTextLine
const RlcTextLine = rlc_text_line

"C's assignment of one `rlc_text_line` to another, `b->lines[i] = b->lines[j]`."
function copy_text_line!(dst::rlc_text_line, src::rlc_text_line)::rlc_text_line
    dst.text = src.text
    dst.links = src.links
    dst.size = src.size
    dst.adjusted = src.adjusted
    dst.changed = src.changed
    dst.softreturn = src.softreturn
    dst.eol_erased = src.eol_erased
    dst.folded = src.folded
    dst.fold_head = src.fold_head
    dst.eol_flags = src.eol_flags
    dst.line_no = src.line_no
    dst.autolink_hash = src.autolink_hash
    return dst
end

# PORT: rlcdata.h rlc_anchors
"""
Where the OSC 133 marks of one command landed. A position is a ring line and a cell on it; -1 for a mark that has not arrived.
This hangs off a terminal_block rather than living in the ring, because it must outlive the lines being rewrapped under it:
rlc_resize() carries it across as an rlc_textpos, exactly as it does the caret and the selection.
"""
Base.@kwdef mutable struct rlc_anchors
    prompt_line::Int = 0               # `A': the prompt starts here
    prompt_char::Int = 0
    input_line::Int = 0                # `B': and the line the user edits
    input_char::Int = 0
    output_line::Int = 0               # `C': it was entered; output follows
    output_char::Int = 0
    end_line::Int = 0                  # `D': and the output ends here
    end_char::Int = 0
    continued::Bool = false            # `A;k=s': typed over several lines
    cont_char::Int = 0                 # where its later lines start
    hidden_lines::Int = 0              # rows the fold hides, if folded
end
# PORT: rlcdata.h RlcAnchors
const RlcAnchors = rlc_anchors

# PORT: rlcdata.h ansi_state
const ansi_state = Int
const CMD_INITIAL = 0
const CMD_ESC = 1
const CMD_G0 = 2
const CMD_G1 = 3
const CMD_ANSI = 4
const CMD_OSC = 5                      # \e]
const CMD_OSCARG = 6                   # \e]<digit>
const CMD_OSCTEXT = 7                  # \e]param;
const CMD_DEC_PRIVATE = 8
const CMD_CSI_INTERMEDIATE = 9         # CSI param ... <intermediate 0x20-0x2F>+
const CMD_DCS = 10                     # \eP <body> ST
const CMD_DCS_ESC = 11                 # saw ESC inside DCS, waiting for '\\'

# PORT: rlcdata.h G_state
const G_state = Int
const G_ASCII = 0
const G_GRAPHICS = 1

# PORT: rlcdata.h RLC_MAGIC
const RLC_MAGIC = 0x3b75df1e           # magic number to verify
# PORT: rlcdata.h MAX_INCOMPLETE
const MAX_INCOMPLETE = 5               # Max buffered chars

# ── the structs without a name inside `struct rlc_data` ──

"`b->saved`: ESC ? 1049 [hl]."
Base.@kwdef mutable struct rlc_saved_screen
    lines::Union{Nothing, Vector{rlc_text_line}} = nothing # The saved lines
    height::Int = 0                    # # lines saved
    caret_x::Int = 0                   # Caret location
    caret_y::Int = 0
end
"`b->caret_asked`: where the keys we handed the client leave its caret once it has echoed them; only during a mouse gesture."
Base.@kwdef mutable struct rlc_caret_asked
    line::Int = 0
    chr::Int = 0
    valid::Bool = false
end
"`b->isearch`: incremental search; the hit is the selection, so all we keep is where the search started and the view it started from."
Base.@kwdef mutable struct rlc_isearch
    origin_line::Int = 0
    origin_char::Int = 0
    base_line::Int = 0                 # ... where changing the string looks from ...
    base_char::Int = 0
    window_start::Int = 0              # ... and the view it started from
    seeded::Bool = false               # Started from a selection, which
    held_start_line::Int = 0           # ^G gives back along with the view
    held_start_char::Int = 0
    held_end_line::Int = 0
    held_end_char::Int = 0
end
"`b->osc52`: OSC 52 being received."
# SYNC 11.0.4: 1b6e91cae
Base.@kwdef mutable struct rlc_osc52
    data::Vector{UInt8} = UInt8[]      # <targets>;<base64>, so far
    esc::Bool = false                  # last char was ESC (of ST?)
    discard::Bool = false              # too long or not ASCII
end
"`b->cursor`: ESC 7 / ESC 8 (DECSC/DECRC)."
Base.@kwdef mutable struct rlc_saved_cursor
    x::Int = 0                         # visual column
    y::Int = 0                         # row in the window
    sgr::text_flags = text_flags(0x00000000) # SGR in effect
    G0::G_state = G_ASCII              # character set slots
    G1::G_state = G_ASCII
    shift_in::Bool = false             # G1 selected
    saved::Bool = false                # ESC 7 was seen
end
@static if Sys.iswindows()
    "`b->ptycon`."
    Base.@kwdef mutable struct rlc_ptycon
        hPC::Ptr{Cvoid} = C_NULL       # The pseudo console
        hPC_refs::Int = 0              # Clients that claimed hPC
        hPC_ours::Bool = false         # ... and we made it for them
        hIn::Ptr{Cvoid} = C_NULL       # For reading from the process
        hOut::Ptr{Cvoid} = C_NULL      # For writing to the process
        hTaskIn::Ptr{Cvoid} = C_NULL   # The client read handle
        hTaskOut::Ptr{Cvoid} = C_NULL  # The client output handle
        hTaskError::Ptr{Cvoid} = C_NULL # The client error handle
        watchIn::WsRef = nothing       # Watch on hIn: an FDWatch (sdl/headers.jl)
        watchOut::WsRef = nothing      # Watch on hOut rlc_send()
        pl_streams::Vector{Union{Nothing, IOSTREAM}} = Union{Nothing, IOSTREAM}[
            nothing, nothing, nothing
        ]                              # Stdin/Stdout/Stderr
    end
else
    "`b->pty`."
    Base.@kwdef mutable struct rlc_pty
        open::Bool = false
        master_fd::Int = 0             # Terminal side
        slave_fd::Int = 0              # Client side
        slave_name::String = ""        # PTY name
        const client_fd::Vector{Int} = [0, 0, 0] # Client stdin/stdout/stderr
        watch::WsRef = nothing         # Watch for write to terminal: an FDWatch (sdl/headers.jl)
        has_client_thread::Bool = false
        client_thread::UInt = 0        # Thread that opened this terminal
        foreground::Int = 0            # Last reported foreground group
    end
end

# (terminal.c declares the next one at "PALETTE"; the struct of the buffer holds one)
# PORT: terminal.c pal_hash
"""
Lookup of a colour of the palette, open addressed, so SGR runs that repeatedly select the same colour don't grow the palette. Once
the palette fills (PAL_LIMIT entries), new requests fall back to the nearest existing colour.
"""
Base.@kwdef mutable struct pal_hash
    cap::UInt32 = 0x00000000           # power of 2, > 0
    mask::UInt32 = 0x00000000          # cap - 1
    slots::Vector{UInt16} = UInt16[]   # index+1 stored; 0 = empty
end

# PORT: rlcdata.h rlc_data
"""
All data related to the terminal image: the lines, selection, etc. `rlc_data()` is C's memory of zeros. `palette` holds COLORRGBA
words (sdl/headers.jl, a UInt32). C's `lines` is NULL before the ring is made: the vector is empty.
"""
Base.@kwdef mutable struct rlc_data
    magic::UInt32 = 0x00000000
    object::Union{Nothing, TerminalImage} = nothing # Pointer back to object
    height::Int = 0                    # number of lines in buffer
    width::Int = 0                     # #characters ler line
    first::Int = 0                     # first line of ring
    last::Int = 0                      # last line of ring
    caret_x::Int = 0                   # cursor's x-position
    caret_y::Int = 0                   # its line
    window_start::Int = 0              # start line of the window
    window_size::Int = 0               # #lines on the window
    detached::Bool = false             # the user moved the view off the
    screen_start::Int = 0              # client's screen, which starts here
    view_start::Int = 0                # the view, while output is processed
    in_output::Bool = false            # processing client output
    scroll_top::Int = 0                # DECSTBM: first row of the
    scroll_bottom::Int = 0             # scrolling region and its last
    lines::Vector{rlc_text_line} = rlc_text_line[] # the actual lines
    const saved::rlc_saved_screen = rlc_saved_screen()
    sel_unit::Int = 0                  # SEL_CHAR, SEL_WORD, SEL_LINE
    sel_word::Bool = false             # Match this selection as a word
    sel_org_line::Int = 0              # line origin of the selection
    sel_org_char::Int = 0              # char origin of the selection
    sel_anchored::Bool = false         # sel_org_* is where a gesture of ours started a selection (SYNC 11.0.4: 7878165cc)
    sel_start_line::Int = 0            # starting line for selection
    sel_start_char::Int = 0            # starting char for selection
    sel_end_line::Int = 0              # ending line for selection
    sel_end_char::Int = 0              # ending char for selection
    drag_x::Int = 0                    # last pointer position of a
    drag_y::Int = 0                    # selection drag
    const caret_asked::rlc_caret_asked = rlc_caret_asked()
    const isearch::rlc_isearch = rlc_isearch()
    app_escape::Bool = false           # Send ESC 0 instead of ESC [
    app_keypad_mode::Bool = false      # Send ESC <N> p from keypad
    insert_mode::Bool = false          # ANSI mode 4 (IRM)
    autowrap::Bool = false             # DEC Private Mode 7 (DECAWM)
    last_char::Int = 0                 # last printed char, for REP
    cmdstat::ansi_state = CMD_INITIAL  # for parsing ANSI escape
    argstat::Int = 0                   # argument status ANSI
    csi_intermediate::Int = 0          # CSI intermediate byte, 0 if none
    csi_private::Int = 0               # CSI private marker ? or >, 0 if none
    argc::Int = 0                      # argument count for ANSI
    const argv::Vector{Int} = zeros(Int, ANSI_MAX_ARGC) # argument vector for ANSI
    const link::Vector{uchar_t} = zeros(uchar_t, ANSI_MAX_LINK) # Max URL length
    link_url::Union{Nothing, Vector{uchar_t}} = nothing # Open OSC 8 hyperlink or NULL
    osc52::rlc_osc52 = rlc_osc52()     # OSC 52 being received (SYNC 11.0.4: 1b6e91cae)
    armed_href::Union{Nothing, href} = nothing # href the mouse is hovering, or NULL
    hover_valid::Bool = false          # hover_x,hover_y hold the pointer
    hover_x::Int = 0                   # last pointer position over the
    hover_y::Int = 0                   # terminal (terminal coordinates)
    shift_in::Bool = false             # select G1
    # HTS/TBC tab stops. Columns past the map (a line holds at most MAXLINE of them) stop every 8
    const tabs::Vector{UInt8} = zeros(UInt8, 128)
    G0::G_state = G_ASCII              # Character set slot 0
    G1::G_state = G_ASCII              # Character set slot 1
    link_len::Int = 0                  # # chars in `link`
    scaret_x::Int = 0                  # saved-caret X (CSI s/u)
    scaret_y::Int = 0                  # saved-caret Y
    const cursor::rlc_saved_cursor = rlc_saved_cursor()
    has_focus::Bool = false            # Application has the focus
    palette::Vector{UInt32} = UInt32[] # per-buffer color palette
    palette_obj::Vector{Union{Nothing, Colour}} = Union{Nothing, Colour}[] # owned locked Colour per slot >=16
    palette_size::Int = 0              # live entries (>= PAL_ANSI_RESERVED)
    palette_alloc::Int = 0             # capacity
    palette_hash::Union{Nothing, pal_hash} = nothing # COLORRGBA -> index for intern
    palette_full::Bool = false         # sticky once nearest-fallback engages
    sgr_flags::text_flags = text_flags(0x00000000) # Current SGR flags
    cw::Float64 = 0.0                  # character width
    ch::Int = 0                        # character height
    cb::Int = 0                        # baseline
    changed::Int = 0                   # changes to the whole screen
    caret_is_shown::Bool = false       # is caret in the window?
    hide_caret::Bool = false           # DEC Private Mode 25
    bracketed_paste_mode::Bool = false # DEC Private Mode 2004
    prompt_marks::Bool = false         # client marks its prompts
    input_active::Bool = false         # OSC 133: between B and C
    input_continued::Bool = false      # OSC 133: the last A was k=s
    input_line::Int = 0                # OSC 133 B: where the input
    input_char::Int = 0                # the user edits starts
    next_block_id::Int = 0             # <-id of the next terminal_block
    folds::Int = 0                     # # closed folds; 0 is the fast path
    focus_inout_events::Bool = false   # Dec Private Mode 1004
    alt_scroll::Bool = false           # DEC Private Mode 1007
    mouse_tracking::Int = 0            # DEC Private Mode 9/1000/1002/1003
    mouse_encoding::Int = 0            # DEC Private Mode 1005/1006/1015
    mouse_col::Int = 0                 # cell the last motion reported
    mouse_row::Int = 0
    caret_px::Int = 0                  # Position of the caret in pixels
    caret_py::Int = 0                  # Position of the caret in pixels
    incomplete_cnt::Int = 0            # # incomplete chars
    const incomplete::Vector{UInt8} = zeros(UInt8, MAX_INCOMPLETE) # Incomplete sequences
    # SYNC 11.0.4: d4049f59b
    client_out::Union{Nothing, IOSTREAM} = nothing # Client output streams, to
    client_err::Union{Nothing, IOSTREAM} = nothing # recognise debug output; see
    next_client::Union{Nothing, rlc_data} = nothing # isUpdatingConsoleStream()
    in_updating_frame::Bool = false    # shown in UpdatingFrame
    @static if Sys.iswindows()
        const ptycon::rlc_ptycon = rlc_ptycon()
    else
        const pty::rlc_pty = rlc_pty()
    end
end
# PORT: rlcdata.h RlcData
const RlcData = rlc_data
# PORT: rlcdata.h rlc_console
const rlc_console = rlc_data           # they are the same; rename!

# PORT: rlcdata.h rlc_get_data
@inline function rlc_get_data(c::Union{Nothing, rlc_console})::Union{Nothing, RlcData}
    if c !== nothing
        @pceassert c.magic == RLC_MAGIC
        c.magic == RLC_MAGIC && return c
    end

    return nothing
end

# ── terminal.c: constants ───────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c MAXLINE
const MAXLINE = 1024                   # max chars per line

# PORT: terminal.c CHG_RESET
const CHG_RESET = 0                    # unchanged
# PORT: terminal.c CHG_CHANGED
const CHG_CHANGED = 1                  # changed, but no clear
# PORT: terminal.c CHG_CLEAR
const CHG_CLEAR = 2                    # clear
# PORT: terminal.c CHG_CARET
const CHG_CARET = 4                    # caret has moved

# PORT: terminal.c SEL_CHAR
const SEL_CHAR = 0                     # character-unit selection
# PORT: terminal.c SEL_WORD
const SEL_WORD = 1                     # word-unit selection
# PORT: terminal.c SEL_LINE
const SEL_LINE = 2                     # line-unit selection

# (C's EOS and ESC are those of h/syntax.jl)
# PORT: terminal.c S_ESC
const S_ESC = "\e"

# PORT: terminal.c NextLine
@inline NextLine(b::RlcData, i::Int)::Int = i < b.height - 1 ? i + 1 : 0
# PORT: terminal.c PrevLine
@inline PrevLine(b::RlcData, i::Int)::Int = i > 0 ? i - 1 : b.height - 1
# PORT: terminal.c Bounds
@inline Bounds(v::Int, mn::Int, mx::Int)::Int =
    if v < mn
        mn
    elseif v > mx
        mx
    else
        v
    end

# PORT: terminal.c tlog
"The trace of bytes and caret moves C has with -DXPCE_TERM_TRACE; without it, as here, nothing: the arguments are not evaluated."
macro tlog(args...)
    return nothing
end

# (C declares the constants of its later parts where they are used; every part of the port finds them here)
# PORT: terminal.c MAX_CELL_RECTS
const MAX_CELL_RECTS = 4
# PORT: terminal.c MAX_MATCH_SPANS
const MAX_MATCH_SPANS = 512
# PORT: terminal.c WHEEL_LINES
"""
Lines the window scrolls per notch of the wheel. Both xpce (see mapWheelMouseEvent()) and VTE use three; the wheel must move the
same distance whether we scroll ourselves or the application does.
"""
const WHEEL_LINES = 3
# PORT: terminal.c MOUSE_BUTTON_NONE
const MOUSE_BUTTON_NONE = 3            # release, or motion with no button
# PORT: terminal.c MOUSE_META
const MOUSE_META = 0x08
# PORT: terminal.c MOUSE_CONTROL
const MOUSE_CONTROL = 0x10
# PORT: terminal.c MOUSE_MOTION
const MOUSE_MOTION = 0x20
# PORT: terminal.c MOUSE_WHEEL_UP
const MOUSE_WHEEL_UP = 64
# PORT: terminal.c MOUSE_WHEEL_DOWN
const MOUSE_WHEEL_DOWN = 65
# PORT: terminal.c MOUSE_MAX_X10
const MOUSE_MAX_X10 = 223              # 255-32: what one byte can hold
# PORT: terminal.c DRAG_SCROLL_INTERVAL
const DRAG_SCROLL_INTERVAL = 0.05      # seconds between steps
# PORT: terminal.c BUTTON_follow_link
"""
Following a link is Control-click, except on MacOS, where that asks for the popup menu (see isPopupEvent()). There it is
Command-click, which is what Terminal.app and iTerm2 use to open a URL. Option is not available: a terminal sends it to the
application as the Meta modifier and MacOS uses Option-drag for a rectangular selection.
"""
const BUTTON_follow_link = Sys.isapple() ? BUTTON_gui : BUTTON_control
# PORT: terminal.c ANCHOR_NONE
const ANCHOR_NONE = -1
# PORT: terminal.c MAX_CLICK_MOVE
const MAX_CLICK_MOVE = 4096            # don't flood the client
# PORT: terminal.c SEL_MATCH_MAX
const SEL_MATCH_MAX = 100              # longest selection we look for
# PORT: terminal.c AUTOLINK_MAX_LINES
const AUTOLINK_MAX_LINES = 256         # longer logical lines get none
# PORT: terminal.c PAL_INITIAL_ALLOC
const PAL_INITIAL_ALLOC = 64           # covers ANSI 0..15 + first 48
# PORT: terminal.c PAL_HASH_INITIAL
const PAL_HASH_INITIAL = 64
# PORT: terminal.c LINE_DROPPED
const LINE_DROPPED = -1                # == ANCHOR_NONE
# PORT: terminal.c TAB_MAP_COLS
const TAB_MAP_COLS = 128 * 8           # the bits of `tabs`
# PORT: terminal.c PTY_READ_CHUNK
const PTY_READ_CHUNK = 4096
# PORT: terminal.c PTY_DRAIN_MS
const PTY_DRAIN_MS = 20                # see receiveTerminalImage()

# ── terminal.c: types ───────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c cell_rect
"A rectangle of a Block Element, in eighths of the cell. They are drawn as rectangles rather than as glyphs of the font; see block_element_rects()."
struct cell_rect
    x::Int
    y::Int
    w::Int
    h::Int
end

# PORT: terminal.c rlc_pos
"Where a character is; see the comment above rlc_buffer_text()."
struct rlc_pos
    line::Int
    cell::Int
end

# PORT: terminal.c rlc_span
"A range of cells on a line; see rlc_match_spans()."
struct rlc_span
    line::Int
    from::Int
    to::Int
end

# PORT: terminal.c mouse_kind
const mouse_kind = Int
const MOUSE_PRESS = 0
const MOUSE_RELEASE = 1
const MOUSE_DRAG = 2                   # motion with a button down
const MOUSE_MOVE = 3                   # motion without

# PORT: terminal.c effective_style
"""
Resolved render parameters for a same-flags run of cells. Encodes what to actually paint: NULL fg/bg mean "inherit the surrounding
default". The result already reflects any link_style overlay so the paint loop doesn't have to special-case hyperlinks.
"""
Base.@kwdef mutable struct effective_style
    fg::Union{Nothing, Colour} = nothing
    bg::Union{Nothing, Colour} = nothing
    underline_texture::Union{Nothing, Name} = nothing # NAME_none, NAME_dotted, ...
    strike_texture::Union{Nothing, Name} = nothing
    underline::Bool = false
    strike::Bool = false
    bold::Bool = false
    italic::Bool = false
end

# PORT: terminal.c rlc_textpos
"""
Rewrapping moves text between the lines of the ring, so afterwards a line index names different text. Describe a position as (logical
lines back from the last, cell offset from the start of that logical line) and put it back once the ring has been rebuilt. A logical
line is a hard line plus its soft continuations -- exactly what rewrapping preserves.
"""
struct rlc_textpos
    lines_back::Int                    # logical lines before the last
    offset::Int                        # cells from the logical start
end

# ── UNICODE WIDTH ───────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c LINE_CELL_CAPACITY
"""
Per-line cell capacity. One cell per visual column is not enough: NFD content attaches combining marks as their own (width-0)
cells, so a single visual column can consume several cells. The factor accommodates a base plus up to two combining marks per
column. The +1 is a scratch cell past the last column.
"""
@inline LINE_CELL_CAPACITY(b::RlcData)::Int = (b.width * 3) + 1

# PORT: terminal.c tc_display_width
"""
The per-cell display column width of a text_char_terminal cell. Each cell corresponds to ONE visible column on the terminal, not to one code
point. A wide char is stored across TWO cells -- a base cell (stored width 2) and a placeholder (code 0) -- and each of them
contributes ONE column to the sum. Combining marks and variation selectors have stored width 0 and contribute 0. Summing over cells
[0, n) always yields the visual column, and caret_x can land on the placeholder to represent the right half of a wide char.
"""
@inline function tc_display_width(tc::text_char_terminal)::Int
    tc.code == 0 && return 1           # right half of a wide char
    tc.flags.width == 2 && return 1    # left half of a wide char
    return tc.flags.width              # 0 for combining marks, 1 for normal
end

# PORT: terminal.c terminal_char_cells
"""
Cells occupied by `c` in the terminal's column grid. The grid is a contract with whatever writes to the pty: that program lays its
output out with its own wcwidth(), so the only classification we may use is the same static Unicode one. A font that draws a glyph
wider than its cells is a *painting* problem: paint_chunks() condenses such a glyph into its cells.
"""
@inline terminal_char_cells(c::Integer)::Int = uchar_display_width(c)

# PORT: terminal.c rlc_vcol_to_cell
"""
Convert a visual column to a cell index within a text line. `caret_x` and all other indices into text[] are CELL indices; ANSI cursor
control sequences (CUP, HPA, ...) speak VISUAL columns. Lands on the first cell of the containing grapheme cluster. When vcol
extends beyond the stored content, each additional visual column maps to one cell (an implicit space that rlc_prepare_line will
materialise when content is next written there).
"""
@pce function rlc_vcol_to_cell(tl::RlcTextLine, vcol::Int)::Int
    cell = 0
    col = 0
    text = tl.text

    if text !== nothing
        while cell < tl.size && col < vcol
            col += tc_display_width(text[cell + 1])
            cell += 1
            # Skip combining marks and variation selectors (code != 0, stored width 0) attached to the preceding cluster. Do
            # NOT skip wide-char right-half placeholders (code == 0): each is its own visual column.
            while cell < tl.size && text[cell + 1].flags.width == 0 &&
                  text[cell + 1].code != 0
                cell += 1
            end
        end
    end
    col < vcol && (cell += vcol - col) # virtual cells past end of line

    return cell
end

# PORT: terminal.c rlc_cell_to_vcol
"Inverse of rlc_vcol_to_cell: convert a cell index to a visual column."
@pce function rlc_cell_to_vcol(tl::RlcTextLine, cell::Int)::Int
    col = 0
    text = tl.text
    lim = (text !== nothing && cell < tl.size) ? cell : (text !== nothing ? tl.size : 0)

    if text !== nothing
        for i in 0:(lim - 1)
            col += tc_display_width(text[i + 1])
        end
    end
    cell > lim && (col += cell - lim)  # virtual cells past end

    return col
end

# PORT: terminal.c rlc_snap_start
"""
Snap a cell index backward to the start of its grapheme cluster. Indices at or past tl->size are left unchanged: there's no cluster
to snap to.
"""
@pce function rlc_snap_start(tl::RlcTextLine, cell::Int)::Int
    text = tl.text
    (text === nothing || cell <= 0 || cell >= tl.size) && return cell
    while cell > 0 && text[cell + 1].flags.width == 0
        cell -= 1
    end
    return cell
end

# PORT: terminal.c rlc_snap_end
"""
Snap a cell index forward past any combining marks of the preceding cluster. Used for the exclusive END of a selection range so the
final grapheme is wholly included (or wholly excluded) rather than split.
"""
@pce function rlc_snap_end(tl::RlcTextLine, cell::Int)::Int
    text = tl.text
    text === nothing && return cell
    while cell < tl.size && text[cell + 1].flags.width == 0
        cell += 1
    end
    return cell
end

# PORT: terminal.c rlc_cluster_next
"""
Advance past the grapheme cluster starting at `pos`. Returns the cell index of the next cluster's base (or tl->size if no more
clusters).
"""
@pce function rlc_cluster_next(tl::RlcTextLine, pos::Int)::Int
    text = tl.text
    (text === nothing || pos >= tl.size) && return pos
    pos += 1
    while pos < tl.size && text[pos + 1].flags.width == 0
        pos += 1
    end
    return pos
end

# PORT: terminal.c rlc_cluster_prev
"""
The cell index of the cluster immediately before the one containing `pos`. Returns 0 if there is no earlier cluster.
"""
@pce function rlc_cluster_prev(tl::RlcTextLine, pos::Int)::Int
    text = tl.text
    (text === nothing || pos <= 0) && return 0
    # First snap pos back to the start of its own cluster.
    pos = rlc_snap_start(tl, pos)
    pos == 0 && return 0
    pos -= 1
    while pos > 0 && text[pos + 1].flags.width == 0
        pos -= 1
    end
    return pos
end

# ── FUNCTIONS ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_check_assertions
@pce function rlc_check_assertions(b::RlcData)::Nothing
    # An empty buffer sits at the start of the ring: rlc_restart_buffer() is what empties one and it puts it there. The
    # alternate screen is the exception: it takes the window over where it stands, as the normal screen comes back to the very
    # same slots, so the one line it starts from can be anywhere.
    @pceassert b.last != b.first || b.first == 0 || rlc_alt_screen(b)
    @pceassert b.caret_x >= 0 && b.caret_x < LINE_CELL_CAPACITY(b)
    # (C computes the last line of the window for an assertion that is commented out, and walks the ring only with O_DEBUG)
end

# ── XPCE BINDING ────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c initialiseTerminalImage
@pce function initialiseTerminalImage(ti::TerminalImage, w::PceInt, h::PceInt)::status
    isDefault(w) && (w = toInt(200))
    isDefault(h) && (h = toInt(100))
    initialiseGraphical(ti, ZERO, ZERO, w, h)
    @assign ti bindings newObject(GD.ClassKeyBinding, NIL, NAME_terminal)
    @assign ti armed_link OFF
    @assign ti armed_fold OFF
    @assign ti focus_function NIL
    @assign ti search_string NIL
    @assign ti selection_string NIL
    @assign ti search_direction NAME_backward
    @assign ti search_wrapped_warned OFF
    @assign ti working_directory NIL
    @assign ti blocks newObject(GD.ClassChain)
    @assign ti drag_scroll_timer NIL
    @assign ti foreground_timer NIL
    @assign ti auto_links NIL
    @assign ti hover_message NIL
    @assign ti hover_link NIL
    obtainClassVariablesObject(ti)
    # The class variables name the variant fonts by alias; they need the same pitch check as the ones ->font derives.
    assign_variant_fonts(ti, ti.bold_font, ti.italic_font, ti.bold_italic_font)

    b = rlc_make_buffer(valInt(ti.save_lines))
    ti.data = b
    b.object = ti
    rlc_init_text_dimensions(b, ti.font)
    # The size in cells follows from the size in pixels. Later only a change of either makes us compute it again, so a terminal
    # that is never resized had 25 rows whatever its height. The buffer is still empty: there is nothing to rewrap.
    cols, rows = Ref(b.width), Ref(b.window_size)
    rlc_pixels_to_cells(b, valInt(w), valInt(h), cols, rows)
    b.width = cols[]
    b.window_size = rows[]
    b.scroll_bottom = b.window_size - 1

    return SUCCEED
end

# PORT: terminal.c unlinkTerminalImage
@pce function unlinkTerminalImage(ti::TerminalImage)::status
    sb = ti.scroll_bar

    stopDragScrollTerminalImage(ti)
    if notNil(ti.foreground_timer)
        stopTimer(ti.foreground_timer)
        @assign ti foreground_timer NIL
    end
    if sb !== nothing && notNil(sb)
        @assign ti scroll_bar NIL
        sendPCE(sb, NAME_destroy)
    end
    b = ti.data
    if b !== nothing
        b.object = nothing
        rlc_destroy_buffer(b)
        ti.data = nothing
    end
    if notNil(ti.blocks)
        local cl
        @for_cell cl ti.blocks begin   # they point back at us
            tb = TerminalBlock(cl.value)
            @assign tb terminal NIL
        end
        clearChain(ti.blocks)
    end

    return unlinkGraphical(ti)
end

# PORT: terminal.c computeTerminalImage
@pce function computeTerminalImage(ti::TerminalImage)::status
    if notNil(ti.request_compute)
        rlc_init_text_dimensions(ti.data, ti.font)
        rlc_resize_pixel_units(ti.data, valInt(ti.area.w), valInt(ti.area.h))
    end

    return SUCCEED
end

# PORT: terminal.c RedrawAreaTerminalImage
@pce function RedrawAreaTerminalImage(ti::TerminalImage, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(ti, x, y, w, h)

    # A terminal may share its window with other graphicals. rlc_redraw() paints whole lines, including a partial one at the
    # bottom, and sets the background: keep both to the terminal.
    obg = r_background(ti.background)
    d_clip(x[], y[], w[], h[])
    rlc_redraw(ti.data, x[], y[], w[], h[], a)
    d_clip_done()
    r_background(obg)

    return RedrawAreaGraphical(ti, a)
end

# PORT: terminal.c ChangedEntireTerminalImage
@pce function ChangedEntireTerminalImage(ti::TerminalImage)::status
    requestComputeGraphical(ti, DEFAULT)

    return SUCCEED
end

# PORT: terminal.c geometryTerminalImage
@pce function geometryTerminalImage(
    ti::TerminalImage, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if (notDefault(w) && w != ti.area.w) || (notDefault(h) && h != ti.area.h) # resize
        geometryGraphical(ti, x, y, w, h)
        rlc_resize_pixel_units(ti.data, valInt(ti.area.w), valInt(ti.area.h))
        ChangedEntireTerminalImage(ti)
    else
        geometryGraphical(ti, x, y, DEFAULT, DEFAULT) # move only
    end

    return SUCCEED
end

# PORT: terminal.c rlc_alt_screen
"""
True while the alternate screen (DEC private mode 1049) is up. The alternate screen has no scrollback: the lines it replaced belong
to the normal screen and a full screen application owns the window until it gives them back. Scrolling the ring buffer there shows
the text under the application, which is never what the user asked for.
"""
@pce function rlc_alt_screen(b::RlcData)::Bool
    return b.saved.lines !== nothing
end

# PORT: terminal.c bubbleScrollBarTerminalImage
@pce function bubbleScrollBarTerminalImage(ti::TerminalImage, sb::ScrollBar)::status
    length, start, view = Ref(0), Ref(0), Ref(0)
    rlc_scroll_bubble(ti.data, length, start, view)
    sendPCE(sb, NAME_bubble, toInt(length[]), toInt(start[]), toInt(view[]))

    return SUCCEED
end

# PORT: terminal.c scrollVerticalTerminalImage
@pce function scrollVerticalTerminalImage(
    ti::TerminalImage, dir::Name, unit::Name, amount::PceInt
)::status
    b::RlcData = ti.data

    rlc_alt_screen(b) && return FAIL   # the application owns the window

    if unit == NAME_file
        lines = rlc_view_count(b, b.first, b.last)

        rlc_scroll_past_end(b) && (lines += b.window_size - 1) # as rlc_scroll_bubble()
        start = div(lines * valInt(amount), 1000)
        rlc_set_view(b, rlc_clamp_window_start(b, rlc_view_add(b, b.first, start)))
        b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
        rlc_request_redraw(b)
    elseif unit == NAME_line
        lines = valInt(amount)
        dir == NAME_backwards && (lines = -lines)
        rlc_scroll_lines(b, lines)
    elseif unit == NAME_page
        lines = div(b.window_size * valInt(amount), 1000)
        dir == NAME_backwards && (lines = -lines)
        rlc_scroll_lines(b, lines)
    else
        Cprintf("scroll unit is %s\n", pp(unit))
        return FAIL
    end

    return SUCCEED
end

# PORT: terminal.c clickedLinkTerminalImage
@pce function clickedLinkTerminalImage(ti::TerminalImage, href::Name)::status
    ti.link_message !== nothing && forwardReceiverCode(ti.link_message, ti, href)
    return SUCCEED
end

# PORT: terminal.c rlc_wheel_notches
"""
How far the wheel turned, in notches. Negative is towards the user, i.e. forwards through the text. Fails on an event that carries
no rotation, which is not a wheel event at all. In a window with smooth_scroll, a wheel event may turn a fraction of a notch. These
add up to whole notches, so `notches[]` may be 0.
"""
@pce function rlc_wheel_notches(ev::EventObj, notches::Ref{Int})::Bool
    rot = ev.rotation

    isNil(rot) && return false

    if valNum(rot) != Float64(valInt(rot))
        notches[] = trunc(Int, wheelStepsEvent(ev, ev.receiver, 1.0))
        return true
    end

    deg = valInt(rot)                  # a notch is 15 degrees
    n = div(deg, 15)
    n == 0 && (n = if deg > 0
        1
    elseif deg < 0
        -1
    else
        0
    end) # a fraction of a notch still moves

    notches[] = n
    return n != 0
end

# PORT: terminal.c rlc_alt_scroll
"""
Alternate scroll (DEC private mode 1007, on by default as in xterm and VTE): while the alternate screen is up there is no scroll
back to scroll, so the wheel is sent to the application as cursor keys. Shift is the user's way out: it keeps the wheel on this
side, where the alternate screen leaves it with nothing to do.
"""
@pce function rlc_alt_scroll(ti::TerminalImage, ev::EventObj)::Bool
    b::RlcData = ti.data
    notches = Ref(0)

    if !b.alt_scroll || !rlc_alt_screen(b) ||
        valInt(ev.buttons) & BUTTON_shift != 0 ||
        !rlc_wheel_notches(ev, notches)
        return false
    end

    seq = if notches[] > 0
        (b.app_escape ? S_ESC * "OA" : S_ESC * "[A")
    else
        (b.app_escape ? S_ESC * "OB" : S_ESC * "[B")
    end

    for _ in 1:(abs(notches[]) * WHEEL_LINES)
        rlc_send(b, seq, ncodeunits(seq))
    end

    return true
end

# ── MOUSE REPORTING ─────────────────────────────────────────────────────────────────────────────────────

# Mouse reporting, DEC private modes 9, 1000, 1002 and 1003, in the encoding of DEC private mode 1005, 1006 or 1015. An
# application that asked for it gets the mouse, and the wheel is a button to it like any other. Shift is the user's way out, as
# in xterm: a shifted event is never reported, which is also why shift is not among the modifiers we encode.

# PORT: terminal.c rlc_mouse_modifiers
@pce function rlc_mouse_modifiers(ev::EventObj)::Int
    bts = valInt(ev.buttons)
    mods = 0

    bts & BUTTON_meta != 0 && (mods |= MOUSE_META)
    bts & BUTTON_control != 0 && (mods |= MOUSE_CONTROL)

    return mods
end

# PORT: terminal.c rlc_event_cell
"""
The cell the event points at, as a 0-based column and row in the visible window. This is the grid the terminal draws on rather than
what rlc_translate_mouse() finds: that one maps to a character in a line and so stops where the line does, while an application
wants the cell the pointer is over, text or no text.
"""
@pce function rlc_event_cell(
    ti::TerminalImage, ev::EventObj, colp::Ref{Int}, rowp::Ref{Int}
)::Bool
    b::RlcData = ti.data
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_xy_event(ev, ti, ON, x, y) || return false

    col = trunc(Int, (valInt(x[]) - b.cw) / b.cw) # a cell of left margin
    row = div(valInt(y[]), b.ch)

    colp[] = Bounds(col, 0, b.width - 1)
    rowp[] = Bounds(row, 0, b.window_size - 1)

    return true
end

# PORT: terminal.c rlc_mouse_kind
"The xterm button number of a mouse event and what kind of report it makes. Fails on any other event."
@pce function rlc_mouse_kind(ev::EventObj, button::Ref{Int}, kind::Ref{Int})::Bool
    id = ev.id

    if id == NAME_msLeftDown
        button[] = 0
        kind[] = MOUSE_PRESS
    elseif id == NAME_msMiddleDown
        button[] = 1
        kind[] = MOUSE_PRESS
    elseif id == NAME_msRightDown
        button[] = 2
        kind[] = MOUSE_PRESS
    elseif id == NAME_msLeftUp
        button[] = 0
        kind[] = MOUSE_RELEASE
    elseif id == NAME_msMiddleUp
        button[] = 1
        kind[] = MOUSE_RELEASE
    elseif id == NAME_msRightUp
        button[] = 2
        kind[] = MOUSE_RELEASE
    elseif id == NAME_msLeftDrag
        button[] = 0
        kind[] = MOUSE_DRAG
    elseif id == NAME_msMiddleDrag
        button[] = 1
        kind[] = MOUSE_DRAG
    elseif id == NAME_msRightDrag
        button[] = 2
        kind[] = MOUSE_DRAG
    elseif id == NAME_locMove
        button[] = MOUSE_BUTTON_NONE
        kind[] = MOUSE_MOVE
    else
        return false
    end

    return true
end

# PORT: terminal.c rlc_mouse_report
"""
Write one report. `cb` is the button with its modifiers and the motion flag; in every encoding but 1006 a release says only that a
button came up, not which one.
"""
@pce function rlc_mouse_report(
    b::RlcData, cb::Int, col::Int, row::Int, release::Bool
)::Nothing
    col += 1                           # the wire format is 1-based
    row += 1

    if b.mouse_encoding == 1006        # CSI < Cb ; Cx ; Cy M or m
        buf = Vector{UInt8}(
            string(S_ESC, "[<", cb, ';', col, ';', row, release ? 'm' : 'M')
        )
    else
        release && (cb = (cb & ~3) | MOUSE_BUTTON_NONE)

        if b.mouse_encoding == 1015    # urxvt: CSI Cb ; Cx ; Cy M
            buf = Vector{UInt8}(string(S_ESC, "[", cb + 32, ';', col, ';', row, 'M'))
        elseif b.mouse_encoding == 1005 # CSI M and three code points
            buf = Vector{UInt8}(undef, 32)
            buf[1] = ESC
            buf[2] = UInt8('[')
            buf[3] = UInt8('M')
            o = 4
            o = utf8_put_char(buf, o, cb + 32)
            o = utf8_put_char(buf, o, col + 32)
            o = utf8_put_char(buf, o, row + 32)
            resize!(buf, o - 1)
        else                           # the default: three bytes, and nothing past column 223 fits
            (col > MOUSE_MAX_X10 || row > MOUSE_MAX_X10) && return nothing

            buf = UInt8[
                ESC, UInt8('['), UInt8('M'),
                (cb + 32) % UInt8, (col + 32) % UInt8, (row + 32) % UInt8
            ]
        end
    end

    rlc_send(b, buf, length(buf))
end

# PORT: terminal.c rlc_mouse_wheel
"A wheel event is a button press per notch and has no release."
@pce function rlc_mouse_wheel(ti::TerminalImage, ev::EventObj)::Bool
    b::RlcData = ti.data
    notches, col, row = Ref(0), Ref(0), Ref(0)

    (!rlc_wheel_notches(ev, notches) || !rlc_event_cell(ti, ev, col, row)) && return false

    cb = (notches[] > 0 ? MOUSE_WHEEL_UP : MOUSE_WHEEL_DOWN) | rlc_mouse_modifiers(ev)

    for _ in 1:abs(notches[])
        rlc_mouse_report(b, cb, col[], row[], false)
    end

    return true
end

# PORT: terminal.c rlc_mouse_event
"""
Report the event to the application if it asked for this kind of report. True if it did, in which case the event was the
application's: it is not ours to select, paste or scroll with.
"""
@pce function rlc_mouse_event(ti::TerminalImage, ev::EventObj)::Bool
    b::RlcData = ti.data
    button, col, row, kindp = Ref(0), Ref(0), Ref(0), Ref(MOUSE_PRESS)

    (b.mouse_tracking == 0 || valInt(ev.buttons) & BUTTON_shift != 0) && return false

    ev.id == NAME_wheel && return rlc_mouse_wheel(ti, ev)

    rlc_mouse_kind(ev, button, kindp) || return false
    kind = kindp[]

    if kind == MOUSE_PRESS             # what did it ask for?
    elseif kind == MOUSE_RELEASE
        b.mouse_tracking == 9 && return false # X10 reports presses only
    elseif kind == MOUSE_DRAG
        b.mouse_tracking < 1002 && return false
    elseif kind == MOUSE_MOVE
        b.mouse_tracking < 1003 && return false
    end

    rlc_event_cell(ti, ev, col, row) || return false

    cb = button[] | rlc_mouse_modifiers(ev)
    if kind == MOUSE_DRAG || kind == MOUSE_MOVE
        # still in the cell it reported
        col[] == b.mouse_col && row[] == b.mouse_row && return true
        cb |= MOUSE_MOTION
    end
    b.mouse_col = col[]
    b.mouse_row = row[]

    # A press the application takes starts a gesture of its own, and many make a selection of their own with it. Ours, and the place
    # it started, are then not what the user is working on: a Shift-click that extended them would pick text the user never saw
    # selected. (SYNC 11.0.4: 7878165cc)
    kind == MOUSE_PRESS && rlc_drop_selection(b)

    rlc_mouse_report(b, cb, col[], row[], kind == MOUSE_RELEASE)

    return true
end

# PORT: terminal.c rlc_fold_at_gutter
"""
The fold whose marker is under the pointer, if the pointer is in the one column of margin the marker is drawn in. A plain click there
opens or closes it: the marker is ours rather than the client's, so unlike a hyperlink it needs no modifier to tell it from the text.
"""
@pce function rlc_fold_at_gutter(
    ti::TerminalImage, x::Int, y::Int
)::Union{Nothing, TerminalBlock}
    b::RlcData = ti.data
    line, chr = Ref(0), Ref(0)

    (
        x < 0 || x >= trunc(Int, b.cw) || rlc_alt_screen(b) ||
        rlc_fold_colour(ti) === nothing
    ) &&
        return nothing

    rlc_translate_mouse(b, x, y, line, chr)
    b.lines[line[] + 1].fold_head || return nothing

    return rlc_fold_head_block(b, line[])
end

# PORT: terminal.c inputFocusTerminalImage
"""
->input_focus: bool. The terminal gained (@on) or lost (@off) the keyboard focus. This is called from ->event on the
activate_keyboard_focus and deactivate_keyboard_focus events. A refinement should call the super method to keep the caret, the
platform text input state and the client's focus in/out reporting (CSI ? 1004 h) in sync.
"""
@pce function inputFocusTerminalImage(ti::TerminalImage, val::BoolObj)::status
    b::RlcData = ti.data

    if val == ON
        ws_enable_text_input(ti, ON)
        b.has_focus = true
        caret_blink_start(ti, blink_changed_caret)
        if b.focus_inout_events
            focus_in = S_ESC * "[I"
            rlc_send(b, focus_in, ncodeunits(focus_in))
        end
    else
        ws_enable_text_input(ti, OFF)
        b.has_focus = false
        caret_blink_stop(ti)
        endIsearchTerminalImage(ti, ON) # it lives off the keyboard
        if b.focus_inout_events
            focus_out = S_ESC * "[O"
            rlc_send(b, focus_out, ncodeunits(focus_out))
        end
    end
    changed_caret(b)

    return SUCCEED
end

# Drag-scrolling. Dragging the selection above or below the window scrolls towards the pointer and extends the selection over
# what comes into view. A timer does the steps, so the pointer need not move to keep it going; the further out it is, the more
# lines a step takes.

# PORT: terminal.c rlc_drag_scroll_lines
@pce function rlc_drag_scroll_lines(ti::TerminalImage, y::Int)::Int
    b::RlcData = ti.data
    h = valInt(ti.area.h)

    rlc_alt_screen(b) && return 0      # no scroll-back to scroll
    if y < 0
        lines = -(1 - div(y, b.ch))
    elseif y >= h
        lines = 1 + div(y - h, b.ch)
    else
        return 0
    end

    abs(lines) > b.window_size && (lines = lines < 0 ? -b.window_size : b.window_size)

    return lines
end

# PORT: terminal.c stopDragScrollTerminalImage
@pce function stopDragScrollTerminalImage(ti::TerminalImage)::Nothing
    if notNil(ti.drag_scroll_timer)
        stopTimer(ti.drag_scroll_timer)
        @assign ti drag_scroll_timer NIL
    end
end

# PORT: terminal.c rlc_drag_extend_selection
"""
Extend the selection to the pointer. Outside the window that is the nearest row inside it: rlc_translate_mouse() would take the row
below the last one, which is out of view.
"""
@pce function rlc_drag_extend_selection(ti::TerminalImage)::Nothing
    b::RlcData = ti.data
    h = valInt(ti.area.h)
    y = b.drag_y

    if y < 0
        y = 0
    elseif y >= h
        y = h - 1
    end

    rlc_extend_selection(b, b.drag_x, y)
    rlc_caret_to_selection_end(b, b.drag_x, y)
end

# PORT: terminal.c dragSelectionTerminalImage
@pce function dragSelectionTerminalImage(ti::TerminalImage, x::Int, y::Int)::Nothing
    b::RlcData = ti.data

    b.drag_x = x
    b.drag_y = y
    rlc_drag_extend_selection(ti)

    if rlc_drag_scroll_lines(ti, y) == 0
        stopDragScrollTerminalImage(ti)
    elseif isNil(ti.drag_scroll_timer)
        @assign ti drag_scroll_timer newObject(
            GD.ClassTimer, toNum(DRAG_SCROLL_INTERVAL),
            newObject(GD.ClassMessage, ti, NAME_dragScroll)
        )
        startTimer(ti.drag_scroll_timer, NAME_repeat, DEFAULT)
    end
end

# PORT: terminal.c dragScrollTerminalImage
@pce function dragScrollTerminalImage(ti::TerminalImage)::status
    b = ti.data

    if b === nothing || (lines = rlc_drag_scroll_lines(ti, b.drag_y)) == 0
        stopDragScrollTerminalImage(ti)
        return SUCCEED
    end

    rlc_scroll_lines(b, lines)
    rlc_drag_extend_selection(ti)

    return SUCCEED
end

# SYNC: 11.1.0 xpce 8b68dd7d0
# PORT: terminal.c rlc_update_hover
"""
Decide what the pointer at (b->hover_x,b->hover_y) hovers: a link or the marker of a fold. This runs when the pointer moves and when
the text moves under a pointer that stands still. Sets `link_changed[]` if the armed link changed, which means its runs must be
repainted. Returns true if the displayed cursor may have changed.

If the target of the hovered link differs from the one last reported, ->hover_message is told: @arg1 is the target or @nil, @arg2 the
y of the pointer or @nil. The target rather than the href is compared: two links to the same place are one as far as the user is
concerned, and an href may be freed while the pointer is on it.
"""
@pce function rlc_update_hover(ti::TerminalImage, link_changed::Ref{Bool})::Bool
    b::RlcData = ti.data
    was_armed = isOn(ti.armed_link) || isOn(ti.armed_fold)
    fold::Union{Nothing, TerminalBlock} = nothing
    hr::Union{Nothing, href} = nothing

    if b.hover_valid
        fold = rlc_fold_at_gutter(ti, b.hover_x, b.hover_y)
        notNil(ti.link_message) &&
            (hr = rlc_href_at(b, b.hover_x, b.hover_y, nothing, nothing))
    end

    @assign ti armed_fold (fold !== nothing ? ON : OFF)
    link_changed[] = hr !== b.armed_href
    if link_changed[]
        b.armed_href = hr
        @assign ti armed_link (hr !== nothing ? ON : OFF)
    end

    if notNil(ti.hover_message) && !isFreeingObj(ti)
        target = hr !== nothing ? TCHAR2Name(hr.link) : Name(NIL)

        if target != ti.hover_link
            @assign ti hover_link target
            forwardReceiverCode(
                ti.hover_message, ti, target, hr !== nothing ? toInt(b.hover_y) : NIL
            )
        end
    end

    return was_armed != (isOn(ti.armed_link) || isOn(ti.armed_fold))
end

# PORT: terminal.c eventTerminalImage
@pce function eventTerminalImage(ti::TerminalImage, ev::EventObj)::status
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    link_changed = Ref(false)
    b::RlcData = ti.data

    if ev.id == NAME_locMove
        get_xy_event(ev, ti, ON, x, y)
        b.hover_x = valInt(x[])
        b.hover_y = valInt(y[])
        b.hover_valid = true
        rlc_update_hover(ti, link_changed) # window updates the cursor
        link_changed[] && refreshTerminalImage(ti) # repaint old + new armed run

        isNil(ti.link_message) && return FAIL # nothing else here is ours

        # the link is ours, the motion may be the application's
        rlc_mouse_event(ti, ev) && return SUCCEED

        return FAIL
    end

    if isAEvent(ev, NAME_areaExit)
        b.hover_valid = false
        rlc_update_hover(ti, link_changed)
        link_changed[] && refreshTerminalImage(ti)
    end

    @DEBUG NAME_event Cprintf("Event: %s\n", pp(ev.id))

    rlc_mouse_event(ti, ev) && return SUCCEED

    ev.id == NAME_wheel && rlc_alt_scroll(ti, ev) && return SUCCEED

    mapWheelMouseEvent(ev, ti) && return SUCCEED

    if isAEvent(ev, NAME_focus)
        if isAEvent(ev, NAME_activateKeyboardFocus)
            sendPCE(ti, NAME_inputFocus, ON)
        elseif isAEvent(ev, NAME_deactivateKeyboardFocus)
            sendPCE(ti, NAME_inputFocus, OFF)
        else
            changed_caret(b)
        end

        return SUCCEED
    end

    isAEvent(ev, NAME_keyboard) && return sendPCE(ti, NAME_typed, ev)
    isAEvent(ev, NAME_msMiddleUp) && return sendPCE(ti, NAME_paste, NAME_primary)
    if isAEvent(ev, NAME_msLeftDown)
        # MacOS Control-click asks for the menu, not for a selection
        isPopupEvent(ev) && return FAIL

        endIsearchTerminalImage(ti, ON) # the mouse takes the selection from the page the search found
        get_xy_event(ev, ti, ON, x, y)
        # ->msLeftUp does the folding
        rlc_fold_at_gutter(ti, valInt(x[]), valInt(y[])) !== nothing && return SUCCEED
        stopDragScrollTerminalImage(ti)
        b.caret_asked.valid = false    # a new gesture starts from the caret as it is now
        # Keep the drag ours when the pointer leaves the terminal, so dragging past its edge can scroll. The window drops the
        # focus again on the button going up.
        if instanceOfObject(ev.window, GD.ClassWindow)
            focusWindow(ev.window, ti, NIL, DEFAULT, getButtonEvent(ev))
        end
        multi = getMulticlickEvent(ev)

        # Shift-click extends the selection from where it started. While an application takes the mouse, Shift is also the only way
        # to our own gestures, so there Shift with a double or triple click selects a word or line as it does without Shift
        # elsewhere. (SYNC 11.0.4: 7878165cc)
        if valInt(ev.buttons) & BUTTON_shift != 0 &&
            !(b.mouse_tracking != 0 && multi != NAME_single)
            if b.sel_anchored
                rlc_extend_selection(b, valInt(x[]), valInt(y[]))
            else
                rlc_start_selection(b, valInt(x[]), valInt(y[]))
            end
        else
            if multi == NAME_double
                rlc_word_selection(b, valInt(x[]), valInt(y[]))
            elseif multi == NAME_triple
                rlc_line_selection(b, valInt(x[]), valInt(y[]))
            else
                rlc_start_selection(b, valInt(x[]), valInt(y[]))
            end
        end
        # Track the pointer with the caret from here, as an editor does: pressing puts it at the click and dragging carries it
        # along, so that it ends up at the end of the selection.
        rlc_caret_to_selection_end(b, valInt(x[]), valInt(y[]))
        return SUCCEED
    end
    if isAEvent(ev, NAME_msLeftUp)
        stopDragScrollTerminalImage(ti)
        get_xy_event(ev, ti, ON, x, y)
        fold = rlc_fold_at_gutter(ti, valInt(x[]), valInt(y[]))
        fold !== nothing && return sendPCE(fold, NAME_toggleFold)
        if valInt(ev.buttons) & BUTTON_follow_link != 0 &&
            (lnk = rlc_clicked_link(b, valInt(x[]), valInt(y[]))) !== nothing &&
            notNil(ti.link_message)
            clickedLinkTerminalImage(ti, TCHAR2Name(lnk))
        else
            rlc_caret_to_selection_end(b, valInt(x[]), valInt(y[]))
            if rlc_has_selection(b) && isOn(getClassVariableValueObject(ti, NAME_autoCopy))
                sendPCE(ti, NAME_copy)
            end
        end
        b.caret_asked.valid = false    # the gesture is over
        # Not from rlc_set_selection(): the tally is over the whole scroll-back, which is too much to count for every motion
        # event of a drag, and a number that flickers while the selection is still being made is not one to read anyway.
        reportSelectionTerminalImage(ti)
        return SUCCEED
    end
    if isAEvent(ev, NAME_msLeftDrag)
        get_xy_event(ev, ti, ON, x, y)
        dragSelectionTerminalImage(ti, valInt(x[]), valInt(y[]))
        return SUCCEED
    end
    if isAEvent(ev, NAME_msRightUp)
        if rlc_has_selection(b)
            get_xy_event(ev, ti, ON, x, y)
            b.caret_asked.valid = false # not part of a left drag
            rlc_extend_selection(b, valInt(x[]), valInt(y[]))
            rlc_caret_to_selection_end(b, valInt(x[]), valInt(y[]))
            if rlc_has_selection(b) &&
                getClassVariableValueObject(ti, NAME_autoCopy) !== nothing
                sendPCE(ti, NAME_copy)
            end
            reportSelectionTerminalImage(ti)
            return SUCCEED
        end
    end

    return FAIL
end

# ── the other parts ─────────────────────────────────────────────────────────────────────────────────────

# In the order of the C lines.
for part in 2:8
    path = joinpath(@__DIR__, string("terminal_", part, ".jl"))
    include(path)
end
