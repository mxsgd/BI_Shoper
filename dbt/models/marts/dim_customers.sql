-- One row per registered customer, with order roll-ups and an RFM score.
-- Mirrors TransformService.transform_dim_customers(). Guests (orders without customer_id) are not here.

with customers as (
    select * from {{ ref('stg_shoper__customers') }}
),

order_rollup as (
    select
        store_id,
        customer_id,
        min(ordered_at)  as first_order_date,
        max(ordered_at)  as last_order_date,
        count(*)         as total_orders,
        sum(order_total) as total_revenue
    from {{ ref('stg_shoper__orders') }}
    where customer_id is not null
    group by store_id, customer_id
),

joined as (
    select
        c.customer_id,
        c.store_id,
        r.first_order_date,
        r.last_order_date,
        coalesce(r.total_orders, 0)  as total_orders,
        coalesce(r.total_revenue, 0) as total_revenue,
        case when coalesce(r.total_orders, 0) <= 1 then 'new' else 'returning' end as customer_type
    from customers c
    left join order_rollup r
        on r.store_id = c.store_id and r.customer_id = c.customer_id
),

-- Quintiles per shop, not across shops. customer_id breaks ties so the score is deterministic.
rfm as (
    select
        store_id,
        customer_id,
        ntile(5) over (partition by store_id order by last_order_date, customer_id) as r,
        ntile(5) over (partition by store_id order by total_orders,    customer_id) as f,
        ntile(5) over (partition by store_id order by total_revenue,   customer_id) as m
    from joined
    where total_orders > 0
)

select
    j.*,
    rfm.r::text || rfm.f::text || rfm.m::text as rfm_score

from joined j
left join rfm
    on rfm.store_id = j.store_id and rfm.customer_id = j.customer_id
