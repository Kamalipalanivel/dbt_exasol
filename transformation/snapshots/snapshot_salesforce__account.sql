{{
    config(
        target_schema = 'snapshots',
        unique_key    = 'account_id',
        strategy      = 'timestamp',
        updated_at    = 'lastmodifieddate',
        invalidate_hard_deletes = true,
        tags          = ['snapshots']
    )
}}

{#
    SCD Type 2 snapshot of Salesforce Account records.

    Tracks changes to key mutable attributes:
      - SLA tier changes
      - Industry reclassifications
      - Owner reassignments
      - Revenue / employee count updates
      - Custom priority and active flags

    Each row represents one version of an account, bounded by
    dbt_valid_from and dbt_valid_to.

    Query pattern to get the current version:
        where dbt_valid_to is null

    Query pattern to get the version at a point in time:
        where dbt_valid_from <= '2023-06-01'
          and (dbt_valid_to > '2023-06-01' or dbt_valid_to is null)
#}

select
    id               as account_id,
    name,
    type,
    industry,
    rating,
    annualrevenue,
    numberofemployees,
    ownerid,
    billingcountry,
    billingstate,
    sla__c,
    customerpriority__c,
    active__c,
    upsellopportunity__c,
    isdeleted,
    lastmodifieddate
from {{ source('salesforce', 'account') }}
