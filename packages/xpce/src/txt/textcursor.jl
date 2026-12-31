# UPSTREAM: swipl-devel packages/xpce/src/txt/textcursor.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# A text caret comes in a number of styles:
#
#   bar         A thin vertical bar left of the character at the caret
#   block       A box over the character at the caret
#   underline   A line below the character at the caret
#   xpce        The classic xpce caret: a small triangle below the insertion point
#   image       An image with a hot spot (see ->image)
#
# The caret is drawn by class text_cursor for an editor, and by class text and class terminal_image, which draw their own caret. They
# all use text_caret_style(), text_caret_area() and draw_text_caret() below, such that they share the style and colours of class
# text_cursor. The style depends on whether the font is fixed width or proportional.
#
# The caret with the keyboard focus blinks. As only one caret has the focus, there is a single blinker: the graphical that owns the
# caret registers using caret_blink_start() and caret_blink_stop(), calls caret_blink_reset() if the caret moves and does not draw its
# caret if caret_blink_hidden() is true.

# PORT: textcursor.c CARET_LINE_WIDTH
const CARET_LINE_WIDTH = 2.0       # width of a bar or underline
# PORT: textcursor.c CARET_BLOCK_ALPHA
const CARET_BLOCK_ALPHA = 0.5      # opacity of a block

# PORT: textcursor.c text_caret_style
"The caret style for a font: the class variable text_cursor.fixed_font_style or text_cursor.proportional_font_style."
@pce function text_caret_style(font::FontObj)::Name
    if notDefault(font) && notNil(font)
        style = getClassVariableValueClass(
            GD.ClassTextCursor,
            if getFixedWidthFont(font) == ON
                NAME_fixedFontStyle
            else
                NAME_proportionalFontStyle
            end
        )
    else
        style = getClassVariableValueClass(GD.ClassTextCursor, NAME_proportionalFontStyle)
    end

    return style !== nothing ? style : NAME_xpce
end

# PORT: textcursor.c xpce_caret_size
"Size of the xpce caret, from the class variable text_cursor.height."
@pce function xpce_caret_size()::Float64
    h = getClassVariableValueClass(GD.ClassTextCursor, NAME_height)

    return h !== nothing ? valNum(h) : 11.0
end

# PORT: textcursor.c text_caret_area
"""
Computes the area of a caret of the given style for the character cell at (x,y) of width w and height h. b is the baseline, relative
to y.
"""
@pce function text_caret_area(
    style::Name,
    x::Float64, y::Float64, w::Float64, h::Float64, b::Float64,
    ax::Ref{Float64}, ay::Ref{Float64}, aw::Ref{Float64}, ah::Ref{Float64}
)::Nothing
    if style == NAME_block
        ax[] = x
        ay[] = y
        aw[] = w
        ah[] = h
    elseif style == NAME_underline
        uy = y + b + 1.0

        if uy > y + h - CARET_LINE_WIDTH
            uy = y + h - CARET_LINE_WIDTH
        end
        ax[] = x
        ay[] = uy
        aw[] = w
        ah[] = CARET_LINE_WIDTH
    elseif style == NAME_xpce
        s = xpce_caret_size()

        ax[] = x - s / 2.0
        ay[] = y + b - 1.0
        aw[] = s
        ah[] = s
    else                                               # bar
        ax[] = x - CARET_LINE_WIDTH / 2.0
        ay[] = y
        aw[] = CARET_LINE_WIDTH
        ah[] = h
    end
end

# PORT: textcursor.c draw_text_caret
"""
Draws a caret of the given style in the area computed by `text_caret_area()`. An inactive caret is drawn in its inactive form: a block
is drawn as an outline and the xpce caret as a diamond.
"""
@pce function draw_text_caret(
    style::Name, x::Float64, y::Float64, w::Float64, h::Float64, active::Bool,
    colour::PceAny
)::Nothing
    if style == NAME_block
        if active
            r_push_group()
            r_fill(x, y, w, h, colour)
            r_pop_group_with_alpha(CARET_BLOCK_ALPHA)
        else
            old = r_colour(colour)

            r_thickness(1)
            r_dash(NAME_none)
            r_box(trunc(Int, x), trunc(Int, y), trunc(Int, w), trunc(Int, h), 0, NIL)
            r_colour(old)
        end
    elseif style == NAME_xpce
        r_fillpattern(colour, NAME_foreground)

        if active
            cx = x + w / 2.0

            r_fill_triangle(cx, y, x, y + h, x + w, y + h)
        else
            cx = x + w / 2.0
            cy = y + h / 2.0
            pts = [fpoint(cx, y), fpoint(x, cy), fpoint(cx, y + h), fpoint(x + w, cy)]

            r_fill_polygon(pts, 4)
        end
    else                                               # bar, underline
        r_fill(x, y, w, h, colour)
    end
