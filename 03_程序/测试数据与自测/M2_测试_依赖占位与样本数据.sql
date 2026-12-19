/* ============================================================================
   成员C（林霆恩 · M2 学生订购售后）—— 上游依赖占位 + 贯通样本数据
   用途：
     1) 让 M2 四张表与 UC-07 代码可独立运行自测；
     2) 与成员D（马宇轩）M4 测试样本（S001 / JC001 / SG20262027001 / 2026-2027-1）无缝贯通；
     3) 正式全组联调时跳过占位建表段，直接复用成员A/B的真实表。
   ============================================================================ */
USE CampusTextbookDB;
GO
SET NOCOUNT ON;
GO

/* ---------- 一、上游跨模块依赖表占位（若成员A/B已建表则自动跳过） ---------- */
IF OBJECT_ID(N'dbo.textbook', N'U') IS NULL
CREATE TABLE dbo.textbook (
    textbook_id   NVARCHAR(32)  NOT NULL PRIMARY KEY,
    textbook_name NVARCHAR(100) NOT NULL,
    isbn          NVARCHAR(32)  NULL,
    author        NVARCHAR(60)  NULL,
    publisher     NVARCHAR(80)  NULL,
    price         DECIMAL(10,2) NOT NULL
);
GO

IF OBJECT_ID(N'dbo.textbook_pool', N'U') IS NULL
CREATE TABLE dbo.textbook_pool (
    pool_id       NVARCHAR(32)  NOT NULL PRIMARY KEY,   -- 科目池批次号 KM+学年学期+流水号
    semester      NVARCHAR(16)  NOT NULL,
    pool_name     NVARCHAR(100) NOT NULL,
    status        NVARCHAR(10)  NOT NULL,               -- 未发布 / 已发布 / 已关闭
    order_start   DATETIME      NOT NULL,               -- 订购开放时间
    order_deadline DATETIME     NOT NULL                -- 订购截止时间
);
GO

IF OBJECT_ID(N'dbo.pool_item', N'U') IS NULL
CREATE TABLE dbo.pool_item (
    pool_item_id  BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    pool_id       NVARCHAR(32)  NOT NULL,
    textbook_id   NVARCHAR(32)  NOT NULL,
    course_name   NVARCHAR(80)  NULL,
    target_class  NVARCHAR(50)  NULL,                   -- 适用班级（如 信管2403 或 全部）
    max_qty       INT           NOT NULL DEFAULT 1,     -- 每生限购上限（默认1册，支持按课程配置）
    price_snapshot DECIMAL(10,2) NOT NULL,              -- H1 冻结口径：M1 发布科目池时保存的单价快照（最终字段名以成员A M1 表结构为准）
    CONSTRAINT FK_pitem_pool FOREIGN KEY (pool_id) REFERENCES dbo.textbook_pool(pool_id),
    CONSTRAINT FK_pitem_book FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id)
);
GO

/* 兼容旧库升级：若占位 pool_item 已存在但缺 H1 单价快照列，则补列并回填 */
IF OBJECT_ID(N'dbo.pool_item', N'U') IS NOT NULL AND COL_LENGTH(N'dbo.pool_item', N'price_snapshot') IS NULL
BEGIN
    ALTER TABLE dbo.pool_item ADD price_snapshot DECIMAL(10,2) NULL;
    UPDATE pi SET price_snapshot = t.price
    FROM dbo.pool_item pi INNER JOIN dbo.textbook t ON pi.textbook_id = t.textbook_id
    WHERE pi.price_snapshot IS NULL;
END
GO

/* ---------- 二、基础测试数据（教材档案 + 已发布/未发布/已截止科目池） ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.textbook WHERE textbook_id = N'JC001')
    INSERT INTO dbo.textbook (textbook_id, textbook_name, isbn, author, publisher, price)
    VALUES (N'JC001', N'管理信息系统（第七版）', N'978-7-302-54321-1', N'薛华成', N'清华大学出版社', 45.00);
IF NOT EXISTS (SELECT 1 FROM dbo.textbook WHERE textbook_id = N'JC002')
    INSERT INTO dbo.textbook (textbook_id, textbook_name, isbn, author, publisher, price)
    VALUES (N'JC002', N'数据库系统概论（第六版）', N'978-7-04-059123-4', N'王珊、萨师煊', N'高等教育出版社', 52.00);
IF NOT EXISTS (SELECT 1 FROM dbo.textbook WHERE textbook_id = N'JC003')
    INSERT INTO dbo.textbook (textbook_id, textbook_name, isbn, author, publisher, price)
    VALUES (N'JC003', N'信息系统分析与设计', N'978-7-111-68812-3', N'王晓敏', N'机械工业出版社', 48.50);
IF NOT EXISTS (SELECT 1 FROM dbo.textbook WHERE textbook_id = N'JC004')
    INSERT INTO dbo.textbook (textbook_id, textbook_name, isbn, author, publisher, price)
    VALUES (N'JC004', N'未发布测试教材', N'978-7-000-00000-0', N'测试作者', N'测试出版社', 39.00);
GO

/* 科目池批次1：已发布、在订购窗口内（2026-2027-1，截止时间设至 2027-01-31 便于演示） */
IF NOT EXISTS (SELECT 1 FROM dbo.textbook_pool WHERE pool_id = N'KM20262027001')
    INSERT INTO dbo.textbook_pool VALUES
        (N'KM20262027001', N'2026-2027-1', N'2026-2027第一学期信管专业可选教材池', N'已发布',
         '2026-09-01 00:00:00', '2027-01-31 23:59:59');

