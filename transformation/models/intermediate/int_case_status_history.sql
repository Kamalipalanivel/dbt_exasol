{{
    config(
        materialized = 'view',
        tags = ['intermediate', 'service']
    )
}}

{#
    Transforms case history into a status-transition model.
    Computes time spent in each case status using LAG/LEAD,
    enabling mean-time-to-resolve and bottleneck analysis.
#}

with case_history as (

    select * from {{ ref('stg_salesforce__case_history_2') }}
    where isdeleted = false

),

cases as (

    select
        case_id,
        casenumber,
        account_id,
        account_name,
        case_type,
        priority,
        origin,
        is_sla_violated,
        account_sla,
        customer_priority
    from {{ ref('int_cases_enriched') }}

),

history_ordered as (

    select
        ch.case_history_id,
        ch.caseid                         as case_id,
        ch.status                         as status_entered,
        ch.lastmodifieddate               as status_entered_at,

        lag(ch.status)
            over (
                partition by ch.caseid
                order by ch.lastmodifieddate
            )                             as status_exited,

        lead(ch.lastmodifieddate)
            over (
                partition by ch.caseid
                order by ch.lastmodifieddate
            )                             as status_exited_at,

        row_number()
            over (
                partition by ch.caseid
                order by ch.lastmodifieddate
            )                             as status_sequence

    from case_history ch

),

with_durations as (

    select
        h.*,

        datediff(
            'hour',
            h.status_entered_at,
            coalesce(h.status_exited_at, current_timestamp)
        )                                 as hours_in_status,

        h.status_exited_at is null        as is_current_status,

        h.status_entered = 'Closed'       as is_close_event

    from history_ordered h

),

final as (

    select
        wd.*,
        c.casenumber,
        c.account_id,
        c.account_name,
        c.case_type,
        c.priority,
        c.origin,
        c.is_sla_violated,
        c.account_sla,
        c.customer_priority
    from with_durations wd
    left join cases c on wd.case_id = c.case_id

)

select * from final
