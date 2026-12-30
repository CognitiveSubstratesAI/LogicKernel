# ORIGINAL: S13XFLD's test of the calls of a function held in a field (field_calls.jl; audits D-1706 and D-1708). The list is held to the
# source text, and at every listed place a method defined after the caller was compiled is the one that runs, as C's pointer reaches
# the function that is there now.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include("text_images.jl")
include("field_calls.jl")
isdefined(X, :S_sdlnscolour) ||                       # XPCE.jl includes it on MacOS only
    Base.include(X, joinpath(@__DIR__, "..", "src", "sdl", "sdlnscolour.jl"))

# ── the list and the source ─────────────────────────────────────────────────────────────────────────────────

const TREES = parsed_files(joinpath(@__DIR__, "..", "src"))
const FIELDS = function_fields(TREES)
const FOUND = field_calls(TREES, FIELDS)

"""
The five functions that hold a `Base.invokelatest` that is no call through a field, with their number of them (audit D-1754 (41)): each
is a barrier, a call with an argument whose type is known at run time only. A sixth place needs a ruling of its own.
"""
const BARRIERS = [
    ("itf/console.jl", :Stub__vCprintf, 2, "itf/console.c:118",
        "a barrier: the type of Julia's stdout is known at run time only"),
    ("itf/console.jl", :Stub__Cputchar, 2, "itf/console.c:125",
        "a barrier: the type of Julia's stdout is known at run time only"),
    ("itf/console.jl", :Stub__Cgetline, 1, "itf/console.c:134",
        "a barrier: the type of Julia's stdin is known at run time only"),
    ("itf/console.jl", :Stub__Cflush, 1, "itf/console.c:143",
        "a barrier: the type of Julia's stdout is known at run time only"),
    ("h/stream.jl", :Sopen_iri_or_file, 1, "unx/file.c:673",
        "a barrier: the term type of the thread's engine is known at run time only")
]

"How often each value is in `xs`."
function counted(xs)
    n = Dict{Any, Int}()
    foreach(x -> n[x] = get(n, x, 0) + 1, xs)
    return n
end
"What only one of the two has, said on stderr: `true` when there is nothing."
function same(listed, found)::Bool
    a, b = Set(listed), Set(found)
    foreach(k -> println(stderr, "  not in the source as listed: ", k), setdiff(a, b))
    foreach(k -> println(stderr, "  not listed: ", k), setdiff(b, a))
    return a == b
end

@testset "xpce: the list of calls through a field is the source's" begin
    @test length(TREES) > 250
    broken = String[]
    for (file, tree) in TREES
        walk(x -> x.head in (:error, :incomplete) && push!(broken, file), tree)
    end
    @test isempty(broken)
    @test issubset([row[3] for row in FIELD_CALLS], FIELDS) && length(FIELDS) > 50

    helped = [c for c in FOUND if c[5] !== nothing && c[5] !== :invokelatest]
    plain = [c[1:3] for c in FOUND if c[5] === nothing]
    @test length(helped) > 60 && length(FIELD_CALLS) > 50
    listed = Dict{Any, Int}(row[1:5] => c_calls(row[6]) for row in FIELD_CALLS)
    @test same(listed, counted(helped))
    # any other place is a plain call, and those are known
    @test !isempty(plain)
    @test same(Dict{Any, Int}(r[1:3] => 1 for r in PLAIN_FIELD_CALLS), counted(plain))
    # `invokelatest` itself is in the three helpers (callField has a method of its own for an `Any`) and in the five barriers
    @test length(BARRIERS) == 5 && allunique(row[1:2] for row in BARRIERS)
    @test all(row -> startswith(row[5], "a barrier: "), BARRIERS)
    helpers = Dict{Any, Int}(
        ("h/kernel.jl", :callSend) => 1,
        ("h/kernel.jl", :callGet) => 1,
        ("h/kernel.jl", :callField) => 2
    )
    listed = merge(helpers, Dict{Any, Int}(row[1:2] => row[3] for row in BARRIERS))
    @test same(listed, counted(c[1:2] for c in FOUND if c[5] === :invokelatest))

    # one row a place, each with a C line
    @test allunique(row[1:3] for row in FIELD_CALLS)
    c_line = r"^\w+/\w+\.[chm]:\d+(-\d+)?( \d+)*$"
    @test all(row -> occursin(c_line, row[6]), FIELD_CALLS)
    @test all(row -> occursin(c_line, row[4]), BARRIERS)
    @test all(row -> occursin(c_line, row[4]) && !isempty(row[5]), PLAIN_FIELD_CALLS)
