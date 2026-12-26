# ORIGINAL: the table generators of packages utf8proc, semweb and sgml (etc/gen_uniname.pl,
# etc/gen_uts39.pl, turtle_chars.pl, unicode_map.pl, xml_unicode.pl) against the tables of
# the Julia ports, run with swipl. The data is term-free: no term type takes part.
#
# Inputs that are not in the repository:
#   gen_uniname.pl: UnicodeData.txt of Unicode 17.0.0. The second testset writes an input
#     back from our own tables; with LOGICKERNEL_UCD_DIR naming a folder that holds the real
#     file, the third testset uses it.
#   gen_uts39.pl: confusables.txt, intentional.txt, IdentifierStatus.txt,
#     IdentifierType.txt,
#     Scripts.txt, ScriptExtensions.txt, PropertyValueAliases.txt: not run.
#   unicode_map.pl: library(unicode/unicode_data) (which needs library(table)) and the
#     UnicodeData.txt the C table was made from: not run.
using Test, LogicKernel, SHA
const LK = LogicKernel

# the generators are Prolog programs only swipl runs: without it (CI's jobs without the oracle) their rows are left out
const _SWIPL = (get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl"))

const _UG_PKG = normpath(joinpath(@__DIR__, "..", "..", "packages"))
const _UG_UNINAME = joinpath(_UG_PKG, "utf8proc", "etc", "gen_uniname.pl")
const _UG_TURTLE = joinpath(_UG_PKG, "semweb", "turtle_chars.pl")
const _UG_XML = joinpath(_UG_PKG, "sgml", "xml_unicode.pl")

# git's blob id of each generator at the package's pinned commit
const _UG_BLOBS = [
    ("utf8proc/etc/gen_uniname.pl", "c9f5d6e4b37ae37e505e3420672b0ec6421a695d"),
    ("utf8proc/etc/gen_uts39.pl", "cf69ee6af4d7898b4259f1c45eea6017bfd685b5"),
    ("semweb/turtle_chars.pl", "e59d015634efbbd821b4606b7164928c322fd4ae"),
    ("semweb/unicode_map.pl", "de0579d40a78663dbf782efb62b184a4b4bf49ec"),
    ("sgml/xml_unicode.pl", "bccd8b67db914ae8d1d2e2d7724e2d68c9c507dd")
]

@testset "the generators are upstream's files" begin
    for (path, id) in _UG_BLOBS
        content = read(joinpath(_UG_PKG, path))
        @test bytes2hex(sha1(vcat(codeunits("blob $(length(content))\0"), content))) == id
    end
end

# --- gen_uniname.pl ------------------------------------------------------------

"Unsigned LEB128 at `names[p]`: the value and the next index."
function _ug_leb(names::AbstractVector{UInt8}, p::Int)
    v = 0
    s = 0
    while true
        x = names[p]
        p += 1
        v |= Int(x & 0x7f) << s
        s += 7
        x < 0x80 && return v, p
    end
end

"`c` as UnicodeData.txt writes a code point."
_ug_hex(c::Int)::String = uppercase(string(c; base=16, pad=4))

"Write, into `dir`, a UnicodeData.txt that holds what our tables hold."
function _ug_write_input(dir::String)
    words = split(String(copy(LK.uniname_words)), '\0')
    prefixes = split(String(copy(LK.uniname_prefixes)), '\0')
    lines = Dict{Int, Vector{String}}()          # code point => its line(s)
    names = LK.uniname_names
    cp = 0
    p = 1
    while p <= length(names)
        delta, p = _ug_leb(names, p)
        cp += delta
        parts = String[]
        while names[p] != 0x00
            id, p = _ug_leb(names, p)
            push!(parts, words[id])
        end
        p += 1
        lines[cp] = ["$(_ug_hex(cp));$(join(parts, ' '));Lo"]
    end
    # a range that comes from a First/Last pair of lines, by its prefix
    markers = Dict(
        "HANGUL SYLLABLE" => "Hangul Syllable",
        "CJK UNIFIED IDEOGRAPH" => "CJK Ideograph",
        "TANGUT IDEOGRAPH" => "Tangut Ideograph"
    )
    for r in unique(r -> (r.start, r.end_), LK.uniname_ranges)
        prefix = String(prefixes[r.prefix + 1])
        first_cp, last_cp = Int(r.start), Int(r.end_)
        if haskey(markers, prefix)
            lines[first_cp] = [
                "$(_ug_hex(first_cp));<$(markers[prefix]), First>;Lo",
                "$(_ug_hex(last_cp));<$(markers[prefix]), Last>;Lo"
            ]
        else
            for c in first_cp:last_cp
                lines[c] = ["$(_ug_hex(c));$prefix-$(_ug_hex(c));Lo"]
            end
        end
    end
    open(joinpath(dir, "UnicodeData.txt"), "w") do io
        for c in sort!(collect(keys(lines)))
            foreach(l -> println(io, l), lines[c])
        end
    end
    return nothing
end

"The initializer of the table `name` of the generated C."
function _ug_initializer(src::String, name::String)::String
    m = match(Regex("\\b" * name * "\\b[^=;]*=(.*?);\\n", "s"), src)
    m === nothing && error("$name not found")
    return String(m[1])
end

"The bytes of the C string literals of `body` (the only escape is `\\0`)."
function _ug_c_strings(body::String)::Vector{UInt8}
    out = UInt8[]
    for m in eachmatch(r"\"((?:[^\"\\]|\\.)*)\"", body)
        append!(out, codeunits(replace(m[1], "\\0" => "\0")))
    end
    return out
end

"Run gen_uniname.pl on `ucd` and hold its C tables to ours."
function _ug_uniname_tables(ucd::String)
    mktempdir() do out
        cmd = `$_SWIPL -q -f none -F none $_UG_UNINAME --
               --ucd-dir $ucd --out $out --version 17.0.0`
        run(pipeline(cmd; stdin=devnull, stderr=devnull))
        src = read(joinpath(out, "uniname_data.c"), String)
        hdr = read(joinpath(out, "uniname_data.h"), String)
        define(name) = parse(Int, match(Regex("#define " * name * "\\s+(\\d+)"), hdr)[1])
        words = _ug_c_strings(_ug_initializer(src, "uniname_words"))
        # the C array has the declared length: a final NUL the literals leave out is zero
        append!(words, zeros(UInt8, define("UNINAME_WORDS_LEN") - length(words)))
        @test words == LK.uniname_words
        prefixes = _ug_c_strings(_ug_initializer(src, "uniname_prefixes"))
        @test push!(prefixes, 0x00) == LK.uniname_prefixes
        ranges = [
            ntuple(i -> parse(Int, m[i]), 4) for m in eachmatch(
                r"\{\s*(0x[0-9a-f]+),\s*(0x[0-9a-f]+),\s*(\d+),\s*(\d+)\s*\}",
                _ug_initializer(src, "uniname_ranges") * ";"
            )
        ]
        ours = [
            (Int(r.start), Int(r.end_), Int(r.prefix), Int(r.kind)) for
            r in LK.uniname_ranges
        ]
        @test ranges == ours
        body = _ug_initializer(src, "uniname_names")
        names = [parse(UInt8, m.match) for m in eachmatch(r"\d+", body)]
        @test names == LK.uniname_names
    end
    return nothing
end

if _SWIPL !== nothing
    @testset "gen_uniname.pl on the input written from our tables" begin
        mktempdir() do ucd
            _ug_write_input(ucd)
            _ug_uniname_tables(ucd)
        end
    end
end

if _SWIPL !== nothing && haskey(ENV, "LOGICKERNEL_UCD_DIR")
    @testset "gen_uniname.pl on UnicodeData.txt" begin
        _ug_uniname_tables(ENV["LOGICKERNEL_UCD_DIR"])
    end
end

# --- turtle_chars.pl and xml_unicode.pl ----------------------------------------
#
# Their mkclassify writes C text through `format/2` column arithmetic that the pin refuses,
# so the input of the generators (the `list/2` clauses) is compared with the functions.

"`name => ranges` of the `list/2` clauses of the generator `file`, module `mod`."
function _ug_lists(file::String, mod::String)::Dict{String, Vector{UnitRange{Int}}}
    goal =
        "use_module('$file', []), forall($mod:list(N, L), (format('~w', [N]), " *
        "forall(member(E, L), (E = A-B -> format(' ~d-~d', [A, B]) ; " *
        "format(' ~d-~d', [E, E]))), nl))"
    out = read(
        pipeline(`$_SWIPL -q -f none -F none -g $goal -t halt`; stdin=devnull), String
    )
    lists = Dict{String, Vector{UnitRange{Int}}}()
    for line in eachline(IOBuffer(out))
        name, rest... = split(line, ' ')
        lists[name] = [(:)(parse.(Int, split(r, '-'))...) for r in rest]
    end
    return lists
end

"The code points on which `f` and membership of `ranges` differ."
function _ug_differ(f, ranges::Vector{UnitRange{Int}})::Vector{Int}
    member = falses(0x110000)
    for r in ranges, c in r
        member[c + 1] = true
    end
    return [c for c in 0:0x10ffff if f(c) != member[c + 1]]
end

_SWIPL === nothing || @testset "turtle_chars.pl" begin
    lists = _ug_lists(_UG_TURTLE, "turtle_unicode")
    @test sort!(collect(keys(lists))) == ["pn_chars_base", "pn_chars_extra"]
    @test _ug_differ(LK.wcis_pn_chars_base, lists["pn_chars_base"]) == Int[]
    @test _ug_differ(LK.wcis_pn_chars_extra, lists["pn_chars_extra"]) == Int[]
end

_SWIPL === nothing || @testset "xml_unicode.pl" begin
    lists = _ug_lists(_UG_XML, "xml_unicode")
    names = ["basechar", "combining_char", "digit", "extender", "ideographic"]
    @test sort!(collect(keys(lists))) == names
    @test _ug_differ(LK.xml_basechar, lists["basechar"]) == Int[]
    @test _ug_differ(LK.xml_combining_char, lists["combining_char"]) == Int[]
    @test _ug_differ(LK.xml_digit, lists["digit"]) == Int[]
    @test _ug_differ(LK.xml_extender, lists["extender"]) == Int[]
    # as the compiled function of xml_unicode.c answers
    @test _ug_differ(LK.xml_ideographic, lists["ideographic"]) == [0x3007; 0x3021:0x3029]
end
