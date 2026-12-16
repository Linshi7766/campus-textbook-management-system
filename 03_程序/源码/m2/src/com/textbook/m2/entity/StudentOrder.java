package com.textbook.m2.entity;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;

/**
 * 学生订购单核心实体类（对应 dbo.student_order，单据号前缀 SG，设计说明书第4章核心类）
 * 成员C（林霆恩 · M2 学生订购售后）
 */
public class StudentOrder {
    private String orderId;
    private String studentId;
    private String semester;
    private int totalQty;
    private BigDecimal totalAmount = BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
    private String status;
    private Date submitTime;
    private Date deadlineTime;
    private String cancelReason;
    private String remark;
    private List<OrderItem> items = new ArrayList<OrderItem>();

    /** 重新汇总总册数与总金额（保留两位小数） */
    public void recalculateTotals() {
        int qtySum = 0;
        BigDecimal amtSum = BigDecimal.ZERO;
        if (items != null) {
            for (OrderItem item : items) {
                qtySum += item.getQty();
                amtSum = amtSum.add(item.calculateSubtotal());
            }
        }
        this.totalQty = qtySum;
        this.totalAmount = amtSum.setScale(2, RoundingMode.HALF_UP);
    }

    /** 校验是否处于有效订购口径（H2：未取消且在截止时间前） */
    public boolean isValidForSummary() {
        if ("已取消".equals(this.status)) {
            return false;
        }
        return deadlineTime == null || submitTime == null || !submitTime.after(deadlineTime);
    }

    public String getOrderId() { return orderId; }
    public void setOrderId(String orderId) { this.orderId = orderId; }

    public String getStudentId() { return studentId; }
    public void setStudentId(String studentId) { this.studentId = studentId; }

    public String getSemester() { return semester; }
    public void setSemester(String semester) { this.semester = semester; }

    public int getTotalQty() { return totalQty; }
    public void setTotalQty(int totalQty) { this.totalQty = totalQty; }

    public BigDecimal getTotalAmount() { return totalAmount; }
    public void setTotalAmount(BigDecimal totalAmount) { this.totalAmount = totalAmount; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public Date getSubmitTime() { return submitTime; }
    public void setSubmitTime(Date submitTime) { this.submitTime = submitTime; }

    public Date getDeadlineTime() { return deadlineTime; }
    public void setDeadlineTime(Date deadlineTime) { this.deadlineTime = deadlineTime; }

    public String getCancelReason() { return cancelReason; }
    public void setCancelReason(String cancelReason) { this.cancelReason = cancelReason; }

    public String getRemark() { return remark; }
    public void setRemark(String remark) { this.remark = remark; }

    public List<OrderItem> getItems() { return items; }
    public void setItems(List<OrderItem> items) { this.items = items; }
}
