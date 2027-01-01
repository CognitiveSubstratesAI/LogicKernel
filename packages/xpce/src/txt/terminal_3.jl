# ORIGINAL: lines 3467-4987 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: class
# terminal_block, the tables of class terminal_image, string functions, typed characters, the selection, from pixels to cells.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── SEMANTIC BLOCKS ─────────────────────────────────────────────────────────────────────────────────────

# A terminal_block is what the OSC 133 marks of one command add up to: the prompt (`A'), the line the user edited (`B'), the
# output of running it (`C') and the end of that output (`D', or the prompt after it). ->prompt_mark builds them; they hang in
# <-blocks of the terminal in the order they were made.
#
# A block outlives the marks it was made from but not the text it points at. Its anchors are ring positions, which say nothing
# once the line they name has been recycled, so rlc_expire_blocks() clears an anchor as its line leaves the scroll-back and lets
# go of the block once nothing of it is left. What remains is checked rather than trusted: every method that needs text asks
# block_range() first.

# PORT: terminal.c rlc_new_anchors
@pce function rlc_new_anchors()::RlcAnchors
    a = rlc_anchors()

    a.prompt_line = a.prompt_char = ANCHOR_NONE
    a.input_line = a.input_char = ANCHOR_NONE
    a.output_line = a.output_char = ANCHOR_NONE
    a.end_line = a.end_char = ANCHOR_NONE
    a.continued = false
    a.cont_char = ANCHOR_NONE
    a.hidden_lines = 0

    return a
end

# PORT: terminal.c initialiseTerminalBlock
@pce function initialiseTerminalBlock(tb::TerminalBlock, ti::TerminalImage)::status
    @assign tb terminal ti
    @assign tb id ZERO
    @assign tb folded OFF
    @assign tb running OFF
    tb.anchors = rlc_new_anchors()

    return SUCCEED
end

# PORT: terminal.c unlinkTerminalBlock
@pce function unlinkTerminalBlock(tb::TerminalBlock)::status
    tb.anchors = nothing
    @assign tb terminal NIL

    return SUCCEED
end

# PORT: terminal.c block_data
"The buffer a block belongs to, or NULL once it has been detached from its terminal. Everything below starts here."
@pce function block_data(tb::TerminalBlock)::Union{Nothing, RlcData}
    notNil(tb.terminal) && tb.anchors !== nothing && return tb.terminal.data

    return nothing
end

# PORT: terminal.c block_anchor
@pce function block_anchor(b::RlcData, line::Int)::Bool
    return line != ANCHOR_NONE && rlc_between(b, b.first, b.last, line)
end

# PORT: terminal.c block_range
"""
The lines a block covers, as a pair of ring positions. `what` names the part: the command the user typed, the output it produced, or
both with the prompt in front. A mark that never arrived -- the output of a command still running, the prompt of a read that printed
none -- is taken to reach to the caret, which is where the client is writing.
"""
@pce function block_range(
    tb::TerminalBlock, what::Name, sl::Ref{Int}, sc::Ref{Int}, el::Ref{Int}, ec::Ref{Int}
)::Bool
    b = block_data(tb)

    b === nothing && return false
    a::RlcAnchors = tb.anchors

    if what == NAME_command
        block_anchor(b, a.input_line) || return false
        sl[] = a.input_line
        sc[] = a.input_char
    elseif what == NAME_output
        block_anchor(b, a.output_line) || return false
        sl[] = a.output_line
        sc[] = a.output_char
    else                               # NAME_all
        if block_anchor(b, a.prompt_line)
            sl[] = a.prompt_line
            sc[] = a.prompt_char
        elseif block_anchor(b, a.input_line)
            sl[] = a.input_line        # a read that printed no prompt
            sc[] = a.input_char
        else
            return false
        end
    end

    # An anchor that was recorded and has since gone -- its line erased by ED 2, or pushed out of the scroll-back -- is not the
    # same as one that never arrived. The first means the block can no longer say where it ends, and nothing may be read from
    # it; only the second, a command still running, reaches to where the client is writing.
    endl = what == NAME_command ? a.output_line : a.end_line
    endl != ANCHOR_NONE && !block_anchor(b, endl) && return false

    if what == NAME_command
        if block_anchor(b, a.output_line)
            # The output begins where the line the user entered ended, which is the start of the line below it: the client echoed
            # the return that entered it. What was typed stops short of that break.
            if a.output_char == 0 && a.output_line != b.first
                el[] = PrevLine(b, a.output_line)
                ec[] = b.lines[el[] + 1].size
            else
                el[] = a.output_line
                ec[] = a.output_char
            end
        else                           # still being edited
            el[] = b.caret_y
            ec[] = b.caret_x
        end
    else
        if block_anchor(b, a.end_line)
            el[] = a.end_line
            ec[] = a.end_char
        else                           # still running
            el[] = b.caret_y
            ec[] = b.caret_x
        end
    end

    return true
end

# PORT: terminal.c block_index
"""
The marks as indices in the flat character space of the terminal, so that a block composes with <-contents, <-find, ->selection and
->scroll_to. <-id is the handle that outlives them.
"""
@pce function block_index(tb::TerminalBlock, line::Int, chr::Int)::PceInt
    b = block_data(tb)
    len, pos = Ref(0), Ref(rlc_pos[])

    (b === nothing || !block_anchor(b, line)) && return nothing
    rlc_buffer_text(b, len, pos) === nothing && return nothing

    i = rlc_index_at(pos[], len[], line, chr)

    i < 0 && return nothing

    return toInt(i)
end

# PORT: terminal.c getPromptTerminalBlock
@pce function getPromptTerminalBlock(tb::TerminalBlock)::PceInt
    a = tb.anchors

    return a !== nothing ? block_index(tb, a.prompt_line, a.prompt_char) : nothing
end

# PORT: terminal.c getInputTerminalBlock
@pce function getInputTerminalBlock(tb::TerminalBlock)::PceInt
    a = tb.anchors

    return a !== nothing ? block_index(tb, a.input_line, a.input_char) : nothing
end

# PORT: terminal.c getOutputTerminalBlock
@pce function getOutputTerminalBlock(tb::TerminalBlock)::PceInt
    a = tb.anchors

    return a !== nothing ? block_index(tb, a.output_line, a.output_char) : nothing
end

# PORT: terminal.c getEndTerminalBlock
@pce function getEndTerminalBlock(tb::TerminalBlock)::PceInt
    a = tb.anchors

    return a !== nothing ? block_index(tb, a.end_line, a.end_char) : nothing
end

# PORT: terminal.c block_text
"The text of the block. Lines are separated by a single newline, as <-contents does."
@pce function block_text(
    tb::TerminalBlock, what::Name, sep::String
)::Union{Nothing, Vector{uchar_t}}
    b = block_data(tb)
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)
    skip = 0

    block_range(tb, what, sl, sc, el, ec) || return nothing

    # The command of an input the client collected over several lines has a continuation prompt down its left-hand side. Those
    # belong to the client rather than to what was typed, so they are read over: what comes back is the command. `all' keeps
    # them: it is what the window shows.
    if what == NAME_command && tb.anchors.cont_char != ANCHOR_NONE
        skip = tb.anchors.cont_char
    end

    return rlc_read_from_window(b, sl[], sc[], el[], ec[], sep, skip)
