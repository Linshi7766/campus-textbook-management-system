package com.textbook.m2.service;

import com.textbook.m2.entity.PoolTextbookVO;
import com.textbook.m2.entity.Student;
import com.textbook.m2.entity.StudentOrder;

import java.util.List;
import java.util.Map;

/**
 * M2 学生自主订购业务接口（UC-07）
 */
public interface OrderService {

    /** 查询学生信息 */
    Student getStudentInfo(String studentId);

    /** 按公共用户主键 user_id 查询当前登录学生档案（登录会话身份映射） */
    Student getStudentByUserId(long userId);

    /** 加载当前学期已发布的可选教材科目池（H1） */
    List<PoolTextbookVO> getPublishedPoolTextbooks(String semester, String className);

    /**
     * 提交学生自主订购单（事务保证主表与明细原子写入）
     * @param studentId 学生学号
     * @param semester 学年学期（如 2026-2027-1）
     * @param poolItemQtyMap Map<poolItemId, 订购数量>
     * @param remark 备注
     * @return 已落库的学生订购单对象（含单号 SG...、单价快照与明细ID）
     */
    StudentOrder submitSelfOrder(String studentId, String semester, Map<Long, Integer> poolItemQtyMap, String remark);
}
