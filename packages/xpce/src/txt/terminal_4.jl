# ORIGINAL: lines 4988-6530 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: moving the
# caret of the line editor, the selection, its text, the buffer as one text, matches, auto links, the caret and the scroll bar.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: terminal.c rlc_editing_line
"""
Is a line editor there to understand a request to move its caret? A client that marks its prompts is taken at its word. One that does
not leaves us with bracketed paste, which a line editor turns on while it owns the input and off while a command runs. Which of the
two is asked is decided per prompt: turning bracketed paste on without marking what follows is how a shell that never heard of OSC
133 takes this window over.
"""
@pce function rlc_editing_line(b::RlcData)::Bool
    return b.prompt_marks ? b.input_active : b.bracketed_paste_mode
end

# PORT: terminal.c rlc_input_start
"""
Where the line being edited starts, if the client marked it and the mark is still on the line the caret is on. Scrolling the mark out
of the buffer or off its line leaves it behind, so it is checked rather than trusted.
"""
@pce function rlc_input_start(b::RlcData, line::Int, sl::Ref{Int}, sc::Ref{Int})::Bool
    if b.input_active &&
        rlc_between(b, b.first, b.last, b.input_line) &&
        rlc_logical_start(b, b.input_line) == rlc_logical_start(b, line)
        sl[] = b.input_line
        sc[] = b.input_char
        return true
    end

    return false
end

# PORT: terminal.c rlc_line_in_input
"""
Is `line` part of the input being edited? The caret's logical line always is. If the client marked where the input starts, so is every
line from there to the end of the buffer: an input with newlines in it spans several logical lines, and while it is being edited
nothing is written below it. See also rlc_input_range().
"""
@pce function rlc_line_in_input(b::RlcData, line::Int)::Bool
    rlc_between(b, b.first, b.last, line) || return false

    rlc_logical_start(b, line) == rlc_logical_start(b, b.caret_y) && return true

    return b.prompt_marks && b.input_active &&
           rlc_between(b, b.first, b.last, b.input_line) &&
           rlc_between(b, b.input_line, b.last, line) &&
           rlc_between(b, b.input_line, b.last, b.caret_y)
end

# PORT: terminal.c rlc_caret_move
"""
Walk the caret of the line being edited from (fl, fc) to (line, chr) by handing the client cursor keys. We do not move it ourselves:
the program on the terminal owns the line, and only it knows what a step across a grapheme cluster costs.
"""
@pce function rlc_caret_move(b::RlcData, fl::Int, fc::Int, line::Int, chr::Int)::Nothing
    if rlc_sel_lt(b, line, chr, fl, fc)
        n = rlc_cluster_distance(b, line, chr, fl, fc)
        seq = b.app_escape ? S_ESC * "OD" : S_ESC * "[D"
    else
        n = rlc_cluster_distance(b, fl, fc, line, chr)
        seq = b.app_escape ? S_ESC * "OC" : S_ESC * "[C"
    end

    for _ in 1:n
        rlc_send(b, seq, ncodeunits(seq))
    end
end

# PORT: terminal.c rlc_caret_to
"Ask for the caret at (line, chr), counting from where it is now."
@pce function rlc_caret_to(b::RlcData, line::Int, chr::Int)::Nothing
    rlc_caret_move(b, b.caret_y, b.caret_x, line, chr)
end

# PORT: terminal.c rlc_caret_track
"""
The same, for the mouse. A drag asks on every motion event, which is faster than the round trip through the client: counting from the
caret on the screen would count the keys still under way a second time and walk past the pointer. Count from where those keys leave it
instead. Only for as long as the gesture lasts: ->ms_left_down drops the bookkeeping, so anything else that moves the caret in between
is no concern of ours.
"""
@pce function rlc_caret_track(b::RlcData, line::Int, chr::Int)::Nothing
    fl = b.caret_asked.valid ? b.caret_asked.line : b.caret_y
    fc = b.caret_asked.valid ? b.caret_asked.chr : b.caret_x

    rlc_caret_move(b, fl, fc, line, chr)
    b.caret_asked.line = line
    b.caret_asked.chr = chr
    b.caret_asked.valid = true
end

# PORT: terminal.c rlc_caret_to_position
@pce function rlc_caret_to_position(b::RlcData, line::Int, chr::Int)::Bool
    sl, sc = Ref(0), Ref(0)

    rlc_editing_line(b) || return false # nobody is editing a line

    rlc_line_in_input(b, line) || return false

    if rlc_input_start(b, line, sl, sc) && rlc_sel_lt(b, line, chr, sl[], sc[])
        line = sl[]                    # a click in the prompt means
        chr = sc[]                     # the start of the input
    end

    rlc_caret_track(b, line, chr)

    return true
end

# PORT: terminal.c rlc_caret_to_selection_end
"""
Put the caret where the pointer at (x, y) leaves the selection it is making: at the end of it the pointer is at, as dragging over text
does in an editor. For a selection by the character that is the pointer itself; for one by word or line it is the end of the word or
the line the pointer is in, which is the end of the selection away from where the gesture started.

Nothing happens if that end is not in the line being edited: a selection made over the output above it is not the caret's business.
"""
@pce function rlc_caret_to_selection_end(b::RlcData, x::Int, y::Int)::Bool
    linep, chrp = Ref(0), Ref(0)

    rlc_translate_mouse(b, x, y, linep, chrp)
    line = linep[]
    chr = chrp[]

    if b.sel_unit != SEL_CHAR && rlc_has_selection(b)
        if rlc_sel_lt(b, line, chr, b.sel_org_line, b.sel_org_char)
            line = b.sel_start_line
            chr = b.sel_start_char
        else
            line = b.sel_end_line
            chr = b.sel_end_char
        end
    end

    return rlc_caret_to_position(b, line, chr)
end

# PORT: terminal.c rlc_logical_end
"""
The last position of the logical line `line` is part of: the end of the text on the last of its soft-wrapped rows.
"""
@pce function rlc_logical_end(b::RlcData, line::Int, el::Ref{Int}, ec::Ref{Int})::Nothing
    while line != b.last && b.lines[line + 1].softreturn
        line = NextLine(b, line)
    end

    el[] = line
    ec[] = b.lines[line + 1].size
end

