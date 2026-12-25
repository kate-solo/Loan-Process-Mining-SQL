-- After merging, a working block must start after the previous one has ended.
select *
from (select *, lag(ended_at) over (partition by application_id order by started_at) as previous_end from {{ ref('fct_work_interval') }})
where started_at <= previous_end
