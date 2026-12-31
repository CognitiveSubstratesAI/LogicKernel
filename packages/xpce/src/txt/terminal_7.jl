# ORIGINAL: lines 10692-11910 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: colours and
# directories in OSC sequences, the OSC 133 marks and their blocks, osc_command(), the parser rlc_putansi(), output of the client.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# (a COLORRGBA is a UInt32; sdl/headers.jl, which declares it, comes after this file)

# PORT: terminal.c fill_rgba
"""
The 0xRRGGBB / alpha-packed COLORRGBA of an xpce graphical "fill" attribute (Colour, @default, @nil, or Pattern). Non-Colour or
unresolved fills fall back to opaque black; that keeps OSC 10 / 11 replies meaningful even when the foreground is the inherited class
default.
"""
@pce function fill_rgba(c::PceAny)::UInt32
    if c === nothing || isNil(c) || isDefault(c) || !instanceOfObject(c, GD.ClassColour)
        return RGBA(0, 0, 0, 0xff)
    end
    col = Colour(c)
    isDefault(col.rgba) && ws_named_colour(col)
    isDefault(col.rgba) && return RGBA(0, 0, 0, 0xff)
    return valInt(col.rgba) % UInt32
end

# PORT: terminal.c parse_rgb_spec
"""
Parse an xterm "rgb:R/G/B" colour spec, where each component is 1-4 hex digits, into a COLORRGBA. Each component is scaled to 8 bits
per the xterm convention (replicate or truncate as needed).
"""
@pce function parse_rgb_spec(s::AbstractVector{uchar_t}, out::Ref{UInt32})::Bool
    uc_prefix(s, "rgb:") || return false # C compares the four characters one by one
    p = 5
    ch = (0, 0, 0)
    for i in 0:2
        v = 0
        n = 0
        while n < 4
            d = hexdigit(s[p])
            d < 0 && break
            v = (v << 4) | d
            p += 1
            n += 1
        end
        n == 0 && return false
        # normalise to 8 bits
        if n == 1
            v = v * 0x11               # 0xF  -> 0xFF
        elseif n == 2                  # already 8-bit
        elseif n == 3
            v = div(v * 0xff + 0x7ff, 0xfff)
        elseif n == 4
            v = div(v * 0xff + 0x7fff, 0xffff)
        end
        ch = Base.setindex(ch, v & 0xff, i + 1)
        if i < 2
            s[p] == uchar_t('/') || return false
            p += 1
        end
    end
    s[p] == 0 || return false
    out[] = RGBA(ch[1], ch[2], ch[3], 0xff)
    return true
end

# PORT: terminal.c uc_prefix
@pce function uc_prefix(s::AbstractVector{uchar_t}, prefix::String)::Bool
    i = 1
    for c in prefix
        s[i] == uchar_t(c) || return false
        i += 1
    end

    return true
end

# PORT: terminal.c hexdigit
@pce function hexdigit(c::uchar_t)::Int
    c >= uchar_t('0') && c <= uchar_t('9') && return Int(c - uchar_t('0'))
    c >= uchar_t('a') && c <= uchar_t('f') && return Int(c - uchar_t('a')) + 10
    c >= uchar_t('A') && c <= uchar_t('F') && return Int(c - uchar_t('A')) + 10

    return -1
end

# PORT: terminal.c osc7_local_host
"""
Is `host` of an OSC 7 URL this machine? Emitters use the empty host, "localhost" or some spelling of our own name, so we compare the
first label and leave the domain out of it.
"""
@pce function osc7_local_host(host::String)::Bool
    (isempty(host) || host == "localhost") && return true

    me = getHostnamePce(GD.PCE)
    (me === nothing || !isstrA(me.data)) && return false

    return first(split(host, '.'; limit=2)) == first(split(strName(me), '.'; limit=2))
end

# PORT: terminal.c osc7_directory
"""
Decode the URL of an OSC 7 report, `file://<host>/<path>`, where the path is percent-encoded UTF-8.

`host` is set to the host of the URL, or NIL if that is us. A host means the client sits at the far end of an ssh connection and the
directory it names is one over there. The result is the directory as a Name, or NIL if the URL is unusable.
"""
@pce function osc7_directory(
    url::AbstractVector{uchar_t}, host::Ref{PceAny}
)::Union{Nothing, Name}
    hostname = UInt8[]
    path = Vector{UInt8}(undef, ANSI_MAX_LINK)

    host[] = NIL
    uc_prefix(url, "file://") || return NIL
    u = 8

    while url[u] != 0 && url[u] != uchar_t('/')
        if length(hostname) < 256 - 1 && url[u] < 0x80
            push!(hostname, url[u] % UInt8)
        else
            return NIL
        end
        u += 1
    end

    o = 1
    e = 1 + ANSI_MAX_LINK - 8          # room for a char and the 0
    while url[u] != 0
        c = url[u]

        if c == uchar_t('%')           # a percent-encoded UTF-8 byte
            d1 = hexdigit(url[u + 1])
            d1 < 0 && return NIL       # the text may end here
            d2 = hexdigit(url[u + 2])

            (d2 < 0 || (d1 == 0 && d2 == 0)) && return NIL
            c = uchar_t(d1 * 16 + d2)
            u += 2
        elseif c >= 0x80               # not encoded; encode it now
            o >= e && return NIL
            o = utf8_put_char(path, o, c)
            u += 1
            continue
        end

        o >= e && return NIL
        path[o] = c % UInt8
        o += 1
        u += 1
    end
    resize!(path, o - 1)

    @static if Sys.iswindows()
        if length(path) >= 3 && path[1] == UInt8('/') && isletter(Char(path[2])) &&
            path[2] < 0x80 && path[3] == UInt8(':')
            popfirst!(path)            # /C:/... --> C:/...
        end
    end
    isempty(path) && return NIL

    name = String(hostname)
    osc7_local_host(name) || (host[] = CtoName(name))

    return UTF8ToName(String(path))
