{{
    config(
        materialized = 'table',
        tags = ['marts', 'core', 'dimensions']
    )
}}

{#
    Calendar date dimension covering the full analytical range.
    Uses the dbt_date package for reliable, locale-aware date attributes.
    Extend fiscal_* columns here if your fiscal year differs from calendar year.
#}

with date_spine as (

    {{ date_spine_cte(
        start_date = "'" ~ var('first_date') ~ "'",
        end_date   = "dateadd(year, 2, current_date)"
    ) }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['date_day']) }} as date_key,

        date_day,

        -- day attributes
        day_of_week,
        day_of_week_name,
        day_of_week_name_short,
        day_of_month,
        day_of_year,
        is_weekend,
        not is_weekend                          as is_weekday,

        -- week attributes
        week_of_year,
        iso_week_start_date,
        iso_week_end_date,

        -- month attributes
        month_of_year,
        month_name,
        month_name_short,
        date_trunc('month', date_day)::date     as first_day_of_month,
        last_day(date_day)                      as last_day_of_month,

        -- quarter attributes
        quarter_of_year,
        date_trunc('quarter', date_day)::date   as first_day_of_quarter,

        -- year attributes
        year_number,
        date_trunc('year', date_day)::date      as first_day_of_year,

        -- fiscal (assumes fiscal year = calendar year; adjust offset as needed)
        fiscal_period_label,

        -- current period flags
        date_day = current_date                 as is_today,
        date_trunc('week',  date_day) =
            date_trunc('week', current_date)    as is_current_week,
        date_trunc('month', date_day) =
            date_trunc('month', current_date)   as is_current_month,
        date_trunc('quarter', date_day) =
            date_trunc('quarter', current_date) as is_current_quarter,
        year_number = date_part('year', current_date)
                                                as is_current_year

    from date_spine

)

select * from final
