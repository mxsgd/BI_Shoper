-- CORE timestamps are timestamptz; the mart keeps the source's tz-less timestamps.
{{ symmetric_diff(
    "select store_id, customer_id, first_order_date, last_order_date, total_orders,
            total_revenue::numeric(12,2), customer_type, rfm_score
     from " ~ ref('dim_customers'),
    "select store_id, customer_id, first_order_date::timestamp, last_order_date::timestamp, total_orders,
            total_revenue, customer_type, rfm_score
     from " ~ source('core', 'dim_customers')
) }}
