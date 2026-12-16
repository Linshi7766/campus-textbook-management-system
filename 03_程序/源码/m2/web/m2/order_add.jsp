<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<%@ taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt" %>
<!DOCTYPE html>
<html lang="zh-CN">
<head>
  <meta charset="UTF-8" />
  <title>UC-07 填写自主订购 - 校园教材征订管理系统</title>
</head>
<body>
  <jsp:include page="/common/common_header.jsp" />

  <main class="container">
    <div class="card">
      <div class="card-title">UC-07 填写自主订购（学生端）</div>

      <%-- 统一红错绿成提示规范 --%>
      <c:if test="${not empty errorMsg}">
        <div class="alert alert-error">${errorMsg}</div>
      </c:if>
      <c:if test="${not empty successMsg}">
        <div class="alert alert-success">${successMsg}</div>
      </c:if>

      <div class="alert alert-info">
        订购须知：仅显示状态为“已发布”的本学期教材科目池；同一学期同一教材不可重复有效订购；教材单价按下单时档案价快照核算。
      </div>

      <form method="post" action="${pageContext.request.contextPath}/m2/order" onsubmit="return validateOrderForm();">
        <input type="hidden" name="semester" value="${semester}" />
        <input type="hidden" name="studentId" value="${empty student ? 'S003' : student.studentId}" />

        <div class="toolbar">
          <div class="query-group">
            <label>当前学生：</label>
            <span><strong>${empty student ? 'S003' : student.studentId} ${student.studentName}</strong>（${student.className}）</span>
            <label style="margin-left:16px;">学年学期：</label>
            <span><strong>${semester}</strong></span>
          </div>
          <div>
            <label>订购备注：</label>
            <input type="text" name="remark" maxlength="200" placeholder="可选填写备注信息" style="width:220px;" />
          </div>
        </div>

        <table class="data-table">
          <thead>
            <tr>
              <th>选择</th>
              <th>教材编号</th>
              <th>教材名称</th>
              <th>所属课程</th>
              <th>出版社</th>
              <th>单价快照（元）</th>
              <th>限购（册）</th>
              <th>订购截止时间</th>
              <th>订购数量（册）</th>
            </tr>
          </thead>
          <tbody>
            <c:choose>
              <c:when test="${empty poolList}">
                <tr><td colspan="9">当前学期暂无已发布的可选教材科目池。</td></tr>
              </c:when>
              <c:otherwise>
                <c:forEach var="item" items="${poolList}">
                  <tr>
                    <td><input type="checkbox" name="poolItemId" value="${item.poolItemId}" /></td>
                    <td>${item.textbookId}</td>
                    <td class="text-left">${item.textbookName}</td>
                    <td>${item.courseName}</td>
                    <td>${item.publisher}</td>
                    <td class="text-right"><fmt:formatNumber value="${item.price}" pattern="0.00" /></td>
                    <td>${item.maxQty}</td>
                    <td><fmt:formatDate value="${item.orderDeadline}" pattern="yyyy-MM-dd HH:mm" /></td>
                    <td>
                      <input type="number" name="qty_${item.poolItemId}" value="1"
                             min="1" max="${item.maxQty}" style="width:72px;" />
                    </td>
                  </tr>
                </c:forEach>
              </c:otherwise>
            </c:choose>
          </tbody>
        </table>

        <div class="toolbar" style="margin-top:16px;">
          <span style="color:#6B7280;">注：提交后可在截止时间前于“我的订购”页面修改数量或撤销。</span>
          <div>
            <button type="reset" class="btn btn-secondary">重置</button>
            <button type="submit" class="btn btn-primary">提交自主订购单</button>
          </div>
        </div>
      </form>
    </div>
  </main>

  <jsp:include page="/common/common_footer.jsp" />

  <script>
    function validateOrderForm() {
      var checked = document.querySelectorAll('input[name="poolItemId"]:checked');
      if (checked.length === 0) {
        alert('请至少勾选一本已发布科目池中的教材！');
        return false;
      }
      return true;
    }
  </script>
</body>
</html>
