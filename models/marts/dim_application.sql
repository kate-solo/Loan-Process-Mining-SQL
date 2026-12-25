-- Everything we want to slice by, one row per application: product, channel, amount, outcome and key dates.
with milestones as (
    select
        application_id,
        min(event_at)                                                       as received_at,
        max(event_at)                                                       as last_event_at,
        min(event_at) filter (activity like 'O_Sent%')                      as first_offer_sent_at,
        bool_or(activity = 'A_Submitted')                                   as came_online,
        count(distinct offer_id)                                            as offers,
        count(*) filter (activity = 'A_Incomplete')                         as times_incomplete,
        max(activity) filter (activity in ('A_Pending', 'A_Denied', 'A_Cancelled')) as final_status
    from {{ ref('stg_events') }}
    group by application_id
)

select
    a.application_id,
    a.application_type,
    a.loan_goal,
    a.requested_amount,
    case when a.requested_amount = 0      then 'not stated'
         when a.requested_amount < 7500   then 'under 7,500'
         when a.requested_amount < 15000  then '7,500 to 15,000'
         else '15,000 and more' end                                         as amount_band,
    case when m.came_online then 'online' else 'other channel' end          as channel,
    m.received_at,
    m.first_offer_sent_at,
    m.offers,
    m.times_incomplete,
    case m.final_status when 'A_Pending' then 'loan granted' when 'A_Denied' then 'denied by the bank'
                        when 'A_Cancelled' then 'cancelled' else 'still open' end as outcome,
    epoch(m.last_event_at - m.received_at) / 86400                          as total_days,
    epoch(m.first_offer_sent_at - m.received_at) / 86400                    as days_to_first_offer
from {{ ref('stg_applications') }} as a
join milestones as m on m.application_id = a.application_id
