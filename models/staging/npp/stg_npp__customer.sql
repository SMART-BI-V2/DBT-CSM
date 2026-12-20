{{ config(tags=['staging']) }}

-- Không lấy điện thoại / địa chỉ / email của khách lẻ (thông tin cá nhân hộ kinh doanh).
-- Nguồn KHÔNG có SourceCode: mã NPP suy ra ở dim_npp_customer (prefix dài nhất 2–5 ký tự của
-- CustomerNo khớp source_code_npp.Code; dự phòng prefix CustomerTemplateCode).
select `RowID`, `SystemDate`, {{ csm_code('`CustomerNo`') }} as `CustomerNo`,
  `CustomerName`, {{ csm_code('`CustomerTemplateCode`') }} as `CustomerTemplateCode`,
  {{ csm_code('`ResponsibilityCenter`') }} as `ResponsibilityCenter`, {{ csm_code('`SalesPersonCode`') }} as `SalesPersonCode`
from {{ source('npp', 'customer_npp') }}
