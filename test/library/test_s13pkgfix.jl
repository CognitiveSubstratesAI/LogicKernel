# ORIGINAL: S13PKGFIXP. The rows of s13pkgfix_rows.pl: upstream's fixes in the package files after 11.1.0.
using LogicKernel
using Test
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _PKGFIX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _pkgfix_rows(::Type{T}, names::Vector{Symbol}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13pkgfix_rows.pl"))
    @test st === :ok && ball === nothing
    for name in names
        goal = LK.mk_expr(T, T[lk_sym(T, :row), lk_sym(T, name)])
        n = 0
        for _ in LK.query_answers(ld, goal)
            n += 1
            break
        end
        n == 1 || println("S13PKGFIXP row without an answer: ", name)
        @test n == 1
    end
end

@testset "S13PKGFIXP: upstream's fixes in the package files" begin
    _pkgfix_rows(
        _PKGFIX,
        [
            :chr_colour_head,
            :chr_colour_term,
            :chr_optimise_flag,
            :copy_file_private_first,
            :udp_unwind_is_silent,
            :cql_meta_declared_first,
            :httpd_stop_names_the_thread,
            :http_open_unix_socket_conditional,
            :doc_man_core_matches,
            :doc_man_variable_in_object,
            :doc_http_resource_404,
            :doc_htmlsrc_comment_fallback,
            :doc_html_qualified_export,
            :doc_search_only_not,
            :doc_html_unknown_object_name,
            :doc_search_skips_unsummarised,
            :doc_listing_links_inherit,
            :doc_http_object_404,
            :doc_wiki_bar_cell_is_quick,
            :protobufs_repeat_by_wire_type,
            :protobufs_unknown_field_skipped,
            :rdf_empty_prefix,
            :xml_write_unicode_name,
            :pce_thread_not_saved
        ]
    )
end
