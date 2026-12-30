# ORIGINAL: test of packages/xpce/src/txt/keybinding.jl. The expected values are read from keybinding.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include(joinpath(@__DIR__, "ws_stand_ins.jl"))
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))
name(x) = x === nothing ? nothing : X.strName(x)
"The table of this name, as `new(X, key_binding(Name))` makes or finds it."
table(n) = X.KeyBinding(new(:ClassKeyBinding, X.CtoName(n)))
bound(kb, key) = name(X.getFunctionKeyBinding(kb, X.CtoName(key)))
typed(kb, c::Char) = name(X.getFunctionKeyBinding(kb, int(c)))
members(ch) = [
    name(X.Name(X.getNth1Chain(X.Chain(ch), int(i)))) for i in 1:X.valInt(X.Chain(ch).size)
]
supers(kb) = [
    name(X.KeyBinding(X.getNth1Chain(kb.defaults, int(i))).name) for
    i in 1:X.valInt(kb.defaults.size)
]
rows(kb) = X.valInt(kb.bindings.attributes.size)

@testset "keybinding.c insert and argument" begin
    kb = table("insert")                        # initInsertKeyBinding: 3 named keys, ' ' .. '~'
    @test rows(kb) == 98 && supers(kb) == String[]
    @test typed(kb, 'a') == "insert_self" && typed(kb, ' ') == "insert_self" &&
        typed(kb, '~') == "insert_self"
    @test bound(kb, "TAB") == "insert_self" && bound(kb, "LFD") == "newline" &&
        bound(kb, "RET") == "newline"
    @test bound(kb, "DEL") === nothing && bound(kb, "\\C-a") === nothing

    kb = table("argument")                      # initArgumentKeyBinding: M-0 .. M-9, M-- and C-u
    @test rows(kb) == 12
    @test all(bound(kb, "\\e$i") == "digit_argument" for i in 0:9) &&
        bound(kb, "\\e-") == "digit_argument"
    @test typed(kb, Char(21)) == "universal_argument" &&
        bound(kb, "\\C-u") == "universal_argument"
end

@testset "keybinding.c the tables and what they inherit" begin
    @test supers(table("emacs_special")) == ["argument"]
    @test supers(table("emacs_basics")) ==
        ["emacs_special", "emacs_caret_basics", "emacs_edit_basics"]
    @test supers(table("emacs_view_basics")) == ["emacs_special", "emacs_caret_basics"]
    @test supers(table("emacs_caret_basics")) == String[] &&
        rows(table("emacs_caret_basics")) == 14
    @test supers(table("emacs_page")) == String[] && rows(table("emacs_page")) == 5

    kb = table("editor")
    @test supers(kb) == ["emacs_basics", "emacs_page"] &&
        name(kb.default_function) == "undefined"
    @test rows(kb) == 83                        # 86 rows, two of them SUPER, one DEFAULT_FUNCTION
    @test bound(kb, "\\C-a") == "beginning_of_line" && bound(kb, "a") == "insert_self"
    @test bound(kb, "<cursor_up>") == "cursor_up"       # its own row hides previous_line of emacs_caret_basics
    @test bound(kb, "\\C-v") == "scroll_up" && bound(kb, "\\e7") == "digit_argument"
    @test bound(kb, "\\C-x") == "prefix_or_cut" && bound(kb, "\\C-x\\C-s") == "save_buffer"
    @test bound(kb, "\\C-\\S-<page_down>") == "cursor_page_down" &&
        bound(kb, "\\e<") == "point_to_top_of_file"
    @test bound(kb, "\\C-x9") == "undefined"            # get_default_function_key_binding

    kb = table("text")
    @test supers(kb) == ["emacs_basics"] && rows(kb) == 13
    @test bound(kb, "\\C-u") == "clear" && bound(kb, "\\C-c") == "copy" &&
        bound(kb, "\\C-x") == "prefix_or_cut"
    @test bound(kb, "\\C-x9") === nothing               # no default function in reach

    kb = table("text_item")
    @test bound(kb, "RET") == "enter" && bound(kb, "SPC") == "complete" &&
        bound(kb, "\\S-TAB") == "previous"
    kb = table("text_item_view")
    @test supers(kb) == ["emacs_view_basics"] && bound(kb, "a") === nothing &&
        bound(kb, "TAB") == "next"
    kb = table("list_browser")
    @test supers(kb) == ["insert", "emacs_page"] && bound(kb, "\\e") == "keyboard_quit" &&
        bound(kb, "b") == "insert_self"
    kb = table("terminal")
    @test supers(kb) == String[] && rows(kb) == 13      # 14 rows, "\\C-v" stands twice
    @test bound(kb, "\\C-r") == "isearch_selection_backward" &&
        bound(kb, "\\C-c") == "copy_or_interrupt"
