-- The headline: how much of the total time is waiting, and who is the application waiting for?
select
    sum(total_days)                                                        as total_days,
    sum(waiting_days) / sum(total_days)                                    as waiting_share,
    sum(waiting_days) filter (waiting_for = 'customer') / sum(waiting_days) as waiting_on_customer_share,
    sum(waiting_days) filter (waiting_for = 'bank') / sum(waiting_days)    as waiting_on_bank_share,
    sum(work_minutes_per_application)                                      as work_minutes_per_application,
    sum(days_per_application)                                              as days_per_application,
    -- Nights and weekends are waiting time too. Even against a 40-hour week the answer hardly moves:
    1 - sum(work_days) / (sum(total_days) * 40 / 168)                      as waiting_share_in_a_40_hour_week
from {{ ref('time_by_stage') }}
