{{ config(duplicate_key=['npp_code', 'sales_person_code', 'period_from'], distributed_by=['npp_code']) }}

-- KPI NVBH theo tháng × loại chỉ tiêu KpiType 0–4 (tên đầy đủ ở kpi_type_name: 0 = doanh số sell-in
-- có VAT, 1 = doanh số sell-out có VAT, 2 = độ phủ, 3 = đơn hàng, 4 = điểm mới). Nguồn chính kpi_npp
-- (kế hoạch + thực hiện + %); master_kpi_npp chỉ để đối chiếu chỉ tiêu giao (11/2026: 40/560 dòng
-- PlanningKpi ≠ KpiValue) ⇒ master_kpi_value + cờ is_plan_mismatch. Dữ liệu 20/12/2026 chỉ có 2026-01..11.
-- Tên/chức danh NVBH nằm ngay trên dòng: lấy SalesPersonName/SalesPersonRegency của chính dòng nguồn
-- (23/12/2026: 4.844/6.210 dòng có tên), dòng thiếu thì tra danh mục NVBH (macro npp_sales_person_join).
with mk as (
  select `SourceCode`, `SalesPersonCode`, `KpiType`, CAST(DATE_TRUNC(`PostingDate`, 'month') AS DATE) as m,
    sum(`KpiValue`) as kpi_value
  from {{ ref('stg_npp__master_kpi') }}
  group by 1, 2, 3, 4
)
select
  CAST(k.`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(k.`SalesPersonCode` AS VARCHAR(64)) as sales_person_code,
  {{ csm_period_columns('k.`PostingDate`') }},
  CAST(coalesce(k.`SalesPersonName`, sp_npp.sales_person_name, sp_any.sales_person_name) AS VARCHAR(512)) as sales_person_name,
  CAST(coalesce(k.`SalesPersonRegency`, sp_npp.sales_person_position_code, sp_any.sales_person_position_code) AS VARCHAR(64)) as sales_person_position_code,
  CAST(k.`KpiType` AS TINYINT) as kpi_type,
  CAST(k.`KpiTypeName` AS VARCHAR(128)) as kpi_type_name,
  CAST(k.`PlanningKpi` AS DECIMAL(18,3)) as planning_kpi,
  CAST(k.`ActualKpi` AS DECIMAL(18,3)) as actual_kpi,
  CAST(k.`PercentKpi` AS DECIMAL(18,4)) as percent_kpi,
  CAST(mk.kpi_value AS DECIMAL(18,3)) as master_kpi_value,
  CAST(case when mk.kpi_value is not null and abs(coalesce(k.`PlanningKpi`, 0) - mk.kpi_value) >= 0.001
            then 1 else 0 end AS TINYINT) as is_plan_mismatch
from {{ ref('stg_npp__kpi') }} k
left join mk on mk.`SourceCode` = k.`SourceCode` and mk.`SalesPersonCode` = k.`SalesPersonCode`
  and mk.`KpiType` <=> k.`KpiType` and mk.m = CAST(DATE_TRUNC(k.`PostingDate`, 'month') AS DATE)
{{ npp_sales_person_join('k.`SourceCode`', 'k.`SalesPersonCode`') }}