# PORT: terminal.c rlc_input_range
"""
Where the input being edited runs: from where the client marked it (OSC 133 `B`) to the end of its text. Without newlines in it that
is the end of the logical line of the caret. An input with newlines -- a multi-line query pasted or recalled from the history --
spans several logical lines, and as nothing is written below an input while it is edited, it ends with the text in the buffer. Empty
rows below that text are not part of it: the line editor may leave them behind when the input shrinks.

Fails unless the caret is in the input, as it is whenever the client is editing it.
"""
@pce function rlc_input_range(
    b::RlcData, sl::Ref{Int}, sc::Ref{Int}, el::Ref{Int}, ec::Ref{Int}
)::Bool
    if !b.prompt_marks || !b.input_active ||
        !rlc_between(b, b.first, b.last, b.input_line) ||
        !rlc_between(b, b.input_line, b.last, b.caret_y)
        return false
    end

    sl[] = b.input_line
    sc[] = b.input_char

    line = b.last
    while line != b.caret_y && line != b.input_line && b.lines[line + 1].size == 0
        line = PrevLine(b, line)
    end
    rlc_logical_end(b, line, el, ec)
    if rlc_sel_lt(b, el[], ec[], sl[], sc[])
        el[] = sl[]                    # nothing typed behind the mark
        ec[] = sc[]
    end

    return true
end

# PORT: terminal.c rlc_selection_range
"""
The selection ordered: (sl,sc) is where it starts in the text and (el,ec) where it ends, whichever of the two the user anchored it at.
"""
@pce function rlc_selection_range(
    b::RlcData, sl::Ref{Int}, sc::Ref{Int}, el::Ref{Int}, ec::Ref{Int}
)::Nothing
    if rlc_sel_lt(b, b.sel_start_line, b.sel_start_char, b.sel_end_line, b.sel_end_char)
        sl[] = b.sel_start_line
        sc[] = b.sel_start_char
        el[] = b.sel_end_line
        ec[] = b.sel_end_char
    else
        sl[] = b.sel_end_line
        sc[] = b.sel_end_char
        el[] = b.sel_start_line
        ec[] = b.sel_start_char
    end
end

# PORT: terminal.c rlc_selection_in_input
"""
Is the selection entirely inside the input being edited (see rlc_input_range())? If so, answer its range, ordered. Only then may we
delete it: anything else on the screen is output, which we cannot take back.
"""
@pce function rlc_selection_in_input(
    b::RlcData, sl::Ref{Int}, sc::Ref{Int}, el::Ref{Int}, ec::Ref{Int}
)::Bool
    isl, isc, iel, iec = Ref(0), Ref(0), Ref(0), Ref(0)

    if !rlc_editing_line(b) || !rlc_has_selection(b) ||
        !rlc_input_range(b, isl, isc, iel, iec)
        return false
    end

    rlc_selection_range(b, sl, sc, el, ec)

    return !rlc_sel_lt(b, sl[], sc[], isl[], isc[]) && # at or after the prompt
           !rlc_sel_lt(b, iel[], iec[], el[], ec[]) # not past the text
end

# PORT: terminal.c rlc_selection_on_input
"""
Does the selection cover any of the text being edited? Where rlc_selection_in_input() asks whether we may edit the selection, this
asks only whether editing the line can leave it standing over something else, so a selection that runs from the output into the input
counts too. The prompt in front of the input does not: it is redrawn as it was.
"""
@pce function rlc_selection_on_input(b::RlcData)::Bool
    sl, sc, el, ec = Ref(0), Ref(0), Ref(0), Ref(0)
    isl, isc, lel, lec = Ref(0), Ref(0), Ref(0), Ref(0)

    if !rlc_editing_line(b) || !rlc_has_selection(b) ||
        !rlc_input_range(b, isl, isc, lel, lec)
        return false
    end

    rlc_selection_range(b, sl, sc, el, ec)

    return rlc_sel_lt(b, sl[], sc[], lel[], lec[]) && # starts before its end
           rlc_sel_lt(b, isl[], isc[], el[], ec[]) # ends after its start
end

# PORT: terminal.c rlc_first_input
"""
Is the client reading the first line of a command, and if so, where does that line run? As rlc_input_range(): from where the client
marked its input (OSC 133 `B`) to the end of its text, which may hold newlines.

Only a prompt the client does not mark `k=s` counts. A `k=s` prompt asks for more of an input the client has not finished collecting,
and what it has read of it cannot be taken back. The Prolog toplevel is such a client: once the prompt of a query is used, everything
it reads is a continuation, a read/1 of the goal that runs included. A client that marks no prompts tells us nothing, and neither does
bracketed paste: it is on for every line that is edited, not just for the first.
"""
@pce function rlc_first_input(
    b::RlcData, sl::Ref{Int}, sc::Ref{Int}, el::Ref{Int}, ec::Ref{Int}
)::Bool
    return !b.input_continued && rlc_input_range(b, sl, sc, el, ec)
end

# PORT: terminal.c rlc_anchor_selection
# SYNC 11.0.4: 7878165cc
"""
A gesture of ours starts a selection at (line, chr): extending it keeps that end. A double or triple click anchors it too, rather
than leaving that to the click before it, which need not be on the same cell.
"""
@pce function rlc_anchor_selection(b::RlcData, line::Int, chr::Int)::Nothing
    b.sel_org_line = line
    b.sel_org_char = chr
    b.sel_anchored = true
    return nothing
end

# PORT: terminal.c rlc_start_selection
@pce function rlc_start_selection(b::RlcData, x::Int, y::Int)::Nothing
    l, c = Ref(0), Ref(0)

    rlc_translate_mouse(b, x, y, l, c)
    b.sel_unit = SEL_CHAR
    b.sel_word = false
    rlc_anchor_selection(b, l[], c[])
    rlc_set_selection(b, l[], c[], l[], c[])
end

# PORT: terminal.c rlc_drop_selection
# SYNC 11.0.4: 7878165cc
"Forget the selection and where it started, as when the text it was made over is gone."
@pce function rlc_drop_selection(b::RlcData)::Nothing
    b.sel_word = false
    b.sel_unit = SEL_CHAR
    b.sel_anchored = false
    rlc_set_selection(b, 0, 0, 0, 0)
end

# PORT: terminal.c rlc_clicked_link
@pce function rlc_clicked_link(b::RlcData, x::Int, y::Int)::Union{Nothing, Vector{uchar_t}}
    l, c = Ref(0), Ref(0)

    rlc_translate_mouse(b, x, y, l, c)
    if b.sel_unit == SEL_CHAR && b.sel_org_line == l[] && b.sel_org_char == c[]
        hr = b.lines[l[] + 1].links
        while hr !== nothing
            c[] >= hr.start && c[] <= hr.start + hr.length && return hr.link
            hr = hr.next
        end
    end

    return nothing
