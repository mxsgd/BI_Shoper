{{ symmetric_diff(
    "select store_id, order_item_id, order_id, product_id, category_id, quantity,
            unit_price_gross::numeric(12,2), unit_price_net::numeric(12,2), discount_value::numeric(12,2),
            total_gross::numeric(12,2), total_net::numeric(12,2), order_date
     from " ~ ref('fact_order_items'),
    "select store_id, order_item_id, order_id, product_id, category_id, quantity,
            unit_price_gross, unit_price_net, discount_value,
            total_gross, total_net, order_date::timestamp
     from " ~ source('core', 'fact_order_items')
) }}