end

@testset "xpce: the reader finds every form of such a call" begin
    text = """
    mutable struct holder{F, V}
        hook::Union{Nothing, Function}
        table::Vector{Function}
        own::F
        maybe::Union{Nothing, V}
        number::Int
    end
    module inner
    function direct(h) h.hook(1) end
    end
    indexed(h) = h.table[2]()
    @inline function a_local(h)::Int
        k = h.hook
        k === nothing || k(1)
        return h.number(2)
    end
    either(h, b) = (g = b ? h.hook : nothing; g(1))
    of_a_parameter(h) = h.own(h.maybe(1))
    asserted(h) = (h.hook::Function)(1)
    (h::holder)(x) = h.hook(x)
    helped(h) = callField(Int, h.hook::Function, 1)
    argument(f) = callField(Int, f, 1)
    sent(m) = callSend(m.hook, 1) && callSend(f, 1)
    raw(h) = Base.invokelatest(h.hook)
    no_field(h) = Base.hook(h) + hook(h) + h.number
    setup.hook(3)
    """
    trees = ["f.jl" => Meta.parseall(text)]
    fields = function_fields(trees)
    @test fields == Set([:hook, :table, :own, :maybe])
    @test [c[2:5] for c in field_calls(trees, fields)] == [
        (:direct, :hook, nothing, nothing),
        (:indexed, :table, nothing, nothing),
        (:a_local, :hook, nothing, nothing),
        (:either, :hook, nothing, nothing),
        (:of_a_parameter, :own, nothing, nothing),
        (:of_a_parameter, :maybe, nothing, nothing),
        (:asserted, :hook, nothing, nothing),
        (Symbol("h::holder"), :hook, nothing, nothing),
        (:helped, :hook, "Int", :callField),
        (:argument, nothing, "Int", :callField),
        (:sent, :hook, "status", :callSend),
        (:raw, nothing, nothing, :invokelatest),
        (:toplevel, :hook, nothing, nothing)
    ]
end

# ── a later method at every place ───────────────────────────────────────────────────────────────────────────

"Runs `run()` while `field` of `o` is `v`."
function holding(run, o, field::Symbol, v)::Nothing
    old = getproperty(o, field)
    setproperty!(o, field, v)
    try
        run()
    finally
        setproperty!(o, field, old)
    end
    return nothing
end
"`run()` while @pce catches the error `id`."
function catching(run, id)::Nothing
    X.catchErrorPce(X.GD.PCE, id)
    run()
    X.catchPopPce(X.GD.PCE)
    return nothing
end
"Keeps `o`: a test holds one reference on it."
referenced(o) = (X.addRefObj(o); o)
new_point() = referenced(X.Point(new(:ClassPoint, int(1), int(2))))

const HOST = X.GD.TheCallbackFunctions
const NONE = X.PceAny[]
const LETTER = Int(0x4E00)                               # no Latin-1: the host is asked
"""
For the function and the field of a row: what the function in the field does, and what puts a function there and makes the call. The
place is called from here, not by a message: that would go through a pointer itself, and so in the world of now.
"""
const PLACES = Dict{Tuple{Symbol, Symbol}, Tuple{Any, Any}}()
place(run, at::Symbol, field::Symbol, body) = (PLACES[(at, field)]=(body, run); nothing)
"A place that calls the host's function `field`, reached by `run()`."
asks(run, at::Symbol, field::Symbol, body) =
    place(f -> holding(run, HOST, field, f), at, field, body)

let p = new_point(), n = Ref(2)
    X.setFlag(p, X.F_INSPECT)
    place(:assignField, :changedFunction, (o, field) -> true) do f
        holding(X.GD.ClassPoint, :changedFunction, X.SendFunc(f)) do
            X.@assign p x int(n[] += 1)
        end
    end
end
let p = new_point()
    X.getCloneObject(p)                                # makes the table of the clones
    copied(me, clone) = (X.clonePceSlots(me, clone); true)
    place(:getClone2Object, :cloneFunction, copied) do f
        holding(X.GD.ClassPoint, :cloneFunction, X.SendFunc(f)) do
            X.clearHashTable(X.S_object.CloneTable)
            X.getClone2Object(p)
        end
    end