end

@testset "keybinding.c lookup" begin
    kb = table("my_table")                      # no predefined table: empty
    @test rows(kb) == 0 && supers(kb) == String[] && X.isNil(kb.default_function)
    @test name(kb.prefix) == "" && X.isDefault(kb.argument) && X.isNil(kb.saved_column)
    @test bound(kb, "a") === nothing
    # a character from 128 on inserts itself, in a table that inherits `insert` (xpce 1660cc572)
    @test typed(kb, 'α') === nothing && typed(kb, 'é') === nothing
    ins = table("my_inserting_table")
    X.appendChain(ins.defaults, table("insert"))
    @test typed(ins, 'α') == "insert_self" && typed(ins, 'é') == "insert_self" &&
        typed(table("insert"), 'é') == "insert_self"
    # @nil is no name: not in @key_bindings (xpce faa090908)
    anonymous = X.KeyBinding(new(:ClassKeyBinding, X.NIL))
    @test X.isNil(anonymous.name) &&
        X.getMemberHashTable(X.S_keybinding.BindingTable, X.NIL) === nothing
    @test !X.onFlag(anonymous, X.F_PROTECTED)

    X.appendChain(kb.defaults, table("emacs_caret_basics"))
    @test bound(kb, "\\C-a") == "beginning_of_line"
    @test X.functionKeyBinding(kb, X.CtoName("\\C-a"), X.NAME_none) &&
        bound(kb, "\\C-a") === nothing
    @test !X.bound_sequence(kb, X.CtoName("\\C-a")) &&
        X.bound_sequence(kb, X.CtoName("\\C-b"))
    @test !X.bound_sequence(kb, X.CtoName("\\C-x"))
    X.@assign kb default_function X.NAME_undefined
    @test bound(kb, "\\C-x") == "undefined" && !X.bound_sequence(kb, X.CtoName("\\C-x"))

    # <-binding: the table's own keys first, then those of the defaults
    @test X.functionKeyBinding(kb, X.CtoName("\\C-z"), X.NAME_forwardChar)
    @test members(X.getBindingKeyBinding(kb, X.NAME_forwardChar)) ==
        ["\\C-z", "\\C-f", "<cursor_right>"]
    @test members(X.getBindingKeyBinding(kb, X.NAME_undo)) == String[]

    # <-convert finds the table, <-lookup finds it and fills it again
    @test X.getConvertKeyBinding(X.NIL, X.CtoName("my_table")) == kb
    @test X.getLookupKeyBinding(X.NIL, X.CtoName("no_such_table"), 0, X.PceAny[]) ===
        nothing
    @test X.getLookupKeyBinding(
        X.NIL, X.CtoName("my_table"), 1, X.PceAny[table("insert")]
    ) == kb
    @test rows(kb) == 0 && supers(kb) == ["insert"] && bound(kb, "a") == "insert_self"
    @test X.KeyBindingText() == table("text") &&
        X.KeyBindingTextItem() == table("text_item")
    @test X.KeyBindingTextItemView() == X.KeyBindingTextItemView() ==
        table("text_item_view")
end

@testset "keybinding.c ->typed" begin
    kb = table("typed_table")
    receiver = new(:ClassSheet)       # any object does: it has none of the functions
    X.functionKeyBinding(kb, X.CtoName("\\C-g"), X.NAME_keyboardQuit)
    X.@assign kb argument int(7)
    X.@assign kb prefix X.NAME_
    @test X.receiverKeyBinding(kb, receiver) && X.getReceiverKeyBinding(kb) == receiver
    @test X.resetKeyBinding(kb, X.DEFAULT) && X.getReceiverKeyBinding(kb) === nothing &&
        X.isDefault(kb.argument)
    @test X.typedKeyBinding(kb, int(7), X.Graphical(receiver))      # C-g: no such method is no error for keyboard_quit
    @test X.getReceiverKeyBinding(kb) == receiver && name(kb.prefix) == "" &&
        X.isDefault(kb.argument)
    X.@assign kb saved_column int(3)
    @test !X.typedKeyBinding(kb, int('q'), X.Graphical(receiver)) &&
        X.isNil(kb.saved_column)     # unbound: all is reset

    # quoted_insert: the next key goes to ->insert_quoted, then to ->insert_self; a sheet has neither, so the error no_text_behaviour
    X.@assign kb status X.NAME_quotedInsert
    @test !X.typedKeyBinding(kb, int(7), X.Graphical(receiver)) && X.isNil(kb.status)
end
