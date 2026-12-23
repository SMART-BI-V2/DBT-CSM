# Hướng dẫn tạo bộ báo cáo bán hàng SmartBI ("BC bán hàng") từ datamart Doris

Ngày lập: 2026-12-20 · Tham chiếu: bộ mẫu kỳ 12/2026 (21 file Excel, in lúc 17/12/2026 11:11–11:19, dữ liệu trong file chỉ đến 17/12) · Kho dữ liệu: DBT-CSM nhánh `feat/doris`, Doris `raw_stage` → mart `DBT_TARGET_DB`.

Tài liệu này dùng để **tái tạo (hoặc tạo mới) từng báo cáo theo đúng mẫu** mà kế toán/kinh doanh đang dùng, nhưng lấy số từ datamart thay vì xuất tay trên SmartBI. Mỗi mục mẫu gồm: bố cục file, đơn vị, bẫy bố cục, nguồn dữ liệu + SQL mẫu đã đối chiếu ra đúng số của kỳ 12/2026.

---

## 1. Bộ mẫu và phân nhóm

| Nhóm | Mẫu | Tên đầy đủ (dòng tiêu đề trong file) | ĐVT |
|---|---|---|---|
| Công nợ | B101 | Bảng tổng hợp công nợ phải thu (theo nhóm KH) | VND |
| Công nợ | B105 | Công nợ khách hàng (điều chỉnh) — giao hàng / thanh toán / TT đến ngày | VND |
| Công nợ | B113, B113a | Bảng đối chiếu công nợ (hoa hồng khuyến mãi) — **in theo từng khách hàng** | VND |
| Thuế | B201 | Bảng kê chứng từ hàng hoá, dịch vụ bán ra (mẫu 01-1/GTGT) | VND |
| Doanh số | B303, B303a, B303r, B303s | Doanh số bán hàng theo sản phẩm, chia section theo nhóm khách hàng | VND |
| Doanh số | B304 | Như B303 + cột Tỷ lệ (CKTM) và **Công nợ** | VND |
| Xuất VAT | B315 | Bảng kê xuất (theo VAT) — từng dòng chứng từ | VND |
| Chiết khấu | B321 | Bảng kê chi tiết hoá đơn (CK) — lọc theo nhóm khách hàng | VND |
| Vùng miền | B901, B901a, B901b, B901c | Báo cáo vùng miền công ty theo VAT — pivot vùng × (nhóm SP / dòng doanh thu) | **1000 VND** |
| Tính lương | B901d, B901e | Doanh thu bán hàng dùng để tính lương (XK thường/TIRE CO/nội địa × 6 nhân viên) | 1000 VND |
| Tính lương | B901f, B901g | Doanh thu bán hàng (chi tiết) theo SL × ĐGTL × nhân viên | **VND** |
| Thị trường | B907 | Kết quả bán hàng tháng thị trường (ma trận sản phẩm × khách hàng) — **in theo từng thị trường** | chiếc |

---

## 2. Quy tắc chung khi dựng file (đọc kỹ — đây là các lỗi đã xảy ra thật)

