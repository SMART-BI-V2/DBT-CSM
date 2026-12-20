{{ config(tags=['npp']) }}

-- NPP KHÔNG được gộp theo KH Casumina: các cặp NPP cùng một CSMNCustomerNo (đã kiểm 20/12/2026)
-- phải còn đủ từng NPP trong dim_npp_source, đúng mã KH CSM và mang cờ is_shared_csm_customer = 1.
with expected as (
  select 'DL09' as npp_code, '246011' as csm_customer_code
  union all select '052', '246011'
  union all select 'DL34', '247005'
  union all select '105', '247005'
)
select e.npp_code, e.csm_customer_code, d.csm_customer_code as mart_csm_customer_code, d.is_shared_csm_customer
from expected e
left join {{ ref('dim_npp_source') }} d on d.npp_code = e.npp_code
where d.npp_code is null
   or coalesce(d.csm_customer_code, '') <> e.csm_customer_code
   or d.is_shared_csm_customer <> 1
