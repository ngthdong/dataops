{#
    Custom generic test: dates must fall inside [min_date, max_date].
    max_date defaults to today. NULLs are ignored.

    Usage:
      - name: order_date
        data_tests:
          - date_in_range:
              min_date: '2011-01-01'
#}
{% test date_in_range(model, column_name, min_date, max_date=none) %}

select {{ column_name }} as out_of_range_value
from {{ model }}
where {{ column_name }} is not null
  and (
      {{ column_name }} < cast('{{ min_date }}' as date)
      or {{ column_name }} > {% if max_date %}cast('{{ max_date }}' as date){% else %}{{ dbt.current_timestamp() }}{% endif %}
  )

{% endtest %}
