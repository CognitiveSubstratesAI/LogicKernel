# ORIGINAL: lines 8965-10690 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: the scrolling
# region, caret movement, tabs, erasing, SGR, writing characters, links on lines, the saved screen, ANSI and DEC modes.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── THE SCROLLING REGION ────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_window_row
"""
Row of `line` counted from the top of the window.

Lines above the window (i.e., in the scroll back) give a number well past the last row rather than a negative one, so a single test
against the height of the window rejects both.
"""
@pce function rlc_window_row(b::RlcData, line::Int)::Int
    return rlc_view_count(b, b.window_start, line)
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_region_start
"""
First line of the scrolling region (DECSTBM, `CSI r`). The region is rows of the window, and a closed fold takes lines off those: all
that has to do with the region counts rows.
"""
@pce function rlc_region_start(b::RlcData)::Int
    return rlc_view_line_at_row(b, b.scroll_top)
end

# PORT: terminal.c rlc_has_region
"""
True if the scrolling region is a part of the window rather than all of it. Text reaching the bottom of such a region scrolls the
region alone; the window as a whole scrolls into the scroll back.
"""
@pce function rlc_has_region(b::RlcData)::Bool
    return b.scroll_top > 0 || b.scroll_bottom < b.window_size - 1
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_region_bottom
"""
Last line of the scrolling region.

Lines below `b->last` do not exist yet: when the region is not filled, `grow` asks for up to that many new lines at the end so
content scrolled down has somewhere to go. The result is the last line that may be written, which is the last line of the region if
the buffer reaches that far and `b->last` otherwise.
"""
@pce function rlc_region_bottom(b::RlcData, grow::Int)::Int
    rows = rlc_window_row(b, b.last) + 1

    room = b.scroll_bottom + 1 - rows
    while grow > 0 && room > 0
        rlc_add_line(b)
        rows += 1
        grow -= 1
        room -= 1
    end

    rows > b.scroll_bottom && return rlc_view_add(b, b.window_start, b.scroll_bottom)

    return b.last
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_region_size
"Number of lines from `line` to `bottom`, or 0 if `line` is not in the scrolling region."
@pce function rlc_region_size(b::RlcData, line::Int, bottom::Int)::Int
    row = rlc_window_row(b, line)

    (row < b.scroll_top || row > b.scroll_bottom) && return 0
    rows = rlc_view_count(b, line, bottom) + 1

    return rows > b.window_size ? 0 : rows # `line' past `bottom'
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_view_step
"A row up or down: the line before or after `line` that is not in a closed fold."
@pce function rlc_view_step(b::RlcData, line::Int, step::Int)::Int
    return step > 0 ? rlc_view_next(b, line) : rlc_view_add(b, line, -1)
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_region_clear_line
"Clear a line of the scrolling region, keeping the fold marker of its slot (see rlc_scroll_region())."
@pce function rlc_region_clear_line(b::RlcData, line::Int, free::Bool)::Nothing
    head = b.lines[line + 1].fold_head

    if free
        rlc_free_line(b, line)
    else
        rlc_reinit_line(b, line)
    end
    b.lines[line + 1].fold_head = head
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_scroll_region
"""
Scroll the part of the screen from `line` to the bottom of the scrolling region.

If `shift` is positive, insert that many empty lines at `line`, moving the content down and discarding what is pushed past the
bottom (ANSI IL). If it is negative, delete that many lines at `line`, moving the content below up and leaving empty lines at the
bottom (ANSI DL). Both are the same walk over the region, run from opposite ends: copying towards the end content moves to means
each line is read before it is overwritten.

As in xterm, the empty lines take the current background colour (`bce`), as does a line a line feed scrolls into the window (see
rlc_caret_down()).

What moves is the rows. The lines a closed fold hides between them stay where they are, and so do the fold bits: they belong to the
slot, which is what the anchors of a block name, and not to the text that passes through it. Moving lines rather than rows scrolled
what a fold hides into the window.
"""
@pce function rlc_scroll_region(b::RlcData, line::Int, shift::Int)::Nothing
    bottom = rlc_region_bottom(b, shift)
    rows = rlc_region_size(b, line, bottom)
    count = shift > 0 ? shift : -shift

    rows == 0 && return nothing
    count > rows && (count = rows)
    move = rows - count                # lines that survive
    from = shift > 0 ? bottom : line   # end we copy towards
    step = shift > 0 ? -1 : 1
    off = shift > 0 ? -count : count   # destination to source

    l = from
    for _ in 1:count                   # lines that leave the region
        rlc_region_clear_line(b, l, true)
        l = rlc_view_step(b, l, step)
    end

    dst = from
    src = rlc_view_add(b, from, off)
    for _ in 1:move
        head = b.lines[dst + 1].fold_head

        copy_text_line!(b.lines[dst + 1], b.lines[src + 1])
        b.lines[dst + 1].line_no = dst
        b.lines[dst + 1].fold_head = head
        b.lines[dst + 1].changed = true # |= CHG_CHANGED, one bit
        dst = rlc_view_step(b, dst, step)
        src = rlc_view_step(b, src, step)
    end
    for _ in 1:count                   # the new empty lines
        rlc_region_clear_line(b, dst, false)
        rlc_erase_tail(b, b.lines[dst + 1], true) # bce: takes the background
        dst = rlc_view_step(b, dst, step)
    end

    b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_scroll_up
"""
Scroll the region up (SU, `CSI Ps S`).

The caret does not move. Scrolling the whole window pushes the lines that leave the top into the scroll back, as a line feed on the
last row does; a region, or the alternate screen, has nowhere to put them and drops them.
"""
@pce function rlc_scroll_up(b::RlcData, count::Int)::Nothing
    if rlc_has_region(b) || b.saved.lines !== nothing ||
        rlc_window_row(b, b.last) + 1 < b.window_size
        rlc_scroll_region(b, rlc_region_start(b), -count)
    else
        row = rlc_window_row(b, b.caret_y)
        x = b.caret_x

        b.caret_y = rlc_view_add(b, b.window_start, b.window_size - 1)
        rlc_caret_down(b, count)       # scrolls the window along
        b.caret_y = rlc_view_add(b, b.window_start, row)
        b.caret_x = x
        b.changed |= CHG_CARET
    end
end

# PORT: terminal.c rlc_scroll_down
"""
Scroll the region down (SD, `CSI Ps T`). What leaves the bottom is gone; a terminal does not pull the scroll back onto the screen.
"""
@pce function rlc_scroll_down(b::RlcData, count::Int)::Nothing
    rlc_scroll_region(b, rlc_region_start(b), count)
end

# PORT: terminal.c rlc_soft_reset
"""
Soft terminal reset (DECSTR, `CSI ! p`). Puts the modes, the attributes and the character sets back to their defaults, leaving the
screen and the tab stops alone. It is part of terminfo's `is2`, so this runs whenever a full screen application starts.

DEC resets autowrap here; xterm leaves it on, and so do we: `am` is what its terminfo entry promises and an application that sends
`is2` does not expect to have lost it.
"""
@pce function rlc_soft_reset(b::RlcData)::Nothing
    rlc_link_end(b)
    b.scroll_top = 0
    b.scroll_bottom = b.window_size - 1
    b.sgr_flags = TF_DEFAULT
    b.insert_mode = false
    b.autowrap = true
    b.app_escape = false
    b.app_keypad_mode = false
    b.G0 = G_ASCII
    b.G1 = G_ASCII
    b.shift_in = false
    b.cursor.saved = false
    b.hide_caret = false
    changed_caret(b)
end

