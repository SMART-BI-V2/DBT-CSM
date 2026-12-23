{{ config(duplicate_key=['npp_code', 'route_code', 'visit_date', 'customer_code'], distributed_by=['npp_code'], buckets=3) }}

-- Lịch tuyến bán hàng: mỗi dòng = một lượt KH nằm trên tuyến của NVBH vào một ngày (master_coverage_npp,
-- ngày viếng thăm = DateOfWeek; PostingDate của nguồn là mốc cuối tháng của lịch). Độ phủ =
-- COUNT(DISTINCT customer_code) theo tuyến / NVBH / tháng; so với fact_npp_sale_invoice để ra
-- tỉ lệ KH có đơn (strike rate). Tên/chức danh NVBH nằm ngay trên dòng (macro npp_sales_person_join).
select
  CAST(c.`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(c.`CoverageCode` AS VARCHAR(64)) as route_code,
  CAST(c.`VisitDate` AS DATE) as visit_date,
  CAST(c.`CustomerNo` AS VARCHAR(128)) as customer_code,
  CAST(c.`SalesPersonCode` AS VARCHAR(64)) as sales_person_code,
  {{ npp_sales_person_cols() }},
  {{ csm_period_columns('c.`VisitDate`') }},
  CAST(c.`CoverageName` AS VARCHAR(256)) as route_name,
  CAST(c.`CoverageRoute` AS VARCHAR(64)) as route_segment
from {{ ref('stg_npp__master_coverage') }} c
{{ npp_sales_person_join('c.`SourceCode`', 'c.`SalesPersonCode`') }}
