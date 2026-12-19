package com.textbook.m2.controller;

import com.textbook.m2.entity.PoolTextbookVO;
import com.textbook.m2.entity.Student;
import com.textbook.m2.entity.StudentOrder;
import com.textbook.m2.service.OrderService;
import com.textbook.m2.service.OrderServiceImpl;

import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * M2 学生自主订购控制类（UC-07 填写自主订购）
 * URL: /m2/order
 *   GET  -> 加载当前登录学生的信息与本学期已发布可选教材池，转发至 /m2/order_add.jsp
 *   POST -> 校验勾选教材与数量，调用 OrderService 事务落库，返回绿色成功或红色错误提示
 *
 * 身份口径（2026-12-19 修订）：学生身份只从登录会话读取，不再接受请求参数 studentId，
 * 也不再在无会话时回退到固定样本学生；未登录跳转公共骨架登录入口 /login，非学生角色返回 403。
 */
@WebServlet("/m2/order")
public class OrderServlet extends HttpServlet {

    private static final long serialVersionUID = 1L;
    private static final String DEFAULT_SEMESTER = "2026-2027-1";

    /** 与成员B公共骨架 com.textbook.common.web.SessionKeys.LOGIN_USER 保持一致 */
    private static final String SESSION_LOGIN_USER = "loginUser";
    private static final String ROLE_STUDENT = "学生";

    private final OrderService orderService = new OrderServiceImpl();

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        req.setCharacterEncoding("UTF-8");
        resp.setContentType("text/html; charset=UTF-8");

        Student currentStudent = requireLoginStudent(req, resp);
        if (currentStudent == null) {
            return; // 已跳转登录页或已返回 403
        }
        loadFormContext(req, currentStudent);
        req.getRequestDispatcher("/m2/order_add.jsp").forward(req, resp);
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        req.setCharacterEncoding("UTF-8");
        resp.setContentType("text/html; charset=UTF-8");

        Student currentStudent = requireLoginStudent(req, resp);
        if (currentStudent == null) {
            return;
        }
        // 身份只取自登录会话映射到的学生档案，忽略请求中的任何 studentId 参数
        String studentId = currentStudent.getStudentId();
        String semester = req.getParameter("semester");
        if (semester == null || semester.trim().isEmpty()) {
            semester = DEFAULT_SEMESTER;
        }
        String remark = req.getParameter("remark");
        String[] selectedPoolIds = req.getParameterValues("poolItemId");

        try {
            if (selectedPoolIds == null || selectedPoolIds.length == 0) {
                throw new IllegalArgumentException("请至少勾选一本可选教材再提交");
            }
            Map<Long, Integer> poolItemQtyMap = new LinkedHashMap<Long, Integer>();
            for (String pidStr : selectedPoolIds) {
                Long pid = Long.valueOf(pidStr);
                String qtyStr = req.getParameter("qty_" + pid);
                int qty;
                try {
                    qty = Integer.parseInt(qtyStr);
                } catch (Exception ex) {
                    throw new IllegalArgumentException("订购数量必须为正整数");
                }
                poolItemQtyMap.put(pid, qty);
            }

            StudentOrder created = orderService.submitSelfOrder(studentId, semester, poolItemQtyMap, remark);
            req.setAttribute("successMsg", "自主订购提交成功！订购单号：" + created.getOrderId()
                    + "，共 " + created.getTotalQty() + " 册，单价快照合计 " + created.getTotalAmount() + " 元。");
            req.setAttribute("createdOrder", created);
        } catch (IllegalArgumentException e) {
            req.setAttribute("errorMsg", "提交失败：" + e.getMessage());
        } catch (Exception e) {
            req.setAttribute("errorMsg", "系统处理异常：" + e.getMessage());
        }

        loadFormContext(req, currentStudent);
        req.getRequestDispatcher("/m2/order_add.jsp").forward(req, resp);
    }

    /**
     * 从登录会话解析当前学生档案：
     *   1) Session 中必须存在公共骨架登录后写入的 loginUser（SysUser）；
     *   2) 角色必须为「学生」；
     *   3) 通过 SysUser.userId → dbo.student.user_id 映射到学生档案（学号）。
     * 未登录时重定向公共登录入口 /login，角色或档案不符时返回 403，绝不回退到任何固定学号。
     */
    private Student requireLoginStudent(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        HttpSession session = req.getSession(false);
        Object loginUser = session == null ? null : session.getAttribute(SESSION_LOGIN_USER);
        if (loginUser == null) {
            resp.sendRedirect(req.getContextPath() + "/login");
            return null;
        }
        String role = String.valueOf(readProperty(loginUser, "getRole"));
        if (!ROLE_STUDENT.equals(role)) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN, "仅学生角色可访问 UC-07 填写自主订购");
            return null;
        }
        Object userIdObj = readProperty(loginUser, "getUserId");
        if (!(userIdObj instanceof Number)) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN, "登录会话缺少有效的用户标识，请重新登录");
            return null;
        }
        Student student = orderService.getStudentByUserId(((Number) userIdObj).longValue());
        if (student == null) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN,
                    "当前登录账号未关联学生档案（请核对 dbo.student.user_id 与公共用户表 user_id 的映射）");
            return null;
        }
        return student;
    }

    /** 反射读取公共骨架 SysUser 的 getter，避免 M2 源码对公共包产生硬编译依赖，便于独立编译与联调替换 */
    private static Object readProperty(Object bean, String getterName) {
        try {
            return bean.getClass().getMethod(getterName).invoke(bean);
        } catch (Exception e) {
            throw new IllegalStateException("登录会话对象缺少方法 " + getterName
                    + "()，请确认 Session 中存放的是公共骨架的 SysUser 对象", e);
        }
    }

    private void loadFormContext(HttpServletRequest req, Student currentStudent) {
        String semester = req.getParameter("semester");
        if (semester == null || semester.trim().isEmpty()) {
            semester = DEFAULT_SEMESTER;
        }
        String className = currentStudent.getClassName() != null ? currentStudent.getClassName() : "";
        List<PoolTextbookVO> poolList = orderService.getPublishedPoolTextbooks(semester, className);
        req.setAttribute("student", currentStudent);
        req.setAttribute("semester", semester);
        req.setAttribute("poolList", poolList);
    }
}