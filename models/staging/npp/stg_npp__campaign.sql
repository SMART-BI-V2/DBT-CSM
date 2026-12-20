{{ config(tags=['staging']) }}

select `RowID`, {{ csm_code('`SourceCode`') }} as `SourceCode`, {{ csm_code('`CampaignNo`') }} as `CampaignNo`, `CampaignName`,
  {{ csm_trim('CAST(`CampaignType` AS VARCHAR(16))') }} as `CampaignType`, `StartingDate`, `EndingDate`,
  {{ csm_code('`ItemNo`') }} as `ItemNo`, `LineDiscountPercent`,
  {{ csm_trim('CAST(`GifType` AS VARCHAR(16))') }} as `GifType`, {{ csm_code('`GifCode`') }} as `GifCode`, `GifQuantity`
from {{ source('npp', 'campaign_npp') }}