end

# PORT: terminal.c getContentTerminalBlock
@pce function getContentTerminalBlock(
    tb::TerminalBlock, what::Name
)::Union{Nothing, StringObj}
    isDefault(what) && (what = NAME_output)

    text = block_text(tb, what, "\n")
    if text !== nothing
        str = TCHAR2String(text)

        if str !== nothing
            pushAnswerObject(str)
            return str
        end
    end

    return nothing
end

# PORT: terminal.c selectTerminalBlock
@pce function selectTerminalBlock(tb::TerminalBlock, what::Name)::status
    b = block_data(tb)
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    isDefault(what) && (what = NAME_output)
    block_range(tb, what, sl, sc, el, ec) || return FAIL

    rlc_set_selection(b, sl[], sc[], el[], ec[])
    reportSelectionTerminalImage(tb.terminal)

    return SUCCEED
end

# PORT: terminal.c copyTerminalBlock
"""
Copy goes by the text of the block rather than by the region of the screen it covers, which is what ->select makes the selection: the
continuation prompts of a command collected over several lines are on the screen but were never typed, and a copy of the command is
for handing back to something that will read it.
"""
@pce function copyTerminalBlock(tb::TerminalBlock, what::Name, which::Name)::status
    isDefault(what) && (what = NAME_output)
    text = block_text(tb, what, "\n")
    text === nothing && return FAIL

    str = TCHAR2String(text)
    str === nothing && return FAIL

    d = CurrentDisplay(tb.terminal)

    addCodeReference(str)
    if isDefault(which)
        rc = sendPCE(d, NAME_copy, str)
    else
        rc = sendPCE(d, NAME_selection, which, str)
    end
    considerPreserveObject(str)

    return rc
end

# PORT: terminal.c scrollToTerminalBlock
@pce function scrollToTerminalBlock(tb::TerminalBlock)::status
    i = getPromptTerminalBlock(tb)
    i === nothing && (i = getInputTerminalBlock(tb))
    i === nothing && return FAIL

    return sendPCE(tb.terminal, NAME_scrollTo, i)
end

# Folding hides the output of a command from the display. It is a property of the view rather than of the text: <-contents,
# <-find and ->select_all keep seeing what a fold hides, and only the paint loop and the geometry feeding it skip it. See
# rlc_view_next(). The lines carry the answer as a bit each. Those bits are a cache of what the blocks say; rlc_restamp_folds()
# writes them, and everything that moves lines about calls it afterwards rather than trying to keep them up to date.

# PORT: terminal.c foldedTerminalBlock
@pce function foldedTerminalBlock(tb::TerminalBlock, folded::BoolObj)::status
    b = block_data(tb)
    head, from, to = Ref(0), Ref(0), Ref(0)

    tb.folded == folded && return SUCCEED

    if isOn(folded)
        # the application owns the window
        (b === nothing || rlc_alt_screen(b)) && return FAIL
        # still running, or nothing to hide
        rlc_fold_lines(b, tb, head, from, to) || return FAIL
    end

    at_end = b !== nothing && rlc_view_count(b, b.window_start, b.last) < b.window_size

    @assign tb folded folded

    if b !== nothing
        rlc_restamp_folds(b)
        rlc_keep_end_in_view(b, at_end)
        b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
        rlc_request_redraw(b)
    end

    return SUCCEED
end

# PORT: terminal.c foldTerminalBlock
@pce function foldTerminalBlock(tb::TerminalBlock)::status
    return foldedTerminalBlock(tb, ON)
end

# PORT: terminal.c unfoldTerminalBlock
@pce function unfoldTerminalBlock(tb::TerminalBlock)::status
    return foldedTerminalBlock(tb, OFF)
end

# PORT: terminal.c toggleFoldTerminalBlock
@pce function toggleFoldTerminalBlock(tb::TerminalBlock)::status
    return foldedTerminalBlock(tb, isOn(tb.folded) ? OFF : ON)
end

# ── REMOVING ────────────────────────────────────────────────────────────────────────────────────────────

# Taking a command out of the buffer altogether: the lines it covers go and the text under them moves up into the gap. Everything
# that names a line by its place in the ring has to be told. The selection and an incremental search are ended rather than
# followed -- what they were on may be what is going -- and the caret, the window and the marks of every other command are moved
# with the text.

# PORT: terminal.c rlc_block_lines
"""
The lines a block covers: from the line its command starts on to the last line of its output. `D` lands on the line the prompt after
it goes on, which belongs to that prompt and not to this command.
"""
@pce function rlc_block_lines(
    b::RlcData, tb::TerminalBlock, fromp::Ref{Int}, top::Ref{Int}
)::Bool
    fromr, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    (isOn(tb.running) || !block_range(tb, NAME_all, fromr, sc, el, ec)) && return false
    block_anchor(b, tb.anchors.end_line) || return false # it has not finished

    from = rlc_logical_start(b, fromr[])
    top[] = ec[] == 0 ? PrevLine(b, el[]) : el[]
    fromp[] = from

    return rlc_count_lines(b, b.first, from) <= rlc_count_lines(b, b.first, top[])
end

# PORT: terminal.c rlc_position_after_removal
"""
Where a ring position ends up once the lines `from`..`to` are gone: one below the range moves up with the text, one above it does not
move at all, and one inside it has nothing left to name.
"""
@pce function rlc_position_after_removal(
    b::RlcData, from::Int, to::Int, n::Int, line::Int
)::Int
    line == ANCHOR_NONE && return ANCHOR_NONE

    f = rlc_count_lines(b, b.first, from)
    t = rlc_count_lines(b, b.first, to)
    l = rlc_count_lines(b, b.first, line)

    l < f && return line
    l <= t && return ANCHOR_NONE

    return rlc_add_lines(b, line, -n)
end

# PORT: terminal.c rlc_mark_after_removal
"""
One mark of a block, moved with the text it named. A mark inside the range goes to the start of the line the gap closed on: that is
where what it pointed at used to be and where its neighbour now is. C passes the addresses of the two fields; here the new pair is
the result.
"""
@pce function rlc_mark_after_removal(
    b::RlcData, from::Int, to::Int, n::Int, line::Int, chr::Int
)::Tuple{Int, Int}
    line == ANCHOR_NONE && return (line, chr)

    l = rlc_position_after_removal(b, from, to, n, line)

    return l == ANCHOR_NONE ? (from, 0) : (l, chr)
end

# PORT: terminal.c rlc_delete_lines
"Take the lines `from`..`to` out of the ring. Only the lines: what names them is the caller's to put right."
@pce function rlc_delete_lines(b::RlcData, from::Int, to::Int)::Nothing
    n = rlc_count_lines(b, from, to) + 1
    below = rlc_count_lines(b, to, b.last)
    dst = from
    src = NextLine(b, to)

    for i in 0:(n - 1)                 # the text that is going
        rlc_free_line(b, rlc_add_lines(b, from, i))
    end

    for _ in 1:below                   # what was under it comes up
        copy_text_line!(b.lines[dst + 1], b.lines[src + 1])
        b.lines[dst + 1].line_no = dst
        b.lines[dst + 1].changed = true # |= CHG_CHANGED, one bit
        dst = NextLine(b, dst)
        src = NextLine(b, src)
    end

    for _ in 1:n                       # and the end falls off
        rlc_reinit_line(b, dst)
        dst = NextLine(b, dst)
    end

    b.last = rlc_add_lines(b, b.last, -n)
    b.changed |= CHG_CHANGED | CHG_CLEAR | CHG_CARET
