{{
    config(
        materialized = 'table',
        tags = ['marts', 'service', 'facts'],
        cluster_by = ['priority', 'origin']
    )
}}

{#
    Core case fact table. One row per case.
    Includes SLA compliance metrics, cycle time, and running totals
    for case volume trend analysis.
#}

with cases as (

    select * from {{ ref('int_cases_enriched') }}

),

solutions as (

    select
        caseid,
        count(*) as solutions_applied
    from {{ ref('stg_salesforce__solution') }}
    where isdeleted = false
    group by caseid

),

with_running_totals as (

    select
        c.*,
        coalesce(s.solutions_applied, 0) as solutions_applied,

        -- running case volume by created month
        count(*) over (
            partition by date_trunc('month', c.createddate)
        )                                 as cases_opened_in_month,

        -- SLA compliance flag
        case
            when c.sla_target_hours is null then null
            when c.case_age_hours <= c.sla_target_hours then true
            else false
        end                               as is_within_sla,

        -- escalation rate context
        sum(case when c.isescalated then 1 else 0 end) over (
            partition by c.priority
        )                                 as escalated_cases_at_priority,

        count(*) over (
            partition by c.priority
        )                                 as total_cases_at_priority

    from cases c
    left join solutions s on c.case_id = s.caseid

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['case_id']) }} as case_key,

        case_id,
        casenumber,
        account_id,
        contact_id,
        owner_user_id,

        -- context
        account_name,
        industry,
        account_sla,
        customer_priority,
        contact_full_name,
        owner_full_name,
        owner_department,

        -- attributes
        case_type,
        status,
        priority,
        origin,
        reason,
        subject,

        -- measures
        case_age_hours,
        case_age_days,
        sla_target_hours,
        solutions_applied,

        -- computed SLA
        is_within_sla,
        case
            when sla_target_hours is not null
            then case_age_hours - sla_target_hours
            else null
        end                                     as sla_hours_delta,

        -- flags
        isclosed,
        isescalated,
        is_sla_violated,
        has_potential_liability,
        case_health_status,

        -- priority benchmarks
        escalated_cases_at_priority,
        total_cases_at_priority,
        round(
            100.0 * escalated_cases_at_priority / nullif(total_cases_at_priority, 0),
            1
        )                                       as escalation_rate_pct_at_priority,

        -- dates
        createddate,
        closeddate,
        lastmodifieddate,
        slastartdate,
        slaexitdate,

        -- date parts for grouping
        date_trunc('month', createddate)::date  as created_month,
        date_trunc('week', createddate)::date   as created_week,
        cases_opened_in_month

    from with_running_totals

)

select * from final
