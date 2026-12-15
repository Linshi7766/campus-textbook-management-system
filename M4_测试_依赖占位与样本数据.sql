/* ============================================================================
   成员D M4 模块 —— 依赖表占位 + 联调样本数据 + 核心业务存储过程
   用途：让 M4 八张表可独立运行测试；正式联调时用全组汇总建库脚本替换占位表。
   业务主线样本：采购订单 → 验收 → 入库 → 领取 → 退换回滚 → 结算
   ============================================================================ */
USE CampusTextbookDB;
GO
SET NOCOUNT ON;
GO

/* ---------- 一、跨模块依赖表占位（若已由 A/B/C 创建则跳过） ---------- */
IF OBJECT_ID(N'dbo.textbook', N'U') IS NULL
    CREATE TABLE dbo.textbook (
        textbook_id NVARCHAR(32) NOT NULL PRIMARY KEY,
        textbook_name NVARCHAR(100) NULL,
        price DECIMAL(10,2) NULL);       -- 成员A：教材表（最小占位）
GO
IF OBJECT_ID(N'dbo.student', N'U') IS NULL
    CREATE TABLE dbo.student (
        student_id NVARCHAR(32) NOT NULL PRIMARY KEY,
        student_name NVARCHAR(50) NULL); -- 成员C：学生表（最小占位）
GO
IF OBJECT_ID(N'dbo.purchase_order', N'U') IS NULL
    CREATE TABLE dbo.purchase_order (
        po_id NVARCHAR(32) NOT NULL PRIMARY KEY,
        bookseller_id NVARCHAR(32) NULL,
        semester NVARCHAR(16) NULL,
        status NVARCHAR(10) NULL);       -- 成员B：采购订单表（最小占位）
GO
IF OBJECT_ID(N'dbo.po_item', N'U') IS NULL
    CREATE TABLE dbo.po_item (
        po_item_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        po_id NVARCHAR(32) NULL,
        textbook_id NVARCHAR(32) NULL,
        order_qty INT NULL,
        unit_price DECIMAL(10,2) NULL);  -- 成员B：订单明细表（最小占位）
GO
IF OBJECT_ID(N'dbo.order_item', N'U') IS NULL
    CREATE TABLE dbo.order_item (
        order_item_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        order_id NVARCHAR(32) NULL,
        textbook_id NVARCHAR(32) NULL,
        student_id NVARCHAR(32) NULL,
        qty INT NULL,
        unit_price DECIMAL(10,2) NULL,
        status NVARCHAR(10) NULL);       -- 成员C：订购明细表（最小占位）
GO

/* ---------- 二、基础数据 ---------- */
DECLARE @sem NVARCHAR(16) = N'2026-2027-1';
IF NOT EXISTS (SELECT 1 FROM dbo.textbook WHERE textbook_id = N'JC001')
    INSERT INTO dbo.textbook VALUES (N'JC001', N'管理信息系统', 45.00);
IF NOT EXISTS (SELECT 1 FROM dbo.student WHERE student_id = N'S001')
    INSERT INTO dbo.student VALUES (N'S001', N'张三');
IF NOT EXISTS (SELECT 1 FROM dbo.purchase_order WHERE po_id = N'CG20262027001')
    INSERT INTO dbo.purchase_order VALUES (N'CG20262027001', N'SD001', @sem, N'已确认');
IF NOT EXISTS (SELECT 1 FROM dbo.po_item WHERE po_item_id = 1)
    INSERT INTO dbo.po_item (po_id, textbook_id, order_qty, unit_price)
    VALUES (N'CG20262027001', N'JC001', 30, 40.50);
IF NOT EXISTS (SELECT 1 FROM dbo.order_item WHERE order_item_id = 1)
    INSERT INTO dbo.order_item (order_id, textbook_id, student_id, qty, unit_price, status)
    VALUES (N'SG20262027001', N'JC001', N'S001', 2, 45.00, N'已确认');
GO

