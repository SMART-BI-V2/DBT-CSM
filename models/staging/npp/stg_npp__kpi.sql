{{ config(tags=['staging']) }}

-- SalesPersonName / SalesPersonRegency có sẵn trên dòng nguồn (23/12/2026: 4.844/6.210 dòng có tên) ⇒
-- đưa thẳng xuống fact, dòng thiếu thì tra danh mục NVBH (macro npp_sales_person_join).
select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`SalesPersonCode`') }} as `SalesPersonCode`,
  nullif(TRIM(`SalesPersonName`), '') as `SalesPersonName`, nullif(TRIM(`SalesPersonRegency`), '') as `SalesPersonRegency`,
  CAST(`KpiType` AS TINYINT) as `KpiType`, `KpiTypeName`, `PostingDate`, `PlanningKpi`, `ActualKpi`, `PercentKpi`
from {{ source('npp', 'kpi_npp') }}
