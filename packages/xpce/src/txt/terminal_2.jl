# ORIGINAL: lines 1366-3465 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: keys and escape
# sequences, access to links and to the selection, search, copy and paste, the input line, fonts, styles and automatic links.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: terminal.c function_key_number
"1..24 if `id` is a function key event, else 0."
@pce function function_key_number(id::PceAny)::Int
    fkeys = (
        NAME_f1, NAME_f2, NAME_f3, NAME_f4, NAME_f5, NAME_f6,
        NAME_f7, NAME_f8, NAME_f9, NAME_f10, NAME_f11, NAME_f12,
        NAME_f13, NAME_f14, NAME_f15, NAME_f16, NAME_f17, NAME_f18,
        NAME_f19, NAME_f20, NAME_f21, NAME_f22, NAME_f23, NAME_f24
    )

    for i in 1:24
        fkeys[i] == id && return i
    end

    return 0
end

# PORT: terminal.c clientOwnsKeyTerminalImage
"""
While a process group of another session owns the pty, control characters belong to that process: it is the tty line discipline, not
this window, that decides whether ^C raises a signal or is plain input. The function keys go the same way: they are epilog's debugger
keys at the prompt, but they belong to `mc`, `vim` or whatever else the user started. Page Up and Page Down go the same way, and also
while the alternate screen is up; Shift is the user's way out, as it is for the wheel. Meta combinations do not produce a control
character, so the window's own bindings keep working throughout; Ctrl+Shift is dealt with in ->typed.
"""
@pce function clientOwnsKeyTerminalImage(ti::TerminalImage, ev::EventObj)::Bool
    b::RlcData = ti.data

    if ev.id == NAME_pageUp || ev.id == NAME_pageDown
        return valInt(ev.buttons) & BUTTON_shift == 0 &&
               (rlc_alt_screen(b) || rlc_client_owns_terminal(b))
    end

    rlc_client_owns_terminal(b) || return false

    return (isInteger(ev.id) && valInt(ev.id) < 32) || function_key_number(ev.id) != 0
end

# PORT: terminal.c xterm_modifier
"""
The xterm modifier parameter: 1 plus a bit for each modifier held. Zero if none are, in which case the sequence carries no
parameter.
"""
@pce function xterm_modifier(ev::EventObj)::Int
    b = valInt(ev.buttons)
    m = 0

    b & BUTTON_shift != 0 && (m |= 0x1)
    b & BUTTON_meta != 0 && (m |= 0x2) # Alt
    b & BUTTON_control != 0 && (m |= 0x4)

    return m != 0 ? m + 1 : 0
end

# (C hands the next two a buffer to print in and gets it back; here the result is the string)
# PORT: terminal.c final_seq
"""
Keys xterm reports as a lone final character: the cursor keys (A..D) and F1..F4 (P..S). Unmodified they use SS3 in application mode
and CSI otherwise; F1..F4 always use SS3. With a modifier they are always `CSI 1 ; <mod> <final>`.
"""
@pce function final_seq(final::Int, mod::Int, app::Bool)::String
    if mod != 0
        return string(S_ESC, "[1;", mod, Char(final))
    elseif app
        return string(S_ESC, "O", Char(final))
    else
        return string(S_ESC, "[", Char(final))
    end
end

# PORT: terminal.c tilde_seq
"""
Keys xterm reports as `CSI <num> ~`: Insert, Delete, Find, Select and F5..F12. With a modifier the number is followed by `; <mod>`.
"""
@pce function tilde_seq(num::Int, mod::Int)::String
    if mod != 0
        return string(S_ESC, "[", num, ';', mod, '~')
    else
        return string(S_ESC, "[", num, '~')
    end
end

# PORT: terminal.c shifted_modifier
"""
The same modifier parameter with the shift bit set. It is 1 plus a bit per modifier, so a key that had none becomes 2 (shift alone).
"""
@pce function shifted_modifier(mod::Int)::Int
    m = mod != 0 ? mod - 1 : 0

    return (m | 0x1) + 1
end

# PORT: terminal.c typedTerminalImage
@pce function typedTerminalImage(ti::TerminalImage, ev::EventObj)::status
    chr = 0
    seq::Union{Nothing, String} = nothing # (C also keeps its length, for the one sequence with a NUL in it)
    b::RlcData = ti.data
    mod = xterm_modifier(ev)

    # An incremental search owns the keyboard until it lets go, ahead of everything below: the accelerators would fire on their
    # keys and a process on the terminal would be handed the very letters the user is typing at the window.
    if notNil(ti.focus_function)
        sendPCE(ti, ti.focus_function, ev) && return SUCCEED
        @assign ti focus_function NIL
    end

    # Command (the GUI key) and Ctrl+Shift are the window's own modifiers: they run our bindings ahead of everything below, and
    # the client never sees them. A key we have a binding for is ours even when the binding declines -- ->copy without a
    # selection must not leave Command-C to insert a `c' in whatever is reading, nor Ctrl+Shift-C to reach it as the ^C the
    # keymap made of it. Command is ours whether or not it is bound: it is not terminal input on any platform that has it.
    btns = valInt(ev.buttons)
    ours =
        btns & BUTTON_gui != 0 ||
        btns & (BUTTON_shift | BUTTON_control) == BUTTON_shift | BUTTON_control

    if ours
        bound = getFunctionKeyBinding(ti.bindings, ev) !== nothing

        typedKeyBinding(ti.bindings, ev, ti) && return SUCCEED
        (bound || btns & BUTTON_gui != 0) && return SUCCEED
    end

    !clientOwnsKeyTerminalImage(ti, ev) && typedKeyBinding(ti.bindings, ev, ti) &&
        return SUCCEED

    # Backspace or Delete with a selection in the line being edited takes the selection, as it would in any editor, rather than
    # one character next to the caret. ->delete_selection fails when the selection is elsewhere on the screen, and the key then
    # does its usual work.
    if (ev.id == NAME_BS || ev.id == NAME_DEL || ev.id == NAME_delete) &&
        sendPCE(ti, NAME_deleteSelection)
        return SUCCEED
    end

    if isInteger(ev.id)
        chr = valInt(ev.id)
        # Ctrl+Space is NUL, as in xterm: Emacs' set-mark. SDL reports it as a space with Control held, there being no `@' on
        # the key.
        chr == Int(' ') && btns & BUTTON_control != 0 && (chr = 0)
    elseif ev.id == NAME_BS
        chr = 127
    elseif ev.id == NAME_DEL
        seq = tilde_seq(3, mod)
    elseif ev.id == NAME_TAB
        # Shift+Tab is the back-tab (CBT), which xterm reports as `CSI Z' and every client that walks a form backwards reads as
        # that. A plain tab is what the shift-less key sends.
        if valInt(ev.buttons) & (BUTTON_shift | BUTTON_meta) == BUTTON_shift
            seq = mod > 2 ? string(S_ESC, "[1;", mod, 'Z') : S_ESC * "[Z" # > 2: shift and something else
        else
            chr = Int('\t')
        end
    elseif ev.id == NAME_RET
        chr = Int('\r')
    elseif ev.id == NAME_ESC
        chr = ESC
    elseif ev.id == NAME_cursorUp
        seq = final_seq(Int('A'), mod, b.app_escape)
    elseif ev.id == NAME_cursorDown
        seq = final_seq(Int('B'), mod, b.app_escape)
    elseif ev.id == NAME_cursorRight
        seq = final_seq(Int('C'), mod, b.app_escape)
    elseif ev.id == NAME_cursorLeft
        seq = final_seq(Int('D'), mod, b.app_escape)
    elseif ev.id == NAME_end           # unmodified: ->cursor_end
        seq = final_seq(Int('F'), mod, b.app_escape)
    elseif ev.id == NAME_cursorHome    # unmodified: ->cursor_home
        seq = final_seq(Int('H'), mod, b.app_escape)
    elseif ev.id == NAME_delete
        seq = tilde_seq(3, mod)
    elseif ev.id == NAME_pageUp || ev.id == NAME_pageDown
        # The unmodified keys are bound to ->cursor_page_up and ->cursor_page_down, which only get here through the binding
        # being skipped for a client that owns them. A modified one has no binding and arrives here whether or not there is a
        # client to read it; without one we scroll, as the plain key does.
        if !clientOwnsKeyTerminalImage(ti, ev)
            return sendPCE(
                ti, ev.id == NAME_pageUp ? NAME_cursorPageUp : NAME_cursorPageDown
            )
        end

        seq = tilde_seq(ev.id == NAME_pageUp ? 5 : 6, mod)
    elseif ev.id == NAME_insert
        seq = tilde_seq(2, mod)
    elseif ev.id == NAME_find          # the VT220 editing keys that are not Home and End
        seq = tilde_seq(1, mod)
    elseif ev.id == NAME_select
        seq = tilde_seq(4, mod)
    elseif ev.id == NAME_begin         # the middle of the keypad
        seq = final_seq(Int('E'), mod, b.app_escape)
    elseif (fn = function_key_number(ev.id)) != 0
        tilde = (15, 17, 18, 19, 20, 21, 23, 24) # F5..F12

        # F13..F24 are Shift+F1..F12: that is what the terminfo entry for xterm says they send (kf13=\E[1;2P ... kf24=\E[24;2~),
        # and it is what a keyboard without that second row produces for them.
        if fn > 12
            fn -= 12
            mod = shifted_modifier(mod)
        end

        if fn <= 4
            seq = final_seq(Int('P') + fn - 1, mod, true)
        else
            seq = tilde_seq(tilde[fn - 5 + 1], mod)
        end
    else
        return FAIL
    end

    # Alt sends ESC ahead of the key, as xterm's metaSendsEscape (Alt+Ctrl+Space is ESC NUL)
    if seq === nothing && btns & BUTTON_meta != 0 && chr >= 0 && chr < 128
        seq = string(S_ESC, Char(chr))
    end

    if seq !== nothing
        dropInputSelectionTerminalImage(ti)
        rlc_input_to_screen(ti.data)
        rlc_send(ti.data, seq, ncodeunits(seq))
    else
        # Typing over a selection replaces it, as it would in any editor. Only for a character that inserts itself: a control
        # key is a command, and the meta keys became a sequence above. ->delete_selection declines a selection that is not in
        # the input, so this costs nothing anywhere else on the screen. What it declines is dropped instead: the line is about
        # to look different either way.
        if chr < Int(' ') || chr == DEL || !sendPCE(ti, NAME_deleteSelection)
            dropInputSelectionTerminalImage(ti)
        end
        typed_char(ti.data, chr)
    end

    return SUCCEED