end

# PORT: terminal.c osc9_directory
"""
Decode an OSC 9;9 report, `ESC ] 9 ; 9 ; <path> ST`. This is what Windows shells emit: a plain path, neither a URL nor encoded, and
always one on this machine. Other OSC 9 commands are notifications we have no use for.

The result is the directory as a Name, or NIL if this is not a report.
"""
@pce function osc9_directory(link::AbstractVector{uchar_t})::Union{Nothing, Name}
    path = Vector{UInt8}(undef, ANSI_MAX_LINK)

    uc_prefix(link, "9;") || return NIL

    o = 1
    e = 1 + ANSI_MAX_LINK - 8
    s = 3
    while link[s] != 0
        o >= e && return NIL
        o = utf8_put_char(path, o, link[s])
        s += 1
    end
    resize!(path, o - 1)

    isempty(path) && return NIL

    return UTF8ToName(String(path))
end

# PORT: terminal.c report_directory
"""
Tell the terminal where its client is, but only when that is news: a shell reports its directory on every prompt, and
->working_directory may be trapped to update a label or a file dialog.
"""
@pce function report_directory(b::RlcData, dir::PceAny, host::PceAny)::Nothing
    ti::TerminalImage = b.object

    if !EQ(ti.working_directory, dir) || !EQ(ti.host, host)
        sendPCE(ti, NAME_workingDirectory, dir, host)
    end
end

# OSC 133, the "semantic prompt" marks of FinalTerm that iTerm2, kitty, WezTerm and VS Code speak: `A' starts a prompt, `B' ends the
# prompt and starts the line the user edits, `C' ends that line and starts the output of what was entered, and `D' ends the output.
# Everything after the mark letter is a parameter list we have no use for.
#
# What they add up to is one terminal_block per command, kept in <-blocks of the terminal, which is what lets a block be copied,
# jumped to or folded away long after it was printed. The mouse takes its own two things from the same marks: whether the client is
# reading a line right now and where that line starts. See rlc_caret_to_position().
#
# The marks arrive more often than the commands do. `A' and `B' live inside the prompt string of the client, so it emits them again
# every time it redraws its prompt -- after a completion listing, after ^L, after every keystroke of an incremental search. A repeat
# is therefore not a new command but the same one saying where it has moved to, and the block it belongs to is re-anchored rather than
# replaced. What settles it is `C': once the line has been entered, the next `A' is a new prompt.
#
# A command can also take more than one line to type. The client asks for each of them separately -- a Prolog term is read a line at a
# time until its full stop, a shell keeps reading while a quote is open -- and marks all but the first with `A;k=s', the secondary
# prompt. Those lines are one command, and the block spans all of them.

# PORT: terminal.c rlc_last_block
"The newest block, or NULL if the client has marked nothing yet."
@pce function rlc_last_block(b::RlcData)::Union{Nothing, TerminalBlock}
    ti = b.object

    if ti !== nothing && notNil(ti.blocks)
        tail = getTailChain(ti.blocks)

        if tail !== nothing
            tb = TerminalBlock(tail)
            tb.anchors !== nothing && return tb
        end
    end

    return nothing
end

# PORT: terminal.c rlc_drop_blocks
"""
Let go of every block. Called where the text they point at is gone as a whole: a reset, and a scroll-back that was cleared.
"""
@pce function rlc_drop_blocks(b::RlcData)::Nothing
    ti = b.object

    if ti !== nothing && notNil(ti.blocks)
        @for_cell cl ti.blocks begin
            tb = TerminalBlock(cl.value)
            @assign tb terminal NIL
        end
        clearChain(ti.blocks)
    end
    b.folds = 0
end

# PORT: terminal.c rlc_expire_blocks
"""
Line `dying` is about to be recycled. Clear the anchors that named it and let go of the blocks that have nothing left.

Only the oldest blocks can be affected -- the marks of a later command landed on later lines -- so this stops at the first block that
keeps something, which is what makes it affordable to call for every line that scrolls out.
"""
@pce function rlc_expire_blocks(b::RlcData, dying::Int)::Nothing
    ti = b.object

    (ti === nothing || isNil(ti.blocks) || emptyChain(ti.blocks)) && return nothing

    while true
        head = getHeadChain(ti.blocks)
        head === nothing && return nothing
        tb = TerminalBlock(head)
        a = tb.anchors
        a === nothing && return nothing

        a.prompt_line == dying && (a.prompt_line = ANCHOR_NONE)
        a.input_line == dying && (a.input_line = ANCHOR_NONE)
        a.output_line == dying && (a.output_line = ANCHOR_NONE)
        a.end_line == dying && (a.end_line = ANCHOR_NONE)

        if a.prompt_line != ANCHOR_NONE || a.input_line != ANCHOR_NONE ||
            a.output_line != ANCHOR_NONE || a.end_line != ANCHOR_NONE
            return nothing             # it keeps something, and so do the blocks after it
        end

        isOn(tb.folded) && (b.folds -= 1)
        @assign tb terminal NIL
        deleteChain(ti.blocks, tb)
        emptyChain(ti.blocks) && return nothing
    end
end

# PORT: terminal.c block_alive
"""
Is there still a block here?

Two ways for one to end. Everything it named is gone, which is the plain case. Or it still names a line but no longer the mark that
closed it: an erase takes the lines below the caret and leaves the ones above, so a block can keep its prompt and lose its end. It
cannot say how far it reaches any more, and a mark that is gone is not a mark that never arrived -- that is a command still running,
which reaches to the caret. See block_range().
"""
@pce function block_alive(b::RlcData, tb::TerminalBlock)::Bool
    a = tb.anchors

    a === nothing && return false

    if !block_anchor(b, a.prompt_line) && !block_anchor(b, a.input_line) &&
        !block_anchor(b, a.output_line) && !block_anchor(b, a.end_line)
        return false
    end

    a.end_line != ANCHOR_NONE && !block_anchor(b, a.end_line) && return false

    return true
