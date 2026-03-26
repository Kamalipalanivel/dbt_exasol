{{
    config(
        materialized = 'view',
        tags = ['intermediate', 'sales']
    )
}}

{#
    Transforms opportunity history into a stage-transition model.
    Uses LAG/LEAD window functions to compute time spent in each
    stage — the foundation for pipeline velocity and conversion
    rate analysis.
#}

with opportunity_history as (

    select * from {{ ref('stg_salesforce__opportunity_history') }}
    where isdeleted = false

),

opportunities as (

    select
        opportunity_id,
        opportunity_name,
        account_id,
        owner_user_id,
        account_name,
        industry,
        opportunity_status,
        iswon,
        isclosed,
        amount,
        closedate,
        fiscalyear,
        fiscalquarter
    from {{ ref('int_opportunities_enriched') }}

),

history_ordered as (

    select
        oh.opportunity_history_id,
        oh.opportunityid                as opportunity_id,
        oh.stagename                    as stage_entered,
        oh.amount,
        oh.probability,
        oh.closedate                    as closedate_at_snapshot,
        oh.createddate                  as stage_entered_at,

        -- previous stage via LAG
        lag(oh.stagename)
            over (
                partition by oh.opportunityid
                order by oh.createddate
            )                           as stage_exited,

        lag(oh.createddate)
            over (
                partition by oh.opportunityid
                order by oh.createddate
            )                           as previous_stage_entered_at,

        -- next stage entered timestamp via LEAD
        lead(oh.createddate)
            over (
                partition by oh.opportunityid
                order by oh.createddate
            )                           as stage_exited_at,

        -- row number to identify the first/last record per opportunity
        row_number()
            over (
                partition by oh.opportunityid
                order by oh.createddate
            )                           as stage_sequence,

        -- total history records per opportunity
        count(*)
            over (partition by oh.opportunityid)
                                        as total_stage_changes

    from opportunity_history oh

),

with_durations as (

    select
        h.*,

        -- hours spent in each stage (null for current/final stage)
        datediff(
            'hour',
            h.stage_entered_at,
            coalesce(h.stage_exited_at, current_timestamp)
        )                               as hours_in_stage,

        datediff(
            'day',
            h.stage_entered_at,
            coalesce(h.stage_exited_at, current_date)
        )                               as days_in_stage,

        -- is this the current stage?
        h.stage_exited_at is null       as is_current_stage

    from history_ordered h

),

final as (

    select
        wd.*,
        opp.opportunity_name,
        opp.account_id,
        opp.account_name,
        opp.industry,
        opp.iswon,
        opp.isclosed,
        opp.opportunity_status,
        opp.amount                      as current_amount,
        opp.closedate                   as current_closedate,
        opp.fiscalyear,
        opp.fiscalquarter
    from with_durations wd
    left join opportunities opp on wd.opportunity_id = opp.opportunity_id

)

select * from final
