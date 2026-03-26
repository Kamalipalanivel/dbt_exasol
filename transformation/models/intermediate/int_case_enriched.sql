{{
    config(
        materialized = 'view',
        tags = ['intermediate', 'sales']
    )
}}

{#
    Enriches leads with owner context and conversion metadata.
    Distinguishes between converted and unconverted leads, and
    links to resulting accounts/contacts/opportunities post-conversion.
#}

with leads as (

    select * 
    from {{ ref('stg_salesforce__lead') }}
    where isdeleted = false

),

users as (

    select
        user_id,
        coalesce(firstname,'') || ' ' || coalesce(lastname,'') as owner_full_name,
        department                   as owner_department,
        title                        as owner_title
    from {{ ref('stg_salesforce__user') }}
    where isactive = true

),

enriched as (

    select
        -- lead identifiers
        l.lead_id,
        l.ownerid                                    as owner_user_id,

        -- owner context
        usr.owner_full_name,
        usr.owner_department,
        usr.owner_title,

        -- lead attributes
        l.firstname,
        l.lastname,
        coalesce(l.firstname,'') || ' ' || coalesce(l.lastname,'') as lead_full_name,
        l.email,
        l.phone,
        l.company,
        l.title,
        l.industry,
        l.leadsource,
        l.status,
        l.rating,
        l.annualrevenue,
        l.numberofemployees,
        l.city,
        l.state,
        l.country,

        -- conversion
        l.isconverted,
        CAST(l.converteddate AS DATE)               as converteddate,
        l.convertedaccountid,
        l.convertedcontactid,
        l.convertedopportunityid,

        -- derived
        case
            when l.isconverted then 'Converted'
            when lower(l.status) like '%closed%' then 'Closed - Not Converted'
            else 'Open'
        end                                          as lead_outcome,

        datediff(
            'day',
            CAST(l.createddate AS DATE),
            coalesce(CAST(l.converteddate AS DATE), current_date)
        )                                              as days_to_conversion,
        CAST(l.createddate AS DATE)                   as createddate,
        CAST(l.lastmodifieddate AS DATE)             as lastmodifieddate,
        CAST(l.lastactivitydate AS DATE)             as lastactivitydate

    from leads l
    left join users usr on l.ownerid = usr.user_id

)

select * from enriched