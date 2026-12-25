-- How often does the bank send a file back for missing documents, what does each round cost, and how do those files end?
with rounds as (
    select application_id,
           sum(total_seconds) filter (status = 'A_Incomplete') / 86400 as days_waiting_for_documents,
           sum(total_seconds) filter (status = 'A_Validating') / 86400 as days_checking
    from {{ ref('fct_status_period') }}
    group by application_id
    having bool_or(status = 'A_Validating')
)

select
    least(a.times_incomplete, 4)                            as times_sent_back,   -- 4 means 4 or more
    count(*)                                                as applications,
    avg(coalesce(r.days_waiting_for_documents, 0))          as avg_days_waiting_for_documents,
    avg(r.days_checking)                                    as avg_days_checking,
    avg((a.outcome = 'loan granted')::int)                  as granted_share,
    avg((a.outcome = 'denied by the bank')::int)            as denied_share,
    avg((a.outcome = 'cancelled')::int)                     as cancelled_share
from rounds as r
join {{ ref('dim_application') }} as a on a.application_id = r.application_id
where a.outcome <> 'still open'
group by least(a.times_incomplete, 4)
