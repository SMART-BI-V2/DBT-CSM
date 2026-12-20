{{ config(duplicate_key=['row_id'], distributed_by=['row_id']) }}

-- NPP mua vào (chủ yếu mua của Casumina), chi tiết từng dòng RowID. amount = giá trị mua chưa VAT
-- (đối soát 01–17/12/2026: khớp từng đồng với doanh thu thuần CSM bán cho KH tương ứng ở 33/38 NPP).
-- csm_customer_code: mã KH của NPP này trong ERP Casumina (qua dim_npp_source) — để đối soát mua ↔ bán.
select
  CAST(p.`RowID` AS VARCHAR(64)) as row_id,
  CAST(p.`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(p.`DocumentNo` AS VARCHAR(128)) as doc_no,
  {{ csm_period_columns('p.`PostingDate`') }},
  CAST(p.`PostingDate` AS DATE) as posting_date,
  CAST(p.`VendorNo` AS VARCHAR(128)) as vendor_code,
  CAST(p.`ItemNo` AS VARCHAR(128)) as product_code,
  CAST(s.`CSMNCustomerNo` AS VARCHAR(128)) as csm_customer_code,
  CAST(case when p.is_adj then 0 else coalesce(p.`Quantity`, 0) end AS DECIMAL(18,3)) as qty,
  CAST(coalesce(p.`Amount`, 0) AS DECIMAL(18,2)) as amount,
  CAST(coalesce(p.`VATAmount`, 0) AS DECIMAL(18,2)) as vat_amount,
  CAST(case when p.is_adj then 1 else 0 end AS TINYINT) as is_adjustment
from (
  select pi.*, {{ csm_is_money_in_qty('pi.`Quantity`', 'pi.`Amount`') }} as is_adj
  from {{ ref('stg_npp__purchase_invoice') }} pi
) p
left join (
  select `Code`, max(`CSMNCustomerNo`) as `CSMNCustomerNo` from {{ ref('stg_npp__source_code') }} group by `Code`
) s on s.`Code` = p.`SourceCode`
