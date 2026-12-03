# ORIGINAL: SETRANDOM-PROBE-1 (audit D-1221 (1)(2)) — probes of SETRANDOM-R10, -RA3, -R7, -R29 on src/pl-arith.jl; no swipl-devel counterpart.
# Run in the warm daemon:  LOGICKERNEL_WARM_SECOND=1 tools/warm.sh send evidence/SETRANDOM/probe_setrandom.jl   (or the default slot).
# METHOD: the ORIGINAL and each MUTANT are the SOURCE TEXT of src/pl-arith.jl (fn_text: from `function NAME(` to the next line `end`);
# the mutant is the text with the battery's own old -> new (tools/mutants/SETRANDOM.py; the string must occur EXACTLY ONCE in the text and
# in the file); each text is include_string'd into the LogicKernel module under ANOTHER name (src/ is never edited, no method is overwritten).
# A caller that must reach a mutated callee is a second text copy with ONE more substitution (named in the comment at its definition).
# CONTROLS: a mutation the battery KILLS (AR1-R8 / R9 here) must DIFFER through the same path; the identity re-definition must NOT.
using LogicKernel, Random
const LK = LogicKernel
const REPO = "/home/shivaji1012/code/lk-evshard"
isdefined(Main, :LKAltTerm) || Base.include(Main, joinpath(REPO, "test", "core_lang", "alt_term.jl"))
const TYPES = [
    "reference" => LK.Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}},
    "alt" => Main.LKAltTerm.AltTerm{false},
    "alt_interned" => Main.LKAltTerm.AltTerm{true},
]
const FILE = "src/pl-arith.jl"
const FAILS = Ref(0)
say(row, s) = println("SETRANDOM-PROBE $row: $s")
function check(row, ok::Bool, s)
    ok || (FAILS[] += 1)
    say(row, (ok ? "OK    " : "FAIL  ") * s)
end

function fn_text(name::String)::String
    lines = readlines(joinpath(REPO, FILE))
    i = findfirst(l -> startswith(l, "function $name("), lines)
    i === nothing && error("no function $name")
    j = findnext(==("end"), lines, i)
    return join(lines[i:j], "\n") * "\n"
end
function mut(text, old, new; infile = true)
    count(old, text) == 1 || error("old occurs $(count(old, text)) times in the text: $old")
    infile && count(old, read(joinpath(REPO, FILE), String)) != 1 && error("old not exactly once in the file: $old")
    return replace(text, old => new; count = 1)
end
function defren(text, name, newname)
    t = replace(text, "function $name(" => "function $newname("; count = 1)
    t == text && error("no function $name( in text")
    Base.include_string(LK, t, "SETRANDOM:$newname")
    return nothing
end
F(sym::Symbol) = Base.invokelatest(getfield, LK, sym)

# ---- the texts ---------------------------------------------------------------------------------------------
const MANGLE = fn_text("_mt_mangle_seed")
const RANDSEED = fn_text("_mt_randseed!")
const INIT = fn_text("init_random")
const SFD = fn_text("seed_from_dev")
const OLD_R10 = "r = _mt_reduce(r * b)"
const NEW_R10 = "r = r * b"
# R10 and its controls: the mangle copy, and a randseed copy whose ONE substitution is the call `_mt_mangle_seed(seed1)` -> `<name>(seed1)`
const HITS = Int[]      # bit length of the product r*b at each execution of the mutated line (instrumented copy, same text otherwise)
const NSTEP = Ref(0)
hit_prod(x) = (NSTEP[] += 1; push!(HITS, ndigits(x; base = 2)); x)
defren(MANGLE, "_mt_mangle_seed", "_mt_mangle_ID")
defren(mut(MANGLE, OLD_R10, NEW_R10), "_mt_mangle_seed", "_mt_mangle_R10")
defren(mut(MANGLE, "e = UInt64(0x40118124)", "e = UInt64(0x40118125)"), "_mt_mangle_seed", "_mt_mangle_R9")   # CONTROL (battery kills R9)
defren(mut(MANGLE, OLD_R10, "r = Main.hit_prod(r * b); r = _mt_reduce(r)"), "_mt_mangle_seed", "_mt_mangle_HIT")   # reach / size, same value as the original
for nm in ("ID", "R10", "R9", "HIT")
    defren(mut(RANDSEED, "_mt_mangle_seed(seed1)", "_mt_mangle_$nm(seed1)"), "_mt_randseed!", "_mt_randseed_$(nm)!")
