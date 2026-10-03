# FA26SE103 — Database

SQL Server schema của nhóm GFA26SE39 cho **AI-Powered Smart Supermarket Operations Monitoring System**. Đây là nơi version SQL; backend theo database-first, không tự tạo schema từ entity C#.

## Các file hiện tại

| File | Vai trò |
| --- | --- |
| `FA26SE103_Database_V0.1.sql` | Installer MF-01 lịch sử, tạo database `FA26SE103` và 11 bảng. Giữ nguyên để truy vết; **không chạy lại trên database đã có schema**. |
| `migrations/20261003_01_monitoring_rules_erd_v3.sql` | Increment cấu hình monitoring theo ERD v3, chỉ nhận database `FA26SE103_Dev`. |
| `tests/Test-MonitoringMigration.ps1` | Test thật trên SQL Express local, với database tạm riêng. |

Migration này **không phải installer đầy đủ 30 bảng ERD v3**. Nó bổ sung `IncidentType` và nâng cấp `MonitoringRule` trên MF-01 baseline hiện có; không bổ sung các workflow MF-02..MF-04 hay các trường Zone/camera thuộc nhiệm vụ khác.

## Chạy migration trên Dev bằng SSMS

1. Backup `FA26SE103_Dev` và tạm dừng các thao tác ghi cấu hình/rule. Dùng tài khoản có quyền DDL và insert catalog theo quy trình của nhóm.
2. Kết nối SQL Server của nhóm, chọn **FA26SE103_Dev** ở dropdown database của cửa sổ query. Không chọn `master`, `FA26SE103` hay database production.
3. Mở `migrations/20261003_01_monitoring_rules_erd_v3.sql`, chạy **toàn bộ file**. Không cần bật SQLCMD Mode và không chạy từng đoạn riêng lẻ.
4. Thành công sẽ hiện thông báo `MF-01 monitoring schema ready` và catalog 10 loại incident baseline. Nếu gặp lỗi, dừng để kiểm tra; không bỏ các guard/check constraint để chạy tiếp.
5. Sau khi chạy thành công, báo lại người triển khai BE để re-scaffold và tích hợp cấu hình mới. Không chạy lại installer V0.1.

Có thể kiểm tra kết quả bằng query chỉ đọc:

```sql
SELECT DB_NAME() AS database_name;
SELECT code, name, source_type, measurement_type, default_severity, status
FROM dbo.IncidentType ORDER BY source_type, code;
SELECT TOP (0) rule_id, config_id, incident_type_id,
    warning_threshold, critical_threshold, threshold_unit,
    sustain_sec, cooldown_sec, parameters_json, enabled, created_at, updated_at
FROM dbo.MonitoringRule;
```

### Bảo vệ dữ liệu và chạy lại

- Toàn bộ thay đổi DDL/seed nằm trong một transaction, có migration lock, `XACT_ABORT` và rollback khi lỗi.
- Từ chối khi caller đang mở transaction (**51001**), không rollback/làm hỏng transaction đó. Khi chạy trực tiếp trong SSMS, guard chuyển `XACT_ABORT OFF` để bảo vệ phần chưa commit; sau khi xử lý transaction cũ, khôi phục setting phiên của bạn nếu cần rồi chạy lại file ngoài transaction.
- **Chỉ thay thế bảng MonitoringRule legacy nếu bảng trống.** Bảng có dữ liệu sẽ báo lỗi **51003** trước khi thay đổi schema; cần một migration chuyển đổi dữ liệu được nhóm duyệt riêng.
- Từ chối schema legacy không nhận diện được hoặc có metadata tùy biến, trigger, quyền riêng trên bảng, dependencies hay FK trỏ vào rule. Hỗ trợ tên constraint V0.1 và biến thể đã quan sát trên Dev.
- Khi đã lên v3, chạy lại kiểm tra columns/kiểu dữ liệu/nullability và bộ constraints/keys bắt buộc; không xóa rule v3 đã lưu. Một schema được sửa thủ công nhưng giữ nguyên tên constraint vẫn cần review riêng, không xem script là công cụ kiểm toán toàn bộ schema.
- Seed theo `code` unique, chỉ insert loại còn thiếu. Không ghi đè tên, mô tả, cờ evidence, severity, status hoặc timestamps do Admin sửa. Nếu code baseline đã có nhưng nguồn/measurement khác thì báo lỗi **51008**, không tự sửa.
- Không sửa `MonitoringConfiguration`, confidence, camera, stream, zone, mapping, ROI hoặc status activation. Không tạo rule/zone configuration tự động. Không tự động rollback bản đã commit; muốn quay về cần backup hoặc migration khác được duyệt.

## Schema và catalog bổ sung

`IncidentType`: GUID PK; code unique; name/description; source_type; measurement_type; requires_before_photo; default_severity; status; timestamps UTC. Không thêm cờ Operator review chưa được chốt trong schema.

Các mã SQL dưới đây là mã triển khai cho 10 loại business baseline:

| Code | Source | Measurement | Before photo |
| --- | --- | --- | --- |
| LONG_QUEUE | AI_DETECTED | QUEUE_LENGTH | Không |
| EXCESSIVE_WAITING_TIME | AI_DETECTED | WAITING_TIME | Không |
| OVERCROWDING_CONGESTION | AI_DETECTED | CROWD_DENSITY | Không |
| CHECKOUT_CAPACITY_ISSUE | AI_DETECTED | CHECKOUT_CAPACITY | Không |
| SPILL_BROKEN_EQUIPMENT | STAFF_REPORTED | NULL | Có |
| EQUIPMENT_MALFUNCTION | STAFF_REPORTED | NULL | Không |
| PATHWAY_OBSTRUCTION | STAFF_REPORTED | NULL | Có |
| CLEANLINESS_ISSUE | STAFF_REPORTED | NULL | Có |
| SAFETY_HAZARD | STAFF_REPORTED | NULL | Có |
| OTHER_OPERATIONAL_ISSUE | STAFF_REPORTED | NULL | Không |

Seed mới dùng `status=ACTIVE`, `default_severity=WARNING`. Before-photo được khởi tạo cho hazard/cleanliness. Đây là giá trị catalog khởi tạo, có thể cấu hình; severity của incident AI phải được suy ra từ threshold/rule, **không phải YOLO confidence hay default_severity cố định**. `CHECKOUT_CAPACITY_ISSUE` có trong catalog nhưng không đồng nghĩa thuật toán composite/counter đã có.

`MonitoringRule` theo configuration của zone:

- `incident_type_id` FK tới catalog, unique `(config_id, incident_type_id)`.
- `warning_threshold`, `critical_threshold`: decimal(18,4), bắt buộc; `0 <= warning < critical`.
- `threshold_unit`: chuỗi không rỗng; `sustain_sec >= 0`, `cooldown_sec >= 0` (đơn vị giây).
- Default sustain **30 giây**, cooldown **300 giây**, enabled **true**; `parameters_json` null hoặc JSON hợp lệ.
- Default timestamps UTC; updated_at phải được application cập nhật khi sửa.

Các baseline để UI đề xuất sau này: Long Queue 3/5 người (`PEOPLE`); Waiting Time 4/8 phút (`MINUTES`); density 2/3 người/m² (`PEOPLE_PER_M2`). Script **không seed các rule này** vào zone. Model confidence vẫn ở `MonitoringConfiguration.confidence_threshold`, chỉ dùng lọc detection.

SQL đảm bảo cấu trúc/ràng buộc cơ bản, không thay thế validation BE: chỉ chọn loại AI cho monitoring rule; đơn vị đúng measurement; cùng floor; mapping/ROI hợp lệ; nguồn video đã test và enabled; diện tích zone > 0 cho density; rule enabled và readiness trước activate. Không tự thêm cách gộp nhiều camera/zone hay đại diện checkout counter khi nhóm chưa chốt.

## Test local

Yêu cầu SQL Server 2022 Express local, Windows authentication, `sqlcmd` có trong PATH, quyền tạo/xóa database test. Trong PowerShell ở root repo:

```powershell
.\tests\Test-MonitoringMigration.ps1
```

Runner chỉ chấp nhận `.\SQLEXPRESS` hoặc `localhost\SQLEXPRESS`, **không nhận server Dev**. Nó tạo các database tên `FA26SE103_MF01_Test_Monitoring_<GUID>_<case>` rồi xóa đúng database đã tạo trong `finally`. Chỉ thay literal guard của migration sang tên database test trong bộ nhớ; file migration giao cho nhóm không đổi.

Đã kiểm tra ngày **03/10/2026** trên SQL Server 2022 Express local:

- Upgrade V0.1, catalog 4 AI/6 staff, giữ nguyên camera/zone/connection/mapping/configuration.
- Threshold, sustain/cooldown, JSON, FK, duplicate-rule constraints và defaults.
- Chạy lại giữ rule v3 và catalog đã chỉnh sửa, không duplicate seed.
- Từ chối legacy có dữ liệu, metadata tùy biến, schema v3 thiếu constraint và sai database.
- Hỗ trợ biến thể constraint legacy của Dev; lỗi seed sau DDL rollback cả schema và dữ liệu.
- Từ chối chạy lồng mà vẫn giữ transaction của caller hợp lệ, kể cả khi caller bật `XACT_ABORT`.

**Chưa chạy migration trên database chung của nhóm.** Chưa chứng minh FE configure/review/activate hay continuous AI rule evaluation bằng các SQL tests này; các phần đó cần tích hợp BE/FE sau khi nhóm áp dụng schema.

## Nguồn tham chiếu

- [FA26SE103_ERD_v3.drawio](https://drive.google.com/file/d/1NVmehb2jDjxqFU0qHmlqPug4GGB30613/view) — physical baseline; increment này chỉ bao phủ monitoring persistence.
- [Business Rules](https://docs.google.com/document/d/1ODHDSkK0pLCcbKVS2nl3G0KhxIz6Q5PR/edit) — ngữ nghĩa thresholds, confidence và evidence.
- Context thực thi của BE: `AGENTS.md`, `docs/PROJECT_CONTEXT.md`, baseline 02/10/2026.

Không commit connection strings, credentials, bản backup DB, video, log local hoặc appsettings vào repo này.
