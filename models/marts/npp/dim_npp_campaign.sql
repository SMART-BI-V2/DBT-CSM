{{ config(duplicate_key=['campaign_row_id'], distributed_by=['campaign_row_id']) }}

-- Chương trình khuyến mãi QUÀ TẶNG của NPP (mua mặt hàng item_code ⇒ tặng gift_qty × gift_code).
-- LineDiscountPercent = 0 trên toàn bộ dữ liệu (20/12/2026) ⇒ bảng này KHÔNG chứa chiết khấu 10/12/29%.
-- Một dòng nguồn = một dòng (RowID); một CTKM (campaign_code) có thể có nhiều dòng mặt hàng.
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
