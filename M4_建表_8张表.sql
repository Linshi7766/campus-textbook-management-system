/* ============================================================================
   校园教材征订管理系统  ——  成员D（M4 入库核算售后）数据库建表脚本
   数据库管理系统：Microsoft SQL Server（2012 及以上）
   字符集 / 排序规则：NVARCHAR 统一存储中文，排序规则 Chinese_PRC_CI_AS
   金额：DECIMAL(10,2)    时间：DATETIME    数量：INT（单位：册）

   成员D负责的 8 张表：
     1. return_request   退换申请表       (单据号前缀 TH，成员C提出/成员D处理)
     2. acceptance_receipt 验收单表        (单据号前缀 YS)
     3. inbound_receipt   入库单表         (单据号前缀 RK)
     4. inventory_ledger  库存台账表       (按 教材+学期 一行)
     5. inventory_flow    库存流水表       (每次库存变动一行)
     6. pickup_record     领取记录表       (单据号前缀 LQ)
     7. settlement        结算单表         (单据号前缀 JS)
     8. settlement_item   结算明细表

   建表顺序（依赖在前）：
     教材表 textbook（成员A） → 采购订单 purchase_order / 订单明细 po_item（成员B）
     → 学生 student / 订购明细 order_item（成员C） → 本模块 8 张表
   说明：本脚本只创建 M4 的 8 张表，跨模块外键引用上述上游表的主键列。
        若需单独测试，请先执行 M4_测试_依赖占位与样本数据.sql。
   ============================================================================ */

SET NOCOUNT ON;
GO

/* 若数据库不存在则创建（首次部署时执行，已有库可跳过本段） */
IF DB_ID(N'CampusTextbookDB') IS NULL
BEGIN
    CREATE DATABASE CampusTextbookDB
        ON PRIMARY (NAME = CampusTextbookDB_data,
                    FILENAME = N'C:\DB\CampusTextbookDB_data.mdf',
                    SIZE = 100MB, FILEGROWTH = 10MB)
        LOG ON (NAME = CampusTextbookDB_log,
                FILENAME = N'C:\DB\CampusTextbookDB_log.ldf',
                SIZE = 50MB, FILEGROWTH = 10MB);
END
GO

USE CampusTextbookDB;
GO

/* ============================================================================
   1. 退换申请表 return_request   （单据号：TH + 学年学期 + 流水号）
      关联：订购明细 order_item（成员C），领取记录 pickup_record（本模块）
      状态：待处理 / 已同意 / 已拒绝 / 已完成
   ============================================================================ */
IF OBJECT_ID(N'dbo.return_request', N'U') IS NOT NULL DROP TABLE dbo.return_request;
GO
CREATE TABLE dbo.return_request (
    return_id       BIGINT IDENTITY(1,1) NOT NULL,      -- 主键，退换申请内部标识
    return_no       NVARCHAR(32)  NOT NULL,             -- 退换单号 TH+学年学期+流水号，唯一
    order_item_id   BIGINT        NOT NULL,             -- 外键→order_item(成员C)，所退/换的订购明细
    pickup_id       BIGINT        NULL,                 -- 外键→pickup_record，关联领取记录（换货/退货回滚用）
    student_id      NVARCHAR(32)  NOT NULL,             -- 外键→student(成员C)，申请人
    textbook_id     NVARCHAR(32)  NOT NULL,             -- 外键→textbook(成员A)，教材
    semester        NVARCHAR(16)  NOT NULL,             -- 学年学期，如 2026-2027-1
    return_type     NVARCHAR(10)  NOT NULL,             -- 申请类型：退货 / 换货
    reason          NVARCHAR(200) NOT NULL,             -- 申请原因：缺页/错发/损坏等
    apply_qty       INT           NOT NULL,             -- 申请数量（册），>0
    status          NVARCHAR(10)  NOT NULL CONSTRAINT DF_return_status DEFAULT (N'待处理'),
                                                        -- 状态：待处理/已同意/已拒绝/已完成
    rollback_qty    INT           NOT NULL CONSTRAINT DF_return_rollback DEFAULT 0,
                                                        -- 实际回滚数量（同意后由M4处理回填）
    refund_amount   DECIMAL(10,2) NOT NULL CONSTRAINT DF_return_refund DEFAULT (0.00),
                                                        -- 退货金额=单价快照×回滚数量，保留两位
    shortage_flag   NVARCHAR(10)  NULL,                 -- 缺书待补标记：缺书待补 / 无需补订
    handler         NVARCHAR(32)  NULL,                 -- 处理人（教材管理员账号）
    handle_result   NVARCHAR(200) NULL,                 -- 处理结果说明
    apply_date      DATETIME      NOT NULL CONSTRAINT DF_return_applydate DEFAULT (GETDATE()),
    handle_date     DATETIME      NULL,                 -- 处理时间
    remark          NVARCHAR(500) NULL,                 -- 备注
    CONSTRAINT PK_return_request PRIMARY KEY CLUSTERED (return_id),
    CONSTRAINT UQ_return_no UNIQUE (return_no),
    CONSTRAINT CK_return_qty CHECK (apply_qty > 0 AND rollback_qty >= 0),
    CONSTRAINT CK_return_type CHECK (return_type IN (N'退货', N'换货')),
    CONSTRAINT CK_return_status CHECK (status IN (N'待处理', N'已同意', N'已拒绝', N'已完成')),
    CONSTRAINT CK_return_amount CHECK (refund_amount >= 0)
);
GO

