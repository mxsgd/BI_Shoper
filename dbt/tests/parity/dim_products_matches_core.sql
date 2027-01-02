-- CORE stores money as numeric(12,2), so the mart side is cast the same way before comparing.
{{ symmetric_diff(
    "select store_id, product_id, product_name, category_id, brand,
            cost_price::numeric(12,2), retail_price::numeric(12,2), is_active
     from " ~ ref('dim_products'),
    "select store_id, product_id, product_name, category_id, brand,
            cost_price, retail_price, is_active
     from " ~ source('core', 'dim_products')
) }}
