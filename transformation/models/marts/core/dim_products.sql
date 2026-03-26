{{
    config(
        materialized = 'table',
        tags = ['marts', 'core', 'dimensions']
    )
}}

{#
    Product dimension joining products with their active standard pricebook
    entries. When a product has multiple pricebook entries, the most recently
    modified active entry is used to avoid fan-out joins downstream.
#}

with products as (

    select * from {{ ref('stg_salesforce__product_2') }}
    where isdeleted = false
      and isarchived = false

),

pricebook_entries as (

    select * from {{ ref('stg_salesforce__pricebook_entry') }}
    where isdeleted  = false
      and isarchived = false
      and isactive   = true
      and usestandardprice = true

),

-- one row per product: take the latest active standard-price entry
latest_price as (

    select
        product2id,
        unitprice,
        pricebook2id,
        row_number() over (
            partition by product2id
            order by lastmodifieddate desc
        ) as rn
    from pricebook_entries

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['p.product_id']) }} as product_key,

        p.product_id,
        p.name              as product_name,
        p.productcode,
        p.stockkeepingunit,
        p.family            as product_family,
        p.type              as product_type,
        p.productclass,
        p.description,
        p.isactive,
        p.quantityunitofmeasure,
        p.displayurl,
        p.externalid,
        lp.unitprice        as standard_unit_price,
        lp.pricebook2id     as standard_pricebook_id,
        p.createddate,
        p.lastmodifieddate

    from products p
    left join latest_price lp
        on p.product_id = lp.product2id and lp.rn = 1

)

select * from final
