{{
    config(
        materialized = 'view',
        tags = ['intermediate', 'service']
    )
}}

{#
    Enriches case records with account, contact, and owner context.
    Computes cycle-time metrics and SLA flags. Consumed by the
    service mart and case history analysis.
#}

with cases as (

    select * from {{ ref('stg_salesforce__case') }}
    where isdeleted = false

),

accounts as (

    select
        account_id,
        name          as account_name,
        industry,
        sla__c        as account_sla,
        customerpriority__c as customer_priority
    from {{ ref('stg_salesforce__account') }}
    where isdeleted = false

),

contacts as (

    select
        contact_id,
        firstname || ' ' || lastname as contact_full_name,
        email                        as contact_email,
        phone                        as contact_phone
    from {{ ref('stg_salesforce__contact') }}
    where isdeleted = false

),

users as (

    select
        user_id,
        firstname || ' ' || lastname as owner_full_name,
        department                   as owner_department
    from {{ ref('stg_salesforce__user') }}
    where isactive = true

),

enriched as (

    select
        -- case identifiers
        c.case_id,
        c.casenumber,
        c.accountid   as account_id,
        c.contactid   as contact_id,
        c.ownerid     as owner_user_id,

        -- account context
        acc.account_name,
        acc.industry,
        acc.account_sla,
        acc.customer_priority,

        -- contact context
        con.contact_full_name,
        con.contact_email,

        -- owner context
        usr.owner_full_name,
        usr.owner_department,

        -- case attributes
        c.type        as case_type,
        c.status,
        c.priority,
        c.origin,
        c.reason,
        c.subject,

        -- status flags
        c.isclosed,
        c.isescalated,
        c.slaviolation__c as is_sla_violated,
        c.potentialliability__c as has_potential_liability,

        -- dates
        c.createddate,
        c.closeddate,
        c.lastmodifieddate,
        c.slastartdate,
        c.slaexitdate,

        -- derived time metrics
        case
            when c.isclosed
            then datediff('hour', c.createddate, c.closeddate)
            else datediff('hour', c.createddate, current_timestamp)
        end                                           as case_age_hours,

        datediff('day', c.createddate, coalesce(c.closeddate, current_date))
                                                      as case_age_days,

        case
            when c.isclosed then 'Closed'
            when c.isescalated then 'Escalated'
            when c.slaviolation__c then 'SLA Violated'
            else 'Open'
        end                                           as case_health_status,

        -- SLA window (hours) derived from account SLA tier
        case
            when acc.account_sla = 'Platinum' then 4
            when acc.account_sla = 'Gold'     then 8
            when acc.account_sla = 'Silver'   then 24
            when acc.account_sla = 'Bronze'   then 48
            else null
        end                                           as sla_target_hours

    from cases c
    left join accounts acc on c.accountid = acc.account_id
    left join contacts con on c.contactid = con.contact_id
    left join users    usr on c.ownerid   = usr.user_id

)

select * from enriched
