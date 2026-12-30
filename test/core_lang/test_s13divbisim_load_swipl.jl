# ORIGINAL: a differential of the program test_s13divbisim_load.pl against swipl at the pin (S13DIVBISIM2); no swipl-devel test file.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13divbisim_common.jl"))

_db_check("load")

# KNOWN DIFFERENCE: `'$activate_static_extension'/1` belongs to a build with static extensions (pl-load.c, O_STATIC_EXTENSIONS); the
# kernel is such a build (S13INCL), the swipl of the differential is not: it answers `existence_error(procedure, ...)` to all five rows
# (swipl 11.1.0), so they are no rows of the program above. The kernel's exact answers; the text of a failed open is the system's.
@testset "S13DIVBISIM load: '\$activate_static_extension'/1, the kernel's own answers ($(LK_TERM_IMPL))" begin
    mktempdir() do d
        pl = joinpath(d, "static.pl")
        write(
            pl,
            raw"""
            :- initialization(main).
            p(L,G) :- write(L), write(' '), (catch(G,E,(print_e(E))) -> write(' yes') ; write(' no')), nl.
            print_e(E) :- copy_term(E,C), numbervars(C,0,_), write_canonical(C).
            main :-
              p(s1, '$activate_static_extension'(_)), p(s2, '$activate_static_extension'(nosuch_ext)), p(s3, '$activate_static_extension'(1)),
              p(s4, '$activate_static_extension'(f(a))), p(s5, '$activate_static_extension'("nosuch2")),
              halt.
            """
        )
        kl = split(_db_kernel(pl), '\n'; keepempty=false)
        own = raw",context(:(system,/('$activate_static_extension',1)),'$VAR'(0))) yes"
        opened = raw",context(:(system,/(open_shared_object,3)),'$VAR'(0))) yes"
        @test length(kl) == 5
        if length(kl) == 5
            @test kl[1] == "s1 error(instantiation_error" * own
            @test startswith(kl[2], "s2 error(shared_object(open,'nosuch_ext: ")
            @test endswith(kl[2], opened)
            @test kl[3] == "s3 error(type_error(string,1)" * own
            @test kl[4] == "s4 error(type_error(string,f(a))" * own
            @test startswith(kl[5], "s5 error(shared_object(open,'nosuch2: ")
            @test endswith(kl[5], opened)
        end
    end
end