end
# R7 and its control R8
defren(mut(RANDSEED, "seed1 -= BigInt(1) << 19936", "seed1 -= BigInt(0)"), "_mt_randseed!", "_mt_randseed_R7!")
defren(mut(RANDSEED, "mt[1] = 0x80000000", "mt[1] = UInt32(0)"), "_mt_randseed!", "_mt_randseed_R8!")        # CONTROL (battery kills R8)

# ---- the seeds -----------------------------------------------------------------------------------------------
const P = big(2)^19937 - 20023             # mangle's modulus; the seed modulus is P - 4
const MODSEED = big(2)^19937 - 20027
seeds_named = Pair{String, BigInt}[]
for (nm, s) in ("0" => 0, "1" => 1, "2" => 2, "3" => 3, "12345" => 12345, "-1" => -1, "-3" => -3, "2^31" => big(2)^31,
        "2^32-1" => big(2)^32 - 1, "2^32" => big(2)^32, "2^63-1" => big(2)^63 - 1, "2^64-1" => big(2)^64 - 1, "2^64" => big(2)^64,
        "2^64+1" => big(2)^64 + 1, "-(2^64+1)" => -(big(2)^64 + 1), "12345678901234567890123" => big"12345678901234567890123",
        "2^100" => big(2)^100, "10^30" => big(10)^30, "10^100" => big(10)^100,
        "M-2" => MODSEED - 2, "M-1" => MODSEED - 1, "M" => MODSEED, "M+1" => MODSEED + 1, "2M+5" => 2 * MODSEED + 5,
        "2^19936-1" => big(2)^19936 - 1, "2^19936" => big(2)^19936, "2^19936+1" => big(2)^19936 + 1,
        "2^19937-1" => big(2)^19937 - 1, "2^19937" => big(2)^19937, "2^19937+1" => big(2)^19937 + 1, "-(2^20000)" => -(big(2)^20000))
    push!(seeds_named, nm => big(s))
end
const STREAM_ROW_SEEDS = BigInt[0, 1, 2, 12345, -1, -3, big(2)^32, big(2)^63 - 1, big(2)^64, -(big(2)^64 + 1),
    big"12345678901234567890123", big(10)^100, big(2)^19937, MODSEED, -(big(2)^20000), 7, 1000, 3]    # the seeds of test_arith_random_swipl.pl
rng = Random.MersenneTwister(20261203)
for k in 1:60
    push!(seeds_named, "rand$k" => rand(rng, big(0):(big(2)^rand(rng, 8:19990))))
end

# special inputs for R10 (the only place the representative of a class mod P can differ, see probe_report.md): b with b^e a SMALL class.
const E = big(0x40118124)
function special_seeds()
    out = Pair{String, BigInt}[]
    g = gcd(E, P - 1)
    say("R10", "gcd(e, P-1) = $g, P mod 4 = $(P % 4)")
    for base in 2:12
        x = powermod(big(base), (P - 1) ÷ g, P)          # an element of order dividing g, so x^e = 1 (mod P)
        (x >= 2 && x <= P - 3 && powermod(x, E, P) == 1) && push!(out, "ord|g,base$base" => x - 2)
        y = powermod(big(base), (P - 1) >> 2, P)         # a candidate sqrt(-1)
        if powermod(y, 2, P) == P - 1
            for (tag, z) in (("i" => y), ("-i" => P - y))
                (z >= 2 && z <= P - 3) && push!(out, "sqrt(-1)=$tag,base$base" => z - 2)
            end
        end
    end
    return out
end

draws(mt::Vector{UInt32}) = (m = copy(mt); [LK._mt_getnext!(m) for _ in 1:1000])
function run_seed(f, s::BigInt)
    mt = UInt32[]
    Base.invokelatest(f, mt, s)
    return (copy(mt), draws(mt))
