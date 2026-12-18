-- One row per category. Mirrors TransformService.transform_dim_categories().

select
    category_id,
    store_id,
    coalesce(category_name, 'Category #' || category_id) as category_name,
    parent_category_id                                   as parent_id

from {{ ref('stg_shoper__categories') }}