/* 科目池批次2：未发布（用于测试异常流：非已发布科目池教材禁止订购） */
IF NOT EXISTS (SELECT 1 FROM dbo.textbook_pool WHERE pool_id = N'KM20262027002')
    INSERT INTO dbo.textbook_pool VALUES
        (N'KM20262027002', N'2026-2027-1', N'未发布草稿批次', N'未发布',
         '2026-09-01 00:00:00', '2027-01-31 23:59:59');

/* 科目池批次3：已截止（用于测试异常流：订购已截止） */
IF NOT EXISTS (SELECT 1 FROM dbo.textbook_pool WHERE pool_id = N'KM20262027003')
    INSERT INTO dbo.textbook_pool VALUES
        (N'KM20262027003', N'2026-2027-1', N'已截止测试批次', N'已发布',
         '2026-08-01 00:00:00', '2026-09-10 23:59:59');

/* 科目池批次4：已发布、在订购窗口内，但截止时间早于批次1（2026-12-31 vs 2027-01-31）
   用途：验证多科目池订单的逐明细截止时间与订单级最早截止时间口径（评审修改项②） */
IF NOT EXISTS (SELECT 1 FROM dbo.textbook_pool WHERE pool_id = N'KM20262027004')
    INSERT INTO dbo.textbook_pool VALUES
        (N'KM20262027004', N'2026-2027-1', N'2026-2027第一学期第二批可选教材池（截止较早）', N'已发布',
         '2026-09-01 00:00:00', '2026-12-31 23:59:59');
GO

