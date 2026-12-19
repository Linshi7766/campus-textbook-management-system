package com.textbook.m2.dao;

import com.textbook.m2.entity.OrderItem;
import com.textbook.m2.entity.PoolTextbookVO;
import com.textbook.m2.entity.Student;
import com.textbook.m2.entity.StudentOrder;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.List;

/**
 * M2 学生订购数据访问实现（SQL Server T-SQL）
 * 2026-12-19 修订：
 *   1) 新增 findStudentByUserId：登录会话 user_id → 学生档案映射；
 *   2) H1 冻结口径：单价改取科目池发布时保存的单价快照 pool_item.price_snapshot（原 t.price 档案价停用）；
 *   3) generateNextOrderId 改为流水号表 dbo.doc_no_seq + MERGE ... WITH (HOLDLOCK) 事务内取号；
 *   4) order_item 增加 deadline_time 明细级截止时间快照。
 */
public class OrderDAOImpl implements OrderDAO {

    @Override
    public Student findStudentById(String studentId) throws SQLException {
        String sql = "SELECT s.student_id, s.user_id, s.student_name, s.class_id, c.class_name, "
                + "s.gender, s.phone, s.email, s.status, s.created_at "
                + "FROM dbo.student s LEFT JOIN dbo.class_info c ON s.class_id = c.class_id "
                + "WHERE s.student_id = ?";
        return queryOneStudent(sql, studentId);
    }