end

# PORT: terminal.c rlc_sweep_blocks
"""
Let go of the blocks whose lines have left the buffer. The incremental path above sees every line that is recycled; this is for the
wholesale ones, where the scroll-back is dropped in one go.
"""
@pce function rlc_sweep_blocks(b::RlcData)::Nothing
    ti = b.object

    (ti === nothing || isNil(ti.blocks) || emptyChain(ti.blocks)) && return nothing

    gone = Chain(answerObject(GD.ClassChain))
    @for_cell cl ti.blocks begin
        tb = TerminalBlock(cl.value)

        block_alive(b, tb) || appendChain(gone, tb)
    end

    @for_cell cl gone begin
        tb = TerminalBlock(cl.value)

        @assign tb terminal NIL
        deleteChain(ti.blocks, tb)
    end
    doneObject(gone)

    rlc_restamp_folds(b)
end

# PORT: terminal.c osc133_open_block
"Where the marks of the block being built go."
@pce function osc133_open_block(b::RlcData)::Nothing
    ti = b.object

    (ti === nothing || isNil(ti.blocks)) && return nothing

    new = newObject(GD.ClassTerminalBlock, ti)
    if new !== nothing
        tb = TerminalBlock(new)
        @assign tb id toInt(b.next_block_id)
        b.next_block_id += 1
        appendChain(ti.blocks, tb)
    end
end

# PORT: terminal.c osc133_kind
"""
The value of a `k=` parameter of a mark, or 0. Everything after the mark letter is a list of key=value parameters; `k` says what kind
of prompt an `A` is, `s` for the secondary prompt of an input the client is still collecting. See ->prompt_mark.
"""
@pce function osc133_kind(param::AbstractVector{uchar_t})::Int
    s = 1
    while param[s] != 0
        if param[s] == uchar_t(';') && param[s + 1] == uchar_t('k') &&
            param[s + 2] == uchar_t('=')
            return Int(param[s + 3])
        end
        s += 1
    end

    return 0
end

# PORT: terminal.c promptMarkTerminalImage
"""
What a client says with an OSC 133 mark, and what the terminal makes of it: where a prompt starts (`prompt`), where the line the user
edits starts (`input`), where that line was entered and its output begins (`output`), and where the output ends (`end`).
`continuation` is the `k=s` of a secondary prompt, i.e. the client is asking for another line of an input it has not finished
collecting.

A subclass may refine this to act on what its client is doing -- see class prolog_terminal, which folds the command before the one
being entered. A refinement must not write to the terminal or destroy it: the escape sequence this arrived in is still being parsed,
and output of its own would move the very lines and blocks that parse is holding.
"""
@pce function promptMarkTerminalImage(
    ti::TerminalImage, kind::Name, continuation::BoolObj
)::status
    b = ti.data

    b === nothing && return FAIL
    # What an application on the alternate screen marks is not a command of the client, and the lines it would name are given back
    # when the screen is.
    rlc_alt_screen(b) && return SUCCEED
    tb = rlc_last_block(b)
    a = tb === nothing ? nothing : tb.anchors

    b.prompt_marks = true

    if kind == NAME_prompt
        b.input_active = false
        b.input_continued = isOn(continuation) # see rlc_first_input()
        if a !== nothing && isOn(continuation)
            # A secondary prompt: the client is asking for another line of an input it has not finished collecting, which is one
            # command to whoever is typing it. The block stays open, and with it the prompt of the line the command started on,
            # which is where its marker belongs.
            #
            # If nothing was printed between the last two marks there is no output yet, only a line of the command; let go of it so
            # that the `output' after this prompt anchors the real output. If something was printed, this is a read from inside a
            # command that is running, and its output stands.
            a.continued = true
            if a.output_line != ANCHOR_NONE && a.output_line == a.end_line &&
                a.output_char == a.end_char
                a.output_line = a.output_char = ANCHOR_NONE
                a.end_line = a.end_char = ANCHOR_NONE
                @assign tb running OFF
            end
            return SUCCEED
        end
        if a === nothing || a.output_line != ANCHOR_NONE
            if a !== nothing && a.end_line == ANCHOR_NONE
                a.end_line = b.caret_y # a client that marks no `D' ends
                a.end_char = b.caret_x # its output where the next one starts
                @assign tb running OFF
                rlc_restamp_folds(b)   # it can be folded now
            end
            osc133_open_block(b)
            tb = rlc_last_block(b)
            tb === nothing && return SUCCEED
            a = tb.anchors
        end
        a.prompt_line = b.caret_y      # the same prompt, drawn again
        a.prompt_char = b.caret_x
    elseif kind == NAME_input
        b.input_active = true
        b.input_line = b.caret_y
        b.input_char = b.caret_x
        if a === nothing               # a read that marked no prompt
            osc133_open_block(b)
            tb = rlc_last_block(b)
            tb === nothing && return SUCCEED
            a = tb.anchors
        end
        if !a.continued                # the command starts on its first
            a.input_line = b.caret_y   # line, not on the one being added
            a.input_char = b.caret_x
        elseif a.cont_char == ANCHOR_NONE
            a.cont_char = b.caret_x    # where its later lines start, past the continuation prompt
        end
    elseif kind == NAME_output         # the line was entered
        b.input_active = false
        if a !== nothing && a.output_line == ANCHOR_NONE
            a.output_line = b.caret_y
            a.output_char = b.caret_x
            @assign tb running ON
        end
    else                               # NAME_end: its output is over
        b.input_active = false
        if a !== nothing && a.output_line != ANCHOR_NONE
            a.end_line = b.caret_y
            a.end_char = b.caret_x
            @assign tb running OFF
            rlc_restamp_folds(b)       # it can be folded now
        end
    end

    return SUCCEED
end

