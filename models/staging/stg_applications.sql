-- One row per loan application, as filed by the customer.
select application_id, application_type, loan_goal, requested_amount
from read_parquet('{{ var("applications_path") }}')
