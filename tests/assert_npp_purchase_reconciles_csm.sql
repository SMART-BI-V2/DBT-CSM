{{ config(severity='warn', tags=['npp']) }}

-- Đối soát NPP mua ↔ Casumina bán, theo KH Casumina × tháng (từ 2026 — NPP không có dữ liệu 2025):
--   NPP mua  = SUM(purchase_invoice_npp.Amount) của mọi NPP trỏ vào KH đó (source_code_npp.CSMNCustomerNo)
--   CSM bán  = SUM(CASE DocumentType 0 THEN Amount − LineDiscountAmount; 12 THEN Amount; khác 0) — sale_invoice
-- Gộp theo KH CSM (không theo từng NPP) vì có NPP dùng chung KH (DL09 & 052 → 246011; DL34 & 105 → 247005):
-- so từng NPP sẽ đếm doanh thu CSM hai lần. Đọc thẳng nguồn (không qua mart) để kiểm độc lập.
-- WARN: 01–17/12/2026 đã biết 5 KH lệch (DL15→241079, DL32→246082, 101→362011, 068→241097, 066→362006).
-- Toàn 2026 (20/12): 524 dòng chênh — chủ yếu NPP chưa nạp chứng từ mua tháng hiện tại và chênh nhỏ
-- cấp VND ⇒ warn là trạng thái bình thường của dữ liệu đang nạp dở, không phải lỗi model.
with npp_map as (
  select `CSMNCustomerNo` as csm_customer_code, group_concat(distinct `Code`) as npp_codes
  from {{ ref('stg_npp__source_code') }}
  where `CSMNCustomerNo` is not null
  group by `CSMNCustomerNo`
),
npp_buy as (
  select s.`CSMNCustomerNo` as csm_customer_code, date_format(p.`PostingDate`, '%Y-%m') as ym,
    sum(coalesce(p.`Amount`, 0)) as npp_purchase
  from {{ ref('stg_npp__purchase_invoice') }} p
  join (select distinct `Code`, `CSMNCustomerNo` from {{ ref('stg_npp__source_code') }} where `CSMNCustomerNo` is not null) s
    on s.`Code` = p.`SourceCode`
  where p.`PostingDate` >= '2026-01-01'
  group by 1, 2
),
csm_sell as (
  select si.`CustomerNo` as csm_customer_code, date_format(si.`PostingDate`, '%Y-%m') as ym,
    sum(case when si.`DocumentType` = '0' then coalesce(si.`Amount`, 0) - coalesce(si.`LineDiscountAmount`, 0)
             when si.`DocumentType` = '12' then coalesce(si.`Amount`, 0)
             else 0 end) as csm_net
  from {{ ref('stg_csm__sale_invoice') }} si
  join npp_map m on m.csm_customer_code = si.`CustomerNo`
  where si.`PostingDate` >= '2026-01-01'
  group by 1, 2
)
select coalesce(b.csm_customer_code, c.csm_customer_code) as csm_customer_code,
  m.npp_codes,
  coalesce(b.ym, c.ym) as ym,
  coalesce(c.csm_net, 0) as csm_net,
  coalesce(b.npp_purchase, 0) as npp_purchase,
  coalesce(c.csm_net, 0) - coalesce(b.npp_purchase, 0) as diff
from npp_buy b
full outer join csm_sell c on c.csm_customer_code = b.csm_customer_code and c.ym = b.ym
left join npp_map m on m.csm_customer_code = coalesce(b.csm_customer_code, c.csm_customer_code)
where abs(coalesce(c.csm_net, 0) - coalesce(b.npp_purchase, 0)) > 1