end

# PORT: terminal.c rlc_href_at
"""
Locate the href at viewport (x,y), or `nothing`. When found, (l,c) record the line ring index and cell of the hit, useful for redraw
scheduling.
"""
@pce function rlc_href_at(
    b::RlcData, x::Int, y::Int,
    line_out::Union{Nothing, Ref{Int}}, cell_out::Union{Nothing, Ref{Int}}
)::Union{Nothing, href}
    lp, cp = Ref(0), Ref(0)

    rlc_translate_mouse(b, x, y, lp, cp)
    c = cp[]
    tl = b.lines[lp[] + 1]
    if c >= 0 && c < tl.size && (tl.text::Vector{text_char_terminal})[c + 1].flags.link
        hr = tl.links
        while hr !== nothing
            if c >= hr.start && c <= hr.start + hr.length
                line_out !== nothing && (line_out[] = lp[])
                cell_out !== nothing && (cell_out[] = c)
                return hr
            end
            hr = hr.next
        end
    end
    return nothing
end

# PORT: terminal.c rlc_over_link
@pce function rlc_over_link(b::RlcData, x::Int, y::Int)::Union{Nothing, Vector{uchar_t}}
    hr = rlc_href_at(b, x, y, nothing, nothing)
    return hr !== nothing ? hr.link : nothing
end

# PORT: terminal.c rlc_between
"v >= f && v <= t"
@pce function rlc_between(b::RlcData, f::Int, t::Int, v::Int)::Bool
    h = rlc_count_lines(b, b.first, v)

    h >= rlc_count_lines(b, b.first, f) && h <= rlc_count_lines(b, b.first, t) &&
        return true

    return false
end

# PORT: terminal.c rlc_word_selection
@pce function rlc_word_selection(b::RlcData, x::Int, y::Int)::Nothing
    lp, cp = Ref(0), Ref(0)

    # Before rlc_set_selection(), which is what works out the matches: picking a word says to look for that word.
    b.sel_word = true

    rlc_translate_mouse(b, x, y, lp, cp)
    l = lp[]
    c = cp[]
    rlc_anchor_selection(b, l, c)
    if rlc_between(b, b.first, b.last, l)
        tl = b.lines[l + 1]

        if c < tl.size &&
            rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[c + 1].code)
            # Walk backward one grapheme cluster at a time. rlc_is_word_char is checked on the cluster's BASE cell (combining
            # marks and wide-char placeholders are not word characters themselves).
            f = c
            while f > 0
                p = rlc_cluster_prev(tl, f)
                rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[p + 1].code) ||
                    break
                f = p
            end

            # Walk forward one cluster at a time; t ends up past the last selected cluster (including its trailing combining
            # marks).
            t = c
            while t < tl.size
                rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[t + 1].code) ||
                    break
                t = rlc_cluster_next(tl, t)
            end

            rlc_set_selection(b, l, f, l, t)
        end
    end

    b.sel_unit = SEL_WORD
end

# PORT: terminal.c rlc_line_selection
@pce function rlc_line_selection(b::RlcData, x::Int, y::Int)::Nothing
    lp, cp = Ref(0), Ref(0)

    b.sel_word = false
    rlc_translate_mouse(b, x, y, lp, cp)
    l = lp[]
    rlc_anchor_selection(b, l, cp[])
    if rlc_between(b, b.first, b.last, l)
        tl = b.lines[l + 1]

        rlc_set_selection(b, l, 0, l, tl.size)
    end

    b.sel_unit = SEL_LINE
end

# PORT: terminal.c rlc_extend_selection
@pce function rlc_extend_selection(b::RlcData, x::Int, y::Int)::Nothing
    lp, cp = Ref(0), Ref(0)
    el = b.sel_org_line
    ec = b.sel_org_char

    rlc_translate_mouse(b, x, y, lp, cp)
    l = lp[]
    c = cp[]
    if rlc_sel_lt(b, l, c, b.sel_org_line, b.sel_org_char) # Backward
        if b.sel_unit == SEL_WORD
            if rlc_between(b, b.first, b.last, l)
                tl = b.lines[l + 1]

                # Start point: walk backward one cluster at a time while the cluster's base is a word character.
                if c < tl.size &&
                    rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[c + 1].code)
                    while c > 0
                        p = rlc_cluster_prev(tl, c)
                        rlc_is_word_char(
                            b, (tl.text::Vector{text_char_terminal})[p + 1].code
                        ) || break
                        c = p
                    end
                end
            end
            if rlc_between(b, b.first, b.last, el)
                tl = b.lines[el + 1]

                # End point: walk forward past word clusters, landing just after the last one (including its trailing
                # combining marks).
                if ec < tl.size &&
                    rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[ec + 1].code)
                    while ec < tl.size && rlc_is_word_char(
                        b, (tl.text::Vector{text_char_terminal})[ec + 1].code
                    )
                        ec = rlc_cluster_next(tl, ec)
                    end
                end
            end
        elseif b.sel_unit == SEL_LINE
            ec = b.width
            c = 0
        end
        rlc_set_selection(b, l, c, el, ec)
    elseif rlc_sel_lt(b, b.sel_org_line, b.sel_org_char, l, c) # forward
        if b.sel_unit == SEL_WORD
            if rlc_between(b, b.first, b.last, l)
                tl = b.lines[l + 1]

                # End point: walk forward past word clusters.
                if c < tl.size &&
                    rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[c + 1].code)
                    while c < tl.size && rlc_is_word_char(
                        b, (tl.text::Vector{text_char_terminal})[c + 1].code
                    )
                        c = rlc_cluster_next(tl, c)
                    end
                end
            end
            if rlc_between(b, b.first, b.last, el)
                tl = b.lines[el + 1]

                # Start point: walk backward one cluster at a time.
                if ec < tl.size &&
                    rlc_is_word_char(b, (tl.text::Vector{text_char_terminal})[ec + 1].code)
                    while ec > 0
                        p = rlc_cluster_prev(tl, ec)
                        rlc_is_word_char(
                            b, (tl.text::Vector{text_char_terminal})[p + 1].code
                        ) || break
                        ec = p
                    end
                end
            end
        elseif b.sel_unit == SEL_LINE
            ec = 0
            c = b.width
        end

        rlc_set_selection(b, el, ec, l, c)
    end
