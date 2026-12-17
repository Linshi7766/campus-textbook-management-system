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
 *   GET  -> 加载学生信息与本学期已发布可选教材池，转发至 /m2/order_add.jsp
 *   POST -> 校验勾选教材与数量，调用 OrderService 事务落库，返回绿色成功或红色错误提示
 */
@WebServlet("/m2/order")
public class OrderServlet extends HttpServlet {

    private static final long serialVersionUID = 1L;
    private static final String DEFAULT_SEMESTER = "2026-2027-1";
    private final OrderService orderService = new OrderServiceImpl();

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        req.setCharacterEncoding("UTF-8");
        resp.setContentType("text/html; charset=UTF-8");
        loadFormContext(req);
        req.getRequestDispatcher("/m2/order_add.jsp").forward(req, resp);
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        req.setCharacterEncoding("UTF-8");
        resp.setContentType("text/html; charset=UTF-8");

        String studentId = resolveStudentId(req);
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

        loadFormContext(req);
        req.getRequestDispatcher("/m2/order_add.jsp").forward(req, resp);
    }

    private void loadFormContext(HttpServletRequest req) {
        String studentId = resolveStudentId(req);
        String semester = req.getParameter("semester");
        if (semester == null || semester.trim().isEmpty()) {
            semester = DEFAULT_SEMESTER;
        }
        Student student = orderService.getStudentInfo(studentId);
        String className = student != null ? student.getClassName() : "";
        List<PoolTextbookVO> poolList = orderService.getPublishedPoolTextbooks(semester, className);
        req.setAttribute("student", student);
        req.setAttribute("semester", semester);
        req.setAttribute("poolList", poolList);
    }

    private String resolveStudentId(HttpServletRequest req) {
        String paramStu = req.getParameter("studentId");
        if (paramStu != null && !paramStu.trim().isEmpty()) {
            return paramStu.trim();
        }
        HttpSession session = req.getSession(false);
        if (session != null && session.getAttribute("studentId") != null) {
            return String.valueOf(session.getAttribute("studentId"));
        }
        // 单独自测默认使用贯通样本学生 S003（S001/S002 已有样本单）
        return "S003";
    }
}
