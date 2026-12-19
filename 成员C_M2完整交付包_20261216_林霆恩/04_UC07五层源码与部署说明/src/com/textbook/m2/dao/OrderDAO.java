package com.textbook.m2.dao;

import com.textbook.m2.entity.OrderItem;
import com.textbook.m2.entity.PoolTextbookVO;
import com.textbook.m2.entity.Student;
import com.textbook.m2.entity.StudentOrder;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.List;

/**
 * M2 学生订购数据访问接口（UC-07 填写自主订购）
 */
public interface OrderDAO {

    /** 查询学生及其班级信息 */
    Student findStudentById(String studentId) throws SQLException;

    /** 按公共用户表主键 user_id 查询学生及其班级信息（UC-07 登录会话身份映射） */
    Student findStudentByUserId(long userId) throws SQLException;

    /** 查询某学期已发布科目池中的可选教材清单（H1：仅状态=已发布，单价取科目池发布时单价快照） */
    List<PoolTextbookVO> listPublishedPoolTextbooks(String semester, String className) throws SQLException;

    /** 根据 pool_item_id 查询科目池明细及批次状态、截止时间、发布时单价快照（校验用） */
    PoolTextbookVO findPoolItemById(Connection conn, Long poolItemId) throws SQLException;

    /** 校验同一学生、同一学期、同一教材是否已存在有效订购（非已取消） */
    boolean existsActiveOrderForTextbook(Connection conn, String studentId, String semester, String textbookId) throws SQLException;

    /**
     * 生成下一个学生订购单号 SG + 学年学期去横杠 + 3位流水号。
     * 使用流水号表 dbo.doc_no_seq 在事务内加锁取号（MERGE ... WITH (HOLDLOCK)），替代 COUNT(1)+1，避免并发重号。
     */
    String generateNextOrderId(Connection conn, String semester) throws SQLException;

    /** 事务内插入学生订购单主表 */
    void insertStudentOrder(Connection conn, StudentOrder order) throws SQLException;

    /** 事务内插入订购明细表并回填自增主键 order_item_id */
    void insertOrderItem(Connection conn, OrderItem item) throws SQLException;
}
