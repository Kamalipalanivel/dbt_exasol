-- test: assert_cases_closed_date_after_created_date.sql
-- A closed case must have a closeddate that is on or after its createddate.
-- Rows returned by this test represent invalid timeline data.

select
    case_id,
    casenumber,
    account_name,
    createddate,
    closeddate,
    datediff('hour', closeddate, createddate) as hours_closed_before_opened
from {{ ref('fct_cases') }}
where isclosed = true
  and closeddate < createddate
