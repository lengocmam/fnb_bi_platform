{% macro safe_divide(numerator, denominator, decimals=1) %}
    round( ({{ numerator }})::numeric / nullif(({{ denominator }}), 0), {{ decimals }} )
{% endmacro %}
