{{ config(duplicate_key=['npp_code', 'sales_person_code'], distributed_by=['npp_code']) }}

-- Nhân viên bán hàng (NVBH) của NPP — KHÔNG phải nhân viên Casumina (lương CSM không tính từ bảng này).
-- Mã NVBH có thể trùng giữa các NPP ⇒ khoá (npp_code, sales_person_code).
select
  CAST(p.`SourceCode` AS VARCHAR(64)) as npp_code,
  CAST(p.`Code` AS VARCHAR(64)) as sales_person_code,
  CAST(max(p.`Name`) AS VARCHAR(512)) as sales_person_name,
  CAST(max(p.`PositionCode`) AS VARCHAR(64)) as position_code,
  CAST(case when max(p.`PositionCode`) is null then 0 else 1 end AS TINYINT) as has_position,
  CAST(count(*) AS INT) as source_row_count
from {{ ref('stg_npp__sale_person') }} p
where p.`Code` is not null and p.`Code` <> ''
group by 1, 2
