-- DEPRECATED (kept for history, not built): Lab placeholder (CustomerID/AccountNumber renamed to id/name). Superseded by brnz_customers.
{{ config(enabled=false) }}

with source_data as (
    select * from {{ source('adventureworks', 'Customer') }}
),

transformed as (
    select
        CustomerID as id,
        AccountNumber as name,
        ModifiedDate as created_at,
        ModifiedDate as updated_at
    from source_data
)

select * from transformed 