end

# PORT: terminal.c rlc_select_all
@pce function rlc_select_all(b::RlcData)::Nothing
    b.sel_word = false
    rlc_set_selection(b, b.first, 0, b.last, b.width)
end

# SYNC: 11.1.0 xpce f7e603728
# PORT: terminal.c CLIPBOARD_NEWLINE
const CLIPBOARD_NEWLINE = Sys.iswindows() ? "\r\n" : "\n"

# PORT: terminal.c rlc_read_from_window
"""
Text of the region that starts at cell `sc` of line `sl` and ends before cell `ec` of line `el`, with `sep` between lines that are not
soft-wrapped continuations of the line above.

The separator is the caller's because the clipboard and the search index space want different ones. Text handed to another program
carries the platform's line end (CLIPBOARD_NEWLINE); the index space of <-find and friends is defined with a single "\\n", as a
two-character separator would make the distance between the start and the end of a match depend on how many line breaks it spans.
"""
@pce function rlc_read_from_window(
    b::RlcData, sl::Int, sc::Int, el::Int, ec::Int, sep::String, skip::Int
)::Union{Nothing, Vector{uchar_t}}
    # Order the endpoints in the ring, not by their bare indices: once the ring has wrapped, the end of a region that spans the
    # wrap has the smaller index. Comparing the indices themselves rejected exactly the selections covering both ends of the
    # buffer -- which is what select-all does once the terminal has scrolled.
    if rlc_count_lines(b, b.first, el) < rlc_count_lines(b, b.first, sl) ||
        (el == sl && ec < sc)
        return nothing                 # invalid region
    end
    buf = uchar_t[]

    while true
        tl = b.lines[sl + 1]
        e = sl == el ? ec : tl.size

        e > tl.size && (e = tl.size)

        while sc < e
            code = (tl.text::Vector{text_char_terminal})[sc + 1].code
            sc += 1
            code != 0 && push!(buf, code) # skip wide-char right-half placeholders
        end

        if sl == el || sl == b.last
            push!(buf, 0)
            return buf
        end

        hard = !tl.softreturn

        hard && append!(buf, codeunits(sep))

        sl = NextLine(b, sl)
        # `skip` passes over what stands in front of every line but the first, which is how the text of a command typed over
        # several lines is read without the continuation prompts the client drew down its left-hand side. A wrapped line has no
        # prompt of its own, so only a hard break skips.
        sc = hard ? skip : 0
    end
end

# PORT: terminal.c rlc_has_selection
@pce function rlc_has_selection(b::RlcData)::Bool
    SelEQ(b.sel_start_line, b.sel_start_char, b.sel_end_line, b.sel_end_char) &&
        return false
    return true
end

# PORT: terminal.c rlc_selection
@pce function rlc_selection(b::RlcData)::Union{Nothing, Vector{uchar_t}}
    rlc_has_selection(b) && return rlc_read_from_window(
        b, b.sel_start_line, b.sel_start_char, b.sel_end_line, b.sel_end_char,
        CLIPBOARD_NEWLINE, 0
    )
    return nothing
end

# PORT: terminal.c rlc_copy
"`to` is NAME_clipboard or NAME_primary."
@pce function rlc_copy(b::RlcData, to::Name)::Bool
    sel = rlc_selection(b)

    if sel !== nothing
        str::StringObj = TCHAR2String(sel)
        addCodeReference(str)
        sendPCE(CurrentDisplay(b.object), NAME_selection, to, str)
        @DEBUG NAME_term Cprintf("Copy to %s: \"%s\"\n", pp(to), pp(str))
        considerPreserveObject(str)

        return true
    end

    return false
end

# Selecting text says what to look for as well as what to copy: the other places it occurs on the page are shown the way the other
# matches of an incremental search are, so that picking out a variable or an atom finds the rest of them without typing it again.

# PORT: terminal.c rlc_match_word
"""
Whether what is looked for has to be a whole word. The two ways of saying so: the flag, which the box on the report bar sets and which
outlives what used it, and the way the selection was made -- picking a word with a double click says to look for that word, not for the
letters it happens to be made of.

A search takes this from the selection it was seeded with, which is why `sel_word` is left alone while one runs; an unseeded search
clears it along with the selection it starts without.
"""
@pce function rlc_match_word(b::RlcData)::Bool
    ti = b.object

    return ti !== nothing && (ti.search_word == ON || b.sel_word)
end

# PORT: terminal.c rlc_selection_needle
"""
The text of the selection to look for, or `nothing` if this is not a selection we look for.

Not every selection is one to look for. A drag over blank space, or one that runs past the end of a line, would light up most of the
screen; so would a single character, unless whole-word matching is on and a single character can be a word of its own. Those stay a
plain selection.
"""
@pce function rlc_selection_needle(b::RlcData)::Union{Nothing, Vector{uchar_t}}
    ti = b.object

    if ti === nothing ||
        rlc_isearching(b) ||       # the search owns the overlay
        rlc_alt_screen(b) ||       # the application owns the window
        !rlc_has_selection(b)
        return nothing
    end

    sel = rlc_read_from_window(
        b, b.sel_start_line, b.sel_start_char, b.sel_end_line, b.sel_end_char, "\n", 0
    )
    sel === nothing && return nothing

    len = 0
    blank = true
    q = 1
    while sel[q] != 0
        if sel[q] == UInt32('\n')      # more than a line: too much
            len = SEL_MATCH_MAX + 1
            break
        end
        iswspace(sel[q]) || (blank = false)
        len += 1
        q += 1
    end

    (blank || len > SEL_MATCH_MAX || (len < 2 && !rlc_match_word(b))) && return nothing

    return sel
end

# PORT: terminal.c rlc_str_eq_tchar
"""
Is `s` the same text as the 0-terminated `text`? What we have to compare is a string object against a freshly read selection, and
making a string object of the latter just to throw it away again is what this is here to avoid.
"""
@pce function rlc_str_eq_tchar(s::PceString, text::Vector{uchar_t})::Bool
    for i in 0:(s.s_size - 1)
        (text[i + 1] == 0 || str_fetch(s, i) != text[i + 1]) && return false
    end

    return text[s.s_size + 1] == 0
end