# PORT: terminal.c rlc_reset
"""
Hard terminal reset (RIS, `ESC c`). As DECSTR, but it also gives back the normal screen, the default tab stops and an empty window.
"""
@pce function rlc_reset(b::RlcData)::Nothing
    b.saved.lines !== nothing && rlc_restore_screen(b)
    rlc_soft_reset(b)
    rlc_init_tabs(b)
    b.bracketed_paste_mode = false
    b.prompt_marks = false
    b.input_active = false
    b.input_continued = false
    rlc_drop_blocks(b)
    b.focus_inout_events = false
    b.alt_scroll = true
    b.mouse_tracking = 0
    b.mouse_encoding = 0
    b.mouse_col = -1
    b.mouse_row = -1
    b.last_char = 0
    rlc_erase_display(b)
end

# PORT: terminal.c rlc_need_arg
@pce function rlc_need_arg(b::RlcData, arg::Int, def::Int)::Nothing
    if b.argc < arg
        b.argv[arg] = def              # argv[arg-1]
        b.argc = arg
    end
end

# ── CARET MOVEMENT ──────────────────────────────────────────────────────────────────────────────────────

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_caret_up
@pce function rlc_caret_up(b::RlcData, arg::Int)::Nothing
    arg > 0 && (b.caret_y = rlc_view_add(b, b.caret_y, -arg)) # in rows, as rlc_caret_down()

    b.changed |= CHG_CARET
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_reverse_index
"""
Move caret up. When already on first line, push screen down one line and clean first line. Bound to `\\eM`.
"""
@pce function rlc_reverse_index(b::RlcData)::Nothing
    if rlc_window_row(b, b.caret_y) == b.scroll_top
        rlc_scroll_region(b, b.caret_y, 1)
    else
        b.caret_y = rlc_view_add(b, b.caret_y, -1)
        b.changed |= CHG_CARET
    end
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_caret_down
@pce function rlc_caret_down(b::RlcData, arg::Int)::Nothing
    while arg > 0
        arg -= 1
        if rlc_has_region(b) && rlc_window_row(b, b.caret_y) == b.scroll_bottom
            rlc_scroll_region(b, rlc_region_start(b), -1)
            continue                   # the caret stays where it is
        end
        if b.caret_y == b.last
            rlc_add_line(b)            # rlc_open_line() clears its flags
            rlc_window_row(b, b.last) >= b.window_size &&
                rlc_erase_tail(b, b.lines[b.last + 1], true) # scrolls in: bce
        end
        # A row down, not a line: the lines a closed fold hides are not on the screen the client writes to. Stepping into them is what
        # `top' did, which homes the caret and writes its rows with a newline after each: everything below the first row went into
        # the fold and the window kept showing the session under it.
        b.caret_y = rlc_view_next(b, b.caret_y)
        # Do NOT clear softreturn here. Moving the caret says nothing about how the line it lands on ends, and a client that walks
        # down its input with newlines -- libedit going to the end of a wrapped line, or from one display row to the next -- would
        # turn every continuation into a hard break. Rewrapping on the next resize then reflows the pieces separately and leaves
        # parts of the old layout on the screen. The flag belongs to the content: rlc_put() sets it when a line wraps,
        # rlc_erase_line() clears it when the tail that wrapped is erased.
    end
    b.changed |= CHG_CARET
    # scroll? In rows: a closed fold takes lines off the window and counting them scrolled a window that still had room for the
    # caret
    row = rlc_window_row(b, b.caret_y)
    if row >= b.window_size
        if b.saved.lines !== nothing
            rlc_shift_up(b, row - (b.window_size - 1))
            b.caret_y = rlc_add_lines(b, b.window_start, b.window_size - 1)
        else                           # the screen: see rlc_begin_output()
            b.window_start = rlc_view_add(b, b.caret_y, -(b.window_size - 1))
            b.changed |= CHG_CHANGED | CHG_CLEAR
        end
    end

    rlc_check_assertions(b)
end

# PORT: terminal.c rlc_caret_vcol
"""
The visual column the caret is on, with a pending wrap resolved.

A character written in the last column leaves the caret one column past the right margin, so that a combining mark still attaches to
it and the wrap happens only when the next base arrives -- see rlc_put(). That position is not one the client can be told about or
move from: to everything below, the caret is on the last column. ECMA-48 says so as well, which is why cursor motion cancels the
pending wrap: `CSI C` at the right margin stays there rather than stepping over it.
"""
@pce function rlc_caret_vcol(b::RlcData)::Int
    vcol = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)

    return vcol >= b.width ? b.width - 1 : vcol
end

# PORT: terminal.c rlc_caret_to_vcol
"""
Put the caret on a visual column of the line it is on. Cells and columns only match 1:1 for plain narrow content, so moving between
lines is a matter of columns: the same column is a different cell on a line that holds combining marks or wide characters.
"""
@pce function rlc_caret_to_vcol(b::RlcData, vcol::Int)::Nothing
    b.caret_x = rlc_vcol_to_cell(b.lines[b.caret_y + 1], Bounds(vcol, 0, b.width - 1))
    b.caret_x > LINE_CELL_CAPACITY(b) - 1 && (b.caret_x = LINE_CELL_CAPACITY(b) - 1)

    b.changed |= CHG_CARET
end

# PORT: terminal.c rlc_cursor_forward
"""
Cursor motion stops at the edge of the line.

Only writing a character wraps: ECMA-48 has CUF not pass the last column, and a terminal without `bw` does not take a backspace in
column 0 to the line above.

Wrapping on a cursor motion also marked the row it left as soft-wrapped, so a later rewrap read two rows as one line and the screen
filled with duplicated text.

Motion is by VISUAL columns, not cells. An NFD cluster takes several cells but one visual column, so cell-indexed arithmetic would
move the caret by a fraction of a column for combining content. Wide-char right-half placeholders are their own visual column (a
`\\b` steps through a wide char in two halves).
"""
@pce function rlc_cursor_forward(b::RlcData, arg::Int)::Nothing
    b.caret_x = rlc_vcol_to_cell(b.lines[b.caret_y + 1], rlc_caret_vcol(b))

    while arg > 0
        arg -= 1
        tl = b.lines[b.caret_y + 1]
        cur_vcol = rlc_cell_to_vcol(tl, b.caret_x)
        new_vcol = cur_vcol + 1

        new_vcol >= b.width && break   # at the right edge; stay there
        b.caret_x = rlc_vcol_to_cell(tl, new_vcol)
    end

    b.changed |= CHG_CARET
end

# PORT: terminal.c rlc_caret_backward
@pce function rlc_caret_backward(b::RlcData, arg::Int)::Nothing
    @tlog(
        "rlc_caret_backward(arg=%d) entry caret_x=%d caret_y=%d\n",
        arg,
        b.caret_x,
        b.caret_y
    )
    while arg > 0
        arg -= 1
        tl = b.lines[b.caret_y + 1]
        cur_vcol = rlc_cell_to_vcol(tl, b.caret_x)
        cur_vcol == 0 && break         # at the left edge; stay there
        b.caret_x = rlc_vcol_to_cell(tl, cur_vcol - 1)
    end

    b.changed |= CHG_CARET
    @tlog("rlc_caret_backward exit  caret_x=%d caret_y=%d\n", b.caret_x, b.caret_y)
end

# PORT: terminal.c rlc_cariage_return
@pce function rlc_cariage_return(b::RlcData)::Nothing
    b.caret_x = 0

    b.changed |= CHG_CARET
end

