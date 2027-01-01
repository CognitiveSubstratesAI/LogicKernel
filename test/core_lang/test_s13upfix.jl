# ORIGINAL: S13UPFIX. The rows of s13upfix_rows.pl: upstream's own test rows of the fixes after V11.1.2 adopted on the 11.1.0 line.
using LogicKernel
using Test
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _UPFIX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _upfix_rows(::Type{T}, names::Vector{Symbol}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13upfix_rows.pl"))
    @test st === :ok && ball === nothing
    for name in names
        goal = LK.mk_expr(T, T[lk_sym(T, :row), lk_sym(T, name)])
        n = 0
        for _ in LK.query_answers(ld, goal)
            n += 1
            break
        end
        n == 1 || println("S13UPFIX row without an answer: ", name)
        @test n == 1
    end
end

@testset "S13UPFIX: upstream's test rows of the adopted fixes" begin
    _upfix_rows(
        _UPFIX,
        [
            :setarg_older_var, :nb_setarg_older_var, :nb_linkarg_older_var,
            :setarg_var_alias,
            :foreign_det, :foreign_meta, :clause_after_error,
            :leader_cut, :leader_fail, :leader_error, :leader_det, :complete_cut,
            :interpolate_det, :dwim_call, :tdiv_negative_divisor_with_hole,
            :div_negative_divisor_with_hole,
            :div_negative_divisor_domain, :product_mixed_signs, :sandbox_dollar,
            :sandbox_dollar_shell, :sandbox_format_args, :sandbox_format_goal,
            :sandbox_push_flag, :sandbox_push_flag_unknown,
            :trace_fact_exit, :trace_fact_exit_free, :mode_change, :mode_change_list,
            :retract_deep,
            :remembered_set,
            :wfs_moded, :wfs_moded_residual, :wfs_discard, :wfs_deleted_nonground,
            :detached_exit_status, :detached_exception_status,
            :retry_after_autoload_exception,
            :det_fail_idx, :det_fail_idx_warning,
            :jit_mixed_deep, :tail_call_pc, :last_call_pc,
            :leader_interrupt_variant, :leader_interrupt_moded,
            :leader_interrupt_subsumptive,
            :deep_trie_list, :deep_trie_up, :deep_trie_down, :deep_trie_destroy,
            :merge_many_components,
            :decided_delay_none, :decided_delay_om5, :decided_delay_om1, :decided_delay_om,
            :decided_delay_on, :promoted_reused, :promoted_reused_thread,
            :removed_answer_pruned, :removed_answer_premature_false,
            :negation_of_true, :true_later, :true_beside_removed, :residual_instance,
            :residual_table,
            :residual_table_subsumptive, :stale_table,
            :removed_answer_no_negation_in_component, :tbl_answer_ac_literals,
            :persistency_reload_close, :persistency_reload_close_created,
            :quasi_quotation_syntaxes, :colour_meta_args, :xref_chr_propagation,
            :xref_public_list_reexport, :listing_decompiled_clause,
            :listing_decompiled_once, :listing_answer_subsumption
        ]
    )
end
