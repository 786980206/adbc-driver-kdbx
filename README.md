# adbc-driver-kdbx

KDB+ 数据库的 ADBC (Arrow Database Connectivity) 驱动，基于 C 语言实现。通过 KDB+ `k()` RPC 接口与 KDB+ 服务端通信，使用 nanoarrow 处理 Arrow IPC 数据格式。

## 架构

```
┌─────────────────────┐     k() RPC      ┌─────────────────┐
│  Python / Arrow     │ ◄──────────────► │  KDB+ Server    │
│  adbc-driver-manager│    (IPC bytes)   │  + arrowkdb     │
│                     │                  │  + adbc.q       │
└────────┬────────────┘                  └─────────────────┘
         │
         ▼
┌─────────────────────┐
│  libadbc_driver_    │  C shared library
│  kdbx.so            │  (nanoarrow IPC 编解码)
└─────────────────────┘
```

**数据流：**
- **查询**：C driver 调用 `k(handle, "AdbcStatementExecuteQuery", sql, (K)0)` → KDB+ 返回 Arrow IPC 字节流 → nanoarrow 解码为 ArrowArrayStream
- **写入**：C driver 将 ArrowArrayStream 编码为 IPC 字节流 → 调用 `k(handle, "AdbcStatementBulkIngest", table, mode, ipc_bytes, (K)0)` → KDB+ 反序列化并写入

## 依赖

