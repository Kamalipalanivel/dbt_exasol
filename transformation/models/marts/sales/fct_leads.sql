{{
    config(
        materialized = 'table',
        tags = ['marts', 'sales', 'facts']
    )
}}

with leads as (

    select * from {{ ref('int_leads_enriched') }}

),

converted_opportunities as (

    select
        opportunity_id,
        amount      as converted_opportunity_amount,
        stagename   as converted_opportunity_stage,
        iswon       as converted_opportunity_is_won
    from {{ ref('stg_salesforce__opportunity') }}
    where isdeleted = false

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['l.lead_id']) }} as lead_key,

        l.lead_id,
        l.owner_user_id,

        -- identity
        l.lead_full_name,
        l.email,
        l.phone,
        l.company,
        l.title,

        -- segmentation
        l.industry,
        l.leadsource,
        l.status,
        l.rating,
        l.annualrevenue,
        l.numberofemployees,
        l.city,
        l.state,
        l.country,

        -- outcome
        l.isconverted,
        l.lead_outcome,
        l.converteddate,
        l.convertedaccountid,
        l.convertedcontactid,
        l.convertedopportunityid,

        -- converted opportunity detail
        co.converted_opportunity_amount,
        co.converted_opportunity_stage,
        co.converted_opportunity_is_won,

        -- timing
        l.days_to_conversion,
        l.createddate,
        l.lastmodifieddate,
        l.lastactivitydate,

        -- owner
        l.owner_full_name,
        l.owner_department

    from leads l
    left join converted_opportunities co
        on l.convertedopportunityid = co.opportunity_id

)

select * from final
