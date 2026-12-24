-- mart.smart_qrcode_entry phải giống hệt bảng nguồn: cùng số dòng, cùng giá trị ở mọi cột.
select 'so_dong' as issue, m.n as mart_value, s.n as source_value
from (select count(*) as n from {{ ref('smart_qrcode_entry') }}) m
cross join (select count(*) as n from {{ source('csm', 'smart_qrcode_entry') }}) s
where m.n <> s.n
union all
select 'dong_nguon_thieu_hoac_khac', `RowID`, null
from (select * from {{ source('csm', 'smart_qrcode_entry') }}
      except select * from {{ ref('smart_qrcode_entry') }}) a
union all
select 'dong_mart_thua_hoac_khac', `RowID`, null
from (select * from {{ ref('smart_qrcode_entry') }}
      except select * from {{ source('csm', 'smart_qrcode_entry') }}) b