1. **Nhận diện bố cục theo nhãn trong chính file đang dựng**, không cố định vị trí cột/dòng. Bố cục đổi giữa các kỳ: kỳ 12/2026 B101 chèn cột "Địa chỉ" tại C làm các cột số dịch phải 1 (parser cũ đọc sai); B901 đổi 24 → 26 cột vùng và đổi danh sách mã nhóm; số nhóm sản phẩm 20 → 17.
2. **Khóa cột vùng họ B901 bằng dòng mã ngay dưới nhãn** (hàng 10), không theo nhãn (nhãn bị cắt như `OTO - LR Cso`) và không theo vị trí. Một cột có thể gồm **nhiều mã nhóm cách nhau dấu phẩy** (vd cột `AA` "Khác" = `011,041,051,061,071,081,233,272,276,311,333`; cột `U` = `282,283`).
3. **Đơn vị**: B901–B901e ghi theo **1000 VND** (dòng "Doanh thu" 171.240.781,817 = 171,24 tỷ VND; dòng sản phẩm của **B901/B901c là số lượng**, của **B901a/B901b là tiền** ngàn đồng). B901f/B901g dùng **VND**. Khi so với mart nhớ ×1000 / ×1.
4. **CKTM là dòng giả lập mã hàng 290001/290011**: số lượng = chính là tiền VND, đơn giá −1, `DocumentType = '12'` (amount âm). Mọi báo cáo có cột "Trị giá CKTM"/"Chiết khấu thương mại" lấy từ các dòng này.
5. **Dòng tổng cộng dồn, không phải tổng con**: B321 "Cộng khách hàng" (lũy kế từng khách, chỉ dòng "Tổng cộng" cuối = tổng); B105 cột "TT đến ngày" trên dòng "Tổng theo nhóm".
6. **Số lưu dạng TEXT với dấu phẩy thập phân** ở B315 (vd `'2252230206,00'`). Bộ parse bỏ dấu phẩy kiểu `clean_number` sẽ đọc ×100. Phải xử lý dấu phẩy thập phân kiểu châu Âu.
7. **Nhóm KH ≠ 3 chữ số đầu mã KH**: vd 226034, 226040 thuộc nhóm `222` — luôn tra `dim_csm_customer.customer_template_code`.
8. **B907 có 2 tầng**: sau danh sách mã hàng là các bloc " - Nhóm …" lặp lại mã hàng — chỉ lấy dòng mã hàng **trước** bloc "Nhóm" đầu tiên.
9. **Mốc kỳ vs mốc in**: báo cáo in giữa ngày (17/12 11:11) nhưng DB chạy tiếp. Muốn tái lập đúng bản in phải chốt mốc `PostingDate ≤ 17/12` (hoặc chốt danh sách chứng từ); vd hoá đơn `C26TEE|00002376` ngày 17/12 có trong DB nhưng không có trong bản in → tổng DB lớn hơn tổng file.
10. Sau khi dựng xong **bắt buộc đối soát tổng** (mục 5) trước khi gửi đi.

---

## 3. Bảng ánh xạ cột vùng B901 (kỳ 12/2026 — 26 cột)

Cột vùng = nhóm khách hàng CSM (`customer_template_code`, 3 chữ số). Lấy từ dòng mã hàng 10 của mẫu:

| Cột | Nhãn | Mã nhóm | | Cột | Nhãn | Mã nhóm |
|---|---|---|---|---|---|---|
| C | MĐ | 362,363 | | P | OTO - TAI NHE | 351 |
| D | XK | 211 | | Q | OTO - MT | 223 |
| E | MB | 246,247 | | R | OTO - BIAS B2B | 281 |
| F | XM - MTR | 245 | | S | OTO - MB TT | 222 |
| G | XM - TP | 242 | | T | OTO - MK | 224 |
| H | XM - MD | 244 | | U | OTO - LR Cso | 282,283 |
| I | XM - MT | 241 | | V | 146 | 271,273,274 |
| J | OTO - MB1 | 221 | | W | BD | 275 |
| K | XM - EUROMINA | 243 | | X | KVC GT | 06 |
| L | OTO - MDT | 232 | | Y | DN | 021 |
| M | OTO - MTR | 231 | | Z | HM | 031 |
| N | OTO - TP& MĐ | 236 | | AA | Khác | 011,041,051,061,071,081,233,272,276,311,333 |
| O | TP | 361 | | AB | OTO - PCR | 284,285 |

⚠️ Danh sách này **đổi giữa các kỳ** (kỳ 4/2026 chỉ 24 cột, khác cả thứ tự) — mỗi lần dựng phải đọc lại dòng mã của file mẫu kỳ đó.

---

## 4. Nguồn dữ liệu và SQL mẫu theo từng mẫu

Ký hiệu: `s` = `mart.fact_csm_sales` (grain = dòng hoá đơn, có `posting_date`, `doc_type`, `sales_gross`, `trade_discount`), `c` = `mart.dim_csm_customer` (`customer_template_code` = nhóm KH 3 số), kỳ 12/2026 trong ví dụ lấy đến mốc in `2026-12-17`.