end

# PORT: terminal.c removeTerminalBlock
@pce function removeTerminalBlock(tb::TerminalBlock)::status
    b = block_data(tb)
    fromr, tor = Ref(0), Ref(0)

    (b === nothing || rlc_alt_screen(b)) && return FAIL # the application owns the window
    rlc_block_lines(b, tb, fromr, tor) || return FAIL
    from, to = fromr[], tor[]

    n = rlc_count_lines(b, from, to) + 1

    # The line the client is writing on, and the one the caret is on, are not ours to take away.
    if rlc_position_after_removal(b, from, to, n, b.last) == ANCHOR_NONE ||
        rlc_position_after_removal(b, from, to, n, b.caret_y) == ANCHOR_NONE
        return FAIL
    end

    ti = tb.terminal
    # it may be looking at what goes
    rlc_isearching(b) && endIsearchTerminalImage(ti, OFF)
    rlc_set_selection(b, 0, 0, 0, 0)

    at_end = rlc_view_count(b, b.window_start, b.last) < b.window_size

    rlc_delete_lines(b, from, to)

    b.caret_y = rlc_position_after_removal(b, from, to, n, b.caret_y)
    b.input_line = rlc_position_after_removal(b, from, to, n, b.input_line)
    b.input_line == ANCHOR_NONE && (b.input_active = false)

    ws = rlc_position_after_removal(b, from, to, n, b.window_start)
    b.window_start = ws == ANCHOR_NONE ? from : ws
    if b.detached
        ss = rlc_position_after_removal(b, from, to, n, b.screen_start)
        b.screen_start = ss == ANCHOR_NONE ? from : ss
    end

    blocks = ti.blocks
    local cl
    @for_cell cl blocks begin
        t2 = TerminalBlock(cl.value)
        a = t2.anchors

        (a === nothing || t2 == tb) && continue
        # A mark inside the range goes to where the gap closed rather than being let go of. The one that lands there is the `D'
        # of the command before this one, which the client wrote on the line this one's prompt went on: its output now ends where
        # the text that came up to fill the gap begins.
        a.prompt_line, a.prompt_char = rlc_mark_after_removal(
            b, from, to, n, a.prompt_line, a.prompt_char
        )
        a.input_line, a.input_char = rlc_mark_after_removal(
            b, from, to, n, a.input_line, a.input_char
        )
        a.output_line, a.output_char = rlc_mark_after_removal(
            b, from, to, n, a.output_line, a.output_char
        )
        a.end_line, a.end_char = rlc_mark_after_removal(
            b, from, to, n, a.end_line, a.end_char
        )
    end

    @assign tb terminal NIL
    deleteChain(blocks, tb)

    rlc_restamp_folds(b)
    rlc_keep_end_in_view(b, at_end)    # it was showing the end; still is
    rlc_request_redraw(b)

    return SUCCEED
end

# PORT: terminal.c T_blockWhat as T_blockWhat_terminal
const T_blockWhat_terminal = "what=[{command,output,all}]"
# PORT: terminal.c T_blockCopy as T_blockCopy_terminal
const T_blockCopy_terminal = ["what=[{command,output,all}]", "which=[{primary,clipboard}]"]
# PORT: terminal.c var_terminal_block
const var_terminal_block = vardecl[
    IV(NAME_terminal, "terminal_image*", IV_GET,
        NAME_context, "Terminal it belongs to (@nil: its text is gone)"),
    IV(NAME_id, "int", IV_GET,
        NAME_context, "Handle that outlives the character indices"),
    SV(NAME_folded, "bool", IV_GET | IV_STORE, foldedTerminalBlock,
        NAME_appearance, "Its output is collapsed"),
    IV(NAME_running, "bool", IV_GET,
        NAME_status, "The command is still writing its output"),
    IV(NAME_anchors, "alien:RlcAnchors", IV_NONE,
        NAME_cache, "Where its OSC 133 marks landed")
]
# PORT: terminal.c send_terminal_block
const send_terminal_block = senddecl[
    SM(NAME_initialise, 1, "terminal=terminal_image", initialiseTerminalBlock,
        DEFAULT, "Create a block on a terminal"),
    SM(NAME_unlink, 0, nothing, unlinkTerminalBlock,
        DEFAULT, "Release the recorded positions"),
    SM(NAME_select, 1, T_blockWhat_terminal, selectTerminalBlock,
        NAME_selection, "Make this block the selection"),
    SM(NAME_copy, 2, T_blockCopy_terminal, copyTerminalBlock,
        NAME_selection, "Copy this block to the clipboard"),
    SM(NAME_scrollTo, 0, nothing, scrollToTerminalBlock,
        NAME_scroll, "Scroll the prompt of this block into view"),
    SM(NAME_fold, 0, nothing, foldTerminalBlock,
        NAME_appearance, "Hide the output of this block"),
    SM(NAME_unfold, 0, nothing, unfoldTerminalBlock,
        NAME_appearance, "Show the output of this block"),
    SM(NAME_toggleFold, 0, nothing, toggleFoldTerminalBlock,
        NAME_appearance, "Hide the output if it is shown and back"),
    SM(NAME_remove, 0, nothing, removeTerminalBlock,
        NAME_edit, "Take this command out of the buffer")
]
# PORT: terminal.c get_terminal_block
const get_terminal_block = getdecl[
    GM(NAME_prompt, 0, "int", nothing, getPromptTerminalBlock,
        NAME_indices, "Index where the prompt starts (OSC 133 A)"),
    GM(NAME_input, 0, "int", nothing, getInputTerminalBlock,
        NAME_indices, "Index where the entered line starts (OSC 133 B)"),
    GM(NAME_output, 0, "int", nothing, getOutputTerminalBlock,
        NAME_indices, "Index where its output starts (OSC 133 C)"),
    GM(NAME_end, 0, "int", nothing, getEndTerminalBlock,
        NAME_indices, "Index where its output ends (OSC 133 D)"),
    GM(NAME_content, 1, "string", T_blockWhat_terminal, getContentTerminalBlock,
        NAME_text, "New string with the text of this block")
]
# PORT: terminal.c rc_terminal_block
const rc_terminal_block = nothing
# PORT: terminal.c terminal_block_termnames
const terminal_block_termnames = [NAME_terminal]

# PORT: terminal.c terminal_block_decls
const terminal_block_decls = @ClassDecl var_terminal_block send_terminal_block get_terminal_block rc_terminal_block 1 terminal_block_termnames

# PORT: terminal.c makeClassTerminalBlock
@pce function makeClassTerminalBlock(class::Class)::status
    declareClass(class, terminal_block_decls)

    return SUCCEED
end

