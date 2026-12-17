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
 */
public class OrderDAOImpl implements OrderDAO {

    @Override
    public Student findStudentById(String studentId) throws SQLException {
        String sql = "SELECT s.student_id, s.user_id, s.student_name, s.class_id, c.class_name, "
                + "s.gender, s.phone, s.email, s.status, s.created_at "
                + "FROM dbo.student s LEFT JOIN dbo.class_info c ON s.class_id = c.class_id "
                + "WHERE s.student_id = ?";
        Connection conn = null;
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            conn = DBUtil.getConnection();
            ps = conn.prepareStatement(sql);
            ps.setString(1, studentId);
            rs = ps.executeQuery();
            if (rs.next()) {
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
            return null;
        } finally {
            DBUtil.close(rs, ps, conn);
        }
    }

    @Override
    public List<PoolTextbookVO> listPublishedPoolTextbooks(String semester, String className) throws SQLException {
        String sql = "SELECT pi.pool_item_id, p.pool_id, p.semester, p.status AS pool_status, "
                + "p.order_start, p.order_deadline, t.textbook_id, t.textbook_name, t.isbn, "
                + "t.publisher, pi.course_name, pi.target_class, pi.max_qty, t.price "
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
        String sql = "SELECT pi.pool_item_id, p.pool_id, p.semester, p.status AS pool_status, "
                + "p.order_start, p.order_deadline, t.textbook_id, t.textbook_name, t.isbn, "
                + "t.publisher, pi.course_name, pi.target_class, pi.max_qty, t.price "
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

    @Override
    public String generateNextOrderId(Connection conn, String semester) throws SQLException {
        String prefix = "SG" + semester.replace("-", "");
        String sql = "SELECT COUNT(1) FROM dbo.student_order WHERE order_id LIKE ?";
        PreparedStatement ps = null;
        ResultSet rs = null;
        try {
            ps = conn.prepareStatement(sql);
            ps.setString(1, prefix + "%");
            rs = ps.executeQuery();
            int nextSeq = rs.next() ? rs.getInt(1) + 1 : 1;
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
                + "(order_id, pool_item_id, textbook_id, student_id, semester, qty, unit_price, picked_qty, status, remark) "
                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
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
            ps.setInt(8, item.getPickedQty());
            ps.setString(9, item.getStatus());
            ps.setString(10, item.getRemark());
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
