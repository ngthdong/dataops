-- Bronze: Production.ProductCategory.
with source as (
    select * from {{ source('adventureworks_production', 'ProductCategory') }}
)

select
    productcategoryid as category_id,
    trim(name) as category_name,
    cast(modifieddate as datetime2) as modified_date
from source
