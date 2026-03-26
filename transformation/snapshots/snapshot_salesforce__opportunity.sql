{{
    config(
        target_schema = 'snapshots',
        unique_key    = 'opportunity_id',
        strategy      = 'timestamp',
        updated_at    = 'lastmodifieddate',
        invalidate_hard_deletes = true,
        tags          = ['snapshots']
    )
}}

{#
    SCD Type 2 snapshot of Salesforce Opportunity records.

    Tracks changes to key mutable attributes over time:
      - Stage movements
      - Amount changes
      - Close date pushes/pulls
      - Owner reassignments
      - Probability adjustments
      - Forecast category changes

    Complements stg_salesforce__opportunity_history (which is Salesforce's
    own audit log) with a full-row snapshot in case fields are not tracked
    in the native history object.
#}

select
    id               as opportunity_id,
    accountid,
    name,
    stagename,
    amount,
    probability,
    expectedrevenue,
    closedate,
    type,
    leadsource,
    forecastcategory,
    forecastcategoryname,
    isclosed,
    iswon,
    ownerid,
    campaignid,
    fiscalyear,
    fiscalquarter,
    isdeleted,
    lastmodifieddate
from {{ source('salesforce', 'opportunity') }}