end
"draws of random(10**30) through the real _mpz_urandomm on a ld of type T"
function big_draws(T, mt)
    ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
    ld.random_state = copy(mt)
    return [LK._mpz_urandomm(ld, big(10)^30) for _ in 1:30]
end

function compare(row, forig, fmut, seeds; ctrl = false)
    nd_state = 0; nd_draw = 0; first = ""
    for (nm, s) in seeds
        a = run_seed(forig, s); m = run_seed(fmut, s)
        (length(a[1]) == 625 && length(a[2]) == 1000 && length(m[1]) == 625 && length(m[2]) == 1000) || error("empty side")
        a[1] != m[1] && (nd_state += 1; isempty(first) && (first = nm))
        a[2] != m[2] && (nd_draw += 1)
    end
    return (length(seeds), nd_state, nd_draw, first)
end

for (tname, T) in TYPES
    say("ALL", "=== term type $tname ===")
    # ---- identity + controls (the mechanism) ----
    n, ds, dd, f1 = compare("ID", LK._mt_randseed!, LK._mt_randseed_ID!, seeds_named)
    check("ID[$tname]", ds == 0 && dd == 0, "identity: the original text defined again agrees with the real _mt_randseed! on $n seeds (state diffs $ds, draw diffs $dd)")
    n, ds, dd, f1 = compare("R8", LK._mt_randseed!, LK._mt_randseed_R8!, seeds_named)
    check("CTRL-R8[$tname]", ds > 0 && dd > 0, "control AR1-R8 differs through the same path: $ds of $n seeds change the state, $dd change the first 1000 draws (first: $f1)")
    n, ds, dd, f1 = compare("R9", LK._mt_randseed!, LK._mt_randseed_R9!, seeds_named)
    check("CTRL-R9[$tname]", ds == n && dd == n, "control AR1-R9 (exponent) differs on $ds of $n seeds, draws on $dd")
    # ---- R7 ----
    n, ds, dd, f1 = compare("R7", LK._mt_randseed!, LK._mt_randseed_R7!, seeds_named)
    check("R7[$tname]", ds == 0 && dd == 0, "mutant vs original on $n seeds: state vectors differing $ds, first-1000-draw vectors differing $dd")
    # R7 both classes: how many seeds have the mangled bit 19936 set / clear
    nset = count(p -> ((LK._mt_mangle_seed(mod(p.second, MODSEED) + 2) >> 19936) & 1) != 0, seeds_named)
    check("R7[$tname]", 0 < nset < length(seeds_named), "mangled value has bit 19936 set for $nset and clear for $(length(seeds_named) - nset) of $(length(seeds_named)) seeds (both sides non-empty)")
    # ---- R10 ----
    sp = special_seeds()
    check("R10[$tname]", !isempty(sp), "special seeds (b^e a small class) constructed: $(length(sp)): $(first.(sp))")
    allseeds = vcat(seeds_named, sp)
    n, ds, dd, f1 = compare("R10", LK._mt_randseed!, LK._mt_randseed_R10!, seeds_named)
    say("R10[$tname]", "mutant vs original on the $n generic seeds (the stream-row seeds, boundary seeds, 60 random sizes): state diffs $ds, draw diffs $dd")
    n, ds, dd, f1 = compare("R10", LK._mt_randseed!, LK._mt_randseed_R10!, sp)
    say("R10[$tname]", "mutant vs original on the $n SPECIAL seeds: state diffs $ds, draw diffs $dd (first: $f1)")
    n, ds, dd, f1 = compare("R10", LK._mt_randseed!, LK._mt_randseed_R10!, [string(s) => s for s in STREAM_ROW_SEEDS])
    say("R10[$tname]", "mutant vs original on the $n stream-row seeds: state diffs $ds, draw diffs $dd")
    # reach: executions of the mutated line, product sizes
    empty!(HITS); NSTEP[] = 0
    for (nm, s) in seeds_named
        Base.invokelatest(LK._mt_randseed_HIT!, UInt32[], s)
    end
    say("R10[$tname]", "reach: $(NSTEP[]) executions of the mutated line for $(length(seeds_named)) seeds = $(NSTEP[] / length(seeds_named)) per seeded stream; unreduced product bit length min/max = $(extrema(HITS)); products above 19937 bits: $(count(>(19937), HITS)) of $(length(HITS)); above 2*19937-20 bits: $(count(>(2 * 19937 - 20), HITS))")
    # the mangled value itself (the mutated function's result), original vs mutant, as a pure integer comparison on b
    nb = 0; nbd = 0
    for (nm, s) in vcat(seeds_named, sp)
        b = mod(s, MODSEED) + 2
        nb += 1
        LK._mt_mangle_seed(b) != F(:_mt_mangle_R10)(b) && (nbd += 1)
    end
    say("R10[$tname]", "mangle_seed output (the integer) differs for $nbd of $nb b values")
    if !isempty(sp)
        for (nm, s) in sp[1:min(end, 4)]
            b = mod(s, MODSEED) + 2
            o = LK._mt_mangle_seed(b); m = F(:_mt_mangle_R10)(b)
            say("R10[$tname]", "special $nm: original mangle = $(o < 2^64 ? o : "bits=$(ndigits(o; base=2))") ; mutant = $(m < 2^64 ? m : "bits=$(ndigits(m; base=2))"); mutant - original = $(m - o == P ? "P" : string(m - o))")
        end
    end
    # big draws (random(10**30) shape) on a few seeds, original vs mutant, through the ld of the type
    nbig = 0; nbigd = 0
    for s in (big(1), big(0), big(10)^100, MODSEED, big(2)^100)
        mta = run_seed(LK._mt_randseed!, s)[1]; mtm = run_seed(LK._mt_randseed_R10!, s)[1]
        nbig += 1
        big_draws(T, mta) != big_draws(T, mtm) && (nbigd += 1)
    end
    check("R10[$tname]", nbigd == 0, "random(10**30)-shape draws (30 each) on $nbig seeds through ld{$tname}: $nbigd differ")
    n, ds, dd, f1 = compare("R10", LK._mt_randseed!, LK._mt_randseed_R9!, seeds_named)   # control already above; kept for the size line