# ── TAB STOPS ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_is_tab_stop
@pce function rlc_is_tab_stop(b::RlcData, col::Int)::Bool
    (col < 0 || col >= TAB_MAP_COLS) && return rem(col, 8) == 0 # past the map: the default

    return b.tabs[div(col, 8) + 1] & (0x01 << (col % 8)) != 0
end

# PORT: terminal.c rlc_init_tabs
@pce function rlc_init_tabs(b::RlcData)::Nothing
    fill!(b.tabs, 0x00)
    for col in 0:8:(TAB_MAP_COLS - 1)
        b.tabs[div(col, 8) + 1] |= 0x01 << (col % 8)
    end
end

# PORT: terminal.c rlc_set_tab
@pce function rlc_set_tab(b::RlcData, col::Int, set::Bool)::Nothing
    if col >= 0 && col < TAB_MAP_COLS
        if set
            b.tabs[div(col, 8) + 1] |= 0x01 << (col % 8)
        else
            b.tabs[div(col, 8) + 1] &= ~(0x01 << (col % 8))
        end
    end
end

# PORT: terminal.c rlc_caret_to_column
"""
Move the caret to a visual column of the current line. `fill` says to write out the columns it passes over as spaces, which is what
a tab does: the text it moved over is on the screen, and the caret can only sit where the line reaches.
"""
@pce function rlc_caret_to_column(b::RlcData, col::Int, fill::Bool)::Nothing
    tl = b.lines[b.caret_y + 1]

    b.caret_x = rlc_vcol_to_cell(tl, col)
    if fill && tl.size < b.caret_x
        rlc_unadjust_line(b, b.caret_y)
        tl = b.lines[b.caret_y + 1]
        text = tl.text::Vector{text_char_terminal}

        while tl.size < b.caret_x
            text[tl.size + 1] = text_char_terminal(
                uchar_t(' '), text_flags(b.sgr_flags; width=1)
            )
            tl.size += 1
        end
        tl.changed = true              # |= CHG_CHANGED, one bit
    end

    b.changed |= CHG_CARET
end

# PORT: terminal.c rlc_next_tab_stop
"The next tab stop after `col`, never past the last column."
@pce function rlc_next_tab_stop(b::RlcData, col::Int)::Int
    to = col + 1

    while to < b.width - 1 && !rlc_is_tab_stop(b, to)
        to += 1
    end

    return to > b.width - 1 ? b.width - 1 : to
end

# PORT: terminal.c rlc_tab
"Horizontal tab: write out the columns up to the next tab stop."
@pce function rlc_tab(b::RlcData)::Nothing
    col = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)

    rlc_caret_to_column(b, rlc_next_tab_stop(b, col), true)
end

# PORT: terminal.c rlc_forward_tabs
"""
Cursor forward tabulation (CHT) and backward tabulation (CBT) move the caret over the same stops without writing anything.
"""
@pce function rlc_forward_tabs(b::RlcData, count::Int)::Nothing
    col = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)

    while count > 0
        count -= 1
        col = rlc_next_tab_stop(b, col)
    end

    rlc_caret_to_column(b, col, false)
end

# PORT: terminal.c rlc_back_tabs
@pce function rlc_back_tabs(b::RlcData, count::Int)::Nothing
    col = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)

    while count > 0 && col > 0
        count -= 1
        col -= 1
        while col > 0 && !rlc_is_tab_stop(b, col)
            col -= 1
        end
    end

    rlc_caret_to_column(b, col, false)
end

# PORT: terminal.c rlc_set_caret
"`x` is the 0-based column, `y` the 0-based row."
@pce function rlc_set_caret(b::RlcData, x::Int, y::Int)::Nothing
    cy = rlc_window_row(b, b.caret_y)

    y = Bounds(y, 0, b.window_size)

    # The client names a row of the window. Counting lines put the caret in the text a closed fold hides, where what it wrote next
    # never showed; below the last row there are no lines yet and no fold can be in the way, so getting there is a matter of
    # adding them.
    if y <= rlc_window_row(b, b.last)
        b.caret_y = rlc_view_add(b, b.window_start, y)
    else
        rlc_caret_down(b, y - cy)
    end

    # ANSI CUP/HVP passes a visual column -- map to the cell index that holds the first code point of that visual column's
    # grapheme. Do NOT clamp to b->width-1: cells and visual columns only match 1:1 for plain narrow content; combining marks and
    # wide chars push the cell index past width-1 for the same visual column.
    vcol = Bounds(x, 0, b.width - 1)
    b.caret_x = rlc_vcol_to_cell(b.lines[b.caret_y + 1], vcol)
    b.caret_x > LINE_CELL_CAPACITY(b) - 1 && (b.caret_x = LINE_CELL_CAPACITY(b) - 1)

    b.changed |= CHG_CARET
end

# PORT: terminal.c rlc_set_caret_x
@pce function rlc_set_caret_x(b::RlcData, x::Int)::Nothing
    @tlog("rlc_set_caret_x(x=%d) entry caret_x=%d width=%d\n", x, b.caret_x, b.width)
    # CSI G (HPA) uses 1-based visual columns. Map the target visual column to a cell index via rlc_vcol_to_cell; do NOT clamp the
    # result to b->width-1, because lines with combining marks or wide chars legitimately have cell indices that exceed the visual
    # width (a base + combining mark takes 2 cells for 1 column).
    vcol = Bounds(x - 1, 0, b.width - 1)
    b.caret_x = rlc_vcol_to_cell(b.lines[b.caret_y + 1], vcol)
    b.caret_x > LINE_CELL_CAPACITY(b) - 1 && (b.caret_x = LINE_CELL_CAPACITY(b) - 1)

    b.changed |= CHG_CARET
    @tlog("rlc_set_caret_x exit caret_x=%d\n", b.caret_x)
end

# SYNC: 11.1.0 xpce 4f2926303
# PORT: terminal.c rlc_save_caret_position
@pce function rlc_save_caret_position(b::RlcData)::Nothing
    b.scaret_y = rlc_window_row(b, b.caret_y) # a row, as DECSC
    # Save the VISUAL column so rlc_restore_caret_position (which goes through rlc_set_caret) restores to the same visual position
    # even if the line contents have changed meanwhile.
    b.scaret_x = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)
end

# PORT: terminal.c rlc_restore_caret_position
@pce function rlc_restore_caret_position(b::RlcData)::Nothing
    rlc_set_caret(b, b.scaret_x, b.scaret_y)
end

# PORT: terminal.c rlc_save_cursor
"""
Save the cursor (DECSC, `ESC 7`). Where `CSI s` saves the position alone, this also saves the attributes and the character sets, as
the VT100 does.
"""
@pce function rlc_save_cursor(b::RlcData)::Nothing
    b.cursor.x = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)
    b.cursor.y = rlc_window_row(b, b.caret_y)
    b.cursor.sgr = b.sgr_flags
    b.cursor.G0 = b.G0
    b.cursor.G1 = b.G1
    b.cursor.shift_in = b.shift_in
    b.cursor.saved = true
end

# PORT: terminal.c rlc_restore_cursor
"""
Restore the cursor (DECRC, `ESC 8`). Without a saved cursor the VT100 goes home with everything at its default, which is also what
we do after a reset.
"""
@pce function rlc_restore_cursor(b::RlcData)::Nothing
    if b.cursor.saved
        rlc_set_caret(b, b.cursor.x, b.cursor.y)
        b.sgr_flags = b.cursor.sgr
        b.G0 = b.cursor.G0
        b.G1 = b.cursor.G1
        b.shift_in = b.cursor.shift_in
    else
        rlc_set_caret(b, 0, 0)
        b.sgr_flags = TF_DEFAULT
        b.G0 = G_ASCII
        b.G1 = G_ASCII
        b.shift_in = false
    end
    # OSC 8 is not part of the cursor
    b.sgr_flags = text_flags(b.sgr_flags; link=b.link_url !== nothing)
