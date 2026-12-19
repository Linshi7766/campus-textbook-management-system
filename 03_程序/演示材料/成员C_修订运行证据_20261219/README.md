# 成员C（M2）2026-12-19 修订运行证据

对应组内评审清单 **C（M2 学生订购）四条修改项**，代码与数据库脚本已按清单修订，证据目录如下。

## 一、修订项 → 落点对照

| 评审修改项 | 落点文件 | 修订要点 |
|---|---|---|
| ① UC-07 学生身份只从登录会话读取，移除请求参数优先与 S003 回退 | `OrderServlet.java`、`OrderDAO.java`、`OrderDAOImpl.java`、`OrderService.java`、`OrderServiceImpl.java`、`order_add.jsp` | 只读 Session 属性 `loginUser`（对齐成员B `SessionKeys.LOGIN_USER`），校验角色=学生，再以 `SysUser.userId → dbo.student.user_id` 映射学号；未登录 302 `/login`，非学生或未关联档案 403；JSP 删除隐藏域 studentId |
| ② 多科目池订单截止时间，避免只取最后一条明细 | `OrderItem.java`、`StudentOrder.java`、`OrderServiceImpl.java`、`M2_建表_4张表.sql`、`M2_测试_依赖占位与样本数据.sql` | `order_item` 新增 `deadline_time` 明细级快照；订单级 `deadline_time` 取所选明细最早截止时间；`isValidForSummary()` 与 `vw_valid_student_orders` 改为按明细截止时间判定；样本新增较早截止批次 `KM20262027004` |
| ③ 修正 COUNT 生成订购单号的并发冲突 | `OrderDAOImpl.java`、`M2_建表_4张表.sql`、`M2_测试_依赖占位与样本数据.sql` | 新增 `dbo.doc_no_seq` 流水号表；`generateNextOrderId()` 改为事务内 `MERGE dbo.doc_no_seq WITH (HOLDLOCK) ... OUTPUT inserted.current_no`，并发串行取号不重号；同时修复建表脚本 DROP 逆序问题 |
| ④ 按统一 H1/数据库字段复核 UC-07，并补修订后的运行证据 | `OrderDAOImpl.java`、`M2_测试_依赖占位与样本数据.sql`、本目录 | 单价由 `t.price` 改取 H1 冻结口径的 `pi.price_snapshot`（科目池发布时单价快照）；占位 `pool_item` 增加 `price_snapshot`；本目录为修订后运行证据 |

> 技术栈（Tomcat 9 `javax.servlet` vs 公共骨架 Tomcat 11 `jakarta.servlet`）与 M1 最终快照字段名仍待全组冻结；当前按 M2 自有路线编译通过，`price_snapshot` 字段名待成员A交付 M1 表结构后如有差异只需改两处 SQL 列名。

## 二、验证结果

1. **主源码全量编译**：`compile_main_output.txt`
   - `javac --release 8 -Xlint:-options -encoding UTF-8` + Tomcat 9 `servlet-api.jar` + `mssql-jdbc`，12 个 Java 源文件，0 error 0 warning。
2. **不依赖数据库的逻辑自测**：`M2_LogicSelfTest.java` → `selftest_output.txt`
   - **12 / 12 PASS**，覆盖：
     - ① 无会话即使带 `?studentId=S001` 也重定向 `/login`；教师角色 403；`doGet` 无 `loginUser` 重定向登录，无 S003 回退；
     - ② 两明细截止时间不同（2027-01-31 / 2026-12-31）时，订单级取最早 2026-12-31 且判定有效；任一明细超出所属批次截止时间则 `isValidForSummary()=false`；已取消为 false；明细无快照时回退订单级；
     - ③ 源码静态核查：`OrderServlet`/`order_add.jsp` 不含 `getParameter("studentId")`/`S003`/隐藏 `studentId`；`OrderDAOImpl` 已用 `MERGE dbo.doc_no_seq WITH (HOLDLOCK)` 且不再 `COUNT(1) FROM dbo.student_order`；单价取 `pi.price_snapshot AS price` 且不含 `t.price`。
3. **SQL Server 实库核验脚本**：`M2_修订核验.sql`（待执行）
   - 覆盖结构（`order_item.deadline_time`、`doc_no_seq`、视图 `item_deadline_time` 列）、H1 快照不随档案价变动、H2 多批次明细逐项判定、`doc_no_seq` 取号得到 `004`（全部在事务内验证后 ROLLBACK）。
   - 当前限制：编写本证据时本机 `MSSQLSERVER` 服务处于 Stopped 状态，且当前会话无管理员权限无法启动服务（`net start` Access denied），故实库执行与页面截图尚未完成。
   - 补跑方式（任选其一）：
     - 管理员 PowerShell：`Start-Service MSSQLSERVER` 后执行
       `sqlcmd -S localhost -E -C -i "G:\UniFiles\大三上\信息系统分析与设计课设\03_程序\演示材料\成员C_修订运行证据_20261219\M2_修订核验.sql"`
     - 或 SSMS 依次执行 `M2_建表_4张表.sql`、`M2_测试_依赖占位与样本数据.sql`，再执行 `M2_修订核验.sql`；
     - 实库验证后建议按部署说明第四节在 Tomcat 9 + 登录骨架下补 UC-07 页面截图（登录 `student01` → 下单 `SG20262027004`）。

## 三、复现命令（逻辑自测）

```powershell
# 1) 编译主源码（需要 Tomcat9 servlet-api.jar 与 mssql-jdbc jar）
javac --release 8 -encoding UTF-8 -cp "servlet-api.jar;mssql-jdbc.jar" -d classes <03_程序\源码\m2\src 下全部 .java>

# 2) 编译并运行逻辑自测
javac --release 8 -encoding UTF-8 -cp "servlet-api.jar;classes" -d testclasses M2_LogicSelfTest.java
java -Dstdout.encoding=UTF-8 -Dm2.src.dir="G:/UniFiles/大三上/信息系统分析与设计课设/03_程序/源码/m2" `
     -cp "servlet-api.jar;mssql-jdbc.jar;classes;testclasses" com.textbook.m2.controller.M2_LogicSelfTest
```

## 四、文件清单

- `M2_LogicSelfTest.java`：逻辑自测源码（含 HttpServletRequest/Response/HttpSession 动态代理模拟，不依赖容器与数据库）
- `selftest_output.txt`：自测运行输出（12 PASS / 0 FAIL）
- `selftest_compile.log`：自测编译记录
- `compile_main_output.txt`：M2 主源码编译记录
- `M2_修订核验.sql`：SQL Server 实库核验脚本