Định nghĩa tiền đã kiểm chứng (khớp từng đồng với báo cáo):
- **Doanh thu chưa trừ CK** (cột "Trị giá bán" B303/B304, dòng "Doanh thu" B901b) = `SUM(s.sales_gross)` — chính là công thức khách hàng chốt ngày 30/10/2026.
- **CK thường** (cột "Trị giá Chiết khấu" B303, dòng "Chiết khấu" B901a) = `SUM(s.line_discount)` — CK 10/12/29% nằm trên từng dòng hàng.
- **CKTM** (cột "Trị giá CKTM" B303, dòng "Chiết khấu thương mại" B901a) = `SUM(s.trade_discount)` — mart đã để số dương; trong ERP là các dòng `doc_type = '12'` (mã 290001/290011, amount âm).
- **Trị giá hoá đơn** (cột F B303/B304) = C − D — bản in **KHÔNG trừ CKTM** ở cột này (CKTM chỉ hiện ở cột E); khớp xu: F84 = 2.693.035.747 = 2.992.262.019 − 299.226.272.
- **Thuế VAT** (cột G B303/B304) = `SUM(s.vat_amount) + 8% × E` — bản in tính thuế trên trị giá **chưa trừ CKTM**, còn ERP VATAmount tính trên giá đã trừ ⇒ phải cộng thêm 8% của CKTM. Chốt khớp xu 2 cấp: cả file 156.240.314,12 + 59.202.545,04 = 215.442.859,16 = G84; riêng khách 220098: 4.742.303,16 + 49.135.737,52 = 53.878.040,68 = G36.
- **Tổng cộng** (cột H) = F + G (H84 = 2.908.478.606,16 ✓).
- Mốc kiểm chứng nhóm KH `221` (01–17/12/2026): C = 2.992.262.019 · D = 299.226.272 · E = 740.031.813 · F = 2.693.035.747 · G = 215.442.859,16 · H = 2.908.478.606,16. Neo đối chéo ngang: **F − E = 1.953.003.934 phải bằng đúng ô H32 của B201** (B201 đã net CKTM, B303 chưa).

### 4.1 B901 / B901a / B901b / B901c — pivot vùng × dòng doanh thu

Bố cục: hàng 9 = nhãn vùng (26 cột), hàng 10 = dòng mã nhóm KH, từ hàng 11 là các dòng dữ liệu ("Doanh thu", nhóm sản phẩm "Lốp Xe máy", "Lốp Công nghiệp", … có xen dòng xí nghiệp như "XN Hóc Môn" bằng đúng số nhóm tương ứng). Khác nhau giữa 4 bản:

| Bản | Hàng 11 "Doanh thu" là | Dòng sản phẩm (hàng 12+) | Ghi chú |
|---|---|---|---|
| B901b | **chưa trừ CK** = `SUM(sales_gross)` (179.994.691.058) | **TIỀN** ngàn đồng (Lốp Xe máy 30.524.443) | Có ghi chú "doanh thu chưa trừ chiết khấu" |
| B901 | **gross − CK** = 171.240.781.817 (kiểm: 179.994.691.058 − 8.753.909.254 ≈ ô B11 ×1000) | **SỐ LƯỢNG** (Lốp Xe máy 128.795 chiếc — khớp B901f) + xen dòng xí nghiệp cùng số nhóm | |
| B901a | gross − CK (nhãn "(Trừ CK+CKTM)" **sai** — thực chỉ trừ CK thường) | **TIỀN** (Lốp Xe máy 29.096.652) + 2 dòng riêng "Chiết khấu" (hàng 12) = CK thường, "Chiết khấu thương mại" (hàng 13) = CKTM | **KHÔNG có dòng thuế/Tổng cộng** |
| B901c | gross − CK (171.240.781.817) | **SỐ LƯỢNG** + xen dòng xí nghiệp | khác B901 ở map nhóm `Q10 = 223` (bản khác), `T10 = 224` |

Khỏi cột thuế: **không bản nào trong họ B901 in dòng thuế** (chữ "theo VAT" chỉ nói doanh thu đo theo bases VAT).

SQL nền (xuất theo nhóm KH, rồi pivot sang cột vùng):

```sql
select c.customer_template_code            as nhom_kh,
       sum(s.sales_gross)                  as dt_chua_tru_ck,     -- B901b hàng 11
       sum(s.sales_gross) - sum(s.line_discount)
                                           as dt_da_tru_ck,       -- B901/B901a/B901c hàng 11
       sum(s.line_discount)                as ck_thuong_mai,      -- B901a hàng 12 "Chiết khấu"
       sum(s.trade_discount)               as cktm                -- B901a hàng 13 "Chiết khấu thương mại"
from mart.fact_csm_sales s
join mart.dim_csm_customer c on c.customer_code = s.customer_code
where s.posting_date between '2026-12-01' and '2026-12-17'    -- mốc in; tháng đủ thì để 31/12
group by 1 order by 1;
```