# PORT: terminal.c osc_command
@pce function osc_command(b::RlcData, param::Int, link::AbstractVector{uchar_t})::Nothing
    if param == 0 ||                   # should set title and icon name
        param == 2                 # only sets title
        s = TCHAR2String(link)
        mark = markAnswerStack()
        addCodeReference(s)
        sendPCE(b.object, NAME_windowLabel, s)
        delCodeReference(s)
        freeableObj(s)
        rewindAnswerStack(mark, NIL)
    elseif param == 7                  # working directory of the client
        host = Ref{PceAny}(NIL)
        dir = osc7_directory(link, host)
        report_directory(b, dir, host[])
    elseif param == 8                  # 8;<params>;<URL>: hyperlink
        u = 1

        while link[u] != 0 && link[u] != uchar_t(';') # we have no use for the params
            u += 1
        end
        link[u] == uchar_t(';') || return nothing # malformed: no URL at all
        u += 1
        url = @view link[u:end]
        @DEBUG NAME_term Cprintf("Link: \"%s\"\n", strName(TCHAR2Name(url)))
        if url[1] != 0
            rlc_link_start(b, url)
        else
            rlc_link_end(b)
        end
    elseif param == 9                  # 9;<path>: the same, Windows style
        dir = osc9_directory(link)
        notNil(dir) && report_directory(b, dir, NIL)
    elseif param == 10 ||              # default foreground colour
        param == 11                # default background colour
        ti::TerminalImage = b.object
        if link[1] == uchar_t('?') && link[2] == 0
            rgba = fill_rgba(param == 10 ? ti.colour : ti.background)
            # Four hex digits per channel, the 8 bit value doubled, as xterm reports them. Two would be just as valid an X colour
            # name, but termenv, which is what a Go client asks with, only accepts a reply of the length xterm's has.
            red = string(ColorRValue(rgba); base=16, pad=2)
            green = string(ColorGValue(rgba); base=16, pad=2)
            blue = string(ColorBValue(rgba); base=16, pad=2)
            buf = string(
                S_ESC, "]", param, ";rgb:", red, red, "/", green, green, "/", blue, blue,
                S_ESC, "\\"
            )
            rlc_send(b, buf, ncodeunits(buf))
        else
            spec = Ref(0x00000000)
            if parse_rgb_spec(link, spec)
                mark = markAnswerStack()
                nc = ws_pixel_to_colour(spec[])
                if nc !== nothing
                    addCodeReference(nc)
                    sendPCE(ti, param == 10 ? NAME_colour : NAME_background, nc)
                    delCodeReference(nc)
                    freeableObj(nc)
                end
                rewindAnswerStack(mark, NIL)
            end
        end
    elseif param == 133                # semantic prompt marks
        kind = if link[1] == uchar_t('A')
            NAME_prompt
        elseif link[1] == uchar_t('B')
            NAME_input
        elseif link[1] == uchar_t('C')
            NAME_output
        elseif link[1] == uchar_t('D')
            NAME_end
        else
            nothing
        end
        if kind !== nothing
            sendPCE(
                b.object, NAME_promptMark, kind, osc133_kind(link) == Int('s') ? ON : OFF
            )
        end
    else
        @DEBUG NAME_term Cprintf("Unknown OSC command: %d\n", param)
    end
end

# ── OSC 52: CLIPBOARD ───────────────────────────────────────────────────────────────────────────────────

# OSC 52 lets the client set the clipboard: ESC ] 52 ; <targets> ; <base64> ST. Full screen applications that take the mouse, and
# therefore make their own selection, copy this way, as do vim, neovim and tmux. The payload is the text copied, so it is not limited
# to the length of a URL as the other OSC strings are: it is collected separately, and dropped as a whole if it exceeds OSC52_MAX.
#
# Asking for the clipboard (a payload of `?') is refused: any program that writes to the terminal could read the clipboard otherwise.
# Setting it can be disabled using the class variable terminal_image.clipboard_write.

# PORT: terminal.c osc52_reset
# SYNC 11.0.4: 1b6e91cae
@pce function osc52_reset(b::RlcData)::Nothing
    b.osc52 = rlc_osc52()
end

# PORT: terminal.c base64_value
# SYNC 11.0.4: 1b6e91cae
function base64_value(c::UInt8)::Int
    c >= UInt8('A') && c <= UInt8('Z') && return c - UInt8('A')
    c >= UInt8('a') && c <= UInt8('z') && return c - UInt8('a') + 26
    c >= UInt8('0') && c <= UInt8('9') && return c - UInt8('0') + 52
    c == UInt8('+') && return 62
    c == UInt8('/') && return 63
    return -1
end

# PORT: terminal.c base64_decode
# SYNC 11.0.4: 1b6e91cae
"""
Decode the base64 text `in_`. Padding is optional. `nothing` if `in_` is not base64. The answer is C's string: it ends before a byte
0 of the text.
"""
function base64_decode(in_::AbstractVector{UInt8})::Union{Nothing, String}
    out = sizehint!(UInt8[], div(length(in_), 4) * 3 + 4)
    acc = 0x00000000
    bits = 0
    i = 1

    while i <= length(in_) && in_[i] != UInt8('=')
        v = base64_value(in_[i])

        v < 0 && return nothing
        acc = (acc << 6) | (v % UInt32)
        if (bits += 6) >= 8
            bits -= 8
            push!(out, (acc >> bits) % UInt8)
        end
        i += 1
    end
    while i <= length(in_)             # only padding may follow
        in_[i] != UInt8('=') && return nothing
        i += 1
    end

    e = findfirst(iszero, out)
    return String(e === nothing ? out : out[1:(e - 1)])
end

