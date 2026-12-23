{{ config(tags=['npp']) }}

-- fact_npp_sale_invoice.campaign_no là mã CTKM ERP NPP gắn trên dòng bán ⇒ mọi mã phải tra được trong
-- dim_npp_campaign, và fact lấy tên/loại theo CampaignNo nên một mã chỉ được có MỐT tên / MỘT loại.
-- Mốc kiểm chứng 23/12/2026: 75.127 dòng có mã / 97 chương trình, 0 mã không tra được, mỗi mã 1 tên 1 loại.
select 'campaign_not_in_dim' as issue, s.campaign_no as campaign_code, count(*) as n
from {{ ref('fact_npp_sale_invoice') }} s
left join (
  select distinct campaign_code from {{ ref('dim_npp_campaign') }}
) c on c.campaign_code = s.campaign_no
where s.campaign_no is not null and c.campaign_code is null
group by 1, 2
union all
select 'campaign_code_multi_name_or_type' as issue, campaign_code,
       greatest(count(distinct campaign_name), count(distinct campaign_type)) as n
from {{ ref('dim_npp_campaign') }}
group by campaign_code
having greatest(count(distinct campaign_name), count(distinct campaign_type)) > 1
