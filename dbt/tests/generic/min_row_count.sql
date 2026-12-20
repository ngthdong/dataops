{#
    Custom generic test (data-quality / completeness): the model must contain
    at least `min_rows` rows. Protects marts from silently becoming empty.

    Usage (model level):
      data_tests:
        - min_row_count: {min_rows: 100}
#}
{% test min_row_count(model, min_rows=1) %}

select row_count
from (
    select count(*) as row_count from {{ model }}
) as counted
where row_count < {{ min_rows }}

{% endtest %}
