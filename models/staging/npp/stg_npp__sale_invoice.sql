{{ config(tags=['staging']) }}

-- SalePersonCode gần như luôn NULL ⇒ NVBH lấy SalesPersonCode, chỉ dùng SalePersonCode khi cột kia trống.
-- CustomerPriceGroup NULL toàn bộ ⇒ không lấy.
-- CampaignNo (có trong nguồn từ lần nạp lại 22/12/2026): mã CTKM ERP gắn trên từng dòng bán. Kiểm 23/12/2026:
-- 75.127/263.564 dòng có mã; trong đó 73.891 dòng là điều chỉnh CKTM (mã hàng giả 990001–990137, amount âm,
-- tiền ghi vào số lượng — 73.731 dòng loại 12 + 160 dòng loại 0), 1.236 dòng amount 0 SL thật (1.199 dòng
-- loại 4 + 37 dòng loại 0 — hàng tặng kèm theo CTKM). Rỗng ⇒ NULL.
select `RowID`, {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_trim('CAST(`DocumentType` AS VARCHAR(16))') }} as `DocumentType`,
  `DocumentNo`, `PostingDate`, {{ csm_code('`CustomerNo`') }} as `CustomerNo`, {{ csm_code('`ItemNo`') }} as `ItemNo`,
  nullif({{ csm_code('`CampaignNo`') }}, '') as `CampaignNo`,
  coalesce(nullif({{ csm_code('`SalesPersonCode`') }}, ''), nullif({{ csm_code('`SalePersonCode`') }}, '')) as `SalesPersonCode`,
  {{ csm_code('`ResponsibilityCenter`') }} as `ResponsibilityCenter`,
  `Quantity`, `Amount`, `VATBaseAmount`, `VATAmount`, `LineDiscountAmount`
from {{ source('npp', 'sale_invoice_npp') }}
