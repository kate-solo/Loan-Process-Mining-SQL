-- Why does the winning 2017 report say "half of the time is work"? It counts a work item as busy from start to end,
-- pauses included. This query uses that definition, so the two results can be compared side by side.
with item_events as (
    select
        application_id,
        activity,
        event_no,
        transition,
        event_at,
        min(event_at) filter (transition in ('complete', 'withdraw', 'ate_abort')) over (
            partition by application_id, activity order by event_no rows between 1 following and unbounded following
        ) as closed_at
    from {{ ref('stg_events') }}
    where event_type = 'W'
)

select
    activity,
    count(*)                                          as work_items,
    avg(epoch(closed_at - event_at)) / 86400          as avg_open_days
from item_events
where transition = 'start' and closed_at is not null
group by activity