IF NOT EXISTS (SELECT 1 FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC001')
    INSERT INTO dbo.pool_item (pool_id, textbook_id, course_name, target_class, max_qty, price_snapshot)
    VALUES (N'KM20262027001', N'JC001', N'管理信息系统', N'信管2403', 2, 45.00); -- 允许2册以便与M4样本S001订2册贯通
IF NOT EXISTS (SELECT 1 FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC002')
    INSERT INTO dbo.pool_item (pool_id, textbook_id, course_name, target_class, max_qty, price_snapshot)
    VALUES (N'KM20262027001', N'JC002', N'数据库原理与应用', N'信管2403', 1, 52.00);
IF NOT EXISTS (SELECT 1 FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC003')
    INSERT INTO dbo.pool_item (pool_id, textbook_id, course_name, target_class, max_qty, price_snapshot)
    VALUES (N'KM20262027001', N'JC003', N'信息系统分析与设计', N'信管2403', 1, 48.50);
IF NOT EXISTS (SELECT 1 FROM dbo.pool_item WHERE pool_id = N'KM20262027002' AND textbook_id = N'JC004')
    INSERT INTO dbo.pool_item (pool_id, textbook_id, course_name, target_class, max_qty, price_snapshot)
    VALUES (N'KM20262027002', N'JC004', N'未发布课程', N'信管2403', 1, 39.00);
IF NOT EXISTS (SELECT 1 FROM dbo.pool_item WHERE pool_id = N'KM20262027004' AND textbook_id = N'JC004')
    INSERT INTO dbo.pool_item (pool_id, textbook_id, course_name, target_class, max_qty, price_snapshot)
    VALUES (N'KM20262027004', N'JC004', N'信息系统项目管理（第二批）', N'信管2403', 2, 39.00);
GO

/* ---------- 三、M2 班级与 3 名贯通测试学生（衔接计划书阶段7步骤4 + 成员D S001） ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.class_info WHERE class_id = N'XG2403')
    INSERT INTO dbo.class_info (class_id, class_name, major, grade, student_count)
    VALUES (N'XG2403', N'信管2403', N'信息管理与信息系统', N'2024级', 35);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.student WHERE student_id = N'S001')
    INSERT INTO dbo.student (student_id, student_name, class_id, gender, phone)
    VALUES (N'S001', N'张三', N'XG2403', N'男', N'13800138001');
IF NOT EXISTS (SELECT 1 FROM dbo.student WHERE student_id = N'S002')
    INSERT INTO dbo.student (student_id, student_name, class_id, gender, phone)
    VALUES (N'S002', N'李四', N'XG2403', N'女', N'13800138002');
IF NOT EXISTS (SELECT 1 FROM dbo.student WHERE student_id = N'S003')
    INSERT INTO dbo.student (student_id, student_name, class_id, gender, phone)
    VALUES (N'S003', N'王五', N'XG2403', N'男', N'13800138003');
GO

/* ---------- 四、贯通订单样本（S001 有效订购 + S002 有效订购 + S003 已撤销订购） ---------- */
DECLARE @sem NVARCHAR(16) = N'2026-2027-1';

/* S001：订购 JC001 2册（45.00元），与成员D M4 样本 LQ20262027001 / TH20262027001 / JS20262027001 完全对应 */
IF NOT EXISTS (SELECT 1 FROM dbo.student_order WHERE order_id = N'SG20262027001')
BEGIN
    INSERT INTO dbo.student_order (order_id, student_id, semester, total_qty, total_amount, status, deadline_time)
    VALUES (N'SG20262027001', N'S001', @sem, 2, 90.00, N'已确认', '2027-01-31 23:59:59');

    INSERT INTO dbo.order_item (order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, status)
    SELECT N'SG20262027001', pool_item_id, N'JC001', N'S001', @sem, 2, 45.00, '2027-01-31 23:59:59', N'已确认'
    FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC001';
END

/* S002：订购 JC001 1册 + JC002 1册（有效订购） */
IF NOT EXISTS (SELECT 1 FROM dbo.student_order WHERE order_id = N'SG20262027002')
BEGIN
    INSERT INTO dbo.student_order (order_id, student_id, semester, total_qty, total_amount, status, deadline_time)
    VALUES (N'SG20262027002', N'S002', @sem, 2, 97.00, N'已确认', '2027-01-31 23:59:59');

    INSERT INTO dbo.order_item (order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, status)
    SELECT N'SG20262027002', pool_item_id, N'JC001', N'S002', @sem, 1, 45.00, '2027-01-31 23:59:59', N'已确认'
    FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC001';

    INSERT INTO dbo.order_item (order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, status)
    SELECT N'SG20262027002', pool_item_id, N'JC002', N'S002', @sem, 1, 52.00, '2027-01-31 23:59:59', N'已确认'
    FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC002';
END

/* S003 已取消样本单（用于验证 H2 口径：已取消不计入汇总；且撤销后 S003 可重新订购 JC003） */
IF NOT EXISTS (SELECT 1 FROM dbo.student_order WHERE order_id = N'SG20262027003')
BEGIN
    INSERT INTO dbo.student_order (order_id, student_id, semester, total_qty, total_amount, status, deadline_time, cancel_reason)
    VALUES (N'SG20262027003', N'S003', @sem, 1, 48.50, N'已取消', '2027-01-31 23:59:59', N'已有二手教材');

    INSERT INTO dbo.order_item (order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, status)
    SELECT N'SG20262027003', pool_item_id, N'JC003', N'S003', @sem, 1, 48.50, '2027-01-31 23:59:59', N'已取消'
    FROM dbo.pool_item WHERE pool_id = N'KM20262027001' AND textbook_id = N'JC003';
END
GO

/* ---------- 五、流水号表种子：与既有样本最大单号 SG20262027003 对齐，UC-07 下一单为 SG20262027004 ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.doc_no_seq WHERE doc_type = N'SG' AND semester = N'2026-2027-1')
    INSERT INTO dbo.doc_no_seq (doc_type, semester, current_no) VALUES (N'SG', N'2026-2027-1', 3);
GO

/* ---------- 六、登录身份映射提示（联调时由公共骨架登录账号映射到 student.user_id） ----------
   独立自测前，请把公共用户表里学生登录账号的 user_id 回写到学生档案，例如：
     UPDATE dbo.student
        SET user_id = (SELECT TOP 1 user_id FROM dbo.sys_user WHERE account = N'student01')
      WHERE student_id = N'S003' AND user_id IS NULL;
   （公共用户表最终表名/字段名以成员B统一后的 sys_user 为准；若列名不同请相应调整。） */

/* ---------- 七、H2 有效订购汇总自检查询（应返回 JC001=3册、JC002=1册，不含已取消的JC003） ---------- */
SELECT semester, textbook_id, SUM(qty) AS valid_total_qty, SUM(subtotal) AS valid_total_amount
FROM dbo.vw_valid_student_orders
GROUP BY semester, textbook_id
ORDER BY textbook_id;
GO