/* ---------- 三、验收 → 入库 → 库存台账 ---------- */
DECLARE @sem NVARCHAR(16) = N'2026-2027-1';
IF NOT EXISTS (SELECT 1 FROM dbo.acceptance_receipt WHERE receipt_no = N'YS20262027001')
BEGIN
    INSERT INTO dbo.acceptance_receipt
        (receipt_no, po_id, po_item_id, textbook_id, semester, order_qty,
         arrived_qty, passed_qty, quality_result, checker, status)
    VALUES (N'YS20262027001', N'CG20262027001', 1, N'JC001', @sem, 30, 28, 26,
            N'部分不合格', N'教材管理员', N'部分到货');
END
IF NOT EXISTS (SELECT 1 FROM dbo.inbound_receipt WHERE inbound_no = N'RK20262027001')
BEGIN
    INSERT INTO dbo.inbound_receipt
        (inbound_no, receipt_id, textbook_id, semester, inbound_qty, unit_cost, operator)
    SELECT N'RK20262027001', receipt_id, N'JC001', @sem, passed_qty, 40.50, N'教材管理员'
    FROM dbo.acceptance_receipt WHERE receipt_no = N'YS20262027001';
END
/* 初始化/累加库存台账：累计入库 = 验收合格数 26 */
IF NOT EXISTS (SELECT 1 FROM dbo.inventory_ledger WHERE textbook_id = N'JC001' AND semester = @sem)
    INSERT INTO dbo.inventory_ledger (textbook_id, semester, cumulative_in_qty, locked_qty)
    SELECT N'JC001', @sem, SUM(inbound_qty), 2
    FROM dbo.inbound_receipt WHERE textbook_id = N'JC001' AND semester = @sem;
/* 库存流水：验收入库 +26 */
IF NOT EXISTS (SELECT 1 FROM dbo.inventory_flow WHERE ref_no = N'RK20262027001')
    INSERT INTO dbo.inventory_flow (textbook_id, semester, flow_type, change_qty, balance_qty, ref_type, ref_no)
    VALUES (N'JC001', @sem, N'验收入库', 26, 26, N'RK', N'RK20262027001');
GO

/* ---------- 四、领取 2 册 ---------- */
DECLARE @sem NVARCHAR(16) = N'2026-2027-1';
IF NOT EXISTS (SELECT 1 FROM dbo.pickup_record WHERE pickup_no = N'LQ20262027001')
    INSERT INTO dbo.pickup_record
        (pickup_no, order_item_id, student_id, textbook_id, semester, pickup_qty, unit_price, status)
    VALUES (N'LQ20262027001', 1, N'S001', N'JC001', @sem, 2, 45.00, N'已领取');
/* 领取后：累计领取 +2，锁定 -2（在库 26-2=24，可用 24-0=24） */
IF EXISTS (SELECT 1 FROM dbo.inventory_ledger WHERE textbook_id = N'JC001' AND semester = @sem)
    UPDATE dbo.inventory_ledger
    SET cumulative_pickup_qty = 2, locked_qty = 0, updated_at = GETDATE()
    WHERE textbook_id = N'JC001' AND semester = @sem;
IF NOT EXISTS (SELECT 1 FROM dbo.inventory_flow WHERE ref_no = N'LQ20262027001')
    INSERT INTO dbo.inventory_flow (textbook_id, semester, flow_type, change_qty, balance_qty, ref_type, ref_no)
    VALUES (N'JC001', @sem, N'领取出库', -2, 24, N'LQ', N'LQ20262027001');
GO

/* ============================================================================
   五、核心业务存储过程
   ============================================================================ */

/* ---- 过程1：结算单生成（UC-20 消耗库存费用）
       规则：教材费用 = Σ(单价快照×领取数) − Σ(退货金额)，保留两位；防重复结算 */