end


# ---- R10 reading check: the output of _mt_reduce, when it takes at least one step, lies in [20023, 2^19937): a complete residue system mod P ----
let rr = Random.MersenneTwister(7), xs = BigInt[]
    append!(xs, [big(2)^19937 + k for k in 0:60]); append!(xs, [P * k + c for k in 1:5 for c in (0, 1, 2, 20022)]); append!(xs, [big(2)^k - 1 for k in (19937, 19938, 39874, 79748)])
    for _ in 1:300; push!(xs, rand(rr, big(2)^19937:big(2)^rand(rr, 19938:79748))); end
    steps = filter(x -> x >= big(2)^19937, xs)
    lo = minimum(LK._mt_reduce(x) for x in steps)
    check("R10", all(x -> (y = LK._mt_reduce(x); y >= 20023 && y < big(2)^19937 && mod(y - x, P) == 0), steps), "_mt_reduce on $(length(steps)) inputs >= 2^19937 (edge cases and random up to 79748 bits): every output in [20023, 2^19937) and congruent mod P; smallest output $lo")
    check("R10", big(2)^19937 - 20023 == P, "the interval [20023, 2^19937) holds exactly P integers: one representative per class")
end

# ---- RA3 ---------------------------------------------------------------------------------------------------
const SEEDNOW = Ref(big(0))
hook_seed(ld) = _mt_seed_now(ld)
_mt_seed_now(ld) = LK._mt_randseed!(ld.random_state, SEEDNOW[])
for (nm, sub) in ("A" => "Main.hook_seed(ld)", "DEV" => "seed_from_dev(ld, \"/dev/zero\")", "NONE" => "nothing", "THROW" => "error(\"injected\")")
    defren(mut(INIT, "seed_random(ld)", sub; infile = false), "init_random", "init_orig_$nm")
    defren(mut(mut(INIT, "_mt_randseed!(ld.random_state, BigInt(5489))", "_mt_randseed!(ld.random_state, BigInt(5490))"), "seed_random(ld)", sub; infile = false), "init_random", "init_mut_$nm")
