# ORIGINAL: white-box rows of TRIEBUF1: `move_buffer!` and `grow_codes!` of src/pl-trie.jl against the C of pl-trie.c at the pin 18168e62 (:4049, :4518).
# allow-new-artifact: TRIEBUF1, the rows of the two helper ports; nothing of swipl can be queried for them (a C buffer move, an allocation size)
# test/core_lang/test_trie_buffer_helpers.jl — every expected value is worked out from the C text, the row names the line:
#   * grow_codes (:4518): `sz = cmax; if sz < 512 then sz = 512; while ctop + minfree > sz do sz *= 2; cmax = sz` (bytes; `ctop` is the bytes used);
#   * addCode (:4489): `if ctop + sizeof(type) > cmax then grow_codes(state, sizeof(type))`, then the store, `ctop += sizeof(type)`; a code is 8 bytes;
#   * move_buffer (:4049): the contents of `from` are in `to`, in order, `from` is not consumed in the copy case.
# Kill rows are @test INSIDE a @testset (a failing top-level @test gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TB = lk_term_type(Union{Int64, Float64, String, BigInt})

"A compile state of a fresh trie of `T`."
_tb_state(::Type{T}) where {T} = LK.init_trie_compile_state(LK.trie_create(T))

function _tb_grow_rows(::Type{T}) where {T}
    st = _tb_state(T)
    @test st.cmax == 0 && isempty(st.codes)
    # :4522-4524: from 0 the first size is 512 bytes
    LK.grow_codes!(st, 8)
    @test st.cmax == 512
    # :4525-4526: doubling while ctop + minfree > sz: 512 + 1 bytes needs 1024, 513 + 512 needs 2048
    st.cmax = 512
    LK.grow_codes!(st, 513)
    @test st.cmax == 1024
    LK.grow_codes!(st, 1025)
    @test st.cmax == 2048
    # exactly full is enough: ctop + minfree == sz does not double (the test is `>`)
    st.cmax = 512
    LK.grow_codes!(st, 512)
    @test st.cmax == 512
    # a request that needs several doublings in one call: 5000 from 512 -> 1024, 2048, 4096, 8192
    st.cmax = 0
    LK.grow_codes!(st, 5000)
    @test st.cmax == 8192
    # nothing to do when the request fits: the size stays
    LK.grow_codes!(st, 1)
    @test st.cmax == 8192
    # the 512 floor only applies below 512 (cmax 100 -> 512, not 200), above it the size is kept as it is (600 stays 600)
    st.cmax = 100
    LK.grow_codes!(st, 1)
    @test st.cmax == 512
    st.cmax = 600
    LK.grow_codes!(st, 1)
    @test st.cmax == 600
    LK.grow_codes!(st, 700)
    @test st.cmax == 1200                                       # 600 -> 1200 (700 <= 1200)
    # `ctop` counts: three codes are 24 bytes, 24 + 500 = 524 > 512 needs 1024
    st.cmax = 512
    append!(st.codes, LK.code[1, 2, 3])
    LK.grow_codes!(st, 500)
    @test st.cmax == 1024
    LK.grow_codes!(st, 488)                                     # 24 + 488 == 512 <= 1024: the size stays
    @test st.cmax == 1024
    return nothing
end

