akdb:use`kx.arrowkdb;

// @api: AdbcStatementExecuteQuery
// @params: sql
// @return: byte list（Arrow IPC Stream）
// @tier: ✅ MVP
// @desc: 执行查询并返回结果集。
//        用于 SELECT、SHOW、EXPLAIN 等返回结果集的 SQL。
// @example:
//      AdbcStatementExecuteQuery["select * from trade"]
AdbcStatementExecuteQuery:{[sql]akdb.ipc.serializeArrowFromTable[([]a:1 2 3);::]}


// @api: AdbcStatementExecuteSchema
// @params: sql，
// @return: byte list（Arrow IPC Schema）
// @tier: ✅ MVP
// @desc: 返回查询结果的 Schema，不返回数据。 
//        用于 Schema 推导、类型检查等。
// @example:
//      AdbcStatementExecuteSchema["select * from trade"]
AdbcStatementExecuteSchema:{[sql]akdb.ipc.serializeArrowFromTable[select[0]from([]a:1 2 3);::]}


// @api: AdbcStatementExecuteUpdate
// @params: sql
// @return: long（受影响行数）
// @tier: ✅ MVP
// @desc: 执行更新类 SQL。
//        用于 INSERT、UPDATE、DELETE、UPSERT、MERGE 等。
// @example:
//      AdbcStatementExecuteUpdate["insert into trade values (...)"]
AdbcStatementExecuteUpdate:{[sql]:1000}


// @api: AdbcStatementExecutePartitions
// @params: sql
// @return: dictionary（Partition 描述信息）
// @tier: ⭕
// @desc: 返回查询结果的 Partition 信息，不直接返回数据。
//        用于分布式查询，MVP 可返回 nyi。
// @example:
//      AdbcStatementExecutePartitions["select * from trade"]
AdbcStatementExecutePartitions:{[sql]}


// @api: AdbcStatementPrepare
// @params: sql
// @return: boolean
// @tier: ⭕
// @desc: 预编译 SQL，用于重复执行。
// @example:
//      AdbcStatementPrepare["select * from trade where sym=?"]
AdbcStatementPrepare:{[sql]}


// @api: AdbcStatementBind
// @params: ipc（byte list，Arrow IPC）
// @return: boolean
// @tier: ⭕
// @desc: 绑定一批 Arrow 数据。
//        用于参数绑定或批量写入。
// @example:
//      AdbcStatementBind[ipc]
AdbcStatementBind:{[ipc]}


// @api: AdbcStatementBindStream
// @params: ipc（byte list，Arrow IPC Stream）
// @return: boolean
// @tier: ⭕
// @desc: 绑定 Arrow 数据流。
//        用于大批量数据写入。
// @example:
//      AdbcStatementBindStream[ipc]
AdbcStatementBindStream:{[ipc]}


// @api: AdbcStatementCancel
// @params: 无
// @return: boolean
// @tier: ⭕
// @desc: 取消当前执行中的 SQL。
// @example:
//      AdbcStatementCancel[]
AdbcStatementCancel:{}


//==============================================================================
// Connection Metadata APIs
//==============================================================================

// @api: AdbcConnectionGetInfo
// @params: infoCodes（long list）
// @return: dictionary
// @tier: ✅ MVP
// @desc: 返回数据库及 Driver 信息。
// @example:
//      AdbcConnectionGetInfo[100 101 102]
AdbcConnectionGetInfo:{[infoCodes]
    info:()!();
    // 0 (VENDOR_NAME): 数据库产品名称，返回 utf8 字符串。
    info[0]:"kdb-x";
    // 1 (VENDOR_VERSION): 数据库产品版本，返回 utf8 字符串。
    info[1]:"5.0.0";
    // 2 (VENDOR_ARROW_VERSION): 数据库使用的 Arrow 库版本，返回 utf8 字符串。
    info[2]:"9.0.0";
    // 3 (VENDOR_SQL): 是否支持 SQL 查询，返回 bool 布尔值。
    info[3]:1b;
    // 4 (VENDOR_SUBSTRAIT): 是否支持 Substrait 查询，返回 bool 布尔值。
    info[4]:0b;
    // 5 (VENDOR_SUBSTRAIT_MIN_VERSION): 支持的 Substrait 最低版本，返回 utf8 字符串或 null。
    info[5]:"";
    // 6 (VENDOR_SUBSTRAIT_MAX_VERSION): 支持的 Substrait 最高版本，返回 utf8 字符串或 null。
    info[6]:"";
    // 100 (DRIVER_NAME): 驱动名称，返回 utf8 字符串。
    info[100]:"adbc_driver_kdbx";
    // 101 (DRIVER_VERSION): 驱动版本，返回 utf8 字符串。
    info[101]:"0.0.1";
    // 102 (DRIVER_ARROW_VERSION): 驱动使用的 Arrow 库版本，返回 utf8 字符串。
    info[102]:"9.0.0";
    // 103 (DRIVER_ADBC_VERSION): 驱动实现的 ADBC API 版本，返回 int64 整数（如 1001000 代表 1.1.0）
    info[103]:0000001;
    :infoCodes!info[infoCodes]}

// @api: AdbcConnectionGetObjects
// @params: depth; catalog; schema; table; column
// @return: dictionary
// @tier: ✅ MVP
// @desc: 返回 Catalog、Schema、Table、Column 元数据。
//        dbt Catalog、docs、Relation Discovery 主要依赖此接口。
// @example:
//      AdbcConnectionGetObjects[4;`kdb;`main;`trade;`]
AdbcConnectionGetObjects:{[depth;catalog;schema;table;column]
    table_columns: ([] column_name:`time`sym`price`size; ordinal_position:1 2 3 4; remarks:("";"";"";""); xdbc_type_name:(`timestamp;`symbol;`float;`long));
    db_schema_tables: enlist `table_name`table_type`table_columns`table_constraints!(`trade;`T;table_columns;());
    catalog_db_schemas: enlist  `db_schema_tables`db_schema_name!(db_schema_tables;`main);
    catalogs: `catalog_name`catalog_db_schemas!(`kdb;catalog_db_schemas);
    :enlist catalogs}

// @api: AdbcConnectionGetTableSchema
// @params: table
// @return: byte list（Arrow IPC Schema），返回表格是 0!meta table 的格式，请转化为 adbc 适合的 schema 结构
// @tier: ✅ MVP
// @desc: 返回指定表的 Arrow Schema
// @example:
//      AdbcConnectionGetTableSchema[`trade]
AdbcConnectionGetTableSchema:{[table]akdb.ipc.serializeArrowFromTable[select[0]from([]a:1 2 3;b:`a`b`c;c:2020.01.01+til 3);::]}

// @api: AdbcConnectionGetTableTypes
// @params: 无
// @return: list
// @tier: ✅ MVP
// @desc: 返回支持的表类型。
//        通常包括 TABLE、VIEW、SYSTEM TABLE。
// @example:
//      AdbcConnectionGetTableTypes[]
AdbcConnectionGetTableTypes:{enlist`TABLE}

// @api: AdbcStatementBulkIngest
// @params: table; mode (append/create/replace/create_append); ipc（byte list，Arrow IPC Stream）
// @return: long（受影响行数）
// @tier: ⭐ 推荐
// @desc: 批量写入 Arrow 数据。
//        用于实现 ADBC Bulk Ingest。
// @example:
//      ipc:AdbcStatementExecuteQuery["select * from trade"];
//      AdbcStatementBulkIngest[`trade;`create;ipc];
AdbcStatementBulkIngest:{[table;mode;ipc]show(table;mode;akdb.ipc.parseArrowToTable[ipc;::]);:1000}

\
// @api: AdbcConnectionReadPartition
// @params: partition（byte list）
// @return: byte list（Arrow IPC Stream）
// @tier: ⭕
// @desc: 根据 Partition 信息读取数据。
// @example:
//      AdbcConnectionReadPartition[partition]
AdbcConnectionReadPartition:{[partition]}


// @api: AdbcConnectionCommit
// @params: 无
// @return: boolean
// @tier: ⭕
// @desc: 提交事务。
//        不支持事务可返回 nyi。
// @example:
//      AdbcConnectionCommit[]
AdbcConnectionCommit:{}


// @api: AdbcConnectionRollback
// @params: 无
// @return: boolean
// @tier: ⭕
// @desc: 回滚事务。
//        不支持事务可返回 nyi。
// @example:
//      AdbcConnectionRollback[]
AdbcConnectionRollback:{}
