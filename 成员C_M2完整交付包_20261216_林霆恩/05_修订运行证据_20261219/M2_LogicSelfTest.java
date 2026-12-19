package com.textbook.m2.controller;

import com.textbook.m2.entity.OrderItem;
import com.textbook.m2.entity.StudentOrder;
import com.textbook.m2.service.OrderService;
import com.textbook.m2.service.OrderServiceImpl;

import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import java.lang.reflect.Proxy;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;

/**
 * 成员C（M2）2026-12-19 修订自测：不依赖数据库的纯逻辑验证（可重复执行）
 * 覆盖：
 *   ① UC-07 身份只认登录会话：无会话（即使带 ?studentId=S001）→ 重定向 /login；非学生角色 → 403；请求参数 studentId 被忽略；
 *   ② 多科目池订单截止时间：明细逐项快照 + 订单级取最早截止时间 + StudentOrder.isValidForSummary() 明细级判定；
 *   ③ 流水号取号 SQL / H1 单价快照 / 明细分界 SQL 等源码静态核查（见 main 末尾打印）。
 * 说明：需要数据库的成功路径（student01 登录 → 下单 → SG20262027004）见配套 SQL 与演示说明，
 *       本机 SQL Server 服务未启动时本自测可独立证明修订逻辑。
 */
public class M2_LogicSelfTest {

    private static int passed = 0;
    private static int failed = 0;

    public static void main(String[] args) throws Exception {
        System.out.println("===== M2(成员C) 2026-12-19 修订逻辑自测 =====");
        testIdentityNoSessionWithParam();
        testIdentityTeacherRole();
        testIdentitySessionAttrNull();
        testMultiPoolDeadline();
        testStaticSourceChecks();
        System.out.println("-----------------------------------------");
        System.out.println("PASS=" + passed + "  FAIL=" + failed);
        if (failed > 0) {
            System.exit(1);
        }
    }

    /** ①-a 无会话 + 请求带 studentId=S001：必须重定向公共登录入口 /login，而不是以 S001 下单 */
    private static void testIdentityNoSessionWithParam() throws Exception {
        OrderServlet servlet = new OrderServlet();
        final String[] redirect = {null};
        final int[] error = {0};
        HttpServletRequest req = mockRequest(null, "S001");
        HttpServletResponse resp = mockResponse(redirect, error);
        servlet.doPost(req, resp);
        check("①-a 无会话带 ?studentId=S001 被忽略并重定向登录页",
                "/demo/login".equals(redirect[0]) && error[0] == 0);
        System.out.println("    redirect=" + redirect[0] + ", errorCode=" + error[0]);
    }

    /** ①-b 已登录但角色为教师：返回 403，不允许进入学生订购 */
    private static void testIdentityTeacherRole() throws Exception {
        OrderServlet servlet = new OrderServlet();
        final String[] redirect = {null};
        final int[] error = {0};
        Object teacher = new FakeLoginUser(1L, "任课教师");
        HttpServletRequest req = mockRequest(teacher, "S001");
        HttpServletResponse resp = mockResponse(redirect, error);
        servlet.doPost(req, resp);
        check("①-b 非学生角色(任课教师)返回 403",
                error[0] == HttpServletResponse.SC_FORBIDDEN && redirect[0] == null);
        System.out.println("    redirect=" + redirect[0] + ", errorCode=" + error[0]);
    }

    /** ①-c session 存在但无 loginUser：同样重定向 /login，无任何固定学号回退 */
    private static void testIdentitySessionAttrNull() throws Exception {
        OrderServlet servlet = new OrderServlet();
        final String[] redirect = {null};
        final int[] error = {0};
        HttpServletRequest req = mockRequest(null, "S001");
        HttpServletResponse resp = mockResponse(redirect, error);
        servlet.doGet(req, resp);
        check("①-c doGet 无 loginUser 时重定向登录页，无 S003 回退",
                "/demo/login".equals(redirect[0]) && error[0] == 0);
        System.out.println("    redirect=" + redirect[0] + ", errorCode=" + error[0]);
    }

    /** ② 多科目池订单截止时间：提交时间 2026-12-19，一明细批次截止 2027-01-31，另一明细批次截止 2026-12-31 */
    private static void testMultiPoolDeadline() throws Exception {
        SimpleDateFormat sdf = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
        Date submit = sdf.parse("2026-12-19 12:00:00");
        Date lateDeadline = sdf.parse("2027-01-31 23:59:59");
        Date earlyDeadline = sdf.parse("2026-12-31 23:59:59");
        Date expiredDeadline = sdf.parse("2026-12-01 23:59:59");

        // 2-a 订单级 deadline 取最早 2026-12-31，且两明细均在期限内 → 有效
        StudentOrder order = new StudentOrder();
        order.setStatus("已确认");
        order.setSubmitTime(submit);
        order.setDeadlineTime(earlyDeadline); // 服务层取 min(两明细截止) 的结果
        List<OrderItem> items = new ArrayList<OrderItem>();
        OrderItem it1 = new OrderItem(); it1.setStatus("已确认"); it1.setDeadlineTime(lateDeadline); it1.setQty(1);
        OrderItem it2 = new OrderItem(); it2.setStatus("已确认"); it2.setDeadlineTime(earlyDeadline); it2.setQty(1);
        items.add(it1); items.add(it2);
        order.setItems(items);
        check("②-a 多批次明细各自快照截止时间，订单级最早=2026-12-31，判定有效",
                sdf.format(order.getDeadlineTime()).equals("2026-12-31 23:59:59")
                        && order.isValidForSummary());

        // 2-b 第二条明细所属批次已过期（2026-12-01 < 提交时间）→ 即使第一条有效，整单也不满足 H2
        it2.setDeadlineTime(expiredDeadline);
        check("②-b 任一未取消明细超出所属批次截止时间 → isValidForSummary()=false",
                !order.isValidForSummary());

        // 2-c 已取消订单仍然无效
        it2.setDeadlineTime(earlyDeadline);
        order.setStatus("已取消");
        check("②-c 已取消订单 isValidForSummary()=false", !order.isValidForSummary());

        // 2-d 明细无快照时回退订单级 deadline
        StudentOrder legacy = new StudentOrder();
        legacy.setStatus("已确认");
        legacy.setSubmitTime(submit);
        legacy.setDeadlineTime(expiredDeadline);
        check("②-d 明细无快照时回退订单级 deadline 判定非法", !legacy.isValidForSummary());
    }

