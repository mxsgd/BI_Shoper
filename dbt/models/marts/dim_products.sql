-- One row per product. Mirrors TransformService.transform_dim_products().
-- Prices come from the base variant in product_stocks, falling back to the stock JSON on the product.

with products as (
    select * from {{ ref('stg_shoper__products') }}
),

producers as (
    select * from {{ ref('stg_shoper__producers') }}
),

base_stocks as (
    select * from {{ ref('stg_shoper__product_stocks') }}
    where is_base_variant
)

select
    p.product_id,
    p.store_id,
    coalesce(p.product_name, 'Product #' || p.product_id) as product_name,
    p.category_id,
    pr.producer_name                                       as brand,
    coalesce(s.cost_price, p.stock_price_wholesale)        as cost_price,
    coalesce(s.price, p.stock_price)                       as retail_price,
    coalesce(p.is_active, true)                            as is_active

from products p
left join producers pr
    on pr.store_id = p.store_id and pr.producer_id = p.producer_id
left join base_stocks s
    on s.store_id = p.store_id and s.product_id = p.product_id
