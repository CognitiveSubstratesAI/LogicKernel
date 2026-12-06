# ORIGINAL: SURGE-S21's gate — the class-A rows of pl-glob.c (src/os/pl-glob.jl: initPattern, discardPattern, utf8_peek,
# utf8_add_path, expand_str, as `compilePattern` and `expand` run them) and pl-qlf.c's get_id (src/pl-qlf.jl); upstream has no such test.
# test/files/test_glob_qlf_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. Where swipl 10.1.20 can be asked, the value is its answer (probed 2026-12-06 with the `swipl` of the pin):
#   * `wildcard_match/2,3` on 19 pattern/string pairs, among them the range tests that `utf8_peek` serves (`[b-d]`, a `-`
#     before `]`, a `-` after `[`, `[a-c-]`), a `{x,y}` alternative, a `\*` escape and the two syntax errors
#     (`Unmatched '['`, `Unmatched '{'`) — compilePattern runs initPattern, compile_pattern and discardPattern;
#   * `expand_file_name/2` on ten patterns over a fixture directory (the names `utf8_add_path` collects and `expand_str` reads
#     back, sorted as `sort_expand` does): the fixture is `a1.txt b2.txt c3.txt abc.dat .hidden Zed.txt sub/deep.txt`.
# Hand-written, because no Prolog goal reaches the function: `initPattern`/`discardPattern`/`utf8_peek`/`utf8_add_path`/
# `expand_str` called directly, and `get_id` (`'$map_id'/2` and `'$unmap_id'/1` reach it only with a state file open, which the
# kernel does not write): the values follow pl-glob.c:136-166, 503-518 and pl-qlf.c:4390-4415 at the pin 18168e62.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/os/pl-glob.jl, src/pl-qlf.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _s21_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

"Whether `f` is `name(args...)` — the functor name and the children after the head, by name or value."
function _s21_is(f, name::Symbol, args...)
    f === nothing && return false
    lk_name(child(f, 1)) == name || return false
    for (i, a) in enumerate(args)
        c = child(f, i + 1)
        if a isa Symbol
            lk_name(c) == a || return false
        else
            lk_value(c) == a || return false
        end
    end
    return true
end

"Compile `p` with `compilePattern` and match `s` against it, as wildcard_match/2,3 does; `nothing` after a syntax error."
function _s21_match(ld, p::String, s::String; icase::Bool=false)
    mflags = icase ? Int(LK.M_IGNCASE) : 0
    cp = LK.compilePattern(ld, LK._glob_codes(p), mflags)
    cp === nothing && return nothing
    return LK.matchPattern(LK._glob_codes(s), cp, mflags)
end

@testset "SURGE-S21 pl-glob.c: initPattern, discardPattern" begin
    # hand-written (a buffer function): both leave the compiled pattern empty and return the same vector
    v = Int[1, 2, 3]
    @test LK.initPattern(v) === v
    @test isempty(v)
    v = [LK.GLOB_ANY, LK.GLOB_EXIT]
    @test LK.discardPattern(v) === v
    @test isempty(v)
    @test LK.discardPattern(Int[]) == Int[]
end

@testset "SURGE-S21 pl-glob.c: utf8_peek" begin
    # hand-written: the code point `n` places on from the next one, 0 beyond the end (the NUL of the C string)
    p = LK._glob_codes("a-é]")
    @test LK.utf8_peek(p, 1, 0) == Int('a')
    @test LK.utf8_peek(p, 1, 1) == Int('-')
    @test LK.utf8_peek(p, 1, 2) == Int('é')
    @test LK.utf8_peek(p, 2, 2) == Int(']')
    @test LK.utf8_peek(p, 4, 1) == 0
    @test LK.utf8_peek(p, 5, 0) == 0
    @test LK.utf8_peek(Int[], 1, 0) == 0
end

# the swipl answers of wildcard_match/2: (pattern, string, answer)
const _S21_WM = [
    ("a[b-d]e", "abe", true), ("a[b-d]e", "ade", true), ("a[b-d]e", "aee", false),
    ("a[b-]e", "a-e", true), ("a[b-]e", "abe", true), ("a[b-]e", "ace", false),
    ("a[-b]e", "a-e", true), ("a[a-c-]e", "a-e", true),
    ("{x,y}z", "xz", true), ("{x,y}z", "yz", true), ("{x,y}z", "zz", false),
    ("*.pl", "foo.pl", true), ("*.pl", "foo.plx", false), ("?b", "ab", true),
    ("a\\*", "a*", true), ("a\\*", "aa", false)
]
# wildcard_match/3 with case_sensitive(false): swipl's answers
const _S21_WMI = [("ABC", "abc", true), ("a[B-D]e", "ace", false), ("a[B-D]e", "aee", false)]