# PORT: terminal.c block_at_position
"""
Which block a place in the buffer belongs to, if any. A place is a character index, or a point or an event to take the pixels from --
the same choice <-link offers.
"""
@pce function block_at_position(
    ti::TerminalImage, line::Int, cell::Int
)::Union{Nothing, TerminalBlock}
    b::RlcData = ti.data

    local cl
    @for_cell cl ti.blocks begin
        tb = TerminalBlock(cl.value)
        sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

        if block_range(tb, NAME_all, sl, sc, el, ec) &&
            !rlc_sel_lt(b, line, cell, sl[], sc[]) &&
            !rlc_sel_lt(b, el[], ec[], line, cell)
            return tb
        end
    end

    return nothing
end

# PORT: terminal.c getBlockAtTerminalImage
@pce function getBlockAtTerminalImage(
    ti::TerminalImage, where_::PceAny
)::Union{Nothing, TerminalBlock}
    b::RlcData = ti.data
    line, cell = Ref(0), Ref(0)

    if isInteger(where_)
        len, pos = Ref(0), Ref(rlc_pos[])
        text = rlc_buffer_text(b, len, pos)
        i = valInt(where_)

        text === nothing && return nothing
        if i >= 0 && i <= len[]
            p = rlc_pos_start(b, text, pos[], len[], i)
            line[] = p.line
            cell[] = p.cell
        else
            line[] = -1
        end
        line[] < 0 && return nothing
    else
        x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

        if instanceOfObject(where_, GD.ClassEvent)
            get_xy_event(where_, ti, ON, x, y)
        else
            pt::Point = where_
            x[] = pt.x
            y[] = pt.y
        end
        rlc_translate_mouse(b, valInt(x[]), valInt(y[]), line, cell)
    end

    return block_at_position(ti, line[], cell[])
end

# PORT: terminal.c getFoldAtTerminalImage
"""
The block whose fold marker is at a position, i.e. whether the pointer is on a triangle in the margin. What a click there acts on, and
what decides whether a popup is about the block or about the terminal.
"""
@pce function getFoldAtTerminalImage(
    ti::TerminalImage, where_::PceAny
)::Union{Nothing, TerminalBlock}
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    if instanceOfObject(where_, GD.ClassEvent)
        get_xy_event(where_, ti, ON, x, y)
    else
        pt::Point = where_
        x[] = pt.x
        y[] = pt.y
    end

    return rlc_fold_at_gutter(ti, valInt(x[]), valInt(y[]))
end

# PORT: terminal.c getBlockTerminalImage
@pce function getBlockTerminalImage(
    ti::TerminalImage, id::PceInt
)::Union{Nothing, TerminalBlock}
    local cl
    @for_cell cl ti.blocks begin
        tb = TerminalBlock(cl.value)

        tb.id == id && return tb
    end

    return nothing
end

# PORT: terminal.c foldAllTerminalImage
@pce function foldAllTerminalImage(ti::TerminalImage)::status
    local cl
    @for_cell cl ti.blocks begin
        sendPCE(cl.value, NAME_fold)
    end

    return SUCCEED
end

# PORT: terminal.c unfoldAllTerminalImage
@pce function unfoldAllTerminalImage(ti::TerminalImage)::status
    local cl
    @for_cell cl ti.blocks begin
        sendPCE(cl.value, NAME_unfold)
    end

    return SUCCEED
end

# ── Type declarations ───────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c T_initialise as T_initialise_terminal
const T_initialise_terminal = ["width=[int]", "height=[int]"]
# PORT: terminal.c T_geometry as T_geometry_terminal
const T_geometry_terminal = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: terminal.c T_scrollVertical as T_scrollVertical_terminal
const T_scrollVertical_terminal = [
    "direction={forwards,backwards,goto}", "unit={file,page,line}", "amount=int"
]
# PORT: terminal.c T_autoLink as T_autoLink_terminal
const T_autoLink_terminal = ["pattern=regex", "target=[char_array]"]
# PORT: terminal.c T_font as T_font_terminal
const T_font_terminal = [
    "font=mono_font", "bold=[mono_font]", "italic=[mono_font]", "bold_italic=[mono_font]"
]
# PORT: terminal.c T_workingDirectory as T_workingDirectory_terminal
const T_workingDirectory_terminal = ["directory=name*", "host=name*"]
# PORT: terminal.c T_promptMark as T_promptMark_terminal
const T_promptMark_terminal = ["kind={prompt,input,output,end}", "continuation=[bool]"]
# PORT: terminal.c T_sendInput as T_sendInput_terminal
const T_sendInput_terminal = ["text=char_array", "tail=[0..]"]
# PORT: terminal.c T_print as T_print_terminal
const T_print_terminal = ["start=[int]", "count=[int]"]
# PORT: terminal.c T_find as T_find_terminal
const T_find_terminal = [
    "from=int",
    "for=string",
    "times=[int]",
    "return=[{start,end}]",
    "exact_case=[bool]",
    "word=[bool]"
]
# PORT: terminal.c T_contents as T_contents_terminal
const T_contents_terminal = ["from=[int]", "size=[int]"]
# PORT: terminal.c T_selection as T_selection_terminal
const T_selection_terminal = ["from=[int]", "to=[int]"]
# PORT: terminal.c T_cellStyle as T_cellStyle_terminal
const T_cellStyle_terminal = ["column=int", "row=int"]
# PORT: terminal.c T_cellsSize as T_cellsSize_terminal
const T_cellsSize_terminal = ["cols=int", "rows=int"]

