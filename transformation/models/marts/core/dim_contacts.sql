{{
    config(
        materialized = 'table',
        tags = ['marts', 'core', 'dimensions']
    )
}}

with contacts as (

    select * from {{ ref('stg_salesforce__contact') }}
    where isdeleted = false

),

accounts as (

    select account_id, name as account_name, industry
    from {{ ref('stg_salesforce__account') }}
    where isdeleted = false

),

users as (

    select user_id, firstname || ' ' || lastname as owner_full_name
    from {{ ref('stg_salesforce__user') }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['c.contact_id']) }} as contact_key,

        c.contact_id,
        c.accountid                             as account_id,
        acc.account_name,
        acc.industry,
        c.ownerid                               as owner_user_id,
        usr.owner_full_name                     as owner_name,

        c.salutation,
        c.firstname,
        c.lastname,
        c.firstname || ' ' || c.lastname        as full_name,
        c.title,
        c.department,
        c.email,
        c.phone,
        c.mobilephone,
        c.fax,
        c.leadsource,
        c.birthdate,
        c.description,
        c.pronouns,
        c.genderidentity,
        c.level__c                              as contact_level,
        c.languages__c                          as languages,

        c.mailingstreet,
        c.mailingcity,
        c.mailingstate,
        c.mailingpostalcode,
        c.mailingcountry,

        c.hasoptedoutofemail,
        c.hasoptedoutoffax,
        c.donotcall,

        c.emailbouncedreason,
        c.emailbounceddate,

        c.createddate,
        c.lastmodifieddate,
        c.lastactivitydate

    from contacts c
    left join accounts acc on c.accountid = acc.account_id
    left join users    usr on c.ownerid   = usr.user_id

)

select * from final