end

# PORT: textcursor.c text_caret_colour
"The colour of a caret. The active colour of a text_cursor is its <-colour, which defaults to the class variable."
@pce function text_caret_colour(active::Bool)::PceAny
    return getClassVariableValueClass(
        GD.ClassTextCursor, active ? NAME_colour : NAME_inactiveColour
    )
end

# ── BLINKING ─────────────────────────────────────────────────────────────────────────────────────────────

# The graphical whose caret blinks is the first member of BlinkOwner. If another graphical draws it (a text_item draws its text), this
# is the second member, which we damage to redraw the caret. Being a chain, it keeps the graphicals alive while we refer to them. The
# timer sends ->blink to @caret_blinker, a text_cursor that is never displayed.

mutable struct textcursor_state
    BlinkOwner::Union{Nothing, Chain}
    BlinkTimer::Union{Nothing, PceTimer}
    blink_changed::Union{Nothing, Function}    # void (*)(Graphical gr)
    blink_off::Bool                            # caret is in its hidden phase
    blink_phases::Int                          # phases since the last reset
    blink_interval::Int                        # milliseconds per phase
end
textcursor_state() = textcursor_state(nothing, nothing, nothing, false, 0, 0)
const S_textcursor = textcursor_state()

# PORT: textcursor.c blink_init
@pce function blink_init()::Nothing
    S = S_textcursor

    if S.BlinkTimer === nothing
        S.BlinkOwner = globalObject(NAME_caretBlinkOwner, GD.ClassChain)
        blinker = globalObject(NAME_caretBlinker, GD.ClassTextCursor)
        S.BlinkTimer = globalObject(
            NAME_caretBlinkTimer,
            GD.ClassTimer,
            toNum(0.5),
            newObject(GD.ClassMessage, blinker, NAME_blink)
        )
    end
end

# PORT: textcursor.c blink_owner
@pce function blink_owner()::Union{Nothing, Graphical}
    if S_textcursor.BlinkOwner !== nothing
        gr = getHeadChain(S_textcursor.BlinkOwner)

        return gr !== nothing ? gr : nothing
    end

    return nothing
end

# PORT: textcursor.c blink_redraw
@pce function blink_redraw(gr::Graphical)::Nothing
    S = S_textcursor

    if S.blink_changed !== nothing
        callField(Nothing, S.blink_changed::Function, gr)
    else
        damage = getNth1Chain(S.BlinkOwner, TWO)
        if damage !== nothing && !isFreedObj(damage)
            changedEntireImageGraphical(damage)
        else
            changedEntireImageGraphical(gr)
        end
    end
end

# PORT: textcursor.c caret_blink_start
"gr has the active caret. changed() is called to redraw the caret, or ->changed_entire_image if NULL."
@pce function caret_blink_start(gr::Graphical, changed::Union{Nothing, Function})::Nothing
    S = S_textcursor

    blink_init()
    if blink_owner() != gr
        clearChain(S.BlinkOwner)
        appendChain(S.BlinkOwner, gr)
    end
    S.blink_changed = changed
    S.blink_off = false
    S.blink_phases = 0

    stopTimer(S.BlinkTimer)
    if getClassVariableValueClass(GD.ClassTextCursor, NAME_blink) == ON
        ms = getClassVariableValueClass(GD.ClassTextCursor, NAME_blinkInterval)
        if ms !== nothing && valInt(ms) > 0
            S.blink_interval = valInt(ms)
            intervalTimer(S.BlinkTimer, toNum(S.blink_interval / 1000.0))
            startTimer(S.BlinkTimer, NAME_repeat, DEFAULT)
        end
    end
end

# PORT: textcursor.c caret_blink_damage
"The blinking caret of gr is drawn by the graphical damage."
@pce function caret_blink_damage(gr::Graphical, damage::Graphical)::Nothing
    S = S_textcursor

    if S.BlinkOwner !== nothing && blink_owner() == gr
        old = getNth1Chain(S.BlinkOwner, TWO)

        if old != damage
            old !== nothing && deleteChain(S.BlinkOwner, old)
            appendChain(S.BlinkOwner, damage)
        end
    end
end