end

# PORT: terminal.c insertSelfTerminalImage
@pce function insertSelfTerminalImage(ti::TerminalImage, chr::PceInt)::status
    typed_char(ti.data, valInt(chr))

    return SUCCEED
end

# PORT: terminal.c getURLTerminalImage
@pce function getURLTerminalImage(ti::TerminalImage, from::PceAny)::Union{Nothing, Name}
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    if instanceOfObject(from, GD.ClassEvent)
        get_xy_event(from, ti, ON, x, y)
    else
        pt::Point = from
        x[] = pt.x
        y[] = pt.y
    end

    link = rlc_over_link(ti.data, valInt(x[]), valInt(y[]))
    link !== nothing && return TCHAR2Name(link)

    return nothing
end

# PORT: terminal.c getDisplayedCursorTerminalImage
@pce function getDisplayedCursorTerminalImage(ti::TerminalImage)::Union{Nothing, CursorObj}
    if isOn(ti.armed_link) || isOn(ti.armed_fold)
        return getClassVariableValueObject(ti, NAME_linkCursor)
    else
        return ti.cursor
    end
end

# PORT: terminal.c hasSelectionTerminalImage
@pce function hasSelectionTerminalImage(ti::TerminalImage)::status
    return rlc_has_selection(ti.data)
end

# PORT: terminal.c selectAllTerminalImage
@pce function selectAllTerminalImage(ti::TerminalImage)::status
    rlc_select_all(ti.data)
    reportSelectionTerminalImage(ti)
    return SUCCEED
end

# PORT: terminal.c getSelectedTerminalImage
@pce function getSelectedTerminalImage(ti::TerminalImage)::Union{Nothing, StringObj}
    sel = rlc_selection(ti.data)

    if sel !== nothing
        str = TCHAR2String(sel)
        str !== nothing && pushAnswerObject(str)
        return str
    end

    return nothing
end

# ── SEARCH ──────────────────────────────────────────────────────────────────────────────────────────────

# The methods below address the buffer as a flat sequence of characters; see the comment above rlc_buffer_text() for what an
# index is and how long it stays valid.

# PORT: terminal.c getLengthTerminalImage
@pce function getLengthTerminalImage(ti::TerminalImage)::PceInt
    len, pos = Ref(0), Ref(rlc_pos[])

    rlc_buffer_text(ti.data, len, pos) === nothing && return nothing

    return toInt(len[])
end

# PORT: terminal.c getContentsTerminalImage
@pce function getContentsTerminalImage(
    ti::TerminalImage, from::PceInt, size::PceInt
)::Union{Nothing, StringObj}
    lenp, pos = Ref(0), Ref(rlc_pos[])
    text = rlc_buffer_text(ti.data, lenp, pos)

    text === nothing && return nothing
    len = lenp[]

    f = isDefault(from) ? 0 : max(0, valInt(from))
    f > len && (f = len)
    n = isDefault(size) ? len - f : max(0, valInt(size))
    n > len - f && (n = len - f)

    text[f + n + 1] = 0
    str = TCHAR2String(@view text[(f + 1):end])
    if str !== nothing
        pushAnswerObject(str)
        return str
    end

    return nothing
end

# PORT: terminal.c getFindTerminalImage
"""
Search for a string, as text_buffer<-find does and with the same defaults: the search is case sensitive, ignores word boundaries and
reports the end of a match going forwards and its start going back. `from` outside the buffer is clamped to the nearest end. Fails if
there is no match.
"""
@pce function getFindTerminalImage(
    ti::TerminalImage, from::PceInt, str::StringObj, times::PceInt,
    start::Name, exactcase::BoolObj, wordmode::BoolObj
)::PceInt
    b::RlcData = ti.data
    lenp, pos = Ref(0), Ref(rlc_pos[])
    text = rlc_buffer_text(b, lenp, pos)

    text === nothing && return nothing
    len = lenp[]

    n = isDefault(times) ? 1 : valInt(times)
    az = if isDefault(start)
        (n >= 0 ? 'z' : 'a')
    elseif start == NAME_start
        'a'
    else
        'z'
    end
    ec = isDefault(exactcase) || exactcase == ON
    wm = notDefault(wordmode) && wordmode == ON
    f = valInt(from)
    if f < 0
        f = 0
    elseif f > len
        f = len
    end

    hit = ucs_find(b, text, len, f, str.data, n, az, ec, wm)

    hit < 0 && return nothing

    return toInt(hit)
end

# PORT: terminal.c selectionTerminalImage
"""
Make [from, to) the selection. Both @default clears it, as does an empty region; a single @default reaches to that end of the
buffer. The endpoints are clamped and swapped if they arrive the wrong way round: the paint path walks the ring from the start of the
selection to its end and draws nothing sensible if the start comes last.
"""
@pce function selectionTerminalImage(ti::TerminalImage, from::PceInt, to::PceInt)::status
    b::RlcData = ti.data

    b.sel_word = false                 # an index says characters

    if isDefault(from) && isDefault(to)
        rlc_set_selection(b, 0, 0, 0, 0)
        reportSelectionTerminalImage(ti)
        return SUCCEED
    end

    lenp, posp = Ref(0), Ref(rlc_pos[])
    text = rlc_buffer_text(b, lenp, posp)
    text === nothing && return FAIL
    len, pos = lenp[], posp[]

    f = isDefault(from) ? 0 : valInt(from)
    t = isDefault(to) ? len : valInt(to)

    f = min(max(f, 0), len)
    t = min(max(t, 0), len)
    f > t && ((f, t) = (t, f))

    if f == t
        rlc_set_selection(b, 0, 0, 0, 0)
    else
        ps = rlc_pos_start(b, text, pos, len, f)
        pe = rlc_pos_end(pos, t)

        rlc_set_selection(b, ps.line, ps.cell, pe.line, pe.cell)
    end

    reportSelectionTerminalImage(ti)
    return SUCCEED
end

# PORT: terminal.c scrollToTerminalImage
"""
Scroll the line holding `index` into view, moving as little as we can: an incremental search asks for this on every keystroke, and a
window that recentres each time is one the eye cannot follow. Does nothing while the line is already on the screen.
"""
@pce function scrollToTerminalImage(ti::TerminalImage, index::PceInt)::status
    b::RlcData = ti.data

    rlc_alt_screen(b) && return FAIL   # the application owns the window

    lenp, posp = Ref(0), Ref(rlc_pos[])
    text = rlc_buffer_text(b, lenp, posp)
    text === nothing && return FAIL
    len, pos = lenp[], posp[]

    i = valInt(index)
    rc = FAIL

    if i >= 0 && i <= len
        p = rlc_pos_start(b, text, pos, len, i)

        rlc_unfold_line(b, p.line)     # show what was asked for

        # Both counts run from b->first: rlc_view_count() cannot return a negative, so asking it directly how far the line is
        # from the top of the window reports a line above the window as far below it.
        row =
            rlc_view_count(b, b.first, p.line) - rlc_view_count(b, b.first, b.window_start)

        if row < 0
            rlc_scroll_lines(b, row - 1) # a line of context above
        elseif row >= b.window_size
            rlc_scroll_lines(b, row - (b.window_size - 1))
        end
        rc = SUCCEED
    end

    return rc
