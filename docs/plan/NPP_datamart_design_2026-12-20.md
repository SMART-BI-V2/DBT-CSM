# Thiết kế datamart Nhà phân phối (NPP) — 2026-12-20

Nhánh `feat/doris` @ `d74590b`. Nguồn: 11 bảng `*_npp` mới trong `raw_stage` (Doris 192.168.15.197) + dùng lại
`item`, `customer`, `sale_invoice` của CSM. Số liệu dưới đây kiểm chứng trên Doris live ngày 20/12/2026 bằng
`COUNT(*)` (KHÔNG dùng `information_schema.tables.table_rows` — Doris ước lượng sai: báo `sale_invoice_npp`
1,52 triệu trong khi thực 259.408).

## 1. Review hiện trạng (phần liên quan)

- **Staging CSM** (`models/staging/csm/`): một view ephemeral cho mỗi bảng nguồn, chỉ chuẩn hoá mã
  (`csm_code` = `UPPER(TRIM)`, `csm_trim` cho mã danh mục ngắn) và chọn cột. Mart chỉ `ref()` staging.
- **Mart CSM** (`models/marts/csm/`): bảng Doris Duplicate Key (`duplicate_key` phải là tiền tố thứ tự cột
  SELECT), `persist_docs` ghi mô tả tiếng Việt vào COMMENT; dbt-doris chỉ tạo cột được khai trong yml.
- **Quy tắc dùng lại**: `csm_is_money_in_qty` (dòng điều chỉnh ghi tiền vào số lượng ⇒ qty = 0,
  `is_adjustment = 1` — như `fact_csm_sales`), `csm_period_columns` (period_from / period_to),
  tiền giữ dấu ERP.
- **Guard nguồn** (`csm_source_guard.sql`) theo dõi toàn bộ `raw_stage` ⇒ tự bao luôn bảng NPP, không cần sửa.
- `fact_csm_sales` đã có doanh thu CSM theo KH; NPP nối vào CSM qua `source_code_npp.CSMNCustomerNo`
  = `customer.CustomerNo` của CSM.
- `csm_provisional_from()` là mốc khoá sổ GIÁ THÀNH CSM (dựa `manufacturer_costing`), không phải khái niệm
  của hoá đơn bán ⇒ **không áp** cho fact NPP (giống `fact_csm_sales` cũng không áp).

## 2. Thiết kế model

### 2.1 Staging (`models/staging/npp/`, ephemeral, tag `staging`+`npp`)

| Model | Nguồn | Chuẩn hoá |
|---|---|---|
| `stg_npp__source_code` | `source_code_npp` | `Code`, `CSMNCustomerNo` (rỗng ⇒ NULL), `ASMCode`, `AMCode`: `csm_code`; tên NPP = `Name` / `ShortName` |
| `stg_npp__responsibility_center` | `responsibility_center_npp` | `SourceCode`, `Code`: `csm_code`; tên trung tâm = `Name` |
| `stg_npp__customer_template` | `customer_template_npp` | `SourceCode`, `Code`: `csm_code` |
| `stg_npp__customer` | `customer_npp` | mã KH / nhóm / trung tâm / NVBH: `csm_code`; bỏ điện thoại, địa chỉ; nguồn KHÔNG có `SourceCode` |
| `stg_npp__sale_person` | `sale_person_npp` | `PositionCode` rỗng ⇒ NULL |
| `stg_npp__master_coverage` | `master_coverage_npp` | `CoverageCode` / `SalesPersonCode` / `CustomerNo`: `csm_code`; `DateOfWeek` ⇒ ngày viếng thăm; thêm `CoverageName`, `CoverageRoute` |
| `stg_npp__master_kpi` | `master_kpi_npp` | mã NVBH: `csm_code`; `KpiType` |
| `stg_npp__kpi` | `kpi_npp` | như trên + `KpiTypeName` |
| `stg_npp__sale_invoice` | `sale_invoice_npp` | NVBH = `coalesce(SalesPersonCode, SalePersonCode)`; bỏ `CustomerPriceGroup` (NULL toàn bộ) |
| `stg_npp__purchase_invoice` | `purchase_invoice_npp` | `VendorNo`, `ItemNo`, `SourceCode`: `csm_code`; nguồn KHÔNG có `DocumentType` |
| `stg_npp__campaign` | `campaign_npp` | `CampaignNo` / `CampaignName` (nguồn không có `Code`/`Description`); `CampaignType`, `GifType` → chuỗi |

### 2.2 Mart (`models/marts/npp/`, table, tag `npp`, persist_docs)

