-- Bronze: Sales.SalesTerritory.
with source as (
    select * from {{ source('adventureworks', 'SalesTerritory') }}
)

select
    territoryid as territory_id,
    trim(name) as territory_name,
    upper(trim(countryregioncode)) as country_region_code,
    trim([group]) as territory_group,
    cast(modifieddate as datetime2) as modified_date
from source