end

# ── INCREMENTAL SEARCH ──────────────────────────────────────────────────────────────────────────────────

# Emacs-style incremental search over the buffer, as class editor does it: ->isearch_backward puts a focus function in the way of
# ->typed, which then sees every key until the search ends. Backward, because a terminal's history lies behind the caret.
#
# The hit is the selection. The ring already carries the selection through everything that can happen to it -- a rewrap moves it,
# a recycled line clears it -- so the search has nothing of its own to keep up to date except where it started from, which it
# needs to give back the caret and the view when the user gives up.

# PORT: terminal.c rlc_isearching
@pce function rlc_isearching(b::RlcData)::Bool
    ti = b.object

    return ti !== nothing && notNil(ti.focus_function)
end

# PORT: terminal.c rlc_index_at
"Index of a ring position in the text rlc_buffer_text() handed out, or -1 if the position is not in the buffer (any more)."
@pce function rlc_index_at(pos::Vector{rlc_pos}, len::Int, line::Int, cell::Int)::Int
    for i in 0:len
        pos[i + 1].line == line && pos[i + 1].cell >= cell && return i
    end

    return -1
end

# PORT: terminal.c rlc_isearch_start
"""
Where the next search step starts. A repeat steps one character off the hit it is on, which is what makes it move on rather than find
what it is standing on. Off the *start* of the hit: a match going backwards begins before its end and would be found all over again.

Everything that changes the search string starts from the base instead, which is where the search began or, once it has been repeated,
the hit that repeat landed on. So the hit for a string is the first one from the base, whatever order the characters were typed and
deleted in.
"""
@pce function rlc_isearch_start(
    b::RlcData, pos::Vector{rlc_pos}, len::Int, fwd::Bool, repeat::Bool
)::Int
    if repeat                          # one on from the hit we are on
        start = if rlc_has_selection(b)
            rlc_index_at(pos, len, b.sel_start_line, b.sel_start_char)
        else
            rlc_index_at(pos, len, b.isearch.base_line, b.isearch.base_char)
        end
    else                               # the first hit from the base
        start = rlc_index_at(pos, len, b.isearch.base_line, b.isearch.base_char)
    end

    start < 0 && return fwd ? 0 : len  # scrolled out from under us

    # After the fallback, not before it: stepping off the far end of the buffer is how a repeat runs out of places to look, and
    # turning that into "start over at the other end" here would wrap on the first failure rather than on the attempt after it.
    repeat && (start += fwd ? 1 : -1)

    return start
end

# PORT: terminal.c reportIsearchTerminalImage
@pce function reportIsearchTerminalImage(ti::TerminalImage, index::Int, total::Int)::Nothing
    s = ti.search_string

    if total > 0
        sendPCE(
            ti, NAME_report, NAME_status, CtoName("ISearch %s: %s (%d/%d)"),
            ti.search_direction, s, toInt(index), toInt(total)
        )
    else
        sendPCE(
            ti, NAME_report, NAME_status, CtoName("ISearch %s: %s"),
            ti.search_direction, isNil(s) ? instance(CtoName("")) : instance(s)
        )
    end
end

# PORT: terminal.c rlc_match_count
"""
Which of the buffer's matches `hit` is, and how many there are. Counted from the start of the buffer whichever way the search is
going, so that `3/4` says the third of four places rather than the third one looked at. Every position the string occurs at counts,
overlapping ones included: a repeat steps a single character, so those are places the user can get to.
"""
@pce function rlc_match_count(
    b::RlcData, text::Vector{uchar_t}, len::Int, str::PceString,
    exact_case::Bool, word::Bool, hit::Int, index::Ref{Int}
)::Int
    total = 0
    at = 0

    index[] = 0
    while true
        at = ucs_find(b, text, len, at, str, 1, 'a', exact_case, word)
        at < 0 && break
        total += 1
        at == hit && (index[] = total)
        at += 1
    end

    return total
end

# PORT: terminal.c reportSelectionTerminalImage
"""
Say on the bar how many other places the selection occurs, in the shape an incremental search reports its hit in and counted the same
way: over the whole buffer. A selection that occurs nowhere else says nothing at all; neither does one we do not look for (see
rlc_selection_needle()); both take the bar down again. Whole-word matching can put the selection itself outside the matches, and then
there is no `n of` to give.
"""
@pce function reportSelectionTerminalImage(ti::TerminalImage)::Nothing
    b::RlcData = ti.data
    s = ti.selection_string

    if notNil(s)
        len, pos = Ref(0), Ref(rlc_pos[])
        text = rlc_buffer_text(b, len, pos)

        if text !== nothing
            hit = rlc_index_at(pos[], len[], b.sel_start_line, b.sel_start_char)
            index = Ref(0)
            total = rlc_match_count(
                b, text, len[], s.data, ti.exact_case == ON, rlc_match_word(b), hit, index
            )

            if total > 1
                if index[] > 0
                    sendPCE(
                        ti, NAME_report, NAME_status, CtoName("Selection: %s (%d/%d)"),
                        s, toInt(index[]), toInt(total)
                    )
                else
                    sendPCE(
                        ti, NAME_report, NAME_status, CtoName("Selection: %s (%d matches)"),
                        s, toInt(total)
                    )
                end
                return nothing
            end
        end
    end

    sendPCE(ti, NAME_report, NAME_status, CtoName(""))
end

# PORT: terminal.c startIsearchTerminalImage
"""
Start a search. `seed` is what to look for, or `@nil` to start with nothing and take what the user types. A seeded search starts from
the selection the seed came from rather than from the caret, and keeps that selection: the next thing it does is a repeat, and a
repeat steps off the hit it is on. The selection is put back if the search is abandoned, so ^G gives back what was picked as well as
the view it was picked in.
"""
@pce function startIsearchTerminalImage(
    ti::TerminalImage, direction::Name, seed::StringObj
)::status
    b::RlcData = ti.data

    if rlc_alt_screen(b)
        sendPCE(
            ti, NAME_report, NAME_warning, CtoName("Cannot search the alternate screen")
        )
        return FAIL
    end

    @assign ti search_direction direction
    @assign ti search_wrapped_warned OFF
    @assign ti focus_function NAME_Isearch

    b.isearch.window_start = b.window_start
    b.isearch.seeded = notNil(seed)

    if isNil(seed)
        @assign ti search_string NIL

        b.isearch.origin_line = b.caret_y
        b.isearch.origin_char = b.caret_x

        b.sel_word = false             # it starts without a selection,
        rlc_set_selection(b, 0, 0, 0, 0) # so without one to take this from
    else
        # A copy: the search edits its string as the user types and backspaces, and <-selection_string is not its to edit.
        @assign ti search_string newObject(GD.ClassString, GD.name_procent_s, seed)

        b.isearch.origin_line = b.sel_start_line
        b.isearch.origin_char = b.sel_start_char
        b.isearch.held_start_line = b.sel_start_line
        b.isearch.held_start_char = b.sel_start_char
        b.isearch.held_end_line = b.sel_end_line
        b.isearch.held_end_char = b.sel_end_char
    end

    b.isearch.base_line = b.isearch.origin_line
    b.isearch.base_char = b.isearch.origin_char

    reportIsearchTerminalImage(ti, 0, 0)

    return SUCCEED
end

# PORT: terminal.c beginIsearchTerminalImage
@pce function beginIsearchTerminalImage(ti::TerminalImage, direction::Name)::status
    return startIsearchTerminalImage(ti, direction, NIL)
end

# PORT: terminal.c isearchSelectionTerminalImage
"""
Search on from the selection for what it holds: the matches that are already lit up (see rlc_selection_needle()) are the ones this
walks, and it is the ordinary incremental search from there on. Fails when there is no such selection, which is what lets ^S and ^R
keep their ordinary meaning for whatever is reading from the terminal.
"""
@pce function isearchSelectionTerminalImage(ti::TerminalImage, direction::Name)::status
    seed = ti.selection_string

    isNil(seed) && return FAIL

    startIsearchTerminalImage(ti, direction, seed) || return FAIL

    executeIsearchTerminalImage(ti, DEFAULT, true)
    return SUCCEED                     # the search has the key from here on, whether or not it found anything
end

