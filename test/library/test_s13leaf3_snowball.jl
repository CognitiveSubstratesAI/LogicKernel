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

_snow_env(text) =
    (
        z=LK.SN_create_env(0, 0, 0);
        LK.SN_set_current(z, ncodeunits(text), Vector{UInt8}(text));
        z
    )

# The run time of the stemmers (libstemmer_c/runtime/utilities.c), called directly: the words above do not tell these apart.
@testset "S13LEAF3 libstemmer runtime: utilities.c on hand-made texts" begin
    # SNOW-skip-cont: skip_utf8 passes the continuation bytes after a lead byte (utilities.c:35-55). "éa€" is C3 A9 61 E2 82 AC: one
    # character forward is offset 2, two are 3; the mutant stops after the lead byte (1, 2).
    p = Vector{UInt8}("éa€")
    @test LK.skip_utf8(p, 0, 0, 6, 1) == 2
    @test LK.skip_utf8(p, 0, 0, 6, 2) == 3
    # SNOW-utf8-3: a lead byte of 0xE0 or more has three bytes (utilities.c:76): U+20AC; the mutant answers (2, 130).
    @test LK.get_utf8(p, 3, 6) == (3, 0x20ac)
    # SNOW-eqs-b-lb: `z->c - z->lb < s_size` (utilities.c:200). lb = 2, c = 3: one byte lies before the cursor, "bc" is two, although
    # the two bytes before the cursor are "bc"; the mutant (`z.c < s_size`) matches them and moves the cursor below `lb`.
    z = _snow_env("abcd")
    z.c, z.lb = 3, 2
    @test LK.eq_s_b(z, 2, Vector{UInt8}("bc")) == 0
    @test z.c == 3
    # SNOW-among-func: an entry with a condition function that answers 0 is not a match (utilities.c find_among_b: `if (res) return
    # v->result`), and its `substring_i` of -1 ends the search; the mutant puts a function that answers 1 and gives the result 5.
    z = _snow_env("xa")
    z.c = 2
    v = LK.SN_among[LK.SN_among(1, Vector{UInt8}("a"), -1, 5, 1)]
    asked = Int[]
    @test LK.find_among_b((_, f) -> (push!(asked, f); 0), z, v, 1) == 0
    @test asked == [1]
    # the text is the first `l` bytes of the buffer: create_s makes one of SIZE 1 (CREATE_SIZE) and replace_s adds to it (utilities.c:12-21, :366)
    # SNOW-replace-c: a cursor at or after `c_ket` moves with the text (utilities.c:368-369): 4 + 2; the mutant leaves 4.
    z = _snow_env("abcd")
    z.c = 4
    @test LK.replace_s(z, 1, 2, 3, Vector{UInt8}("XYZ")) == (0, 2)
    @test z.p[1:(z.l)] == Vector{UInt8}("aXYZcd") && z.l == 6 && z.c == 6
    # SNOW-insert-ket: `if (bra <= z->ket) z->ket += adjustment` (utilities.c:415): ket 3 becomes 5; the mutant leaves 3.
    z = _snow_env("abcd")
    z.bra, z.ket = 2, 3
    @test LK.insert_s(z, 1, 1, 2, Vector{UInt8}("XY")) == 0
    @test z.p[1:(z.l)] == Vector{UInt8}("aXYbcd") && z.bra == 4 && z.ket == 5
end
