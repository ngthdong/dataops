{#
    Custom generic test: every value of the column must be > 0
    (or >= 0 with allow_zero=true). NULLs are ignored - combine with not_null.

    Usage:
      - name: line_total
        data_tests:
          - positive_value
          - positive_value: {allow_zero: true}
#}
{% test positive_value(model, column_name, allow_zero=false) %}

select {{ column_name }} as invalid_value
from {{ model }}
where {{ column_name }} is not null
  and {{ column_name }} {{ '<' if allow_zero else '<=' }} 0

{% endtest %}
