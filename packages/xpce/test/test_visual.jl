# ORIGINAL: gra/visual.c, the walks over the consists-of tree of visual objects. The tree is a table in this file: `getv` and
# `getPCE`, by which C asks an object for <-contained_in and <-contains, are answered from it, so nothing of xpce is booted.
# Expected values are worked out from the C.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE

function bare(T, class=nothing)
    o = T(X.instance(UInt(0), UInt(0), UInt(0), X.slotcount(T)))
    class === nothing || (o.class = class)
    return o
end
const Meta_ = bare(X.Class)
function bareclass(tree_index, neighbour_index)
    c = bare(X.Class, Meta_)
    c.tree_index = tree_index
    c.neighbour_index = neighbour_index
    c.changed_messages = X.NIL
    # what freedClass() reads when an object of the class goes (class.c)
    c.no_freed = X.ZERO
    c.freed_messages = X.NIL
    c.instances = X.NIL
    return c
end
Meta_.class = Meta_
Meta_.tree_index = 90
Meta_.neighbour_index = 91
const Visual_ = bareclass(1, 50)
const Frame_ = bareclass(2, 3)
const Window_ = bareclass(4, 5)
const Chain_ = bareclass(60, 61)
const Code_ = bareclass(70, 80)
const Other_ = bareclass(85, 86)
X.GD.ClassClass = Meta_
X.GD.ClassVisual = Visual_
X.GD.ClassFrame = Frame_
X.GD.ClassWindow = Window_
X.GD.ClassChain = Chain_
X.GD.ClassCode = Code_
X.instance(X.NIL).class = X.instance(Other_)

"A chain that is locked, so that doneObject() leaves it alone."
function chain(members...)
    ch = bare(X.Chain, Chain_)
    ch.flags = X.F_LOCKED
    ch.size = X.toInt(length(members))
    ch.head = ch.tail = ch.current = X.NILCell
    for m in reverse(members)
        ch.head = X.cell(ch.head, X.rawptr(m))
        ch.tail === X.NILCell && (ch.tail = ch.head)
    end
    return ch
end

const PARENT = IdDict{X.instance, X.instance}()
const MEMBERS = IdDict{X.instance, Vector{X.VisualObj}}()

function answer(o, selector)
    o = X.instance(o)
    selector == X.NAME_containedIn && return get(PARENT, o, nothing)
    selector == X.NAME_contains && haskey(MEMBERS, o) &&
        return X.rawptr(chain(MEMBERS[o]...))
    return nothing
end
@eval X getv(rec, sel, ac::Int, av)::PceAny = $answer(rec, sel)
@eval X getPCE(rec::instance, sel::Name) = $answer(rec, sel)
@eval X newObject(c::Class, v::VisualObj) = $chain(v)
# the chains of getContainedVisual() go again: a bare class has no ->unlink that freeObject() could ask for
@eval X freeObject(o::PceAny) = true

function visual(class, members...)
    v = bare(X.VisualObj, class)
    isempty(members) || (MEMBERS[X.instance(v)] = collect(members))
    for m in members
        PARENT[X.instance(m)] = X.instance(v)
    end
    return v
end

#   frame ─ a ─ deep (a window)
#         └ b (a window)
const deep = visual(Window_)
const a = visual(Visual_, deep)
const b = visual(Window_)
const frame = visual(Frame_, a, b)

@testset "containedInVisual" begin
    @test X.containedInVisual(deep, frame)
    @test X.containedInVisual(deep, deep)
    @test !X.containedInVisual(deep, b)
    @test !X.containedInVisual(frame, deep)
end

@testset "container and frame" begin
    @test X.getContainerVisual(deep, Frame_) == frame
    @test X.getContainerVisual(deep, Visual_) == deep         # the innermost, itself included
    @test X.getContainerVisual(a, Window_) === nothing
    @test X.getFrameVisual(deep) == X.FrameObj(frame)
    @test X.getFrameVisual(frame) == X.FrameObj(frame)
    @test X.getFrameVisual(visual(Visual_)) === nothing       # not in a frame
    @test X.getFrameVisual(visual(Other_)) === nothing        # no visual
    @test X.getReportToVisual(deep) == a
end

@testset "contained" begin
    # @off: only the members of the frame
    @test X.getContainedVisual(frame, Window_, X.OFF) == b
    @test X.getContainedVisual(a, Window_, X.OFF) == deep
    @test X.getContainedVisual(frame, Frame_, X.OFF) === nothing
    @test X.getContainedVisual(deep, Window_, X.OFF) === nothing
    # breadth first: `b` is nearer than `deep`, though `a` comes before it
    @test X.getContainedVisual(frame, Window_, X.ON) == b
    @test X.getContainedVisual(frame, Frame_, X.ON) == frame  # itself included
    @test X.getContainedVisual(a, Window_, X.DEFAULT) == deep
    @test X.getContainedVisual(frame, Code_, X.OFF) === nothing
end

@testset "the methods that say nothing, and the tables" begin
    @test X.getContainedInVisual(a) === nothing
    @test X.getContainsVisual(a) === nothing
    @test X.getMasterVisual(a) == a
    @test X.var_visual === nothing && X.rc_visual === nothing
    @test length(X.send_visual) == 4
    @test length(X.get_visual) == 7
    @test [(m.name, m.arity) for m in X.send_visual] == [
        (X.NAME_reset, 0), (X.NAME_destroy, 0), (X.NAME_containedIn, 1), (X.NAME_report, 3)
    ]
    for m in Iterators.flatten((X.send_visual, X.get_visual))
        n = if m.types === nothing
            0
        elseif m.types isa String
            1
        else
            length(m.types)
        end
        @test m.arity == n
    end
end
