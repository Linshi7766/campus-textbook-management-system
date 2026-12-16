/* ============================================================================
   校园教材征订管理系统  ——  成员C（林霆恩 · M2 学生订购售后）数据库建表脚本
   数据库管理系统：Microsoft SQL Server（2012 及以上）
   数据库名称：CampusTextbookDB（与成员D M4_建表_8张表.sql 统一）
   字符集 / 排序规则：NVARCHAR 统一存储中文，排序规则 Chinese_PRC_CI_AS
   金额：DECIMAL(10,2)    时间：DATETIME    数量：INT（单位：册）
   自增主键：BIGINT IDENTITY(1,1)（与 M4 外键 order_item_id 严格对齐）

   成员C负责的 4 张表：
     1. class_info     班级表
     2. student        学生表           （主键 student_id NVARCHAR(32)，被 M4 外键引用）
     3. student_order  学生订购单表     （单据号前缀 SG，主键 order_id NVARCHAR(32)）
     4. order_item     订购明细表       （主键 order_item_id BIGINT IDENTITY(1,1)，被 M4 外键引用）

   建表顺序（依赖在前）：
     系统用户表 sys_user（成员B，可选外键） / 教材表 textbook（成员A） / 科目池明细 pool_item（成员A）
     → 本模块 4 张表（class_info → student → student_order → order_item）
     → 成员D M4 的 8 张表（return_request / pickup_record / settlement 等）

   说明：跨模块外键采用 IF OBJECT_ID(...) IS NOT NULL 防护，便于独立自测与全组汇总联调。
   ============================================================================ */

SET NOCOUNT ON;
GO

/* 若数据库不存在则创建（首次部署时执行，已有库自动跳过） */
IF DB_ID(N'CampusTextbookDB') IS NULL
BEGIN
    CREATE DATABASE CampusTextbookDB COLLATE Chinese_PRC_CI_AS;
END
GO

USE CampusTextbookDB;
GO

/* ============================================================================
   1. 班级表 class_info
   ============================================================================ */
IF OBJECT_ID(N'dbo.class_info', N'U') IS NOT NULL DROP TABLE dbo.class_info;
GO
CREATE TABLE dbo.class_info (
    class_id      NVARCHAR(32)  NOT NULL,               -- 主键，班级编号（如 XG2403）
    class_name    NVARCHAR(50)  NOT NULL,               -- 班级名称（如 信管2403）
    major         NVARCHAR(60)  NOT NULL,               -- 专业名称（如 信息管理与信息系统）
    grade         NVARCHAR(16)  NOT NULL,               -- 年级（如 2024级）
    college       NVARCHAR(60)  NOT NULL CONSTRAINT DF_class_college DEFAULT (N'管理科学与工程学院'),
    student_count INT           NOT NULL CONSTRAINT DF_class_cnt DEFAULT 0, -- 班级人数
    created_at    DATETIME      NOT NULL CONSTRAINT DF_class_created DEFAULT (GETDATE()),
    remark        NVARCHAR(200) NULL,
    CONSTRAINT PK_class_info PRIMARY KEY CLUSTERED (class_id),
    CONSTRAINT UQ_class_name UNIQUE (class_name),
    CONSTRAINT CK_class_cnt CHECK (student_count >= 0)
);
GO

/* ============================================================================
   2. 学生表 student
      与 M4 对齐：主键 student_id NVARCHAR(32)（已被 M4 return_request / pickup_record / settlement 引用）
   ============================================================================ */
IF OBJECT_ID(N'dbo.student', N'U') IS NOT NULL DROP TABLE dbo.student;
GO
CREATE TABLE dbo.student (
    student_id    NVARCHAR(32)  NOT NULL,               -- 主键，学号/学生编号（如 S001 / 2024012046）
    user_id       BIGINT        NULL,                   -- 外键→sys_user(成员B)，登录账号关联
    student_name  NVARCHAR(50)  NOT NULL,               -- 学生姓名
    class_id      NVARCHAR(32)  NOT NULL,               -- 外键→class_info，所属班级
    gender        NVARCHAR(4)   NULL,                   -- 性别：男 / 女
    phone         NVARCHAR(20)  NULL,                   -- 联系电话
    email         NVARCHAR(80)  NULL,                   -- 电子邮箱
    status        NVARCHAR(10)  NOT NULL CONSTRAINT DF_student_status DEFAULT (N'在读'),
                                                        -- 学籍状态：在读 / 休学 / 毕业
    created_at    DATETIME      NOT NULL CONSTRAINT DF_student_created DEFAULT (GETDATE()),
    remark        NVARCHAR(200) NULL,
    CONSTRAINT PK_student PRIMARY KEY CLUSTERED (student_id),
    CONSTRAINT FK_student_class FOREIGN KEY (class_id) REFERENCES dbo.class_info(class_id),
    CONSTRAINT CK_student_gender CHECK (gender IS NULL OR gender IN (N'男', N'女')),
    CONSTRAINT CK_student_status CHECK (status IN (N'在读', N'休学', N'毕业'))
);
GO

