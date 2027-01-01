# UPSTREAM: swipl-devel packages/xpce/src/win/dialog.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing static variable of dialog.c, `assigning_others`."
mutable struct dialog_state
    assigning_others::Int
end
const S_dialog = dialog_state(0)

# PORT: dialog.c initialiseDialog
@pce function initialiseDialog(
    d::Dialog, name::Name, size::Size, display::DisplayObj
)::status
    initialiseWindow(d, name, size, display)
    @assign d gap newObject(GD.ClassSize)
    copySize(d.gap, getClassVariableValueObject(d, NAME_gap))
    @assign d size_given NAME_none

    border = getClassVariableValueObject(d, NAME_border)
    if instanceOfObject(border, GD.ClassSize)
        @assign d border newObject(GD.ClassSize)
        copySize(d.border, border)
    else
        @assign d border DEFAULT
    end

    t = getTileWindow(d)
    @assign t horShrink ZERO
    @assign t verShrink ZERO
    @assign t horStretch ZERO
    @assign t verStretch ZERO

    return SUCCEED
end

# PORT: dialog.c displayDialog
@pce function displayDialog(d::Dialog, item::Graphical, pos::Point)::status
    if displayDevice(d, item, pos)
        if instanceOfObject(item, GD.ClassDialogItem)
            d.graphicals.current = d.graphicals.tail
        end
        if isNil(d.keyboard_focus) && sendPCE(item, NAME_WantsKeyboardFocus)
            keyboardFocusWindow(d, item)
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: dialog.c appendDialog
@pce function appendDialog(d::Dialog, item::Graphical, where_::Name)::status
    return appendDialogItemDevice(d, item, where_)
end

# PORT: dialog.c layoutDialog
@pce function layoutDialog(d::Dialog, size::Size)::status
    return layoutDialogDevice(d, d.gap, size, d.border)
end

# PORT: dialog.c ComputeDesiredSizeDialog
@pce function ComputeDesiredSizeDialog(d::Dialog)::status
    @TRY sendPCE(d, NAME_layout)
    if isNil(d.keyboard_focus)
        sendPCE(d, NAME_advance, NIL)      # select first text item
    end

    ComputeGraphical(d)
    given = d.size_given
    if given != NAME_both
        w::PceInt = DEFAULT
        h::PceInt = DEFAULT

        if emptyChain(d.graphicals)
            sz = Size(getClassVariableValueObject(d, NAME_size))

            w = sz.w
            h = sz.h
        else
            a = d.bounding_box
            border = notDefault(d.border) ? d.border : d.gap

            w = toInt(valInt(a.x) + valInt(a.w) + valInt(border.w))
            h = toInt(valInt(a.y) + valInt(a.h) + valInt(border.h))
        end

        if given == NAME_width
            w = DEFAULT
        elseif given == NAME_height
            h = DEFAULT
        end

        sendPCE(d, NAME_set, DEFAULT, DEFAULT, w, h)
    end

    return SUCCEED
end

# PORT: dialog.c WIDTH_GIVEN
const WIDTH_GIVEN = 1
# PORT: dialog.c HEIGTH_GIVEN
const HEIGTH_GIVEN = 2

# PORT: dialog.c setDialog
@pce function setDialog(d::Dialog, x::PceInt, y::PceInt, w::PceInt, h::PceInt)::status
    given_names = (NAME_none, NAME_width, NAME_height, NAME_both)
    given = 0

    while given < 4
        given_names[given + 1] == d.size_given && break
        given += 1
    end
    given == 4 && (given = 0)              # just in case

    notDefault(w) && (given |= WIDTH_GIVEN)
    notDefault(h) && (given |= HEIGTH_GIVEN)

    @assign d size_given given_names[given + 1]

    return setGraphical(d, x, y, w, h)
end

# PORT: dialog.c widthDialog
@pce function widthDialog(d::Dialog, w::PceInt)::status
    return setDialog(d, DEFAULT, DEFAULT, w, DEFAULT)
end

# PORT: dialog.c heightDialog
@pce function heightDialog(d::Dialog, h::PceInt)::status
    return setDialog(d, DEFAULT, DEFAULT, DEFAULT, h)
end

# PORT: dialog.c sizeDialog
@pce function sizeDialog(d::Dialog, size::Size)::status
    return setDialog(d, DEFAULT, DEFAULT, size.w, size.h)
