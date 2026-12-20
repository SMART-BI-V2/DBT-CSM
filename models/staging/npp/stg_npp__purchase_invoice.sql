{{ config(tags=['staging']) }}

select `RowID`, {{ csm_code('`SourceCode`') }} as `SourceCode`,
  `DocumentNo`, `PostingDate`, {{ csm_code('`VendorNo`') }} as `VendorNo`, {{ csm_code('`ItemNo`') }} as `ItemNo`,
  `Quantity`, `Amount`, `VATAmount`
from {{ source('npp', 'purchase_invoice_npp') }}