# PORT: terminal.c osc52_command
# SYNC 11.0.4: 1b6e91cae
@pce function osc52_command(b::RlcData, data::Vector{UInt8})::Nothing
    ti = b.object
    sep = findfirst(==(UInt8(';')), data)

    sep === nothing && return nothing

    payload = @view data[(sep + 1):end]
    plen = length(payload)

    if plen == 1 && payload[1] == UInt8('?')
        @DEBUG NAME_term Cprintf("OSC 52: refused to report the clipboard\n")
        return nothing
    end
    if plen == 0 || !isOn(getClassVariableValueObject(ti, NAME_clipboardWrite))
        return nothing
    end

    clipboard = sep == 1               # no targets: the clipboard
    primary = false
    for t in @view data[1:(sep - 1)]
        if t == UInt8('c')
            clipboard = true
        elseif t == UInt8('p') || t == UInt8('s')
            primary = true
        end                            # q and 0-7 set nothing
    end
    !clipboard && !primary && return nothing

    txt = base64_decode(payload)
    if txt === nothing
        @DEBUG NAME_term Cprintf("OSC 52: payload is not base64\n")
        return nothing
    end

    d = CurrentDisplay(ti)
    mark = markAnswerStack()
    str = UTF8ToString(txt)
    addCodeReference(str)
    clipboard && sendPCE(d, NAME_selection, NAME_clipboard, str)
    primary && sendPCE(d, NAME_selection, NAME_primary, str)
    delCodeReference(str)
    freeableObj(str)
    rewindAnswerStack(mark, NIL)
    return nothing
end

# PORT: terminal.c osc52_char
# SYNC 11.0.4: 1b6e91cae
"""
Add `chr` to the OSC 52 string being received. True if it ended the string, which is then acted on. The string ends at BEL or at ST
(ESC \\).
"""
@pce function osc52_char(b::RlcData, chr::Int)::Bool
    o = b.osc52

    if chr == Int('\a') || (chr == Int('\\') && o.esc)
        if !o.discard && !isempty(o.data)
            osc52_command(b, o.data)
        end
        osc52_reset(b)
        return true
    end

    o.esc && (o.discard = true)        # ESC that did not start ST
    o.esc = chr == ESC
    (o.esc || o.discard) && return false

    if chr > 0x7e || chr < 0x20 || length(o.data) >= OSC52_MAX
        o.discard = true               # base64 and targets are ASCII
        return false
    end

    push!(o.data, chr % UInt8)

    return false
end

