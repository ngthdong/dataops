-- Business rule: the value segment must match the configured lifetime-value
-- thresholds (vars high_value_customer_threshold / medium_value_customer_threshold).
select
    customer_id,
    lifetime_value,
    customer_segment
from {{ ref('gld_customer_analytics') }}
where
    (customer_segment = 'High Value' and lifetime_value < {{ var('high_value_customer_threshold') }})
    or (
        customer_segment = 'Medium Value'
        and (
            lifetime_value < {{ var('medium_value_customer_threshold') }}
            or lifetime_value >= {{ var('high_value_customer_threshold') }}
        )
    )
    or (customer_segment = 'Low Value' and lifetime_value >= {{ var('medium_value_customer_threshold') }})