IF OBJECT_ID(N'dbo.sp_GenerateSettlement', N'P') IS NOT NULL DROP PROC dbo.sp_GenerateSettlement;
GO
CREATE PROC dbo.sp_GenerateSettlement
    @student_id NVARCHAR(32), @semester NVARCHAR(16), @operator NVARCHAR(32) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.settlement WHERE student_id=@student_id AND semester=@semester)
    BEGIN
        SELECT N'已存在结算单，禁止重复生成' AS result_msg; RETURN;
    END
    DECLARE @no NVARCHAR(32) = N'JS' + REPLACE(@semester,N'-','') +
        RIGHT(N'000000' + CONVERT(NVARCHAR, (SELECT ISNULL(MAX(settlement_id),0)+1 FROM dbo.settlement)), 6);
    DECLARE @pickup_amount DECIMAL(10,2), @refund_amount DECIMAL(10,2);
    SELECT @pickup_amount = ISNULL(SUM(unit_price*pickup_qty),0)
    FROM dbo.pickup_record WHERE student_id=@student_id AND semester=@semester AND status<>N'已退货';
    SELECT @refund_amount = ISNULL(SUM(refund_amount),0)
    FROM dbo.return_request WHERE student_id=@student_id AND semester=@semester
        AND status IN (N'已同意',N'已完成') AND return_type=N'退货';

    INSERT INTO dbo.settlement (settlement_no, student_id, semester,
        total_pickup_amount, total_refund_amount, confirm_by, status)
    VALUES (@no, @student_id, @semester,
        ROUND(@pickup_amount,2), ROUND(@refund_amount,2), @operator, N'待确认');
    DECLARE @sid BIGINT = SCOPE_IDENTITY();

    INSERT INTO dbo.settlement_item (settlement_id, source_type, pickup_id, return_id, textbook_id, qty, unit_price, amount)
    SELECT @sid, N'领取', pickup_id, NULL, textbook_id, pickup_qty, unit_price,
           ROUND(unit_price*pickup_qty,2)
    FROM dbo.pickup_record WHERE student_id=@student_id AND semester=@semester AND status<>N'已退货';
    INSERT INTO dbo.settlement_item (settlement_id, source_type, pickup_id, return_id, textbook_id, qty, unit_price, amount)
    SELECT @sid, N'退货', NULL, return_id, textbook_id, rollback_qty,
           CASE WHEN rollback_qty>0 THEN ROUND(refund_amount/rollback_qty,2) ELSE 0 END,
           -ROUND(refund_amount,2)
    FROM dbo.return_request WHERE student_id=@student_id AND semester=@semester
        AND status IN (N'已同意',N'已完成') AND return_type=N'退货';

    SELECT settlement_no, total_pickup_amount, total_refund_amount, actual_amount
    FROM dbo.settlement WHERE settlement_id=@sid;
END
GO

/* ---- 过程2：退货回滚（UC-19），H5 回写订购状态、回补可流通库存、冲减费用
       规则：冲减领取记录、回补可流通库存并冲减教材费用（单价快照） */
