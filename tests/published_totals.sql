{{ config(tags=['full_data']) }}
-- The log must hold exactly what its publisher reports: 31,509 applications, 1,202,267 events, 42,995 offers.
select *
from (
    select count(distinct application_id) as applications, count(*) as events,
           count(*) filter (activity = 'O_Create Offer') as offers
    from read_parquet('{{ var("events_path") }}')
)
where applications <> 31509 or events <> 1202267 or offers <> 42995
