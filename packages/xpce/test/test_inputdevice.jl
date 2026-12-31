# ORIGINAL: evt/inputdevice.c: the devices the window system reports, and the details of their events. Expected values are
# worked out from the C.
include("bare_records.jl")

const Device_ = bareclass(1, 2)
const Board_ = bareclass(3, 4)
const Pad_ = bareclass(5, 6)
X.GD.ClassInputDevice = Device_
X.GD.ClassKeyboard = Board_
X.GD.ClassGamepad = Pad_
X.GD.ClassChain = Other_
"What the chain holds."
function items(c)
    seen = Any[]
    n = c.head
    while n !== X.NILCell
        push!(seen, n.value)
        n = n.next
    end
    return seen
end
refill(c, values) = (d=chain(values...); c.head=d.head; c.tail=d.tail; c.size=d.size; true)
define_function(:appendChain, (c, v) -> refill(c, Any[items(c)..., v]))
define_function(:deleteChain, (c, v) -> refill(c, filter(x -> !(v == x), items(c))))
define_function(:addCodeReference, o -> nothing)
define_function(:delCodeReference, o -> nothing)
define_function(:answerObject, class -> chain())
define_function(:UTF8ToName, X.BUILTIN_NAME)
replace_function(:errorPce, false)
replace_function(:declareClass)
function make(class, kind, id, name=X.DEFAULT)
    d = class == Pad_ ? bare(X.Gamepad, class) : bare(X.InputDevice, class)
    if class == Pad_
        X.initialiseGamepad(d, kind, id, name)
    else
        X.initialiseInputDevice(d, kind, id, name)
    end
    return d
end
replace_function(:newObject, make)
replace_function(
    :globalObject, (name, class, args...) -> isempty(args) ? chain() : make(class, args...)
)
replace_function(:realiseClass, X.makeClassInputDevice)
replace_function(:ws_input_device_removed, nothing)
replace_function(:ws_init_gamepads, nothing)
define_function(:ws_key_down, (key, down) -> (down[]=key == X.NAME_left; key != X.NAME_box))
define_function(
    :ws_gamepad_button, (g, b, down) -> (down[]=b == X.NAME_top; b != X.NAME_box)
)
define_function(:ws_gamepad_axis, (g, a, value) -> (value[]=0.25; a != X.NAME_box))
define_function(:ws_gamepad_type, g -> nothing)
const PLAYER = Ref(-1)
define_function(:ws_gamepad_player_index, g -> PLAYER[])
replace_function(:ws_gamepad_rumble)
replace_function(:ws_gamepad_rumble_triggers, false)
replace_function(:ws_gamepad_led)
define_function(:getRedColour, c -> int(1))
define_function(:getGreenColour, c -> int(2))
define_function(:getBlueColour, c -> int(3))

@testset "the devices" begin
    calls()
    pen = X.findInputDevice(X.NAME_pen, 7, "Stylus")           # makes the class first
    seen = calls()
    @test seen[1] == (:realiseClass, Device_)
    @test seen[end][1:4] == (:newObject, Device_, X.NAME_pen, int(7))
    mouse, board = X.GD.DEVICE_mouse, X.GD.DEVICE_keyboard
    @test mouse.kind == X.NAME_mouse && mouse.id == X.ZERO && mouse.name == X.NAME_mouse
    @test X.instance(board).class == Board_
    @test items(X.S_inputdevice.InputDevices) == [mouse, board, pen]
    @test X.findInputDevice(X.NAME_pen, 7, "Other") == pen &&
        X.findInputDevice(X.NAME_mouse, 0, nothing) == mouse
    @test isempty(calls())                                     # known: nothing is made
    pad = X.findInputDevice(X.NAME_gamepad, 7, nothing)
    @test only(calls()) == (:newObject, Pad_, X.NAME_gamepad, int(7), X.DEFAULT) &&
        pad.name == X.NAME_gamepad
    @test X.findInputDevice(X.NAME_pen, 8, "Stylus") != pen
    @test items(X.getGamepadsDisplay(bare(X.DisplayObj, Other_))) == [pad]
    calls()
    X.removeInputDevice(pad)
    @test calls() == [(:ws_input_device_removed, pad)]
    @test length(items(X.getInputDevicesDisplay(bare(X.DisplayObj, Other_)))) == 4
    @test isempty(items(X.getGamepadsDisplay(bare(X.DisplayObj, Other_))))
