{{ config(tags=['staging']) }}

select `RowID`, {{ csm_code('`Code`') }} as `Code`, `Name`, `ShortName`,
  nullif({{ csm_code('`CSMNCustomerNo`') }}, '') as `CSMNCustomerNo`,
  {{ csm_code('`ASMCode`') }} as `ASMCode`, {{ csm_code('`AMCode`') }} as `AMCode`,
  {{ csm_trim('`Area`') }} as `Area`, {{ csm_trim('`Territory`') }} as `Territory`
from {{ source('npp', 'source_code_npp') }}
