package com.textbook.m2.entity;

import java.util.Date;

/**
 * 学生核心实体类（对应 dbo.student，设计说明书第4章核心类）
 * 成员C（林霆恩 · M2 学生订购售后）
 */
public class Student {
    private String studentId;
    private Long userId;
    private String studentName;
    private String classId;
    private String className;
    private String gender;
    private String phone;
    private String email;
    private String status;
    private Date createdAt;

    public boolean isActiveEnrolled() {
        return "在读".equals(this.status);
    }

    public String getStudentId() { return studentId; }
    public void setStudentId(String studentId) { this.studentId = studentId; }

    public Long getUserId() { return userId; }
    public void setUserId(Long userId) { this.userId = userId; }

    public String getStudentName() { return studentName; }
    public void setStudentName(String studentName) { this.studentName = studentName; }

    public String getClassId() { return classId; }
    public void setClassId(String classId) { this.classId = classId; }

    public String getClassName() { return className; }
    public void setClassName(String className) { this.className = className; }

    public String getGender() { return gender; }
    public void setGender(String gender) { this.gender = gender; }

    public String getPhone() { return phone; }
    public void setPhone(String phone) { this.phone = phone; }

    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public Date getCreatedAt() { return createdAt; }
    public void setCreatedAt(Date createdAt) { this.createdAt = createdAt; }
}