/* ============================================================================
   3. 学生订购单表 student_order   （单据号：SG + 学年学期去横杠 + 流水号）
      状态（表7冻结）：待确认 / 已确认 / 部分领取 / 已完成 / 已取消
      有效订购口径（H2）：已提交且未撤销（status <> N'已取消'）、submit_time <= deadline_time
   ============================================================================ */
IF OBJECT_ID(N'dbo.student_order', N'U') IS NOT NULL DROP TABLE dbo.student_order;
GO
CREATE TABLE dbo.student_order (
    order_id      NVARCHAR(32)  NOT NULL,               -- 主键，订购单号 SG+学年学期+流水号（如 SG20262027001）
    student_id    NVARCHAR(32)  NOT NULL,               -- 外键→student
    semester      NVARCHAR(16)  NOT NULL,               -- 学年学期（如 2026-2027-1），跨学期不混算
    total_qty     INT           NOT NULL CONSTRAINT DF_sorder_qty DEFAULT 0,      -- 订购总册数
    total_amount  DECIMAL(10,2) NOT NULL CONSTRAINT DF_sorder_amt DEFAULT (0.00), -- 订购总金额（单价快照合计）
    status        NVARCHAR(10)  NOT NULL CONSTRAINT DF_sorder_status DEFAULT (N'已确认'),
                                                        -- 状态：待确认/已确认/部分领取/已完成/已取消
    submit_time   DATETIME      NOT NULL CONSTRAINT DF_sorder_submit DEFAULT (GETDATE()), -- 提交时间
    deadline_time DATETIME      NULL,                   -- 本批次订购截止时间（快照）
    cancel_reason NVARCHAR(200) NULL,                   -- 撤销原因（status=已取消时填写）
    created_at    DATETIME      NOT NULL CONSTRAINT DF_sorder_created DEFAULT (GETDATE()),
    updated_at    DATETIME      NOT NULL CONSTRAINT DF_sorder_updated DEFAULT (GETDATE()),
    remark        NVARCHAR(500) NULL,
    CONSTRAINT PK_student_order PRIMARY KEY CLUSTERED (order_id),
    CONSTRAINT FK_sorder_student FOREIGN KEY (student_id) REFERENCES dbo.student(student_id),
    CONSTRAINT CK_sorder_qty CHECK (total_qty >= 0),
    CONSTRAINT CK_sorder_amt CHECK (total_amount >= 0),
    CONSTRAINT CK_sorder_status CHECK (status IN (N'待确认', N'已确认', N'部分领取', N'已完成', N'已取消'))
);
GO

/* ============================================================================
   4. 订购明细表 order_item
      与 M4 对齐：主键 order_item_id BIGINT IDENTITY(1,1)
                 完整包含 M4 占位表所需列：order_id, textbook_id, student_id, qty, unit_price, status
      规则：
        - 仅已发布科目池（pool_item）中的教材可订购（H1）
        - unit_price 取下单时教材档案单价快照，不随档案调价变动
        - 退换申请另起 TH 单据，不冲减本表原始订数（H2）；M4 回滚/领取结果回写 picked_qty/status（H5）
   ============================================================================ */