end
place(:run_pce_exit_hooks, :function, rval -> nothing) do f
    st, trap = X.S_goodies, X.GD.PCE.trap_errors
    holding(st, :exit_running, 0) do
        holding(() -> X.run_pce_exit_hooks(0), st, :atexit_head, X.atexit_entry(f, nothing))
    end
    X.@assign X.GD.PCE trap_errors trap
end
let p = new_point(), offset = X.PceAny[X.ZERO, X.ZERO]
    send() = X.vm_send(p, X.NAME_offset, X.classOfObject(p), 2, offset)
    send()                                 # the first message to a class reads the defaults, with goals of its own
    place(:pceExecuteGoal, :call, (implementation, handle) -> 1) do f
        holding(send, X.GD, :PceProfile, X.pce_profile_hooks(f, node -> nothing, nothing))
    end
    place(:pceExecuteGoal, :exit, node -> nothing) do f
        holding(send, X.GD, :PceProfile, X.pce_profile_hooks((m, h) -> 1, f, nothing))
    end
end

asks(() -> X.hostCall(X.pce_goal()), :hostCall, :hostCall, goal -> true)
place(:pceDispatch, :DispatchEvents, (input, time) -> true) do f
    holding(() -> X.pceDispatch(nothing, 0), X.GD, :DispatchEvents, f)
end
asks(() -> X.hostSend(X.NIL, X.NAME_x, 0, NONE), :hostSend, :hostSend, (h, s, n, v) -> true)
asks(() -> X.hostGet(X.NIL, X.NAME_x, 0, NONE), :hostGet, :hostGet, (h, s, n, v) -> X.ONE)
asks(() -> X.hostQuery(1, X.PceCValue()), :hostQuery, :hostQuery, (what, value) -> 0)
asks(() -> X.hostAction(1), :hostAction, :hostActionv, (what, args) -> 0)
asks(() -> X.hostWcWidth(LETTER), :hostWcWidth, :wcwidth, c -> 2)
asks(() -> X.hostIsLetter(LETTER), :hostIsLetter, :is_letter, c -> true)
asks(() -> X.hostIsWordChar(LETTER), :hostIsWordChar, :is_word_char, c -> true)
asks(() -> X.hostIsLayout(LETTER), :hostIsLayout, :is_layout, c -> false)
asks(() -> X.hostIsDigit(LETTER), :hostIsDigit, :is_digit, c -> false)
asks(() -> X.hostIsEndsline(LETTER), :hostIsEndsline, :is_endsline, c -> false)
asks(() -> X.Cprintf("x"), :Cprintf, :vCprintf, (fmt, args) -> nothing)
asks(() -> X.Cvprintf("x", ()), :Cvprintf, :vCprintf, (fmt, args) -> nothing)
asks(() -> X.Cputchar(65), :Cputchar, :Cputchar, c -> c)
asks(() -> X.Cputstr(X.CharArray(X.NAME_x).data), :Cputstr, :Cputchar, c -> c)
asks(() -> X.Cflush(), :Cflush, :Cflush, () -> nothing)
asks(() -> X.Cgetline(zeros(X.charA, 8), 8), :Cgetline, :Cgetline, (line, size) -> nothing)

"What a host that sets the context answers: the one before."
old_context(context) = X.instance(X.NAME_pce)
let rc = referenced(X.RC(new(:ClassRC, X.CtoName("icon"))))
    # the resource is not there, once with a context and once without
    function open_both()
        for context in (X.NAME_user, X.NIL)
            X.@assign rc context context
            catching(() -> X.Sopen_object(rc, "r"), X.NAME_openFile)
        end
    end
    place(:Sopen_object, :rc_open, (name, class, mode) -> nothing) do f
        holding(HOST, :setHostContext, old_context) do
            holding(open_both, HOST, :rc_open, f)
        end
    end
    place(:Sopen_object, :setHostContext, old_context) do f
        holding(HOST, :rc_open, (name, class, mode) -> nothing) do
            holding(open_both, HOST, :setHostContext, f)
        end
    end
    asks(:initialiseRC, :getHostContext, receiver -> X.NIL) do
        X.initialiseRC(rc, X.CtoName("icon"), X.DEFAULT)
    end