# PORT: terminal.c endIsearchTerminalImage
"""
Leave the search. `keep` says whether the hit stays selected: ^G gives back the view and the selection the search started from, any
other way out leaves what was found on the screen.
"""
@pce function endIsearchTerminalImage(ti::TerminalImage, keep::BoolObj)::status
    b::RlcData = ti.data

    rlc_isearching(b) || return SUCCEED

    @assign ti focus_function NIL
    @assign ti search_string NIL

    b.changed |= CHG_CHANGED           # the matches all over the page go

    if keep == OFF
        # Only what is still in the ring: output during the search may have pushed the lines we started from out, and a stale
        # index counts as a line like any other. A search that started from a selection gives that selection back; one that
        # started from the caret had none to give.
        if b.isearch.seeded &&
            rlc_between(b, b.first, b.last, b.isearch.held_start_line) &&
            rlc_between(b, b.first, b.last, b.isearch.held_end_line)
            rlc_set_selection(
                b, b.isearch.held_start_line, b.isearch.held_start_char,
                b.isearch.held_end_line, b.isearch.held_end_char
            )
        else
            rlc_set_selection(b, 0, 0, 0, 0)
        end

        if rlc_between(b, b.first, b.last, b.isearch.window_start)
            rlc_scroll_lines(
                b,
                rlc_count_lines(b, b.first, b.isearch.window_start) -
                rlc_count_lines(b, b.first, b.window_start)
            )
        end
    end
    b.isearch.seeded = false

    # The hit that stays selected is a selection like any other, so the matches the search was showing carry straight over to the
    # ones the selection shows: the needle could not be set while the search ran, and the redraw sets it now that the focus
    # function has let go.
    rlc_request_redraw(b)
    reportSelectionTerminalImage(ti)   # hides the bar when there is nothing to say
    return SUCCEED
end

# PORT: terminal.c executeIsearchTerminalImage
"""
One search step. `chr` is a character to append to the search string, or @default when the string is already what it should be.
`repeat` says whether this asks for the *next* hit -- what ^S and ^R do -- rather than for a fresh look at where the current one is.
Only a repeat steps off the hit. The wrap follows Emacs and class editor: the first failure only says so, and the attempt after it
starts over at the far end.
"""
@pce function executeIsearchTerminalImage(
    ti::TerminalImage, chr::PceInt, repeat::Bool
)::status
    b::RlcData = ti.data
    fwd = ti.search_direction == NAME_forward

    if notDefault(chr)
        isNil(ti.search_string) && @assign ti search_string newObject(GD.ClassString)
        insertCharacterString(ti.search_string, chr, DEFAULT, DEFAULT)
    end

    if isNil(ti.search_string) || valInt(getSizeCharArray(ti.search_string)) == 0
        reportIsearchTerminalImage(ti, 0, 0)
        return SUCCEED
    end

    lenp, posp = Ref(0), Ref(rlc_pos[])
    text = rlc_buffer_text(b, lenp, posp)
    text === nothing && return FAIL
    len, pos = lenp[], posp[]

    start = rlc_isearch_start(b, pos, len, fwd, repeat)
    times = fwd ? 1 : -1
    ec = ti.exact_case == ON
    wm = rlc_match_word(b)
    hit = ucs_find(b, text, len, start, ti.search_string.data, times, 'a', ec, wm)

    if hit < 0 && ti.search_wrapped_warned == ON
        hit = ucs_find(
            b, text, len, fwd ? 0 : len, ti.search_string.data, times, 'a', ec, wm
        )
        @assign ti search_wrapped_warned OFF
    end

    # Every line on the page can hold a match, and a redraw otherwise repaints only the lines that say they changed -- which for
    # a search step is just the two the hit moved between.
    b.changed |= CHG_CHANGED
    rlc_request_redraw(b)

    if hit < 0
        sendPCE(
            ti, NAME_report, NAME_warning, CtoName("Failing ISearch: %s"), ti.search_string
        )
        ti.search_wrapped_warned == OFF && @assign ti search_wrapped_warned ON
    else
        end_ = hit + valInt(getSizeCharArray(ti.search_string))
        end_ > len && (end_ = len)
        ps = rlc_pos_start(b, text, pos, len, hit)
        pe = rlc_pos_end(pos, end_)

        index = Ref(0)
        total = rlc_match_count(b, text, len, ti.search_string.data, ec, wm, hit, index)

        rlc_set_selection(b, ps.line, ps.cell, pe.line, pe.cell)
        sendPCE(ti, NAME_scrollTo, toInt(hit))
        reportIsearchTerminalImage(ti, index[], total)
        @assign ti search_wrapped_warned OFF # we are somewhere again
        if repeat                      # asked to move on, so we did: the string is looked up from here now
            b.isearch.base_line = ps.line
            b.isearch.base_char = ps.cell
        end
    end

    return SUCCEED
end

# The two things that decide what counts as a match. Changing one while a search is running looks again from where it is looking
# from, so the hit, the tally and what is painted all follow at once.

# PORT: terminal.c searchAgainTerminalImage
@pce function searchAgainTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data

    if rlc_isearching(b) && notNil(ti.search_string)
        return executeIsearchTerminalImage(ti, DEFAULT, false)
    end

    # They decide what a selection matches as well. ->search_word also decides whether a one-character selection is looked for at
    # all, so the needle itself has to be worked out again, not just the tally. The page is damaged whether or not the needle
    # changed: these change which places on it match without changing what is looked for.
    if rlc_has_selection(b)
        b.changed |= CHG_CHANGED
        rlc_request_redraw(b)
        reportSelectionTerminalImage(ti)
    end

    return SUCCEED
end

# PORT: terminal.c exactCaseTerminalImage
@pce function exactCaseTerminalImage(ti::TerminalImage, exact::BoolObj)::status
    @assign ti exact_case exact
    return searchAgainTerminalImage(ti)
end

# PORT: terminal.c searchWordTerminalImage
@pce function searchWordTerminalImage(ti::TerminalImage, word::BoolObj)::status
    b::RlcData = ti.data

    @assign ti search_word word
    # Otherwise the box could not be turned off over a double-clicked word: the selection would go on asking for whole words and
    # the box would say something the matching disagrees with.
    word == OFF && (b.sel_word = false)

    return searchAgainTerminalImage(ti)
end

# PORT: terminal.c isearchForwardTerminalImage
@pce function isearchForwardTerminalImage(ti::TerminalImage)::status
    return beginIsearchTerminalImage(ti, NAME_forward)
end

# PORT: terminal.c isearchBackwardTerminalImage
@pce function isearchBackwardTerminalImage(ti::TerminalImage)::status
    return beginIsearchTerminalImage(ti, NAME_backward)
end

# PORT: terminal.c isearchSelectionForwardTerminalImage
@pce function isearchSelectionForwardTerminalImage(ti::TerminalImage)::status
    return isearchSelectionTerminalImage(ti, NAME_forward)
end

# PORT: terminal.c isearchSelectionBackwardTerminalImage
@pce function isearchSelectionBackwardTerminalImage(ti::TerminalImage)::status
    return isearchSelectionTerminalImage(ti, NAME_backward)
end

# PORT: terminal.c extendIsearchToWordTerminalImage
"""
Take the word behind the hit into the search string, the way ^W does in Emacs: having found where something starts, this is how one
asks for the whole of it without typing it out.
"""
@pce function extendIsearchToWordTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data
    lenp, posp = Ref(0), Ref(rlc_pos[])

    # nothing found to extend
    (!rlc_has_selection(b) || isNil(ti.search_string)) && return SUCCEED

    text = rlc_buffer_text(b, lenp, posp)
    text === nothing && return FAIL
    len, pos = lenp[], posp[]

    start = rlc_index_at(pos, len, b.sel_start_line, b.sel_start_char)
    end_ = start < 0 ? len : start + valInt(getSizeCharArray(ti.search_string))

    # Whatever separates the hit from the next word comes along with it, so that pressing this again walks on word by word. Not
    # across a line though: on a terminal a line is what things are written in, and a search string with a line break in it
    # matches almost nothing.
    gap = end_
    while gap >= 0 && gap < len &&
          text[gap + 1] != UInt32('\n') && !rlc_is_word_char(b, text[gap + 1])
        gap += 1
    end
    word = gap
    while word >= 0 && word < len && rlc_is_word_char(b, text[word + 1])
        word += 1
    end

    grew = word > gap
    if grew
        for i in end_:(word - 1)
            insertCharacterString(
                ti.search_string, toInt(Int(text[i + 1])), DEFAULT, DEFAULT
            )
        end
    end

    if !grew
        # Not the report's status: it fails when there is nowhere to show it, and a focus function that fails hands the key to
        # the client.
        sendPCE(ti, NAME_report, NAME_warning, CtoName("No word behind the hit"))
        return SUCCEED
    end

    return executeIsearchTerminalImage(ti, DEFAULT, false)