end
for (tname, T) in TYPES
    gd = LK.PL_global_data{T}()
    newld() = LK.PL_local_data{T}(gd)
    nd = 0; n = 0
    for (nm, s) in seeds_named
        SEEDNOW[] = s
        lo = newld(); lm = newld()
        Base.invokelatest(F(:init_orig_A), lo); Base.invokelatest(F(:init_mut_A), lm)
        length(lo.random_state) == 625 && length(lm.random_state) == 625 || error("empty")
        n += 1
        (lo.random_state != lm.random_state || draws(lo.random_state) != draws(lm.random_state)) && (nd += 1)
    end
    check("RA3[$tname]", nd == 0, "init_random original vs mutant (seed_random replaced by a seed-S reseed, the ONE substitution), $n seeds, state + first 1000 draws: $nd differ")
    lo = newld(); lm = newld()
    Base.invokelatest(F(:init_orig_DEV), lo); Base.invokelatest(F(:init_mut_DEV), lm)
    check("RA3[$tname]", lo.random_state == lm.random_state && length(lo.random_state) == 625 && any(!iszero, lo.random_state), "init_random with the REAL seed_from_dev on /dev/zero (fixed 128 bytes): states equal, 625 words, non-zero")
    lo = newld(); lm = newld()
    Base.invokelatest(F(:init_orig_NONE), lo); Base.invokelatest(F(:init_mut_NONE), lm)
    check("CTRL-RA3[$tname]", lo.random_state != lm.random_state && length(lo.random_state) == 625, "control: with NO reseed after (seed_random removed) the 5489 and 5490 states differ ($(count(lo.random_state .!= lm.random_state)) of 625 words): the probe sees the mutated constant")
    lo = newld(); lm = newld()
    r1 = try Base.invokelatest(F(:init_orig_THROW), lo); "returned" catch e; "threw" end
    r2 = try Base.invokelatest(F(:init_mut_THROW), lm); "returned" catch e; "threw" end
    say("RA3[$tname]", "EXCEPTIONAL path (seed_random throws after the 5489 seeding): orig $r1, mutant $r2; state left non-empty: $(length(lo.random_state)) words; the states differ: $(lo.random_state != lm.random_state); a later init_random call sees isempty=false and does not reseed")
    # the real init_random x3: unseeded state, nondeterministic
    states = [(l = newld(); LK.init_random(l); copy(l.random_state)) for _ in 1:3]
    say("RA3[$tname]", "real init_random x3: sizes $(length.(states)), pairwise different: $(states[1] != states[2] && states[2] != states[3]), equal to the 5489 state: $(any(s -> s == run_seed(LK._mt_randseed!, big(5489))[1], states))")
end

# ---- R29 ---------------------------------------------------------------------------------------------------
const RD = Int[]; const RDFORCE = Ref{Union{Nothing, Int}}(nothing)
rd_hook(rd) = (push!(RD, rd); RDFORCE[] === nothing ? rd : RDFORCE[])
const OLD_R29 = "rd = readbytes!(io, buf, 128)"
defren(mut(SFD, OLD_R29, "rd = Main.rd_hook(readbytes!(io, buf, 128))"), "seed_from_dev", "sfd_orig")
defren(mut(mut(SFD, OLD_R29, "rd = Main.rd_hook(readbytes!(io, buf, 128))"), "if rd >= 16", "if rd >= 17"), "seed_from_dev", "sfd_mut")
for (tname, T) in TYPES
    gd = LK.PL_global_data{T}()
    newld() = LK.PL_local_data{T}(gd)
    empty!(RD)
    res = Tuple[]
    for (dev, k) in (("/dev/zero", 1), ("/dev/urandom", 100), ("/dev/random", 3), ("/dev/null", 1), ("/dev/does-not-exist", 1))
        for _ in 1:k
            lo = newld(); lm = newld()
            a = Base.invokelatest(F(:sfd_orig), lo, dev); m = Base.invokelatest(F(:sfd_mut), lm, dev)
            push!(res, (dev, a, m, dev == "/dev/zero" ? lo.random_state == lm.random_state : true))
        end
    end
    check("R29[$tname]", all(r -> r[2] == r[3] && r[4], res), "results equal on $(length(res)) calls (devices zero 1, urandom 100, random 3, null 1, missing 1); recorded rd values: $(sort(unique(RD)))")
    check("R29[$tname]", count(r -> r[2], res) >= 100 && count(r -> !r[2], res) >= 2, "non-empty both sides: $(count(r -> r[2], res)) true (128 bytes), $(count(r -> !r[2], res)) false (null, missing)")
    forced = Dict{Int, Tuple{Bool, Bool}}()
    for rd in (15, 16, 17, 128)
        RDFORCE[] = rd
        forced[rd] = (Base.invokelatest(F(:sfd_orig), newld(), "/dev/zero"), Base.invokelatest(F(:sfd_mut), newld(), "/dev/zero"))
    end
    RDFORCE[] = nothing
    check("CTRL-R29[$tname]", forced[16] == (true, false) && forced[15] == (false, false) && forced[17] == (true, true), "control, rd forced: $forced (the two differ at rd == 16 only)")
