# ORIGINAL: test of packages/xpce/src/win/picture.jl. The expected values are worked out from picture.c (no xpce runs here).
include("booted_windows.jl")

note(:scrollbarsWindowDecorator, true)

@testset "make" begin                                      # picture.c initialisePicture, rc_picture
    drawn()
    p = held(X.PictureObj(new(:ClassPicture)))
    dw = X.WindowDecorator(p.decoration)
    # ->scrollbars is no method of a window: window.c catchAllWindowv decorates it
    @test X.instanceOfObject(dw, X.GD.ClassWindowDecorator) && dw.window == p
    @test noted("scrollbars") == [(:scrollbarsWindowDecorator, dw, X.NAME_both)]
    @test numbers(p.area) == (0, 0, 400, 200)
    q = held(X.PictureObj(new(:ClassPicture, X.DEFAULT, size_(30, 40))))
    @test numbers(q.area) == (0, 0, 30, 40)
end