end

# PORT: terminal.c shortenIsearchTerminalImage
"Drop the last character of the search string, and say whether anything is left."
@pce function shortenIsearchTerminalImage(ti::TerminalImage)::Bool
    if notNil(ti.search_string)
        size = valInt(getSizeCharArray(ti.search_string))

        if size > 1
            deleteString(ti.search_string, toInt(size - 1), DEFAULT)
            return true
        end
    end

    @assign ti search_string NIL
    return false
end

# PORT: terminal.c IsearchTerminalImage
"""
The focus function: every key while the search runs. An unhandled key here is sent to the process on the terminal, and ending a search
with Return is not a reason to submit a line to the shell. So the keys that end the search are swallowed, and only those whose
ordinary meaning is worth having -- ^C above all -- fall through.
"""
@pce function IsearchTerminalImage(ti::TerminalImage, ev::EventObj)::status
    b::RlcData = ti.data
    cnm = characterName(ev)
    cmd = getFunctionKeyBinding(ti.bindings, cnm)
    chr = isInteger(ev.id) ? valInt(ev.id) : -1

    if cmd == NAME_isearchForward || cmd == NAME_isearchBackward ||
        chr == Control(Int('S')) || chr == Control(Int('R'))
        dir = if cmd == NAME_isearchBackward || chr == Control(Int('R'))
            NAME_backward
        else
            NAME_forward
        end

        @assign ti search_direction dir
        return executeIsearchTerminalImage(ti, DEFAULT, true)
    end

    if cnm == NAME_backspace || ev.id == NAME_BS || chr == Control(Int('H')) || chr == 127
        shortenIsearchTerminalImage(ti) &&
            return executeIsearchTerminalImage(ti, DEFAULT, false)

        rlc_set_selection(b, 0, 0, 0, 0) # nothing left to look for
        reportIsearchTerminalImage(ti, 0, 0)
        return SUCCEED
    end

    # take the rest of the word too
    chr == Control(Int('W')) && return extendIsearchToWordTerminalImage(ti)

    if valInt(ev.buttons) & BUTTON_meta != 0
        # what counts as a match
        chr == Int('c') && return exactCaseTerminalImage(ti, ti.exact_case == ON ? OFF : ON)
        chr == Int('w') && return searchWordTerminalImage(ti, rlc_match_word(b) ? OFF : ON)
    end

    # abort: give back view and hit
    chr == Control(Int('G')) && return endIsearchTerminalImage(ti, OFF)

    if chr == ESC || chr == Int('\r') || chr == Int('\n') ||
        ev.id == NAME_ESC || ev.id == NAME_RET
        return endIsearchTerminalImage(ti, ON)
    end

    if chr >= Int(' ') && valInt(ev.buttons) & BUTTON_meta == 0
        return executeIsearchTerminalImage(ti, toInt(chr), false)
    end

    endIsearchTerminalImage(ti, ON)    # let the key mean what it means
    return FAIL
end

# PORT: terminal.c getCursorPositionTerminalImage
"""
The logical cursor position as a Point(col, row). col is the visual column on the current line (sum of display widths for cells
[0, caret_x)), row is the 0-based visible row counted from the top of the terminal window. These are the same coordinates that ANSI
cursor commands, click translation, and rlc_caret_xy use internally.
"""
@pce function getCursorPositionTerminalImage(ti::TerminalImage)::Union{Nothing, Point}
    b::RlcData = ti.data
    col = rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x)
    row = rlc_view_count(b, b.window_start, b.caret_y)

    return answerObject(GD.ClassPoint, toInt(col), toInt(row))
end

# PORT: terminal.c selection_position
"""
One of the ends of the selection as Point(col, row), in the coordinates <-cursor_position uses, so a selection that is scrolled out of
view answers rows outside 0..<-rows-1. As in class editor, `start` is where the selection was anchored and `end` the side that moved,
which is to say that `end` may come before `start` in the text.
"""
@pce function selection_position(b::RlcData, line::Int, chr::Int)::Union{Nothing, Point}
    col = rlc_cell_to_vcol(b.lines[line + 1], chr)
    row = rlc_view_count(b, b.window_start, line)

    return answerObject(GD.ClassPoint, toInt(col), toInt(row))
end

# PORT: terminal.c getSelectionStartTerminalImage
@pce function getSelectionStartTerminalImage(ti::TerminalImage)::Union{Nothing, Point}
    b::RlcData = ti.data

    rlc_has_selection(b) || return nothing

    return selection_position(b, b.sel_start_line, b.sel_start_char)
end

# PORT: terminal.c getSelectionEndTerminalImage
@pce function getSelectionEndTerminalImage(ti::TerminalImage)::Union{Nothing, Point}
    b::RlcData = ti.data

    rlc_has_selection(b) || return nothing

    return selection_position(b, b.sel_end_line, b.sel_end_char)
end

# PORT: terminal.c getCellStyleTerminalImage
"""
The style painted over a cell: the selection, the hit of an incremental search, one of its other matches, or the hyperlink under it.
Fails when the cell is drawn from its own attributes. This goes through the very computation the painter does, so what it answers is
what is on the screen rather than a second opinion about it.
"""
@pce function getCellStyleTerminalImage(
    ti::TerminalImage, column::PceInt, row::PceInt
)::Union{Nothing, Style}
    b::RlcData = ti.data
    c = valInt(column)
    r = valInt(row)

    (r < 0 || r >= b.window_size || c < 0 || c >= rlc_overlay_width(b)) && return nothing

    line = rlc_view_line_at_row(b, r)
    tl = b.lines[line + 1]
    spans = Vector{rlc_span}(undef, MAX_MATCH_SPANS)
    nspans = rlc_match_spans(b, spans, MAX_MATCH_SPANS)
    overlay = Vector{Union{Nothing, Style}}(nothing, MAXLINE)

    rlc_line_overlay(b, line, tl, rlc_line_in_selection(b, line), spans, nspans, overlay)
    overlay[c + 1] !== nothing && return overlay[c + 1]

    cell = rlc_vcol_to_cell(tl, c)     # a hyperlink, then?
    if tl.text !== nothing && cell < tl.size &&
        (tl.text::Vector{text_char_terminal})[cell + 1].flags.link
        hr = tl.links
        while hr !== nothing
            if cell >= hr.start && cell <= hr.start + hr.length
                ls =
                    if rlc_href_armed(b, line, hr) &&
                        notNil(ti.link_armed_style) && !isDefault(ti.link_armed_style)
                        ti.link_armed_style
                    else
                        ti.link_style
                    end
                notNil(ls) && !isDefault(ls) && return ls
                break
            end
            hr = hr.next
        end
    end

    return nothing
end

# PORT: terminal.c getMatchWordTerminalImage
"""
What <->search_word says, or what the selection asks for: see rlc_match_word(). The box on the report bar shows this rather than the
flag, so that it says what is being matched now.
"""
@pce function getMatchWordTerminalImage(ti::TerminalImage)::BoolObj
    return rlc_match_word(ti.data) ? ON : OFF
end

# The size of the terminal in character units. The pixel size only yields this after dividing by the font's cell width and
# subtracting the margin; report it directly instead, so callers that reason in columns and rows need not know the font.

# PORT: terminal.c getColumnsTerminalImage
@pce function getColumnsTerminalImage(ti::TerminalImage)::PceInt
    b::RlcData = ti.data

    return toInt(b.width)
end

# PORT: terminal.c getRowsTerminalImage
@pce function getRowsTerminalImage(ti::TerminalImage)::PceInt
    b::RlcData = ti.data

    return toInt(b.window_size)
end

# SYNC: 11.1.0 xpce 1bd045dc1
# PORT: terminal.c getCellsSizeTerminalImage
"""
Size in pixels that holds `cols` by `rows` characters. The inverse of rlc_pixels_to_cells(), so it includes the room for the margins
and for the caret below the last row.
"""
@pce function getCellsSizeTerminalImage(
    ti::TerminalImage, cols::PceInt, rows::PceInt
)::Union{Nothing, Size}
    b::RlcData = ti.data
    w = trunc(Int, (valInt(cols) + 2) * b.cw)
    h = valInt(rows) * b.ch + rlc_caret_below_cell(b)

    return answerObject(GD.ClassSize, toInt(w), toInt(h))
end

