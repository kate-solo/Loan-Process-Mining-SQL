"""Cut 300 applications out of the log so the pipeline can run in CI. New ids, no employee ids, no offer terms."""
import pathlib

import duckdb

DATA = pathlib.Path(__file__).resolve().parents[1] / "data"
con = duckdb.connect()
con.execute(f"""create table picked as
    select application_id, 'S' || lpad(row_number() over (order by hash(application_id))::varchar, 4, '0') as new_id
    from read_parquet('{DATA}/applications.parquet') order by hash(application_id) limit 300""")
con.execute(f"""copy (
    select new_id as application_id, application_type, loan_goal, requested_amount
    from read_parquet('{DATA}/applications.parquet') join picked using (application_id) order by 1
) to '{DATA}/sample/applications.parquet' (compression zstd)""")
con.execute(f"""copy (
    select new_id as application_id, event_no, new_id || '-' || event_no as event_id,
           case when offer_id is not null or activity = 'O_Create Offer'
                then new_id || '-offer-' || dense_rank() over (partition by new_id order by coalesce(offer_id, event_id)) end as offer_id,
           activity, transition, event_at, case when resource = 'User_1' then 'User_1' else 'employee' end as resource
    from read_parquet('{DATA}/events.parquet') join picked using (application_id) order by 1, 2
) to '{DATA}/sample/events.parquet' (compression zstd)""")