function _tb_add_rows(::Type{T}) where {T}
    st = _tb_state(T)
    # :4489-4497: the first code allocates the 512 bytes; 64 codes fill them, the 65th doubles to 1024, the 129th to 2048
    for i in 1:64
        LK.add_vmi!(st, LK.code(i))
        @test st.cmax == 512
    end
    LK.add_vmi!(st, LK.code(65))
    @test st.cmax == 1024 && length(st.codes) == 65
    for i in 66:128
        LK.add_vmi!(st, LK.code(i))
    end
    @test st.cmax == 1024 && length(st.codes) == 128
    LK.add_vmi!(st, LK.code(129))
    @test st.cmax == 2048
    # the codes are what was added, in order, through every growth
    @test st.codes == LK.code.(1:129)
    # the two-code emitter goes through the same check: 35 pairs are 70 codes = 560 bytes
    st2 = _tb_state(T)
    for i in 1:35
        LK.add_vmi_d!(st2, LK.code(2i - 1), LK.code(2i))
    end
    @test st2.cmax == 1024 && st2.codes == LK.code.(1:70)
    # the else forms: the else slot, the operand and the chain; 21 x (instruction, slot, operand) = 63 codes fit 512 bytes, one more doubles
    st3 = _tb_state(T)
    for i in 1:21
        LK.add_vmi_else_d!(st3, LK.code(100 + i), LK.code(200 + i))
    end
    @test length(st3.codes) == 63 && st3.cmax == 512
    @test st3.else_loc == 61                                    # the last slot: instruction 3*20 (0-based), its slot at 3*20 + 1
    @test st3.codes[5] == LK.code(1)                            # the second slot holds the first one's index (the chain)
    LK.add_vmi_else_i!(st3, LK.code(7), LK.code(7), LK.word(9)) # 3 more codes: 66 codes = 528 bytes
    @test length(st3.codes) == 66 && st3.cmax == 1024
    LK.fixup_else!(st3)
    LK.fixup_else!(st3)
    @test st3.codes[2] == LK.code(0)                            # the first slot kept the chain's end (else_loc 0)
    # start_trie_code and clean_trie_compile_state forget the allocation: the next code allocates 512 again
    @test LK.start_trie_code(_tb_start(st3)) === true
    @test st3.cmax == 0
    LK.add_vmi!(st3, LK.code(1))
    @test st3.cmax == 512
    LK.clean_trie_compile_state(st3)
    @test st3.cmax == 0 && isempty(st3.codes)
    return nothing
end

"`st` with no else pending (start_trie_code asserts it)."
function _tb_start(st)
    st.else_loc = 0
    return st
end

function _tb_move_rows(::Type{T}) where {T}
    # :4049-4057: the contents of `from` are in `to`, in order, whatever `to` held; `from` is not consumed
    from = Int[3, 1, 4, 1, 5]
    to = Int[9, 9, 9, 9, 9, 9, 9, 9]
    LK.move_buffer!(to, from)
    @test to == [3, 1, 4, 1, 5] && from == [3, 1, 4, 1, 5] && to !== from
    # an empty buffer moves to an empty one
    to2 = Int[1, 2]
    LK.move_buffer!(to2, Int[])
    @test isempty(to2)
    # into an empty buffer, a large one: 1000 elements, the order kept
    big = collect(1:1000)
    to3 = Int[]
    LK.move_buffer!(to3, big)
    @test to3 == 1:1000 && length(to3) == 1000 && length(big) == 1000
    # `to` is its own storage afterwards: growing `to` does not grow `from`
    push!(to3, 1001)
    @test length(big) == 1000
    # a buffer moved onto itself keeps its contents
    same = Int[7, 8]
    LK.move_buffer!(same, same)
    @test same == [7, 8]
    # the three buffers of a trie_gen_state (trie_gen_raw :4161-4163): choices, branches, frames, as the C moves them
    st = LK.trie_gen_state{T}()
    for k in 1:5
        push!(st.choices, LK.trie_choice(LK.word(k), k, LK.CH_ONE, 0))
    end
    push!(st.branches, LK.trie_branch())
    nst = LK.trie_gen_state{T}()
    LK.move_buffer!(nst.choices, st.choices)
    LK.move_buffer!(nst.branches, st.branches)
    LK.move_buffer!(nst.frames, st.frames)
    @test [c.child for c in nst.choices] == 1:5 &&
        [c.key for c in nst.choices] == LK.word.(1:5)
    @test length(nst.branches) == 1 && isempty(nst.frames)
    return nothing
end

@testset "grow_codes .. the allocation size rule (pl-trie.c :4518)" begin
    _tb_grow_rows(_TB)
end

@testset "addCode through the emitters: the codes through every growth, start_trie_code / clean_trie_compile_state" begin
    _tb_add_rows(_TB)
end

@testset "move_buffer .. contents moved in order (pl-trie.c :4049)" begin
    _tb_move_rows(_TB)
end