# PORT: textcursor.c caret_blink_stop
"gr lost the active caret."
@pce function caret_blink_stop(gr::Graphical)::Nothing
    S = S_textcursor

    if S.BlinkTimer !== nothing && blink_owner() == gr
        was_off = S.blink_off

        stopTimer(S.BlinkTimer)
        S.blink_off = false
        was_off && blink_redraw(gr)
        S.blink_changed = nothing
        clearChain(S.BlinkOwner)
    end
end

# PORT: textcursor.c caret_blink_reset
"The caret of gr moved or the user typed: show the caret and start the blink cycle again."
@pce function caret_blink_reset(gr::Graphical)::Nothing
    S = S_textcursor

    if S.BlinkTimer !== nothing && blink_owner() == gr
        was_off = S.blink_off

        caret_blink_start(gr, S.blink_changed)
        was_off && blink_redraw(gr)
    end
end

# PORT: textcursor.c caret_blink_hidden
"True if the active caret of gr is in its hidden phase."
@pce function caret_blink_hidden(gr::Graphical)::Bool
    return S_textcursor.blink_off && blink_owner() == gr
end

# PORT: textcursor.c blinkTextCursor
"""
->blink on @caret_blinker: next phase. After text_cursor.blink_timeout seconds without a reset the caret stops blinking, visible.
"""
@pce function blinkTextCursor(c::TextCursor)::status
    S = S_textcursor
    gr = blink_owner()

    if gr === nothing || isFreedObj(gr)
        stopTimer(S.BlinkTimer)
        S.blink_changed = nothing
        clearChain(S.BlinkOwner)
        return SUCCEED
    end

    S.blink_off = !S.blink_off
    S.blink_phases += 1

    if !S.blink_off
        timeout = getClassVariableValueClass(GD.ClassTextCursor, NAME_blinkTimeout)
        if timeout !== nothing &&
            valInt(timeout) > 0 &&
            S.blink_phases * S.blink_interval >= valInt(timeout) * 1000
            stopTimer(S.BlinkTimer)
        end
    end

    blink_redraw(gr)

    return SUCCEED
end

# ── TEXT_CURSOR ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: textcursor.c initialiseTextCursor
@pce function initialiseTextCursor(c::TextCursor, font::FontObj)::status
    initialiseGraphical(c, ZERO, ZERO, ZERO, ZERO)

    @assign c style text_caret_style(DEFAULT)
    notDefault(font) && return sendPCE(c, NAME_font, font)

    return SUCCEED
end

