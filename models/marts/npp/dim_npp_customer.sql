{{ config(duplicate_key=['customer_code'], distributed_by=['customer_code']) }}

-- Khách lẻ của NPP. Nguồn có vài CustomerNo lặp (20/12/2026: 90.100 dòng / 90.093 mã) ⇒ mỗi mã giữ
-- đúng một dòng: SystemDate mới nhất, hoà thì RowID lớn nhất. Nguồn KHÔNG có SourceCode ⇒ npp_code =
-- prefix dài nhất của CustomerNo khớp một mã NPP (mã NPP dài 2–5 ký tự: 001–106, A01–A16, DL01–38,
-- T001–06, AD001–50, XK001–05); 622 dòng mã KH rác (vd '1', '119') suy qua prefix của
-- CustomerTemplateCode (= <mã NPP><2 số>). Kiểm 20/12/2026: suy ra được npp_code cho 90.093/90.093 mã
-- (10 dòng prefix chồng lấn 3/4 ký tự — chấp nhận luật dài nhất, test relationships warn).
-- Tên/chức danh NVBH phụ trách KH nằm ngay trên dòng (macro npp_sales_person_join — không có dim NVBH riêng).
with src as (
  select `Code`
  from {{ ref('stg_npp__source_code') }}
  where `Code` is not null and `Code` <> ''
),
ranked as (
  select c.*,
    row_number() over (partition by c.`CustomerNo` order by c.`SystemDate` desc, c.`RowID` desc) as rn,
    count(*) over (partition by c.`CustomerNo`) as n_src
  from {{ ref('stg_npp__customer') }} c
  where c.`CustomerNo` is not null and c.`CustomerNo` <> ''
),
derived as (
  select r.*,
    case
      when LEFT(r.`CustomerNo`, 5) in (select `Code` from src) then LEFT(r.`CustomerNo`, 5)
      when LEFT(r.`CustomerNo`, 4) in (select `Code` from src) then LEFT(r.`CustomerNo`, 4)
      when LEFT(r.`CustomerNo`, 3) in (select `Code` from src) then LEFT(r.`CustomerNo`, 3)
      when LEFT(r.`CustomerNo`, 2) in (select `Code` from src) then LEFT(r.`CustomerNo`, 2)
      when LEFT(coalesce(r.`CustomerTemplateCode`, ''), 5) in (select `Code` from src) then LEFT(r.`CustomerTemplateCode`, 5)
      when LEFT(coalesce(r.`CustomerTemplateCode`, ''), 4) in (select `Code` from src) then LEFT(r.`CustomerTemplateCode`, 4)
      when LEFT(coalesce(r.`CustomerTemplateCode`, ''), 3) in (select `Code` from src) then LEFT(r.`CustomerTemplateCode`, 3)
      when LEFT(coalesce(r.`CustomerTemplateCode`, ''), 2) in (select `Code` from src) then LEFT(r.`CustomerTemplateCode`, 2)
    end as `NppPrefix`
  from ranked r
),
rc as (
  select `SourceCode`, `Code`, max(`Name`) as `Name`
  from {{ ref('stg_npp__responsibility_center') }} group by `SourceCode`, `Code`
),
tpl as (
  select `SourceCode`, `Code`, max(`Description`) as `Description`
  from {{ ref('stg_npp__customer_template') }} group by `SourceCode`, `Code`
)
select
  CAST(d.`CustomerNo` AS VARCHAR(128)) as customer_code,
  CAST(d.`NppPrefix` AS VARCHAR(64)) as npp_code,
  CAST(d.`CustomerName` AS VARCHAR(2048)) as customer_name,
  CAST(d.`CustomerTemplateCode` AS VARCHAR(64)) as customer_template_code,
  CAST(tpl.`Description` AS VARCHAR(512)) as customer_template_name,
  CAST(d.`ResponsibilityCenter` AS VARCHAR(64)) as responsibility_center,
  CAST(rc.`Name` AS VARCHAR(512)) as center_name,
  CAST(d.`SalesPersonCode` AS VARCHAR(64)) as sales_person_code,
  {{ npp_sales_person_cols() }},
  CAST(d.`SystemDate` AS DATETIME) as system_date,
  CAST(d.n_src AS INT) as source_row_count
from derived d
left join rc on rc.`SourceCode` = d.`NppPrefix` and rc.`Code` = d.`ResponsibilityCenter`
left join tpl on tpl.`SourceCode` = d.`NppPrefix` and tpl.`Code` = d.`CustomerTemplateCode`
{{ npp_sales_person_join('d.`NppPrefix`', 'd.`SalesPersonCode`') }}
where d.rn = 1
