-- Two columns are renamed in the mart to say what they hold:
-- discount_pct_total = CORE discount_value, cost_value = CORE margin_value.
{{ symmetric_diff(
    "select store_id, order_id, customer_id, order_date, payment_date, order_status, payment_status,
            gross_value::numeric(12,2), net_value::numeric(12,2), tax_value::numeric(12,2),
            shipping_value::numeric(12,2), discount_pct_total::numeric(12,2), cost_value::numeric(12,2),
            items_count, source_channel, campaign
     from " ~ ref('fact_orders'),
    "select store_id, order_id, customer_id, order_date::timestamp, payment_date::timestamp, order_status, payment_status,
            gross_value, net_value, tax_value,
            shipping_value, discount_value, margin_value,
            items_count, source_channel, campaign
     from " ~ source('core', 'fact_orders')
) }}
