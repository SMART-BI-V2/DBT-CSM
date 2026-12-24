{{ config(duplicate_key=['RowID'], distributed_by=['RowID']) }}

-- Đưa nguyên bảng raw_stage.smart_qrcode_entry lên mart theo yêu cầu DE (24/12/2026): giữ tên cột, kiểu,
-- thứ tự cột và dữ liệu; KHÔNG chuẩn hoá mã, không join, không lọc. Chọn thẳng cột, đừng CAST:
-- qua biểu thức thì Doris đổi mọi VARCHAR thành varchar(65533) và mất NOT NULL.
-- Nguồn thêm cột ⇒ thêm ở đây và ở _csm__models.yml.
select
  `RowID`,
  `DocumentNo`,
  `DocumentType`,
  `ItemNo`,
  `QRCode`,
  `SourceCode`,
  `LocationCode`,
  `WorkShiftCode`,
  `WorkCenter`,
  `MachineCode`,
  `ConveyorCode`,
  `EmployeeNo`,
  `EmployeeName`,
  `Kind`,
  `PostingDate`,
  `PostingTime`,
  `SystemDate`
from {{ source('csm', 'smart_qrcode_entry') }}