| Model | Grain / khoá | Cột chính | Quan hệ | Test |
|---|---|---|---|---|
| `dim_npp_source` | 1 NPP (`npp_code`) — 223 | csm_customer_code, csm_customer_template_code (vùng B901b), asm_code, am_code, area, territory, is_mapped, is_shared_csm_customer | csm_customer_code → customer CSM | not_null+unique npp_code; accepted_values is_mapped; `assert_npp_shared_csm_customer_kept` |
| `dim_npp_customer` | 1 KH lẻ (`customer_code`) — 90.093 | npp_code (prefix dài nhất khớp mã NPP; fallback prefix nhóm KH), nhóm KH, trung tâm, NVBH, system_date, source_row_count | npp_code → dim_npp_source | not_null+unique; relationships (warn); `assert_npp_customer_dedupe` |
| `dim_npp_sales_person` | (npp_code, sales_person_code) — 969 | tên, position_code, has_position | — | unique_combination |
| `dim_npp_campaign` | 1 dòng nguồn (`campaign_row_id`) — 825 | campaign_code, campaign_type, hiệu lực, item_code, gift_type/code/qty, is_active_current_month | item_code → item CSM | not_null+unique |
| `fact_npp_sale_invoice` | 1 dòng RowID — 259.408 | npp, KH, mặt hàng, NVBH, period, qty (guard), amount, line_discount, vat_base, vat_amount, unit_price, is_adjustment | npp_code → dim_npp_source; customer_code → dim_npp_customer | unique row_id; relationships (warn); `assert_npp_no_money_in_qty` |
| `fact_npp_purchase_invoice` | 1 dòng RowID — 49.113 | npp, vendor_code, mặt hàng, csm_customer_code, qty (guard), amount, vat_amount | npp_code → dim_npp_source | unique row_id; relationships (warn); `assert_npp_purchase_reconciles_csm` (warn) |
| `fact_npp_kpi` | NVBH × tháng × kpi_type (5 loại: 0 = doanh số sell-in có VAT, 1 = sell-out có VAT, 2 = độ phủ, 3 = đơn hàng, 4 = điểm mới) — 6.215 | kpi_type_name, planning_kpi, actual_kpi, percent_kpi, master_kpi_value, is_plan_mismatch | (npp_code, sales_person_code) → dim_npp_sales_person | unique_combination (warn) |
| `fact_npp_coverage` | npp × tuyến (`CoverageCode`) × ngày (`DateOfWeek`) × KH — 514.013 | route_name, route_segment (`CoverageRoute`), sales_person_code, period | customer_code → dim_npp_customer | unique_combination (warn) |

Kiểu: mã `VARCHAR`, tiền `DECIMAL(18,2)`, số lượng / đơn giá `DECIMAL(18,3)`, % `DECIMAL(18,4)`;
`row_id` giữ `VARCHAR(64)` (kiểu gốc RowID chưa xác nhận — chuỗi không mất mát).

## 3. Mapping BI

| Báo cáo / câu hỏi BI | Mart |
|---|---|
| Sell-out NPP (doanh số bán lẻ) theo NPP / vùng / ASM / AM / tháng | `fact_npp_sale_invoice` ⋈ `dim_npp_source` |
| Doanh số theo vùng B901b (221 OTO-MB1, 246+247 MB, 362+363 MĐ…) | `dim_npp_source.csm_customer_template_code` |
| Sell-in (NPP mua của Casumina) & tồn kênh ước tính (mua − bán) | `fact_npp_purchase_invoice` vs `fact_npp_sale_invoice` |
| Đối soát mua NPP ↔ doanh thu CSM | `fact_npp_purchase_invoice.csm_customer_code` ⋈ `fact_csm_sales.customer_code` (gộp NPP dùng chung KH trước) |
| Doanh số / KH theo NVBH, độ phủ, tỉ lệ KH có đơn | `fact_npp_sale_invoice` + `fact_npp_coverage` + `dim_npp_sales_person` |
| KPI NVBH (kế hoạch / thực hiện / %) | `fact_npp_kpi` |
| CTKM quà tặng còn hiệu lực | `dim_npp_campaign` (`is_active_current_month = 1`) |
| Số KH lẻ, KH mới theo NPP | `dim_npp_customer` |
| **Lương CSM B901d–g** (XK thường / TIRE CO / nội địa, ĐGTL theo nhân viên KHỞI / ĐỨC / HIỆP / ĐẠT / QUANG / GĂNG TAY) | **KHÔNG có nguồn** — xem mục 5 |

## 4. Quyết định dữ liệu

1. **Không gộp NPP trùng KH CSM.** DL09 & 052 → 246011; DL34 & 105 → 247005 giữ đủ 4 dòng trong
   `dim_npp_source`, chỉ gắn `is_shared_csm_customer = 1`. Mọi phép nối sang doanh thu CSM theo KH phải gộp
   theo `csm_customer_code` trước (test đối soát làm đúng như vậy).