# PORT: terminal.c getRowTerminalImage
"""
The content of the visible row `arg` as a string. `arg` is a 0-based row counted from the top of the terminal window (same reference
as <-cursor_position's y). Wide-char right-half placeholders (code == 0) are skipped; combining marks stay attached to their
preceding base. Rows beyond the active content fail.
"""
@pce function getRowTerminalImage(ti::TerminalImage, arg::PceInt)::Union{Nothing, StringObj}
    b::RlcData = ti.data
    row = valInt(arg)

    (row < 0 || row >= b.window_size) && return nothing

    line = rlc_view_line_at_row(b, row)
    tl = b.lines[line + 1]

    buf = rlc_read_from_window(b, line, 0, line, tl.size, "\n", 0)
    if buf !== nothing
        str = TCHAR2String(buf)
        str !== nothing && pushAnswerObject(str)
        return str
    end

    return nothing
end

# PORT: terminal.c not_a_character
"""
True if `c` is not a Unicode scalar value: out of range, a UTF-16 surrogate or a non-character. None of these can be drawn, so
measuring one yields the width of the "missing glyph" box. Clients working in UTF-16 (libedit on Windows) do hand us surrogates and
sentinels.
"""
@pce function not_a_character(c::uchar_t)::Bool
    return c > 0x10FFFF ||
           (c >= 0xD800 && c <= 0xDFFF) || # surrogates
           (c >= 0xFDD0 && c <= 0xFDEF) || # non-characters
           c & 0xFFFE == 0xFFFE           # U+xFFFE, U+xFFFF
end

# PORT: terminal.c getCwidthTerminalImage
"""
The number of terminal columns occupied by code point `chr`. This exposes terminal_char_cells() -- the classification the grid itself
uses -- so that clients needing to predict our layout have a single point of truth. It is in particular consulted by library(editline)
(through the hook editline:el_wcwidth/2) so that libedit's cursor arithmetic agrees with our column grid. Fails while the terminal has
no buffer or cell metrics yet, or if `chr` is not a drawable character.
"""
@pce function getCwidthTerminalImage(ti::TerminalImage, chr::PceInt)::PceInt
    b = ti.data
    c = valInt(chr) % uchar_t

    (b === nothing || b.cw <= 0.0 || not_a_character(c)) && return nothing

    return toInt(terminal_char_cells(c))
end

# PORT: terminal.c clearSelectionTerminalImage
@pce function clearSelectionTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data
    b.sel_word = false
    rlc_set_selection(b, 0, 0, 0, 0)
    reportSelectionTerminalImage(ti)
    return SUCCEED
end

# SYNC: 11.1.0 xpce f7e603728
# SYNC: 11.1.0 xpce ff7cf67fa
# PORT: terminal.c rlc_send_pasted
"""
Send text as a paste: between the brackets of DEC private mode 2004 when the client asked for them, so that its line editor inserts
the text rather than acting on the keys in it -- a TAB that completes, a newline that enters the line.

A line break is sent as the Return key, CR, as xterm does. The text comes with "\\r\\n" from Windows and "\\n" elsewhere; sending
"\\r\\n" made clients that take both as a line end -- libedit's paste handler, Claude Code -- insert an empty line after every line.

Of the other control characters only TAB is sent, as xterm does.
"""
@pce function rlc_send_pasted(b::RlcData, u::String, ulen::Int)::Bool
    bsm_start = S_ESC * "[200~"
    bsm_end = S_ESC * "[201~"
    units = codeunits(u)
    text = UInt8[]

    for i in 1:ulen
        c = units[i]

        c == UInt8('\r') && i < ulen && units[i + 1] == UInt8('\n') && continue # \r\n: the \n below sends \r
        (
            (c < UInt8(' ') && c != UInt8('\t') && c != UInt8('\n') && c != UInt8('\r')) ||
            c == 0x7f
        ) &&
            continue
        push!(text, c == UInt8('\n') ? UInt8('\r') : c)
    end
    tlen = length(text)

    rlc_input_to_screen(b)
    b.bracketed_paste_mode && rlc_send(b, bsm_start, ncodeunits(bsm_start))
    if rlc_send(b, text, tlen) != tlen
        Cprintf("Failed to send %s\n", u)
        return false
    end
    b.bracketed_paste_mode && rlc_send(b, bsm_end, ncodeunits(bsm_end))

    return true
end

# PORT: terminal.c pasteTerminalImage
@pce function pasteTerminalImage(ti::TerminalImage, which::Name)::status
    isDefault(which) && (which = NAME_clipboard)
    str = StringObj(getPCE(CurrentDisplay(ti), NAME_paste, which)::instance)
    ulen = Ref(0)
    u = stringToUTF8(str.data, ulen)

    # A clipboard paste replaces the selection, as it would in any editor. Not a primary one: that is the middle-click paste,
    # whose selection is the text being pasted -- deleting it would turn the copy into a move. ->delete_selection declines a
    # selection outside the input, and clears it either way.
    if which != NAME_clipboard || !sendPCE(ti, NAME_deleteSelection)
        clearSelectionTerminalImage(ti)
    end
    @DEBUG NAME_paste Cprintf("Paste %zd bytes from %s\n", ulen[], pp(which))

    return rlc_send_pasted(ti.data, u, ulen[])
end

# PORT: terminal.c copyTerminalImage
@pce function copyTerminalImage(ti::TerminalImage, which::Name)::status
    if isDefault(which)
        s = getSelectedTerminalImage(ti)
        d = getDisplayGraphical(ti)

        s !== nothing && d !== nothing && return sendPCE(d, NAME_copy, s)

        return FAIL
    end

    return rlc_copy(ti.data, which)
end

# PORT: terminal.c interruptTerminalImage
"""
Interrupt the process running in this terminal. If another session owns the pty we hand the tty its interrupt character and let the
line discipline signal the foreground process group. If there is none we fail, leaving the interrupt to a subclass: a prolog_terminal
runs its client as a thread of this process, which no tty can reach.
"""
@pce function interruptTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data

    if rlc_client_owns_terminal(b) && (intr = rlc_interrupt_char(b)) >= 0
        rlc_input_to_screen(b)
        return rlc_send(b, UInt8[intr % UInt8], 1) == 1
    end

    return FAIL
end

# PORT: terminal.c getForegroundProcessTerminalImage
@pce function getForegroundProcessTerminalImage(ti::TerminalImage)::PceInt
    b = ti.data                        # NULL after ->unlink

    b !== nothing && (pgid = rlc_foreground_process(b)) > 0 && return toInt(pgid)

    return nothing
end

# PORT: terminal.c getTtyEchoTerminalImage
"""
Does the tty echo what is sent to it? Echo off says a client put the tty in raw mode and is thus reading and displaying by itself.
That tells us when text we send arrives at a client that is ready for it rather than at one still setting the terminal up. Fails if we
have no pty, or on a platform that cannot tell.
"""
@pce function getTtyEchoTerminalImage(ti::TerminalImage)::Union{Nothing, BoolObj}
    b = ti.data                        # NULL after ->unlink

    b !== nothing && (echo = rlc_tty_echo(b)) >= 0 && return echo != 0 ? ON : OFF

    return nothing
end

# PORT: terminal.c getForegroundDirectoryTerminalImage
"""
Working directory of the process group that owns the pty, asked of the OS rather than of the client. Unlike <-working_directory this
needs no cooperation, but it only works on some platforms and only while another process owns the terminal.
"""
@pce function getForegroundDirectoryTerminalImage(ti::TerminalImage)::Union{Nothing, Name}
    b = ti.data                        # NULL after ->unlink
    buf = zeros(UInt8, PATH_MAX)

    if b !== nothing && rlc_foreground_directory(b, buf, length(buf))
        return FNToName(GC.@preserve buf unsafe_string(pointer(buf)))
    end

    return nothing
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: terminal.c getForegroundCommandTerminalImage
"Name of the program in <-foreground_process. See rlc_foreground_command()."
@pce function getForegroundCommandTerminalImage(ti::TerminalImage)::Union{Nothing, Name}
    b = ti.data                        # NULL after ->unlink
    buf = zeros(UInt8, 256)

    if b !== nothing && rlc_foreground_command(b, buf, length(buf))
        return CtoName(GC.@preserve buf unsafe_string(pointer(buf)))
    end

    return nothing
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: terminal.c foregroundChangedTerminalImage
"""
Another program took the terminal or gave it back: the foreground process group changed. We notice when the client writes and once
more shortly after a line is sent to it (see rlc_expect_foreground_change()), so a program that starts without writing anything is
seen as well. Nothing to do here; a subclass may follow the program, e.g., to label its window.
"""
@pce function foregroundChangedTerminalImage(ti::TerminalImage)::status
    return SUCCEED
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: terminal.c checkForegroundTerminalImage
@pce function checkForegroundTerminalImage(ti::TerminalImage)::status
    b = ti.data
    b !== nothing && rlc_check_foreground(b)

    return SUCCEED