end

@testset "defaults" begin
    d = make(Device_, X.NAME_touch, X.DEFAULT)
    @test d.id == X.ZERO && d.name == X.NAME_touch && d.pointer === nothing &&
        X.unlinkInputDevice(d)
    dd = bare(X.DropData, Other_)
    @test X.initialiseDropData(dd, X.NAME_file, X.DEFAULT, X.DEFAULT)
    @test X.getPathDropData(dd) == X.NAME_file
    @test X.getTextDropData(dd) === nothing && X.getSourceDropData(dd) === nothing
    wd = bare(X.WheelData, Other_)
    @test X.initialiseWheelData(wd, int(1), int(-2), X.DEFAULT) &&
        (wd.dx, wd.dy, wd.flipped) == (int(1), int(-2), X.OFF)
    kd = bare(X.KeyData, Other_)
    @test X.initialiseKeyData(kd, X.NAME_left, X.DEFAULT) && kd.repeat == X.OFF
    @test X.initialiseKeyData(kd, X.NAME_left, X.ON) && kd.repeat == X.ON
    ps = bare(X.PenState, Other_)
    D = X.DEFAULT
    @test X.initialisePenState(
        ps, X.toNum(0.5), D, int(3), int(4), int(5), int(6), int(7), D, int(8)
    )
    @test ps.pressure == X.toNum(0.5) && ps.xtilt == X.ZERO && ps.ytilt == int(3) &&
        ps.eraser == X.OFF
    @test (
        ps.hover_distance,
        ps.barrel_rotation,
        ps.slider,
        ps.tangential_pressure,
        ps.barrel_buttons
    ) ==
        (int(4), int(5), int(6), int(7), int(8))
    tp = bare(X.TouchPoint, Other_)
    @test X.initialiseTouchPoint(tp, int(2), D, int(3), D)
    @test (tp.finger, tp.pressure, tp.dx, tp.dy) == (int(2), X.ZERO, int(3), X.ZERO)
    pd = bare(X.PinchData, Other_)
    @test X.initialisePinchData(pd, D) && pd.scale == X.ONE    # no change
    gi = bare(X.GamepadInput, Other_)
    @test X.initialiseGamepadInput(gi, X.NAME_top, X.ONE) && gi.control == X.NAME_top &&
        gi.value == X.ONE
end

@testset "polling" begin
    kb = bare(X.Keyboard, Board_)
    calls()
    @test X.getKeyDownKeyboard(kb, X.NAME_left) == X.ON &&
        X.getKeyDownKeyboard(kb, X.NAME_right) == X.OFF
    @test isempty(calls())
    @test X.getKeyDownKeyboard(kb, X.NAME_box) === nothing
    @test calls() == [(:errorPce, kb, X.NAME_unknownKey, X.NAME_box)]
    g = make(Pad_, X.NAME_gamepad, int(1))
    @test X.getConnectedGamepad(g) == X.OFF
    @test X.getButtonGamepad(g, X.NAME_top) == X.ON &&
        X.getButtonGamepad(g, X.NAME_left) == X.OFF
    @test X.getButtonGamepad(g, X.NAME_box) === nothing
    @test X.getAxisGamepad(g, X.NAME_left) == X.toNum(0.25) &&
        X.getAxisGamepad(g, X.NAME_box) === nothing
    @test X.getTypeGamepad(g) === nothing && X.getPlayerIndexGamepad(g) === nothing
    PLAYER[] = 0
    @test X.getPlayerIndexGamepad(g) == X.ZERO
    calls()
    @test X.rumbleGamepad(g, X.toNum(0.5), X.ONE, int(200)) &&
        !X.rumbleTriggersGamepad(g, X.ZERO, X.ONE, int(9))
    @test X.ledGamepad(g, bare(X.Colour, Other_))
    seen = calls()
    @test seen[1][3:5] == (X.valNum(X.toNum(0.5)), 1.0, 200) &&
        seen[2][3:5] == (0.0, 1.0, 9)
    @test seen[3][3:5] == (1, 2, 3)
end
