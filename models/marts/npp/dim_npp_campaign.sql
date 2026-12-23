{{ config(duplicate_key=['campaign_row_id'], distributed_by=['campaign_row_id']) }}

-- Danh mục CTKM của NPP theo (chương trình × mặt hàng áp dụng): một dòng nguồn = một dòng (RowID), một
-- CTKM (campaign_code) có thể có nhiều dòng mặt hàng. LineDiscountPercent = 0 trên toàn bộ dữ liệu
-- (23/12/2026) ⇒ danh mục KHÔNG ghi % chiết khấu. Số tiền nằm trên hoá đơn bán: ERP NPP gắn CampaignNo
-- trên từng dòng (fact_npp_sale_invoice.campaign_no) — dòng điều chỉnh CKTM (amount âm) và dòng hàng
-- tặng amount 0; campaign_name/type ở fact tra bảng này theo campaign_code.
select
  CAST(`RowID` AS VARCHAR(64)) as campaign_row_id,
  CAST(`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(`CampaignNo` AS VARCHAR(128)) as campaign_code,
  CAST(`CampaignName` AS VARCHAR(1024)) as campaign_name,
  CAST(`CampaignType` AS VARCHAR(16)) as campaign_type,
  CAST(`StartingDate` AS DATE) as starting_date,
  CAST(`EndingDate` AS DATE) as ending_date,
  CAST(`ItemNo` AS VARCHAR(128)) as item_code,
  CAST(coalesce(`LineDiscountPercent`, 0) AS DECIMAL(9,4)) as line_discount_percent,
  CAST(`GifType` AS VARCHAR(16)) as gift_type,
  CAST(`GifCode` AS VARCHAR(128)) as gift_code,
  CAST(coalesce(`GifQuantity`, 0) AS DECIMAL(18,3)) as gift_qty,
  -- Còn hiệu lực trong tháng hiện tại (giao khoảng [StartingDate, EndingDate] với tháng của CURDATE()).
  CAST(case when (`StartingDate` is null or CAST(`StartingDate` AS DATE) <= LAST_DAY(CURDATE()))
             and (`EndingDate` is null or CAST(`EndingDate` AS DATE) >= CAST(DATE_TRUNC(CURDATE(), 'month') AS DATE))
            then 1 else 0 end AS TINYINT) as is_active_current_month
from {{ ref('stg_npp__campaign') }}
