package com.textbook.m2.entity;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Date;

/**
 * 订购明细核心实体类（对应 dbo.order_item，主键 order_item_id 被 M4 外键引用，设计说明书第4章核心类）
 * 成员C（林霆恩 · M2 学生订购售后）
 */
public class OrderItem {
    private Long orderItemId;
    private String orderId;
    private Long poolItemId;
    private String textbookId;
    private String studentId;
    private String semester;
    private int qty;
    private BigDecimal unitPrice;
    /** 该明细所属科目池批次的订购截止时间快照（多科目池订单按明细逐项判定 H2 有效性） */
    private Date deadlineTime;
    private int pickedQty;
    private String status;
    private String remark;

    /** 按单价快照计算明细小计（保留两位小数） */
    public BigDecimal calculateSubtotal() {
        if (unitPrice == null || qty <= 0) {
            return BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
        }
        return unitPrice.multiply(BigDecimal.valueOf(qty)).setScale(2, RoundingMode.HALF_UP);
    }

    /** 校验数量是否在限购范围内 */
    public boolean validateLimit(int maxQty) {
        return this.qty > 0 && this.qty <= maxQty;
    }

    public Long getOrderItemId() { return orderItemId; }
    public void setOrderItemId(Long orderItemId) { this.orderItemId = orderItemId; }

    public String getOrderId() { return orderId; }
    public void setOrderId(String orderId) { this.orderId = orderId; }

    public Long getPoolItemId() { return poolItemId; }
    public void setPoolItemId(Long poolItemId) { this.poolItemId = poolItemId; }

    public String getTextbookId() { return textbookId; }
    public void setTextbookId(String textbookId) { this.textbookId = textbookId; }

    public String getStudentId() { return studentId; }
    public void setStudentId(String studentId) { this.studentId = studentId; }

    public String getSemester() { return semester; }
    public void setSemester(String semester) { this.semester = semester; }

    public int getQty() { return qty; }
    public void setQty(int qty) { this.qty = qty; }

    public BigDecimal getUnitPrice() { return unitPrice; }
    public void setUnitPrice(BigDecimal unitPrice) { this.unitPrice = unitPrice; }

    public Date getDeadlineTime() { return deadlineTime; }
    public void setDeadlineTime(Date deadlineTime) { this.deadlineTime = deadlineTime; }

    public int getPickedQty() { return pickedQty; }
    public void setPickedQty(int pickedQty) { this.pickedQty = pickedQty; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public String getRemark() { return remark; }
    public void setRemark(String remark) { this.remark = remark; }
}
