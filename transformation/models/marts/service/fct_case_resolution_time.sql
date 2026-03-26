{{
    config(
        materialized = 'table',
        tags = ['marts', 'service', 'facts']
    )
}}

{#
    One row per case per status transition.
    Enables mean-time-to-resolve (MTTR) breakdowns by priority,
    origin, account SLA tier, and team.

    Sourced from int_case_status_history.
#}

with status_history as (

    select * from {{ ref('int_case_status_history') }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['case_history_id']) }}
                                        as case_resolution_key,

        case_history_id,
        case_id,
        casenumber,
        account_id,
        account_name,

        -- attributes for slicing
        case_type,
        priority,
        origin,
        account_sla,
        customer_priority,
        is_sla_violated,

        -- transition
        status_sequence,
        status_entered,
        status_exited,
        status_entered_at,
        status_exited_at,
        hours_in_status,
        is_current_status,
        is_close_event,

        -- SLA target at priority level (static lookup)
        {{ map_priority_to_sla_hours('priority') }} as priority_sla_target_hours

    from status_history

)

select * from final
