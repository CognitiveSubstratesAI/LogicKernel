# ORIGINAL: rows of the class declarations of packages/xpce whose function has not the number of arguments the row passes. C calls
# through a pointer and does not notice; the expected values are read from the C files named.
include("booted_items.jl")

"What `->name args` gives, called through the class, as C does."
sent(o, nm, args...) = X.sendPCE(o, nm, args...)

@testset "virtualObject() takes the object only (dialogitem.c:1059-1069, graphical.c:3656, object.c:713)" begin
    di = X.DialogItem(new(:ClassDialogItem, name("apple")))
    # ->default, ->label_width, ->value_width: they fail, which is no error
    @test !sent(di, X.NAME_default, int(1)) && !sent(di, X.NAME_labelWidth, int(3)) &&
        !sent(di, X.NAME_valueWidth, int(3))
    @test !sent(di, X.NAME_apply, X.ON) && !sent(di, X.NAME_restore)
    @test !X.virtualObject(di) && !X.virtualObject(di, int(1), int(2))
end

@testset "rotateCircle() takes the circle only (circle.c:84-86, 174)" begin
    c = X.Circle(new(:ClassCircle, int(10)))
    before = numbers(c.area)
    @test sent(c, X.NAME_rotate, int(90)) && numbers(c.area) == before
end

@testset "repeatSearchListBrowser() reads neither its character nor its event (listbrowser.c:1005-1018, 2156)" begin
    lb = X.ListBrowser(new(:ClassListBrowser))
    @test X.isNil(lb.search_string) && !sent(lb, X.NAME_repeatSearch)          # no search is going on
    foreach(s -> X.sendPCE(lb, X.NAME_append, name(s)), ("abc", "xyz", "abd"))
    X.@assign lb search_string X.StringObj(X.CtoString("ab"))
    X.@assign lb search_hit int(0)
    @test sent(lb, X.NAME_repeatSearch) && lb.search_hit == int(2) &&
        lb.search_origin == int(1)
    @test !sent(lb, X.NAME_repeatSearch) && lb.search_origin == int(1)         # nothing after it: the origin is put back
end