/* ============================================================================
   2. 验收单表 acceptance_receipt  （单据号：YS + 学年学期 + 流水号）
      粒度：一行 = 一条订单明细的验收结果（同一到货批次共用同一验收单号）
      关联：订单明细 po_item（成员B），采购订单 purchase_order（成员B）
      规则：验收合格数 ≤ 实到数 ≤ 订单数；入库数 = 验收合格数
   ============================================================================ */
IF OBJECT_ID(N'dbo.acceptance_receipt', N'U') IS NOT NULL DROP TABLE dbo.acceptance_receipt;
GO
CREATE TABLE dbo.acceptance_receipt (
    receipt_id      BIGINT IDENTITY(1,1) NOT NULL,      -- 主键，验收明细标识
    receipt_no      NVARCHAR(32)  NOT NULL,             -- 验收单号 YS+学年学期+流水号
    po_id           NVARCHAR(32)  NOT NULL,             -- 外键→purchase_order(成员B)
    po_item_id      BIGINT        NOT NULL,             -- 外键→po_item(成员B)，验收以订单明细为上限
    textbook_id     NVARCHAR(32)  NOT NULL,             -- 外键→textbook(成员A)
    semester        NVARCHAR(16)  NOT NULL,             -- 学年学期
    order_qty       INT           NOT NULL,             -- 订单数（下单时快照，验收上限）
    arrived_qty     INT           NOT NULL,             -- 实到数（≤订单数）
    passed_qty      INT           NOT NULL,             -- 验收合格数（≤实到数），据此入库
    diff_qty        AS (arrived_qty - passed_qty) PERSISTED,  -- 差异数=实到-合格（短缺/不合格）
    quality_result  NVARCHAR(10)  NULL,                 -- 质量结论：合格/不合格/部分不合格
    variance_note   NVARCHAR(300) NULL,                 -- 差异说明，交M3催单或补订（H4）
    checker         NVARCHAR(32)  NULL,                 -- 验收人（教材管理员）
    check_date      DATETIME      NOT NULL CONSTRAINT DF_receipt_date DEFAULT (GETDATE()),
    status          NVARCHAR(10)  NOT NULL CONSTRAINT DF_receipt_status DEFAULT (N'已验收'),
                                                        -- 状态：部分到货/已验收/已完成
    remark          NVARCHAR(500) NULL,
    CONSTRAINT PK_acceptance PRIMARY KEY CLUSTERED (receipt_id),
    CONSTRAINT UQ_receipt_no_item UNIQUE (receipt_no, po_item_id),
    CONSTRAINT CK_receipt_qty CHECK (arrived_qty >= 0 AND passed_qty >= 0
                                     AND passed_qty <= arrived_qty AND arrived_qty <= order_qty)
);
GO

/* ============================================================================
   3. 入库单表 inbound_receipt   （单据号：RK + 学年学期 + 流水号）
      关联：验收单 acceptance_receipt（本模块），教材 textbook（成员A）
      规则：入库数 = 验收合格数；入库后更新库存台账与库存流水
   ============================================================================ */
