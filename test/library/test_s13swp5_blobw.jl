# ORIGINAL: S13SWP5 — `print/1` of a blob of each package type with a `write` hook (its slot, which src/pl-write.jl `writeAtom` calls;
# S13ODPLT reached these hooks). The shape `<type>(0x...)` is compared, addresses replaced by `0xX`.
# The shapes are swipl's: archive, snapshot, turtle_parser, crypto_hash_context, crypto_curve, ssl_certificate,
# ssl_context, yaml_emitter written by swipl 10.1.12 (/usr/local); socket and alarm by 10.1.20; bdb_env, bdb, py,
# tipc_socket and jref (no library in either swipl here) are the format strings of the C at the pin
# (bdb4pl.c:216,308, janus.c:341, tipc.c:135, jpl.c `<jref>(%p)`).
# NOT RUN on the kernel when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
# Needs the system libraries of the packages (libpython3.12 for the `py` row); jref and tipc_socket blobs are made
# with PL_unify_blob, so neither a JVM nor the TIPC kernel module is needed.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S5B = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S5B_ROWS = [
    "archive" => "<archive>(0xX)",
    "bdb_env" => "<bdb_env>(0xX)",
    "bdb" => "<bdb>(0xX)",
    "socket" => "<socket>(0xX)",
    "alarm" => "<alarm>(0xX)",
    "snapshot" => "<rdf-snapshot>(N)",
    "turtle" => "<turtle_parser>(0xX)",
    "hash_context" => "<crypto_hash_context>(0xX)",
    "curve" => "<crypto_curve>(prime256v1, 0xX)",
    "certificate" => "<ssl_certificate>(0xX)",
    "ssl" => "<ssl_context>(0xX)",
    "python" => "<py>(0xX,object)",
    "yaml_emitter" => "<yaml_emitter>(0xX)"
]

function _s5b_shape(name::String, text::String)::String
    text = replace(text, r"0x[0-9a-fA-F]+" => "0xX")
    return name == "snapshot" ? replace(text, r"\(\d+\)" => "(N)") : text
end

# the answers' argument `i` of `user:goal`, as text
function _s5b_answers(ld, goal, i::Int)
    q = LK.mk_expr(_S5B, _S5B[lk_sym(_S5B, Symbol(":")), lk_sym(_S5B, :user), goal])
    return [LK.sym_text(LK.child(LK.child(a, 3), i)) for a in LK.query_answers(ld, q)]
end

# The self-signed certificate the `certificate` row loads: made at run time in the current (temporary) directory, none is committed.
function _s5b_certificate()::Nothing
    path = Sys.which("openssl")
    path === nothing && error("test_s13swp5_blobw: the program `openssl` is not installed")
    cmd = `$path req -x509 -newkey rsa:2048 -nodes -subj /CN=s13swp5 -days 2 -keyout s13swp5.key -out s13swp5.crt`
    run(pipeline(cmd; stderr=devnull))
    return nothing
end

function _s5b_engine()
    gd = LK.PL_global_data{_S5B}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_S5B}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13swp5_blobw.pl"))
    @test st === :ok && ball === nothing
    return ld
end

@testset "print/1 of a package's blob: $name [$(nameof(_S5B))]" for (name, want) in
                                                                    _S5B_ROWS

    ld = _s5b_engine()
    cd(mktempdir()) do
        name == "certificate" && _s5b_certificate()
        goal = LK.mk_expr(
            _S5B,
            _S5B[
                lk_sym(_S5B, :s13swp5_row),
                lk_sym(_S5B, Symbol(name)),
                lk_var(_S5B, UInt64(1))
            ]
        )
        got = _s5b_answers(ld, goal, 3)
        @test map(t -> _s5b_shape(name, t), got) == [want]
    end
end

# blobs that no Prolog predicate can make without a JVM or the TIPC module: made through the foreign interface
@testset "print/1 of a $name blob [$(nameof(_S5B))]" for (name, type) in
                                                         [
    "jref" => LK.jref_blob, "tipc_socket" => LK.tipc_blob
]

    ld = _s5b_engine()
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    data = collect(reinterpret(UInt8, Int64[0x1234]))
    # the acquire hook of a tipc blob takes the socket's record, as tipc_unify_socket gives it
    sock = if type === LK.tipc_blob
        LK.plsocket(
            0x1234, Cint(-1), 0, Cint(0), nothing, nothing, LK.word(0), ld.atoms, C_NULL
        )
    else
        nothing
    end
    @test LK.PL_unify_blob(ld, t, data, length(data), type, sock)
    blob = LK.PL_get_atom(ld, t)
    goal = LK.mk_expr(
        _S5B, _S5B[lk_sym(_S5B, :s13swp5_print), blob, lk_var(_S5B, UInt64(1))]
    )
    @test map(s -> _s5b_shape(name, s), _s5b_answers(ld, goal, 3)) == ["<$name>(0xX)"]
end
