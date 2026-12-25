-- Which routes do applications take through the process, how long does each route last, and where does it end?
with paths as (
    select application_id,
           string_agg(replace(status, 'A_', ''), ' > ' order by event_no)
               filter (status not in ('A_Create Application', 'A_Submitted', 'A_Concept')) as path
    from {{ ref('fct_status_period') }}
    group by application_id
),

counted as (
    select p.path, count(*) as applications, median(a.total_days) as median_days
    from paths as p
    join {{ ref('dim_application') }} as a on a.application_id = p.application_id
    group by p.path
)

select
    row_number() over (order by applications desc, path)                                      as path_rank,
    path,
    applications,
    applications / sum(applications) over ()                                                  as share,
    sum(applications) over (order by applications desc, path) / sum(applications) over ()     as running_share,
    median_days
from counted