# PORT: terminal.c var_terminal_image
const var_terminal_image = vardecl[
    IV(NAME_bindings, "key_binding", IV_BOTH,
        NAME_accelerator, "key_binding table"),
    IV(NAME_font, "mono_font", IV_GET,
        NAME_appearance, "Font used to draw the string"),
    IV(NAME_boldFont, "mono_font*", IV_GET,
        NAME_appearance, "Font for bold text"),
    IV(NAME_italicFont, "mono_font*", IV_GET,
        NAME_appearance, "Font for italic text"),
    IV(NAME_boldItalicFont, "mono_font*", IV_GET,
        NAME_appearance, "Font for bold italic text"),
    SV(NAME_background, "[colour]", IV_GET | IV_STORE, backgroundTerminalImage,
        NAME_appearance, "Terminal background colour"),
    SV(NAME_selectionStyle, "[style]", IV_GET | IV_STORE, selectionStyleTerminalImage,
        NAME_appearance, "Feedback for the selection"),
    SV(NAME_isearchStyle, "style*", IV_GET | IV_STORE, isearchStyleTerminalImage,
        NAME_appearance, "Feedback for the hit of an incremental search"),
    SV(NAME_isearchOtherStyle, "style*", IV_GET | IV_STORE, isearchOtherStyleTerminalImage,
        NAME_appearance, "Feedback for its other matches on the page"),
    SV(NAME_nfdStyle, "style*", IV_GET | IV_STORE, nfdStyleTerminalImage,
        NAME_appearance, "Style for NFD grapheme clusters (@nil to disable)"),
    SV(NAME_linkStyle, "style*", IV_GET | IV_STORE, linkStyleTerminalImage,
        NAME_appearance, "Style for hyperlinks (@nil for none)"),
    SV(NAME_linkArmedStyle, "style*", IV_GET | IV_STORE, linkArmedStyleTerminalImage,
        NAME_appearance, "Style for the hyperlink under the mouse"),
    SV(NAME_foldStyle, "style*", IV_GET | IV_STORE, foldStyleTerminalImage,
        NAME_appearance, "Style for the fold marker (@nil for none)"),
    SV(NAME_ansiColours, "vector*", IV_GET | IV_STORE, ansiColoursTerminalImage,
        NAME_appearance, "The 16 ansi colours"),
    IV(NAME_armedLink, "bool", IV_GET,
        NAME_event, "Hovering a link"),
    IV(NAME_armedFold, "bool", IV_GET,
        NAME_event, "Hovering the marker of a fold"),
    IV(NAME_linkMessage, "code*", IV_BOTH,
        NAME_event, "Hovering a link"),
    IV(NAME_hoverMessage, "code*", IV_BOTH,
        NAME_event, "Called with the target and y when the hovered link changes"),
    IV(NAME_hoverLink, "name*", IV_GET,
        NAME_event, "Target of the link last reported to hover_message"),
    SV(NAME_autoLinks, "chain*", IV_GET | IV_STORE, autoLinksTerminalImage,
        NAME_event, "Patterns that turn the text they match into links"),
    IV(NAME_scrollBar, "scroll_bar*", IV_BOTH,
        NAME_event, "Associated scroll_bar"),
    SV(NAME_saveLines, "int", IV_GET | IV_STORE, saveLinesTerminalImage,
        NAME_memory, "How many lines are saved for scroll back"),
    SV(NAME_scrollPastEnd, "bool", IV_GET | IV_STORE, scrollPastEndTerminalImage,
        NAME_scroll, "Scrolling may take the last line up to the top"),
    IV(NAME_scrollOnOutput, "bool", IV_BOTH,
        NAME_scroll, "Output scrolls a view the user scrolled back"),
    IV(NAME_syntax, "syntax_table", IV_BOTH,
        NAME_language, "Description of the used syntax"),
    IV(NAME_focusFunction, "name*", IV_GET,
        NAME_event, "Method that gets the keys while it succeeds"),
    IV(NAME_searchString, "string*", IV_GET,
        NAME_search, "What the incremental search is looking for"),
    IV(NAME_selectionString, "string*", IV_GET,
        NAME_search, "Selection whose other occurrences are highlighted"),
    IV(NAME_searchDirection, "{forward,backward}", IV_GET,
        NAME_search, "Direction of the incremental search"),
    IV(NAME_searchWrappedWarned, "bool", IV_NONE,
        NAME_search, "The search reported hitting the end of the buffer"),
    SV(NAME_exactCase, "bool", IV_GET | IV_STORE, exactCaseTerminalImage,
        NAME_search, "Search is case sensitive"),
    SV(NAME_searchWord, "bool", IV_GET | IV_STORE, searchWordTerminalImage,
        NAME_search, "Search matches whole words only"),
    IV(NAME_workingDirectory, "name*", IV_GET,
        NAME_process, "Directory the client reported (OSC 7 or OSC 9;9)"),
    IV(NAME_host, "name*", IV_GET,
        NAME_process, "Host it reported that directory on (@nil: this one)"),
    IV(NAME_blocks, "chain", IV_GET,
        NAME_process, "terminal_block objects, oldest first"),
    IV(NAME_dragScrollTimer, "timer*", IV_NONE,
        NAME_scroll, "Scrolls while the selection is dragged outside"),
    IV(NAME_foregroundTimer, "timer*", IV_NONE,
        NAME_process, "Looks for a program started by a line sent"),
    IV(NAME_data, "alien:RlcData", IV_NONE,
        NAME_cache, "Line buffer and related data")
]
# PORT: terminal.c send_terminal_image
const send_terminal_image = senddecl[
    SM(NAME_initialise, 2, T_initialise_terminal, initialiseTerminalImage,
        DEFAULT, "Create terminal_image from width and height and font"),
    SM(NAME_unlink, 0, nothing, unlinkTerminalImage,
        DEFAULT, "Destroy data"),
    SM(NAME_geometry, 4, T_geometry_terminal, geometryTerminalImage,
        DEFAULT, "Change geometry"),
    SM(NAME_font, 4, T_font_terminal, fontTerminalImage,
        NAME_appearance, "Set font and its bold and italic variants"),
    SM(NAME_compute, 0, nothing, computeTerminalImage,
        NAME_repaint, "Recompute the terminal image"),
    SM(NAME_bubbleScrollBar, 1, "scroll_bar", bubbleScrollBarTerminalImage,
        NAME_scroll, "Update bubble of given scroll_bar object"),
    SM(NAME_scrollVertical, 3, T_scrollVertical_terminal, scrollVerticalTerminalImage,
        NAME_scroll, "Trap scroll_bar request"),
    SM(NAME_dragScroll, 0, nothing, dragScrollTerminalImage,
        NAME_event, "Scroll and extend the selection dragged outside"),
    SM(NAME_WantsKeyboardFocus, 0, nothing, succeedObject,
        NAME_event, "Test if ready to accept input (true)"),
    SM(NAME_event, 1, "event", eventTerminalImage,
        NAME_event, "Handle a general event"),
    SM(NAME_inputFocus, 1, "bool", inputFocusTerminalImage,
        NAME_event, "The terminal gained or lost the keyboard focus"),
    SM(NAME_typed, 1, "event", typedTerminalImage,
        NAME_event, "Process a keystroke"),
    SM(NAME_insertSelf, 1, "char", insertSelfTerminalImage,
        NAME_insert, "Insert the typed character"),
    SM(NAME_copy, 1, "which=[{primary,clipboard}]", copyTerminalImage,
        NAME_selection, "Copy selected text to clipboard or primary selection"),
    SM(NAME_paste, 1, "which=[{primary,clipboard}]", pasteTerminalImage,
        NAME_selection, "Paste content of clipboard or primary selection"),
    SM(NAME_interrupt, 0, nothing, interruptTerminalImage,
        NAME_process, "Interrupt the foreground process; fail if there is none"),
    SM(NAME_copyOrInterrupt, 0, nothing, copyOrInterruptTerminalImage,
        NAME_selection, "Copy if there is selected text; else interrupt"),
    SM(NAME_cursorEnd, 0, nothing, cursorEndTerminalImage,
        NAME_caret, "Handle 'end'-key"),
    SM(NAME_cursorHome, 0, nothing, cursorHomeTerminalImage,
        NAME_caret, "Handle 'home'-key"),
    SM(NAME_cursorPageUp, 0, nothing, cursorPageUpTerminalImage,
        NAME_caret, "Handle 'page-up'-key"),
    SM(NAME_cursorPageDown, 0, nothing, cursorPageDownTerminalImage,
        NAME_caret, "Handle 'page-down'-key"),
    SM(NAME_hasSelection, 0, nothing, hasSelectionTerminalImage,
        NAME_test, "True if the image has a non-empty selection"),
    SM(NAME_foldAll, 0, nothing, foldAllTerminalImage,
        NAME_appearance, "Hide the output of every finished command"),
    SM(NAME_unfoldAll, 0, nothing, unfoldAllTerminalImage,
        NAME_appearance, "Show the output of every command again"),
    SM(NAME_selectAll, 0, nothing, selectAllTerminalImage,
        NAME_selection, "Select all text in the buffer"),
    SM(NAME_deleteSelection, 0, nothing, deleteSelectionTerminalImage,
        NAME_selection, "Delete the selection if it is in the input"),
    SM(NAME_cut, 0, nothing, cutTerminalImage,
        NAME_selection, "Copy and delete the selection in the input"),
    SM(NAME_cuaKeyAsPrefix, 1, "event|event_id", cuaKeyAsPrefixTerminalImage,
        NAME_event, "Is ^X a prefix rather than cut?"),
    SM(NAME_selection, 2, T_selection_terminal, selectionTerminalImage,
        NAME_selection, "Make [from, to) the selection"),
    SM(NAME_scrollTo, 1, "index=int", scrollToTerminalImage,
        NAME_scroll, "Scroll the line holding index into view"),
    SM(NAME_autoLink, 2, T_autoLink_terminal, autoLinkTerminalImage,
        NAME_event, "Turn text that matches pattern into a link"),
    SM(NAME_isearchForward, 0, nothing, isearchForwardTerminalImage,
        NAME_search, "Start an incremental search towards the end"),
    SM(NAME_isearchBackward, 0, nothing, isearchBackwardTerminalImage,
        NAME_search, "Start an incremental search towards the start"),
    SM(NAME_isearchSelectionForward, 0, nothing, isearchSelectionForwardTerminalImage,
        NAME_search, "Search on from the selection towards the end"),
    SM(NAME_isearchSelectionBackward, 0, nothing, isearchSelectionBackwardTerminalImage,
        NAME_search, "Search on from the selection towards the start"),
    SM(NAME_Isearch, 1, "event", IsearchTerminalImage,
        NAME_search, "Focus function of an incremental search"),
    SM(NAME_send, 1, "text=char_array", sendTerminalImage,
        NAME_insert, "Send text to the connected process"),
    SM(NAME_clearInput, 0, nothing, clearInputTerminalImage,
        NAME_insert, "Delete the first line of a command being edited"),
    SM(NAME_sendInput, 2, T_sendInput_terminal, sendInputTerminalImage,
        NAME_insert, "Paste into the first line of a command being edited"),
    SM(NAME_insert, 1, "text=char_array", insertTerminalImage,
        NAME_insert, "Insert text at caret (moves caret)"),
    SM(NAME_print, 2, T_print_terminal, printTerminalImage,
        NAME_debug, "Print content of the window"),
    SM(NAME_windowLabel, 1, "char_array", windowLabelTerminalImage,
        NAME_label, "Called on OSC 0 <window title>"),
    SM(NAME_workingDirectory, 2, T_workingDirectory_terminal, workingDirectoryTerminalImage,
        NAME_process, "Called on OSC 7 or OSC 9;9 <directory>"),
    SM(NAME_promptMark, 2, T_promptMark_terminal, (@later promptMarkTerminalImage),
        NAME_process, "Called on OSC 133 <semantic prompt mark>"),
    SM(NAME_foregroundChanged, 0, nothing, foregroundChangedTerminalImage,
        NAME_process, "Called when <-foreground_process changed"),
    SM(NAME_checkForeground, 0, nothing, checkForegroundTerminalImage,
        NAME_process, "Send ->foreground_changed if it changed"),
    (if Sys.iswindows()
        (
            SM(NAME_launch, 1, "char_array", (@later launchTerminalImage),
                NAME_process, "Run process in the terminal"),
        )
    else
        ()
    end)...
]
# PORT: terminal.c get_terminal_image
const get_terminal_image = getdecl[
    GM(NAME_ptyName, 0, "pty=name*", nothing, getPtyNameTerminalImage,
        NAME_process, "Path name for the pty"),
    GM(NAME_foregroundProcess, 0, "int", nothing, getForegroundProcessTerminalImage,
        NAME_process, "Process group of another session owning the pty"),
    GM(NAME_ttyEcho, 0, "bool", nothing, getTtyEchoTerminalImage,
        NAME_process, "Whether the tty echoes what we send it"),
    GM(NAME_input, 0, "tuple", nothing, getInputTerminalImage,
        NAME_insert, "tuple(Text, Tail) of the command line being edited"),
    GM(NAME_foregroundDirectory, 0, "directory=name", nothing,
        getForegroundDirectoryTerminalImage,
        NAME_process, "Working directory of <-foreground_process"),
    GM(NAME_foregroundCommand, 0, "command=name", nothing,
        getForegroundCommandTerminalImage,
        NAME_process, "Program name of <-foreground_process"),
    GM(NAME_displayedCursor, 0, "cursor=cursor", nothing, getDisplayedCursorTerminalImage,
        NAME_event, "Indicate normal cursor or link"),
    GM(NAME_selected, 0, "string", nothing, getSelectedTerminalImage,
        NAME_selection, "New string with contents of selection"),
    GM(NAME_matchWord, 0, "bool", nothing, getMatchWordTerminalImage,
        NAME_search, "Whether matching asks for whole words now"),
    GM(NAME_cursorPosition, 0, "point", nothing, getCursorPositionTerminalImage,
        NAME_cursor, "Logical cursor position as point(col, row)"),
    GM(NAME_selectionStart, 0, "point", nothing, getSelectionStartTerminalImage,
        NAME_selection, "Anchor of the selection as point(col, row)"),
    GM(NAME_selectionEnd, 0, "point", nothing, getSelectionEndTerminalImage,
        NAME_selection, "Moving end of the selection as point(col, row)"),
    GM(NAME_row, 1, "string", "int", getRowTerminalImage,
        NAME_text, "Text content of visible row (0-based from top)"),
    GM(NAME_columns, 0, "int", nothing, getColumnsTerminalImage,
        NAME_dimension, "Width of the terminal in characters"),
    GM(NAME_rows, 0, "int", nothing, getRowsTerminalImage,
        NAME_dimension, "Height of the terminal in characters"),
    GM(NAME_cellsSize, 2, "size", T_cellsSize_terminal, getCellsSizeTerminalImage,
        NAME_dimension, "Size in pixels that holds cols by rows characters"),
    GM(NAME_link, 1, "name", "point|event", getURLTerminalImage,
        NAME_selected, "Hyperlink content and location"),
    GM(NAME_cellStyle, 2, "style", T_cellStyle_terminal, getCellStyleTerminalImage,
        NAME_appearance, "Style painted over a cell, if any"),
    GM(NAME_cwidth, 1, "int", "code=int", getCwidthTerminalImage,
        NAME_text, "Columns occupied by a code point in this font"),
    GM(NAME_find, 6, "index=int", T_find_terminal, getFindTerminalImage,
        NAME_search, "Search for a string"),
    GM(NAME_length, 0, "int", nothing, getLengthTerminalImage,
        NAME_search, "Number of characters in the buffer"),
    GM(NAME_contents, 2, "string", T_contents_terminal, getContentsTerminalImage,
        NAME_text, "Text of the buffer from index"),
    GM(NAME_block, 1, "terminal_block", "id=int", getBlockTerminalImage,
        NAME_process, "Block with this <-id"),
    GM(NAME_blockAt, 1, "terminal_block", "at=int|point|event", getBlockAtTerminalImage,
        NAME_process, "Block holding an index or a position"),
    GM(NAME_foldAt, 1, "terminal_block", "at=point|event", getFoldAtTerminalImage,
        NAME_process, "Block whose fold marker is at this position")
]
# PORT: terminal.c rc_terminal_image
const rc_terminal_image = classvardecl[
    RC(NAME_cursor, "cursor", "xterm",
        "Default cursor"),
    RC(NAME_linkCursor, "cursor", "pointer",
        "Default cursor when hovering a link"),
    RC(NAME_background, "colour", "ui_window_background",
        "Colour of the background"),
    RC(NAME_colour, "colour", "ui_window_foreground",
        "Colour for the foreground"),
    RC(NAME_selectionStyle, "[style]", "style(background := ui_text_selection_background)",
        "Style for <-selection"),
    RC(NAME_isearchStyle, "style*", "style(background := ui_isearch_background)",
        "Style for the hit of an incremental search (@nil: as the selection)"),
    RC(NAME_isearchOtherStyle, "style*", "style(background := ui_isearch_other_background)",
        "Style for its other matches on the page (@nil for none)"),
    RC(NAME_exactCase, "bool", "@off",
        "Incremental search is case sensitive"),
    RC(NAME_searchWord, "bool", "@off",
        "Incremental search matches whole words only"),
    RC(NAME_nfdStyle, "style*", "@nil",
        "Style for NFD grapheme clusters (default off)"),
    RC(NAME_linkStyle, "style*", "style(colour := ui_link, underline := dotted)",
        "Style for hyperlinks"),
    RC(NAME_linkArmedStyle, "style*", "style(colour := ui_link, underline := @on)",
        "Style for the hyperlink under the mouse"),
    RC(NAME_foldStyle, "style*", "style(colour := ui_fold)",
        "Style for the fold marker and its tally (@nil for none)"),
    RC(NAME_autoCopy, "bool", UXWINMAC("@on", "@off", "@off"),
        "Automatically copy selected text to the clipboard"),
    # SYNC 11.0.4: 1b6e91cae
    RC(NAME_clipboardWrite, "bool", "@on",
        "The client may set the clipboard (OSC 52)"),
    RC(NAME_saveLines, "int", "1000",
        "How many lines are saved for scroll back"),
    RC(NAME_scrollPastEnd, "bool", "@off",
        "Scrolling may take the last line up to the top of the window"),
    RC(NAME_scrollOnOutput, "bool", "@off",
        "Output scrolls a view the user scrolled back to the end"),
    RC(NAME_syntax, "[syntax_table]", "default",
        "Syntax definition"),
    RC(NAME_font, "mono_font", "tt",
        "Default font"),
    RC(NAME_boldFont, "mono_font*", "boldtt",
        "Bold font"),
    RC(NAME_italicFont, "mono_font*", "itt",
        "Italic font"),
    RC(NAME_boldItalicFont, "mono_font*", "bitt",
        "Bold italic font"),
    RC(NAME_ansiColours, "vector*",
        "vector(" *
        "colour(ansi_black),colour(ansi_red),colour(ansi_green),colour(ansi_yellow)," *
        "colour(ansi_blue),colour(ansi_magenta),colour(ansi_cyan),colour(ansi_white)," *
        "colour(ansi_bright_black),colour(ansi_bright_red),colour(ansi_bright_green),colour(ansi_bright_yellow)," *
        "colour(ansi_bright_blue),colour(ansi_bright_magenta),colour(ansi_bright_cyan),colour(ansi_bright_white)" *
        ")",
        "The ANSI colours")
]
# PORT: terminal.c terminal_image_termnames
const terminal_image_termnames = [NAME_width, NAME_height]