end

# PORT: dialog.c getBorderDialog
@pce function getBorderDialog(d::Dialog)::Union{Nothing, Size}
    if notDefault(d.border)
        return d.border
    else
        return d.gap
    end
end

# MISCELLANEOUS

# PORT: dialog.c getMemberDialog
@pce function getMemberDialog(d::Dialog, obj::PceAny)::Union{Nothing, Graphical}
    isName(obj) && return getMemberDevice(d, obj)

    EQ(Graphical(obj).device, d) && return obj

    return nothing
end

# PORT: dialog.c memberDialog
@pce function memberDialog(d::Dialog, obj::PceAny)::status
    return getMemberDialog(d, obj) !== nothing ? SUCCEED : FAIL
end

# PORT: dialog.c getMembersDialog
@pce function getMembersDialog(d::Dialog)::Union{Nothing, Chain}
    return d.graphicals
end

# PORT: dialog.c deleteDialog
@pce function deleteDialog(d::Dialog, gr::Graphical)::status
    return freeObject(gr)
end

# PORT: dialog.c caretDialog
@pce function caretDialog(d::Dialog, gr::Graphical)::status
    return keyboardFocusWindow(d, gr)
end

# PORT: dialog.c activeDialog
@pce function activeDialog(d::Dialog, val::BoolObj)::status
    @assign d sensitive val

    return SUCCEED
end

# PORT: dialog.c getActiveDialog
@pce function getActiveDialog(d::Dialog)::Union{Nothing, BoolObj}
    return d.sensitive
end

# COMMUNICATION

# PORT: dialog.c defaultButtonDialog
@pce function defaultButtonDialog(d::Dialog, b::Button)::status
    @for_cell cell d.graphicals begin
        if instanceOfObject(cell.value, GD.ClassButton)
            b2 = Button(cell.value)

            @assign b2 default_button (b == b2 ? ON : OFF)
        end
    end

    return SUCCEED
end

# PORT: dialog.c applyDialog
@pce function applyDialog(d::Dialog, always::BoolObj)::status
    @for_chain d.graphicals di sendPCE(di, NAME_apply, always)

    defb = getPCE(d, NAME_defaultButton)
    defb !== nothing && sendPCE(defb, NAME_active, OFF)

    return SUCCEED
end

# PORT: dialog.c restoreDialog
@pce function restoreDialog(d::Dialog)::status
    @for_chain d.graphicals di sendPCE(di, NAME_restore)

    defb = getPCE(d, NAME_defaultButton)
    defb !== nothing && sendPCE(defb, NAME_active, OFF)

    return SUCCEED
end

# PORT: dialog.c modifiedItemDialog
@pce function modifiedItemDialog(d::Dialog, gr::Graphical, m::BoolObj)::status
    b = qadGetv(d, NAME_defaultButton, 0, PceAny[])

    if b !== nothing
        sendPCE(b, NAME_active, ON)
        sendPCE(b, NAME_isApply) && return SUCCEED
    end

    return FAIL
end

# REPORT

# PORT: dialog.c getReportToDialog
@pce function getReportToDialog(d::Dialog)::PceAny
    reporter = getPCE(d, NAME_member, NAME_reporter)

    reporter !== nothing && return reporter

    return getReportToVisual(d)
end

# ACCELERATORS

# PORT: dialog.c accelerator_items
"""
Collect the graphicals of `root` that may get an accelerator in `items`, looking inside
dialog groups. A label_box is an item: its parts have no accelerators. If `tabs` is a chain,
the tabs of tab stacks are added to it, as their items share the accelerators of the items
around them. Otherwise the tabs are looked into as well.
"""
@pce function accelerator_items(root::Device, items::Chain, tabs::Chain)::Nothing
    agenda = Chain(answerObject(GD.ClassChain, root))

    while true
        dev = getDeleteHeadChain(agenda)
        dev === nothing && break

        @for_cell cell Device(dev).graphicals begin
            gr = cell.value

            if instanceOfObject(gr, GD.ClassTabStack)
                @for_cell c2 Device(gr).graphicals begin
                    if instanceOfObject(c2.value, GD.ClassTab)
                        appendChain(notNil(tabs) ? tabs : agenda, c2.value)
                    end
                end
            elseif instanceOfObject(gr, GD.ClassDialogGroup) &&
                !instanceOfObject(gr, GD.ClassLabelBox)
                appendChain(agenda, gr)
            else
                appendChain(items, gr)
            end
        end
    end
    doneObject(agenda)
