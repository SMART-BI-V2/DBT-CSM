{{ config(tags=['npp']) }}

-- fact_npp_sale_invoice / fact_npp_purchase_invoice: qty không được chứa số tiền. Dòng nào |qty| ≈
-- |amount| (lệch < 1) mà qty ≠ 0 là lọt guard csm_is_money_in_qty; dòng đã qua guard phải có
-- qty = 0 và is_adjustment = 1. Nguồn 20/12/2026: sale_invoice_npp có 72.392 dòng ghi tiền vào qty.
select 'money_in_qty' as issue, row_id, npp_code, period_from, qty, amount, is_adjustment
from {{ ref('fact_npp_sale_invoice') }}
where qty <> 0 and abs(abs(qty) - abs(amount)) < 1
union all
select 'adjustment_with_qty', row_id, npp_code, period_from, qty, amount, is_adjustment
from {{ ref('fact_npp_sale_invoice') }}
where is_adjustment = 1 and qty <> 0
union all
select 'money_in_qty_purchase', row_id, npp_code, period_from, qty, amount, is_adjustment
from {{ ref('fact_npp_purchase_invoice') }}
where qty <> 0 and abs(abs(qty) - abs(amount)) < 1
union all
select 'adjustment_with_qty_purchase', row_id, npp_code, period_from, qty, amount, is_adjustment
from {{ ref('fact_npp_purchase_invoice') }}
where is_adjustment = 1 and qty <> 0
