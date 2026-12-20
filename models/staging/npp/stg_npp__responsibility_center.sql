{{ config(tags=['staging']) }}

select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`Code`') }} as `Code`, `Name`
from {{ source('npp', 'responsibility_center_npp') }}
