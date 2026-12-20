{{ config(duplicate_key=['npp_code', 'route_code', 'visit_date', 'customer_code'], distributed_by=['npp_code'], buckets=3) }}

-- Lịch tuyến bán hàng: mỗi dòng = một lượt KH nằm trên tuyến của NVBH vào một ngày (master_coverage_npp,
-- ngày viếng thăm = DateOfWeek; PostingDate của nguồn là mốc cuối tháng của lịch). Độ phủ =
-- COUNT(DISTINCT customer_code) theo tuyến / NVBH / tháng; so với fact_npp_sale_invoice để ra
-- tỉ lệ KH có đơn (strike rate).
select
  CAST(`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(`CoverageCode` AS VARCHAR(64)) as route_code,
  CAST(`VisitDate` AS DATE) as visit_date,
  CAST(`CustomerNo` AS VARCHAR(128)) as customer_code,
  CAST(`SalesPersonCode` AS VARCHAR(64)) as sales_person_code,
  {{ csm_period_columns('`VisitDate`') }},
  CAST(`CoverageName` AS VARCHAR(256)) as route_name,
  CAST(`CoverageRoute` AS VARCHAR(64)) as route_segment
from {{ ref('stg_npp__master_coverage') }}
