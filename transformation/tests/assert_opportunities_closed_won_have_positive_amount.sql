-- test: assert_opportunities_closed_won_have_positive_amount.sql
-- Closed Won opportunities should always have a positive amount.
-- A null or zero amount on a Won deal indicates a data quality issue.

select
    opportunity_id,
    opportunity_name,
    account_name,
    amount,
    closedate
from {{ ref('fct_opportunities') }}
where iswon = true
  and (amount is null or amount <= 0)