end
let ch = referenced(new(:ClassChain)), g = X.pce_goal()
    g.flags = X.PCE_GF_SEND
    g.receiver = ch
    g.selector = X.NAME_append
    X.pceResolveImplementation(g)
    X.pceInitArgumentsGoal(g)
    g.flags |= X.PCE_GF_HOSTARGS
    asks(:writeGoal, :writeGoalArgs, goal -> true) do
        holding(HOST, :vCprintf, (fmt, args) -> nothing) do
            holding(() -> X.writeGoal(g), HOST, :Cputchar, c -> c)
        end
    end
end
let p = new_point()
    X.setFlag(p, X.F_ISHOSTDATA)
    asks(:getTranslateType, :translate, (value, type) -> nothing) do
        X.getTranslateType(X.GD.TypeInt, p, X.NIL)
    end
end
let p = new_point(), three = X.PceAny[int(3)]
    m = referenced(X.Message(new(:ClassMessage, p, X.NAME_x, int(3))))
    asks(:initialiseMessagev, :getHostContext, receiver -> X.NIL) do
        X.initialiseMessagev(m, p, X.NAME_x, 1, three)
    end
    asks(:ExecuteMessage, :setHostContext, old_context) do
        X.@assign m context X.NAME_user
        X.ExecuteMessage(m)
    end
    o = referenced(X.Obtain(new(:ClassObtain, p, X.NAME_x)))
    asks(:initialiseObtainv, :getHostContext, receiver -> X.NIL) do
        X.initialiseObtainv(o, p, X.NAME_x, 0, NONE)
    end
    asks(:getExecuteObtain, :setHostContext, old_context) do
        X.@assign o context X.NAME_user
        X.getExecuteObtain(o)
    end
end
asks(:wait_host, :setHostContext, old_context) do
    holding(() -> X.wait_host(true, X.NAME_x), HOST, :hostSend, (h, s, n, v) -> true)
end

place(:sdl_audio_event, :media_sources, () -> false) do f
    ticks = X.SDL_UserEvent(X.MY_EVENT_MEDIA, 0, 0, 0, 0, C_NULL, C_NULL)
    holding(X.S_sdlaudio, :media_sources, Function[f]) do
        X.sdl_audio_event(X.event_of(ticks))
    end
end
place(:resolve_block_invoke, :resolve, () -> nothing) do f
    holding(() -> X.resolve_block_invoke(C_NULL), X.S_sdlnscolour, :resolve, f)
end
if isdefined(X, :source_read)                          # vid_ffmpeg.jl: not on Windows and MacOS
    const NO_BYTES = Ptr{UInt8}(C_NULL)
    "A reader or writer record while C has its address."
    function recorded(run, r)::Nothing
        run(X.record_pointer(r))
        X.forget_record(r)
        return nothing
    end
    reader(read, seek) =
        X.ff_reader(X.vb_source(nothing, read, seek, nothing, String[], nothing))
    place(:source_read, :read, (closure, buf, size) -> 0) do f
        recorded(p -> X.source_read(p, NO_BYTES, Cint(9)), reader(f, nothing))
    end
    place(:source_seek, :seek, (closure, offset, whence) -> 0) do f
        recorded(p -> X.source_seek(p, Int64(3), Cint(0)), reader(nothing, f))
    end
    place(:target_write, :write, (closure, data, len) -> true) do f
        w = X.ff_writer()
        w.write = f
        recorded(p -> X.target_write(p, NO_BYTES, Cint(9)), w)
    end
end

let gr = cell()
    place(:blink_redraw, :blink_changed, graphical -> nothing) do f
        holding(() -> X.blink_redraw(gr), X.S_textcursor, :blink_changed, f)
    end
end
"The image's own function of the field a place is at: what stands for it is to do the same."
const OWN = Ref{Any}(nothing)
own(args...) = OWN[](args...)
"Runs `run(ti)` while `f` stands for the function in `field` of the image."
function in_image(run, ti, F, field::Symbol, f)::Nothing
    OWN[] = getproperty(ti, field).f
    return holding(() -> run(ti), ti, field, F(f))
end
"The first line of the image, filled as a new one."
function fill_first(ti)::Nothing
    line = X.text_line()
    X.ensure_chars_line(line, 80)
    X.do_fill_line(ti, line, 0)
    return nothing
