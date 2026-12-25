{{ config(tags=['full_data']) }}
-- Median duration per outcome must match the winning academic report of the challenge (19.1, 14.8, 14.1 and 31.6 days).
select d.outcome, d.median_days, p.published
from {{ ref('duration_by_outcome') }} as d
join (values ('all applications', 19.1), ('loan granted', 14.8), ('denied by the bank', 14.1), ('cancelled', 31.6)) as p(outcome, published)
  on p.outcome = d.outcome
where abs(d.median_days - p.published) > 0.06
