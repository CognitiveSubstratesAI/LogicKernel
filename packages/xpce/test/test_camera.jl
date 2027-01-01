# ORIGINAL: gra/camera.c. The device (sdlcamera.c) is a stand-in here. Expected values are worked out from the C.
include("bare_records.jl")

X.GD.ClassImage = Other_
define_function(:newObject, (class, args...) -> bare(X.Image, Other_))
replace_function(:ws_open_camera)
replace_function(:ws_close_camera, nothing)
replace_function(:ws_test_camera_frame)

@testset "a camera (camera.c:49-103)" begin
    c = bare(X.Camera, Other_)
    @test X.initialiseCamera(c, X.DEFAULT) && X.isNil(c.name) &&
        c.status == X.NAME_closed && X.isNil(c.writer)
    @test X.initialiseCamera(c, X.NAME_front) && c.name == X.NAME_front
    s = size_(640, 480)
    @test X.openCamera(c, s) && calls() == [(:ws_open_camera, c, s)]
    c.status = X.NAME_waiting
    @test X.openCamera(c, s) && isempty(calls())
    @test X.closeCamera(c) && first.(calls()) == [:ws_close_camera]
    X.sdlTestFrameCamera(c, int(4), int(2), X.NIL, X.DEFAULT)
    @test only(calls()) == (:ws_test_camera_frame, c, 4, 2, X.Colour(X.NIL), X.NAME_yuy2)
    X.sdlTestFrameCamera(c, int(4), int(2), X.NIL, X.NAME_mjpg)
    @test last(only(calls())) == X.NAME_mjpg
    @test length(X.var_camera) == 8 && length(X.send_camera) == 5
end
