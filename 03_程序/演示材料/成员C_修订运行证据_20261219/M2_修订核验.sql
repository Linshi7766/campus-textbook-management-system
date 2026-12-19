/* ============================================================================
   成员C（M2）2026-12-19 修订核验脚本（在 SQL Server / SSMS 中执行）
   前置：全新 CampusTextbookDB 已依次执行：
         1) 02_设计\数据库SQL\M2_建表_4张表.sql
         2) 03_程序\测试数据与自测\M2_测试_依赖占位与样本数据.sql
   说明：本机若 SQL Server 服务未启动，可先以管理员身份启动 MSSQLSERVER 服务后用 sqlcmd -i 执行本脚本；
         脚本中涉及写操作的验证均在事务内完成并 ROLLBACK，不污染演示数据。
   ============================================================================ */
USE CampusTextbookDB;
GO
SET NOCOUNT ON;
PRINT N'================ 1. 结构核验：明细级 deadline_time / 流水号表 / 视图列 ================';
SELECT
    CASE WHEN COL_LENGTH(N'dbo.order_item', N'deadline_time') IS NOT NULL THEN N'PASS' ELSE N'FAIL' END AS check_order_item_deadline_time,
    CASE WHEN OBJECT_ID(N'dbo.doc_no_seq', N'U') IS NOT NULL THEN N'PASS' ELSE N'FAIL' END AS check_doc_no_seq,
    CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.vw_valid_student_orders') AND name = N'item_deadline_time')
         THEN N'PASS' ELSE N'FAIL' END AS check_view_item_deadline;
GO

PRINT N'================ 2. H2 基线：有效订购视图不统计已取消单 ================';
-- 样本预期：JC001 共 2+1=3 册（S001 2册 + S002 1册）；JC002 共 1 册；JC003 为已取消 0 册
SELECT textbook_id, SUM(CAST(qty AS INT)) AS total_qty, COUNT(*) AS item_rows
FROM dbo.vw_valid_student_orders
GROUP BY textbook_id
ORDER BY textbook_id;
GO

PRINT N'================ 3. H1 单价快照：科目池 price_snapshot 不随教材档案价变动 ================';
BEGIN TRAN;
UPDATE dbo.textbook SET price = 999.00 WHERE textbook_id = N'JC001';
SELECT
    CASE WHEN t.price = 999.00 AND pi.price_snapshot = 45.00 THEN N'PASS' ELSE N'FAIL' END AS check_h1_snapshot,
    t.price AS textbook_archive_price_after_change,
    pi.price_snapshot AS pool_publish_price_snapshot,
    (SELECT COUNT(*) FROM dbo.pool_item x JOIN dbo.textbook_pool p ON x.pool_id = p.pool_id
      WHERE p.status = N'已发布' AND p.semester = N'2026-2027-1' AND x.textbook_id = N'JC001') AS published_pool_item_rows
FROM dbo.textbook t
JOIN dbo.pool_item pi ON pi.textbook_id = t.textbook_id
JOIN dbo.textbook_pool p ON p.pool_id = pi.pool_id
WHERE t.textbook_id = N'JC001' AND p.pool_id = N'KM20262027001';
ROLLBACK TRAN;
GO

PRINT N'================ 4. H2 多科目池订单截止时间：按明细逐项判定（旧订单级口径会整单误判） ================';
BEGIN TRAN;
DECLARE @sem NVARCHAR(16) = N'2026-2027-1';
DECLARE @p1 BIGINT = (SELECT TOP 1 pi.pool_item_id FROM dbo.pool_item pi JOIN dbo.textbook_pool p ON pi.pool_id=p.pool_id
                      WHERE p.pool_id = N'KM20262027001' AND pi.textbook_id = N'JC003');
DECLARE @p2 BIGINT = (SELECT TOP 1 pi.pool_item_id FROM dbo.pool_item pi JOIN dbo.textbook_pool p ON pi.pool_id=p.pool_id
                      WHERE p.pool_id = N'KM20262027004' AND pi.textbook_id = N'JC004');
