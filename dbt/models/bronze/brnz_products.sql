-- Bronze: Production.Product, one row per product (all products, active or not;
-- the "discontinued" business rule is applied in silver).
with source as (
    select * from {{ source('adventureworks_production', 'Product') }}
)

select
    productid as product_id,
    trim(name) as product_name,
    upper(trim(productnumber)) as product_number,
    nullif(trim(color), '') as color,
    cast(listprice as decimal(19, 4)) as list_price,
    cast(standardcost as decimal(19, 4)) as standard_cost,
    nullif(trim(size), '') as size,
    cast(weight as decimal(10, 2)) as weight,
    productsubcategoryid as subcategory_id,
    upper(nullif(trim(productline), '')) as product_line,
    upper(nullif(trim([class]), '')) as product_class,
    upper(nullif(trim(style), '')) as product_style,
    cast(sellstartdate as date) as sell_start_date,
    cast(sellenddate as date) as sell_end_date,
    cast(discontinueddate as date) as discontinued_date,
    cast(modifieddate as datetime2) as modified_date
from source
