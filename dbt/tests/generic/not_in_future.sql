{#
    Custom generic test: dates/timestamps must not be later than "now"
    (plus an optional tolerance in days for clock skew / scheduled dates).

    Usage:
      - name: order_date
        data_tests:
          - not_in_future
          - not_in_future: {tolerance_days: 1}
#}
{% test not_in_future(model, column_name, tolerance_days=0) %}

select {{ column_name }} as future_value
from {{ model }}
where {{ column_name }} > dateadd(day, {{ tolerance_days }}, {{ dbt.current_timestamp() }})

{% endtest %}