IF OBJECT_ID(N'dbo.inbound_receipt', N'U') IS NOT NULL DROP TABLE dbo.inbound_receipt;
GO
CREATE TABLE dbo.inbound_receipt (
    inbound_id      BIGINT IDENTITY(1,1) NOT NULL,      -- 主键，入库明细标识
    inbound_no      NVARCHAR(32)  NOT NULL,             -- 入库单号 RK+学年学期+流水号
    receipt_id      BIGINT        NOT NULL,             -- 外键→acceptance_receipt
    textbook_id     NVARCHAR(32)  NOT NULL,             -- 外键→textbook(成员A)
    semester        NVARCHAR(16)  NOT NULL,
    inbound_qty     INT           NOT NULL,             -- 入库数=验收合格数
    unit_cost       DECIMAL(10,2) NULL,                 -- 入库成本单价（采购价快照，可选）
    inbound_date    DATETIME      NOT NULL CONSTRAINT DF_inbound_date DEFAULT (GETDATE()),
    operator        NVARCHAR(32)  NULL,                 -- 入库经办人
    status          NVARCHAR(10)  NOT NULL CONSTRAINT DF_inbound_status DEFAULT (N'已入库'),
    remark          NVARCHAR(500) NULL,
    CONSTRAINT PK_inbound PRIMARY KEY CLUSTERED (inbound_id),
    CONSTRAINT UQ_inbound_no UNIQUE (inbound_no, textbook_id),
    CONSTRAINT CK_inbound_qty CHECK (inbound_qty >= 0)
);
GO

/* ============================================================================
   4. 库存台账表 inventory_ledger   （按 教材 + 学期 唯一一行）
      口径：在库数量 = 期初 + 累计验收入库合格数 + 退回回滚可流通数
                      − 累计领取数 − 累计报损数
            锁定数量 = 已入库对应有效订购中尚未领取的数量
            可用库存 = 在库数量 − 锁定数量（用于M3最终订数抵扣与换货，H4）
   ============================================================================ */
IF OBJECT_ID(N'dbo.inventory_ledger', N'U') IS NOT NULL DROP TABLE dbo.inventory_ledger;
GO
CREATE TABLE dbo.inventory_ledger (
    ledger_id            BIGINT IDENTITY(1,1) NOT NULL, -- 主键
    textbook_id          NVARCHAR(32) NOT NULL,         -- 外键→textbook(成员A)
    semester             NVARCHAR(16) NOT NULL,         -- 学年学期（跨学期不混算）
    open_qty             INT NOT NULL CONSTRAINT DF_ledger_open DEFAULT 0,   -- 期初库存
    cumulative_in_qty    INT NOT NULL CONSTRAINT DF_ledger_in DEFAULT 0,     -- 累计验收入库合格数
    return_circulating_qty INT NOT NULL CONSTRAINT DF_ledger_ret DEFAULT 0,  -- 累计退回回滚可流通数
    cumulative_pickup_qty  INT NOT NULL CONSTRAINT DF_ledger_pick DEFAULT 0, -- 累计领取数
    scrap_qty            INT NOT NULL CONSTRAINT DF_ledger_scrap DEFAULT 0,  -- 累计报损数
    locked_qty           INT NOT NULL CONSTRAINT DF_ledger_lock DEFAULT 0,   -- 锁定数量
    in_stock_qty         AS (open_qty + cumulative_in_qty + return_circulating_qty
                             - cumulative_pickup_qty - scrap_qty) PERSISTED, -- 在库数量
    available_qty        AS (open_qty + cumulative_in_qty + return_circulating_qty
                             - cumulative_pickup_qty - scrap_qty - locked_qty) PERSISTED, -- 可用库存
    updated_at           DATETIME NOT NULL CONSTRAINT DF_ledger_upd DEFAULT (GETDATE()),
    CONSTRAINT PK_inventory_ledger PRIMARY KEY CLUSTERED (ledger_id),
    CONSTRAINT UQ_ledger_textbook_semester UNIQUE (textbook_id, semester),
    CONSTRAINT CK_ledger_qty CHECK (open_qty >= 0 AND cumulative_in_qty >= 0
        AND return_circulating_qty >= 0 AND cumulative_pickup_qty >= 0
        AND scrap_qty >= 0 AND locked_qty >= 0)
);
GO

