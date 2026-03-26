-- test: assert_open_opportunities_close_date_not_historical.sql
-- Open opportunities with a close date more than 365 days in the past
-- are almost certainly stale data and should be flagged for review.
-- This test returns rows that should be investigated (severity: warn).

select
    opportunity_id,
    opportunity_name,
    account_name,
    owner_full_name,
    stagename,
    closedate,
    datediff('day', closedate, current_date) as days_past_close
from {{ ref('fct_opportunities') }}
where isclosed = false
  and closedate < dateadd('day', -365, current_date)
