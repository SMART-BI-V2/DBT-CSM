{{ config(duplicate_key=['npp_code'], distributed_by=['npp_code']) }}

-- Danh mục NPP + mã KH tương ứng trong ERP Casumina (CSMNCustomerNo) để nối số NPP với doanh thu CSM.
-- KHÔNG gộp NPP: có NPP khác mã nhưng cùng một KH CSM (vd DL09 & 052 → 246011, DL34 & 105 → 247005)
-- ⇒ giữ nguyên từng NPP, chỉ gắn cờ is_shared_csm_customer. Khi nối sang doanh thu CSM theo KH phải
-- gộp các NPP cùng KH trước, nếu không doanh thu CSM bị nhân đôi.
select
  CAST(s.`Code` AS VARCHAR(64)) as npp_code,
  CAST(s.`Name` AS VARCHAR(512)) as npp_name,
  CAST(s.`ShortName` AS VARCHAR(128)) as npp_short_name,
  CAST(s.`CSMNCustomerNo` AS VARCHAR(128)) as csm_customer_code,
  CAST(c.`CustomerName` AS VARCHAR(2048)) as csm_customer_name,
  -- Mã nhóm KH 3 chữ số = cột vùng trong báo cáo B901b (221 OTO-MB1, 246/247 MB, 362/363 MĐ…)
  CAST(c.`CustomerTemplateCode` AS VARCHAR(64)) as csm_customer_template_code,
  CAST(s.`ASMCode` AS VARCHAR(64)) as asm_code,
  CAST(s.`AMCode` AS VARCHAR(64)) as am_code,
  CAST(s.`Area` AS VARCHAR(256)) as area,
  CAST(s.`Territory` AS VARCHAR(256)) as territory,
  CAST(case when s.`CSMNCustomerNo` is not null then 1 else 0 end AS TINYINT) as is_mapped,
  CAST(case when c.`CustomerNo` is not null then 1 else 0 end AS TINYINT) as is_csm_customer_found,
  CAST(coalesce(n.npp_count, 0) AS INT) as csm_customer_npp_count,
  CAST(case when n.npp_count > 1 then 1 else 0 end AS TINYINT) as is_shared_csm_customer
from {{ ref('stg_npp__source_code') }} s
left join (
  select `CustomerNo`, max(`CustomerName`) as `CustomerName`, max(`CustomerTemplateCode`) as `CustomerTemplateCode`
  from {{ ref('stg_csm__customer') }} group by `CustomerNo`
) c on c.`CustomerNo` = s.`CSMNCustomerNo`
left join (
  select `CSMNCustomerNo`, count(distinct `Code`) as npp_count
  from {{ ref('stg_npp__source_code') }} where `CSMNCustomerNo` is not null group by `CSMNCustomerNo`
) n on n.`CSMNCustomerNo` = s.`CSMNCustomerNo`