2. **Dedupe KH lẻ**: `ROW_NUMBER() OVER (PARTITION BY CustomerNo ORDER BY SystemDate DESC, RowID DESC)` — giữ
   dòng mới nhất; 90.100 → 90.093. `source_row_count` lưu số dòng gốc để truy vết.
3. **KPI lấy `kpi_npp`** (có đủ plan/actual/%). `master_kpi_npp.KpiValue` chỉ đưa vào `master_kpi_value` để
   đối chiếu; 11/2026 có 40/560 dòng `PlanningKpi ≠ KpiValue` ⇒ cờ `is_plan_mismatch`. Chưa rõ bên nào đúng
   (cần xác nhận với đối tác). Tháng 12/2026 chưa có dữ liệu KPI.
4. **Số lượng**: áp `csm_is_money_in_qty` cho cả bán và mua (qty = 0, `is_adjustment = 1`, `unit_price` NULL).
   Không suy diễn theo `DocumentType` như CSM (loại 12) vì nghĩa mã loại chứng từ của ERP NPP chưa xác nhận.
5. **NVBH trên hoá đơn bán** = `SalesPersonCode`; `SalePersonCode` gần như NULL nên chỉ là dự phòng.
6. **CTKM**: `campaign_npp` là quà tặng (GifType/GifCode/GifQuantity); `LineDiscountPercent = 0` toàn bộ ⇒
   chiết khấu 10/12/29% KHÔNG có trong nguồn NPP.
7. **Không gắn `is_provisional`**: tháng hiện tại là số luỹ kế tới lần nạp (đối tác nạp lại định kỳ).
8. **Đối soát mua ↔ bán** (warn, không chặn build): CSM net = `SUM(CASE WHEN DocumentType=0 THEN Amount −
   LineDiscountAmount WHEN DocumentType=12 THEN Amount ELSE 0 END)`, theo KH CSM × tháng, từ 2026, báo khi
   chênh quá 1 đồng. 01–17/12/2026: 33/38 NPP khớp từng đồng; 5 lệch đã biết:

| NPP → KH CSM | CSM bán | NPP mua | Chênh (CSM − NPP) |
|---|---:|---:|---:|
| DL15 → 241079 | 3.695.026.641 | 896.368.430 | 2.798.658.211 |
| DL32 → 246082 | — | — | 1.114.731.880 |
| 101 → 362011 | — | — | 70.509.710 |
| 068 → 241097 | — | — | 5.824.550 |
| 066 → 362006 | — | — | −12.481.200 (NPP mua cao hơn) |

Chú ý loại chứng từ `5` (XK, VAT 0%): chỉ phát sinh ở 3 mã KH có `CSMNCustomerNo` — XK0274 (NPP XK002),
XK0006 (XK005), XK0302 (XK004); tổng 3.166 dòng / 636,0 tỷ, 2025-01 → 2026-12. Đây là hàng xuất khẩu của
3 "NPP" dòng XK, không phải NPP nội địa mua hàng ⇒ **không tính** vào `csm_net` của test đối soát
(công thức chỉ cộng loại 0 + 12 — chốt 33/38 NPP khớp từng đồng kỳ 01–17/12/2026).

9. **Test số KH = 90.093**: viết thành `mart = COUNT(DISTINCT CustomerNo) nguồn` VÀ `mart ≥ 90.093` thay vì
   `= 90.093` cứng — NPP bổ sung KH liên tục, test cứng sẽ đỏ ở lần nạp sau dù logic đúng.

## 5. Hạn chế feed

- **Lương CSM (B901d–g)**: không bảng nào trong `raw_stage` chứa doanh số / đơn giá tiền lương theo nhân viên
  kinh doanh CSM (KHỞI, ĐỨC, HIỆP, ĐẠT, QUANG, GĂNG TAY). `sale_person_npp` là NVBH của NPP, không phải CSM ⇒
  cần đối tác nạp thêm bảng (vd salesperson CSM + map KH ↔ nhân viên + bảng ĐGTL).
- NPP chỉ có dữ liệu **từ 01/2026** (không có 2025) ⇒ không so cùng kỳ năm trước.
- `source_code_npp`: 19/223 NPP thiếu `CSMNCustomerNo` ⇒ không nối được vào doanh thu CSM.
- `sale_person_npp`: 321/969 thiếu `PositionCode`.
- KPI chỉ có 2026-01..11; tháng 12/2026 = 0 dòng.
- `CustomerPriceGroup` NULL toàn bộ; `SalePersonCode` gần như NULL.
- `item` là snapshot 2026-10-24 (43.375 mã) ⇒ mã mặt hàng mới sau ngày này có thể không có trong danh mục.
- Kỳ đối soát 01–17/12/2026 (trong tháng): 11.925 dòng bán / 33 NPP / 1.353 KH lẻ / 28.346.100.427 đ;
  1.616 dòng mua / 38 NPP / 31.523.605.519 đ (VAT 2.521.888.415 đ).
