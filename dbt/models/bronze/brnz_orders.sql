-- Bronze: Sales.SalesOrderHeader, one row per sales order.
with source as (
    select * from {{ source('adventureworks', 'SalesOrderHeader') }}
)

select
    salesorderid as order_id,
    upper(trim(salesordernumber)) as order_number,
    nullif(trim(purchaseordernumber), '') as purchase_order_number,
    customerid as customer_id,
    salespersonid as sales_person_id,
    territoryid as territory_id,
    cast(orderdate as date) as order_date,
    cast(duedate as date) as due_date,
    cast(shipdate as date) as ship_date,
    status,
    cast(onlineorderflag as int) as online_order_flag,
    cast(subtotal as decimal(19, 4)) as subtotal,
    cast(taxamt as decimal(19, 4)) as tax_amount,
    cast(freight as decimal(19, 4)) as freight,
    cast(totaldue as decimal(19, 4)) as total_amount,
    cast(modifieddate as datetime2) as modified_date
from source
