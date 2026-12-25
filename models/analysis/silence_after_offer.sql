-- The offer is out and the customer is silent. After each day of silence, how many customers still come back?
with first_wait as (
    select
        p.application_id,
        p.total_seconds / 86400                    as silent_days,
        p.next_status = 'A_Validating'             as came_back,
        p.next_status = 'A_Cancelled'              as was_cancelled
    from {{ ref('fct_status_period') }} as p
    where p.status = 'A_Complete' and p.next_status is not null
    qualify row_number() over (partition by p.application_id order by p.event_no) = 1
)

select
    day_no,
    count(*) filter (silent_days >= day_no)                                         as still_silent,
    count(*) filter (silent_days >= day_no and came_back)                           as come_back_later,
    come_back_later / still_silent                                                  as chance_to_come_back,
    count(*) filter (came_back and silent_days < day_no) / count(*) filter (came_back) as share_of_replies_received,
    count(*) filter (was_cancelled and floor(silent_days) = day_no)                 as cancelled_on_this_day
from first_wait
cross join generate_series(0, 35) as days(day_no)
group by day_no
