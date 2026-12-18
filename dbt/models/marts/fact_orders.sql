-- One row per order. Mirrors TransformService.transform_fact_orders(), but incremental:
-- the first run (or --full-refresh) builds every order, later runs only re-process orders
-- whose RAW row changed recently, and delete+insert swaps them in by (store_id, order_id).
-- delete+insert works on every Postgres version; 'merge' needs Postgres 15+.

{{ config(
    materialized='incremental',
    unique_key=['store_id', 'order_id'],
    incremental_strategy='delete+insert',
    on_schema_change='append_new_columns'
) }}

with orders as (

    select * from {{ ref('stg_shoper__orders') }}

    {% if is_incremental() %}
    -- TODO(you): keep only the orders that changed since the last run.
    --   * {{ this }} is this table as it stands now; source_updated_at (selected below) is the
    --     newest RAW timestamp of each order already in it.
    --   * updated_at is NULL until a row's first re-sync, so compare coalesce(updated_at, loaded_at).
    --   * take a lookback window off the watermark, so a sync still writing during the last run is not missed.
    --   * {{ this }} is empty after a failed first run: guard max() against NULL.
    {% endif %}

),

statuses as (
    select * from {{ ref('stg_shoper__statuses') }}
),

-- Net value per order from its lines. Uses the line's own VAT rate (else 23%), like the Python
-- transform - fact_order_items prefers the product's tax rate, so the two can differ slightly.
items_net as (
    select
        store_id,
        order_id,
        sum(price * quantity / (1 + coalesce(nullif(tax_rate_pct, 0), 23) / 100.0)) as total_net
    from {{ ref('stg_shoper__order_items') }}
    group by store_id, order_id
),

-- Purchase cost per order: base-variant buying price x quantity. A separate CTE from items_net,
-- because the stock join could fan out lines and would then inflate the net value too.
items_cost as (
    select
        i.store_id,
        i.order_id,
        sum(coalesce(s.cost_price, 0) * i.quantity) as total_cost
    from {{ ref('stg_shoper__order_items') }} i
    left join {{ ref('stg_shoper__product_stocks') }} s
        on s.store_id = i.store_id and s.product_id = i.product_id and s.is_base_variant
    group by i.store_id, i.order_id
)

select
    o.order_id,
    o.store_id,
    o.customer_id,
    coalesce(o.ordered_at, '1970-01-01'::timestamp)          as order_date,
    case when o.is_paid then o.status_changed_at end         as payment_date,
    coalesce(st.status_name, 'Status #' || o.status_id)      as order_status,
    case when o.is_paid then 'paid' else 'unpaid' end        as payment_status,

    o.order_total                                            as gross_value,
    coalesce(n.total_net, o.order_total)                     as net_value,
    o.order_total - coalesce(n.total_net, o.order_total)     as tax_value,
    o.shipping_cost                                          as shipping_value,
    -- The API sends discounts as percentages; CORE stores this sum as fact_orders.discount_value.
    greatest(o.discount_client_pct + o.discount_group_pct
             + o.discount_levels_pct + o.discount_code_pct, 0) as discount_pct_total,
    -- Purchase cost of the lines. CORE stores this in fact_orders.margin_value, which despite
    -- the name is the cost, not gross - cost.
    coalesce(c.total_cost, 0)                                as cost_value,

    coalesce(o.items_count, 0)                               as items_count,
    case o.origin_code
        when 0 then 'shop'
        when 1 then 'facebook'
        when 2 then 'mobile'
        when 3 then 'allegro'
        when 4 then 'webapi'
        when 5 then 'panel'
        when 6 then 'admin'
        when 8 then 'google'
        else 'other'
    end                                                      as source_channel,
    o.promo_code                                             as campaign,

    -- incremental watermark: newest RAW timestamp of this order
    coalesce(o.updated_at, o.loaded_at)                      as source_updated_at

from orders o
left join statuses st
    on st.store_id = o.store_id and st.status_id = o.status_id
left join items_net n
    on n.store_id = o.store_id and n.order_id = o.order_id
left join items_cost c
    on c.store_id = o.store_id and c.order_id = o.order_id