Dòng sản phẩm: thêm điều kiện nhóm SP theo `dim_csm_product`/`item` (nhóm "Lốp Xe máy", "Lốp Công nghiệp", "Lốp Xe đạp", …) — B901/B901c dùng `SUM(s.qty)` (số lượng), B901a/B901b dùng tiền cùng cơ sở hàng 11; dòng xí nghiệp dùng `dim_csm_product_factory` (factory_code: `02` Đồng Nai, `03` Hóc Môn, `06` Radial, `07` Bình Lợi, `08` Radial 2). Cột tiền chia 1000 khi ghi vào file (ĐVT ngàn đồng).

### 4.2 B303 / B303a / B303r / B303s / B304 — doanh số theo sản phẩm

Bố cục: section theo **nhóm khách hàng** (dòng nhãn vd "KH Nội Bộ"), mỗi dòng = sản phẩm/nhóm SP với cột: `A` Tên SP · `B` Số lượng · `C` Trị giá bán · `D` Trị giá CK · `E` CKTM (B303) / **Tỷ lệ** (B304) · `F` Trị giá hoá đơn — thành tiền · `G` Thuế VAT · `H` Tổng cộng · (`I` Công nợ — chỉ B304). Các biến thể a/r/s = bộ nhóm khách hàng khác nhau. Cuối mỗi section có dòng "Cộng hàng bán"; cuối file dòng "Tổng Cộng" (B303 = C84:H84).

SQL cho một section (thay bộ nhóm KH của section):

```sql
select p.product_group_name            as ten_sp,
       sum(s.qty)                       as so_luong,
       sum(s.sales_gross)               as tri_gia_ban,         -- C
       sum(s.line_discount)             as ck,                  -- D
       sum(s.trade_discount)            as cktm,                -- E (B304: cột Tỷ lệ = E/C)
       sum(s.sales_gross) - sum(s.line_discount)
                                        as tri_gia_hoa_don,     -- F (bản in KHÔNG trừ CKTM)
       sum(s.vat_amount)
         + round(sum(s.trade_discount) * 0.08, 2)
                                        as thue_vat,            -- G = thuế chưa trừ CKTM
       sum(s.sales_gross) - sum(s.line_discount)
         + sum(s.vat_amount)
         + round(sum(s.trade_discount) * 0.08, 2)
                                        as tong_cong            -- H = F + G
from mart.fact_csm_sales s
join mart.dim_csm_customer c on c.customer_code = s.customer_code
join mart.dim_csm_product  p on p.product_code  = s.product_code
where s.posting_date between '2026-12-01' and '2026-12-17'
  and c.customer_template_code = '221'
group by 1;
```

Dòng "Cộng hàng bán:" / "Cộng hàng bảo hành:" trong bản in là tổng con **theo từng khách hàng** (nhãn chiếm 2 ô A+B, ô B chứa mã KH) — nhóm SP chỉ là dòng chi tiết bên trong; thuế G tính trên tổng cấp khách (công thức G ở trên áp cho đúng cấp tổng, không cộng dồn sai bậc).

Cột "Công nợ" của B304 = dư nợ cuối kỳ của nhóm KH từ `fact_csm_customer_balance`.

### 4.3 B201 — bảng kê thuế GTGT đầu ra (01-1/GTGT)

Bố cục: từng hoá đơn một dòng — `A` Mẫu số · `B` Ký hiệu hoá đơn · `C` Số · `D` Ngày · `E` Người mua · `F` MST · `G` Mặt hàng · `H` Doanh số chưa thuế · `I` Thuế suất (0/8) · `J` Thuế GTGT · `K` Ghi chú. Cuối bảng: hàng 19 = tổng VAT 0%, hàng 32 = tổng VAT 8%, hàng 33 = "Tổng cộng" (H33 = H19+H32; I33 = tổng thuế).

```sql
select s.doc_no,                                   -- số chứng từ nội bộ (HDBxxxx/xxxxx) = cột K "Ghi chú" bản in
       max(c.customer_name)                        as nguoi_mua,
       sum(s.vat_base)                             as dt_chua_thue,   -- đã net CKTM + CK dòng (vat_base âm của dòng CK)
       round(100 * sum(s.vat_amount) / nullif(sum(s.vat_base), 0)) as thue_suat,
       sum(s.vat_amount)                           as thue_gtgt
from mart.fact_csm_sales s
join mart.dim_csm_customer c on c.customer_code = s.customer_code
where s.posting_date between '2026-12-01' and '2026-12-17'    -- mốc in của file mẫu; tháng đầy đủ thì để 31
group by 1 order by 1;
-- in xong nhóm theo thuế suất (0% / 8% / …) + dòng tổng từng nhóm như bản in.
```

