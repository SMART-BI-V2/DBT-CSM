{{ config(tags=['staging']) }}

select {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`Code`') }} as `Code`, `Description`
from {{ source('npp', 'customer_template_npp') }}