# PORT: terminal.c rlc_update_selection_string
"""
Keep <-selection_string on what rlc_match_spans() should look for. Called from rlc_request_redraw(), so for every change of the
selection and for every batch of output, and it does as little as it can: reading the selected text is a walk over the selection, and
neither the string object nor the repaint happens unless the text actually changed.

That repaint has to be the whole page. Unlike the selection, whose lines rlc_set_selection() can name, a match can be on any line of
the page, and a redraw only paints the lines that say they changed.
"""
@pce function rlc_update_selection_string(b::RlcData)::Nothing
    ti = b.object

    ti === nothing && return nothing

    sel = rlc_selection_needle(b)
    old = ti.selection_string

    if sel === nothing
        if notNil(old)
            @assign ti selection_string NIL
            b.changed |= CHG_CHANGED
        end
        return nothing
    end

    notNil(old) && rlc_str_eq_tchar(old.data, sel) && return nothing # nothing on the page changes

    @assign ti selection_string TCHAR2String(sel)
    b.changed |= CHG_CHANGED
end

# ── SEARCH ──────────────────────────────────────────────────────────────────────────────────────────────

# The buffer as a flat sequence of characters, which is what <-find, <-length, <-contents, ->selection and ->scroll_to address.
# Index 0 is the first character of the oldest line we still keep; a line contributes the cells that hold a character, so a wide
# character counts once and the placeholder cell of its right half not at all; a line that is not a soft-wrapped continuation is
# followed by a single newline, except for the last line.
#
# A ring line and a cell in it say where a character is; an index says how far into the text it is. The two need each other -- a
# search wants text, the selection wants cells -- and rlc_buffer_text() hands out both from the same walk, so they cannot disagree
# about which cells hold a character.
#
# Indices are relative to the oldest line we keep and therefore shift as output pushes lines out of the scroll-back. They say where
# something is now, not what it is: an index is only good until the next thing the client writes.

# PORT: terminal.c rlc_text_between
"""
Text of the lines `from` .. `to`, plus the position of each character and one more for the end.

The whole buffer is what the index space is defined over; a range of it is what the painter wants, which only ever asks about the
lines it is about to draw.
"""
@pce function rlc_text_between(
    b::RlcData, from::Int, to::Int, lenp::Ref{Int}, posp::Ref{Vector{rlc_pos}}
)::Union{Nothing, Vector{uchar_t}}
    len = 0
    line = from

    while true                         # count first: one allocation
        tl = b.lines[line + 1]

        for i in 0:(tl.size - 1)
            (tl.text::Vector{text_char_terminal})[i + 1].code != 0 && (len += 1)
        end
        line == to && break
        tl.softreturn || (len += 1)    # the newline
        line = NextLine(b, line)
    end

    text = Vector{uchar_t}(undef, len + 1)
    pos = Vector{rlc_pos}(undef, len + 1)

    i = 0
    line = from
    while true
        tl = b.lines[line + 1]

        for c in 0:(tl.size - 1)
            code = (tl.text::Vector{text_char_terminal})[c + 1].code
            if code != 0
                text[i + 1] = code
                pos[i + 1] = rlc_pos(line, c)
                i += 1
            end
        end
        if line == to
            pos[i + 1] = rlc_pos(line, tl.size) # the end: past the last cell
            break
        end
        if !tl.softreturn
            text[i + 1] = UInt32('\n')
            pos[i + 1] = rlc_pos(line, tl.size) # the newline sits at the line end
            i += 1
        end
        line = NextLine(b, line)
    end
    text[len + 1] = 0
    @pceassert i == len

    lenp[] = len
    posp[] = pos
    return text
end

# PORT: terminal.c rlc_buffer_text
@pce function rlc_buffer_text(
    b::RlcData, lenp::Ref{Int}, posp::Ref{Vector{rlc_pos}}
)::Union{Nothing, Vector{uchar_t}}
    return rlc_text_between(b, b.first, b.last, lenp, posp)
end

# Where an index is, as a line and a cell. An index that names a newline is two places at once: the end of the line it terminates and
# the start of the line below. Which one is meant depends on the side of a region it is on, so there are two of these, as there are
# for grapheme clusters one level down (rlc_snap_start(), rlc_snap_end()).

# PORT: terminal.c rlc_pos_start
@pce function rlc_pos_start(
    b::RlcData, text::Vector{uchar_t}, pos::Vector{rlc_pos}, len::Int, index::Int
)::rlc_pos
    p = pos[index + 1]

    if index < len && text[index + 1] == UInt32('\n')
        p = rlc_pos(NextLine(b, p.line), 0) # the line below starts here
    end

    return p
end

# PORT: terminal.c rlc_pos_end
@pce function rlc_pos_end(pos::Vector{rlc_pos}, index::Int)::rlc_pos
    return pos[index + 1]              # the end of the line it closes
end

# PORT: terminal.c BFETCH
"""
Character at `index`, or 0 outside the text. Word mode asks about the characters just outside a match, and nothing is a word character
beyond the ends of the buffer.
"""
@inline BFETCH(text::Vector{uchar_t}, len::Int, index::Int)::uchar_t =
    index < 0 || index >= len ? uchar_t(0) : text[index + 1]

# PORT: terminal.c ucs_match
@pce function ucs_match(
    b::RlcData, text::Vector{uchar_t}, len::Int, here::Int, s::PceString,
    exact_case::Bool, word::Bool
)::Bool
    l = s.s_size

    if word && (
        rlc_is_word_char(b, BFETCH(text, len, here - 1)) ||
        rlc_is_word_char(b, BFETCH(text, len, here + l))
    )
        return false
    end

    for i in 0:(l - 1)
        c1 = BFETCH(text, len, here + i)
        c2 = str_fetch(s, i)

        (exact_case ? c1 != c2 : towlower(c1) != towlower(c2)) && return false
    end

    return true
end

# PORT: terminal.c rlc_match_string
"""
The string the page is highlighted for: what an incremental search is looking for while one is running, and otherwise the selection,
when it is one we show the other occurrences of (see rlc_selection_needle()). `nothing` if the page carries no matches.

A search owns the overlay while it runs -- the hit is the selection, and matching the selection as well would be matching the same
string twice.
"""
@pce function rlc_match_string(b::RlcData)::Union{Nothing, PceString}
    ti = b.object

    ti === nothing && return nothing
    if rlc_isearching(b)
        return isNil(ti.search_string) ? nothing : ti.search_string.data
    end

    return isNil(ti.selection_string) ? nothing : ti.selection_string.data
end

