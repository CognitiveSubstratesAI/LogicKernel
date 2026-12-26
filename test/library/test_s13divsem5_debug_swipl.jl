# ORIGINAL: a differential of the debug messages of atom_map.c: atom_from_datum, atom_to_datum (level 9) and
# free_node_data with format_datum (level 2).
# test/library/test_s13divsem5_debug_swipl.jl — one program (test_s13divsem5_debug_swipl.pl) whose rows write to the
# error stream; the kernel's lines are compared with test_s13divsem5_debug_swipl.err, written by swipl 10.1.12
# (/usr/local/bin/swipl). A datum (a hexadecimal number, the atom's handle in it) is `0x?` on both sides. Equal lines
# that follow each other count as one: a skip list compares the key once for each level of its cell, and the height
# of a cell is a random number.
# NOT RUN on the kernel when written (edit-only, S13DIVSEM5): every expectation on the kernel is UNVERIFIED.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DS5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DS5_PL = joinpath(@__DIR__, "test_s13divsem5_debug_swipl.pl")
const _DS5_ERR = joinpath(@__DIR__, "test_s13divsem5_debug_swipl.err")

"An engine with the program loaded, and the buffer behind its error stream."
function _ds5_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _DS5_PL)
    @test st === :ok && ball === nothing
    err = IOBuffer()
    s = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    s isa LK.IOSTREAM && (s.encoding = LK.ENC_UTF8)
    return gd, ld, err
end

"The number of answers of the goal `user:name`."
function _ds5_answers(ld::LK.PL_local_data{T}, name::Symbol)::Int where {T}
    n = 0
    goal = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), lk_sym(T, name)])
    for _ in LK.query_answers(ld, goal)
        n += 1
    end
    return n
end

"What was written to the error stream since the last call."
function _ds5_text(ld::LK.PL_local_data, err::IOBuffer)::String
    LK.Sflush(ld.IO_streams[LK.SNO_USER_ERROR + 1]::LK.IOSTREAM)
    return String(take!(err))
end

"The lines of `text` with the datums blanked, equal neighbours once."
function _ds5_lines(text::String)::Vector{String}
    out = String[]
    for line in split(replace(text, r"0x[0-9a-f]+" => "0x?"), '\n')
        (isempty(out) || out[end] != line) && push!(out, line)
    end
    return out
end

"The pairs (atom, datum) of the messages of level 9, those of atom_to_datum and those of atom_from_datum."
function _ds5_datums(text::String)::NTuple{2, Set{Tuple{String, String}}}
    to, from = Set{Tuple{String, String}}(), Set{Tuple{String, String}}()
    for m in eachmatch(r"^Atom (\w+) --> (0x[0-9a-f]+)$"m, text)
        push!(to, (String(m[1]), String(m[2])))
    end
    for m in eachmatch(r"^(0x[0-9a-f]+) --> (\w+)$"m, text)
        push!(from, (String(m[2]), String(m[1])))
    end
    return (to, from)
end

@testset "S13DIVSEM5: the messages of the literal maps against swipl" begin
    _, ld, err = _ds5_load(_DS5)
    @test _ds5_answers(ld, :main) == 1
    text = _ds5_text(ld, err)
    oracle = read(_DS5_ERR, String)
    got, want = _ds5_lines(text), _ds5_lines(oracle)
    @test length(want) > 50
    for i in 1:max(length(got), length(want))
        g, w = get(got, i, "(none)"), get(want, i, "(none)")
        g == w || println(stderr, "  line ", i, " kernel: ", g, "\n  want: ", w)
    end
    @test got == want

    # an atom has one datum, the same in both directions
    for t in (oracle, text)
        to, from = _ds5_datums(t)
        @test to == from
        @test Set(first.(collect(to))) == Set(["key", "val", "val2"])
        @test length(to) == 3
    end
end

# Prolog cannot keep a reader on a map, so swipl is not asked: exit_scan (deferfree.h) walks the list of freed nodes
# from its head, where deferred_finalize puts the newest.
@testset "S13DIVSEM5: the last reader releases the newest node first" begin
    gd, ld, err = _ds5_load(_DS5)
    @test _ds5_answers(ld, :two_nodes) == 1
    map = gd.atom_maps[end]
    LK.am_enter_scan(map)
    @test _ds5_answers(ld, :delete_two) == 1
    @test _ds5_text(ld, err) == ""
    @test length(map.freed) == 2
    LK.am_exit_scan(ld, map)
    @test _ds5_text(ld, err) ==
          "Destroying node with key = b\nDestroying node with key = a\n"
    @test isempty(map.freed) && map.active == 0
end
