{{ config(tags=['staging']) }}

-- SalePersonCode gần như luôn NULL ⇒ NVBH lấy SalesPersonCode, chỉ dùng SalePersonCode khi cột kia trống.
-- CustomerPriceGroup NULL toàn bộ ⇒ không lấy.
select `RowID`, {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_trim('CAST(`DocumentType` AS VARCHAR(16))') }} as `DocumentType`,
  `DocumentNo`, `PostingDate`, {{ csm_code('`CustomerNo`') }} as `CustomerNo`, {{ csm_code('`ItemNo`') }} as `ItemNo`,
  coalesce(nullif({{ csm_code('`SalesPersonCode`') }}, ''), nullif({{ csm_code('`SalePersonCode`') }}, '')) as `SalesPersonCode`,
  {{ csm_code('`ResponsibilityCenter`') }} as `ResponsibilityCenter`,
  `Quantity`, `Amount`, `VATBaseAmount`, `VATAmount`, `LineDiscountAmount`
from {{ source('npp', 'sale_invoice_npp') }}
