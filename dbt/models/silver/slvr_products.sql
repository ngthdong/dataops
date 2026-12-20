-- Silver: conformed product entity with its subcategory and category.
with products as (
    select * from {{ ref('brnz_products') }}
),

subcategories as (
    select * from {{ ref('brnz_product_subcategories') }}
),

categories as (
    select * from {{ ref('brnz_product_categories') }}
)

select
    p.product_id,
    p.product_name,
    p.product_number,
    coalesce(p.color, 'N/A') as color,
    p.standard_cost,
    p.list_price,
    p.list_price - p.standard_cost as unit_margin,
    coalesce(p.size, 'N/A') as size,
    coalesce(p.weight, 0) as weight,
    p.product_line,
    p.product_class,
    p.product_style,
    p.subcategory_id,
    coalesce(s.subcategory_name, 'Uncategorized') as subcategory_name,
    s.category_id,
    coalesce(c.category_name, 'Uncategorized') as category_name,
    p.sell_start_date,
    p.sell_end_date,
    p.discontinued_date,
    case
        when p.discontinued_date is not null or p.sell_end_date is not null then 0
        else 1
    end as is_active,
    p.modified_date as last_modified_date
from products as p
left join subcategories as s
    on p.subcategory_id = s.subcategory_id
left join categories as c
    on s.category_id = c.category_id