end

# PORT: dialog.c reserve_accelerators
"""
Remove the items that do not take an accelerator of their own from `items`. A menu_bar has
the accelerators of its popups, which are reserved in `taken`. A label cannot act on one.
"""
@pce function reserve_accelerators(items::Chain, taken::Vector{UInt8})::Nothing
    skip_ = Chain(answerObject(GD.ClassChain))

    @for_cell cell items begin
        gr = cell.value

        if instanceOfObject(gr, GD.ClassMenuBar)
            mb = MenuBar(gr)

            autoAccelerator(mb, NIL)
            if !ws_has_native_menubar(mb)
                sendPCE(mb, NAME_assignAccelerators)
                @for_cell bc mb.buttons begin
                    markAccelerator(Button(bc.value).accelerator, taken)
                end
            end
            appendChain(skip_, gr)
        elseif instanceOfObject(gr, GD.ClassLabel)
            autoAccelerator(gr, NIL)
            appendChain(skip_, gr)
        end
    end
    while true
        gr = getDeleteHeadChain(skip_)
        gr === nothing && break
        deleteChain(items, gr)
    end
    doneObject(skip_)
end

# Mark the accelerators of the items of `root` in `taken`: all of them (ACC_ALL), the strong
# ones, fixed or preferred (ACC_STRONG), or the weak ones, assigned automatically
# (ACC_WEAK). See strongAccelerator(). The windows inside root are left alone.

# PORT: dialog.c ACC_ALL
const ACC_ALL = 0
# PORT: dialog.c ACC_STRONG
const ACC_STRONG = 1
# PORT: dialog.c ACC_WEAK
const ACC_WEAK = 2

# PORT: dialog.c mark_item_accelerator
@pce function mark_item_accelerator(gr::PceAny, which::Int, taken::Vector{UInt8})::Nothing
    if which == ACC_ALL || (which == ACC_STRONG) == strongAccelerator(gr)
        markAccelerator(currentAccelerator(gr), taken)
    end
end

# PORT: dialog.c mark_dialog_accelerators
@pce function mark_dialog_accelerators(
    root::Device, which::Int, taken::Vector{UInt8}
)::Nothing
    agenda = Chain(answerObject(GD.ClassChain, root))

    while true
        dev = getDeleteHeadChain(agenda)
        dev === nothing && break

        @for_cell cell Device(dev).graphicals begin
            gr = cell.value

            if instanceOfObject(gr, GD.ClassMenuBar)
                if which != ACC_WEAK
                    @for_cell bc MenuBar(gr).buttons begin
                        markAccelerator(Button(bc.value).accelerator, taken)
                    end
                end
            elseif instanceOfObject(gr, GD.ClassDialogItem) ||
                instanceOfObject(gr, GD.ClassLabelBox)
                mark_item_accelerator(gr, which, taken)
            elseif instanceOfObject(gr, GD.ClassDevice) &&
                !instanceOfObject(gr, GD.ClassWindow)
                appendChain(agenda, gr)
            end
        end
    end
    doneObject(agenda)
end

# PORT: dialog.c any_common
@pce function any_common(a::Vector{UInt8}, b::Vector{UInt8})::Bool
    for i in 1:ACC_CHARSETSIZE
        a[i] != 0 && b[i] != 0 && return true
    end

    return false
end

# PORT: dialog.c is_page_window
"True if window `sw` is the page of a tab, such as a dialog on a tab of a tabbed_window."
@pce function is_page_window(sw::PceWindow)::Bool
    dev = sw.device
    while notNil(dev)
        instanceOfObject(dev, GD.ClassTab) && return true
        dev = dev.device
    end

    return false
end

# PORT: dialog.c frame_dialogs
"The dialogs of the frame of `d`, other than `d`, including those displayed inside other windows."
@pce function frame_dialogs(d::Dialog)::Union{Nothing, Chain}
    dialogs = Chain(answerObject(GD.ClassChain))
    fr = getFrameGraphical(d)

    if fr !== nothing
        agenda = Chain(answerObject(GD.ClassChain))

        @for_cell cell fr.members appendChain(agenda, cell.value)
        while true
            dev = getDeleteHeadChain(agenda)
            dev === nothing && break

            if instanceOfObject(dev, GD.ClassDialog) && !EQ(dev, d)
                appendChain(dialogs, dev)
            end
            @for_cell cell Device(dev).graphicals begin
                if instanceOfObject(cell.value, GD.ClassDevice)
                    appendChain(agenda, cell.value)
                end
            end
        end
        doneObject(agenda)
    end

    return dialogs
