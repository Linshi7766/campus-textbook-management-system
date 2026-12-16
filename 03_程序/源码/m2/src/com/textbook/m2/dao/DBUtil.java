package com.textbook.m2.dao;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

/**
 * Microsoft SQL Server 数据库连接工具类（CampusTextbookDB）
 * 联调时可直接替换为成员B（郝君壹）公共骨架中的 com.textbook.common.DBUtil
 */
public class DBUtil {
    private static final String DRIVER = "com.microsoft.sqlserver.jdbc.SQLServerDriver";
    private static final String URL =
            "jdbc:sqlserver://localhost:1433;databaseName=CampusTextbookDB;encrypt=false;trustServerCertificate=true;";
    // 部署时请改为本机 SQL Server 登录账号与密码（支持环境变量覆盖）
    private static final String USER = System.getenv("TEXTBOOK_DB_USER") != null
            ? System.getenv("TEXTBOOK_DB_USER") : "sa";
    private static final String PASSWORD = System.getenv("TEXTBOOK_DB_PASSWORD") != null
            ? System.getenv("TEXTBOOK_DB_PASSWORD") : "YourStrong!Passw0rd";

    static {
        try {
            Class.forName(DRIVER);
        } catch (ClassNotFoundException e) {
            throw new RuntimeException("加载 SQL Server JDBC 驱动失败，请确认 WEB-INF/lib 已放入 mssql-jdbc JAR", e);
        }
    }

    public static Connection getConnection() throws SQLException {
        return DriverManager.getConnection(URL, USER, PASSWORD);
    }

    public static void close(ResultSet rs, PreparedStatement ps, Connection conn) {
        try { if (rs != null) rs.close(); } catch (SQLException ignored) {}
        try { if (ps != null) ps.close(); } catch (SQLException ignored) {}
        try { if (conn != null) conn.close(); } catch (SQLException ignored) {}
    }
}
