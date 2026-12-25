-- Where is each application at any moment? One row per period between two status changes; the periods of an
-- application add up exactly to its total duration.
with status_changes as (
    select
        application_id,
        event_no,
        activity                                                                as status,
        event_at                                                                as started_at,
        lead(event_at) over (partition by application_id order by event_no)     as next_status_at,
        lead(activity) over (partition by application_id order by event_no)     as next_status
    from {{ ref('stg_events') }}
    where event_type = 'A'
),

last_events as (
    select application_id, max(event_at) as last_event_at from {{ ref('stg_events') }} group by application_id
)

select
    s.application_id,
    s.event_no,
    row_number() over (partition by s.application_id order by s.event_no)       as period_no,
    s.status,
    a.stage,
    a.waiting_for,
    s.started_at,
    coalesce(s.next_status_at, l.last_event_at)                                 as ended_at,
    s.next_status,
    epoch(coalesce(s.next_status_at, l.last_event_at) - s.started_at)           as total_seconds
from status_changes as s
join last_events as l on l.application_id = s.application_id
join {{ ref('application_status') }} as a on a.status = s.status
