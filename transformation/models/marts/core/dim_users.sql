{{
    config(
        materialized = 'table',
        tags = ['marts', 'core', 'dimensions']
    )
}}

with users as (

    select * from {{ ref('stg_salesforce__user') }}

),

user_roles as (

    select
        user_role_id,
        name         as role_name,
        parentroleid as parent_role_id
    from {{ ref('stg_salesforce__user_role') }}

),

parent_roles as (

    select
        user_role_id,
        name as parent_role_name
    from {{ ref('stg_salesforce__user_role') }}

),

managers as (

    select
        user_id,
        firstname || ' ' || lastname as manager_full_name
    from {{ ref('stg_salesforce__user') }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['u.user_id']) }} as user_key,

        u.user_id,
        u.username,
        u.firstname,
        u.lastname,
        u.firstname || ' ' || u.lastname    as full_name,
        u.email,
        u.title,
        u.department,
        u.division,
        u.companyname,
        u.phone,
        u.mobilephone,
        u.alias,
        u.isactive,
        u.usertype,
        u.usersubtype,
        u.employeenumber,
        u.managerid                         as manager_user_id,
        mgr.manager_full_name,
        u.userroleid                        as user_role_id,
        rol.role_name,
        par.parent_role_name,
        u.profileid,
        u.localesidkey,
        u.timezonesidkey,
        u.languagelocalekey,
        u.lastlogindate,
        u.createddate,
        u.lastmodifieddate

    from users u
    left join user_roles rol  on u.userroleid    = rol.user_role_id
    left join parent_roles par on rol.parent_role_id = par.user_role_id
    left join managers mgr    on u.managerid     = mgr.user_id

)

select * from final
