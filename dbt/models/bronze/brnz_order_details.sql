-- Bronze: Sales.SalesOrderDetail, one row per order line item.
with source as (
    select * from {{ source('adventureworks', 'SalesOrderDetail') }}
)

select
    salesorderdetailid as order_detail_id,
    salesorderid as order_id,
    productid as product_id,
    specialofferid as special_offer_id,
    nullif(trim(carriertrackingnumber), '') as carrier_tracking_number,
    orderqty as quantity,
    cast(unitprice as decimal(19, 4)) as unit_price,
    cast(unitpricediscount as decimal(19, 4)) as unit_price_discount,
    cast(linetotal as decimal(38, 6)) as line_total,
    cast(modifieddate as datetime2) as modified_date
from source