IF OBJECT_ID(N'dbo.order_item', N'U') IS NOT NULL DROP TABLE dbo.order_item;
GO
CREATE TABLE dbo.order_item (
    order_item_id BIGINT IDENTITY(1,1) NOT NULL,        -- 主键，订购明细ID（被 M4 外键引用）
    order_id      NVARCHAR(32)  NOT NULL,               -- 外键→student_order
    pool_item_id  BIGINT        NULL,                   -- 外键→pool_item(成员A)，来源科目池明细
    textbook_id   NVARCHAR(32)  NOT NULL,               -- 外键→textbook(成员A)，教材编号
    student_id    NVARCHAR(32)  NOT NULL,               -- 冗余外键→student，便于按学生防重与查询
    semester      NVARCHAR(16)  NOT NULL,               -- 学年学期
    qty           INT           NOT NULL,               -- 订购数量（册），>0 且 ≤ 科目池限购上限
    unit_price    DECIMAL(10,2) NOT NULL,               -- 下单时单价快照（元，两位小数）
    subtotal      AS (CONVERT(DECIMAL(10,2), qty * unit_price)) PERSISTED, -- 明细小计
    picked_qty    INT           NOT NULL CONSTRAINT DF_oitem_picked DEFAULT 0, -- 已领取数量（H5由M4回写）
    status        NVARCHAR(10)  NOT NULL CONSTRAINT DF_oitem_status DEFAULT (N'已确认'),
                                                        -- 状态：待确认/已确认/部分领取/已完成/已取消
    created_at    DATETIME      NOT NULL CONSTRAINT DF_oitem_created DEFAULT (GETDATE()),
    updated_at    DATETIME      NOT NULL CONSTRAINT DF_oitem_updated DEFAULT (GETDATE()),
    remark        NVARCHAR(300) NULL,
    CONSTRAINT PK_order_item PRIMARY KEY CLUSTERED (order_item_id),
    CONSTRAINT FK_oitem_order FOREIGN KEY (order_id) REFERENCES dbo.student_order(order_id),
    CONSTRAINT FK_oitem_student FOREIGN KEY (student_id) REFERENCES dbo.student(student_id),
    CONSTRAINT CK_oitem_qty CHECK (qty > 0 AND picked_qty >= 0 AND picked_qty <= qty),
    CONSTRAINT CK_oitem_price CHECK (unit_price >= 0),
    CONSTRAINT CK_oitem_status CHECK (status IN (N'待确认', N'已确认', N'部分领取', N'已完成', N'已取消'))
);
GO

/* ============================================================================
   跨模块外键约束（上游表存在时自动附加，兼容独立自测与全组汇总脚本）
   ============================================================================ */
IF OBJECT_ID(N'dbo.sys_user', N'U') IS NOT NULL AND
   NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_student_user')
    ALTER TABLE dbo.student ADD CONSTRAINT FK_student_user
        FOREIGN KEY (user_id) REFERENCES dbo.sys_user(user_id);
GO
IF OBJECT_ID(N'dbo.textbook', N'U') IS NOT NULL AND
   NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_oitem_textbook')
    ALTER TABLE dbo.order_item ADD CONSTRAINT FK_oitem_textbook
        FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id);
GO
IF OBJECT_ID(N'dbo.pool_item', N'U') IS NOT NULL AND
   NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_oitem_poolitem')
    ALTER TABLE dbo.order_item ADD CONSTRAINT FK_oitem_poolitem
        FOREIGN KEY (pool_item_id) REFERENCES dbo.pool_item(pool_item_id);
GO

/* ============================================================================
   索引与防重复有效订购筛选唯一索引（SQL Server Filtered Unique Index）
   规则：同一学生、同一学期、同一教材，仅允许存在一条有效订购（非已取消）
   ============================================================================ */
CREATE UNIQUE NONCLUSTERED INDEX UX_oitem_active_stu_sem_book
    ON dbo.order_item(student_id, semester, textbook_id)
    WHERE status <> N'已取消';
GO
CREATE NONCLUSTERED INDEX IX_student_class ON dbo.student(class_id);
CREATE NONCLUSTERED INDEX IX_sorder_student_sem ON dbo.student_order(student_id, semester, status);
CREATE NONCLUSTERED INDEX IX_oitem_sem_book ON dbo.order_item(semester, textbook_id, status);
GO

/* ============================================================================
   跨模块对接视图（H2：M2 → M3 有效学生订购汇总视图，供成员B UC-11/UC-12 查询）
   口径：仅统计状态非“已取消”且在截止时间前提交的有效订购明细
   ============================================================================ */
IF OBJECT_ID(N'dbo.vw_valid_student_orders', N'V') IS NOT NULL DROP VIEW dbo.vw_valid_student_orders;
GO
CREATE VIEW dbo.vw_valid_student_orders AS
SELECT
    oi.semester,
    oi.textbook_id,
    oi.order_item_id,
    oi.order_id,
    oi.student_id,
    oi.qty,
    oi.unit_price,
    oi.subtotal,
    so.submit_time,
    so.status AS order_status
FROM dbo.order_item oi
INNER JOIN dbo.student_order so ON oi.order_id = so.order_id
WHERE so.status <> N'已取消'
  AND oi.status <> N'已取消'
  AND (so.deadline_time IS NULL OR so.submit_time <= so.deadline_time);
GO

PRINT N'M2 四张表、外键约束、防重索引及 H2 有效订购视图创建完成。';
GO
