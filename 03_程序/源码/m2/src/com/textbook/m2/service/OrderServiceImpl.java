package com.textbook.m2.service;

import com.textbook.m2.dao.DBUtil;
import com.textbook.m2.dao.OrderDAO;
import com.textbook.m2.dao.OrderDAOImpl;
import com.textbook.m2.entity.OrderItem;
import com.textbook.m2.entity.PoolTextbookVO;
import com.textbook.m2.entity.Student;
import com.textbook.m2.entity.StudentOrder;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Map;

/**
 * M2 学生自主订购业务实现（UC-07 填写自主订购）
 * 严格校验：
 *   1) 仅已发布科目池教材可订购（H1）
 *   2) 必须在订购开放时间与截止时间窗口内（备选流：订购已截止）
 *   3) 订购数量为正整数且不超过科目池限购上限
 *   4) 同一学生同学期同教材禁止重复有效订购（备选流：重复订购）
 *   5) 单价取 H1 冻结口径的科目池发布单价快照（pool_item.price_snapshot，随明细落库），
 *      明细逐条保存所属批次截止时间快照，订单级截止时间取所选明细中最早者，主表与明细在同一 SQL Server 事务中提交
 */
public class OrderServiceImpl implements OrderService {

    private final OrderDAO orderDAO = new OrderDAOImpl();

    @Override
    public Student getStudentInfo(String studentId) {
        try {
            return orderDAO.findStudentById(studentId);
        } catch (SQLException e) {
            throw new RuntimeException("查询学生信息失败：" + e.getMessage(), e);
        }
    }

    @Override
    public Student getStudentByUserId(long userId) {
        try {
            return orderDAO.findStudentByUserId(userId);
        } catch (SQLException e) {
            throw new RuntimeException("按登录用户查询学生档案失败：" + e.getMessage(), e);
        }
    }

    @Override
    public List<PoolTextbookVO> getPublishedPoolTextbooks(String semester, String className) {
        try {
            return orderDAO.listPublishedPoolTextbooks(semester, className);
        } catch (SQLException e) {
            throw new RuntimeException("查询已发布教材科目池失败：" + e.getMessage(), e);
        }
    }

    @Override
    public StudentOrder submitSelfOrder(String studentId, String semester, Map<Long, Integer> poolItemQtyMap, String remark) {
        if (studentId == null || studentId.trim().isEmpty()) {
            throw new IllegalArgumentException("学生学号不能为空，请先登录学生账号");
        }
        if (semester == null || semester.trim().isEmpty()) {
            throw new IllegalArgumentException("学年学期不能为空");
        }
        if (poolItemQtyMap == null || poolItemQtyMap.isEmpty()) {
            throw new IllegalArgumentException("请至少勾选一本已发布科目池中的教材再提交");
        }

        Connection conn = null;
        try {
            Student stu = orderDAO.findStudentById(studentId);
            if (stu == null || !stu.isActiveEnrolled()) {
                throw new IllegalArgumentException("学生不存在或当前非在读状态，无法订购教材");
            }

            conn = DBUtil.getConnection();
            conn.setAutoCommit(false);

            Date now = new Date();
            // 多科目池订单：订单级 deadline_time 保存所选明细中最早的截止时间（保守口径），明细各自保存本批次截止时间
            Date earliestDeadline = null;
            List<OrderItem> validItems = new ArrayList<OrderItem>();

            for (Map.Entry<Long, Integer> entry : poolItemQtyMap.entrySet()) {
                Long poolItemId = entry.getKey();
                Integer qty = entry.getValue();
                if (qty == null || qty <= 0) {
                    throw new IllegalArgumentException("订购数量必须为大于 0 的整数");
                }

                // 规则1：校验教材属于当前学期且状态为“已发布”的科目池（H1）
                PoolTextbookVO poolVO = orderDAO.findPoolItemById(conn, poolItemId);
                if (poolVO == null || !"已发布".equals(poolVO.getPoolStatus()) || !semester.equals(poolVO.getSemester())) {
                    throw new IllegalArgumentException("所选教材不在本学期已发布科目池中，禁止订购（pool_item_id=" + poolItemId + "）");
                }

                // 规则2：校验订购窗口（未开始 / 已截止）
                if (poolVO.getOrderStart() != null && now.before(poolVO.getOrderStart())) {
                    throw new IllegalArgumentException("教材《" + poolVO.getTextbookName() + "》所属批次尚未开放订购");
                }
                if (poolVO.getOrderDeadline() != null && now.after(poolVO.getOrderDeadline())) {
                    throw new IllegalArgumentException("订购已截止（截止时间：" + poolVO.getOrderDeadline() + "），无法提交订购");
                }
                // 逐条明细保存所属批次的截止时间快照；订单级取所有明细中最早的截止时间，避免只取最后一条明细的截止时间
                Date itemDeadline = poolVO.getOrderDeadline();
                if (itemDeadline != null && (earliestDeadline == null || itemDeadline.before(earliestDeadline))) {
                    earliestDeadline = itemDeadline;
                }

                // 规则3：校验每生限购上限
                if (qty > poolVO.getMaxQty()) {
                    throw new IllegalArgumentException("教材《" + poolVO.getTextbookName() + "》每人限购 "
                            + poolVO.getMaxQty() + " 册，当前填写 " + qty + " 册超出上限");
                }

                // 规则4：校验同一学生同学期同教材防重复有效订购
                if (orderDAO.existsActiveOrderForTextbook(conn, studentId, semester, poolVO.getTextbookId())) {
                    throw new IllegalArgumentException("教材《" + poolVO.getTextbookName() + "》（" + poolVO.getTextbookId()
                            + "）在 " + semester + " 学期已存在有效订购，禁止重复订购");
                }

                // 规则5：构造订购明细并写入 H1 科目池发布时的单价快照与明细级截止时间快照
                OrderItem item = new OrderItem();
                item.setPoolItemId(poolItemId);
                item.setTextbookId(poolVO.getTextbookId());
                item.setStudentId(studentId);
                item.setSemester(semester);
                item.setQty(qty);
                item.setUnitPrice(poolVO.getPrice());
                item.setDeadlineTime(itemDeadline);
                item.setPickedQty(0);
                item.setStatus("已确认");
                validItems.add(item);
            }

            // 生成订购单号 SG + 学期 + 流水号
            String orderId = orderDAO.generateNextOrderId(conn, semester);
            StudentOrder order = new StudentOrder();
            order.setOrderId(orderId);
            order.setStudentId(studentId);
            order.setSemester(semester);
            order.setStatus("已确认");
            order.setSubmitTime(now);
            order.setDeadlineTime(earliestDeadline);
            order.setRemark(remark);
            order.setItems(validItems);
            order.recalculateTotals();

            orderDAO.insertStudentOrder(conn, order);
            for (OrderItem item : validItems) {
                item.setOrderId(orderId);
                orderDAO.insertOrderItem(conn, item);
            }

            conn.commit();
            return order;
        } catch (IllegalArgumentException e) {
            rollbackQuietly(conn);
            throw e;
        } catch (SQLException e) {
            rollbackQuietly(conn);
            throw new RuntimeException("提交订购单时数据库异常：" + e.getMessage(), e);
        } finally {
            DBUtil.close(null, null, conn);
        }
    }

    private void rollbackQuietly(Connection conn) {
        if (conn != null) {
            try {
                conn.rollback();
            } catch (SQLException ignored) {
            }
        }
    }
}
