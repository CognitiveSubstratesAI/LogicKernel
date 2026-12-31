# ORIGINAL: test of packages/xpce/src/sdl/sdlfont.jl. Which fonts a machine has is not known, so the expected values come from
# Pango itself, asked by the test. Without Pango the tests are left out, and that is said.
using Test
using Libdl
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

const HAVE_PANGO = Libdl.dlopen(X.libpangocairo; throw_error=false) !== nothing
HAVE_PANGO ||
    @info "test_sdlfont.jl: $(X.libpangocairo) is not installed, nothing is tested"
HAVE_PANGO || @testset "SKIPPED, no Pango: fonts" begin
    @test_skip HAVE_PANGO                  # a row of the summary, so the run shows what was left out
end

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)
font(family, style, points, weight) =
    X.FontObj(new(:ClassFont, family, style, int(points), weight))

if HAVE_PANGO
    f = font(X.NAME_sans, X.NAME_italic, 12, X.NAME_bold)

    @testset "ws_create_font (sdlfont.c:228-303)" begin
        @test X.ws_create_font(f)
        wsf = f.ws_ref
        @test wsf isa X.ws_font && wsf.references == 1
        @test X.ws_create_font(f) && f.ws_ref === wsf    # already done
        scale = X.S_sdlfont.font_scale
        @test X.pango_font_description_get_size(wsf.desc) == trunc(Int, 12 * 1024 * scale)
        @test X.pango_font_description_get_weight(wsf.desc) == 700
        @test X.pango_font_description_get_style(wsf.desc) == X.PANGO_STYLE_ITALIC
        family = unsafe_string(X.pango_font_description_get_family(wsf.desc))
        @test family == X.nameToUTF8(X.pangoFamilyFont(X.NAME_sans))
        metrics = X.pango_font_get_metrics(wsf.font, C_NULL)
        @test wsf.ul_thickness ==
            X.pango_font_metrics_get_underline_thickness(metrics) / 1024
        @test wsf.ul_position == X.pango_font_metrics_get_underline_position(metrics) / 1024
        @test wsf.st_thickness ==
            X.pango_font_metrics_get_strikethrough_thickness(metrics) / 1024
        @test wsf.st_position ==
            X.pango_font_metrics_get_strikethrough_position(metrics) / 1024
        X.pango_font_metrics_unref(metrics)
    end

    # SYNC 11.0.4: c162cc603
    @testset "the cache of shaped texts (sdlfont.c:311-445 of 11.0.4)" begin
        S = X.S_sdlfont
        function cached()
            texts, tl = String[], S.lru_head
            while tl !== nothing
                push!(texts, tl.text[1:(tl.len)])
                tl.next === nothing && @test S.lru_tail === tl
                tl = tl.next
            end
            return texts
        end
        function text_in(layout)
            s = @ccall X.libpango.pango_layout_get_text(layout::Ptr{Cvoid})::Cstring
            return unsafe_string(s)
        end
        X.flush_text_layouts(f.ws_ref)
        others = length(S.text_layouts)
        lay(s, g=f) = X.ws_text_layout(g, s, ncodeunits(s))
        a, b, c = lay("one"), lay("two"), lay("three")
        @test length(Set((a, b, c))) == 3 && text_in.((a, b, c)) == ("one", "two", "three")
        @test cached()[1:3] == ["three", "two", "one"]
        @test lay(string("o", "ne")) == a && cached()[1:3] == ["one", "three", "two"]     # the text counts, not its address
        @test lay("one") == a && lay("three") == c &&
            cached()[1:3] == ["three", "one", "two"]
        @test X.ws_text_layout(f, "one more", 3) == a                  # the first three bytes
        @test X.pango_font_description_equal(
            X.pango_layout_get_font_description(a), f.ws_ref.desc
        ) != 0
        @test length(S.text_layouts) == others + 3
        # another font has layouts of its own, that go with it
        g = font(X.NAME_sans, X.NAME_normal, 33, X.NAME_normal)
        before = lay("one")
        d = lay("one", g)
        @test d != a && lay("one") == before && length(S.text_layouts) == others + 4
        @test X.text_layout_hash_key(f.ws_ref, "one", 3) !=
            X.text_layout_hash_key(f.ws_ref, "two", 3)
        gone = g.ws_ref
        shared = X.ws_clone_ws_font(gone)
        X.ws_destroy_font(g)                                           # a clone still uses it
        @test length(S.text_layouts) == others + 4
        g.ws_ref = shared
        X.ws_destroy_font(g)
        @test length(S.text_layouts) == others + 3 &&
            !any(t -> t.wsf === gone, keys(S.text_layouts))
        # the least recently used one makes room
        lay("one")
        i = 0
        while length(S.text_layouts) < X.TEXT_LAYOUT_CACHE_SIZE
            lay("text $(i += 1)")
        end
        lay("one")
        oldest = S.lru_tail
        lay("the last one")
        @test length(S.text_layouts) == X.TEXT_LAYOUT_CACHE_SIZE == 8192
        @test !haskey(S.text_layouts, oldest) && lay("one") == a && S.lru_tail !== oldest
        X.flush_text_layouts(f.ws_ref)
        @test length(S.text_layouts) <= others && length(cached()) == length(S.text_layouts)
    end

    @testset "metrics (sdlfont.c:98-179)" begin
        wsf = f.ws_ref
        # the ink of one letter, as Pango lays it out
        function ink(text)
            layout = X.ws_new_layout(f)
            X.pango_layout_set_text(layout, text, -1)
            r = Ref(X.PangoRectangle(0, 0, 0, 0))
            X.pango_layout_get_extents(layout, r, C_NULL)
            base = X.pango_layout_get_baseline(layout)
            X.g_object_unref(layout)
            return ((base - r[].y) / 1024, (r[].y + r[].height - base) / 1024)
        end
        inks = [ink(string(c)) for c in "blpqgyÉÂ"]
        @test X.valNum(f.ascent) ≈ maximum(first, inks) + 1 atol = 1.1
        @test X.valNum(f.descent) ≈ maximum(last, inks) + 1 atol = 1.1
        @test X.valNum(f.ex) ≈ sum(ink("x")) atol = 1.1
    end

    @testset "coverage (sdlfont.c:372-532)" begin
        @test X.s_has_char_family(f, Int('A'))
        @test !X.s_has_char_family(f, 0x110000) && !X.s_has_char_family(f, -1)
        a, z = Ref(-1), Ref(-1)
        X.f_domain(f, false, a, z)
        covers(c) = X.pango_font_has_char(f.ws_ref.font, c) != 0
        @test covers(a[]) && covers(z[])
        @test !any(covers, 0:(a[] - 1)) && !any(covers, (z[] + 1):0x10ffff)
        fa, fz = Ref(-1), Ref(-1)
        X.f_domain(f, true, fa, fz)
        @test fa[] <= a[] && fz[] >= z[]
        @test f.ws_ref.dom_main.computed && f.ws_ref.dom_family.computed
        f.ws_ref.dom_main.first = 5                      # the cache answers
        X.f_domain(f, false, a, z)
        @test a[] == 5
        f.ws_ref.dom_main.computed = false
    end

    @testset "envelope (sdlfont.c:473-482)" begin
        a, z = Ref(-1), Ref(-1)
        X.envelope_domain(X.cov_envelope(3, 9, true), a, z)
        @test (a[], z[]) == (3, 9)
        X.envelope_domain(X.cov_envelope(3, 9, false), a, z)
        @test (a[], z[]) == (0, 0x10ffff)
    end

    @testset "width cache (sdlfont.c:538-596)" begin
        w = Ref(0.0f0)
        @test !X.s_cwidth(0x3041, f, w)
        @test X.s_setcwidth(0x3041, f, 7.5)
        @test X.s_cwidth(0x3041, f, w) && w[] == 7.5
        @test !X.s_cwidth(0x3042, f, w)                  # same page, not set
        @test !X.s_cwidth(0x3141, f, w)                  # another page
        @test X.s_setcwidth(0xffff, f, 1.0) && X.s_cwidth(0xffff, f, w)
        @test !X.s_setcwidth(0x10000, f, 1.0) && !X.s_cwidth(0x10000, f, w)
        X.clean_width_cache(f.ws_ref.wcache)
        @test !X.s_cwidth(0x3041, f, w)
    end

    @testset "properties and variants (sdlfont.c:305-346, 598-645)" begin
        @test X.ws_font_from_description(f, f.ws_ref.desc) == f
        desc = X.pango_font_description_copy(f.ws_ref.desc)
        X.pango_font_description_set_weight(desc, X.PANGO_WEIGHT_LIGHT)
        X.pango_font_description_set_style(desc, X.PANGO_STYLE_OBLIQUE)
        g = X.ws_font_from_description(f, desc)
        @test g.weight == X.NAME_light && g.style == X.NAME_oblique &&
            g.family == X.NAME_sans
        @test X.valNum(g.points) == 12
        X.pango_font_description_set_weight(desc, 450)
        X.pango_font_description_set_family(
            desc, X.nameToUTF8(X.pangoFamilyFont(X.NAME_mono))
        )
        g = X.ws_font_from_description(f, desc)
        @test g.family == X.NAME_mono && X.valInt(g.weight) == 450
        X.pango_font_description_free(desc)
        desc = X.pango_font_describe(f.ws_ref.font)
        family = unsafe_string(X.pango_font_description_get_family(desc))
        @test X.nameToUTF8(X.Name(X.ws_get_pango_property(f, X.NAME_family))) == family
        size = X.pango_font_description_get_size(desc) / 1024
        @test X.valNum(X.ws_get_pango_property(f, X.NAME_size)) == size
        @test X.ws_get_pango_property(f, X.NAME_points) === nothing
        X.pango_font_description_free(desc)
    end

    @testset "families (sdlfont.c:677-770)" begin
        count(sheet) = X.valInt(sheet.attributes.size)
        all = count(X.ws_font_families(X.DEFAULT, X.DEFAULT))
        mono = count(X.ws_font_families(X.ON, X.DEFAULT))
        other = count(X.ws_font_families(X.OFF, X.DEFAULT))
        @test all > 0 && mono + other == all
        @test count(X.ws_font_families(X.DEFAULT, X.CtoName("A"))) <= all
        @test !X.family_covers("sans", X.CtoName("\U10fffe"))
    end

    @testset "ws_destroy_font (sdlfont.c:355-369)" begin
        wsf = f.ws_ref
        @test X.ws_clone_ws_font(wsf) === wsf && wsf.references == 2
        X.ws_destroy_font(f)
        @test f.ws_ref === nothing && wsf.references == 1
        f.ws_ref = wsf
        X.ws_destroy_font(f)
        @test wsf.references == 0
        X.ws_destroy_font(f)                             # nothing to destroy
        @test f.ws_ref === nothing
    end
end