    @Override
    public Student findStudentByUserId(long userId) throws SQLException {
        String sql = "SELECT s.student_id, s.user_id, s.student_name, s.class_id, c.class_name, "
                + "s.gender, s.phone, s.email, s.status, s.created_at "
                + "FROM dbo.student s LEFT JOIN dbo.class_info c ON s.class_id = c.class_id "
                + "WHERE s.user_id = ?";
        Connection conn = null;
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            conn = DBUtil.getConnection();
            ps = conn.prepareStatement(sql);
            ps.setLong(1, userId);
            rs = ps.executeQuery();
            return rs.next() ? mapStudent(rs) : null;
        } finally {
            DBUtil.close(rs, ps, conn);
        }
    }

    private Student queryOneStudent(String sql, String studentId) throws SQLException {
        Connection conn = null;
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            conn = DBUtil.getConnection();
            ps = conn.prepareStatement(sql);
            ps.setString(1, studentId);
            rs = ps.executeQuery();
            return rs.next() ? mapStudent(rs) : null;
        } finally {
            DBUtil.close(rs, ps, conn);
        }
    }

    @Override
    public List<PoolTextbookVO> listPublishedPoolTextbooks(String semester, String className) throws SQLException {
        // H1 冻结口径：单价取成员A（M1）发布科目池时保存的单价快照 pi.price_snapshot，不再读取教材档案当前价 t.price
        String sql = "SELECT pi.pool_item_id, p.pool_id, p.semester, p.status AS pool_status, "
                + "p.order_start, p.order_deadline, t.textbook_id, t.textbook_name, t.isbn, "
                + "t.publisher, pi.course_name, pi.target_class, pi.max_qty, pi.price_snapshot AS price "
                + "FROM dbo.pool_item pi "
                + "INNER JOIN dbo.textbook_pool p ON pi.pool_id = p.pool_id "
                + "INNER JOIN dbo.textbook t ON pi.textbook_id = t.textbook_id "
                + "WHERE p.semester = ? AND p.status = N'已发布' "
                + "  AND (pi.target_class IS NULL OR pi.target_class = N'全部' OR pi.target_class = ?) "
                + "ORDER BY t.textbook_id ASC";
        Connection conn = null;
        PreparedStatement ps = null;
        ResultSet rs = null;
        List<PoolTextbookVO> list = new ArrayList<PoolTextbookVO>();
        try {
            conn = DBUtil.getConnection();
            ps = conn.prepareStatement(sql);
            ps.setString(1, semester);
            ps.setString(2, className == null ? "" : className);
            rs = ps.executeQuery();
            while (rs.next()) {
                list.add(mapPoolVO(rs));
            }
            return list;
        } finally {
            DBUtil.close(rs, ps, conn);
        }
    }

    @Override
    public PoolTextbookVO findPoolItemById(Connection conn, Long poolItemId) throws SQLException {
        // H1 冻结口径：单价取科目池发布时保存的单价快照 pi.price_snapshot
        String sql = "SELECT pi.pool_item_id, p.pool_id, p.semester, p.status AS pool_status, "
                + "p.order_start, p.order_deadline, t.textbook_id, t.textbook_name, t.isbn, "
                + "t.publisher, pi.course_name, pi.target_class, pi.max_qty, pi.price_snapshot AS price "
                + "FROM dbo.pool_item pi "
                + "INNER JOIN dbo.textbook_pool p ON pi.pool_id = p.pool_id "
                + "INNER JOIN dbo.textbook t ON pi.textbook_id = t.textbook_id "
                + "WHERE pi.pool_item_id = ?";
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            ps = conn.prepareStatement(sql);
            ps.setLong(1, poolItemId);
            rs = ps.executeQuery();
            return rs.next() ? mapPoolVO(rs) : null;
        } finally {
            if (rs != null) rs.close();
            if (ps != null) ps.close();
        }
    }

    @Override
    public boolean existsActiveOrderForTextbook(Connection conn, String studentId, String semester, String textbookId) throws SQLException {
        String sql = "SELECT COUNT(1) FROM dbo.order_item "
                + "WHERE student_id = ? AND semester = ? AND textbook_id = ? AND status <> N'已取消'";
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            ps = conn.prepareStatement(sql);
            ps.setString(1, studentId);
            ps.setString(2, semester);
            ps.setString(3, textbookId);
            rs = ps.executeQuery();
            return rs.next() && rs.getInt(1) > 0;
        } finally {
            if (rs != null) rs.close();
            if (ps != null) ps.close();
        }
    }

    /**
     * 安全取号：在调用方事务内对 dbo.doc_no_seq(doc_type='SG', semester) 执行
     * MERGE ... WITH (HOLDLOCK)，命中则 current_no+1，未命中则按既有 student_order 最大流水号+1 初始化。
     * HOLDLOCK 持有键范围锁直到事务提交，同一学期的并发提交会串行取号，不会生成重复订购单号。
     * 替代原 COUNT(1)+1 方案（并发读同一 count / 存在跳号时都会撞主键）。
     */
    @Override
    public String generateNextOrderId(Connection conn, String semester) throws SQLException {
        String prefix = "SG" + semester.replace("-", "");
        String sql = "MERGE dbo.doc_no_seq WITH (HOLDLOCK) AS t "
                + "USING (SELECT ? AS doc_type, ? AS semester, "
                + "       ISNULL((SELECT MAX(TRY_CAST(SUBSTRING(order_id, LEN(?) + 1, 10) AS INT)) "
                + "               FROM dbo.student_order WHERE order_id LIKE ?), 0) + 1 AS init_no) AS s "
                + "ON t.doc_type = s.doc_type AND t.semester = s.semester "
                + "WHEN MATCHED THEN "
                + "  UPDATE SET t.current_no = t.current_no + 1, t.updated_at = GETDATE() "
                + "WHEN NOT MATCHED THEN "
                + "  INSERT (doc_type, semester, current_no, updated_at) VALUES (s.doc_type, s.semester, s.init_no, GETDATE()) "
                + "OUTPUT inserted.current_no;";
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            ps = conn.prepareStatement(sql);
            ps.setString(1, "SG");
            ps.setString(2, semester);
            ps.setString(3, prefix);
            ps.setString(4, prefix + "%");
            rs = ps.executeQuery();
            if (!rs.next()) {
                throw new SQLException("取号失败：dbo.doc_no_seq 未返回流水号（semester=" + semester + "）");
            }
            int nextSeq = rs.getInt(1);
            return String.format("%s%03d", prefix, nextSeq);
        } finally {
            if (rs != null) rs.close();
            if (ps != null) ps.close();
        }
    }

    @Override
    public void insertStudentOrder(Connection conn, StudentOrder order) throws SQLException {
        String sql = "INSERT INTO dbo.student_order "
                + "(order_id, student_id, semester, total_qty, total_amount, status, submit_time, deadline_time, remark) "
                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)";
        PreparedStatement ps = null;
        try {
            ps = conn.prepareStatement(sql);
            ps.setString(1, order.getOrderId());
            ps.setString(2, order.getStudentId());
            ps.setString(3, order.getSemester());
            ps.setInt(4, order.getTotalQty());
            ps.setBigDecimal(5, order.getTotalAmount());
            ps.setString(6, order.getStatus());
            ps.setTimestamp(7, new Timestamp(order.getSubmitTime().getTime()));
            if (order.getDeadlineTime() != null) {
                ps.setTimestamp(8, new Timestamp(order.getDeadlineTime().getTime()));
            } else {
                ps.setNull(8, java.sql.Types.TIMESTAMP);
            }
            ps.setString(9, order.getRemark());
            ps.executeUpdate();
        } finally {
            if (ps != null) ps.close();
        }
    }

    @Override
    public void insertOrderItem(Connection conn, OrderItem item) throws SQLException {
        String sql = "INSERT INTO dbo.order_item "
                + "(order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, deadline_time, picked_qty, status, remark) "
                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            ps = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);
            ps.setString(1, item.getOrderId());
            if (item.getPoolItemId() != null) {
                ps.setLong(2, item.getPoolItemId());
            } else {
                ps.setNull(2, java.sql.Types.BIGINT);
            }
            ps.setString(3, item.getTextbookId());
            ps.setString(4, item.getStudentId());
            ps.setString(5, item.getSemester());
            ps.setInt(6, item.getQty());
            ps.setBigDecimal(7, item.getUnitPrice());
            if (item.getDeadlineTime() != null) {
                ps.setTimestamp(8, new Timestamp(item.getDeadlineTime().getTime()));
            } else {
                ps.setNull(8, java.sql.Types.TIMESTAMP);
            }
            ps.setInt(9, item.getPickedQty());
            ps.setString(10, item.getStatus());
            ps.setString(11, item.getRemark());
            ps.executeUpdate();
            rs = ps.getGeneratedKeys();
            if (rs.next()) {
                item.setOrderItemId(rs.getLong(1));
            }
        } finally {
            if (rs != null) rs.close();
            if (ps != null) ps.close();
        }
    }

    private Student mapStudent(ResultSet rs) throws SQLException {
        Student stu = new Student();
        stu.setStudentId(rs.getString("student_id"));
        long uid = rs.getLong("user_id");
        if (!rs.wasNull()) {
            stu.setUserId(uid);
        }
        stu.setStudentName(rs.getString("student_name"));
        stu.setClassId(rs.getString("class_id"));
        stu.setClassName(rs.getString("class_name"));
        stu.setGender(rs.getString("gender"));
        stu.setPhone(rs.getString("phone"));
        stu.setEmail(rs.getString("email"));
        stu.setStatus(rs.getString("status"));
        stu.setCreatedAt(rs.getTimestamp("created_at"));
        return stu;
    }

    private PoolTextbookVO mapPoolVO(ResultSet rs) throws SQLException {
        PoolTextbookVO vo = new PoolTextbookVO();
        vo.setPoolItemId(rs.getLong("pool_item_id"));
        vo.setPoolId(rs.getString("pool_id"));
        vo.setSemester(rs.getString("semester"));
        vo.setPoolStatus(rs.getString("pool_status"));
        vo.setOrderStart(rs.getTimestamp("order_start"));
        vo.setOrderDeadline(rs.getTimestamp("order_deadline"));
        vo.setTextbookId(rs.getString("textbook_id"));
        vo.setTextbookName(rs.getString("textbook_name"));
        vo.setIsbn(rs.getString("isbn"));
        vo.setPublisher(rs.getString("publisher"));
        vo.setCourseName(rs.getString("course_name"));
        vo.setTargetClass(rs.getString("target_class"));
        vo.setMaxQty(rs.getInt("max_qty"));
        vo.setPrice(rs.getBigDecimal("price"));
        return vo;
    }
}