# PORT: terminal.c terminal_image_decls
const terminal_image_decls = @ClassDecl var_terminal_image send_terminal_image get_terminal_image rc_terminal_image 2 terminal_image_termnames

# PORT: terminal.c makeClassTerminalImage
@pce function makeClassTerminalImage(class::Class)::status
    declareClass(class, terminal_image_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTerminalImage))
    init_client_terminals()

    return SUCCEED
end

# ── STRING FUNCTIONS ────────────────────────────────────────────────────────────────────────────────────

# (rlc_malloc(), rlc_realloc() and rlc_free() stand here in C: see the rules in terminal.jl)

# PORT: terminal.c ucslen
function ucslen(s::AbstractVector{uchar_t})::Int
    len = 0
    while s[len + 1] != 0
        len += 1
    end
    return len
end

# PORT: terminal.c ucscpy
function ucscpy(dst::AbstractVector{uchar_t}, src::AbstractVector{uchar_t})::Nothing
    i = 1
    while src[i] != 0
        dst[i] = src[i]
        i += 1
    end
    dst[i] = 0
    return nothing
end

# PORT: terminal.c ucscmp
function ucscmp(s1::AbstractVector{uchar_t}, s2::AbstractVector{uchar_t})::Int
    i = 1
    while s1[i] == s2[i] && s1[i] != 0
        i += 1
    end

    return Int((s1[i] - s2[i]) % Int32) # C: an unsigned difference returned as an int
