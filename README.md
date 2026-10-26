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
| JDK | 21（Spring Boot 3.5 基线，开发机为 21.0.8） |
| Node.js | ≥ 22.12.0 |
| MySQL | 8.x（开发机为 8.4.9） |

## 启动步骤（从零跑通）

### 1. 初始化数据库

确保 MySQL 服务已启动，然后使用有建库权限的账号执行（以下命令会提示输入密码）：

```bash
# Windows（Git Bash / CMD 均可，CMD 去掉引号）
"/c/Program Files/MySQL/MySQL Server 8.4/bin/mysql.exe" -u root -p --default-character-set=utf8mb4 < sql/cinema.sql
```

或先用任意客户端登录后执行 `source sql/cinema.sql`。
脚本仅用于全新创建 `cinema`（utf8mb4）；如果数据库已存在会立即失败，不会清空或修改现有数据。初始化包含 7 张表 + 11 部电影、2 个影厅、未来 7 天共 49 个场次及全部座位行，不创建登录用户或历史演示订单。

已有 P1 数据库升级时，先备份，再仅执行一次 `sql/p2_migration.sql`；不要对已有库执行全新初始化脚本。迁移会检查孤儿引用与重复订单座位，发现异常会停止；约束或索引已存在时也不要重复执行。升级后重启后端，旧 JWT 会失效，用户需重新登录。

为后端创建最小权限账号（将示例密码替换为自己的随机密码）：

```sql
CREATE USER 'cinema_app'@'localhost' IDENTIFIED BY '替换为数据库随机密码';
GRANT SELECT, INSERT, UPDATE, DELETE ON cinema.* TO 'cinema_app'@'localhost';
```

### 2. 配置并启动后端（端口 8080）

Git Bash 示例（数据库密码需与上一步一致）：

```bash
export CINEMA_DB_USERNAME=cinema_app
export CINEMA_DB_PASSWORD='替换为数据库随机密码'
export CINEMA_JWT_SECRET='替换为至少32字节的随机密钥'
export CINEMA_ADMIN_PASSWORD='替换为12~64字符的首次管理员密码'
# 可选，默认为 admin：export CINEMA_ADMIN_USERNAME=admin
# 可选，JWT 默认 2 小时：export CINEMA_JWT_EXPIRE_HOURS=2
# 可选，逗号分隔的精确跨域白名单（不要配置 *）：
# export CINEMA_CORS_ALLOWED_ORIGINS=http://localhost:5173,http://127.0.0.1:5173

cd backend
./mvnw spring-boot:run
```

Windows CMD 用 `set 变量名=值` 配置上述环境变量，并用 `mvnw.cmd spring-boot:run` 启动；IDEA 运行时需在运行配置中设置同样的环境变量。首次启动且数据库没有 ADMIN 时会创建管理员，已有管理员不会被覆盖。后续启动可不提供 `CINEMA_ADMIN_PASSWORD`，但数据库和 JWT 变量始终必填。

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
- 登录成功按角色分流：普通用户 → 前台首页，管理员 → 后台（`/admin`，电影管理页）；
- 未登录直接访问 `/admin` 会被要求登录，登录后自动回跳原页面。

## 账号

- 管理员：用户名由 `CINEMA_ADMIN_USERNAME` 指定（默认 `admin`），密码仅来自首次启动时设置的 `CINEMA_ADMIN_PASSWORD`，项目中没有默认密码。
- 普通用户：通过登录页自行注册。
- SQL 不再提供 admin/test/user1~user5 固定账号及关联演示订单。

## 功能清单

**前台（普通用户）**

- F1/F2 注册 / 登录 / JWT 鉴权 / 角色分流；F12 个人资料与修改密码
- F3 电影列表（分页 / 搜索 / 状态筛选）、F4 电影详情、F5 按日场次查询（余座批量统计）
- F6 在线选座（座位图：可选 / 已选 / 锁定 / 已售）、F13 智能推荐选座（1~6 人连座、居中优先、无连座提示手动选）
- F7 下单（悲观锁升序加锁防死锁、同事务校验）、F8 模拟支付（条件 UPDATE + 影响行数判断）
- F9 超时未支付自动关单（定时任务：先查候选、逐单条件 UPDATE、影响行数 = 1 才释放座位）
- F10 我的订单（分页 + 状态筛选）、F11 退票（开场前 2 小时以上、已出票；条件 UPDATE + 座位影响行数校验）
- F14 猜你喜欢（ItemCF：仅统计 PAID 订单电影共现，推荐未看过的在映电影 Top-6；冷启动：无历史 → 高评分在映 Top-6，有历史但协同过滤无候选 → 兜底返回高评分在映电影（排除已看））

**后台（管理员）**

- A1 JWT 拦截器：实时校验用户状态与令牌版本（封禁或改密立即 401）、`/api/admin/**` 要求 ADMIN 角色
- A2 电影管理（增删改查 / 上下架，有任意排期禁删）、A3 影厅管理（有任意排期禁改布局、禁删）
- A4 排期管理（OFF 电影拒排、禁跨天、创建生成座位、改厅重建座位、有订单禁改关键字段/禁删、冲突校验含片长）
- A5 订单管理（多条件查询 / 强制退票，跳过归属与时限并记录 operator）
- A6 销售统计（仅 PAID、按放映日期，影片 / 日期双维度图表 + 表格）
- A7 用户管理（列表 / 封禁 / 启用，封禁即时生效）

> F15 智能客服：经评估属架构级特性（需业务系统深度集成），本期不实现，首页不展示入口。

## 技术栈与版本

| 端 | 技术 | 版本 |
|---|---|---|
| 后端 | Spring Boot / MyBatis-Plus / MySQL / JJWT | 3.5.16 / 3.5.7 / 8.x / 0.12.6 |
| 前端 | Vue / Vite / Element Plus / Pinia / Vue Router / Axios / ECharts | 3.5 / 8.3 / 2.14 / 2.3 / 4.6 / 1.20 / 6.1 |
| 测试 | JUnit + Mockito / Vitest + jsdom | `./mvnw test` / `npm test` |

## 设计文档

见 `docs/`：决策记录、需求规格说明书（DOC-001）、概要设计说明书（DOC-002）、详细设计说明书（DOC-003）、数据库设计说明书（DOC-004），以及各批次任务卡。
