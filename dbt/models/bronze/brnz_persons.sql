-- Bronze: Person.Person, one row per person (1:1 with the source table).
with source as (
    select * from {{ source('adventureworks_person', 'Person') }}
)

select
    businessentityid as person_id,
    upper(trim(persontype)) as person_type,
    nullif(trim(title), '') as title,
    trim(firstname) as first_name,
    nullif(trim(middlename), '') as middle_name,
    trim(lastname) as last_name,
    nullif(trim(suffix), '') as suffix,
    emailpromotion as email_promotion,
    cast(modifieddate as datetime2) as modified_date
from source
