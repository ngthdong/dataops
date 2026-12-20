-- Bronze: Sales.Customer, one row per customer (1:1 with the source table).
-- Person names are joined in silver (slvr_customers), not here.
with source as (
    select * from {{ source('adventureworks', 'Customer') }}
)

select
    customerid as customer_id,
    personid as person_id,
    storeid as store_id,
    territoryid as territory_id,
    upper(trim(accountnumber)) as account_number,
    cast(modifieddate as datetime2) as modified_date
from source