### 构建依赖
- CMake >= 3.14
- C99 编译器
- [nanoarrow](https://github.com/apache/arrow-nanoarrow)（git submodule，位于 `thirdparty/nanoarrow`）
- KDB+ `c.o`（KDB+ C API 静态库，位于 `lib/c.o`）

### 运行依赖
- KDB+ 服务端（含 [arrowkdb](https://github.com/KxSystems/arrowkdb) 插件）
- Python >= 3.10
- `adbc-driver-manager >= 1.11.0`
- `pyarrow >= 25.0.0`

## 构建

```bash
# 初始化 submodule
git submodule update --init --depth 1

# 一键构建
./build.sh
```

产物：`build/libadbc_driver_kdbx.so`

## 连接

支持 URI 格式或逐字段设置：

```python
from adbc_driver_manager import AdbcDatabase, AdbcConnection, AdbcStatement

# URI 格式
db = AdbcDatabase(driver="libadbc_driver_kdbx.so")
db.set_options(uri="kdbx://user:pass@localhost:9500/mydb")

# 逐字段设置
db = AdbcDatabase(driver="libadbc_driver_kdbx.so")
db.set_options(host="127.0.0.1", port="9500", user="user:pass")
```

URI 格式：`kdbx://[user[:password]@]host[:port][/database]`

| 组件 | 必需 | 默认值 | 说明 |
|------|------|--------|------|
| `user` | 否 | 空 | KDB+ 用户名 |
| `password` | 否 | 空 | KDB+ 密码 |
| `host` | 是 | — | KDB+ 服务器地址 |
| `port` | 否 | — | KDB+ 端口号 |
| `database` | 否 | 忽略 | 数据库名（KDB+ 不使用） |

## 测试

需要先启动 KDB+ 服务端并加载 `adbc.q`：

```bash
q adbc.q -p 9500
```

运行测试：

```bash
uv run test/test.py
```

## API 实现状态

### Statement APIs

| API | 状态 | 说明 |
|-----|------|------|
| `AdbcStatementExecuteQuery` | ✅ | 执行查询，返回 Arrow IPC Stream |
| `AdbcStatementExecuteSchema` | ✅ | 返回查询结果的 Schema |
| `AdbcStatementExecuteUpdate` | ✅ | 执行更新类 SQL，返回受影响行数 |
| `AdbcStatementSetSqlQuery` | ✅ | 设置 SQL 查询语句 |
| `AdbcStatementSetOption` | ✅ | 设置选项（支持 `adbc.ingest.target_table` / `adbc.ingest.mode`） |
| `AdbcStatementBindStream` | ✅ | 绑定 Arrow 数据流（用于 Bulk Ingest） |
| `AdbcStatementPrepare` | ⭕ | 预编译 SQL |
| `AdbcStatementBind` | ⭕ | 绑定 Arrow 数据 |
| `AdbcStatementExecutePartitions` | ⭕ | 分区查询 |
| `AdbcStatementCancel` | ⭕ | 取消执行 |

### Connection Metadata APIs

| API | 状态 | 说明 |
|-----|------|------|
| `AdbcConnectionGetInfo` | ✅ | 返回数据库及 Driver 信息 |
| `AdbcConnectionGetObjects` | ✅ | 返回 Catalog/Schema/Table/Column 元数据 |
| `AdbcConnectionGetTableSchema` | ✅ | 返回指定表的 Arrow Schema |
| `AdbcConnectionGetTableTypes` | ✅ | 返回支持的表类型（支持 IPC 和 symbol list 两种返回格式） |
| `AdbcConnectionCommit` | ⭕ | 提交事务 |
| `AdbcConnectionRollback` | ⭕ | 回滚事务 |
| `AdbcConnectionReadPartition` | ⭕ | 读取分区数据 |

### Bulk Ingest

通过标准 ADBC 流程实现批量写入：

```python
from adbc_driver_manager import AdbcDatabase, AdbcConnection, AdbcStatement

db = AdbcDatabase(driver="libadbc_driver_kdbx.so")
db.set_options(host="127.0.0.1", port="9500")
conn = AdbcConnection(db)

# 从查询获取数据
stmt_src = AdbcStatement(conn)
stmt_src.set_sql_query("select * from trade")
reader, _ = stmt_src.execute_query()

# 批量写入目标表
stmt_dst = AdbcStatement(conn)
stmt_dst.set_options(
    **{"adbc.ingest.target_table": "my_table",
       "adbc.ingest.mode": "adbc.ingest.mode.create"}
)
stmt_dst.bind_stream(reader)
affected = stmt_dst.execute_update()
```

支持的写入模式：
- `adbc.ingest.mode.create` — 创建新表（表已存在则报错）
- `adbc.ingest.mode.replace` — 替换已有表
- `adbc.ingest.mode.append` — 追加到已有表
- `adbc.ingest.mode.create_append` — 不存在则创建，存在则追加

## 项目结构

```
adbc-driver-kdbx/
├── src/
│   ├── adbc_kdbx_driver.c       # ADBC Driver 入口
│   ├── adbc_kdbx_database.c     # Database 生命周期（Connect/Release）
│   ├── adbc_kdbx_connection.c   # Connection 实现 + Metadata APIs
│   ├── adbc_kdbx_statement.c    # Statement 实现（Query/BulkIngest）
│   └── adbc_kdbx_private.h      # 内部结构体、错误处理、IPC 工具函数
├── include/
│   └── arrow-adbc/adbc.h        # ADBC C API 头文件
├── lib/
│   ├── k.h                      # KDB+ C API 头文件（KXVER=3）
│   └── c.o                      # KDB+ C API 静态库
├── adbc.q                       # KDB+ 服务端函数定义
├── thirdparty/
│   └── nanoarrow/               # Arrow C Data Interface + IPC (git submodule)
├── test/
│   └── test.py                  # 集成测试
├── build.sh                     # 一键构建脚本
├── CMakeLists.txt
└── pyproject.toml
```

## 技术要点

### KDB+ C API

K struct 内存布局（`lib/k.h`，KXVER=3）：
- offset 0: `m` (message type)
- offset 1: `a` (attributes, `-128` = error)
- offset 2: `t` (data type: KG=4, KC=10, KI=6, KJ=7, KS=11, XT=98, XD=99)
- offset 4-7: `r` (refcount)
- offset 8+: union data

常见类型映射：
- `kp(string)` — 创建 char list（KC）用于传 SQL
- `ks(symbol)` — 创建 symbol atom 用于传表名/模式名
- `ktn(KG, n)` — 创建 byte list（KG）用于传 IPC 数据
- `kG(K)` — 获取 byte list 数据指针
- `kS(K)` — 获取 symbol vector 数据指针
- `kK(K)` — 获取 generic list 元素指针

### nanoarrow IPC

- 查询方向：KDB+ 返回 KG/KC 字节流 → `ArrowIpcInputStreamInitBuffer` + `ArrowIpcArrayStreamReaderInit` 解码
- 写入方向：`ArrowIpcEncoder` 编码 Schema + RecordBatch → 字节流发送给 KDB+
- Schema 提取：`KdbxIpcToArrowSchema()` 从 IPC 字节流中提取 ArrowSchema

## TODO

- [ ] **adbc.q 更新**：实现业务逻辑，替换当前 mock 数据，对接真实 KDB+ 数据源
- [ ] **dbt-core v2 测试**：验证 dbt adapter 与 ADBC driver 的兼容性

### 已知限制

- KC（char list）不是 null-terminated，必须使用 `elem->n` 获取长度
- `ArrowSchemaSetFormat` 内部会调用 `ArrowFree(format)`，字符串字面量必须通过 `ArrowSchemaSetFormat()` 设置（内部使用 `ArrowStrdup`）
- `ArrowIpcArrayStreamReaderInit` 创建的 schema 是自包含的深拷贝，生命周期独立于 stream
- nanoarrow 仅定义 `NANOARROW_OK`（0），无 `NANOARROW_EINVAL`，错误返回使用 `-1`