/* ============================================================================
   5. 库存流水表 inventory_flow   （每次库存变动登记一行，可追溯）
      flow_type：期初 / 验收入库 / 领取出库 / 退货回滚 / 换货入库 / 报损 / 锁定 / 解锁
   ============================================================================ */
IF OBJECT_ID(N'dbo.inventory_flow', N'U') IS NOT NULL DROP TABLE dbo.inventory_flow;
GO
CREATE TABLE dbo.inventory_flow (
    flow_id       BIGINT IDENTITY(1,1) NOT NULL,        -- 主键
    textbook_id   NVARCHAR(32) NOT NULL,                -- 外键→textbook(成员A)
    semester      NVARCHAR(16) NOT NULL,
    flow_type     NVARCHAR(10) NOT NULL,                -- 变动类型
    change_qty    INT          NOT NULL,                -- 变动数量（入库为正，出库为负）
    balance_qty   INT          NOT NULL,                -- 变动后在库数量（快照）
    ref_type      NVARCHAR(16) NULL,                    -- 关联单据类型：YS/RK/LQ/TH/JS
    ref_no        NVARCHAR(32) NULL,                    -- 关联单据号
    operator      NVARCHAR(32) NULL,
    flow_time     DATETIME     NOT NULL CONSTRAINT DF_flow_time DEFAULT (GETDATE()),
    remark        NVARCHAR(500) NULL,
    CONSTRAINT PK_inventory_flow PRIMARY KEY CLUSTERED (flow_id),
    CONSTRAINT CK_flow_type CHECK (flow_type IN (N'期初', N'验收入库', N'领取出库',
        N'退货回滚', N'换货入库', N'报损', N'锁定', N'解锁'))
);
GO

/* ============================================================================
   6. 领取记录表 pickup_record   （单据号：LQ + 学年学期 + 流水号）
      关联：订购明细 order_item（成员C），教材 textbook（成员A）
      规则：领取数量不超过有效订购数量；领取后锁定数减少、在库数减少
   ============================================================================ */
IF OBJECT_ID(N'dbo.pickup_record', N'U') IS NOT NULL DROP TABLE dbo.pickup_record;
GO
CREATE TABLE dbo.pickup_record (
    pickup_id        BIGINT IDENTITY(1,1) NOT NULL,     -- 主键
    pickup_no        NVARCHAR(32) NOT NULL,             -- 领取单号 LQ+学年学期+流水号
    order_item_id    BIGINT       NOT NULL,             -- 外键→order_item(成员C)
    student_id       NVARCHAR(32) NOT NULL,             -- 外键→student(成员C)
    textbook_id      NVARCHAR(32) NOT NULL,             -- 外键→textbook(成员A)
    semester         NVARCHAR(16) NOT NULL,
    pickup_qty       INT          NOT NULL,             -- 本次领取数量（≤有效订购数）
    unit_price       DECIMAL(10,2) NOT NULL,            -- 订购时单价快照（费用核算依据）
    pickup_date      DATETIME     NOT NULL CONSTRAINT DF_pickup_date DEFAULT (GETDATE()),
    status           NVARCHAR(10) NOT NULL CONSTRAINT DF_pickup_status DEFAULT (N'已领取'),
                                                        -- 状态：已领取/部分领取/已退货/已换货
    operator         NVARCHAR(32) NULL,
    remark           NVARCHAR(500) NULL,
    CONSTRAINT PK_pickup PRIMARY KEY CLUSTERED (pickup_id),
    CONSTRAINT UQ_pickup_no UNIQUE (pickup_no),
    CONSTRAINT CK_pickup_qty CHECK (pickup_qty > 0),
    CONSTRAINT CK_pickup_amount CHECK (unit_price >= 0)
);
GO

/* ============================================================================
   7. 结算单表 settlement   （单据号：JS + 学年学期 + 流水号，按 学生+学期 一单）
      规则：教材费用 = 订购时单价 × 实际领取数量 − 退货金额（H5 回写M2）
            金额保留两位小数；状态：待确认/已确认
   ============================================================================ */
