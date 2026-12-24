# ORIGINAL: S13LEAF3 — the Snowball stemmers of packages/nlp (libstemmer_c) called through the libstemmer interface.
# The words and stems are the rows t01-t17 of the package line's test_s13snowball_swipl.out, written by swipl 10.1.20 with
# packages/nlp/snowball.c and libstemmer_c built by swipl-ld. The predicate snowball/3 is not on this line yet.

using Test, LogicKernel
const LK = LogicKernel

const _SNOW_ROWS = (
    (
        "danish",
        ["hundene", "bøgerne", "undersøgelserne", "venligheden", "kærlighedens"],
        ["hund", "bøg", "undersøg", "ven", "kær"]
    ),
    (
        "dutch",
        ["lichamelijke", "opgelegde", "huizen", "boeken", "mogelijkheden"],
        ["licham", "opgelegd", "huiz", "boek", "mogelijk"]
    ),
    (
        "english",
        ["running", "generously", "flies", "communications", "nationalization"],
        ["run", "generous", "fli", "communic", "nation"]
    ),
    (
        "finnish",
        ["taloissa", "kauniimpia", "juoksemassa", "kirjoittaminen", "yhteiskunnallinen"],
        ["talo", "kauniimp", "juoksem", "kirjoittamin", "yhteiskunnallin"]
    ),
    (
        "french",
        ["continuellement", "chevaux", "mangeaient", "nationalité", "heureusement"],
        ["continuel", "cheval", "mang", "national", "heureux"]
    ),
    (
        "german",
        ["häuser", "aufeinanderfolgenden", "freundlichkeit", "gelaufen", "büchern"],
        ["haus", "aufeinanderfolg", "freundlich", "gelauf", "buch"]
    ),
    (
        "hungarian",
        ["házakban", "könyveket", "szépségesen", "barátaimmal", "gyerekek"],
        ["ház", "könyv", "szépséges", "barát", "gyerek"]
    ),
    (
        "italian",
        ["abbandonata", "velocemente", "mangiavano", "nazionalità", "ragazzi"],
        ["abbandon", "veloc", "mang", "nazional", "ragazz"]
    ),
    (
        "norwegian",
        ["havnedistriktene", "bøkene", "vennligheten", "opplysningene", "hestene"],
        ["havnedistrikt", "bøk", "venn", "opplysning", "hest"]
    ),
    (
        "porter",
        ["caresses", "ponies", "relational", "generously", "vietnamization"],
        ["caress", "poni", "relat", "gener", "vietnam"]
    ),
    (
        "portuguese",
        ["quilométricas", "rapidamente", "falaram", "nações", "felicidade"],
        ["quilométr", "rapid", "fal", "naçõ", "felic"]
    ),
    (
        "romanian",
        ["copiilor", "frumuseţe", "naţionale", "mergând", "cărţilor"],
        ["cop", "frumuseţ", "naţional", "merg", "cărţ"]
    ),
    (
        "russian",
        ["вавиловского", "бегающий", "красивейшие", "книгами", "радостность"],
        ["вавиловск", "бега", "красив", "книг", "радостн"]
    ),
    (
        "spanish",
        ["corriendo", "rápidamente", "nacionalidades", "comieron", "habitaciones"],
        ["corr", "rapid", "nacional", "com", "habit"]
    ),
    (
        "swedish",
        ["jaktkarlarne", "böckerna", "vänligheten", "husen", "hemligheternas"],
        ["jaktkarl", "böck", "vän", "hus", "hemlighet"]
    ),
    (
        "turkish",
        ["kitaplarımızdan", "evlerinde", "gözlükçülük", "arabalar", "okuyorum"],
        ["kitap", "ev", "gözlükçülük", "araba", "okuyor"]
    ),
    (
        "en",
        ["running", "houses"],
        ["run", "hous"]
    )
)

"The stem of `word` by the stemmer `s`."
function _snow_stem(s::LK.sb_stemmer, word::String)::String
    bytes = Vector{UInt8}(codeunits(word))
    r = LK.sb_stemmer_stem(s, bytes, length(bytes))
    r === nothing && return "(failed)"
    return String(r[1:LK.sb_stemmer_length(s)])
end

@testset "S13LEAF3 libstemmer: the stems of swipl 10.1.20" begin
    for (algorithm, words, stems) in _SNOW_ROWS
        @testset "$algorithm" begin
            s = LK.sb_stemmer_new(algorithm)
            @test s !== nothing
            @test [_snow_stem(s, w) for w in words] == stems
        end
    end
end

# libstemmer_utf8.c: sb_stemmer_new and sb_getenc answer NULL / ENC_UNKNOWN for what they do not know; the list of
# names is the C's algorithm_names (the row t22 of the same .out).
@testset "S13LEAF3 libstemmer: names and encodings" begin
    @test LK.sb_stemmer_new("klingon") === nothing
    @test LK.sb_stemmer_new("english", "UTF_8") !== nothing
    @test LK.sb_stemmer_new("english", "ISO_8859_1") === nothing
    @test LK.sb_getenc(nothing) == LK.SB_ENC_UTF_8
    @test collect(LK.sb_stemmer_list()) == [
        "danish", "dutch", "english", "finnish", "french", "german", "hungarian",
        "italian", "norwegian", "porter", "portuguese", "romanian", "russian", "spanish",
        "swedish", "turkish"
    ]
    s = LK.sb_stemmer_new("english")
    @test _snow_stem(s, "") == ""
    @test _snow_stem(s, "walking") == "walk"                     # one stemmer, used twice
    @test _snow_stem(s, "walks") == "walk"
    # the code "en" is english, not porter (rows t03 and t10 of the .out differ on this word)
    @test _snow_stem(LK.sb_stemmer_new("en"), "generously") == "generous"
end
