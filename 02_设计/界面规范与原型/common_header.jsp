<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<%-- 全组公共头部模板（成员C 林霆恩 编制）：按登录角色动态展示导航菜单 --%>
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/common.css" />
<header class="topbar">
  <div class="brand">校园教材征订管理系统</div>
  <nav class="nav-links">
    <c:choose>
      <c:when test="${sessionScope.role == 'TEACHER'}">
        <a href="${pageContext.request.contextPath}/m1/declare_add.jsp">教材申报</a>
        <a href="${pageContext.request.contextPath}/m1/audit_status.jsp">审核状态</a>
      </c:when>
      <c:when test="${sessionScope.role == 'DIRECTOR'}">
        <a href="${pageContext.request.contextPath}/m1/audit_list.jsp">选用方案审核</a>
      </c:when>
      <c:when test="${sessionScope.role == 'ADMIN'}">
        <a href="${pageContext.request.contextPath}/m1/textbook_list.jsp">教材档案</a>
        <a href="${pageContext.request.contextPath}/m1/pool_manage.jsp">科目池</a>
        <a href="${pageContext.request.contextPath}/m3/final_order.jsp">汇总统计</a>
        <a href="${pageContext.request.contextPath}/m3/purchase_order.jsp">采购订单</a>
        <a href="${pageContext.request.contextPath}/m4/acceptance_check.jsp">验收入库</a>
        <a href="${pageContext.request.contextPath}/m4/pickup_add.jsp">领取登记</a>
        <a href="${pageContext.request.contextPath}/settlement">费用结算</a>
      </c:when>
      <c:when test="${sessionScope.role == 'BOOKSELLER'}">
        <a href="${pageContext.request.contextPath}/m3/seller_orders.jsp">我的订单</a>
        <a href="${pageContext.request.contextPath}/m3/delivery_add.jsp">发货登记</a>
      </c:when>
      <c:otherwise>
        <%-- 默认学生角色菜单（M2 成员C） --%>
        <a href="${pageContext.request.contextPath}/m2/catalog_list.jsp">可选目录</a>
        <a href="${pageContext.request.contextPath}/m2/order" class="active">填写自主订购</a>
        <a href="${pageContext.request.contextPath}/m2/my_orders.jsp">我的订购</a>
        <a href="${pageContext.request.contextPath}/m2/return_apply.jsp">退换申请</a>
      </c:otherwise>
    </c:choose>
  </nav>
  <div class="user-info">
    当前用户：<strong>${empty sessionScope.loginName ? '张三（S001 · 学生）' : sessionScope.loginName}</strong>
  </div>
</header>
