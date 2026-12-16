package com.textbook.m2.entity;

import java.util.Date;

/**
 * 班级实体类（对应 dbo.class_info）
 * 成员C（林霆恩 · M2 学生订购售后）
 */
public class Clazz {
    private String classId;
    private String className;
    private String major;
    private String grade;
    private String college;
    private int studentCount;
    private Date createdAt;
    private String remark;

    public String getClassId() { return classId; }
    public void setClassId(String classId) { this.classId = classId; }

    public String getClassName() { return className; }
    public void setClassName(String className) { this.className = className; }

    public String getMajor() { return major; }
    public void setMajor(String major) { this.major = major; }

    public String getGrade() { return grade; }
    public void setGrade(String grade) { this.grade = grade; }

    public String getCollege() { return college; }
    public void setCollege(String college) { this.college = college; }

    public int getStudentCount() { return studentCount; }
    public void setStudentCount(int studentCount) { this.studentCount = studentCount; }

    public Date getCreatedAt() { return createdAt; }
    public void setCreatedAt(Date createdAt) { this.createdAt = createdAt; }

    public String getRemark() { return remark; }
    public void setRemark(String remark) { this.remark = remark; }
}
