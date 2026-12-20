{{ config(tags=['npp']) }}

-- dim_npp_customer: mỗi CustomerNo đúng 1 dòng, số dòng = số mã KH distinct của nguồn (không mất, không lặp).
-- Mốc kiểm chứng 20/12/2026: 90.100 dòng thô / 90.093 mã ⇒ mart 90.093 dòng. Nguồn được NPP bổ sung KH
-- liên tục nên so với COUNT(DISTINCT) hiện tại + chặn dưới 90.093 (mart không được ít hơn mốc đã kiểm).
with src as (
  select count(distinct {{ csm_code('`CustomerNo`') }}) as n_distinct
  from {{ source('npp', 'customer_npp') }}
  where `CustomerNo` is not null and trim(`CustomerNo`) <> ''
),
mart as (
  select count(*) as n_rows, count(distinct customer_code) as n_codes from {{ ref('dim_npp_customer') }}
)
select src.n_distinct, mart.n_rows, mart.n_codes
from src cross join mart
where mart.n_rows <> src.n_distinct
   or mart.n_rows <> mart.n_codes
   or mart.n_rows < 90093
