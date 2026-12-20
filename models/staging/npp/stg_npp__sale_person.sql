{{ config(tags=['staging']) }}

select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`Code`') }} as `Code`, `Name`,
  nullif({{ csm_code('`PositionCode`') }}, '') as `PositionCode`
from {{ source('npp', 'sale_person_npp') }}
