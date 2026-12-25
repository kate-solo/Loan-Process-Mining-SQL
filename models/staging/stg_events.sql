-- One row per logged event. The first letter of the activity says what changed: A = application, O = offer, W = work item.
select
    application_id,
    event_no,
    left(activity, 1)                                                as event_type,
    activity,
    transition,
    event_at at time zone 'UTC'                                      as event_at,   -- fixed zone: no daylight-saving jumps in durations
    coalesce(offer_id, case when activity = 'O_Create Offer' then event_id end) as offer_id,
    resource = 'User_1'                                              as is_system
from read_parquet('{{ var("events_path") }}')