- Test đối soát mua↔bán (warn) chạy trên toàn 2026: 524 dòng chênh — phần lớn là NPP chưa được nạp chứng từ
  mua tháng hiện tại (CSM bán > 0, NPP mua = 0) và chênh nhỏ cấp VND (thời điểm/làm tròn); 5 chênh lớn T12
  đã nêu ở mục 4.8. Các NPP dùng chung KH được gộp đúng trước khi so (246011, 247005).

## 6. Kiểm chứng cột và nghĩa còn chưa rõ

Bản nháp đầu tiên của phiên thiết kế đặt tên cột theo quy ước ERP CSM (NAV) vì sandbox không DESCRIBE được.
Orchestrator đã đối chiếu `information_schema.columns` trên Doris live (tối 20/12/2026) và **sửa model theo
cột thật**; các lệch đã bắt được:

| Bảng | Bản nháp ⇒ thực tế (đã sửa trong model) |
|---|---|
| `source_code_npp` | `Description` ⇒ **`Name`** (+ `ShortName`); thêm `RowID` |
| `responsibility_center_npp` | `Description` ⇒ **`Name`** |
| `master_coverage_npp` | `RouteCode` ⇒ **`CoverageCode`**; `VisitDate` ⇒ **`DateOfWeek`** (ngày viếng thăm thật; `PostingDate` của nguồn = mốc cuối tháng lịch); thêm `CoverageName`, `CoverageRoute` |
| `kpi_npp` / `master_kpi_npp` | `KpiCode` ⇒ **`KpiType`** (0–4) + **`KpiTypeName`**; `PostingDate` = ngày cuối tháng |
| `purchase_invoice_npp` | KHÔNG có `DocumentType` ⇒ bỏ `doc_type` khỏi mart |
| `campaign_npp` | `Code` ⇒ **`CampaignNo`**; `Description` ⇒ **`CampaignName`** |
| `sale_invoice_npp`, `sale_person_npp`, `customer_template_npp` | khớp bản nháp, không sửa |
| `customer_npp` | KHÔNG có `SourceCode` ⇒ `dim_npp_customer.npp_code` = prefix dài nhất của `CustomerNo` khớp một mã NPP (mã NPP dài 2–5 ký tự: 001–106, A01–A16, DL01–38, T001–06, AD001–50, XK001–05); 622 dòng mã KH rác suy qua prefix `CustomerTemplateCode` (= mã NPP + 2 số) ⇒ phủ 90.093/90.093 mã. **Validate 20/12**: khớp 100% với `SourceCode` ghi sẵn trong `sale_invoice_npp` (3.903/3.903 cặp) và `master_coverage_npp` (10.857/10.857); 0 mã KH bị 2 NPP dùng chung; lệch với danh mục trung tâm/nhóm KH/NVBH (2,9%/1,5%/30%) là danh mục thiếu (219–137/223 NPP) và trôi đăng ký NVBH, không phải lỗi map. Mắt xích tới CSM: prefix → `source_code_npp.CSMNCustomerNo` → `customer.CustomerNo`: 85.687/90.093 KH lẻ nối được, qua 115 KH CSM, 0 mã cụt |

Grain kiểm chứng bằng dữ liệu (20/12/2026): `kpi_npp` = NPP × NVBH × tháng × `KpiType` (1.578 khoá, khoá đầy
đủ nhất 5 dòng = 5 loại KPI; KpiTypeName: 0 = Doanh số sell in có VAT, 1 = Doanh số sell out có VAT,
2 = Độ phủ, 3 = Đơn hàng, 4 = Điểm mới). `master_coverage_npp`: 118 tuyến `CoverageCode` toàn bảng (78 tuyến
trong 12/2026), 1.355 cặp tuyến × `CoverageRoute` ⇒ `CoverageRoute` là phân đoạn tuyến.

Nghĩa vẫn **cần xác nhận với đối tác** (không chặn build):

- `sale_invoice_npp.DocumentType` (mã loại chứng từ của ERP NPP) — hiện chỉ dùng làm cột tham chiếu.
- `CampaignType` 0/1 và `GifType`: tên CTKM ghi "KM ck…" nhưng `LineDiscountPercent` = 0 toàn bộ ⇒ chưa rõ
  chiết khấu nằm ở đâu (hoặc CTKM CK không nạp vào bảng này).
- `CoverageRoute`: phân đoạn/đường trình trong tuyến (diễn giải, chưa xác nhận).
- Bên nào đúng khi `PlanningKpi` (kpi_npp) ≠ `KpiValue` (master_kpi_npp) — 40/560 dòng tháng 11/2026.
