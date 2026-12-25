-- Is the gap between slow and fast offers more than luck? Applications get a random speed group 200 times;
-- the gaps that appear by chance show how large a real gap has to be.
with applications as (
    select application_id, application_type, channel, amount_band, (outcome = 'cancelled')::int as is_cancelled
    from {{ ref('dim_application') }}
    where outcome <> 'still open' and first_offer_sent_at is not null
),

random_groups as (
    select repeat_no, application_type, channel, amount_band, hash(application_id, repeat_no) % 5 + 1 as random_fifth, is_cancelled
    from applications
    cross join generate_series(1, 200) as repeats(repeat_no)
),

per_group as (
    select repeat_no, application_type, channel, amount_band, random_fifth, count(*) as n, avg(is_cancelled) as cancelled_share
    from random_groups
    group by all
)

select
    repeat_no,
    sum(n * cancelled_share) filter (random_fifth = 5) / sum(n) filter (random_fifth = 5)
  - sum(n * cancelled_share) filter (random_fifth = 1) / sum(n) filter (random_fifth = 1) as gap_slowest_minus_fastest
from per_group
group by repeat_no