    /** ③ 源码静态核查：确认旧逻辑已移除、新方案已落地 */
    private static void testStaticSourceChecks() throws Exception {
        String base = System.getProperty("m2.src.dir");
        if (base == null) {
            base = "G:/UniFiles/大三上/信息系统分析与设计课设/03_程序/源码/m2";
        }
        String servlet = read(base + "/src/com/textbook/m2/controller/OrderServlet.java");
        String daoRaw = read(base + "/src/com/textbook/m2/dao/OrderDAOImpl.java");
        String dao = stripComments(daoRaw);
        String jsp = read(base + "/web/m2/order_add.jsp");
        check("③-a OrderServlet 不再读取请求参数 studentId / 不再回退 S003",
                !servlet.contains("getParameter(\"studentId\")") && !servlet.contains("\"S003\""));
        check("③-b OrderServlet 从 loginUser 会话取身份并校验学生角色",
                servlet.contains("SESSION_LOGIN_USER = \"loginUser\"") && servlet.contains("ROLE_STUDENT = \"学生\""));
        check("③-c order_add.jsp 不再含隐藏 studentId / S003",
                !jsp.contains("name=\"studentId\"") && !jsp.contains("S003"));
        check("③-d 取号改为 doc_no_seq + HOLDLOCK 的 MERGE，不再用 COUNT(1) 生成单号",
                dao.contains("MERGE dbo.doc_no_seq WITH (HOLDLOCK)") && !dao.contains("COUNT(1) FROM dbo.student_order"));
        check("③-e H1 单价改取 pool_item.price_snapshot",
                dao.contains("pi.price_snapshot AS price") && !dao.contains("t.price"));
    }

    private static String stripComments(String src) {
        return src.replaceAll("(?s)/\\*.*?\\*/", "").replaceAll("(?m)//.*$", "");
    }

    private static String read(String path) throws Exception {
        byte[] bytes = java.nio.file.Files.readAllBytes(java.nio.file.Paths.get(path));
        return new String(bytes, "UTF-8");
    }

    private static void check(String name, boolean ok) {
        if (ok) { passed++; System.out.println("[PASS] " + name); }
        else { failed++; System.out.println("[FAIL] " + name); }
    }

    private static Object defaultValue(Class<?> type) {
        if (type == boolean.class) return false;
        if (type == int.class) return 0;
        if (type == long.class) return 0L;
        return null;
    }

    private static HttpServletRequest mockRequest(final Object loginUser, final String paramStudentId) {
        final HttpSession session = (HttpSession) Proxy.newProxyInstance(
                M2_LogicSelfTest.class.getClassLoader(), new Class[]{HttpSession.class},
                (proxy, method, args) -> {
                    if ("getAttribute".equals(method.getName())) {
                        return "loginUser".equals(args[0]) ? loginUser : null;
                    }
                    return defaultValue(method.getReturnType());
                });
        return (HttpServletRequest) Proxy.newProxyInstance(
                M2_LogicSelfTest.class.getClassLoader(), new Class[]{HttpServletRequest.class},
                (proxy, method, args) -> {
                    switch (method.getName()) {
                        case "getSession": return session;
                        case "getContextPath": return "/demo";
                        case "getParameter":
                            if ("studentId".equals(args[0])) return paramStudentId;
                            if ("semester".equals(args[0])) return "2026-2027-1";
                            return null;
                        case "getParameterValues": return null;
                        default: return defaultValue(method.getReturnType());
                    }
                });
    }

    private static HttpServletResponse mockResponse(final String[] redirect, final int[] error) {
        return (HttpServletResponse) Proxy.newProxyInstance(
                M2_LogicSelfTest.class.getClassLoader(), new Class[]{HttpServletResponse.class},
                (proxy, method, args) -> {
                    if ("sendRedirect".equals(method.getName())) redirect[0] = (String) args[0];
                    if ("sendError".equals(method.getName())) error[0] = (Integer) args[0];
                    return defaultValue(method.getReturnType());
                });
    }

    /** 模拟公共骨架 com.textbook.common.bean.SysUser 的 getter（反射读取） */
    public static class FakeLoginUser {
        private final Long userId;
        private final String role;
        public FakeLoginUser(Long userId, String role) { this.userId = userId; this.role = role; }
        public Long getUserId() { return userId; }
        public String getRole() { return role; }
        public String getAccount() { return "student01"; }
    }
}