⚠️ Bốn cột nhận diện của phụ lục — **ký hiệu hoá đơn (`C26TDD`), số hoá đơn (`00000523`), ngày phát hành, MST người mua** — KHÔNG có trong mart (`doc_no` chỉ là số chứng từ nội bộ, hiện ở cột Ghi chú; `dim_csm_customer` không có cột MST). Muốn đủ cột (2)(3)(4)(6) phải nối đăng ký hoá đơn điện tử từ ERP. Kỳ 12/2026 bản in chỉ có 17 hoá đơn serie `C26TDD` của 4 khách (Mạnh Hương, Trọng Tín Nghi Sơn, ATC, Huê Lương) — cần chốt với kế toán phạm vi serie trước khi dựng. Tổng 8% = 1.953.003.934 khớp đúng cột F của B303 nhóm 221 (đối chéo ngang ✓).

### 4.4 B315 — bảng kê xuất theo VAT

Bố cục từng dòng chứng từ: `A` Ngày · `B` Số chứng từ · `C` Mã nguyên do · `D` Mã vật tư · `E` Tên vật tư · `F` ĐVT · `G` Số lượng · `H` Đơn giá · `I` Thành tiền xuất bán · `J` Chiết khấu. Hai điểm bắt buộc từ bản in 12/2026: **(1)** cột J "Chiết khấu" toàn 0 — CKTM không nằm ở đây mà in thành **dòng riêng** mã `290001/290011` "Chiết khấu Thương mại Ôtô,máy cày" với số lượng = số tiền, đơn giá = −1, amount **âm** ngay trong cột I; **(2)** dòng "CỘNG" chen giữa các chứng từ là tổng con theo chứng từ (bỏ qua khi đổ).

```sql
-- grain dòng, giữ đúng bố cục bản in (mỗi dòng vật tư + dòng CKTM một dòng output; KHÔNG lọc bỏ dòng CKTM)
select s.posting_date, s.doc_no, s.product_code, p.product_name, p.uom,
       s.qty             as so_luong,   -- mart đã guard: dòng CKTM qty = 0 (bản in ghi số tiền vào cột này)
       s.unit_price,                    -- NULL với dòng CKTM (bản in ghi −1)
       s.amount          as thanh_tien_xuat_ban,  -- âm với dòng CKTM (290001/290011), khớp cột I bản in
       s.line_discount   as chiet_khau  -- cột J bản in = 0 trong kỳ này
from mart.fact_csm_sales s
left join mart.dim_csm_product p on p.product_code = s.product_code
where s.posting_date between '2026-12-01' and '2026-12-17'    -- mốc in của file mẫu; tháng đầy đủ thì để 31
order by s.posting_date, s.doc_no, s.product_code;
```

Trong mart, dòng CKTM có `is_trade_discount = 1`, `trade_discount > 0`, `amount < 0` — bản in giữ amount âm đúng như ERP, không tự cộng lại thành cột J. Cột `B` "Số Chứng Từ Ngoại" bản in là số hoá đơn điện tử (000522…), trùng số hoá đơn ở B201 — không có trong mart; thay bằng `doc_no` nội bộ (HDB…). Dòng "CỘNG" chen giữa là tổng con theo chứng từ (bỏ qua khi đổ).

⚠️ Toàn bộ ô số trong file là **TEXT kiểu `'2252230206,00'`** — khi đổ số vào phải ghi dạng số nguyên/thập phân chuẩn, không kèm dấu phẩy.

### 4.5 B321 — bảng kê chi tiết hoá đơn chiết khấu

Bố cục: lọc đầu trang (`B7` Nhóm khách hàng : `222`, `B8` Khách hàng : Tất cả, `B9` ĐVT VNĐ); theo từng khách: dòng hoá đơn chiết khấu (ngày, số hoá đơn, %CK, số tiền CK) rồi dòng **"Cộng khách hàng"** — giá trị này **cộng dồn sang khách kế tiếp** (không phải tổng con!); dòng cuối file "Tổng cộng" (hàng 550) mới là tổng.

```sql
select c.customer_code, c.customer_name, s.posting_date, s.doc_no,
       s.line_discount as ck_hoa_don
from mart.fact_csm_sales s
join mart.dim_csm_customer c on c.customer_code = s.customer_code
where s.posting_date between '2026-12-01' and '2026-12-17'
  and c.customer_template_code = '222'
  and s.line_discount <> 0
order by c.customer_code, s.posting_date, s.doc_no;
```