@testset "SURGE-S21 pl-glob.c: compilePattern (initPattern, utf8_peek) == wildcard_match/2,3" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    for (p, s, want) in _S21_WM
        @test (p, s, _s21_match(ld, p, s)) == (p, s, want)
    end
    for (p, s, want) in _S21_WMI
        @test (p, s, _s21_match(ld, p, s; icase=true)) == (p, s, want)
    end
    # a syntax error: compilePattern discards the pattern and returns nothing, the error pending (swipl: syntax_error('Unmatched \'[\''))
    @test _s21_match(ld, "[abc", "a") === nothing
    @test _s21_is(_s21_formal(ld), :syntax_error, Symbol("Unmatched '['"))
    @test _s21_match(ld, "{a,b", "a") === nothing
    @test _s21_is(_s21_formal(ld), :syntax_error, Symbol("Unmatched '{'"))
    @test ld.exception_term == 0
    # not vacuous: the table has both answers
    @test count(r -> r[3], _S21_WM) >= 8 && count(r -> !r[3], _S21_WM) >= 4
end

# swipl 10.1.20's expand_file_name/2 over the fixture, relative to its directory (sorted)
const _S21_EXPAND = [
    ("*.txt", ["Zed.txt", "a1.txt", "b2.txt", "c3.txt"]),
    ("[a-c]*", ["a1.txt", "abc.dat", "b2.txt", "c3.txt"]),
    ("{a1,b2}.txt", ["a1.txt", "b2.txt"]),
    ("[a-]*", ["a1.txt", "abc.dat"]),
    (".*", [".", "..", ".hidden"]),
    ("*", ["Zed.txt", "a1.txt", "abc.dat", "b2.txt", "c3.txt", "sub"]),
    ("sub/*", ["sub/deep.txt"]),
    ("?1.txt", ["a1.txt"]),
    ("[a-c]1.*", ["a1.txt"]),
    ("[!a]*", ["a1.txt", "abc.dat"])
]

@testset "SURGE-S21 pl-glob.c: expand (utf8_add_path, expand_str, utf8_peek) == expand_file_name/2" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    mktempdir() do d
        for f in ("a1.txt", "b2.txt", "c3.txt", "abc.dat", ".hidden", "Zed.txt")
            write(joinpath(d, f), "")
        end
        mkdir(joinpath(d, "sub"))
        write(joinpath(d, "sub", "deep.txt"), "")
        pre = d * "/"
        for (pat, want) in _S21_EXPAND
            found = LK.expand(ld, pre * pat)
            @test found !== nothing
            found === nothing && continue
            got = [startswith(e, pre) ? e[(length(pre) + 1):end] : e for e in LK.sort_expand(ld, found)]
            @test (pat, got) == (pat, want)
        end
        # a pattern that matches nothing: the empty list, not a failure
        @test LK.expand(ld, pre * "no_such_*") == String[]
        # a syntax error in the pattern: nothing, the error pending
        @test LK.expand(ld, pre * "[ab") === nothing
        @test _s21_is(_s21_formal(ld), :syntax_error, Symbol("Unmatched '['"))
    end
end

@testset "SURGE-S21 pl-glob.c: utf8_add_path, expand_str" begin
    # hand-written (pl-glob.c:503-518): the name is added at the end, `end` is the new count, `at` reads it back (0-based)
    files = String[]
    @test LK.utf8_add_path(files, "") == 1
    @test LK.utf8_add_path(files, "dir/a") == 2
    @test LK.utf8_add_path(files, "dir/é") == 3
    @test files == ["", "dir/a", "dir/é"]
    @test LK.expand_str(files, 0) == ""
    @test LK.expand_str(files, 1) == "dir/a"
    @test LK.expand_str(files, 2) == "dir/é"
end

"A database holding `p(1)`, and `vs` put into term references; `(db, t)` — the value `i` is term reference `t + i - 1`."
function _s21_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[(_rf("p", _rg(Int64(1))), nothing)])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db, t
end

@testset "SURGE-S21 pl-qlf.c: get_id" begin
    vals = _R[
        _rs("foo"),                                  # 0: an atom
        _rf("f", _rs("x"), _rs("y")),                # 1: a compound
        _rg(Int64(42)),                              # 2: neither
        _rv(7),                                      # 3: an unbound variable
        _rf(":", _rs("user"), _rf("p", _rg(Int64(1)))),     # 4: M:Head of a predicate that exists
        _rf(":", _rs("user"), _rf("zzz", _rg(Int64(1))))    # 5: M:Head of one that does not
    ]
    db, t = _s21_engine(vals)
    gd, ld = db.gd, db.ld
    # an atom is its own id
    a = LK.get_id(gd, ld, t)
    @test a !== nothing && lk_name(a) == :foo
    # a compound's id is its functor, (name, arity)
    f = LK.get_id(gd, ld, t + 1)
    @test f isa Tuple && lk_name(f[1]) == :f && f[2] == 2
    # a term that is neither: nothing, type_error(identifier, T)
    @test LK.get_id(gd, ld, t + 2) === nothing
    @test _s21_is(_s21_formal(ld), :type_error, :identifier, 42)
    @test LK.get_id(gd, ld, t + 3) === nothing
    @test _s21_is(_s21_formal(ld), :type_error, :identifier)
    # M:Head of an existing predicate: the id is the functor of `:`/2
    m = LK.get_id(gd, ld, t + 4)
    @test m isa Tuple && lk_name(m[1]) == Symbol(":") && m[2] == 2
    @test ld.exception_term == 0
    # M:Head of a predicate that does not exist in M: nothing, existence_error(procedure, _)
    @test LK.get_id(gd, ld, t + 5) === nothing
    @test _s21_is(_s21_formal(ld), :existence_error, :procedure)
end
