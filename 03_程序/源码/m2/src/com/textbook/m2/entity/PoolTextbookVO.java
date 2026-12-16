package com.textbook.m2.entity;

import java.math.BigDecimal;
import java.util.Date;

/**
 * 已发布科目池可选教材展示对象（H1：M1 → M2 界面渲染与下单校验用）
 */
public class PoolTextbookVO {
    private Long poolItemId;
    private String poolId;
    private String semester;
    private String poolStatus;
    private Date orderStart;
    private Date orderDeadline;
    private String textbookId;
    private String textbookName;
    private String isbn;
    private String publisher;
    private String courseName;
    private String targetClass;
    private int maxQty;
    private BigDecimal price;

    public Long getPoolItemId() { return poolItemId; }
    public void setPoolItemId(Long poolItemId) { this.poolItemId = poolItemId; }

    public String getPoolId() { return poolId; }
    public void setPoolId(String poolId) { this.poolId = poolId; }

    public String getSemester() { return semester; }
    public void setSemester(String semester) { this.semester = semester; }

    public String getPoolStatus() { return poolStatus; }
    public void setPoolStatus(String poolStatus) { this.poolStatus = poolStatus; }

    public Date getOrderStart() { return orderStart; }
    public void setOrderStart(Date orderStart) { this.orderStart = orderStart; }

    public Date getOrderDeadline() { return orderDeadline; }
    public void setOrderDeadline(Date orderDeadline) { this.orderDeadline = orderDeadline; }

    public String getTextbookId() { return textbookId; }
    public void setTextbookId(String textbookId) { this.textbookId = textbookId; }

    public String getTextbookName() { return textbookName; }
    public void setTextbookName(String textbookName) { this.textbookName = textbookName; }

    public String getIsbn() { return isbn; }
    public void setIsbn(String isbn) { this.isbn = isbn; }

    public String getPublisher() { return publisher; }
    public void setPublisher(String publisher) { this.publisher = publisher; }

    public String getCourseName() { return courseName; }
    public void setCourseName(String courseName) { this.courseName = courseName; }

    public String getTargetClass() { return targetClass; }
    public void setTargetClass(String targetClass) { this.targetClass = targetClass; }

    public int getMaxQty() { return maxQty; }
    public void setMaxQty(int maxQty) { this.maxQty = maxQty; }

    public BigDecimal getPrice() { return price; }
    public void setPrice(BigDecimal price) { this.price = price; }
}
