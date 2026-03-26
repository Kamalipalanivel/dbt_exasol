{{
    config(
        materialized = 'table',
        tags = ['marts', 'sales', 'facts'],
        cluster_by = ['fiscalyear', 'fiscalquarter']
    )
}}

{#
    Core opportunity fact table. One row per opportunity.
    Sourced from int_opportunities_enriched — all joins and
    derivations already applied there.
#}

with opportunities as (

    select * from {{ ref('int_opportunities_enriched') }}

),

-- running pipeline totals by close month and stage, computed with window functions
with_running_totals as (

    select
        *,

        sum(amount) over (
            partition by fiscalyear, fiscalquarter
            order by closedate
            rows between unbounded preceding and current row
        )                                              as running_amount_in_period,

        sum(case when iswon then amount else 0 end) over (
            partition by fiscalyear, fiscalquarter
            order by closedate
            rows between unbounded preceding and current row
        )                                              as running_won_amount_in_period,

        count(*) over (
            partition by fiscalyear, fiscalquarter
        )                                              as total_opps_in_period,

        rank() over (
            partition by fiscalyear, fiscalquarter
            order by amount desc nulls last
        )                                              as amount_rank_in_period

    from opportunities

),

final as (

    select
        -- surrogate key
        {{ dbt_utils.generate_surrogate_key(['opportunity_id']) }} as opportunity_key,

        -- natural keys / foreign keys
        opportunity_id,
        account_id,
        owner_user_id,
        campaign_id,
        primary_contact_id,

        -- descriptive
        opportunity_name,
        opportunity_type,
        leadsource,
        stagename,
        stagesortorder,
        forecastcategory,
        forecastcategoryname,
        opportunity_status,

        -- account context (denormalised for convenience)
        account_name,
        industry,
        account_type,
        billingcountry,
        billingstate,
        account_sla,
        customer_priority,

        -- owner context
        owner_full_name,
        owner_role_name,
        owner_department,

        -- campaign context
        campaign_name,
        campaign_type,

        -- measures
        amount,
        probability,
        expectedrevenue,
        weighted_amount,
        totalopportunityquantity,

        -- window measures
        running_amount_in_period,
        running_won_amount_in_period,
        total_opps_in_period,
        amount_rank_in_period,

        -- flags
        isclosed,
        iswon,
        isprivate,

        -- derived time measures
        days_to_close,
        opportunity_age_days,

        -- dates
        closedate,
        createddate,
        lastmodifieddate,
        laststagechangedate,
        lastactivitydate,

        -- fiscal
        fiscalyear,
        fiscalquarter,
        fiscal_period

    from with_running_totals

)

select * from final