IF OBJECT_ID(N'dbo.settlement', N'U') IS NOT NULL DROP TABLE dbo.settlement;
GO
CREATE TABLE dbo.settlement (
    settlement_id      BIGINT IDENTITY(1,1) NOT NULL,   -- 主键
    settlement_no      NVARCHAR(32) NOT NULL,           -- 结算单号 JS+学年学期+流水号
    student_id         NVARCHAR(32) NOT NULL,           -- 外键→student(成员C)
    semester           NVARCHAR(16) NOT NULL,
    total_pickup_amount DECIMAL(10,2) NOT NULL CONSTRAINT DF_set_pick DEFAULT (0.00), -- 领取金额合计
    total_refund_amount DECIMAL(10,2) NOT NULL CONSTRAINT DF_set_refund DEFAULT (0.00), -- 退货金额合计
    actual_amount      AS (total_pickup_amount - total_refund_amount) PERSISTED,       -- 应收=领取-退货
    status             NVARCHAR(10) NOT NULL CONSTRAINT DF_set_status DEFAULT (N'待确认'),
                                                        -- 状态：待确认/已确认
    confirm_by         NVARCHAR(32) NULL,               -- 确认人
    confirm_date       DATETIME     NULL,
    created_at         DATETIME     NOT NULL CONSTRAINT DF_set_created DEFAULT (GETDATE()),
    remark             NVARCHAR(500) NULL,
    CONSTRAINT PK_settlement PRIMARY KEY CLUSTERED (settlement_id),
    CONSTRAINT UQ_settlement_no UNIQUE (settlement_no),
    CONSTRAINT UQ_settlement_stu_sem UNIQUE (student_id, semester), -- 防重复结算
    CONSTRAINT CK_set_status CHECK (status IN (N'待确认', N'已确认')),
    CONSTRAINT CK_set_amount CHECK (total_pickup_amount >= 0 AND total_refund_amount >= 0)
);
GO

/* ============================================================================
   8. 结算明细表 settlement_item
      关联：领取记录 pickup_record、退换申请 return_request（本模块）
      来源类型：领取（金额为正）/ 退货（金额为负，冲减教材费用）
   ============================================================================ */
IF OBJECT_ID(N'dbo.settlement_item', N'U') IS NOT NULL DROP TABLE dbo.settlement_item;
GO
CREATE TABLE dbo.settlement_item (
    item_id       BIGINT IDENTITY(1,1) NOT NULL,        -- 主键
    settlement_id BIGINT       NOT NULL,                -- 外键→settlement
    source_type   NVARCHAR(10) NOT NULL,                -- 来源：领取/退货
    pickup_id     BIGINT       NULL,                    -- 外键→pickup_record（source_type=领取）
    return_id     BIGINT       NULL,                    -- 外键→return_request（source_type=退货）
    textbook_id   NVARCHAR(32) NOT NULL,                -- 外键→textbook(成员A)
    qty           INT          NOT NULL,                -- 数量（领取为正，退货为回滚数量）
    unit_price    DECIMAL(10,2) NOT NULL,               -- 单价快照
    amount        DECIMAL(10,2) NOT NULL,               -- 金额：领取 +单价×数量；退货 −单价×数量
    remark        NVARCHAR(500) NULL,
    CONSTRAINT PK_settlement_item PRIMARY KEY CLUSTERED (item_id),
    CONSTRAINT CK_item_source CHECK (source_type IN (N'领取', N'退货')),
    CONSTRAINT CK_item_qty CHECK (qty > 0)
);
GO

/* ============================================================================
   跨模块外键约束（上游表须已存在，见 M4_测试_依赖占位与样本数据.sql）
   采用先判断后添加，便于与全组汇总脚本兼容
   ============================================================================ */
IF OBJECT_ID(N'dbo.purchase_order', N'U') IS NOT NULL AND
   NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_receipt_po')
    ALTER TABLE dbo.acceptance_receipt ADD CONSTRAINT FK_receipt_po
        FOREIGN KEY (po_id) REFERENCES dbo.purchase_order(po_id);