end

# ── ERASING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_restart_buffer
"""
Put the window back on the oldest slots of the ring.

The slots still hold whatever was written in them, and the redraw paints a whole window from `window_start` without stopping at
`last`: emptying the buffer means emptying its lines.
"""
@pce function rlc_restart_buffer(b::RlcData)::Nothing
    b.window_start = b.first = b.last = 0
    b.detached = false

    rlc_drop_blocks(b)
    for i in 0:(b.height - 1)
        rlc_free_line(b, i)
    end
end

# PORT: terminal.c rlc_erase_saved_lines
"""
Erase saved lines (ED 3): let go of the scroll back. If that leaves nothing on the screen either we start the ring over, which is
what `clear` hit: it sends ED 2 before ED 3, so the window was already empty here and the old text of the slots we land on came
back.
"""
@pce function rlc_erase_saved_lines(b::RlcData)::Nothing
    rlc_alt_screen(b) && return nothing # the scroll back is the normal screen's, and this one has none

    if b.last == b.window_start
        row = rlc_window_row(b, b.caret_y)

        rlc_restart_buffer(b)
        b.caret_y = rlc_add_lines(b, b.window_start, row)
        b.changed |= CHG_CHANGED | CHG_CLEAR | CHG_CARET
    else
        b.first = b.window_start
        rlc_sweep_blocks(b)
    end
end

# PORT: terminal.c rlc_drop_lines_below
"""
Drop the lines from `line` to the last one of the buffer.

A line beyond `b->last` does not exist, but it is still in the ring and both the painter and <-row walk the ring: unless we let go
of its text it stays on the screen.
"""
@pce function rlc_drop_lines_below(b::RlcData, line::Int)::Nothing
    while line != b.last
        line = NextLine(b, line)
        rlc_free_line(b, line)
    end
end

# PORT: terminal.c rlc_erase_display
@pce function rlc_erase_display(b::RlcData)::Nothing
    rlc_drop_lines_below(b, b.window_start)
    rlc_free_line(b, b.window_start)
    b.last = b.window_start

    if rlc_alt_screen(b)
        # The erase of an application on the alternate screen, over lines the normal screen is coming back to. Starting the ring
        # over would move them and sweeping would let go of the blocks that name them; only the folds go, having nothing left to
        # hide.
        rlc_restamp_folds(b)
    else
        # No saved lines: start over. This is what `cls' hit: ED 3 leaves no saved lines, so ED 2 takes this branch and the banner
        # of the session came back with the next prompt written over it.
        b.first == b.window_start && rlc_restart_buffer(b)
        rlc_sweep_blocks(b)            # the marks on the lines it erased have nothing left to name
    end

    b.changed |= CHG_CHANGED | CHG_CLEAR | CHG_CARET

    rlc_set_caret(b, 0, 0)
end

# PORT: terminal.c rlc_blank_cells
"""
Overwrite the cells [from,to) with spaces in the current SGR flags.

A cell that stays on the line takes the background colour along (`bce`), which the cells dropped by truncation cannot: this terminal
holds lines of the length they were written to, so that copying a row does not pick up the blanks to the right of its text.
"""
@pce function rlc_blank_cells(b::RlcData, tl::RlcTextLine, from::Int, to::Int)::Nothing
    to > tl.size && (to = tl.size)

    if from < to
        text = tl.text::Vector{text_char_terminal}
        for i in from:(to - 1)
            text[i + 1] = text_char_terminal(uchar_t(' '), text_flags(b.sgr_flags; width=1))
        end
    end

    tl.changed = true                  # |= CHG_CHANGED, one bit
end

# PORT: terminal.c rlc_erase_tail
"""
Record the erase of the tail of a line, which has been truncated already. If `bce` holds and a background colour is in effect, the
cells to the right of the text are painted in it.
"""
@pce function rlc_erase_tail(b::RlcData, tl::RlcTextLine, bce::Bool)::Nothing
    if bce && b.sgr_flags.bg != PAL_DEFAULT
        # no href covers the padding
        tl.eol_flags = text_flags(b.sgr_flags; width=1, link=false)
        tl.eol_erased = true
    else
        tl.eol_erased = false
    end

    tl.softreturn = false              # what wrapped is gone
    tl.changed = true                  # |= CHG_CHANGED|CHG_CLEAR, one bit
end

# PORT: terminal.c rlc_erase_line
"""
Erase in line (EL): 0 erases from the caret to the end of the line, 1 from the start of the line up to and including the caret and 2
the whole line. The caret does not move.

If a background colour is in effect the erased cells take it along (_background colour erase_, `bce`), which is how a coloured block
is made to extend to the right margin. The cells dropped by truncation cannot carry it: this terminal holds lines of the length they
were written to, so that copying a row does not pick up the blanks to the right of its text. We therefore record the erase on the
line and let rlc_paint_text() apply it to the padding it generates. See rlc_eol_flags().
"""
@pce function rlc_erase_line(b::RlcData, mode::Int)::Nothing
    tl = b.lines[b.caret_y + 1]

    if mode == 0
        # If the caret sits beyond the text, the cells in between keep what they show: the background of an earlier erase or the
        # default. The single colour we record for the tail cannot express both, so we write out these cells if they differ.
        if b.caret_x > tl.size && (tl.eol_erased || b.sgr_flags.bg != PAL_DEFAULT)
            tl = rlc_prepare_line(b, b.caret_y)
        end
        bce = b.caret_x <= tl.size     # does the tail take the colour?
        b.caret_x < tl.size && (tl.size = b.caret_x)
    elseif mode == 1
        rlc_blank_cells(b, tl, 0, rlc_cluster_next(tl, rlc_snap_start(tl, b.caret_x)))
        return nothing                 # the tail of the line stays
    elseif mode == 2
        bce = true
        tl.size = 0
    else
        return nothing
    end

    rlc_erase_tail(b, tl, bce)
end

# PORT: terminal.c rlc_eol_flags
"""
Flags to paint the cells to the right of the text of a line with.

These cells are not stored in the line (see rlc_erase_line()), so they are generated by rlc_paint_text() and are invisible to
rlc_read_from_window(), i.e., copying a row yields its text without trailing blanks.
"""
@pce function rlc_eol_flags(tl::RlcTextLine)::text_flags
    tl.eol_erased && return tl.eol_flags

    return TF_DEFAULT
end

# PORT: terminal.c rlc_erase_above
"Erase in display (ED) 1: from the top of the screen up to and including the caret."
@pce function rlc_erase_above(b::RlcData)::Nothing
    line = b.window_start
    while line != b.caret_y
        tl = b.lines[line + 1]

        tl.size = 0
        rlc_erase_tail(b, tl, true)
        line == b.last && return nothing # the caret is off screen
        line = NextLine(b, line)
    end

    rlc_erase_line(b, 1)
    b.changed |= CHG_CHANGED | CHG_CLEAR
end