# PORT: terminal.c rlc_match_spans
"""
Every place on the visible page where that string occurs, as cell ranges: a match that crosses a wrap makes one of these per line.

The painter asks for this while it draws, rather than the search or the selection keeping a list up to date. A redraw walks every row
of the page anyway, so looking through the page for the string as well costs a constant factor and no bookkeeping: nothing to
invalidate when a line is recycled or the window rewrapped, and nothing left behind when the search ends or the selection goes.

What it does cost is the damage. A redraw only *paints* the lines that say they changed, and a match can be on any of them, so both
the things that can change the string mark the whole window changed (see executeIsearchTerminalImage() and
rlc_update_selection_string()).
"""
@pce function rlc_match_spans(b::RlcData, spans::Vector{rlc_span}, max::Int)::Int
    needle = rlc_match_string(b)
    n = 0

    needle === nothing && return 0
    slen = needle.s_size
    slen == 0 && return 0
    ti::TerminalImage = b.object

    # Back to the start of the logical line the page starts on and forward to the end of the one it ends on: a match that
    # straddles a wrap is only found if both halves are there to be found.
    from = rlc_logical_start(b, b.window_start)
    to = if rlc_view_count(b, b.window_start, b.last) < b.window_size
        b.last
    else
        rlc_view_add(b, b.window_start, b.window_size - 1)
    end
    while to != b.last && b.lines[to + 1].softreturn
        to = NextLine(b, to)
    end

    lenp, posp = Ref(0), Ref(rlc_pos[])
    text = rlc_text_between(b, from, to, lenp, posp)
    text === nothing && return 0
    len = lenp[]
    pos = posp[]

    ec = ti.exact_case == ON
    wm = rlc_match_word(b)
    here = 0

    while n < max
        hit = ucs_find(b, text, len, here, needle, 1, 'a', ec, wm)
        hit < 0 && break

        end_ = hit + slen
        end_ > len && (end_ = len)

        i = hit
        while i < end_ && n < max      # one span per line it covers
            line = pos[i + 1].line
            first = pos[i + 1].cell
            last = first

            while i < end_ && pos[i + 1].line == line
                last = pos[i + 1].cell + 1
                i += 1
            end
            last = rlc_snap_end(b.lines[line + 1], last)

            if n > 0 && spans[n].line == line && first <= spans[n].to
                if last > spans[n].to  # runs into the one before it
                    spans[n] = rlc_span(line, spans[n].from, last)
                end
            else
                spans[n + 1] = rlc_span(line, first, last)
                n += 1
            end
        end

        here = hit + 1                 # every place it occurs, as the count does; see rlc_match_count()
    end

    return n
end

# ── AUTO LINKS ──────────────────────────────────────────────────────────────────────────────────────────

# Links found by matching <-auto_links against the text rather than marked by the client using OSC 8. They are hrefs like any other,
# so hovering, the link styles, clicking and rewrapping need not know about them. What is special is when they are found.
#
# Only what is shown needs them, so rlc_request_redraw() looks at the logical lines on the page before it works out the damage. A
# logical line is the run of lines joined by soft returns: a URL that wraps is matched as a whole and gets an href on each line it
# covers, as an OSC 8 link that wraps does (see rlc_href_continued()).
#
# Matching every pattern against the page for each chunk of output would be wasted on lines that did not change. So the lines of a
# logical line remember a hash of the text their links were found in, and while all of them hold the hash of what they hold now, those
# links are still the right ones. Nothing that changes a line needs to know about this: a line that is written to hashes differently
# and one that is freed or reused holds 0, which is never a hash.
#
# The logical line the caret is on is left alone: that is the line being written or edited, and a URL that arrives in pieces would be
# linked as each of its prefixes. The alternate screen is left alone as well: what a full screen application draws is not running text.

# PORT: terminal.c rlc_autolink_hash
@pce function rlc_autolink_hash(b::RlcData, head::Int, tail::Int)::UInt32
    h = 0x811c9dc5                     # 2166136261, FNV-1a

    line = head
    while true
        tl = b.lines[line + 1]

        for i in 0:(tl.size - 1)
            h ⊻= (tl.text::Vector{text_char_terminal})[i + 1].code
            h *= 0x01000193            # 16777619
        end
        h ⊻= 0x80000000 | (tl.size % UInt32) # where the line breaks
        h *= 0x01000193
        line == tail && break
        line = NextLine(b, line)
    end

    return h != 0 ? h : 0x00000001
end

# PORT: terminal.c rlc_osc8_cell
@pce function rlc_osc8_cell(tl::RlcTextLine, cell::Int)::Bool
    hr = tl.links
    while hr !== nothing
        !hr.autolink && cell >= hr.start && cell < hr.start + hr.length && return true
        hr = hr.next
    end

    return false
end

# PORT: terminal.c rlc_autolink_strip_line
"""
Remove the auto links of `tl` and forget what they were found in. The cells keep the link flag if an OSC 8 link covers them.
"""
@pce function rlc_autolink_strip_line(b::RlcData, tl::RlcTextLine)::Nothing
    changed = false

    prev::Union{Nothing, href} = nothing # C's `href **hp` is the link of the line or `next` of this one
    hr = tl.links
    while hr !== nothing
        next = hr.next
        if hr.autolink
            if prev === nothing
                tl.links = next
            else
                prev.next = next
            end
            i = hr.start
            while i < hr.start + hr.length && i < tl.size
                (tl.text::Vector{text_char_terminal})[i + 1] = with_flags(
                    (tl.text::Vector{text_char_terminal})[i + 1]; link=rlc_osc8_cell(tl, i)
                )
                i += 1
            end
            rlc_free_link(b, hr)
            changed = true
        else
            prev = hr
        end
        hr = next
    end

    changed && (tl.changed = true)
    tl.autolink_hash = 0
end

# PORT: terminal.c rlc_autolink_strip
@pce function rlc_autolink_strip(b::RlcData, head::Int, tail::Int)::Nothing
    line = head
    while true
        rlc_autolink_strip_line(b, b.lines[line + 1])
        line == tail && break
        line = NextLine(b, line)
    end
end

# PORT: terminal.c rlc_autolink_taken
"""
A match is not linked if any of its characters already is, or the character on either side of it. The first keeps OSC 8 links and the
patterns earlier in <-auto_links ahead of later ones. The second keeps links apart: two hrefs that touch would read as one run of link
cells.
"""
@pce function rlc_autolink_taken(
    b::RlcData, pos::Vector{rlc_pos}, len::Int, from::Int, to::Int
)::Bool
    from > 0 && (from -= 1)
    to < len && (to += 1)

    for i in from:(to - 1)
        p = pos[i + 1]
        tl = b.lines[p.line + 1]

        p.cell < tl.size && (tl.text::Vector{text_char_terminal})[p.cell + 1].flags.link &&
            return true
    end

    return false
