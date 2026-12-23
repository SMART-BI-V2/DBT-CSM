{{ config(duplicate_key=['row_id'], distributed_by=['row_id'], buckets=3) }}

-- Doanh số NPP bán cho khách lẻ, chi tiết TỪNG DÒNG hoá đơn (RowID của nguồn).
-- Tiền giữ nguyên dấu ERP. Dòng điều chỉnh ghi SỐ TIỀN vào Quantity (guard csm_is_money_in_qty)
-- ⇒ qty = 0, unit_price = NULL, is_adjustment = 1 (cùng quy tắc fact_csm_sales).
-- Không gắn is_provisional: csm_provisional_from() là mốc khoá sổ GIÁ THÀNH CSM, không áp cho hoá đơn bán;
-- tháng hiện tại là số luỹ kế tới ngày nạp (xem posting_date).
-- Tên/chức danh NVBH nằm ngay trên dòng (macro npp_sales_person_join — không có dim NVBH riêng); NPP của
-- dòng chính là npp_code. campaign_no = mã CTKM ERP gắn trên dòng nguồn: dòng điều chỉnh CKTM (doc_type 12,
-- mã hàng 9900xx, amount âm) và dòng hàng tặng kèm CTKM (doc_type 4, amount 0) ⇒ CKTM theo chương trình =
-- -SUM(amount) theo campaign_no; campaign_name/type tra campaign_npp theo CampaignNo (mỗi mã một tên/loại).
select
  -- RowID giữ dạng chuỗi (kiểu gốc chưa xác nhận — chuỗi thì không mất mát).
  CAST(x.`RowID` AS VARCHAR(64)) as row_id,
  CAST(x.`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(x.`DocumentType` AS VARCHAR(16)) as doc_type,
  CAST(x.`DocumentNo` AS VARCHAR(128)) as doc_no,
  {{ csm_period_columns('x.`PostingDate`') }},
  CAST(x.`PostingDate` AS DATE) as posting_date,
  CAST(x.`CustomerNo` AS VARCHAR(128)) as customer_code,
  CAST(x.`ItemNo` AS VARCHAR(128)) as product_code,
  CAST(x.`CampaignNo` AS VARCHAR(128)) as campaign_no,
  CAST(c.campaign_name AS VARCHAR(512)) as campaign_name,
  CAST(c.campaign_type AS VARCHAR(16)) as campaign_type,
  CAST(x.`SalesPersonCode` AS VARCHAR(64)) as sales_person_code,
  {{ npp_sales_person_cols() }},
  CAST(x.`ResponsibilityCenter` AS VARCHAR(64)) as responsibility_center,
  CAST(case when x.is_adj then 0 else coalesce(x.`Quantity`, 0) end AS DECIMAL(18,3)) as qty,
  CAST(coalesce(x.`Amount`, 0) AS DECIMAL(18,2)) as amount,
  CAST(coalesce(x.`LineDiscountAmount`, 0) AS DECIMAL(18,2)) as line_discount,
  CAST(coalesce(x.`VATBaseAmount`, 0) AS DECIMAL(18,2)) as vat_base,
  CAST(coalesce(x.`VATAmount`, 0) AS DECIMAL(18,2)) as vat_amount,
  CAST(case when x.is_adj then NULL else x.`Amount` / nullif(x.`Quantity`, 0) end AS DECIMAL(18,3)) as unit_price,
  CAST(case when x.is_adj then 1 else 0 end AS TINYINT) as is_adjustment
from (
  select s.*, {{ csm_is_money_in_qty('s.`Quantity`', 's.`Amount`') }} as is_adj
  from {{ ref('stg_npp__sale_invoice') }} s
) x
{{ npp_sales_person_join('x.`SourceCode`', 'x.`SalesPersonCode`') }}
left join (
  select `CampaignNo` as campaign_no, max(`CampaignName`) as campaign_name, max(`CampaignType`) as campaign_type
  from {{ ref('stg_npp__campaign') }}
  where `CampaignNo` is not null
  group by 1
) c on c.campaign_no = x.`CampaignNo`
