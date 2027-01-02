-- dbt mart = CORE table built by TransformService from the same RAW rows.
{{ symmetric_diff(
    "select store_id, category_id, category_name, parent_id from " ~ ref('dim_categories'),
    "select store_id, category_id, category_name, parent_id from " ~ source('core', 'dim_categories')
) }}