# PORT: textcursor.c RedrawAreaTextCursor
@pce function RedrawAreaTextCursor(c::TextCursor, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(c, x, y, w, h)

    if c.style == NAME_image
        r_image(c.image, 0, 0, x[], y[], w[], h[])
    elseif c.active == ON && caret_blink_hidden(c)
        return SUCCEED
    else
        active = c.active == ON

        if active
            colour = getDisplayColourGraphical(c)
        else
            colour = getClassVariableValueObject(c, NAME_inactiveColour)
        end
        colour === nothing && (colour = GD.BLACK_COLOUR)

        draw_text_caret(c.style, x[], y[], w[], h[], active, colour)
    end

    return SUCCEED
end

# PORT: textcursor.c fontTextCursor
"Set the style for the font and the size of the cursor before the editor places it using ->set."
@pce function fontTextCursor(c::TextCursor, font::FontObj)::status
    if c.style != NAME_image
        @TRY styleTextCursor(c, text_caret_style(font))
    end

    return geometryGraphical(c, DEFAULT, DEFAULT, getExFont(font), getHeightFont(font))
end

# PORT: textcursor.c setTextCursor
"""
Set the text_cursor; (x,y) is the top-left corner of the character at the insertion point. w is the width of this character and h is
the height of the line. y+b is the baseline of the line.
"""
@pce function setTextCursor(
    c::TextCursor, x::PceInt, y::PceInt, w::PceInt, h::PceInt, b::PceInt
)::status
    ox = valNum(c.area.x)
    oy = valNum(c.area.y)

    if c.style == NAME_image
        @TRY geometryGraphical(
            c,
            sub(x, c.hot_spot.x),
            sub(add(y, b), c.hot_spot.y),
            c.image.size.w,
            c.image.size.h
        )
    else
        ax, ay, aw, ah = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        text_caret_area(
            c.style, valNum(x), valNum(y), valNum(w), valNum(h), valNum(b), ax, ay, aw, ah
        )
        @TRY geometryGraphical(c, toNum(ax[]), toNum(ay[]), toNum(aw[]), toNum(ah[]))
    end

    if c.active == ON && (valNum(c.area.x) != ox || valNum(c.area.y) != oy)    # the caret moved
        caret_blink_reset(c)
    end

    return SUCCEED
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: textcursor.c styleTextCursor
"The area depends on the style, so we ask the editor to place the cursor again."
@pce function styleTextCursor(c::TextCursor, style::Name)::status
    if style == NAME_image && (isNil(c.image) || isNil(c.hot_spot))
        return errorPce(c, NAME_needImageAndHotSpot)
    end

    @CHANGING_GRAPHICAL c begin
        @assign c style style
        changedEntireImageGraphical(c)
    end

    instanceOfObject(c.device, GD.ClassEditor) && requestComputeGraphical(c.device, DEFAULT)

    return SUCCEED
end

# PORT: textcursor.c activeTextCursor
"The active caret blinks."
@pce function activeTextCursor(c::TextCursor, val::BoolObj)::status
    if c.active != val
        @CHANGING_GRAPHICAL c begin
            @assign c active val
            changedEntireImageGraphical(c)
        end
    end

    if val == ON
        caret_blink_start(c, nothing)
    else
        caret_blink_stop(c)
    end

    return SUCCEED
end

# PORT: textcursor.c imageTextCursor
@pce function imageTextCursor(c::TextCursor, image::Image, hot::Point)::status
    @CHANGING_GRAPHICAL c begin
        @assign c image image
        @assign c hot_spot hot
        @assign c style NAME_image
        changedEntireImageGraphical(c)
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: textcursor.c T_set as T_set_textcursor
const T_set_textcursor = ["x=int", "y=int", "width=int", "height=int", "baseline=int"]

# Instance Variables

# PORT: textcursor.c var_textCursor
const var_textCursor = vardecl[
    SV(NAME_style, "{bar,block,underline,xpce,image}", IV_GET | IV_STORE, styleTextCursor,
        NAME_appearance, "How the text_cursor object is visualised"),
    # DIVERGES: the row's type has one argument, C's function takes two and gets no value for `hot`: here the hot spot stays
    SV(NAME_image, "image*", IV_GET | IV_STORE,
        (c, image) -> imageTextCursor(c, image, TextCursor(c).hot_spot),
        NAME_appearance, "Image when <->style is image"),
    IV(NAME_hotSpot, "point*", IV_GET,
        NAME_appearance, "The `hot-spot' of the image")
]

# Send Methods

# PORT: textcursor.c send_textCursor
const send_textCursor = senddecl[
    SM(NAME_initialise, 1, "for=[font]", initialiseTextCursor,
        DEFAULT, "Create for specified font"),
    SM(NAME_font, 1, "font", fontTextCursor,
        NAME_appearance, "Set the style and initial size from the font"),
    SM(NAME_active, 1, "bool", activeTextCursor,
        NAME_appearance, "The caret is active (blinks) or not"),
    SM(NAME_blink, 0, nothing, blinkTextCursor,
        NAME_internal, "Next blink phase (@caret_blinker)"),
    SM(NAME_set, 5, T_set_textcursor, setTextCursor,
        NAME_area, "Set x, y, w, h and baseline")
]

# Get Methods

# PORT: textcursor.c get_textCursor
const get_textCursor = nothing

# Resources

# PORT: textcursor.c rc_textCursor
const rc_textCursor = classvardecl[
    RC(NAME_fixedFontStyle, "{bar,block,underline,xpce}", "xpce",
        "Caret style for fixed width fonts"),
    RC(NAME_proportionalFontStyle, "{bar,block,underline,xpce}", "xpce",
        "Caret style for proportional fonts"),
    RC(NAME_blink, "bool", "@on",
        "If @on, the active caret blinks"),
    RC(NAME_blinkInterval, "1..", "500",
        "Milliseconds the caret is shown and hidden when blinking"),
    RC(NAME_blinkTimeout, "0..", "10",
        "Stop blinking after this many seconds without typing (0: never)"),
    RC(NAME_colour, RC_REFINE, "ui_cursor", nothing),
    RC(NAME_inactiveColour, RC_REFINE, "ui_cursor_inactive", nothing),
    RC(NAME_height, "int", "11", "Size of the xpce style caret")
]

# Class Declaration

# PORT: textcursor.c textCursor_termnames
const textCursor_termnames = [NAME_style]

# PORT: textcursor.c textCursor_decls
const textCursor_decls = ClassDecl(
    var_textCursor, send_textCursor, get_textCursor, rc_textCursor, 1, textCursor_termnames
)

# PORT: textcursor.c makeClassTextCursor
@pce function makeClassTextCursor(class::Class)::status
    declareClass(class, textCursor_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTextCursor))

    return SUCCEED
end