end

# PORT: terminal.c rlc_autolink_target
"""
The target of a match: `template` with \\0 .. \\9 replaced by what the registers matched and \\\\ by a backslash, or the match itself if
there is no template. `nothing` if it is too long to be a link.
"""
@pce function rlc_autolink_target(
    re::PceRegex, text::Vector{uchar_t}, template::PceAny
)::Union{Nothing, Vector{uchar_t}}
    buf = uchar_t[]                    # holds less than ANSI_MAX_LINK, the final 0 included
    so, eo = Ref(0), Ref(0)

    if isDefault(template)
        regex_register(re, 0, so, eo)
        for i in so[]:(eo[] - 1)
            length(buf) + 1 >= ANSI_MAX_LINK && return nothing
            push!(buf, text[i + 1])
        end
    else
        s = CharArray(template).data

        i = 0
        while i < s.s_size
            c = str_fetch(s, i)

            if c == UInt32('\\') && i + 1 < s.s_size
                c2 = str_fetch(s, i + 1)

                if c2 >= UInt32('0') && c2 <= UInt32('9')
                    if regex_register(re, Int(c2) - Int('0'), so, eo)
                        for j in so[]:(eo[] - 1)
                            length(buf) + 1 >= ANSI_MAX_LINK && return nothing
                            push!(buf, text[j + 1])
                        end
                    end
                    i += 2
                    continue
                elseif c2 == UInt32('\\')
                    i += 1
                end
            end
            length(buf) + 1 >= ANSI_MAX_LINK && return nothing
            push!(buf, c)
            i += 1
        end
    end

    push!(buf, 0)
    return buf
end

# PORT: terminal.c rlc_autolink_add
"Link characters `from` .. `to` of the text, an href per line they cover."
@pce function rlc_autolink_add(
    b::RlcData, pos::Vector{rlc_pos}, from::Int, to::Int, url::Vector{uchar_t}
)::Nothing
    i = from
    while i < to
        line = pos[i + 1].line
        first = pos[i + 1].cell
        last = first

        while i < to && pos[i + 1].line == line
            last = pos[i + 1].cell + 1
            i += 1
        end
        tl = b.lines[line + 1]
        last = rlc_snap_end(tl, last)  # combining marks, wide chars

        for c in first:(last - 1)
            (tl.text::Vector{text_char_terminal})[c + 1] = with_flags(
                (tl.text::Vector{text_char_terminal})[c + 1]; link=true
            )
        end
        rlc_add_link(tl, url, first, last - first, true)
        tl.changed = true
    end
end

# PORT: terminal.c rlc_autolink_scan
@pce function rlc_autolink_scan(b::RlcData, head::Int, tail::Int)::Nothing
    ti::TerminalImage = b.object
    lenp, posp = Ref(0), Ref(rlc_pos[])
    text = rlc_text_between(b, head, tail, lenp, posp)

    text === nothing && return nothing
    len = lenp[]
    pos = posp[]

    local cell
    @for_cell cell ti.auto_links begin
        template = DEFAULT
        re = cell.value

        if instanceOfObject(re, GD.ClassTuple)
            template = PceTuple(re).second
            re = PceTuple(re).first
        end

        here = 0
        while here < len && search_ucs_regex(re, text, len, here)
            sop, eop = Ref(0), Ref(0)

            regex_register(re, 0, sop, eop)
            so = sop[]
            eo = eop[]
            if eo == so                # empty match: try the next char
                here = so + 1
                continue
            end
            here = eo

            if !rlc_autolink_taken(b, pos, len, so, eo)
                url = rlc_autolink_target(re, text, template)

                url !== nothing && rlc_autolink_add(b, pos, so, eo, url)
            end
        end
    end
end

# PORT: terminal.c rlc_autolink_line
"""
Bring the auto links of the logical line that starts at `head` up to date. Returns false if it is too long to look at, and leaves it
to the caller to strip the lines of it that it shows.
"""
@pce function rlc_autolink_line(b::RlcData, head::Int, caret_head::Int)::Bool
    tail = head
    count = 1

    while tail != b.last && b.lines[tail + 1].softreturn
        count += 1
        count > AUTOLINK_MAX_LINES && return false
        tail = NextLine(b, tail)
    end

    if head == caret_head || rlc_alt_screen(b)
        rlc_autolink_strip(b, head, tail)
        return true
    end

    h = rlc_autolink_hash(b, head, tail)
    line = head
    while true
        b.lines[line + 1].autolink_hash != h && break
        line == tail && return true    # links are up to date
        line = NextLine(b, line)
    end

    rlc_autolink_strip(b, head, tail)
    rlc_autolink_scan(b, head, tail)
    line = head
    while true
        b.lines[line + 1].autolink_hash = h
        line == tail && break
        line = NextLine(b, line)
    end

    return true
end

# PORT: terminal.c rlc_autolink_page
@pce function rlc_autolink_page(b::RlcData)::Nothing
    ti = b.object

    (ti === nothing || isNil(ti.auto_links) || emptyChain(ti.auto_links)) && return nothing

    caret_head = rlc_logical_start(b, b.caret_y)
    line = b.window_start
    prev = -1
    oversized = false

    for _ in 1:b.window_size
        if prev < 0 || !(b.lines[prev + 1].softreturn && NextLine(b, prev) == line)
            oversized = !rlc_autolink_line(b, rlc_logical_start(b, line), caret_head)
        end
        oversized && rlc_autolink_strip(b, line, line)

        line == b.last && break
        prev = line
        line = rlc_view_next(b, line)
    end
end

# PORT: terminal.c rlc_autolink_reset
"""
Forget all auto links, as the patterns changed. Lines off the page would be put right when they come into view, but the saved screen
comes back with the links it had.
"""
@pce function rlc_autolink_reset(b::RlcData)::Nothing
    line = b.first
    while true
        rlc_autolink_strip_line(b, b.lines[line + 1])
        line == b.last && break
        line = NextLine(b, line)
    end
    for i in 0:(b.saved.height - 1)
        rlc_autolink_strip_line(b, b.saved.lines[i + 1])
    end
end