# ── THE PARSER ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_putansi
"""
One character from the client: printed, a control character, or the next one of an escape sequence, the state of which is in
`b->cmdstat`. (C's CMD() only runs its argument unless `_DEBUG` is defined.)
"""
@pce function rlc_putansi(b::RlcData, chr::Int)::Nothing
    # What C compares `chr` with is ASCII throughout; a character that is not equals none of them.
    c = 0 <= chr < 0x80 ? Char(chr) : '\u80'

    if b.cmdstat == CMD_INITIAL
        if c == '\b'
            rlc_caret_backward(b, 1)
        elseif chr == 0x7              # BEL
            sendPCE(b.object, NAME_alert)
        elseif c == '\r'
            rlc_cariage_return(b)
        elseif c == '\n'
            rlc_caret_down(b, 1)
        elseif c == '\t'
            rlc_tab(b)
        elseif chr == 27               # ESC
            b.cmdstat = CMD_ESC
        elseif chr == 0 ||             # NUL
            chr == 0x7F            # DEL: ignored, as on a VT100
        elseif chr == 0x0F             # SI (Shift In)
            b.shift_in = true
        elseif chr == 0x0E             # SO (Shift Out)
            b.shift_in = false
        elseif chr < 0x20              # unhandled C0 control: ignore (e.g. \001/\002 from a bash PS0)
        else
            rlc_put(b, chr)
        end
    elseif b.cmdstat == CMD_ESC
        if c == '['
            b.cmdstat = CMD_ANSI
            b.argc = 0
            b.argstat = 0              # no arg
            b.csi_private = 0
            b.csi_intermediate = 0
        elseif c == ']'
            b.cmdstat = CMD_OSC
        elseif c == '('
            b.cmdstat = CMD_G0
        elseif c == ')'
            b.cmdstat = CMD_G1
        elseif c == 'M'                # RI: reverse index
            rlc_reverse_index(b)
            b.cmdstat = CMD_INITIAL
        elseif c == 'D'                # IND: index
            rlc_caret_down(b, 1)
            b.cmdstat = CMD_INITIAL
        elseif c == 'E'                # NEL: next line
            rlc_cariage_return(b)
            rlc_caret_down(b, 1)
            b.cmdstat = CMD_INITIAL
        elseif c == 'c'                # RIS: reset to initial state
            rlc_reset(b)
            b.cmdstat = CMD_INITIAL
        elseif c == 'H'                # HTS: set a tab stop
            rlc_set_tab(b, rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x), true)
            b.cmdstat = CMD_INITIAL
        elseif c == '7'                # DECSC: save cursor
            rlc_save_cursor(b)
            b.cmdstat = CMD_INITIAL
        elseif c == '8'                # DECRC: restore cursor
            rlc_restore_cursor(b)
            b.cmdstat = CMD_INITIAL
        elseif c == '='                # DECKPAM: application keypad
            b.app_keypad_mode = true
            b.cmdstat = CMD_INITIAL
        elseif c == '>'                # DECKPNM: numeric keypad
            b.app_keypad_mode = false
            b.cmdstat = CMD_INITIAL
        elseif c == 'P'                # DCS introducer
            b.cmdstat = CMD_DCS
        elseif c == '\\'               # stray ST without a string
            b.cmdstat = CMD_INITIAL
        else
            @DEBUG NAME_term Cprintf("Unknown escape: ESC%c\n", chr)
            b.cmdstat = CMD_INITIAL
        end
    elseif b.cmdstat == CMD_DCS
        # Device Control String body. Swallow until BEL or ESC '\\' (ST). We do not parse XTGETTCAP / DECRQSS; vim treats no reply
        # as "capability unknown" and falls back to its compiled terminfo.
        if c == '\a'
            b.cmdstat = CMD_INITIAL
        elseif c == '\e'
            b.cmdstat = CMD_DCS_ESC
        end
    elseif b.cmdstat == CMD_DCS_ESC
        # '\\' closes the DCS (ST = ESC '\\'); anything else continues the body.
        b.cmdstat = c == '\\' ? CMD_INITIAL : CMD_DCS
    elseif b.cmdstat == CMD_G0
        if c == 'B'
            b.G0 = G_ASCII
        elseif c == '0'
            b.G0 = G_GRAPHICS
        end
        b.cmdstat = CMD_INITIAL
    elseif b.cmdstat == CMD_G1
        if c == 'B'
            b.G1 = G_ASCII
        elseif c == '0'
            b.G1 = G_GRAPHICS
        end
        b.cmdstat = CMD_INITIAL
    elseif b.cmdstat == CMD_OSC
        if c >= '0' && c <= '9'
            b.cmdstat = CMD_OSCARG
            b.argc = 0
            b.argstat = 1
            b.argv[b.argc + 1] = chr - Int('0')
        else
            b.cmdstat = CMD_INITIAL
        end
    elseif b.cmdstat == CMD_OSCTEXT
        if b.argv[1] == 52             # may be far longer than a URL (SYNC 11.0.4: 1b6e91cae)
            osc52_char(b, chr) && (b.cmdstat = CMD_INITIAL)
        elseif b.link_len < ANSI_MAX_LINK - 1
            end_ = false
            b.link[b.link_len + 1] = chr
            b.link_len += 1
            b.link[b.link_len + 1] = 0
            if c == '\a'
                b.link_len -= 1
                end_ = true
            elseif c == '\\' && b.link_len >= 2 && b.link[b.link_len - 1] == uchar_t('\e')
                b.link_len -= 2
                end_ = true
            end
            if end_
                b.link[b.link_len + 1] = 0
                osc_command(b, b.argv[1], b.link)
                b.cmdstat = CMD_INITIAL
            end
        else                           # too long, emit as text
            b.cmdstat = CMD_INITIAL
            b.link[b.link_len + 1] = 0
            split = 1
            while b.link[split] != 0
                rlc_put(b, Int(b.link[split]))
                split += 1
            end
        end
    elseif b.cmdstat == CMD_CSI_INTERMEDIATE
        # Consume further intermediates (0x20-0x2F). A final byte (0x40-0x7E) terminates the sequence; of those we act on DECSTR
        # (CSI ! p) and discard the rest. Any other byte is treated as the end of the sequence, per ECMA-48.
        if chr >= 0x20 && chr <= 0x2F
            b.csi_intermediate = 0     # more than one: none of ours
            return nothing
        end
        b.csi_intermediate == Int('!') && c == 'p' && rlc_soft_reset(b)
        b.cmdstat = CMD_INITIAL
    elseif b.cmdstat == CMD_ANSI ||    # ESC [
        b.cmdstat == CMD_DEC_PRIVATE || # ESC [ ?
        b.cmdstat == CMD_OSCARG    # ESC ] <digit>
        if c >= '0' && c <= '9'
            if b.argstat == 0
                b.argv[b.argc + 1] = chr - Int('0')
                b.argstat = 1          # positive
            # SYNC: 11.1.0 xpce f8aad6686
            elseif b.argv[b.argc + 1] <= div(INT_MAX - 9, 10)
                b.argv[b.argc + 1] = b.argv[b.argc + 1] * 10 + (chr - Int('0'))
            else                       # C's int saturates
                b.argv[b.argc + 1] = INT_MAX
            end

            rlc_check_assertions(b)
            return nothing
        end
        if b.argstat == 0 && c == '-'
            b.argstat = -1             # negative
            rlc_check_assertions(b)
            return nothing
        end
        if b.argstat != 0
            b.argv[b.argc + 1] *= b.argstat
            b.argc < ANSI_MAX_ARGC - 1 && (b.argc += 1) # silently discard more of them
            b.argstat = 0
        end
        # ECMA-48: zero or more intermediate bytes (0x20-0x2F) may appear between the parameter bytes and the final byte
        # (0x40-0x7E). Of the combinations xterm/vim use -- CSI ! p (DECSTR), " p (DECSCL), $ p (DECRQM), % q (XTQMODKEYS) -- we act
        # on DECSTR and consume the rest of the sequence silently. OSC arg state has its own terminator handling and is excluded.
        if b.cmdstat != CMD_OSCARG && chr >= 0x20 && chr <= 0x2F
            b.cmdstat = CMD_CSI_INTERMEDIATE
            b.csi_intermediate = chr
            return nothing
        end
        if c == ';'
            if b.cmdstat == CMD_OSCARG
                b.cmdstat = CMD_OSCTEXT
                b.link_len = 0
            end
            return nothing             # wait for more args
        elseif c == 'H' || c == 'f'
            rlc_need_arg(b, 1, 1)      # row
            rlc_need_arg(b, 2, 1)      # col
            row = Bounds(b.argv[1], 1, b.window_size) - 1
            col = Bounds(b.argv[2], 1, b.width) - 1
            rlc_set_caret(b, col, row)
        elseif c == 'd'                # CSI Ps d -- Line Position Absolute (VPA)
            rlc_need_arg(b, 1, 1)      # row
            row = Bounds(b.argv[1], 1, b.window_size) - 1
            col = rlc_caret_vcol(b)    # the column, not the cell
            rlc_set_caret(b, col, row)
        elseif c == 'r'                # CSI Ps ; Ps r -- scrolling region (DECSTBM)
            rlc_need_arg(b, 1, 1)      # top row
            rlc_need_arg(b, 2, b.window_size) # bottom row
            top = Bounds(b.argv[1], 1, b.window_size) - 1
            bottom = Bounds(b.argv[2], 1, b.window_size) - 1

            if top < bottom            # a region holds at least two rows
                b.scroll_top = top
                b.scroll_bottom = bottom
                @DEBUG NAME_term Cprintf("Scroll region %d..%d\n", top, bottom)
                rlc_set_caret(b, 0, 0) # DECSTBM homes the caret
            end
        elseif c == 'A'
            rlc_need_arg(b, 1, 1)
            vcol = rlc_caret_vcol(b)   # CUU moves within a column
            rlc_caret_up(b, b.argv[1])
            rlc_caret_to_vcol(b, vcol)
        elseif c == 'B'
            rlc_need_arg(b, 1, 1)
            vcol = rlc_caret_vcol(b)   # CUD moves within a column
            # SYNC: 11.1.0 xpce 71a866f58
            n = Bounds(b.argv[1], 0, b.window_size) # at most a screenful of rows
            rlc_caret_down(b, n)
            rlc_caret_to_vcol(b, vcol)
        elseif c == 'C'
            rlc_need_arg(b, 1, 1)
            rlc_cursor_forward(b, b.argv[1])
        elseif c == 'D'
            rlc_need_arg(b, 1, 1)
            rlc_caret_backward(b, b.argv[1])
        elseif c == 'G'
            rlc_need_arg(b, 1, 0)
            rlc_set_caret_x(b, b.argv[1])
        elseif c == 's'                # CSI s -- save the caret (SCOSC)
            if b.csi_private != 0      # CSI ? Pm s is XTSAVE
                Dprint_csi(b, chr)
            else
                rlc_save_caret_position(b)
            end
        elseif c == 'u'                # CSI u -- restore the caret (SCORC)
            if b.csi_private != 0      # CSI < u and friends are the kitty keyboard protocol
                Dprint_csi(b, chr)
            else
                rlc_restore_caret_position(b)
            end
        elseif c == 'J'
            rlc_need_arg(b, 1, 0)
            if b.argv[1] == 0
                rlc_clear_from_cursor(b)
            elseif b.argv[1] == 1
                rlc_erase_above(b)
            elseif b.argv[1] == 2
                rlc_erase_display(b)
            elseif b.argv[1] == 3
                rlc_erase_saved_lines(b)
            else
                Dprint_csi(b, chr)
            end
        elseif c == 'K'                # CSI Ps K -- Erase in Line (EL)
            rlc_need_arg(b, 1, 0)
            rlc_erase_line(b, b.argv[1])
        elseif c == 'X'                # CSI Ps X -- Erase Character(s) (ECH)
            rlc_need_arg(b, 1, 1)
            rlc_erase_chars(b, b.argv[1])
        elseif c == 'b'                # CSI Ps b -- Repeat (REP)
            rlc_need_arg(b, 1, 1)
            if b.last_char != 0
                n = Bounds(b.argv[1], 1, b.width)

                for _ in 1:n
                    rlc_put(b, b.last_char)
                end
            end
        elseif c == 'I'                # CSI Ps I -- Cursor Forward Tab (CHT)
            rlc_need_arg(b, 1, 1)
            rlc_forward_tabs(b, Bounds(b.argv[1], 1, b.width))
        elseif c == 'Z'                # CSI Ps Z -- Cursor Backward Tab (CBT)
            rlc_need_arg(b, 1, 1)
            rlc_back_tabs(b, Bounds(b.argv[1], 1, b.width))
        elseif c == 'g'                # CSI Ps g -- Tab Clear (TBC)
            rlc_need_arg(b, 1, 0)
            if b.argv[1] == 0
                rlc_set_tab(b, rlc_cell_to_vcol(b.lines[b.caret_y + 1], b.caret_x), false)
            elseif b.argv[1] == 3
                fill!(b.tabs, 0x00)
            else
                Dprint_csi(b, chr)
            end
        elseif c == 'S'                # CSI Ps S -- Scroll Up (SU)
            if b.csi_private != 0      # CSI ? Pi ; ... S is XTSMGRAPHICS
                Dprint_csi(b, chr)
            else
                rlc_need_arg(b, 1, 1)
                rlc_scroll_up(b, Bounds(b.argv[1], 1, b.window_size))
            end
        elseif c == 'T'                # CSI Ps T -- Scroll Down (SD)
            if b.argc > 1              # mouse tracking takes five parameters
                Dprint_csi(b, chr)
            else
                rlc_need_arg(b, 1, 1)
                rlc_scroll_down(b, Bounds(b.argv[1], 1, b.window_size))
            end
        elseif c == 'm'
            if b.csi_private != 0      # CSI > Pm m is XTMODKEYS, not SGR
                Dprint_csi(b, chr)
            else
                rlc_need_arg(b, 1, 0)

                # Walk the SGR parameter list. Most codes are atomic (handled by rlc_sgr); 38/48 introduce a sub-sequence for
                # extended color: 38;5;N or 48;5;N selects an xterm-256 color, and 38;2;R;G;B or 48;2;R;G;B selects a 24-bit color.
                # Anything malformed (too few following args, unknown mode) is dropped.
                i = 0
                while i < b.argc
                    code = b.argv[i + 1]
                    if (code == 38 || code == 48) && i + 1 < b.argc
                        fg = code == 38
                        mode = b.argv[i + 2]
                        if mode == 5 && i + 2 < b.argc
                            rlc_256_colour(b, fg, b.argv[i + 3])
                            i += 3
                            continue
                        elseif mode == 2 && i + 4 < b.argc
                            rlc_24bit_colour(
                                b, fg, b.argv[i + 3], b.argv[i + 4], b.argv[i + 5]
                            )
                            i += 5
                            continue
                        end
                    end
                    rlc_sgr(b, code)
                    i += 1
                end
            end
        elseif c == '@'                # \e[<n>@: insert <n> spaces
            rlc_need_arg(b, 1, 1)
            # SYNC: 11.1.0 xpce f8aad6686
            n = Bounds(b.argv[1], 1, b.width) # at most the line
            for _ in 1:n
                rlc_insert(b, Int(' '))
            end
        elseif c == 'P'                # CSI Ps P -- Delete Character(s) (DCH)
            rlc_need_arg(b, 1, 1)
            rlc_delete_chars(b, b.argv[1])
        elseif c == 'L' ||             # CSI Ps L -- Insert Line(s) (IL)
            c == 'M'               # CSI Ps M -- Delete Line(s) (DL)
            rlc_need_arg(b, 1, 1)
            count = b.argv[1] < 1 ? 1 : b.argv[1]
            # The caret keeps the column it is on. ECMA-48 takes it to the line home position, but no terminal a client is written
            # against does that -- xterm and tmux both leave the column alone -- and an editor that opens a line in the middle of
            # one and writes on it landed at the left margin here. The column rather than the cell: the lines moved under the caret
            # and the one it lands on may hold a different number of cells before that column.
            vcol = rlc_caret_vcol(b)
            rlc_scroll_region(b, b.caret_y, c == 'L' ? count : -count)
            rlc_caret_to_vcol(b, vcol)
        elseif c == '<' || c == '=' || c == '>' || c == '?'
            # The parameter prefixes of ECMA-48, 0x3c..0x3f. A sequence carrying one is private and means nothing without it: `?'
            # is the DEC modes, `>' the xterm extensions, `<' and `=' the kitty keyboard protocol. Remembering the prefix is what
            # keeps `CSI < u', which pops that protocol's flags, from being read as the `CSI u' that restores the caret -- and its
            # `u' from being printed as text.
            b.cmdstat = CMD_DEC_PRIVATE
            b.csi_private = chr
            return nothing
        elseif c == 'l'
            if b.cmdstat == CMD_DEC_PRIVATE
                rlc_need_arg(b, 1, 0)
                rlc_clear_dec_mode(b, b.argv[1])
            else
                rlc_need_arg(b, 1, 0)
                rlc_set_ansi_mode(b, b.argv[1], false)
            end
        elseif c == 'h'
            if b.cmdstat == CMD_DEC_PRIVATE
                rlc_need_arg(b, 1, 0)
                rlc_set_dec_mode(b, b.argv[1])
            else
                rlc_need_arg(b, 1, 0)
                rlc_set_ansi_mode(b, b.argv[1], true)
            end
        elseif c == 't'
            if b.argv[1] == 22
                @DEBUG NAME_term Cprintf("ESC[22;0;0t: un-minimize\n")
            elseif b.argv[1] == 23
                @DEBUG NAME_term Cprintf("ESC[23;0;0t: minimize\n")
            elseif b.argv[1] == 8
                @DEBUG NAME_term Cprintf("ESC[8;rows;colst: set size\n")
            else
                Dprint_csi(b, chr)
            end
        elseif c == 'n'
            # \e[6n: report row and column
            if b.argc == 1 && b.argv[1] == 6
                # SYNC: 11.1.0 xpce 4f2926303
                row = rlc_window_row(b, b.caret_y) + 1 # not lines: folds
                col = rlc_caret_vcol(b) + 1 # the column, not the cell
                buf = string(S_ESC, "[", row, ";", col, "R")
                rlc_send(b, buf, ncodeunits(buf))
            else
                Dprint_csi(b, chr)
            end
        elseif c == 'c'                # CSI c -- Device Attributes (DA)
            if b.csi_private == 0      # primary: VT100 with AVO
                rlc_send(b, "\e[?1;2c", 7)
            elseif b.csi_private == Int('>') # secondary: VT100, no ROM
                rlc_send(b, "\e[>0;10;0c", 10)
            end
        else
            Dprint_csi(b, chr)
        end
        b.cmdstat = CMD_INITIAL
    end

    rlc_check_assertions(b)