end

# PORT: dialog.c assignAcceletatorsDialog
"""
Assign the accelerators of the items of a dialog. The other dialogs of the frame pass keys
they do not handle to each other (see typedFrame() and keyWindow()), so their letters are
avoided. The pages of tabs are different: only one of them is visible. They do not avoid
each other's letters, and the other dialogs only avoid their strong letters. Likewise, the
items around a tab stack avoid the strong letters on its tabs.

A strong letter (fixed or preferred, see strongAccelerator()) wins: a preferred letter may
be taken from the weak letters of another dialog, which is then redone. That does not
cascade any further.
"""
@pce function assignAcceletatorsDialog(d::Dialog)::status
    prefix = CtoName("\\e")
    items = Chain(answerObject(GD.ClassChain))
    tabs = Chain(answerObject(GD.ClassChain))
    others = frame_dialogs(d)
    page = is_page_window(d)
    around = zeros(UInt8, ACC_CHARSETSIZE)
    soft = zeros(UInt8, ACC_CHARSETSIZE)

    @for_cell cell others begin
        if !is_page_window(cell.value)
            mark_dialog_accelerators(cell.value, ACC_STRONG, around)
            mark_dialog_accelerators(cell.value, ACC_WEAK, soft)
        elseif !page
            mark_dialog_accelerators(cell.value, ACC_STRONG, around)
        end
    end

    accelerator_items(d, items, tabs)
    reserve_accelerators(items, around)
    outer = copy(around)                   # + strong letters on the tabs
    @for_cell cell tabs mark_dialog_accelerators(cell.value, ACC_STRONG, outer)
    assignAcceleratorsSoft(items, prefix, NAME_label, outer, soft)
    @for_cell cell items mark_item_accelerator(cell.value, ACC_ALL, around)

    while true
        tab = getDeleteHeadChain(tabs)
        tab === nothing && break

        taken = copy(around)
        clearChain(items)
        accelerator_items(tab, items, NIL)
        reserve_accelerators(items, taken)
        assignAcceleratorsSoft(items, prefix, NAME_label, taken, soft)
    end

    doneObject(items)
    doneObject(tabs)

    if S_dialog.assigning_others == 0
        mine = zeros(UInt8, ACC_CHARSETSIZE)
        mine_strong = zeros(UInt8, ACC_CHARSETSIZE)

        mark_dialog_accelerators(d, ACC_ALL, mine)
        mark_dialog_accelerators(d, ACC_STRONG, mine_strong)
        S_dialog.assigning_others += 1
        while true
            other = getDeleteHeadChain(others)
            other === nothing && break

            opage = is_page_window(other)
            theirs = zeros(UInt8, ACC_CHARSETSIZE)

            page && opage && continue
            mark_dialog_accelerators(other, ACC_WEAK, theirs)
            if any_common(theirs, page ? mine_strong : mine)
                sendPCE(other, NAME_assignAccelerators)
            end
        end
        S_dialog.assigning_others -= 1
    end
    doneObject(others)

    return SUCCEED
end

# CLASS DECLARATION

# Type declarations

# PORT: dialog.c T_display as T_display_dialog
const T_display_dialog = ["graphical", "at=[point]"]

# PORT: dialog.c T_modifiedItem as T_modifiedItem_dialog
const T_modifiedItem_dialog = ["item=graphical", "modified=bool"]

# PORT: dialog.c T_append as T_append_dialog
const T_append_dialog = ["item=graphical", "relative_to_last=[{below,right,next_row}]"]

# PORT: dialog.c T_initialise as T_initialise_dialog
const T_initialise_dialog = ["label=[name]", "size=[size]", "display=[display]"]

# Instance Variables

# PORT: dialog.c var_dialog
const var_dialog = vardecl[
    IV(
        NAME_gap, "size", IV_SEND,
        NAME_layout, "Distance in X and Y direction between items"
    ),
    IV(NAME_border, "[size]", IV_BOTH, NAME_layout, "Free area around contents"),
    IV(
        NAME_sizeGiven, "{none,width,height,both}", IV_NONE,
        NAME_layout, "User specified explicit width/height"
    )
]

