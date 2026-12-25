-- The status periods of an application must fill its whole life: no gap, no overlap.
select a.application_id, a.total_days, sum(p.total_seconds) / 86400 as days_in_periods
from {{ ref('dim_application') }} as a
join {{ ref('fct_status_period') }} as p on p.application_id = a.application_id
group by a.application_id, a.total_days
having abs(a.total_days - sum(p.total_seconds) / 86400) > 0.00001