Đổ file: cộng dồn "Cộng khách hàng" = tổng lũy kế từ đầu file đến khách hiện tại.

### 4.6 B101 — bảng tổng hợp công nợ phải thu

Bố cục: `A` Mã KH · `B` Tên · `C` Địa chỉ · `D` Tiền (Tệ) · `E:F` Dư đầu kỳ (ngoại tệ/nội tệ) · `G:H` Phát sinh nợ · `I:J` Phát sinh có · `K:L` Dư cuối kỳ. Khách nhóm theo **"Nhóm" công nợ** (dòng `Nhóm | 021 | KH Đồng Nai`, `031 KH Hốc Môn`, `041 KH Điện Biên`, `051 KH Tân Bình`, `061 KH Găng Tay`, …) — mã nhóm này **là nhóm KH `customer_template_code`**, không phải posting group của ERP (posting group chỉ có KHGC/KHSP/KHVT/KHXK); số KH theo nhóm đếm 20/12/2026: 021 = 403, 031 = 295, 041 = 37, 051 = 108, 061 = 744. Mỗi nhóm có dòng "Tổng theo nhóm".

```sql
-- Dư đầu kỳ T12 = balance_end của dòng T11 (mart là lưới KH × tháng liền, không có cột đầu kỳ riêng)
select b.customer_code, c.customer_name, c.address,
       c.customer_template_code      as nhom_cong_no,
       b.period_from, b.balance_end, b.debit_amount, b.credit_amount
from mart.fact_csm_customer_balance b
join mart.dim_csm_customer c on c.customer_code = b.customer_code
where b.period_from in (date '2026-11-01', date '2026-12-01')
order by nhom_cong_no, b.customer_code, b.period_from;
-- đổ file: nhóm theo nhom_cong_no (021/031/…), dư đầu kỳ = balance_end dòng tháng trước;
-- phát sinh nợ/có = debit_amount/credit_amount; dư cuối = balance_end.
```

⚠️ Nguồn `customer_balance` trên raw_stage kỳ 12/2026 **chỉ nạp khách xuất khẩu** (33 mã XK*) — nhóm nội địa (362 khách) chưa dựng được số phát sinh kỳ 12; dư lũy kế tới 30/11 có nhưng ≠ B101 (152,42 tỷ vs 144,98 tỷ — là sổ cái rộng hơn). Xem mục 6.

### 4.7 B105 — công nợ khách hàng (điều chỉnh)

Bố cục: `A` MKH · `B` Tên · `C` Nợ đầu kỳ · `D:F` Giao hàng trong kỳ (tiền hàng / thuế GTGT / tổng) · `G:H` Thanh toán trong kỳ (thanh toán / hàng trả lại) · `I` Nợ cuối kỳ · `J` % · `K` TT đến ngày 31/12 · `L` % TT/TC. Nhóm theo "Nhóm" như B101, mỗi nhóm dòng "Tổng theo nhóm"; cột K là **cộng dồn** qua các nhóm.

SQL thành phần:
- Nợ đầu kỳ / thanh toán / hàng trả lại: `fact_csm_customer_balance` — **không có cột `balance_begin`**: nợ đầu kỳ = `balance_end` tháng trước; thanh toán / hàng trả lại = `credit_amount` (tách loại chứng từ khi nguồn đủ).
- Giao hàng trong kỳ (tiền hàng = F sau trừ CK+CKTM; thuế = G) — công thức như B303 mục 4.2, lọc cùng khách.
- TT đến ngày = dư nợ lũy kế tới mốc (window-sum từ dòng đầu dữ liệu như logic `balance_end` của mart).

⚠️ Hai phạm vi ngày riêng biệt trên đầu trang ("Từ Ngày CN" và "Từ Ngày Doanh Số") — B105 cho phép kỳ công nợ và kỳ doanh số **khác nhau**; dựng xong phải so dư cuối với B101 (kỳ 12/2026 lệch thật ở 3 khách `245009 / 241100 / 245032`, tổng +944.321.555 — đã ghi nhận, cần kế toán xác nhận chuẩn nào đúng).

### 4.8 B113 / B113a — bảng đối chiếu công nợ (hoa hồng KM)