end

# PORT: terminal.c workingDirectoryTerminalImage
"""
The client reported where it is; see osc7_directory(). A subclass may trap this to follow the client, e.g., to label the window or to
open file dialogs in the right place.
"""
@pce function workingDirectoryTerminalImage(
    ti::TerminalImage, dir::Name, host::Name
)::status
    @assign ti working_directory dir
    @assign ti host host

    return SUCCEED
end

# PORT: terminal.c copyOrInterruptTerminalImage
@pce function copyOrInterruptTerminalImage(ti::TerminalImage)::status
    sendPCE(ti, NAME_copy, NAME_clipboard) && return SUCCEED
    return sendPCE(ti, NAME_interrupt)
end

# PORT: terminal.c dropInputSelectionTerminalImage
"""
Drop a selection that the line being edited is about to leave behind. A key we hand the program moves its caret or changes what it is
reading, and a highlight over that line then stands over something else than what was picked. What the key cannot touch is left alone:
the prompt in front of the input and the output above it. Any overlap with the input counts, not just a selection wholly inside it as
->delete_selection asks for.
"""
@pce function dropInputSelectionTerminalImage(ti::TerminalImage)::Nothing
    rlc_selection_on_input(ti.data) && clearSelectionTerminalImage(ti)
end

# PORT: terminal.c rlc_delete_input
"""
Delete [(sl,sc), (el,ec)) of the line being edited. We can only ask: walk the caret of the line editor to the end of the range and
hand it a DEL per grapheme cluster. Unlike a kill command this also works in vi insert mode, and it leaves the kill buffer alone.
"""
@pce function rlc_delete_input(b::RlcData, sl::Int, sc::Int, el::Int, ec::Int)::Nothing
    n = rlc_cluster_distance(b, sl, sc, el, ec)
    if n > 0
        rlc_caret_to(b, el, ec)
        for _ in 1:n
            rlc_send(b, "\x7f", 1)     # DEL: ->delete_prev_char
        end
    end
end

# PORT: terminal.c deleteSelectionTerminalImage
"""
->delete_selection: delete the selection, if it lies inside the line being edited. Fails otherwise, so that a key bound to this can
fall through to whatever it normally does; the rest of the screen is output and cannot be taken back.
"""
@pce function deleteSelectionTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    rlc_selection_in_input(b, sl, sc, el, ec) || return FAIL

    rlc_delete_input(b, sl[], sc[], el[], ec[])
    rlc_set_selection(b, 0, 0, 0, 0)
    return SUCCEED
end

# PORT: terminal.c getInputTerminalImage
"""
<-input, ->clear_input and ->send_input act on the first line of a command while the client reads it; see rlc_first_input(). Together
they let a command be typed while the user is halfway a line: take the line out, type the command and put the line back when the client
asks for the next one. <-input answers tuple(Text, Tail): the text of that line and the number of grapheme clusters behind the caret,
which is what ->send_input needs to put the caret back.
"""
@pce function getInputTerminalImage(ti::TerminalImage)::Union{Nothing, PceTuple}
    b = ti.data
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    (b === nothing || !rlc_first_input(b, sl, sc, el, ec)) && return nothing

    if rlc_sel_lt(b, b.caret_y, b.caret_x, sl[], sc[])
        tail = rlc_cluster_distance(b, sl[], sc[], el[], ec[])
    else
        tail = rlc_cluster_distance(b, b.caret_y, b.caret_x, el[], ec[])
    end

    text = rlc_read_from_window(b, sl[], sc[], el[], ec[], "\n", 0)
    text === nothing && return nothing
    str = TCHAR2String(text)
    str === nothing && return nothing

    return answerObject(GD.ClassTuple, str, toInt(tail))
end

# PORT: terminal.c clearInputTerminalImage
@pce function clearInputTerminalImage(ti::TerminalImage)::status
    b = ti.data
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    (b === nothing || !rlc_first_input(b, sl, sc, el, ec)) && return FAIL

    rlc_delete_input(b, sl[], sc[], el[], ec[])
    return SUCCEED
end

# PORT: terminal.c sendInputTerminalImage
@pce function sendInputTerminalImage(
    ti::TerminalImage, text::CharArray, tail::PceInt
)::status
    b = ti.data
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)
    ulen = Ref(0)

    (b === nothing || !rlc_first_input(b, sl, sc, el, ec)) && return FAIL

    u = stringToUTF8(text.data, ulen)
    rlc_send_pasted(b, u, ulen[]) || return FAIL

    if notDefault(tail)
        left = b.app_escape ? S_ESC * "OD" : S_ESC * "[D"

        for _ in 1:valInt(tail)        # the caret back where it was
            rlc_send(b, left, ncodeunits(left))
        end
    end

    return SUCCEED
end

# PORT: terminal.c cuaKeyAsPrefixTerminalImage
"""
->cua_key_as_prefix: is ^X (or ^C) the prefix key it usually is, rather than cut? Answers the question keybinding.c asks for
`prefix_or_cut`, and mirrors editor->cua_key_as_prefix: a prefix unless there is something here to take and the user stops at the one
key. We ask for a selection in the input, not just any selection, since that is all ->cut can act on.
"""
@pce function cuaKeyAsPrefixTerminalImage(ti::TerminalImage, ev::EventObj)::status
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    instanceOfObject(ev, GD.ClassEvent) && valInt(ev.buttons) & BUTTON_shift != 0 &&
        return SUCCEED

    rlc_selection_in_input(ti.data, sl, sc, el, ec) || return SUCCEED

    ws_wait_for_key(250) && return SUCCEED # another key follows: a prefix

    return FAIL
end

# PORT: terminal.c cutTerminalImage
"""
->cut: copy the selection and delete it. Only inside the line being edited: a cut that quietly did no more than copy would be worse
than a key that does nothing.
"""
@pce function cutTerminalImage(ti::TerminalImage)::status
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)

    rlc_selection_in_input(ti.data, sl, sc, el, ec) || return FAIL

    return sendPCE(ti, NAME_copy, NAME_clipboard) && sendPCE(ti, NAME_deleteSelection)
end

# PORT: terminal.c cursorEndTerminalImage
@pce function cursorEndTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data
    seq = final_seq(Int('F'), 0, b.app_escape)

    rlc_send(b, seq, ncodeunits(seq))
    return SUCCEED
end

# PORT: terminal.c cursorHomeTerminalImage
@pce function cursorHomeTerminalImage(ti::TerminalImage)::status
    b::RlcData = ti.data
    seq = final_seq(Int('H'), 0, b.app_escape)

    rlc_send(b, seq, ncodeunits(seq))
    return SUCCEED
end

# ->cursor_page_up, ->cursor_page_down: scroll the scroll back by a page. These are what the Page Up and Page Down keys are bound
# to while the window owns them; a client that owns them instead is sent `CSI 5~'/`CSI 6~' by ->typed.

# PORT: terminal.c cursorPageUpTerminalImage
@pce function cursorPageUpTerminalImage(ti::TerminalImage)::status
    return sendPCE(ti, NAME_scrollVertical, NAME_backwards, NAME_page, toInt(900))
end

# PORT: terminal.c cursorPageDownTerminalImage
@pce function cursorPageDownTerminalImage(ti::TerminalImage)::status
    return sendPCE(ti, NAME_scrollVertical, NAME_forwards, NAME_page, toInt(900))
end

# PORT: terminal.c saveLinesTerminalImage
@pce function saveLinesTerminalImage(ti::TerminalImage, lines::PceInt)::status
    b = ti.data

    if b !== nothing                   # not while initialising
        rlc_set_height(b, valInt(lines))
        lines = toInt(b.height)
        rlc_request_redraw(b)
    end
    @assign ti save_lines lines

    return SUCCEED
end

# PORT: terminal.c scrollPastEndTerminalImage
"""
->scroll_past_end: @on allows scrolling down until the last line is at the top of the window, leaving the rest of it empty for what
comes next. Switching it off scrolls back if the window is past the end.
"""
@pce function scrollPastEndTerminalImage(ti::TerminalImage, val::BoolObj)::status
    if ti.scroll_past_end != val
        b = ti.data

        @assign ti scroll_past_end val
        if b !== nothing && val == OFF
            rlc_set_view(b, rlc_clamp_window_start(b, b.window_start))
            b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
            rlc_request_redraw(b)
        end
        b !== nothing && rlc_update_scrollbar(b)
    end

    return SUCCEED
end

# PORT: terminal.c refreshTerminalImage
@pce function refreshTerminalImage(ti::TerminalImage)::status
    b = ti.data
    if b !== nothing
        b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
        rlc_request_redraw(b)
    end
    return SUCCEED
end

