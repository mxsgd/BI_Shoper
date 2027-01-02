{#
    Rows that are in one query but not the other, in either direction. Returns nothing when both
    queries produce the same set of rows - which is what a dbt test needs to pass. Used by the
    parity tests to compare a mart with the CORE table TransformService builds.
#}
{% macro symmetric_diff(left_sql, right_sql) %}
(
    select 'only in dbt' as side, * from ({{ left_sql }}) l
    except
    select 'only in dbt', * from ({{ right_sql }}) r
)
union all
(
    select 'only in core' as side, * from ({{ right_sql }}) r
    except
    select 'only in core', * from ({{ left_sql }}) l
)
{% endmacro %}
