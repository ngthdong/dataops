-- Bronze: Production.ProductSubcategory.
with source as (
    select * from {{ source('adventureworks_production', 'ProductSubcategory') }}
)

select
    productsubcategoryid as subcategory_id,
    productcategoryid as category_id,
    trim(name) as subcategory_name,
    cast(modifieddate as datetime2) as modified_date
from source