end
let images = (
        # too long, cut behind the tab: it seeks and scans once more
        image(source("g\tggggggg\n"), 60, 100; wrap=X.NAME_word, tabs=20),
        # too long, cut at the margin: it scans for the end of the line
        image(source("ggggggggg\n"), 60, 100; wrap=X.NAME_none)
    )
    for (field, F) in
        ((:seek, X.SeekFunction), (:fetch, X.FetchFunction), (:scan, X.ScanFunction))
        place(:do_fill_line, field, own) do f
            foreach(ti -> in_image(fill_first, ti, F, field, f), images)
        end
    end
    no_margin(text, left, right) = (left[]=0; right[]=0; nothing)
    place(:do_fill_line, :margin, no_margin) do f
        holding(() -> fill_first(images[1]), images[1], :margin, X.MarginFunction(f))
    end
    place(:paragraph_start, :scan, own) do f
        in_image(ti -> X.paragraph_start(ti, 5), images[2], X.ScanFunction, :scan, f)
    end
end
let ti = image(source("gg\ngg"), 60, 100), sb = raw(X.ScrollBar, :ClassScrollBar)
    X.initialiseGraphical(sb, X.ZERO, X.ZERO, int(10), int(100))
    X.@assign sb auto_hide X.OFF
    rewound(run) = f -> holding(run, ti, :rewind, X.RewindFunction(f))
    update() = (ti.change_start=0; ti.change_end=X.INFINITE; X.updateMapTextImage(ti))
    plines() = X.make_pline_map(ti, [X.pline(0, 0) for _ in 1:20], Ref(20))
    place(rewound(update), :updateMapTextImage, :rewind, text -> nothing)
    place(rewound(plines), :make_pline_map, :rewind, text -> nothing)
    place(:bubbleScrollBarTextImage, :rewind, text -> nothing) do f
        rewound(() -> X.bubbleScrollBarTextImage(ti, sb))(f)
    end
end

"Where the functions of the places are defined, and defined again."
module Late end
"Which of the definitions ran, call by call."
const RAN = Int[]
"""
Gives the function `name` of `Late` the method that notes `n` and does what `body` does; the function. With the one argument `:plain`
it only notes.
"""
define(name::Symbol, n::Int, body) = Core.eval(
    Late,
    :(
        function $name(args...)
            push!($RAN, $n)
            args === (:plain,) && return nothing
            return $body(args...)
        end
    )
)
"""
What runs when the place is reached, when `f` is defined again, with a plain call, and when the place is reached once more. All of it
is one call: the world of its plain calls is the one from before the second definition.
"""
function replaced_between(run, f, name::Symbol, body)
    ran() = (seen=copy(RAN); empty!(RAN); seen)
    ran()
    run(f)
    before = ran()
    define(name, 2, body)
    f(:plain)
    plain = ran()
    run(f)
    return (before, plain, ran())
end

@testset "xpce: a call through a field reaches a later method" begin
    rows = [r for r in FIELD_CALLS if r[5] === :callField || r[1] == "ker/object.jl"]
    isdefined(X, :source_read) || filter!(r -> r[1] != "sdl/vid_ffmpeg.jl", rows)
    # the others call through callSend and callGet, like these two of object.jl: test_h.jl has their test
    @test length(rows) > 40 && Set(r[2:3] for r in rows) == keys(PLACES)
    @testset "$at, $field" for (_, at, field, _, _, lines) in rows
        body, run = PLACES[(at, field)]
        name = Symbol(at, :_, field)
        f = define(name, 1, body)
        before, plain, after = Base.invokelatest(replaced_between, run, f, name, body)
        @test length(before) >= c_calls(lines) && all(==(1), before)
        @test plain == [1]                             # the control: the caller's world did not move
        @test length(after) == length(before) && all(==(2), after)
    end
end

@testset "xpce h/kernel: the result of a call through a field is the C declaration's" begin
    @test X.callField(Int, () -> 3) === 3 && X.callField(Nothing, () -> nothing) === nothing
    @test X.callField(X.hostInt, () -> true) === true
    @test X.callField(X.hostInt, () -> 0) === 0
    @test_throws TypeError X.callField(Int, () -> true)
    @test_throws TypeError X.callField(Nothing, () -> 1)
    @test_throws TypeError X.callField(Bool, () -> nothing)
    # an `Any` of C: a view gives its record, as from callGet
    p = new_point()
    @test X.callField(X.PceAny, () -> p) === X.instance(p)
    @test X.callField(X.PceAny, () -> X.ONE) === X.ONE
    @test_throws TypeError X.callField(X.PceAny, () -> "text")
end
