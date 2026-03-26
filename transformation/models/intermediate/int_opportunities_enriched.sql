{{
    config(
        materialized = 'view',
        tags = ['intermediate', 'sales']
    )
}}

{#
    Enriches opportunity records with dimensional context from accounts,
    users, campaigns, and adds derived sales metrics. Used by both the
    sales pipeline mart and opportunity history analysis.
#}

with opportunities as (

    select * from {{ ref('stg_salesforce__opportunity') }}
    where isdeleted = false

),

accounts as (

    select
        account_id,
        name          as account_name,
        industry,
        type          as account_type,
        annualrevenue,
        numberofemployees,
        billingcountry,
        billingstate,
        rating        as account_rating,
        sla__c        as account_sla,
        customerpriority__c as customer_priority
    from {{ ref('stg_salesforce__account') }}
    where isdeleted = false

),

users as (

    select
        user_id,
        firstname || ' ' || lastname as owner_full_name,
        email                        as owner_email,
        department                   as owner_department,
        title                        as owner_title,
        userroleid
    from {{ ref('stg_salesforce__user') }}
    where isactive = true

),

user_roles as (

    select
        user_role_id,
        name as role_name
    from {{ ref('stg_salesforce__user_role') }}

),

campaigns as (

    select
        campaign_id,
        name   as campaign_name,
        type   as campaign_type,
        status as campaign_status
    from {{ ref('stg_salesforce__campaign') }}
    where isdeleted = false

),

enriched as (

    select
        -- opportunity identifiers
        opp.opportunity_id,
        opp.name                             as opportunity_name,
        opp.accountid                        as account_id,
        opp.ownerid                          as owner_user_id,
        opp.campaignid                       as campaign_id,
        opp.contactid                        as primary_contact_id,

        -- account context
        acc.account_name,
        acc.industry,
        acc.account_type,
        acc.annualrevenue                    as account_annual_revenue,
        acc.numberofemployees                as account_num_employees,
        acc.billingcountry,
        acc.billingstate,
        acc.account_rating,
        acc.account_sla,
        acc.customer_priority,

        -- owner context
        usr.owner_full_name,
        usr.owner_email,
        usr.owner_department,
        usr.owner_title,
        rol.role_name                        as owner_role_name,

        -- campaign context
        cam.campaign_name,
        cam.campaign_type,
        cam.campaign_status,

        -- opportunity attributes
        opp.stagename,
        opp.stagesortorder,
        opp.type                             as opportunity_type,
        opp.leadsource,
        opp.forecastcategory,
        opp.forecastcategoryname,

        -- financials
        opp.amount,
        opp.probability,
        opp.expectedrevenue,
        opp.totalopportunityquantity,

        -- derived financials
        round(opp.amount * opp.probability / 100, 2) as weighted_amount,

        -- status flags
        opp.isclosed,
        opp.iswon,
        opp.isprivate,

        -- dates
        opp.closedate,
        opp.createddate,
        opp.lastmodifieddate,
        opp.laststagechangedate,
        opp.lastactivitydate,

        -- derived date fields
        datediff('day', opp.createddate, opp.closedate)         as days_to_close,
        datediff('day', opp.createddate, current_date)          as opportunity_age_days,

        case
            when opp.isclosed and opp.iswon then 'Won'
            when opp.isclosed and not opp.iswon then 'Lost'
            when opp.closedate < current_date then 'Overdue'
            else 'Open'
        end                                                      as opportunity_status,

        -- fiscal
        opp.fiscalyear,
        opp.fiscalquarter,
        opp.fiscalyear || '-Q' || opp.fiscalquarter             as fiscal_period

    from opportunities opp
    left join accounts acc on opp.accountid = acc.account_id
    left join users    usr on opp.ownerid   = usr.user_id
    left join user_roles rol on usr.userroleid = rol.user_role_id
    left join campaigns cam on opp.campaignid  = cam.campaign_id

)

select * from enriched
