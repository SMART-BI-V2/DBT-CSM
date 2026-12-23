{#- NVBH của NPP: tên/chức danh đưa THẲNG xuống dòng fact (không có dim NVBH riêng — sale_person_npp
    ngoài Name + PositionCode không còn thông tin gì). Một NVBH có thể làm cho nhiều NPP ⇒ tra theo MÃ
    NVBH: ưu tiên dòng đăng ký cùng NPP với dòng fact (sp_npp); NPP chưa đăng ký mã đó thì lấy dòng ghi
    nhận gần nhất của mã (sp_any — RowID lớn nhất, nguồn không có SystemDate). NPP luôn là npp_code của
    chính dòng fact. Cách dùng: {{ npp_sales_person_join(...) }} viết sau FROM/JOIN của model (2 tham số
    là biểu thức cột mã NPP và mã NVBH, vd 'x.`SourceCode`'), rồi {{ npp_sales_person_cols() }} trong SELECT. -#}
{% macro npp_sales_person_join(npp_col, code_col) %}
left join (
  select `SourceCode` as npp_code, `Code` as sales_person_code,
         max(nullif(`Name`, '')) as sales_person_name, max(`PositionCode`) as sales_person_position_code
  from {{ ref('stg_npp__sale_person') }}
  where `Code` is not null and `Code` <> ''
  group by 1, 2
) sp_npp on sp_npp.sales_person_code = {{ code_col }} and sp_npp.npp_code = {{ npp_col }}
left join (
  select sales_person_code, sales_person_name, sales_person_position_code
  from (
    select `Code` as sales_person_code, nullif(`Name`, '') as sales_person_name,
           `PositionCode` as sales_person_position_code,
           row_number() over (partition by `Code` order by CAST(`RowID` AS BIGINT) desc) as rn
    from {{ ref('stg_npp__sale_person') }}
    where `Code` is not null and `Code` <> ''
  ) t
  where rn = 1
) sp_any on sp_any.sales_person_code = {{ code_col }}
{% endmacro %}

{% macro npp_sales_person_cols() %}
CAST(coalesce(sp_npp.sales_person_name, sp_any.sales_person_name) AS VARCHAR(512)) as sales_person_name,
CAST(coalesce(sp_npp.sales_person_position_code, sp_any.sales_person_position_code) AS VARCHAR(64)) as sales_person_position_code
{% endmacro %}