# PORT: terminal.c rlc_erase_chars
"""
Erase characters (ECH): blank `count` columns at the caret without moving what follows them. Erasing whole grapheme clusters can free
cells (the combining marks of an erased cluster are gone), so the tail of the line moves up to keep the columns aligned.
"""
@pce function rlc_erase_chars(b::RlcData, count::Int)::Nothing
    tl = rlc_prepare_line(b, b.caret_y)
    text = tl.text::Vector{text_char_terminal}
    cx = rlc_snap_start(tl, b.caret_x)
    cells = 0                          # cells the erased clusters take
    cols = 0                           # and the columns they occupy
    p = cx

    while cols < count && p < tl.size
        next = rlc_cluster_next(tl, p)

        for i in p:(next - 1)
            cols += tc_display_width(text[i + 1])
        end
        cells = next - cx
        p = next
    end
    # a cluster erases as a whole, so `cols' can pass `count'
    if cells > cols                    # the marks we erased freed cells
        for i in (cx + cols):(tl.size - (cells - cols) - 1)
            text[i + 1] = text[i + cells - cols + 1]
        end
        tl.size -= cells - cols
    end
    rlc_blank_cells(b, tl, cx, cx + cols)
    b.caret_x = cx
end

# PORT: terminal.c rlc_clear_from_cursor
@pce function rlc_clear_from_cursor(b::RlcData)::Nothing
    rlc_erase_line(b, 0)
    rlc_drop_lines_below(b, b.caret_y)
    b.last = b.caret_y
    # If we just collapsed the buffer to a single line parked at a non-zero ring-position, compact to line 0 so the origin invariant
    # (first == last implies first == 0) holds. Otherwise rlc_check_assertions complains on the next escape. Move the text pointer
    # by shallow copy and zero the source, so one slot holds it; move window_start / caret_y along with it.
    if b.first == b.last && b.first != 0
        src = b.lines[b.first + 1]
        copy_text_line!(b.lines[1], src)
        b.lines[1].line_no = 0
        copy_text_line!(src, rlc_text_line())
        src.line_no = b.first
        b.window_start == b.first && (b.window_start = 0)
        b.caret_y == b.first && (b.caret_y = 0)
        b.first = 0
        b.last = 0
    end
    # The lines below the caret are gone; a block that lived only there has nothing left to name. This is the `cl' of a Windows
    # client: libedit's fake termcap clears with CUP home + ED 0.
    #
    # Not on the alternate screen: what it erases is its own, and the blocks name the normal screen's lines under it, which are
    # coming back. Sweeping them there is `less' losing the folds of the session it was started from.
    !rlc_alt_screen(b) && rlc_sweep_blocks(b)
    b.changed |= CHG_CHANGED | CHG_CLEAR | CHG_CARET
end

# ── ATTRIBUTES AND CHARACTERS ───────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_sgr
@pce function rlc_sgr(b::RlcData, sgr::Int)::Nothing
    f = b.sgr_flags
    if sgr == 0
        # OSC 8 is not an SGR attribute
        b.sgr_flags = text_flags(TF_DEFAULT; link=b.link_url !== nothing)
    elseif sgr >= 30 && sgr <= 39
        b.sgr_flags = text_flags(f; fg=sgr == 39 ? PAL_DEFAULT : sgr - 30)
    elseif sgr >= 40 && sgr <= 49
        b.sgr_flags = text_flags(f; bg=sgr == 49 ? PAL_DEFAULT : sgr - 40)
    elseif sgr >= 90 && sgr <= 99
        b.sgr_flags = text_flags(f; fg=sgr == 99 ? PAL_DEFAULT : sgr - 90 + 8)
    elseif sgr >= 100 && sgr <= 109
        b.sgr_flags = text_flags(f; bg=sgr == 109 ? PAL_DEFAULT : sgr - 100 + 8)
    elseif sgr == 1
        b.sgr_flags = text_flags(f; bold=true)
    elseif sgr == 3
        b.sgr_flags = text_flags(f; italic=true)
    elseif sgr == 4
        b.sgr_flags = text_flags(f; underline=true)
    elseif sgr == 7
        b.sgr_flags = text_flags(f; inverse=true)
    elseif sgr == 9
        b.sgr_flags = text_flags(f; strike=true)
    elseif sgr == 22                   # also clears "faint"
        b.sgr_flags = text_flags(f; bold=false)
    elseif sgr == 23                   # also clears "fraktur", which we never set
        b.sgr_flags = text_flags(f; italic=false)
    elseif sgr == 24
        b.sgr_flags = text_flags(f; underline=false)
    elseif sgr == 27
        b.sgr_flags = text_flags(f; inverse=false)
    elseif sgr == 29
        b.sgr_flags = text_flags(f; strike=false)
    end
end

# PORT: terminal.c rlc_24bit_colour
@pce function rlc_24bit_colour(
    b::RlcData, fg::Bool, red::Int, green::Int, blue::Int
)::Nothing
    idx = Int(palette_intern_rgb(b, red & 0xff, green & 0xff, blue & 0xff))
    if fg
        b.sgr_flags = text_flags(b.sgr_flags; fg=idx)
    else
        b.sgr_flags = text_flags(b.sgr_flags; bg=idx)
    end
end

# PORT: terminal.c rlc_256_colour
@pce function rlc_256_colour(b::RlcData, fg::Bool, n::Int)::Nothing
    idx = Int(palette_for_xterm256(b, n))
    if fg
        b.sgr_flags = text_flags(b.sgr_flags; fg=idx)
    else
        b.sgr_flags = text_flags(b.sgr_flags; bg=idx)
    end
end

# PORT: terminal.c rlc_prepare_line
"""
Extend the current line with spaces up to the caret. The cells it adds were never written, so they get what is painted to the right
of the text: the background of an erase (see rlc_eol_flags()) or the default. (`y` is not used in C either.)
"""
@pce function rlc_prepare_line(b::RlcData, y::Int)::RlcTextLine
    tl = b.lines[b.caret_y + 1]
    # no href covers padding
    pad = text_flags(rlc_eol_flags(tl); width=1, link=false)

    rlc_unadjust_line(b, b.caret_y)
    while tl.size < b.caret_x
        (tl.text::Vector{text_char_terminal})[tl.size + 1] = text_char_terminal(
            uchar_t(' '), pad
        )
        tl.size += 1
    end

    return tl
end

# PORT: terminal.c rlc_open_cells
"""
Open `slots` cells at the caret, shifting the rest of the line right. Used by ICH (`\\e[<n>@`) and by a write in insert mode (IRM).
"""
@pce function rlc_open_cells(b::RlcData, tl::RlcTextLine, slots::Int)::Nothing
    # Bound tl->size by the line's physical cell capacity (which allows for combining marks), NOT by b->width: a row holding NFD
    # content can legitimately have more cells than visual columns, and clamping to b->width would trim its trailing combining
    # marks.
    cap = LINE_CELL_CAPACITY(b)
    text = tl.text::Vector{text_char_terminal}

    if tl.size + slots <= cap
        tl.size += slots
    elseif tl.size < cap
        tl.size = cap
    end
    for i in (tl.size - 1):-1:(b.caret_x + slots)
        text[i + 1] = text[i - slots + 1]
    end
end

# PORT: terminal.c rlc_trim_past_margin
"""
Content shifted past the right edge is discarded rather than wrapped. Trim any tail clusters whose visual column would fall past
b->width so the stored content matches what is visible on-screen. The walk is cluster-aware: a wide cluster's base + placeholder go
or stay together, and a base with attached combining marks is not sliced through.
"""
@pce function rlc_trim_past_margin(b::RlcData, tl::RlcTextLine)::Nothing
    vcol = 0
    keep = tl.size

    i = 0
    while i < tl.size
        next = rlc_cluster_next(tl, i)
        cw = 0
        for j in i:(next - 1)
            cw += tc_display_width((tl.text::Vector{text_char_terminal})[j + 1])
        end
        if vcol + cw > b.width
            keep = i
            break
        end
        vcol += cw
        i = next
    end
    tl.size = keep
