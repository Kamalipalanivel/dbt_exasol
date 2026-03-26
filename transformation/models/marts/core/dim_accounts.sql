{{
    config(
        materialized = 'table',
        tags = ['marts', 'core', 'dimensions']
    )
}}

with accounts as (

    select * from {{ ref('stg_salesforce__account') }}
    where isdeleted = false

),

users as (

    select
        user_id,
        firstname || ' ' || lastname as owner_full_name
    from {{ ref('stg_salesforce__user') }}

),

parent_accounts as (

    select
        account_id,
        name as parent_account_name
    from {{ ref('stg_salesforce__account') }}
    where isdeleted = false

),

final as (

    select
        -- surrogate key
        {{ dbt_utils.generate_surrogate_key(['a.account_id']) }} as account_key,

        -- natural key
        a.account_id,

        -- hierarchy
        a.parentid                      as parent_account_id,
        pa.parent_account_name,

        -- descriptive
        a.name                          as account_name,
        a.type                          as account_type,
        a.industry,
        a.rating,
        a.website,
        a.phone,
        a.accountnumber,
        a.tickersymbol,
        a.ownership,
        a.description,
        a.site,

        -- financials
        a.annualrevenue,
        a.numberofemployees,

        -- geography
        a.billingstreet,
        a.billingcity,
        a.billingstate,
        a.billingpostalcode,
        a.billingcountry,

        -- custom / SLA
        a.sla__c                        as sla_tier,
        a.slaexpirationdate__c          as sla_expiration_date,
        a.slaserialnumber__c            as sla_serial_number,
        a.customerpriority__c           as customer_priority,
        a.active__c                     as is_active_custom,
        a.numberoflocations__c          as number_of_locations,
        a.upsellopportunity__c          as upsell_opportunity,

        -- ownership
        a.ownerid                       as owner_user_id,
        usr.owner_full_name             as owner_name,

        -- metadata
        a.createddate,
        a.lastmodifieddate,
        a.lastactivitydate,
        a.cleanstatus,
        a.accountsource,
        a.naicscode,
        a.naicsdesc,
        a.sicdesc,
        a.yearstarted

    from accounts a
    left join users usr        on a.ownerid  = usr.user_id
    left join parent_accounts pa on a.parentid = pa.account_id

)

select * from final