# ── fonts, styles, automatic links ──

# PORT: terminal.c same_pitch_font
@pce function same_pitch_font(f1::FontObj, f2::FontObj)::Bool
    return getAdvanceFont(f1, NAME_x) == getAdvanceFont(f2, NAME_x)
end

# PORT: terminal.c variant_font
"""
Resolve one of the variants of <-font: the boldened, the slanted and the boldened slanted one. @default means "derive it from <-font".
Whatever we end up with must advance by the same amount as the regular font: the cell grid comes from that font alone, so a variant of
another pitch would put its glyphs beside the cells they belong to. Such a variant is derived from <-font instead. If the derived
variant does not fit either, the variant becomes @nil and the painter falls back to a font that does fit. `style` is the font style to
derive and `weight` its weight, which only the boldened slanted variant needs to name.
"""
@pce function variant_font(font::FontObj, var::FontObj, style::Name, weight::Name)::FontObj
    isNil(var) && return var

    derived::FontObj = newObject(GD.ClassFont, font.family, style, font.points, weight)
    isDefault(var) && (var = derived)

    if var != font && !same_pitch_font(font, var)
        if var != derived && same_pitch_font(font, derived)
            var = derived
        else
            Cprintf("%s: pitch differs from %s; ignored\n", pp(var), pp(font))
            var = FontObj(NIL)
        end
    end

    return var
end

# PORT: terminal.c assign_variant_fonts
"""
Fill the three variant slots from `bold`, `italic` and `bold_italic`, each of which may be @default to have it derived from <-font.
Used both by ->font and by ->initialise, where the slots arrive from the class variables and are as much in need of the pitch check.
"""
@pce function assign_variant_fonts(
    ti::TerminalImage, bold::FontObj, italic::FontObj, bold_italic::FontObj
)::Nothing
    font = ti.font

    @assign ti bold_font variant_font(font, bold, NAME_bold, DEFAULT)
    @assign ti italic_font variant_font(font, italic, NAME_italic, DEFAULT)
    @assign ti bold_italic_font variant_font(font, bold_italic, NAME_italic, NAME_bold)
end

# PORT: terminal.c fontTerminalImage
@pce function fontTerminalImage(
    ti::TerminalImage, font::FontObj, bold::FontObj, italic::FontObj, bold_italic::FontObj
)::status
    @assign ti font font
    assign_variant_fonts(ti, bold, italic, bold_italic)
    requestComputeGraphical(ti, DEFAULT)
    changedEntireImageGraphical(ti)

    return SUCCEED
end

# PORT: terminal.c backgroundTerminalImage
@pce function backgroundTerminalImage(ti::TerminalImage, bg::Colour)::status
    @assign ti background bg
    return refreshTerminalImage(ti)
end

# PORT: terminal.c selectionStyleTerminalImage
@pce function selectionStyleTerminalImage(ti::TerminalImage, sel::Style)::status
    @assign ti selection_style sel
    return refreshTerminalImage(ti)
end

# PORT: terminal.c isearchStyleTerminalImage
@pce function isearchStyleTerminalImage(ti::TerminalImage, s::Style)::status
    @assign ti isearch_style s
    return refreshTerminalImage(ti)
end

# PORT: terminal.c isearchOtherStyleTerminalImage
@pce function isearchOtherStyleTerminalImage(ti::TerminalImage, s::Style)::status
    @assign ti isearch_other_style s
    return refreshTerminalImage(ti)
end

# PORT: terminal.c nfdStyleTerminalImage
@pce function nfdStyleTerminalImage(ti::TerminalImage, s::Style)::status
    @assign ti nfd_style s
    return refreshTerminalImage(ti)
end

# PORT: terminal.c foldStyleTerminalImage
@pce function foldStyleTerminalImage(ti::TerminalImage, s::Style)::status
    @assign ti fold_style s
    return refreshTerminalImage(ti)
end

# PORT: terminal.c linkStyleTerminalImage
@pce function linkStyleTerminalImage(ti::TerminalImage, s::Style)::status
    @assign ti link_style s
    return refreshTerminalImage(ti)
end

# PORT: terminal.c linkArmedStyleTerminalImage
@pce function linkArmedStyleTerminalImage(ti::TerminalImage, s::Style)::status
    @assign ti link_armed_style s
    return refreshTerminalImage(ti)
end

# PORT: terminal.c validAutoLink
"""
An element of <-auto_links is a regex, whose match becomes the target of the link, or tuple(Regex, Template), where a backslash and a
digit in the template are replaced by what that register matched.
"""
@pce function validAutoLink(pattern::PceAny)::status
    if instanceOfObject(pattern, GD.ClassTuple)
        t::PceTuple = pattern

        if !instanceOfObject(t.second, GD.ClassCharArray)
            return errorPce(t.second, NAME_unexpectedType, nameToType(NAME_charArray))
        end
        pattern = t.first
    end
    if !instanceOfObject(pattern, GD.ClassRegex)
        return errorPce(pattern, NAME_unexpectedType, nameToType(NAME_regex))
    end

    return compile_search_regex(pattern)
end

# PORT: terminal.c autoLinksTerminalImage
@pce function autoLinksTerminalImage(ti::TerminalImage, patterns::Chain)::status
    b = ti.data

    if notNil(patterns)
        local cell
        @for_cell cell patterns begin
            @TRY validAutoLink(cell.value)
        end
    end

    @assign ti auto_links patterns
    if b !== nothing
        rlc_autolink_reset(b)
        rlc_request_redraw(b)
    end

    return SUCCEED
end

# PORT: terminal.c autoLinkTerminalImage
@pce function autoLinkTerminalImage(
    ti::TerminalImage, re::PceRegex, template::CharArray
)::status
    pattern::PceAny = re

    notDefault(template) && (pattern = newObject(GD.ClassTuple, re, template))
    @TRY validAutoLink(pattern)
    isNil(ti.auto_links) && @assign ti auto_links newObject(GD.ClassChain)
    appendChain(ti.auto_links, pattern)

    return autoLinksTerminalImage(ti, ti.auto_links)
end

# PORT: terminal.c ansiColoursTerminalImage
@pce function ansiColoursTerminalImage(ti::TerminalImage, colours::PceVector)::status
    @assign ti ansi_colours colours
    return refreshTerminalImage(ti)
end

# PORT: terminal.c windowLabelTerminalImage
"""
Not `window ->label`: that is delegated to the <-decoration and wraps the window in a window_decorator to put a label on it, which is
not what a client asking for a window title means. Where the title does belong depends on where the window is shown, so hand it to the
window and let `window ->window_label` and whoever overrules it decide.
"""
@pce function windowLabelTerminalImage(ti::TerminalImage, label::CharArray)::status
    sw = getWindowGraphical(ti)

    sw !== nothing && return sendPCE(sw, NAME_windowLabel, label)

    return FAIL
end

# PORT: terminal.c insertTerminalImage
@pce function insertTerminalImage(ti::TerminalImage, ca::CharArray)::status
    s = ca.data

    rlc_begin_output(ti.data)
    if s.s_iswide
        for i in 0:(s.s_size - 1)
            rlc_putansi(ti.data, Int(s.s_textW[s.offset + i + 1]))
        end
    else
        for i in 0:(s.s_size - 1)
            rlc_putansi(ti.data, Int(s.s_textA[s.offset + i + 1]))
        end
    end
    rlc_update(ti.data)

    return SUCCEED
end

# PORT: terminal.c sendTerminalImage
@pce function sendTerminalImage(ti::TerminalImage, ca::CharArray)::status
    ulen = Ref(0)
    u8 = stringToUTF8(ca.data, ulen)

    rlc_input_to_screen(ti.data)
    return rlc_send(ti.data, u8, ulen[]) == ulen[]
end

# PORT: terminal.c getPtyNameTerminalImage
@pce function getPtyNameTerminalImage(ti::TerminalImage)::Union{Nothing, Name}
    @static if Sys.iswindows()
        return Name(NIL)
    else
        b::RlcData = ti.data

        if isempty(b.pty.slave_name)
            rlc_open_pty_pair(b) || return nothing
        end

        return CtoName(b.pty.slave_name)
    end
end

# ── TEMPORARY STUFF ─────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c printTerminalImage
@pce function printTerminalImage(ti::TerminalImage, start::PceInt, count::PceInt)::status
    b::RlcData = ti.data
    Cprintf("################\n")
    Cprintf("# first = %d; last = %d; window_start = %d\n", b.first, b.last, b.window_start)

    from = isDefault(start) ? b.window_start : valInt(start)
    lines = isDefault(count) ? b.window_size : valInt(count)

    Dprint_lines(b, from, rlc_add_lines(b, from, lines))

    return SUCCEED
end