Là **sổ chi tiết công nợ in theo từng khách hàng** (tham số: `Khách hàng : 220091`, `Số Dư Đầu Kỳ` trên đầu trang): `A` STT · `B` Ngày · `C` Loại chứng từ · `D` Số hoá đơn · `E` Diễn giải · `F` Phát sinh nợ · `G` Phát sinh có. B113 lọc chứng từ hoa hồng khuyến mãi; B113a đối chiếu toàn bộ.

⛔ **Chưa dựng đủ từ nguồn hiện có**: `customer_balance` chỉ có `PostingDate` + `Debit/Credit/Amount(LCY)` theo ngày — **không có** số chứng từ, loại chứng từ, diễn giải ⇒ dựng được cột B/F/G (ngày, nợ, có) nhưng thiếu 3 cột nhận diện C/D/E. Cần ERP nạp bảng sổ chi tiết công nợ cấp chứng từ (cust. ledger entry) vào `raw_stage` — mục 6. Phần dựng được hiện tại:

```sql
select `PostingDate`, sum(`DebitAmount`) as ps_no, sum(`CreditAmount`) as ps_co
from raw_stage.customer_balance               -- nguồn chỉ-read; mart chỉ có lưới KH × tháng
where `CustomerNo` = '220091'                  -- nguồn giữ PascalCase gốc
  and `PostingDate` between '2026-12-01' and '2026-12-31'
group by `PostingDate` order by `PostingDate`;
```

### 4.9 B901d / B901e — doanh thu tính lương (XK thường / TIRE CO / nội địa × nhân viên)

Bố cục: cột `B` TỔNG DOANH THU · `C` DOANH THU XUẤT KHẨU · `D` XK THƯỜNG · `E` TIRE CO · `F` NỘI ĐỊA, rồi `G:L` 6 cột nhân viên **KHỞI / ĐỨC / HIỆP / ĐẠT / QUANG / GĂNG TAY**. Hàng 11 = Doanh thu; các hàng sau = nhóm sản phẩm. B901e là bản rút gọn — **phải khớp từng giá trị** với B901d (kỳ 12/2026 khớp 100%).

⛔ **Chưa dựng được từ datamart**: khái niệm "XK thường vs TIRE CO" và doanh thu quy về từng nhân viên (KHỞI/ĐỨC/HIỆP/ĐẠT/QUANG/GĂNG TAY) không có bảng nguồn nào trong `raw_stage` — cần đối tác/CSM cung cấp (đề xuất): bảng map KH ↔ nhân viên kinh doanh + bảng ĐGTL (đơn giá tính lương) theo mã SP. Mục 6.

### 4.10 B901f / B901g — doanh thu SL × ĐGTL (VND)

- B901f: `C` DOANH THU (SL × ĐGTL) · `D` NỘI ĐỊA · `E` TRƯỞNG PHÒNG · `F` XĐXM · `G` KHÁC. Hàng 11 = tiền VND; các hàng sau = **số lượng** theo nhóm SP (Lốp Xe máy 128.795 chiếc…). ⚠️ C11 = 175,41 tỷ **không phải doanh thu hoá đơn** (179,99 tỷ) — C là SL × ĐGTL (đơn giá nội bộ tính lương) — không thay thế nhau được.
- B901g: từng mã SP: `C` ĐƠN GIÁ (ĐGTL) + các cặp SL/DT theo XK · XK thường · TIRE CO · NỘI ĐỊA · KHỞI · ĐỨC (tách 2 dòng: nhóm `221,223,231,236` và nhóm `281` rồi cột Tổng) · HIỆP · KHÁC · GĂNG TAY. Dòng "Doanh thu" hàng 10 = tổng cột.

⛔ Cùng khoảng trống nguồn với B901d (ĐGTL + map nhân viên). Đồng thời **bản in kỳ 12/2026 có lỗi công thức thật**: ô `J550` (Tổng nhóm ĐỨC-SL) = 3.171.343.782.600 trong khi tổng dòng mã hàng chỉ ≈ 40.754 — công thức Excel trỏ sai vùng; và 21 dòng mã hàng có "DT GĂNG TAY" ≠ 0 dù SL = 0 (sum 3.105.942.184 = đúng DT của KHÁC, AA10 = 0). Khi dựng lại phải sửa 2 lỗi này, không bê nguyên mẫu công thức.

### 4.11 B907 — kết quả bán hàng tháng thị trường (ma trận SP × KH)

