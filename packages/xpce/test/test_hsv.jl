# ORIGINAL: test of packages/xpce/src/gra/hsv.jl. The expected values are read from hsv.c (no xpce runs here);
# the numbers are the output of upstream's two functions compiled alone.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

function three(f, a, b, c)
    x, y, z = Ref(0.0), Ref(0.0), Ref(0.0)
    f(a, b, c, x, y, z)
    return (x[], y[], z[])
end
rgb2hsv(r, g, b) = three(X.RGBToHSV, r, g, b)
hsv2rgb(h, s, v) = three(X.HSVToRGB, h, s, v)

@testset "hsv.c RGBToHSV" begin
    @test rgb2hsv(1.0, 0.0, 0.0) == (0.0, 1.0, 1.0)
    @test rgb2hsv(0.0, 1.0, 0.0) == (0.3333333432674408, 1.0, 1.0)
    @test rgb2hsv(0.0, 0.0, 1.0) == (0.66666668653488159, 1.0, 1.0)
    @test rgb2hsv(0.5, 0.25, 0.75) == (0.75, 0.66666668653488159, 0.75)
    @test rgb2hsv(0.2, 0.4, 0.3) == (0.4166666567325592, 0.5, 0.40000000596046448)
    @test rgb2hsv(0.3, 0.3, 0.3) == (0.0, 0.0, 0.30000001192092896)
    @test rgb2hsv(0.0, 0.0, 0.0) == (0.0, 0.0, 0.0)
    @test rgb2hsv(1.0, 0.0, 0.5) == (0.91666668653488159, 1.0, 1.0)    # h + 1 below 0
end

@testset "hsv.c HSVToRGB" begin
    V, p = 0.80000001192092896, 0.40000000596046448
    @test hsv2rgb(0.0, 1.0, 1.0) == (1.0, 0.0, 0.0)
    @test hsv2rgb(0.1, 0.5, 0.8) == (V, 0.64000004529953003, p)
    @test hsv2rgb(0.25, 0.5, 0.8) == (0.60000002384185791, V, p)
    @test hsv2rgb(0.4, 0.5, 0.8) == (p, V, 0.56000006198883057)
    @test hsv2rgb(0.6, 0.5, 0.8) == (p, 0.55999994277954102, V)
    @test hsv2rgb(0.75, 0.5, 0.8) == (0.60000002384185791, p, V)
    @test hsv2rgb(0.9, 0.5, 0.8) == (V, p, 0.64000016450881958)
    @test hsv2rgb(1.0, 0.5, 0.8) == (V, p, p)       # a hue out of 0..1 is 0
    @test hsv2rgb(-0.1, 0.5, 0.8) == (V, p, p)
end