end
# the 16-byte device: a pseudo-terminal slave (run 2: the master is closed BEFORE the slave is opened, open(2) fails, the answer false is NOT
# the 16-byte case; probe_setrandom_pty.jl keeps the master open and its run KILLED the daemon: see probe_report.md R29)
# a pseudo-terminal slave (a character device) that hands out exactly 16 bytes and then ends
function pty16()
    mfd = ccall(:posix_openpt, Cint, (Cint,), 2 | 256)
    mfd < 0 && return (nothing, "posix_openpt failed")
    ccall(:grantpt, Cint, (Cint,), mfd) == 0 || return (nothing, "grantpt failed")
    ccall(:unlockpt, Cint, (Cint,), mfd) == 0 || return (nothing, "unlockpt failed")
    name = unsafe_string(ccall(:ptsname, Cstring, (Cint,), mfd))
    sfd = ccall(:open, Cint, (Cstring, Cint), name, 2 | 256)
    buf = zeros(UInt8, 256)
    ccall(:tcgetattr, Cint, (Cint, Ptr{UInt8}), sfd, buf)
    ccall(:cfmakeraw, Cvoid, (Ptr{UInt8},), buf)
    ccall(:tcsetattr, Cint, (Cint, Cint, Ptr{UInt8}), sfd, 0, buf)
    data = collect(UInt8, 1:16)
    ccall(:write, Int, (Cint, Ptr{UInt8}, Csize_t), mfd, data, 16)
    ccall(:close, Cint, (Cint,), mfd)                 # the master hangs up: the slave's next read after the 16 bytes ends
    return ((name, sfd), "ok")
end
let (h, msg) = pty16()
    if h === nothing
        say("R29", "16-byte pty device could not be created here: $msg")
    else
        name, sfd = h
        empty!(RD)
        T = TYPES[1].second
        ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
        a = try Base.invokelatest(F(:sfd_orig), ld, name) catch e; "threw " * first(sprint(showerror, e), 80) end
        say("R29", "pty slave $name, 16 bytes then hang-up: original returned $a, recorded rd = $RD")
        # a second pty for the mutant
        (h2, _) = pty16(); name2, sfd2 = h2
        empty!(RD)
        ld2 = LK.PL_local_data{T}(LK.PL_global_data{T}())
        m = try Base.invokelatest(F(:sfd_mut), ld2, name2) catch e; "threw " * first(sprint(showerror, e), 80) end
        say("R29", "pty slave $name2, 16 bytes then hang-up: mutant returned $m, recorded rd = $RD")
        say("R29", "the real LK.seed_from_dev on a third such pty: " * (let (h3, _) = pty16(); try string(Base.invokelatest(LK.seed_from_dev, LK.PL_local_data{T}(LK.PL_global_data{T}()), h3[1])) catch e; "threw " * first(sprint(showerror, e), 80) end end))
        ccall(:close, Cint, (Cint,), sfd); ccall(:close, Cint, (Cint,), sfd2)
    end
end
say("SUMMARY", "$(FAILS[]) FAIL lines")
println(FAILS[] == 0 ? "SETRANDOM-PROBE VERDICT-MECHANISM OK" : "SETRANDOM-PROBE VERDICT-MECHANISM FAILURES")