end

# PORT: terminal.c TCHAR2Name
function TCHAR2Name(str::AbstractVector{uchar_t})::Union{Nothing, Name}
    size = MAXLINE * 4
    tmp = Vector{UInt8}(undef, size)

    o = 1
    i = 1
    while str[i] != 0
        o - 1 < size - 8 || break      # for now, truncate
        o = utf8_put_char(tmp, o, str[i])
        i += 1
    end

    return UTF8ToName(String(tmp[1:(o - 1)]))
end

# PORT: terminal.c TCHAR2String
"C starts with a buffer on the stack and goes over to one that fits when the text is longer; here it fits from the start."
function TCHAR2String(str::AbstractVector{uchar_t})::Union{Nothing, StringObj}
    len = ucslen(str)
    u8 = Vector{UInt8}(undef, (len + 1) * 6)

    o = 1
    for i in 1:len
        o = utf8_put_char(u8, o, str[i])
    end

    return UTF8ToString(String(resize!(u8, o - 1)))
end

# ── HANDLE INPUT ────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c typed_char
"""
Send a typed character to the client as UTF-8. ^Z is dropped while we are our own client: it would stop the thread running this window
and nothing is left to continue it. Once a process group of another session holds the terminal the character goes through, so that a
shell started on it can suspend its jobs. A client that turned signals off wants the character as data, and then rlc_suspend_char()
reports none.
"""
@pce function typed_char(b::RlcData, chr::Int)::Nothing
    rlc_set_selection(b, 0, 0, 0, 0)

    if !rlc_client_owns_terminal(b) && (susp = rlc_suspend_char(b)) > 0 && chr == susp
        @DEBUG NAME_term Cprintf("Not sending %d: would stop the client\n", chr)
        return nothing
    end

    @DEBUG NAME_term Cprintf("Send %d to client\n", chr)
    rlc_input_to_screen(b)
    buf = Vector{UInt8}(undef, 6)
    count = utf8_put_char(buf, 1, chr) - 1
    if rlc_send(b, buf, count) != count
        Cprintf("Failed to send %d\n", chr)
    end
