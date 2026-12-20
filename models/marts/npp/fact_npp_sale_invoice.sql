{{ config(duplicate_key=['row_id'], distributed_by=['row_id'], buckets=3) }}

-- Doanh số NPP bán cho khách lẻ, chi tiết TỪNG DÒNG hoá đơn (RowID của nguồn).
-- Tiền giữ nguyên dấu ERP. Dòng điều chỉnh ghi SỐ TIỀN vào Quantity (guard csm_is_money_in_qty)
-- ⇒ qty = 0, unit_price = NULL, is_adjustment = 1 (cùng quy tắc fact_csm_sales).
-- Không gắn is_provisional: csm_provisional_from() là mốc khoá sổ GIÁ THÀNH CSM, không áp cho hoá đơn bán;
-- tháng hiện tại là số luỹ kế tới ngày nạp (xem posting_date).
select
  -- RowID giữ dạng chuỗi (kiểu gốc chưa xác nhận — chuỗi thì không mất mát).
  CAST(`RowID` AS VARCHAR(64)) as row_id,
  CAST(`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(`DocumentType` AS VARCHAR(16)) as doc_type,
  CAST(`DocumentNo` AS VARCHAR(128)) as doc_no,
  {{ csm_period_columns('`PostingDate`') }},
  CAST(`PostingDate` AS DATE) as posting_date,
  CAST(`CustomerNo` AS VARCHAR(128)) as customer_code,
  CAST(`ItemNo` AS VARCHAR(128)) as product_code,
  CAST(`SalesPersonCode` AS VARCHAR(64)) as sales_person_code,
  CAST(`ResponsibilityCenter` AS VARCHAR(64)) as responsibility_center,
  CAST(case when is_adj then 0 else coalesce(`Quantity`, 0) end AS DECIMAL(18,3)) as qty,
  CAST(coalesce(`Amount`, 0) AS DECIMAL(18,2)) as amount,
  CAST(coalesce(`LineDiscountAmount`, 0) AS DECIMAL(18,2)) as line_discount,
  CAST(coalesce(`VATBaseAmount`, 0) AS DECIMAL(18,2)) as vat_base,
  CAST(coalesce(`VATAmount`, 0) AS DECIMAL(18,2)) as vat_amount,
  CAST(case when is_adj then NULL else `Amount` / nullif(`Quantity`, 0) end AS DECIMAL(18,3)) as unit_price,
  CAST(case when is_adj then 1 else 0 end AS TINYINT) as is_adjustment
from (
  select s.*, {{ csm_is_money_in_qty('s.`Quantity`', 's.`Amount`') }} as is_adj
  from {{ ref('stg_npp__sale_invoice') }} s
) x
