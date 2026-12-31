# ORIGINAL: S13DOCSLOW. swipl's SGML parser is compiled C. Ours was compiled by Julia at a process's first load_html/3 (50 s), which a
# load of library(pldoc/doc_man) pays at its HTML quasi quotations. The precompile workload makes a load_html/3, so the parser's entry
# points must be in the package image: a process that only says `using LogicKernel` already holds their compiled specializations.
using LogicKernel
using Test

# TERM TYPES PER CHUNK: REFERENCE — the package image holds the default term type's specializations only
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

# the specializations are `DefaultTerm`'s, whatever type this file runs on; nothing to ask where the workload is switched off
if LK_TERM_IMPL == "reference" &&
    get(Base.get_preferences(Base.PkgId(LogicKernel).uuid), "precompile_workload", true) &&
    isfile(joinpath(LogicKernel._plhome(), "boot", "init.pl"))
    @testset "the SGML parser is compiled with the package (S13DOCSLOW)" begin
        program = """
        using LogicKernel
        for f in (:pl_open_dtd3_va, :pl_new_dtd2_va, :pl_sgml_parse2_va, :pl_set_sgml_parser2_va, :pl_dtd_property2_va)
            m = only(methods(getfield(LogicKernel, f)))
            println(f, ' ', any(!isnothing, Base.specializations(m)))
        end
        """
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(dirname(Base.active_project())) --compiled-modules=existing -e $program`
        @test readlines(cmd) == [
            "pl_open_dtd3_va true", "pl_new_dtd2_va true", "pl_sgml_parse2_va true",
            "pl_set_sgml_parser2_va true", "pl_dtd_property2_va true"
        ]
    end
end
