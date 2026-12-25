-- When was somebody actually working on the application? A work item is active from start or resume until its next
-- event. Two items can be active at once, so overlapping intervals are merged and no minute is counted twice.
with active as (
    select application_id, started_at, ended_at
    from (
        select
            application_id,
            transition,
            event_at                                                                        as started_at,
            lead(event_at) over (partition by application_id, activity order by event_no)   as ended_at
        from {{ ref('stg_events') }}
        where event_type = 'W'
    )
    where transition in ('start', 'resume') and ended_at > started_at
),

flagged as (
    -- A new block begins when an interval starts after everything before it has ended.
    select
        *,
        case when started_at <= max(ended_at) over (
                 partition by application_id order by started_at, ended_at
                 rows between unbounded preceding and 1 preceding)
             then 0 else 1 end as begins_block
    from active
),

numbered as (
    select *, sum(begins_block) over (
        partition by application_id order by started_at, ended_at rows unbounded preceding) as block_no
    from flagged
)

select application_id, block_no, min(started_at) as started_at, max(ended_at) as ended_at,
       epoch(max(ended_at) - min(started_at)) as work_seconds
from numbered
group by application_id, block_no
