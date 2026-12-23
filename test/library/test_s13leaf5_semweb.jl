# ORIGINAL: S13LEAF5 — packages/semweb/murmur.c and hash.c. The hashes were printed by murmur.c at the package commit,
# compiled with gcc; the table of hash.c is compared with a Set. Term-free: bytes and words only.

using Test, LogicKernel
const LK = LogicKernel

@testset "S13LEAF5 semweb murmur.c" begin
    for (k, seeded, subj) in (
        ("", 0x6823ddff, 0x820f212b), ("a", 0xc950f677, 0xbcaf01c3),
        ("abcd", 0xd0553677, 0xe877f7c7), ("abcde", 0xab4dfd93, 0x5d376786),
        ("abcdefg", 0x699b622c, 0x82180cae), ("hello, world", 0x6719a24b, 0xd51dafb2)
    )
        b = Vector{UInt8}(k)
        @test LK.rdf_murmer_hash(b, length(b), LK.MURMUR_SEED) == seeded
        @test LK.rdf_murmer_hash(b, length(b), LK.SUBJ_MURMUR_SEED) == subj
    end
    @test LK.rdf_atom_hash(LK.word(0x123456789abcdef5), LK.MURMUR_SEED) == 0x65570cc4
end

@testset "S13LEAF5 semweb hash.c" begin
    for chains in (1, 7, 64)
        t = LK.new_ptr_hash(chains)
        seen = Set{LK.word}()
        for i in 1:500
            v = LK.word((i * 7919) % 211)
            @test LK.add_ptr_hash(t, v) == !(v in seen)
            push!(seen, v)
        end
        got = LK.word[]
        @test LK.for_ptr_hash(t, (node, out) -> (push!(out, node.value); true), got)
        @test sort(got) == sort!(collect(seen))
        n = Ref(0)
        @test !LK.for_ptr_hash(t, (node, c) -> (c[] += 1) < 3, n)
        @test n[] == 3
        LK.destroy_ptr_hash(t)
        empty!(got)
        @test LK.for_ptr_hash(t, (node, out) -> (push!(out, node.value); true), got)
        @test isempty(got)
        @test LK.add_ptr_hash(t, LK.word(1))
    end
end