end

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_update
@pce function rlc_update(c::rlc_console)::Nothing
    b = rlc_get_data(c)
    scrolled = rlc_normalise(b)

    if rlc_end_output(b)
        rlc_request_redraw(b)          # relative to the view
        rlc_update_scrollbar(b)
    elseif !scrolled
        rlc_request_redraw(b)
    end
end

# PORT: terminal.c processClientOutputTerminalImage
"""
Hand `count` bytes the client wrote to the parser. C puts the bytes of a character that was cut off by the previous read in the room
its caller leaves in front of `buf`; here they come before a copy.
"""
@pce function processClientOutputTerminalImage(
    ti::TerminalImage, buf::Vector{UInt8}, count::Int
)::status
    b = ti.data::RlcData
    debug = DEBUGGING(NAME_term)

    if count > 0
        if b.incomplete_cnt != 0
            @pceassert b.incomplete_cnt <= MAX_INCOMPLETE
            buf = vcat(b.incomplete[1:(b.incomplete_cnt)], @view buf[1:count])
            count += b.incomplete_cnt
            b.incomplete_cnt = 0
        end

        i = 1
        end_ = count + 1
        debug && Cprintf("Received (%d bytes): ", count)
        rlc_begin_output(b)
        while i < end_
            c = buf[i]
            sz = UTF8_FBN(c)
            if sz < 0                  # Invalid UTF-8
                chr = Int(c)           # Send as single char
                i += 1
                rlc_putansi(b, chr)
                debug && Dprint_chr(chr)
            elseif i + sz >= end_      # Incomplete UTF-8
                ic = end_ - i
                b.incomplete_cnt = ic
                copyto!(b.incomplete, 1, buf, i, ic)
                break
            else                       # Normal UTF-8
                chr, i = utf8_get_char(buf, i)
                rlc_putansi(b, chr)
                debug && Dprint_chr(chr)
            end
        end
        debug && Cprintf("\n")
        rlc_update(b)
        return SUCCEED
    elseif count == 0
        debug && Cprintf("%s: EOF\n", pp(ti))
    else
        debug && Cprintf("%s: Error\n", pp(ti))
    end

    rlc_close_connection(b)
    return FAIL
end
