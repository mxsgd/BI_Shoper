-- One row per order line. Mirrors TransformService.transform_fact_order_items().
-- A full rebuild (table), so lines that disappeared from RAW on re-sync disappear here too -
-- the Python transform needs an extra DELETE for that.

with items as (
    select * from {{ ref('stg_shoper__order_items') }}
),

orders as (
    select * from {{ ref('stg_shoper__orders') }}
),

products as (
    select * from {{ ref('stg_shoper__products') }}
),

taxes as (
    select * from {{ ref('stg_shoper__taxes') }}
),

priced as (
    select
        i.*,
        o.ordered_at,
        p.category_id,
        -- product's tax rate, else the rate on the line, else Polish standard VAT
        1 + coalesce(t.tax_rate_pct, nullif(i.tax_rate_pct, 0), 23) / 100.0 as vat_factor
    from items i
    join orders o
        on o.store_id = i.store_id and o.order_id = i.order_id
    left join products p
        on p.store_id = i.store_id and p.product_id = i.product_id
    left join taxes t
        on t.store_id = p.store_id and t.tax_id = p.tax_id
)

select
    order_item_id,
    store_id,
    order_id,
    product_id,
    category_id,
    quantity::int                             as quantity,
    price                                     as unit_price_gross,
    price / vat_factor                        as unit_price_net,
    price * discount_pct / 100.0              as discount_value,
    price * quantity                          as total_gross,
    price * quantity / vat_factor             as total_net,
    coalesce(ordered_at, '1970-01-01'::timestamp) as order_date

from priced