end

# PORT: terminal.c rlc_put
@pce function rlc_put(b::RlcData, chr::Int)::Nothing
    tl = rlc_prepare_line(b, b.caret_y)
    text = tl.text::Vector{text_char_terminal}
    dw = terminal_char_cells(chr)
    @tlog("rlc_put(0x%X) entry caret_x=%d width=%d\n", chr, b.caret_x, dw)
    if dw == 0
        # Combining character: attach to the preceding base's cluster by storing in its own cell at caret_x. Pango will render base
        # + combiner as a single grapheme. If there is no preceding cell on this line (caret_x == 0 with nothing before) the
        # combiner would orphan; drop it in that case -- a real terminal typically folds such a stray mark onto an implicit space,
        # which we leave to the next base write.
        #
        # Mid-line writes (caret_x inside existing content) must NOT overwrite the cell at caret_x, because that cell's visual
        # column is unchanged by a width-0 insertion -- the combiner simply attaches to the preceding base. Shift cells right by 1
        # to make room for the combiner's own cell without destroying the content. This matches what a classic xterm does when a
        # combiner arrives at a non-end cursor: it updates the preceding glyph, leaving the cursor's cell content intact.
        b.caret_x == 0 && return nothing # orphan: no base to attach to
        # Shift only if we're writing into a cell that currently holds a BASE (or wide placeholder), not if the cell already
        # contains a combiner. The latter case is a re-render overwriting the same code point; shifting there would duplicate the
        # combiner every refresh.
        if b.caret_x < tl.size && tl.size < LINE_CELL_CAPACITY(b) &&
            !(text[b.caret_x + 1].flags.width == 0 && text[b.caret_x + 1].code != 0)
            for i in tl.size:-1:(b.caret_x + 1)
                text[i + 1] = text[i]
            end
            tl.size += 1
        end
        text[b.caret_x + 1] = text_char_terminal(chr, text_flags(b.sgr_flags; width=0))
        tl.size <= b.caret_x && (tl.size = b.caret_x + 1)
        b.link_url !== nothing && rlc_link_cells(b, tl, b.caret_x, 1)
        tl.changed = true              # |= CHG_CHANGED, one bit
        # Advance the cell index (not the visual column) so the next char doesn't overwrite this combiner. Cap at the physical line
        # capacity (a visual column can hold a base + several combiners).
        b.caret_x < LINE_CELL_CAPACITY(b) - 1 && (b.caret_x += 1)
    else
        # Wrap in terms of VISUAL columns, not cell indices. NFD content can consume multiple cells per column, so comparing
        # caret_x to b->width would wrap too early. We also use "delayed wrap": when a base lands in the last column we leave the
        # caret at vcol == width so a following combiner can still attach; the wrap happens when the next base arrives.
        cur_vcol = rlc_cell_to_vcol(tl, b.caret_x)

        # If the caret is past the right edge (pending wrap), or a wide char's second half won't fit, wrap to the next line first.
        # When wrapping for a wide char at the last column, pad that column so the rendered glyph and the cell array stay in sync.
        if (cur_vcol >= b.width || (dw == 2 && cur_vcol + 1 >= b.width)) && !b.autowrap
            # DECAWM is off: the character goes into the last column, over whatever is there, and the caret stays with it.
            b.caret_x = rlc_vcol_to_cell(tl, b.width > dw ? b.width - dw : 0)
            tl = rlc_prepare_line(b, b.caret_y)
        elseif cur_vcol >= b.width || (dw == 2 && cur_vcol + 1 >= b.width)
            if dw == 2 && cur_vcol < b.width && b.caret_x < LINE_CELL_CAPACITY(b)
                text[b.caret_x + 1] = text_char_terminal(
                    uchar_t(' '), text_flags(b.sgr_flags; width=1)
                )
                tl.size <= b.caret_x && (tl.size = b.caret_x + 1)
                tl.changed = true      # |= CHG_CHANGED, one bit
            end
            b.lines[b.caret_y + 1].softreturn = true
            b.caret_x = 0
            rlc_caret_down(b, 1)
            tl = rlc_prepare_line(b, b.caret_y)
        end

        # Insert mode (IRM, \e[4h): open the cells this character needs and push the rest of the row right rather than writing over
        # it. What is pushed past the right edge is discarded, not wrapped. A combining mark is not a new cluster and takes no
        # column, so it does not open a cell -- the width-0 branch above already makes room for it.
        b.insert_mode && rlc_open_cells(b, tl, dw == 2 ? 2 : 1)

        text = tl.text::Vector{text_char_terminal}
        text[b.caret_x + 1] = text_char_terminal(chr, text_flags(b.sgr_flags; width=dw))
        tl.size <= b.caret_x && (tl.size = b.caret_x + 1)

        if dw == 2
            # Wide character: place a zero-code placeholder in the next column so that the cell array stays aligned with visual
            # columns.
            text[b.caret_x + 2] = text_char_terminal(0, text_flags(b.sgr_flags; width=0))
            tl.size <= b.caret_x + 1 && (tl.size = b.caret_x + 2)
        end

        b.insert_mode && rlc_trim_past_margin(b, tl)

        b.link_url !== nothing && rlc_link_cells(b, tl, b.caret_x, dw == 2 ? 2 : 1)

        tl.changed = true              # |= CHG_CHANGED, one bit
        # Advance caret_x by the character's cell width directly -- do NOT go through the visual-column motion of
        # rlc_cursor_forward, which skips zero-width cells and would double-advance for wide chars whose placeholder is 0-width. We
        # DO NOT skip existing combining marks following the new base: when a client re-echoes a grapheme cluster (e.g. libedit
        # re-writing a base to move the cursor), it sends base + combiners in sequence. Skipping here would advance past a combiner
        # that the very next rlc_put is about to re-write, causing that write to land one cell too far right and clobber the
        # following cluster's base. Do NOT wrap here either: delayed wrap above handles the end-of-line transition on the next
        # base, which lets a trailing combiner still attach to this base.
        b.caret_x += dw
        # no delayed wrap: the caret stays
        !b.autowrap && rlc_cell_to_vcol(tl, b.caret_x) > b.width - 1 &&
            (b.caret_x = rlc_vcol_to_cell(tl, b.width - 1))
        b.changed |= CHG_CARET
    end
    b.last_char = chr                  # what REP repeats
    @tlog("rlc_put exit  caret_x=%d size=%d\n", b.caret_x, tl.size)
end

# PORT: terminal.c rlc_insert
@pce function rlc_insert(b::RlcData, chr::Int)::Nothing
    tl = rlc_prepare_line(b, b.caret_y)
    dw = uchar_display_width(chr)
    @tlog(
        "rlc_insert(0x%X) entry caret_x=%d width=%d size=%d\n", chr, b.caret_x, dw, tl.size
    )
    cap = LINE_CELL_CAPACITY(b)

    rlc_open_cells(b, tl, dw == 2 ? 2 : 1)
    text = tl.text::Vector{text_char_terminal}
    text[b.caret_x + 1] = text_char_terminal(chr, text_flags(b.sgr_flags; width=dw))
    if dw == 2 && b.caret_x + 1 < cap
        text[b.caret_x + 2] = text_char_terminal(0, text_flags(b.sgr_flags; width=0))
    end
    rlc_trim_past_margin(b, tl)
    tl.changed = true                  # |= CHG_CHANGED, one bit
end