-- 测试单：提交时间 2026-12-19 12:00；明细1截止 2027-01-31（批次1），明细2截止 2026-12-31（批次4）
-- 订单级 deadline_time 存最早值 2026-12-31 23:59:59
INSERT INTO dbo.student_order (order_id, student_id, semester, total_qty, total_amount, status, submit_time, deadline_time, remark)
VALUES (N'SGTEST20261219', N'S003', @sem, 2, 87.50, N'已确认', '2026-12-19 12:00:00', '2026-12-31 23:59:59', N'修订核验临时单');
INSERT INTO dbo.order_item (order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, status)
VALUES (N'SGTEST20261219', @p1, N'JC003', N'S003', @sem, 1, 48.50, '2027-01-31 23:59:59', N'已确认');
INSERT INTO dbo.order_item (order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, status)
VALUES (N'SGTEST20261219', @p2, N'JC004', N'S003', @sem, 1, 39.00, '2026-12-31 23:59:59', N'已确认');

SELECT N'PASS-4a 明细各自保存本批次截止时间' AS check_name,
       COUNT(*) AS item_cnt,
       MIN(CONVERT(VARCHAR(19), deadline_time, 120)) AS min_item_deadline,
       MAX(CONVERT(VARCHAR(19), deadline_time, 120)) AS max_item_deadline
FROM dbo.order_item WHERE order_id = N'SGTEST20261219'
HAVING COUNT(*) = 2 AND MIN(deadline_time) = '2026-12-31 23:59:59' AND MAX(deadline_time) = '2027-01-31 23:59:59';

-- 4b：把提交时间改到 2027-01-15（晚于批次4截止 2026-12-31、早于批次1截止 2027-01-31）
-- 正确口径：只排除已过期的 JC004 明细，JC003 仍有效（按明细判定）
UPDATE dbo.student_order SET submit_time = '2027-01-15 12:00:00' WHERE order_id = N'SGTEST20261219';
SELECT
    CASE WHEN COUNT(*) = 1 AND MAX(textbook_id) = N'JC003' THEN N'PASS-4b 按明细判定：过期明细JC004被排除、有效明细JC003保留'
         ELSE N'FAIL-4b' END AS check_name,
    COUNT(*) AS valid_item_cnt, MAX(textbook_id) AS kept_textbook
FROM dbo.vw_valid_student_orders
WHERE order_id = N'SGTEST20261219';
ROLLBACK TRAN;
GO

PRINT N'================ 5. 流水号表取号：MERGE ... WITH (HOLDLOCK) 输出下一号 ================';
BEGIN TRAN;
DECLARE @prefix NVARCHAR(32) = N'SG20262027';
DECLARE @out TABLE (next_no INT);
MERGE dbo.doc_no_seq WITH (HOLDLOCK) AS t
USING (SELECT N'SG' AS doc_type, N'2026-2027-1' AS semester,
              ISNULL((SELECT MAX(TRY_CAST(SUBSTRING(order_id, LEN(@prefix) + 1, 10) AS INT))
                      FROM dbo.student_order WHERE order_id LIKE @prefix + N'%'), 0) + 1 AS init_no) AS s
   ON t.doc_type = s.doc_type AND t.semester = s.semester
WHEN MATCHED THEN
    UPDATE SET t.current_no = t.current_no + 1, t.updated_at = GETDATE()
WHEN NOT MATCHED THEN
    INSERT (doc_type, semester, current_no, updated_at) VALUES (s.doc_type, s.semester, s.init_no, GETDATE())
OUTPUT inserted.current_no INTO @out;
SELECT CASE WHEN (SELECT next_no FROM @out) = 4 THEN N'PASS-5 样本最大单号 SG20262027003 → 下一号流水 004' ELSE N'FAIL-5' END AS check_name,
       (SELECT next_no FROM @out) AS next_no;
ROLLBACK TRAN;
GO

PRINT N'若以上全部 PASS，则 SQL Server 侧结构、H1 快照、H2 明细级截止时间、流水号取号均通过。';
GO