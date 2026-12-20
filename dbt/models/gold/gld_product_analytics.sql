-- Gold: product sales ranking mart - every product with its sales totals and
-- a performance tier.
with products as (
    select * from {{ ref('slvr_products') }}
),

performance as (
    select * from {{ ref('slvr_product_performance') }}
)

select
    p.product_id,
    p.product_name,
    p.product_number,
    p.category_name,
    p.subcategory_name,
    p.color,
    p.list_price,
    p.is_active,
    coalesce(pf.times_ordered, 0) as times_ordered,
    coalesce(pf.total_quantity_sold, 0) as total_quantity_sold,
    coalesce(pf.total_revenue, 0) as total_revenue,
    coalesce(pf.avg_selling_price, 0) as avg_selling_price,
    case
        when pf.total_revenue >= 100000 then 'Top Seller'
        when pf.total_revenue >= 50000 then 'Good Seller'
        when pf.total_revenue > 0 then 'Low Seller'
        else 'No Sales'
    end as product_performance
from products as p
left join performance as pf
    on p.product_id = pf.product_id
