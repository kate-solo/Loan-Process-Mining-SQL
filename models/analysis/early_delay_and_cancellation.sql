-- Do customers walk away because the bank was slow with the offer? Looks only at the wait BEFORE the offer, because
-- the total duration is a trap: a silent customer is cancelled after 30 days, so cancelled files are always "slow".
-- Speed is ranked among similar applications (same product, channel and amount), then the groups are averaged.
with ranked as (
    select
        application_type, channel, amount_band,
        days_to_first_offer,
        (outcome = 'cancelled')::int as is_cancelled,
        ntile(5) over (partition by application_type, channel, amount_band order by days_to_first_offer, application_id) as speed_fifth
    from {{ ref('dim_application') }}
    where outcome <> 'still open' and first_offer_sent_at is not null
),

groups as (
    select application_type, channel, amount_band, speed_fifth,
           count(*) as n, avg(is_cancelled) as cancelled_share, median(days_to_first_offer) as median_days
    from ranked
    group by all
),

weighted as (
    select *, sum(n) over (partition by application_type, channel, amount_band) / sum(n) over () as weight
    from groups
)

select
    speed_fifth,                                                              -- 1 = fastest offer, 5 = slowest
    sum(n)                                                                    as applications,
    sum(weight * median_days) / sum(weight)                                   as typical_days_to_offer,
    sum(weight * cancelled_share) / sum(weight)                               as cancelled_share,
    sqrt(sum(weight ^ 2 * cancelled_share * (1 - cancelled_share) / n)) / sum(weight) as standard_error
from weighted
group by speed_fifth
