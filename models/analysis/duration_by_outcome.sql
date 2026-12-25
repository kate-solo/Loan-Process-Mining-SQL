-- How long do applications take by outcome? Comparable with the figures published in the BPI Challenge 2017 reports.
select coalesce(outcome, 'all applications') as outcome, count(*) as applications,
       avg(total_days) as mean_days, median(total_days) as median_days
from {{ ref('dim_application') }}
group by rollup (outcome)
