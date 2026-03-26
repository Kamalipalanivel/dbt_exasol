-- test: assert_converted_leads_have_conversion_date.sql
-- Any lead marked isconverted = true must have a non-null converteddate.
-- Missing dates break time-to-convert calculations.

select
    lead_id,
    lead_full_name,
    email,
    company,
    isconverted,
    converteddate
from {{ ref('fct_leads') }}
where isconverted = true
  and converteddate is null