# PORT: terminal.c rlc_delete_chars
@pce function rlc_delete_chars(b::RlcData, count::Int)::Nothing
    tl = rlc_prepare_line(b, b.caret_y)
    # (C traces the first 16 cells of the line here)
    @tlog(
        "rlc_delete_chars(count=%d) entry caret_x=%d size=%d\n", count, b.caret_x, tl.size
    )
    # ANSI DCH takes a VISUAL COLUMN count. Snap the caret back to the start of its grapheme cluster (in case it lands on a
    # combining mark or a wide-char right-half placeholder) so the erase begins at a cluster boundary.
    cx = rlc_snap_start(tl, b.caret_x)
    @tlog("  rlc_snap_start(%d) -> %d\n", b.caret_x, cx)

    # Walk forward `count` visual columns, accumulating the number of cells to delete. A cluster's visual width is the SUM of
    # per-cell display widths: 1 for a narrow base, 2 for a wide base (its cell contributes 1 plus the placeholder cell's 1), 0 for
    # any trailing combining marks. Using only the base cell's width would count a wide cluster as 1 column and leave the
    # placeholder behind.
    text = tl.text::Vector{text_char_terminal}
    del_cells = 0
    p = cx
    while count > 0 && p < tl.size
        next = rlc_cluster_next(tl, p)
        cluster_vcols = 0
        for i in p:(next - 1)
            cluster_vcols += tc_display_width(text[i + 1])
        end
        cluster_vcols == 0 && (cluster_vcols = 1) # stray combiner: count as 1
        del_cells += next - p
        count -= cluster_vcols
        p = next
    end

    del_cells > tl.size - cx && (del_cells = tl.size - cx)
    tl.size -= del_cells
    for i in cx:(tl.size - 1)
        text[i + 1] = text[i + del_cells + 1]
    end

    # If we snapped caret back to cluster start, reflect that in the terminal's caret position.
    b.caret_x = cx

    tl.changed = true                  # |= CHG_CHANGED, one bit
    @tlog(
        "rlc_delete_chars exit  caret_x=%d size=%d del_cells=%d\n",
        b.caret_x,
        tl.size,
        del_cells
    )
end

# ── LINKS ON LINES ──────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_check_links
"C compares the link flags of the cells with the hrefs of the line under `_DEBUG` only, which is not defined here."
@pce function rlc_check_links(tl::RlcTextLine)::Nothing
end

# PORT: terminal.c rlc_add_link
@pce function rlc_add_link(
    tl::RlcTextLine, link::AbstractVector{uchar_t}, start::Int, len::Int, autolink::Bool
)::href
    copy = Vector{uchar_t}(undef, ucslen(link) + 1)
    ucscpy(copy, link)
    hr = href(copy, start, len, autolink, tl.links)
    tl.links = hr
    return hr
end

# PORT: terminal.c rlc_link_start
"""
An OSC 8 hyperlink is a _state_ rather than a self contained sequence: everything written between `ESC ] 8 ; <params> ; <URL> ST` and
the same sequence with an empty URL belongs to the link. That includes the SGR sequences a colouring client such as ripgrep emits
inside the label, so we cannot collect the label as text. Instead, rlc_put() adds the cells it writes to the link while it is open.
"""
@pce function rlc_link_start(b::RlcData, url::AbstractVector{uchar_t})::Nothing
    copy = Vector{uchar_t}(undef, ucslen(url) + 1)
    ucscpy(copy, url)
    b.link_url = copy
    b.sgr_flags = text_flags(b.sgr_flags; link=true)
end

# PORT: terminal.c rlc_link_end
@pce function rlc_link_end(b::RlcData)::Nothing
    b.link_url = nothing
    b.sgr_flags = text_flags(b.sgr_flags; link=false)
end

# PORT: terminal.c rlc_link_cells
"""
Add `len` cells starting at `start` of `tl` to the open link. The href of the previous write is the head of the line's list, so a run
of characters extends a single href. Moving to a new line, jumping the caret or a new URL starts a new one.
"""
@pce function rlc_link_cells(b::RlcData, tl::RlcTextLine, start::Int, len::Int)::Nothing
    hr = tl.links
    url = b.link_url::Vector{uchar_t}

    if hr !== nothing && !hr.autolink && hr.start + hr.length == start &&
        ucscmp(hr.link, url) == 0
        hr.length += len
    else
        rlc_add_link(tl, url, start, len, false)
    end
end

# PORT: terminal.c rlc_href_continued
"""
A link that wraps has an href on each line it covers. Find the href on the line before (dir < 0) or after (dir > 0) `line[]` that
continues `hr` across the soft return, updating `line`, or NULL.
"""
@pce function rlc_href_continued(
    b::RlcData, line::Ref{Int}, hr::href, dir::Int
)::Union{Nothing, href}
    tl = b.lines[line[] + 1]

    if dir < 0
        (hr.start != 0 || line[] == b.first) && return nothing
        l = PrevLine(b, line[])
        pl = b.lines[l + 1]
        pl.softreturn || return nothing
        h = pl.links
        while h !== nothing
            if h.start + h.length == pl.size && ucscmp(h.link, hr.link) == 0
                line[] = l
                return h
            end
            h = h.next
        end
    else
        (!tl.softreturn || hr.start + hr.length != tl.size || line[] == b.last) &&
            return nothing
        l = NextLine(b, line[])
        h = b.lines[l + 1].links
        while h !== nothing
            if h.start == 0 && ucscmp(h.link, hr.link) == 0
                line[] = l
                return h
            end
            h = h.next
        end
    end

    return nothing
end

# PORT: terminal.c rlc_href_armed
"""
True if `hr` on `line` is part of the hovered link: the href under the mouse or one that continues it on the lines it wraps over.
"""
@pce function rlc_href_armed(b::RlcData, line::Int, hr::Union{Nothing, href})::Bool
    b.armed_href === nothing && return false

    for dir in (-1, 1)
        l = Ref(line)

        h = hr
        while h !== nothing
            h === b.armed_href && return true
            h = rlc_href_continued(b, l, h, dir)
        end
    end

    return false
end

# ── SAVED SCREEN SUPPORT ────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_shift_up
"""
Handle scrolling up on a cursor down in saved-screen-mode. In that case we do not push the lines to the saved lines, but we simply
remove them.
"""
@pce function rlc_shift_up(b::RlcData, shift::Int)::Nothing
    rlc_scroll_region(b, rlc_region_start(b), -shift)
end

# PORT: terminal.c rlc_destroy_saved_line
@pce function rlc_destroy_saved_line(b::RlcData, tl::RlcTextLine)::Nothing
    tl.text = nothing
    links = tl.links
    links !== nothing && rlc_free_links(b, links)
end

# PORT: terminal.c rlc_destroy_saved_screen
@pce function rlc_destroy_saved_screen(b::RlcData)::Nothing
    tls = b.saved.lines

    if tls !== nothing
        count = b.saved.height
        b.saved.lines = nothing
        b.saved.height = 0
        for i in 0:(count - 1)
            rlc_destroy_saved_line(b, tls[i + 1])
        end
    end
end

# PORT: terminal.c rlc_copy_line
@pce function rlc_copy_line(dst::RlcTextLine, src::RlcTextLine)::Nothing
    copy_text_line!(dst, rlc_text_line())
    if src.size != 0
        dst.text = (src.text::Vector{text_char_terminal})[1:(src.size)]
        dst.size = src.size
        dst.changed = false
        dst.adjusted = true            # the copy holds exactly `size` cells
        dst.softreturn = src.softreturn
    end
    dst.eol_erased = src.eol_erased    # the background colour erase of
    dst.eol_flags = src.eol_flags      # the tail is part of the line
    links = src.links
    links !== nothing && (dst.links = rlc_copy_links(links))
