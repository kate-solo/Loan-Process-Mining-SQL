-- Where does the time go? For every stage: total time, time somebody was working, and time the file was lying still.
with work_in_period as (
    -- A working block can run across a status change, so only the overlapping part counts for each stage.
    select p.application_id, p.event_no,
           sum(epoch(least(w.ended_at, p.ended_at) - greatest(w.started_at, p.started_at))) as work_seconds
    from {{ ref('fct_status_period') }} as p
    join {{ ref('fct_work_interval') }} as w
      on w.application_id = p.application_id and w.started_at < p.ended_at and w.ended_at > p.started_at
    group by p.application_id, p.event_no
)

select
    min(s.stage_no)                                                                 as stage_no,
    p.stage,
    p.waiting_for,
    count(distinct p.application_id)                                                as applications,
    count(*)                                                                        as visits,
    sum(p.total_seconds) / 86400                                                    as total_days,
    sum(coalesce(w.work_seconds, 0)) / 86400                                        as work_days,
    total_days - work_days                                                          as waiting_days,
    total_days / sum(total_days) over ()                                            as share_of_total_time,
    total_days / (select count(*) from {{ ref('dim_application') }})                as days_per_application,
    work_days * 1440 / (select count(*) from {{ ref('dim_application') }})          as work_minutes_per_application
from {{ ref('fct_status_period') }} as p
join {{ ref('application_status') }} as s on s.status = p.status
left join work_in_period as w on w.application_id = p.application_id and w.event_no = p.event_no
group by p.stage, p.waiting_for