IF OBJECT_ID(N'dbo.sp_RollbackReturn', N'P') IS NOT NULL DROP PROC dbo.sp_RollbackReturn;
GO
CREATE PROC dbo.sp_RollbackReturn @return_id BIGINT, @operator NVARCHAR(32) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @status NVARCHAR(10), @type NVARCHAR(10), @pickup_id BIGINT,
            @qty INT, @sid NVARCHAR(32), @tid NVARCHAR(32), @price DECIMAL(10,2);
    SELECT @status=status, @type=return_type, @pickup_id=pickup_id,
           @qty=apply_qty, @sid=semester, @tid=textbook_id
    FROM dbo.return_request WHERE return_id=@return_id;
    IF @status<>N'已同意' OR @qty IS NULL
    BEGIN SELECT N'申请未通过或数量无效，不能回滚' AS result_msg; RETURN; END

    SELECT @price = unit_price FROM dbo.pickup_record WHERE pickup_id=@pickup_id;
    IF @price IS NULL SELECT @price = price FROM dbo.textbook WHERE textbook_id=@tid;

    IF @type=N'退货'
    BEGIN
        /* 冲减领取记录（数量扣减，扣到0则标记已退货） */
        UPDATE dbo.pickup_record
        SET pickup_qty = CASE WHEN pickup_qty-@qty<=0 THEN 0 ELSE pickup_qty-@qty END,
            status = CASE WHEN pickup_qty-@qty<=0 THEN N'已退货' ELSE N'部分领取' END
        WHERE pickup_id=@pickup_id;
        /* 回补可流通库存 + 记流水 */
        UPDATE dbo.inventory_ledger
        SET return_circulating_qty = return_circulating_qty + @qty, updated_at=GETDATE()
        WHERE textbook_id=@tid AND semester=@sid;
        INSERT INTO dbo.inventory_flow (textbook_id, semester, flow_type, change_qty, balance_qty, ref_type, ref_no)
        SELECT @tid, @sid, N'退货回滚', @qty, in_stock_qty, N'TH',
               (SELECT return_no FROM dbo.return_request WHERE return_id=@return_id)
        FROM dbo.inventory_ledger WHERE textbook_id=@tid AND semester=@sid;
        /* 冲减教材费用：退货金额=单价快照×回滚数量 */
        UPDATE dbo.return_request
        SET rollback_qty=@qty, refund_amount=ROUND(@price*@qty,2),
            status=N'已完成', handle_date=GETDATE(), handler=@operator
        WHERE return_id=@return_id;
        SELECT N'退货回滚完成，已冲减领取/回补库存/冲减费用' AS result_msg;
    END
    ELSE
    BEGIN
        /* 换货：回补可流通库存并标记缺书待补（缺书由M3补订，H4） */
        UPDATE dbo.inventory_ledger
        SET return_circulating_qty = return_circulating_qty + @qty, updated_at=GETDATE()
        WHERE textbook_id=@tid AND semester=@sid;
        UPDATE dbo.return_request
        SET rollback_qty=@qty, status=N'已完成', shortage_flag=N'缺书待补',
            handle_date=GETDATE(), handler=@operator
        WHERE return_id=@return_id;
        SELECT N'换货回滚完成，缺书标记已回传M3补订' AS result_msg;
    END
END
GO

/* ---- 过程3：库存勾稽校验（在库=累计入库+退回-累计领取-报损+期初） */
IF OBJECT_ID(N'dbo.sp_CheckInventoryBalance', N'P') IS NOT NULL DROP PROC dbo.sp_CheckInventoryBalance;
GO
CREATE PROC dbo.sp_CheckInventoryBalance @textbook_id NVARCHAR(32), @semester NVARCHAR(16)
AS
BEGIN
    SELECT textbook_id, semester, in_stock_qty, available_qty,
           CASE WHEN in_stock_qty = open_qty+cumulative_in_qty+return_circulating_qty
                                  -cumulative_pickup_qty-scrap_qty
                THEN N'勾稽一致' ELSE N'勾稽异常' END AS check_result
    FROM dbo.inventory_ledger WHERE textbook_id=@textbook_id AND semester=@semester;
END
GO

/* ---------- 六、演示脚本 ---------- */
/* 插入一条退货申请并回滚（改状态为已同意后执行） */
IF NOT EXISTS (SELECT 1 FROM dbo.return_request WHERE return_no=N'TH20262027001')
    INSERT INTO dbo.return_request (return_no, order_item_id, pickup_id, student_id, textbook_id,
        semester, return_type, reason, apply_qty, status)
    VALUES (N'TH20262027001', 1, 1, N'S001', N'JC001', N'2026-2027-1', N'退货', N'缺页', 1, N'待处理');
GO
UPDATE dbo.return_request SET status=N'已同意' WHERE return_no=N'TH20262027001';
EXEC dbo.sp_RollbackReturn @return_id=1, @operator=N'教材管理员';
EXEC dbo.sp_GenerateSettlement @student_id=N'S001', @semester=N'2026-2027-1', @operator=N'教材管理员';
EXEC dbo.sp_CheckInventoryBalance @textbook_id=N'JC001', @semester=N'2026-2027-1';
SELECT * FROM dbo.settlement;
SELECT * FROM dbo.settlement_item;
GO
