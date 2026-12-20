-- Silver: conformed customer entity.
-- Joins customers with their person record and territory, and derives the
-- customer type (individual vs. store) and a display name.
with customers as (
    select * from {{ ref('brnz_customers') }}
),

persons as (
    select * from {{ ref('brnz_persons') }}
),

territories as (
    select * from {{ ref('brnz_territories') }}
)

select
    c.customer_id,
    c.account_number,
    c.person_id,
    c.store_id,
    case
        when c.store_id is not null then 'Store'
        else 'Individual'
    end as customer_type,
    coalesce(p.first_name, 'Unknown') as first_name,
    coalesce(p.last_name, 'Unknown') as last_name,
    case
        when p.person_id is null then 'Unknown'
        else concat(p.first_name, ' ', p.last_name)
    end as full_name,
    p.email_promotion,
    case
        when p.email_promotion > 0 then 1
        else 0
    end as accepts_email_marketing,
    c.territory_id,
    t.territory_name,
    t.country_region_code,
    t.territory_group,
    c.modified_date as last_modified_date
from customers as c
left join persons as p
    on c.person_id = p.person_id
left join territories as t
    on c.territory_id = t.territory_id