end

# ── CHARACTER TYPES ─────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_is_word_char
@pce function rlc_is_word_char(b::RlcData, chr::Int)::Bool
    ti::TerminalImage = b.object

    return tisalnum(ti.syntax, chr)
end

# ── SELECTION ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_sel_lt
"""
Is (l1,c1) before (l2,c2)? The lines live in a ring, so their bare indices do not order them: once it has wrapped, a line further down
the screen has the smaller index.
"""
@pce function rlc_sel_lt(b::RlcData, l1::Int, c1::Int, l2::Int, c2::Int)::Bool
    n1 = rlc_count_lines(b, b.first, l1)
    n2 = rlc_count_lines(b, b.first, l2)

    return n1 < n2 || (n1 == n2 && c1 < c2)
end

# PORT: terminal.c SelEQ
@inline SelEQ(l1::Int, c1::Int, l2::Int, c2::Int)::Bool = l1 == l2 && c1 == c2

# PORT: terminal.c rlc_min
@pce function rlc_min(b::RlcData, x::Int, y::Int)::Int
    rlc_count_lines(b, b.first, x) < rlc_count_lines(b, b.first, y) && return x

    return y
end

# PORT: terminal.c rlc_max
@pce function rlc_max(b::RlcData, x::Int, y::Int)::Int
    rlc_count_lines(b, b.first, x) > rlc_count_lines(b, b.first, y) && return x

    return y
end

# PORT: terminal.c rlc_changed_line
"C's `changed` is one bit, so only the lowest bit of `mask` counts."
@pce function rlc_changed_line(b::RlcData, i::Int, mask::Int)::Nothing
    b.lines[i + 1].changed |= mask & 0x1 != 0
end

# PORT: terminal.c rlc_set_selection
@pce function rlc_set_selection(b::RlcData, sl::Int, sc::Int, el::Int, ec::Int)::Nothing
    # Snap the endpoints to grapheme-cluster boundaries. `sc` is the inclusive start: any combining mark there logically belongs
    # to the cluster before, so move the start back to that base. `ec` is the exclusive end: any trailing combining marks of the
    # previous cluster should be included, so move the end forward past them.
    rlc_between(b, b.first, b.last, sl) && (sc = rlc_snap_start(b.lines[sl + 1], sc))
    rlc_between(b, b.first, b.last, el) && (ec = rlc_snap_end(b.lines[el + 1], ec))

    sch = rlc_min(b, sl, b.sel_start_line)
    ech = rlc_max(b, el, b.sel_end_line)
    nel = NextLine(b, el)
    nsel = NextLine(b, b.sel_end_line)
    innow = false
    insoon = false

    # find the lines that changed
    i = sch
    while true
        if i == sl
            insoon = true
            if i == b.sel_start_line
                innow = true
                if sc != b.sel_start_char ||
                    (i == el && i != b.sel_end_line) ||
                    (i == b.sel_end_line && i != el)
                    rlc_changed_line(b, i, CHG_CHANGED)
                end
            else
                rlc_changed_line(b, i, CHG_CHANGED)
            end
        elseif i == b.sel_start_line
            innow = true
            rlc_changed_line(b, i, CHG_CHANGED)
        end

        if i == b.sel_end_line
            ((i == el && ec != b.sel_end_char) || el != i) &&
                rlc_changed_line(b, i, CHG_CHANGED)
        end

        innow != insoon && rlc_changed_line(b, i, CHG_CHANGED)

        if i == nel
            insoon = false
            if i == nsel
                innow = false
            else
                rlc_changed_line(b, i, CHG_CHANGED)
            end
        elseif i == nsel
            innow = false
            rlc_changed_line(b, i, CHG_CHANGED)
        end

        i == ech && break
        i = NextLine(b, i)
    end

    # update the attributes
    b.sel_start_line = sl
    b.sel_start_char = sc
    b.sel_end_line = el
    b.sel_end_char = ec

    # ... and request a repaint, which says what to highlight as well
    rlc_request_redraw(b)
end

# PORT: terminal.c rlc_translate_mouse
@pce function rlc_translate_mouse(
    b::RlcData, x::Int, y::Int, line::Ref{Int}, chr::Ref{Int}
)::Nothing
    ln = b.window_start
    n = b.window_size                  # # lines
    x = trunc(Int, x - b.cw)           # margin

    while y > b.ch && ln != b.last && n > 0
        n -= 1
        ln = rlc_view_next(b, ln)
        y -= b.ch
    end
    line[] = ln
    tl = b.lines[ln + 1]

    # Map pixel x to the character index of the cell it is in, accounting for double-width cells. This is the same col × cw
    # geometry that paint uses, for a proportional font as well: see rlc_init_text_dimensions(). A cell owns the pixels from its
    # own column boundary up to the next one, so the leftmost pixel of a cell belongs to that cell rather than to the one before
    # it. Combining marks take no column, so the result is a cluster base or tl->size.
    col = 0                            # accumulated visual column (in cw units)
    ci = 0                             # character index
    while ci < tl.size
        w = tc_display_width((tl.text::Vector{text_char_terminal})[ci + 1])
        if w == 0                      # skip combining chars
            ci += 1
            continue
        end
        (col + w) * trunc(Int, b.cw) > x && break
        col += w
        ci += 1
    end
    chr[] = ci
end

# Move the client's caret to where the mouse points.
#
# The line being edited belongs to the client, not to us, so we cannot put the caret anywhere: we can only ask, and the request
# every line editor understands is cursor-left and cursor-right. Count the grapheme clusters between the caret and the target and
# send that many. Only inside the input being edited, so a click anywhere else still just starts a selection. Without OSC 133
# marks that is the logical line the caret is on. With them it is everything from where `B' put the start of the input to the end
# of the buffer. The caret follows the pointer for the whole gesture, as it does in an editor. And only while a line editor is
# there to understand the request: see rlc_editing_line().

# PORT: terminal.c rlc_logical_start
@pce function rlc_logical_start(b::RlcData, line::Int)::Int
    while line != b.first && b.lines[PrevLine(b, line) + 1].softreturn
        line = PrevLine(b, line)
    end

    return line
end

# PORT: terminal.c rlc_cluster_distance
"""
Grapheme clusters from (l1,c1) forward to (l2,c2). The caller guarantees both are in the input being edited and (l1,c1) comes first. A
soft wrap costs nothing, a hard line break is the newline in the input and costs a step.
"""
@pce function rlc_cluster_distance(b::RlcData, l1::Int, c1::Int, l2::Int, c2::Int)::Int
    n = 0

    while true
        tl = b.lines[l1 + 1]

        ((l1 == l2 && c1 >= c2) || n >= MAX_CLICK_MOVE) && return n

        if c1 >= tl.size               # on to the next row
            l1 == b.last && return n
            tl.softreturn || (n += 1)  # over the newline
            l1 = NextLine(b, l1)
            c1 = 0
            continue
        end

        c1 = rlc_cluster_next(tl, c1)
        n += 1
    end
end
