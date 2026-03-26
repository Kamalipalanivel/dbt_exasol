{{
    config(
        materialized = 'table',
        tags = ['marts', 'sales', 'facts']
    )
}}

{#
    Pipeline velocity fact — one row per opportunity per stage transition.
    Answers: how long do deals spend in each stage, and what is the
    conversion rate from stage N to stage N+1?

    Built from int_opportunity_stage_history which handles all the
    LAG/LEAD window function logic.
#}

with stage_history as (

    select * from {{ ref('int_opportunity_stage_history') }}

),

stage_conversion as (

    select
        stage_entered,
        count(*)                                            as opportunities_entered,
        count(stage_exited_at)                             as opportunities_exited,
        sum(case when is_current_stage then 1 else 0 end)  as currently_in_stage,
        avg(hours_in_stage)                                as avg_hours_in_stage,
        percentile_cont(0.5) within group (
            order by hours_in_stage
        )                                                  as median_hours_in_stage,
        max(hours_in_stage)                                as max_hours_in_stage
    from stage_history
    group by stage_entered

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(
            ['sh.opportunity_history_id']
        ) }}                                            as pipeline_velocity_key,

        sh.opportunity_history_id,
        sh.opportunity_id,
        sh.opportunity_name,
        sh.account_id,
        sh.account_name,
        sh.industry,
        sh.fiscalyear,
        sh.fiscalquarter,

        sh.stage_sequence,
        sh.total_stage_changes,
        sh.stage_entered,
        sh.stage_exited,
        sh.stage_entered_at,
        sh.stage_exited_at,

        sh.hours_in_stage,
        sh.days_in_stage,
        sh.is_current_stage,

        sh.amount,
        sh.probability,
        sh.iswon,
        sh.isclosed,
        sh.opportunity_status,
        sh.current_amount,
        sh.current_closedate,

        -- stage-level benchmarks joined back for comparison
        sc.avg_hours_in_stage           as benchmark_avg_hours_in_stage,
        sc.median_hours_in_stage        as benchmark_median_hours_in_stage,

        -- how many times faster/slower than average for this stage?
        case
            when sc.avg_hours_in_stage > 0
            then round(sh.hours_in_stage / sc.avg_hours_in_stage, 2)
            else null
        end                             as hours_vs_stage_avg_ratio

    from stage_history sh
    left join stage_conversion sc on sh.stage_entered = sc.stage_entered

)

select * from final