end

# PORT: terminal.c rlc_save_screen
"""
Save the window the alternate screen takes over.

What the application takes over is the rows of the window; what it writes over is the lines under them, and those are not the same
number: a closed fold hides lines the window does not show and the erase below takes them away with the rest. So the span is measured
in rows and saved in lines. Saving `window_size` lines instead gave back what the folds hid and dropped the rows below it, which is
the screen a `help/0` left behind on a session with a folded command on it.

The blocks that name these lines stay: rlc_erase_display() does not sweep them while the alternate screen is up, so their anchors
name the same slots again once the lines come back and the folds close again.

The walk stops at the last line of the buffer, which is a line like any other and on the screen with the rest: counting to it and not
saving it dropped the text a client had written without a newline after it, which is the prompt of the session `less` was started
from.
"""
@pce function rlc_save_screen(b::RlcData)::Nothing
    rlc_destroy_saved_screen(b)
    end_ = rlc_view_add(b, b.window_start, b.window_size)
    lines = rlc_count_lines(b, b.window_start, end_)
    end_ == b.last && (lines += 1)
    b.saved.height = lines
    saved = rlc_text_line[rlc_text_line() for _ in 1:lines]
    b.saved.lines = saved
    b.saved.caret_x = b.caret_x
    b.saved.caret_y = rlc_count_lines(b, b.window_start, b.caret_y)
    src = b.window_start
    for i in 0:(lines - 1)
        rlc_copy_line(saved[i + 1], b.lines[src + 1])
        src = NextLine(b, src)
    end
end

# PORT: terminal.c rlc_restore_screen
@pce function rlc_restore_screen(b::RlcData)::Nothing
    tls = b.saved.lines

    if tls !== nothing
        line = b.window_start
        count = b.saved.height
        b.saved.lines = nothing
        b.saved.height = 0

        for i in 0:(count - 1)
            if i < b.height - 1        # it came out of the ring, so it fits; only a shrink could not
                rlc_free_line(b, line)
                nl = b.lines[line + 1]
                copy_text_line!(nl, tls[i + 1])
                nl.line_no = line
                nl.changed = true      # CHG_CHANGED
                if nl.size > b.width   # TODO: we should re-flush
                    nl.size = b.width
                    nl.softreturn = false
                    nl.adjusted = false # the buffer is still the old size
                    rlc_adjust_line(b, line)
                end
                line = NextLine(b, line)
            else
                rlc_destroy_saved_line(b, tls[i + 1])
            end
        end

        # The last line saved is the last line of the buffer: its text came back with the rest, so it is not freed here.
        if rlc_count_lines(b, b.window_start, b.last) < count - 1
            b.last = rlc_add_lines(b, b.window_start, count - 1)
        end
        b.caret_x = Bounds(b.saved.caret_x, 0, b.width - 1)
        b.caret_y = rlc_add_lines(b, b.window_start, Bounds(b.saved.caret_y, 0, count - 1))
        # the folds close again over the lines that came back; a block below the window, whose lines the erase took away, goes
        rlc_sweep_blocks(b)
    end
end

# ── ANSI MODES ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_set_ansi_mode
"Set/clear an ANSI mode: CSI <n> h and CSI <n> l, without the `?` that marks the DEC private modes below."
@pce function rlc_set_ansi_mode(b::RlcData, mode::Int, set::Bool)::Nothing
    if mode == 4                       # IRM: insert/replace mode
        b.insert_mode = set
    else
        @DEBUG NAME_term Cprintf("stub: ANSI mode %d %s\n", mode, set ? "set" : "reset")
    end
end

# ── DEC PRIVATE MODES ───────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_set_dec_mode
"Set/clear DEC private modes."
@pce function rlc_set_dec_mode(b::RlcData, mode::Int)::Nothing
    if mode == 1
        b.app_escape = true
    elseif mode == 5
        # DECSCNM: reverse video. Used by terminfo's `flash', which sets and clears it around a delay; we take the set as the
        # flash itself
        sendPCE(b.object, NAME_flash)
    elseif mode == 7                   # DECAWM: wrap at the margin
        b.autowrap = true
    elseif mode == 12
        @DEBUG NAME_term Cprintf("stub: enable blinking cursor\n")
    elseif mode == 25
        b.hide_caret = false
        changed_caret(b)
    elseif mode == 9 ||                # X10: presses only
        mode == 1000 ||            # VT200: presses and releases
        mode == 1002 ||            # ... and drags
        mode == 1003               # ... and motion without buttons
        b.mouse_tracking = mode        # see rlc_mouse_event()
    elseif mode == 1005 ||             # coordinates as UTF-8
        mode == 1006 ||            # SGR
        mode == 1015               # urxvt
        b.mouse_encoding = mode        # see rlc_mouse_report()
    elseif mode == 1004
        b.focus_inout_events = true
    elseif mode == 1007                # alternate scroll, see rlc_alt_scroll()
        b.alt_scroll = true
    elseif mode == 1049
        # Ignore it while the alternate screen is already up, as xterm does. Saving again would save the alternate screen over the
        # normal one, which is then gone for good.
        if !rlc_alt_screen(b)
            # The lines an application replaces leave the ring, so there is nothing left for a running search to find or scroll
            # to.
            rlc_isearching(b) && endIsearchTerminalImage(b.object, OFF)
            rlc_drop_selection(b)      # its text goes as well (SYNC 11.0.4: 7878165cc)
            rlc_save_screen(b)
            rlc_erase_display(b)
        end
    elseif mode == 2004
        b.bracketed_paste_mode = true
        b.prompt_marks = false         # until this prompt marks itself
        b.input_active = false
        b.input_continued = false
    else
        @DEBUG NAME_term Cprintf("Set unknown DEC private mode %d\n", mode)
    end
end

# PORT: terminal.c rlc_clear_dec_mode
@pce function rlc_clear_dec_mode(b::RlcData, mode::Int)::Nothing
    if mode == 1
        b.app_escape = false
    elseif mode == 5                   # DECSCNM: see rlc_set_dec_mode()
    elseif mode == 7                   # DECAWM
        b.autowrap = false
    elseif mode == 12
        @DEBUG NAME_term Cprintf("stub: enable static cursor\n")
    elseif mode == 25
        b.hide_caret = true
        changed_caret(b)
    elseif mode == 9 || mode == 1000 || mode == 1002 || mode == 1003
        # We keep the tracking mode and the encoding as one value each rather than as a flag per mode. Clearing one that is not in
        # effect is then a no-op, which is what an application that turns off 1000, 1002 and 1003 together expects to happen.
        b.mouse_tracking == mode && (b.mouse_tracking = 0)
    elseif mode == 1005 || mode == 1006 || mode == 1015
        b.mouse_encoding == mode && (b.mouse_encoding = 0)
    elseif mode == 1004
        b.focus_inout_events = false
    elseif mode == 1007
        b.alt_scroll = false
    elseif mode == 1049
        # Only when there is a screen to come back to. Erasing first and finding nothing saved leaves the window blank with nothing
        # that can bring it back, which is what a stray or repeated rmcup did: one comes out of a pseudo console as its client goes
        # away.
        if rlc_alt_screen(b)
            rlc_drop_selection(b)      # made over the application's text (SYNC 11.0.4: 7878165cc)
            rlc_erase_display(b)
            rlc_restore_screen(b)
        end
    elseif mode == 2004
        b.bracketed_paste_mode = false
    else
        @DEBUG NAME_term Cprintf("Clear unknown DEC private mode %d\n", mode)
    end
end
