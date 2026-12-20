{{ config(tags=['staging']) }}

select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`SalesPersonCode`') }} as `SalesPersonCode`,
  CAST(`KpiType` AS TINYINT) as `KpiType`, `KpiTypeName`, `PostingDate`, `PlanningKpi`, `ActualKpi`, `PercentKpi`
from {{ source('npp', 'kpi_npp') }}
