{{ config(tags=['staging']) }}

select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`CoverageCode`') }} as `CoverageCode`,
  `CoverageName`, {{ csm_trim('`CoverageRoute`') }} as `CoverageRoute`,
  {{ csm_code('`SalesPersonCode`') }} as `SalesPersonCode`, {{ csm_code('`CustomerNo`') }} as `CustomerNo`,
  CAST(`DateOfWeek` AS DATE) as `VisitDate`
from {{ source('npp', 'master_coverage_npp') }}