# PORT: terminal.c ucs_find
"""
Index of the `times`-th match at or after (before, if `times` is negative) `here`, or -1 if there is none. `az` says whether to report
the start of the match or its end.

Unlike find_textbuffer(), which this follows in everything else, a repeat starts one character past the match it found: leaving `here`
on the hit made every repeat find the same place again.
"""
@pce function ucs_find(
    b::RlcData, text::Vector{uchar_t}, len::Int, here::Int, s::PceString, times::Int,
    az::Char, exact_case::Bool, word::Bool
)::Int
    where_ = -1
    step = times < 0 ? -1 : 1

    times == 0 && return here

    while times != 0
        hit = false

        while here >= 0 && here <= len
            if ucs_match(b, text, len, here, s, exact_case, word)
                where_ = here
                hit = true
                break
            end
            here += step
        end
        hit || return -1
        here += step                   # else the repeat finds this again
        times -= step
    end

    return az == 'a' ? where_ : where_ + s.s_size
end

# ── REPAINT ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_caret_xy
@pce function rlc_caret_xy(b::RlcData, x::Ref{Int}, y::Ref{Int})::Bool
    line = rlc_view_count(b, b.window_start, b.caret_y)

    if line < b.window_size
        y[] = line * b.ch
        # The cursor position must agree with the cell model used by click-translation, selection, and ANSI caret commands -- all
        # of which treat `caret_x` as a cell index and the visible column as the sum of tc_display_width() over cells [0,
        # caret_x). Using Pango's str_advance_utf8() here instead (for proportional fonts) would land the cursor at the pixel
        # Pango happens to advance to, which for wide emoji with font-fallback can disagree with our 2-column logical width,
        # making the caret drift one or more columns away from where the next character would be inserted.
        tl = b.lines[b.caret_y + 1]
        cols = 0
        lim = b.caret_x < tl.size ? b.caret_x : tl.size
        for i in 0:(lim - 1)
            cols += tc_display_width((tl.text::Vector{text_char_terminal})[i + 1])
        end
        b.caret_x > tl.size && (cols += b.caret_x - tl.size) # virtual cells past end
        x[] = trunc(Int, (cols + 1) * b.cw)
        return true
    end

    return false
end

# PORT: terminal.c rlc_caret_style
"The caret is drawn using the style of class text_cursor."
@pce function rlc_caret_style(b::RlcData)::Name
    return text_caret_style(b.object.font)
end

# PORT: terminal.c rlc_caret_area
"The area of the caret, relative to the terminal."
@pce function rlc_caret_area(
    b::RlcData, style::Name,
    ax::Ref{Float64}, ay::Ref{Float64}, aw::Ref{Float64}, ah::Ref{Float64}
)::Nothing
    text_caret_area(style, b.caret_px, b.caret_py, b.cw, b.ch, b.cb, ax, ay, aw, ah)
end

# PORT: terminal.c rlc_draw_caret
@pce function rlc_draw_caret(b::RlcData, x::Int, y::Int)::Nothing
    if b.caret_is_shown && !b.hide_caret && !(b.has_focus && caret_blink_hidden(b.object))
        style = rlc_caret_style(b)
        ax, ay, aw, ah = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        rlc_caret_area(b, style, ax, ay, aw, ah)
        @DEBUG NAME_caret Cprintf("Drawing caret at %.1f,%.1f\n", ax[], ay[])
        draw_text_caret(
            style, x + ax[], y + ay[], aw[], ah[], b.has_focus,
            text_caret_colour(b.has_focus)
        )
    end
end

# PORT: terminal.c changed_caret
"Change the image area where the caret is. The margin covers anti-aliasing."
@pce function changed_caret(b::RlcData)::Nothing
    if b.caret_is_shown
        ax, ay, aw, ah = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        rlc_caret_area(b, rlc_caret_style(b), ax, ay, aw, ah)
        changedImageGraphical(
            b.object, toNum(ax[] - 1), toNum(ay[] - 1), toNum(aw[] + 2), toNum(ah[] + 2)
        )
    end
end

# PORT: terminal.c blink_changed_caret
"Redraw the caret for blinking."
@pce function blink_changed_caret(gr::Graphical)::Nothing
    changed_caret(TerminalImage(gr).data)
end

# PORT: terminal.c rlc_place_caret
@pce function rlc_place_caret(b::RlcData)::Nothing
    xp, yp = Ref(0), Ref(0)

    if rlc_caret_xy(b, xp, yp)
        x = xp[]
        y = yp[]
        @DEBUG NAME_caret Cprintf("Caret at %d,%d\n", x, y)
        if b.caret_is_shown && b.caret_px == x && b.caret_py == y
            return nothing
        elseif b.caret_is_shown
            changed_caret(b)
        end
        b.caret_is_shown = true
        b.caret_px = x
        b.caret_py = y
        b.has_focus && caret_blink_reset(b.object)
        changed_caret(b)
    elseif b.caret_is_shown
        changed_caret(b)
        b.caret_is_shown = false
    end
end

# PORT: terminal.c rlc_update_scrollbar
@pce function rlc_update_scrollbar(b::RlcData)::Nothing
    ti::TerminalImage = b.object
    notNil(ti.scroll_bar) && requestComputeGraphical(ti.scroll_bar, DEFAULT)
end

# PORT: terminal.c rlc_scroll_bubble
@pce function rlc_scroll_bubble(
    b::RlcData, length::Ref{Int}, start::Ref{Int}, view::Ref{Int}
)::Nothing
    if rlc_alt_screen(b)               # no scrollback: fill the bar
        length[] = view[] = b.window_size
        start[] = 0
        return nothing
    end

    nsb_lines = rlc_view_count(b, b.first, b.last)
    nsb_start = rlc_view_count(b, b.first, b.window_start)
    nsb_view = rlc_view_count(b, b.window_start, b.last)
    nsb_view > b.window_size && (nsb_view = b.window_size)
    if rlc_scroll_past_end(b)          # room for the last line at
        nsb_lines += b.window_size - 1 # the top
        nsb_view = b.window_size
    end

    length[] = nsb_lines
    start[] = nsb_start
    view[] = nsb_view
end

# PORT: terminal.c rlc_scroll_lines
@pce function rlc_scroll_lines(b::RlcData, lines::Int)::Nothing
    lines == 0 && return nothing

    rlc_set_view(b, rlc_clamp_window_start(b, rlc_view_add(b, b.window_start, lines)))

    b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
    rlc_request_redraw(b)
end