# Send Methods

# PORT: dialog.c send_dialog
const send_dialog = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_dialog, initialiseDialog,
        DEFAULT, "Create from label, size and display"
    ),
    SM(
        NAME_defaultButton, 1, "member:button*", defaultButtonDialog,
        NAME_accelerator, "Button connected to `RET'"
    ),
    SM(
        NAME_assignAccelerators, 0, nothing, assignAcceletatorsDialog,
        NAME_accelerator, "Assign accelerators for the dialog_item objects"
    ),
    SM(NAME_active, 1, "bool", activeDialog, NAME_active, "(DE)activate the entire window"),
    SM(
        NAME_apply, 1, "always=[bool]", applyDialog,
        NAME_apply, "->apply all changed items"
    ),
    SM(
        NAME_modifiedItem, 2, T_modifiedItem_dialog, modifiedItemDialog,
        NAME_apply, "Indicates item has changed state"
    ),
    SM(
        NAME_restore, 0, nothing, restoreDialog,
        NAME_apply, "->restore all items to their <-default"
    ),
    SM(NAME_size, 1, "size", sizeDialog, NAME_area, "Give dialog an explicit size"),
    SM(NAME_width, 1, "0..", widthDialog, NAME_area, "Give dialog an explicit width"),
    SM(NAME_height, 1, "0..", heightDialog, NAME_area, "Give dialog an explicit height"),
    SM(
        NAME_caret, 1, "member:graphical", caretDialog,
        NAME_focus, "Assign the caret to an input object"
    ),
    SM(
        NAME_ComputeDesiredSize, 0, nothing, ComputeDesiredSizeDialog,
        NAME_layout, "Compute the desired size"
    ),
    SM(
        NAME_layout, 1, "size=[size]", layoutDialog,
        NAME_layout, "(Re)compute layout of dialog_items"
    ),
    SM(
        NAME_append, 2, T_append_dialog, appendDialog,
        NAME_organisation, "Append dialog_item {below,right,next_row} last"
    ),
    SM(
        NAME_delete, 1, "member:graphical", deleteDialog,
        NAME_organisation, "Delete (named) dialog item"
    ),
    SM(
        NAME_display, 2, T_display_dialog, displayDialog,
        NAME_organisation, "Display a graphical (or item) at point"
    ),
    SM(
        NAME_member, 1, "name|dialog_item", memberDialog,
        NAME_organisation, "Test if dialog_item or name is a member"
    )
]

# Get Methods

# PORT: dialog.c get_dialog
const get_dialog = getdecl[
    GM(
        NAME_active, 0, "bool", nothing, getActiveDialog,
        NAME_active, "Equivalent to Window <-sensitive"
    ),
    GM(
        NAME_member, 1, "graphical", "name|graphical", getMemberDialog,
        NAME_organisation, "Find named dialog_item"
    ),
    GM(
        NAME_members, 0, "chain", nothing, getMembersDialog,
        NAME_organisation, "Equivalent to <-graphicals"
    ),
    GM(
        NAME_reportTo, 0, "graphical|frame", nothing, getReportToDialog,
        NAME_report, "<-member: reporter or <-contained_in"
    ),
    GM(NAME_border, 0, "size", nothing, getBorderDialog, NAME_layout, "<-border or <-gap")
]

# Resources

# PORT: dialog.c rc_dialog
const rc_dialog = classvardecl[
    RC(NAME_gap, "size", "size(3.8mm,2mm)", "Distance between items in X and Y"),
    RC(NAME_border, "[size]", "@default", "Distance between contents and edge"),
    RC(NAME_background, RC_REFINE, "@_dialog_bg", nothing),
    RC(NAME_colour, RC_REFINE, "@_dialog_fg", nothing)
]

# Class Declaration

# PORT: dialog.c dialog_termnames
const dialog_termnames = [NAME_name]

# PORT: dialog.c dialog_decls
const dialog_decls = ClassDecl(
    var_dialog, send_dialog, get_dialog, rc_dialog, 1, dialog_termnames
)

# PORT: dialog.c makeClassDialog
@pce function makeClassDialog(class::Class)::status
    return declareClass(class, dialog_decls)
end
