{{ config(tags=['staging']) }}

select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`SalesPersonCode`') }} as `SalesPersonCode`,
  CAST(`KpiType` AS TINYINT) as `KpiType`, `PostingDate`, `KpiValue`
from {{ source('npp', 'master_kpi_npp') }}
