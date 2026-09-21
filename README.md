# 电影院订票系统

基于 Web 的电影院订票系统：Spring Boot 3 + MyBatis-Plus + MySQL 8 后端，Vue3 + Vite + Element Plus + Pinia + Vue Router 前端，JWT 认证。单文件夹 monorepo。

## 目录结构

```plain
cinema-booking/
├── backend/        # Spring Boot 后端（IDEA 打开，含 Maven Wrapper，无需系统 Maven）
├── frontend/       # Vue3 前端（VS Code 打开）
├── sql/            # 建库脚本 cinema.sql
├── docs/           # 设计文档与任务卡
└── README.md       # 本文件
```

## 环境要求

| 软件 | 版本 |
|---|---|
| JDK | 17 ~ 21（开发机为 21.0.8） |
| Node.js | ≥ 18（开发机为 20.x） |
| MySQL | 8.x（开发机为 8.4.9） |

## 启动步骤（从零跑通）

### 1. 初始化数据库

确保 MySQL 服务已启动（root 密码 `<redacted>`，与 `backend/src/main/resources/application.yml` 一致），然后执行：

```bash
# Windows（Git Bash / CMD 均可，CMD 去掉引号）
"/c/Program Files/MySQL/MySQL Server 8.4/bin/mysql.exe" -u root -p<redacted> --default-character-set=utf8mb4 < sql/cinema.sql
```

或先用任意客户端登录后执行 `source sql/cinema.sql`。
脚本会整库重建 `cinema`（utf8mb4）：7 张表 + 初始数据（管理员 `admin / <redacted>`、测试用户 `test / <redacted>`、5 部电影、2 个影厅、未来 7 天共 49 个场次及全部座位行）。

### 2. 启动后端（端口 8080）

```bash
cd backend
./mvnw spring-boot:run
```

Windows CMD 用 `mvnw.cmd spring-boot:run`，IDEA 直接运行 `CinemaApplication`。

### 3. 启动前端（端口 5173）

新开一个终端：

```bash
cd frontend
npm install     # 首次运行需要
npm run dev
```

### 4. 访问

浏览器打开 <http://localhost:5173>：

- 未登录访问任意需登录页面会跳转登录页；
- 登录页可注册新用户（用户名唯一，密码 BCrypt 加密存储）；
- 登录成功按角色分流：普通用户 → 前台首页，管理员（`admin / <redacted>`）→ 后台占位页；
- 未登录直接访问 `/admin` 会被要求登录，登录后自动回跳原页面。

## 当前已实现范围（任务卡01）

- 用户注册 / 登录 / JWT 鉴权 / 角色分流（F1 / F2 / A1）
- 查看与修改个人资料、修改密码（F12）
- JWT 拦截器：实时校验用户状态（封禁立即 401）、`/api/admin/**` 要求 ADMIN 角色
- 统一响应体 `R<T>`、全局异常处理、错误码约定（DOC-003 §1）

电影浏览、选座、订单等后续任务卡实现。