GO
IF OBJECT_ID(N'dbo.po_item', N'U') IS NOT NULL AND
   NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_receipt_poitem')
    ALTER TABLE dbo.acceptance_receipt ADD CONSTRAINT FK_receipt_poitem
        FOREIGN KEY (po_item_id) REFERENCES dbo.po_item(po_item_id);
GO
IF OBJECT_ID(N'dbo.textbook', N'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_receipt_textbook')
        ALTER TABLE dbo.acceptance_receipt ADD CONSTRAINT FK_receipt_textbook
            FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_inbound_textbook')
        ALTER TABLE dbo.inbound_receipt ADD CONSTRAINT FK_inbound_textbook
            FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pickup_textbook')
        ALTER TABLE dbo.pickup_record ADD CONSTRAINT FK_pickup_textbook
            FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ledger_textbook')
        ALTER TABLE dbo.inventory_ledger ADD CONSTRAINT FK_ledger_textbook
            FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_return_textbook')
        ALTER TABLE dbo.return_request ADD CONSTRAINT FK_return_textbook
            FOREIGN KEY (textbook_id) REFERENCES dbo.textbook(textbook_id);
END
GO
IF OBJECT_ID(N'dbo.student', N'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_return_student')
        ALTER TABLE dbo.return_request ADD CONSTRAINT FK_return_student
            FOREIGN KEY (student_id) REFERENCES dbo.student(student_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pickup_student')
        ALTER TABLE dbo.pickup_record ADD CONSTRAINT FK_pickup_student
            FOREIGN KEY (student_id) REFERENCES dbo.student(student_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_settlement_student')
        ALTER TABLE dbo.settlement ADD CONSTRAINT FK_settlement_student
            FOREIGN KEY (student_id) REFERENCES dbo.student(student_id);
END
GO
IF OBJECT_ID(N'dbo.order_item', N'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_return_orderitem')
        ALTER TABLE dbo.return_request ADD CONSTRAINT FK_return_orderitem
            FOREIGN KEY (order_item_id) REFERENCES dbo.order_item(order_item_id);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pickup_orderitem')
        ALTER TABLE dbo.pickup_record ADD CONSTRAINT FK_pickup_orderitem
            FOREIGN KEY (order_item_id) REFERENCES dbo.order_item(order_item_id);
END
GO

/* 模块内外键 */
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_return_pickup')
    ALTER TABLE dbo.return_request ADD CONSTRAINT FK_return_pickup
        FOREIGN KEY (pickup_id) REFERENCES dbo.pickup_record(pickup_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_inbound_receipt')
    ALTER TABLE dbo.inbound_receipt ADD CONSTRAINT FK_inbound_receipt
        FOREIGN KEY (receipt_id) REFERENCES dbo.acceptance_receipt(receipt_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_setitem_settlement')
    ALTER TABLE dbo.settlement_item ADD CONSTRAINT FK_setitem_settlement
        FOREIGN KEY (settlement_id) REFERENCES dbo.settlement(settlement_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_setitem_pickup')
    ALTER TABLE dbo.settlement_item ADD CONSTRAINT FK_setitem_pickup
        FOREIGN KEY (pickup_id) REFERENCES dbo.pickup_record(pickup_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_setitem_return')
    ALTER TABLE dbo.settlement_item ADD CONSTRAINT FK_setitem_return
        FOREIGN KEY (return_id) REFERENCES dbo.return_request(return_id);
GO

/* ============================================================================
   索引（按查询频次：教材+学期、单据号、学生+学期）
   ============================================================================ */
CREATE NONCLUSTERED INDEX IX_receipt_semester ON dbo.acceptance_receipt(semester, textbook_id);
CREATE NONCLUSTERED INDEX IX_inbound_semester ON dbo.inbound_receipt(semester, textbook_id);
CREATE NONCLUSTERED INDEX IX_flow_textbook ON dbo.inventory_flow(textbook_id, semester, flow_time);
CREATE NONCLUSTERED INDEX IX_pickup_student ON dbo.pickup_record(student_id, semester);
CREATE NONCLUSTERED INDEX IX_return_status ON dbo.return_request(status, semester);
CREATE NONCLUSTERED INDEX IX_setitem_settlement ON dbo.settlement_item(settlement_id);
GO

PRINT N'M4 八张表及约束、索引创建完成。';
GO