Bố cục: đầu trang ghi **thị trường** (vd "KH Miền Bắc Trực Tiếp") + phạm vi loại chứng từ/khách hàng; `A` TT · `B` Danh mục (nhóm SP) · `C` Tên SP · `D` Tổng cộng · `E…` từng mã khách hàng (hàng 10 = tên KH). Mỗi nhóm SP có dòng nhóm (tổng) và các dòng mã hàng; **sau danh sách mã hàng là các bloc " - Nhóm …" lặp lại mã hàng — chỉ lấy phần trước bloc đầu**.

```sql
select s.product_code, max(p.product_name) as ten_sp,
       c.customer_code, sum(s.qty) as so_luong
from mart.fact_csm_sales s
join mart.dim_csm_customer c on c.customer_code = s.customer_code
left join mart.dim_csm_product p on p.product_code = s.product_code
where s.posting_date between '2026-12-01' and '2026-12-31'
  and c.customer_code in ( /* danh sách KH của thị trường */ )
group by s.product_code, c.customer_code;
-- pivot sang cột KH khi đổ file; dòng nhóm SP = rollup theo danh mục
```

---

## 5. Bắt buộc đối soát trước khi gửi (theo thứ tự)

1. **Trong file**: tổng "Tổng Cộng" = Σ "Cộng hàng bán"/"Cộng khách hàng"/"Tổng theo nhóm" tương ứng; tổng từng cột C→H khớp nhau (mỗi ô tổng phải bằng tổng section — kỳ 12/2026 cả 6 cột B303 khớp 0,00 đồng).
2. **Ngang giữa các báo cáo** (neo số kỳ 12/2026): B303(**F − E**) ⇄ B201(H32) = 1.953.003.934 (B303 không trừ CKTM ở F; B201 đã net) · B303 ⇄ B901b cùng nhóm KH · B901d ⇄ B901e từng ô · B901 ⇄ B901b − CK · B321(tổng CK nhóm 222) ⇄ B901a dòng "Chiết khấu thương mại" cột tương ứng.
3. **Vertical vs mart**: tổng SQL = tổng file, chênh ≤ 1 VND (trừ lệch thời điểm in — mục 2.9).
4. **Đơn vị**: mọi giá trị B901–B901e ×1000; dòng SL của B901/B901c, B901f(hàng 12+) KHÔNG ×1000.

## 6. Khoảng trống nguồn — đọc trước khi hẹn deadline

| Báo cáo | Thiếu gì | Cần ai |
|---|---|---|
| B901d/e/f/g (tính lương) | Bảng map KH ↔ nhân viên KD (KHỞI/ĐỨC/HIỆP/ĐẠT/QUANG/GĂNG TAY); bảng ĐGTL theo mã SP; ranh giới XK thường vs TIRE CO | Đối tác/CSM nạp thêm bảng vào `raw_stage` |
| B101/B105 (công nợ nội địa) | `customer_balance` kỳ 12/2026 mới có 33 khách xuất khẩu (đếm 20/12/2026) | Đối tác nạp đủ khách nội địa |
| B113/B113a | `customer_balance` không có số/loại chứng từ + diễn giải — cần sổ chi tiết cấp chứng từ | Đối tác/CSM nạp thêm bảng vào `raw_stage` |
| B201 | Chốt phạm vi serie hoá đơn đưa vào tờ khai; ký hiệu/số hoá đơn, ngày phát hành, MST chỉ có ở đăng ký hoá đơn điện tử ERP | Kế toán (+ nạp đăng ký HĐĐT nếu muốn dựng đủ cột) |
| B901a | Nhãn dòng 11 sai (thực tế = gross − CK) | Sửa khi dựng lại, không bê nhãn cũ |
| B901g | Lỗi công thức ô J550 + DT GĂNG TAY "ma" trên 21 dòng | Sửa công thức khi dựng lại |

## 7. Bảo tồn kiến thức — hai nguồn không được mất

- `archive/legacy_etl/` có parser cũ cho **4/21** mẫu (B101, B304, B901b, B907) — đã lỗi thời với bố cục mới (B101 dịch cột, B901b đổi map vùng) nhưng vẫn là tài liệu tham chiếu thuật toán.
- Bộ kiểm 129 phép đối soát của kỳ 12/2026 (script `checks.py` trong workspace phân tích) — khuôn mẫu cho bước 5: mỗi ô tổng = một phép kiểm, mỗi cặp báo cáo = một cặp kiểm ngang.
